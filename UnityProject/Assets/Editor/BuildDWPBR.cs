using System.Collections.Generic;
using System.IO;
using System.Xml.Linq;
using UnityEditor;
using UnityEngine;

/// <summary>
/// DWPBR 着色器打包入口（两个工程共用这份文件，只换输出目录）：
///   KK  (Unity 5.6.2f1)   → abdata/chara/dwpbr.unity3d
///   KKS (Unity 2019.4.9f1) → abdata_kks/chara/dwpbr.unity3d
///
/// 菜单：DWPBRBuild Shader Bundle (KK) / (KKS)
/// 命令行：Unity.exe -quit -batchmode -projectPath &lt;本工程&gt; -executeMethod BuildDWPBR.Build
/// </summary>
public static class BuildDWPBR
{
    static readonly string[] ShaderPaths =
    {
        "Assets/Shaders/DWPBRSkin.shader",
        "Assets/Shaders/DWPBRSkinTess.shader",
        "Assets/Shaders/DWPBRClothes.shader",
        "Assets/Shaders/DWPBRClothesAlpha.shader",
        "Assets/Shaders/DWPBRHair.shader",
        "Assets/Shaders/DWPBREye.shader",
        "Assets/Shaders/DWPBRAccessory.shader",
        "Assets/Shaders/DWPBRMetal.shader",
        "Assets/Shaders/DWPBRGlass.shader",
        "Assets/Shaders/DWPBRGem.shader",
        "Assets/Shaders/DWPBRStockings.shader",
    };

    const string BundleName = "shaders/dwpbr.unity3d";
    const string OutputKK  = "abdata/chara/dwpbr.unity3d";
    const string OutputKKS = "abdata_kks/chara/dwpbr.unity3d";

    [MenuItem("DWPBR/Build Shader Bundle (KK)")]
    public static void Build()
    {
        BuildInternal(OutputKK);
    }

    /// <summary>KKS 工程用：输出到 abdata_kks</summary>
    [MenuItem("DWPBR/Build Shader Bundle (KKS)")]
    public static void BuildKKS()
    {
        BuildInternal(OutputKKS);
    }

    static void BuildInternal(string outputRelative)
    {
        Debug.Log("[DWPBR] unity " + Application.unityVersion + " → " + outputRelative);

        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);

        // MaterialEditor 取着色器的方式是 AssetBundle.LoadAsset(manifest 里的 Name)。
        // Unity 5.6 的 AssetBundleBuild 没有 addressableNames，资源名只能等于文件名，
        // 所以文件名 / Shader 内部名 / manifest 的 Name 三者必须完全相同，
        // 否则 ME 拿到 null，日志报 "Could not load shader"。下面收集并校验这三者。
        List<string> assetPaths = new List<string>();
        List<string> assetNames = new List<string>();

        for (int i = 0; i < ShaderPaths.Length; i++)
        {
            // 源码是从 shader/ 拷过来的，mtime 不可信，强制按内容重导
            AssetDatabase.ImportAsset(ShaderPaths[i], ImportAssetOptions.ForceUpdate);
            Shader shader = AssetDatabase.LoadAssetAtPath<Shader>(ShaderPaths[i]);
            if (shader == null)
            {
                Debug.LogError("[DWPBR] 着色器加载失败（多半是编译报错）: " + ShaderPaths[i]);
                continue;
            }
            EnsureAlwaysIncluded(shader);
            if (string.IsNullOrEmpty(shader.name))
            {
                Debug.LogError("[DWPBR] 着色器没有名字，无法注册: " + ShaderPaths[i]);
                continue;
            }
            string fileName = Path.GetFileNameWithoutExtension(ShaderPaths[i]);
            if (shader.name != fileName)
            {
                Debug.LogError("[DWPBR] Shader 名与文件名不一致，ME 会加载不到: Shader \"" + shader.name
                               + "\"  vs  " + fileName + ".shader（两者必须相同）");
                continue;
            }
            assetPaths.Add(ShaderPaths[i]);
            assetNames.Add(shader.name);
            Debug.Log("[DWPBR] 注册 " + shader.name + " ← " + ShaderPaths[i]);
        }

        if (assetPaths.Count == 0)
        {
            Debug.LogError("[DWPBR] 没有任何着色器可用，中止打包");
            EditorApplication.Exit(3);
            return;
        }

        // 工程根 = Assets 的上两级（UnityProject → 仓库根）
        string repoRoot = Path.GetFullPath(Path.Combine(Path.Combine(Application.dataPath, ".."), ".."));

        // manifest 里写的 Name 必须和实际着色器一一对应，写错一样是「切不过来」
        int mismatched = CheckManifest(repoRoot, assetNames);
        if (mismatched != 0)
        {
            Debug.LogError("[DWPBR] manifest 与实际着色器不一致（" + mismatched + " 处），中止打包");
            EditorApplication.Exit(5);
            return;
        }

        string tempDir  = Path.Combine(Path.GetDirectoryName(Application.dataPath), "Build");
        if (Directory.Exists(tempDir)) Directory.Delete(tempDir, true);
        Directory.CreateDirectory(tempDir);

        AssetBundleBuild[] builds = new AssetBundleBuild[1];
        builds[0].assetBundleName = BundleName;
        builds[0].assetNames = assetPaths.ToArray();

        BuildPipeline.BuildAssetBundles(tempDir, builds, BuildAssetBundleOptions.ChunkBasedCompression,
            BuildTarget.StandaloneWindows64);

        string produced = Path.Combine(Path.Combine(tempDir, "shaders"), "dwpbr.unity3d");
        if (!File.Exists(produced))
        {
            Debug.LogError("[DWPBR] 打包失败，找不到 " + produced);
            EditorApplication.Exit(4);
            return;
        }

        string target = Path.Combine(repoRoot, outputRelative.Replace('/', Path.DirectorySeparatorChar));
        Directory.CreateDirectory(Path.GetDirectoryName(target));
        if (File.Exists(target)) File.Delete(target);
        File.Copy(produced, target);

        Debug.Log("[DWPBR] 完成: " + target + " (" + new FileInfo(target).Length + " bytes), 着色器 "
                  + assetPaths.Count + "/" + ShaderPaths.Length);
        AssetDatabase.Refresh();
        EditorApplication.Exit(0);
    }

    /// <summary>
    /// manifest.xml 里 &lt;Shader Name&gt; 和 bundle 里的着色器必须一一对应。
    /// ME 就是按这个名字去 AssetBundle.LoadAsset 的，写错/漏写都会「切不过来」。
    /// </summary>
    static int CheckManifest(string repoRoot, List<string> shaderNames)
    {
        string manifestPath = Path.Combine(repoRoot, "manifest.xml");
        if (!File.Exists(manifestPath))
        {
            Debug.LogWarning("[DWPBR] 找不到 manifest.xml，跳过校验");
            return 0;
        }

        XDocument doc = XDocument.Load(manifestPath);
        XElement me = doc.Root == null ? null : doc.Root.Element("MaterialEditor");
        if (me == null)
        {
            Debug.LogError("[DWPBR] manifest.xml 里没有 <MaterialEditor>");
            return 1;
        }

        int bad = 0;
        List<string> declared = new List<string>();
        foreach (XElement sh in me.Elements("Shader"))
        {
            string name = (string)sh.Attribute("Name");
            if (string.IsNullOrEmpty(name))
            {
                Debug.LogError("[DWPBR] manifest 里有 Shader 没写 Name");
                bad++;
                continue;
            }
            declared.Add(name);
            if (!shaderNames.Contains(name))
            {
                Debug.LogError("[DWPBR] manifest 声明了不存在的着色器: " + name);
                bad++;
            }
        }

        foreach (string n in shaderNames)
        {
            if (!declared.Contains(n))
            {
                Debug.LogError("[DWPBR] 着色器没写进 manifest: " + n);
                bad++;
            }
        }

        return bad;
    }

    static void EnsureAlwaysIncluded(Shader shader)
    {
        Object[] settings = AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/GraphicsSettings.asset");
        if (settings == null || settings.Length == 0)
        {
            Debug.LogWarning("[DWPBR] 读不到 GraphicsSettings.asset，跳过 Always Included Shaders");
            return;
        }

        SerializedObject so = new SerializedObject(settings[0]);
        SerializedProperty list = so.FindProperty("m_AlwaysIncludedShaders");
        if (list == null)
        {
            Debug.LogWarning("[DWPBR] GraphicsSettings 里没有 m_AlwaysIncludedShaders");
            return;
        }

        for (int i = 0; i < list.arraySize; i++)
        {
            if (list.GetArrayElementAtIndex(i).objectReferenceValue == shader) return;
        }

        list.InsertArrayElementAtIndex(list.arraySize);
        list.GetArrayElementAtIndex(list.arraySize - 1).objectReferenceValue = shader;
        so.ApplyModifiedProperties();
        AssetDatabase.SaveAssets();
    }
}
