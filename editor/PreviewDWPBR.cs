using System;
using System.Collections.Generic;
using System.IO;
using System.Xml.Linq;
using UnityEditor;
using UnityEngine;

/// <summary>
/// DWPBR 自检 + 预览渲染：
///   1. 从已打包的 bundle 里把全部着色器加载起来（验证 bundle 真的能用）；
///   2. 逐个和 manifest.xml 对照，检查面板里写的每个属性在着色器里都存在（防手滑）；
///   3. 每个着色器渲一张 384×384 的球/柱预览图到 preview/。
///
/// 命令行：
///   Unity.exe -batchmode -projectPath &lt;UnityProject&gt; -executeMethod PreviewDWPBR.Run
/// （不要加 -nographics，渲染需要图形设备）
/// </summary>
public static class PreviewDWPBR
{
    const string BundlePath = "abdata/chara/dwpbr.unity3d";
    const string ManifestPath = "manifest.xml";

    static readonly string[] Expected =
    {
        "DWPBRSkin", "DWPBRSkinTess", "DWPBRClothes", "DWPBRClothesAlpha", "DWPBRHair", "DWPBREye",
        "DWPBRAccessory", "DWPBRMetal", "DWPBRGlass", "DWPBRGem", "DWPBRStockings",
    };

    [MenuItem("DWPBR/Verify And Preview")]
    public static void Run()
    {
        string repoRoot = Path.GetFullPath(Path.Combine(Path.Combine(Application.dataPath, ".."), ".."));
        // KKS 工程加载 abdata_kks 那一份，顺便验证 bundle 版本是对的
        bool isKKS = Application.dataPath.Contains("KKS");
        string bundleRel = isKKS ? "abdata_kks/chara/dwpbr.unity3d" : "abdata/chara/dwpbr.unity3d";
        string bundlePath = Path.Combine(repoRoot, bundleRel.Replace('/', Path.DirectorySeparatorChar));
        string manifestPath = Path.Combine(repoRoot, ManifestPath);
        string previewDir = Path.Combine(repoRoot, "preview");
        Directory.CreateDirectory(previewDir);

        int problems = 0;

        // ---------------- 1. 加载 bundle ----------------
        AssetBundle bundle = AssetBundle.LoadFromFile(bundlePath);
        if (bundle == null)
        {
            Debug.LogError("[DWPBR] bundle 打不开: " + bundlePath);
            EditorApplication.Exit(1);
            return;
        }

        Shader[] shaders = bundle.LoadAllAssets<Shader>();
        Dictionary<string, Shader> byName = new Dictionary<string, Shader>();
        for (int i = 0; i < shaders.Length; i++)
        {
            byName[shaders[i].name] = shaders[i];
            Debug.Log("[DWPBR] bundle shader: " + shaders[i].name
                      + "  supported=" + shaders[i].isSupported
                      + "  props=" + ShaderUtil.GetPropertyCount(shaders[i]));
        }
        Debug.Log("[DWPBR] bundle 里共 " + shaders.Length + " 个着色器");

        for (int i = 0; i < Expected.Length; i++)
        {
            if (!byName.ContainsKey(Expected[i]))
            {
                Debug.LogError("[DWPBR] bundle 缺少着色器: " + Expected[i]);
                problems++;
                continue;
            }

            // MaterialEditor 拿到着色器的方式是 AssetBundle.LoadAsset(manifest 里的 Name)，
            // 资源名和 Shader 名不一致时这里会返回 null，游戏里就是「切不过去 + Could not load shader」。
            Shader direct = bundle.LoadAsset<Shader>(Expected[i]);
            if (direct == null)
            {
                Debug.LogError("[DWPBR] AssetBundle.LoadAsset<Shader>(\"" + Expected[i] + "\") 返回 null"
                               + "（bundle 内资源名没对上，ME 切换会失败）");
                problems++;
            }
            else
            {
                Debug.Log("[DWPBR] LoadAsset 校验通过: " + Expected[i] + " → " + direct.name);
            }
        }

        // ---------------- 2. manifest 与着色器属性对照 ----------------
        if (File.Exists(manifestPath))
        {
            XDocument doc = XDocument.Load(manifestPath);
            XElement me = doc.Root.Element("MaterialEditor");
            if (me != null)
            {
                foreach (XElement sh in me.Elements("Shader"))
                {
                    string name = (string)sh.Attribute("Name");
                    Shader shader;
                    if (!byName.TryGetValue(name, out shader))
                    {
                        Debug.LogError("[DWPBR] manifest 里写了不存在的着色器: " + name);
                        problems++;
                        continue;
                    }

                    Material probe = new Material(shader);
                    int checkedCount = 0;
                    foreach (XElement prop in sh.Elements("Property"))
                    {
                        string pname = (string)prop.Attribute("Name");
                        if (string.IsNullOrEmpty(pname)) continue;
                        checkedCount++;
                        // ME 的 manifest 里属性名习惯不带下划线（和 KK 原版材质一致），
                        // 着色器里实际叫 _MainTex 这种，两种都试一下
                        if (!probe.HasProperty(pname) && !probe.HasProperty("_" + pname))
                        {
                            Debug.LogError("[DWPBR] " + name + " 的 manifest 属性在着色器里不存在: " + pname);
                            problems++;
                        }
                    }
                    Debug.Log("[DWPBR] manifest 对照 " + name + "：" + checkedCount + " 个属性");
                    UnityEngine.Object.DestroyImmediate(probe);
                }
            }
        }
        else
        {
            Debug.LogWarning("[DWPBR] 找不到 manifest.xml，跳过对照");
        }

        // ---------------- 3. 预览渲染 ----------------
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
        RenderSettings.ambientLight = new Color(0.10f, 0.105f, 0.13f);

        Texture2D albedo = MakeAlbedo();
        Texture2D bump = MakeNormalMap();
        Texture2D matcap = MakeMatcap();

        for (int i = 0; i < Expected.Length; i++)
        {
            Shader shader;
            if (!byName.TryGetValue(Expected[i], out shader)) continue;
            Material mat = BuildPreviewMaterial(shader, albedo, bump, matcap);
            string file = Path.Combine(previewDir, (isKKS ? "kks_" : "") + Expected[i].Replace('/', '_') + ".png");
            RenderOne(mat, Expected[i].Contains("Stockings"), file);
            UnityEngine.Object.DestroyImmediate(mat);
            Debug.Log("[DWPBR] preview → " + file);
        }

        UnityEngine.Object.DestroyImmediate(albedo);
        UnityEngine.Object.DestroyImmediate(bump);
        UnityEngine.Object.DestroyImmediate(matcap);
        bundle.Unload(false);

        Debug.Log("[DWPBR] 自检结束，问题数 = " + problems);
        EditorApplication.Exit(problems == 0 ? 0 : 2);
    }

    // ---------------------------------------------------------------- 材质

    static Material BuildPreviewMaterial(Shader shader, Texture2D albedo, Texture2D bump, Texture2D matcap)
    {
        Material m = new Material(shader);
        // 玻璃/宝石的贴图是当染色用的，预览里留白才能看清折射到的背景
        bool refractive = shader.name.Contains("Glass") || shader.name.Contains("Gem");
        if (!refractive) m.SetTexture("_MainTex", albedo);
        if (m.HasProperty("_BumpMap")) { m.SetTexture("_BumpMap", bump); m.SetFloat("_BumpScale", 1.0f); }
        // 皮肤用的是 KK 原名槽位：NormalMap / NormalMapDetail
        if (m.HasProperty("_NormalMap")) { m.SetTexture("_NormalMap", bump); m.SetFloat("_NormalMapScale", 1.0f); }
        if (m.HasProperty("_NormalMapDetail")) { m.SetTexture("_NormalMapDetail", bump); m.SetFloat("_DetailNormalMapScale", 0.4f); }
        if (m.HasProperty("_MatCap")) m.SetTexture("_MatCap", matcap);
        if (m.HasProperty("_MatCapStrength")) m.SetFloat("_MatCapStrength", 0.3f);
        if (m.HasProperty("_Smoothness")) m.SetFloat("_Smoothness", 0.6f);

        // 各着色器给一组「看得出特征」的参数
        if (m.HasProperty("_SheenStrength")) m.SetFloat("_SheenStrength", 0.25f);
        if (m.HasProperty("_Aniso")) m.SetFloat("_Aniso", 0.85f);
        if (m.HasProperty("_HighlightStrength")) m.SetFloat("_HighlightStrength", 0.6f);
        if (m.HasProperty("_UseIrisMask")) m.SetFloat("_UseIrisMask", 0f);
        if (m.HasProperty("_Wetness")) m.SetFloat("_Wetness", 0.8f);
        if (m.HasProperty("_Metallic")) m.SetFloat("_Metallic", shader.name.Contains("Metal") ? 1.0f : 0.0f);
        if (m.HasProperty("_Thickness")) m.SetFloat("_Thickness", 0.5f);
        if (m.HasProperty("_RefractStrength")) m.SetFloat("_RefractStrength", 0.8f);
        if (m.HasProperty("_Sparkle") && shader.name.Contains("Gem")) m.SetFloat("_Sparkle", 1.5f);

        // 金属/宝石给的示范参数：亮色金属才看得出环境反射，宝石降低吸收密度才看得见内部
        if (shader.name.Contains("Metal") && m.HasProperty("_Color"))
            m.SetColor("_Color", new Color(0.95f, 0.78f, 0.42f, 1f));
        if (shader.name.Contains("Gem"))
        {
            if (m.HasProperty("_AbsorptionDensity")) m.SetFloat("_AbsorptionDensity", 1.2f);
            if (m.HasProperty("_AbsorptionColor")) m.SetColor("_AbsorptionColor", new Color(0.95f, 0.35f, 0.45f, 1f));
        }
        // 皮肤：给个肤色并打开次表面/透射，不然预览和衣服看不出区别
        if (shader.name.Contains("Skin"))
        {
            if (m.HasProperty("_Color")) m.SetColor("_Color", new Color(0.98f, 0.82f, 0.76f, 1f));
            if (m.HasProperty("_SSSStrength")) m.SetFloat("_SSSStrength", 0.6f);
            if (m.HasProperty("_TranslucencyStrength")) m.SetFloat("_TranslucencyStrength", 1.0f);
            if (m.HasProperty("_RimStrength")) m.SetFloat("_RimStrength", 0.3f);
            // 贴花通路走一遍（贴花图 = 主贴图、颜色白，视觉上不变，但能验证代码没写错）
            if (m.HasProperty("_overtex1")) { m.SetTexture("_overtex1", albedo); m.SetFloat("_tex1mask", 1.0f); }
        }
        // 细分版：MatCap 的同心环当高度图，位移一眼能看出来（主贴图对比度太低）
        if (shader.name.Contains("SkinTess"))
        {
            if (m.HasProperty("_DisplaceTex")) m.SetTexture("_DisplaceTex", matcap);
            if (m.HasProperty("_DisplaceMultiplier")) m.SetFloat("_DisplaceMultiplier", 0.05f);
            if (m.HasProperty("_DisplaceNormalMultiplier")) m.SetFloat("_DisplaceNormalMultiplier", 2.0f);
        }
        if (m.HasProperty("_LineWidth")) m.SetFloat("_LineWidth", 0f);
        return m;
    }

    // ---------------------------------------------------------------- 渲染

    static void RenderOne(Material mat, bool withSkinBehind, string outPath)
    {
        GameObject world = new GameObject("preview-root");

        // 背景：彩色条纹板，玻璃/宝石折射时才有东西可看
        Material bgMat = new Material(Shader.Find("Unlit/Texture"));
        bgMat.mainTexture = MakeBackdrop();
        GameObject bg = GameObject.CreatePrimitive(PrimitiveType.Quad);
        bg.transform.SetParent(world.transform);
        bg.transform.position = new Vector3(0, 0, 3.0f);
        bg.transform.localScale = new Vector3(14, 14, 1);
        // Quad 的法线朝 -Z，正对摄像机时不要旋转（转 180° 会被背面剔除掉）
        bg.GetComponent<Renderer>().sharedMaterial = bgMat;

        // 主体：球（丝袜用圆柱 + 里面的"皮肤"）
        GameObject body = GameObject.CreatePrimitive(withSkinBehind ? PrimitiveType.Cylinder : PrimitiveType.Sphere);
        body.transform.SetParent(world.transform);
        body.GetComponent<Renderer>().sharedMaterial = mat;
        if (withSkinBehind)
        {
            body.transform.localScale = new Vector3(1.5f, 1.2f, 1.5f);
            Material skin = new Material(Shader.Find("Unlit/Color"));
            skin.SetColor("_Color", new Color(0.95f, 0.80f, 0.74f));
            GameObject inner = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            inner.transform.SetParent(world.transform);
            inner.transform.localScale = new Vector3(1.45f, 1.19f, 1.45f);
            inner.GetComponent<Renderer>().sharedMaterial = skin;
        }

        GameObject lightGO = new GameObject("Sun");
        lightGO.transform.SetParent(world.transform);   // 必须挂在 world 下，否则灯会留到下一轮（越渲越亮）
        Light light = lightGO.AddComponent<Light>();
        light.type = LightType.Directional;
        light.intensity = 1.0f;
        light.color = new Color(1f, 0.97f, 0.93f);
        light.shadows = LightShadows.None;
        lightGO.transform.rotation = Quaternion.Euler(30, -35, 0);

        GameObject camGO = new GameObject("Cam");
        camGO.transform.SetParent(world.transform);
        Camera cam = camGO.AddComponent<Camera>();
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = new Color(0.12f, 0.12f, 0.14f);
        cam.fieldOfView = 32;
        camGO.transform.position = new Vector3(0, 0, -6.5f);
        camGO.transform.LookAt(new Vector3(0, 0, 0));

        RenderTexture rt = new RenderTexture(384, 384, 24, RenderTextureFormat.ARGB32);
        cam.targetTexture = rt;
        cam.Render();

        RenderTexture.active = rt;
        Texture2D tex = new Texture2D(384, 384, TextureFormat.RGB24, false);
        tex.ReadPixels(new Rect(0, 0, 384, 384), 0, 0);
        tex.Apply();
        RenderTexture.active = null;

        File.WriteAllBytes(outPath, tex.EncodeToPNG());

        UnityEngine.Object.DestroyImmediate(tex);
        UnityEngine.Object.DestroyImmediate(rt);
        UnityEngine.Object.DestroyImmediate(world);
    }

    // ---------------------------------------------------------------- 程序化贴图

    static Texture2D MakeAlbedo()
    {
        int n = 256;
        Texture2D t = new Texture2D(n, n, TextureFormat.RGBA32, true);
        for (int y = 0; y < n; y++)
        {
            for (int x = 0; x < n; x++)
            {
                float c = 0.42f + 0.05f * Mathf.Sin(x * 0.15f) + 0.04f * Mathf.Cos(y * 0.12f);
                bool grid = (x % 64 < 2) || (y % 64 < 2);
                if (grid) c *= 0.62f;
                t.SetPixel(x, y, new Color(c * 1.02f, c * 0.94f, c * 1.10f, 1f));
            }
        }
        t.Apply();
        return t;
    }

    // DXT5nm 布局：x → A，y → G
    static Texture2D MakeNormalMap()
    {
        int n = 256;
        Texture2D t = new Texture2D(n, n, TextureFormat.RGBA32, true);
        for (int y = 0; y < n; y++)
        {
            for (int x = 0; x < n; x++)
            {
                float u = x / (float)n * 80f;
                float v = y / (float)n * 80f;
                Vector3 nrm = new Vector3(Mathf.Sin(u) * 0.12f, Mathf.Cos(v) * 0.12f, 1f).normalized;
                t.SetPixel(x, y, new Color(0.5f, nrm.y * 0.5f + 0.5f, 0.5f, nrm.x * 0.5f + 0.5f));
            }
        }
        t.Apply();
        return t;
    }

    static Texture2D MakeMatcap()
    {
        int n = 128;
        Texture2D t = new Texture2D(n, n, TextureFormat.RGBA32, true);
        for (int y = 0; y < n; y++)
        {
            for (int x = 0; x < n; x++)
            {
                float u = x / (float)n * 2f - 1f;
                float v = y / (float)n * 2f - 1f;
                float r2 = u * u + v * v;
                float ring = Mathf.Exp(-r2 * 5f) * 0.9f + Mathf.Exp(-(r2 - 0.55f) * (r2 - 0.55f) * 40f) * 0.6f;
                float c = Mathf.Clamp01(ring);
                t.SetPixel(x, y, new Color(c * 0.9f, c * 0.95f, c, 1f));
            }
        }
        t.Apply();
        return t;
    }

    static Texture2D MakeBackdrop()
    {
        int w = 256, h = 256;
        Texture2D t = new Texture2D(w, h, TextureFormat.RGBA32, false);
        Color[] cold = { new Color(0.15f, 0.35f, 0.75f), new Color(0.85f, 0.35f, 0.15f),
                         new Color(0.9f, 0.85f, 0.25f), new Color(0.2f, 0.7f, 0.4f) };
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int band = Mathf.Min((x / 32), 3);
                t.SetPixel(x, y, cold[band]);
            }
        }
        t.Apply();
        return t;
    }
}
