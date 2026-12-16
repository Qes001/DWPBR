// DWPBR 参数名汉化补丁（BepInEx 5 / KK + KKS）
//
// 为什么需要它：
//   MaterialEditor 的面板标签 = manifest 里的 Property Name = 材质属性名（"_" + Name），
//   而 Unity 5.6 的着色器编译器不接受中文标识符，所以 shader 侧没法写中文。
//   本插件在运行时给 MaterialEditor 的 UI 打两个 Harmony 挂点，把 DWPBR 的参数名
//   显示成「中文 (English)」，只翻译下面表里列出的名字。
//
// 挂点（按 MaterialEditor 版本自动适配，KK / KKS 同一套代码）：
//   KK  ME 3.5 / 4.x、KKS ME 3.7 / 3.12：MaterialEditorAPI.ItemInfo 的 LabelText 属性
//                                        （标签在 ItemInfo 构造函数里写入，
//                                          显示端 ListEntry.SetItem 读 get_LabelText）
//   KK  ME 5.0：MaterialEditorAPI.RowModel 的 LabelText 属性（抽象基类，
//               子类由 ctor(RowItemType, string label) 传入标签并调用 set_LabelText，
//               因此挂基类即可覆盖全部子类；标签来源是
//               MaterialEditorPropertyDescriptor.DisplayName，默认值就是属性名）
//   两处都各挂两个点：
//   1) set_LabelText(string) —— 行标签写入处（prefix，最可靠，源头改名）
//   2) get_LabelText()       —— 行标签取值处（postfix，兜底，补上打补丁前已建好的行）

using System;
using System.Collections.Generic;
using System.Reflection;
using BepInEx;
using HarmonyLib;

namespace DWPBRChineseLabels
{
    [BepInPlugin(Guid, "DWPBR Chinese Labels", "1.0.0")]
    public class Plugin : BaseUnityPlugin
    {
        public const string Guid = "muse.dwpbr.cn";

        /// <summary>英文属性名 → 中文名</summary>
        internal static readonly Dictionary<string, string> Map = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            { "1st_ShadeColor_Feather", "一级阴影柔化" },
            { "1st_ShadeColor_Step", "一级阴影分界" },
            { "2nd_ShadeColor_Feather", "二级阴影柔化" },
            { "2nd_ShadeColor_Step", "二级阴影分界" },
            { "AbsorptionColor", "吸收颜色" },
            { "AbsorptionDensity", "吸收密度" },
            { "Alpha", "不透明度" },
            { "alpha_a", "透明度 A 开关" },
            { "alpha_b", "透明度 B 开关" },
            { "AlphaMask", "透明遮罩" },
            { "AmbientBoost", "场景 SH 强度" },
            { "AmbientColor", "环境光底色" },
            { "Aniso", "各向异性强度" },
            { "Brightness", "暗部提亮" },
            { "BrushedStrength", "拉丝各向异性" },
            { "BumpMap", "法线贴图" },
            { "BumpScale", "法线强度" },
            { "Clock", "动画位移倍率（W 分量）" },
            { "Color", "整体染色" },
            { "ColorAlpha", "使用染色 Alpha" },
            { "CustomAmbient", "自定义环境光" },
            { "Cutoff", "裁剪阈值" },
            { "CutTexAlpha", "剔除：alpha 低于" },
            { "CutTexLumaHigh", "剔除：亮度高于（1=关）" },
            { "CutTexLumaLow", "剔除：亮度低于" },
            { "Density", "吸收密度" },
            { "DetailMask", "细节遮罩" },
            { "DetailNormalMapScale", "细节法线强度" },
            { "DiffuseIntensity", "漫反射强度" },
            { "Dispersion", "色散" },
            { "DisplaceFull", "完全位移" },
            { "DisplaceMultiplier", "位移强度" },
            { "DisplaceNormalMultiplier", "位移法线强度" },
            { "DisplaceTex", "位移贴图" },
            { "EdgeDarken", "边缘变暗" },
            { "EdgePower", "边缘曲线" },
            { "EmissionColor", "自发光颜色" },
            { "EmissionIntensity", "自发光强度" },
            { "EmissionMap", "自发光图" },
            { "EmissionMask", "自发光遮罩" },
            { "EmissionStrength", "自发光强度" },
            { "EnvGroundColor", "假天空：下方颜色" },
            { "EnvIntensity", "环境反射强度" },
            { "EnvSkyColor", "假天空：上方颜色" },
            { "EnvSkyStrength", "假天空强度" },
            { "EnvWeight", "环境 Cube 权重" },
            { "Fuzz", "磨砂程度" },
            { "GradientColor", "发根颜色（乘）" },
            { "GradientFlip", "渐变方向反转" },
            { "GradientPower", "根梢渐变曲线" },
            { "GrazingClamp", "掠射下限" },
            { "HairShift", "主高光切线偏移" },
            { "HighlightColor", "高光点颜色" },
            { "HighlightStrength", "高光点强度" },
            { "HighlightTex", "高光点贴图（黑底）" },
            { "InnerColor", "内部反射颜色" },
            { "IOR", "折射率 IOR" },
            { "IrisColor", "虹膜染色" },
            { "IrisMask", "虹膜遮罩 R" },
            { "KKPRimAsDiffuse", "边缘光作为漫反射" },
            { "KKPRimColor", "身体边缘光颜色" },
            { "KKPRimIntensity", "身体边缘光强度" },
            { "KKPRimRotateX", "边缘光 X 旋转" },
            { "KKPRimRotateY", "边缘光 Y 旋转" },
            { "KKPRimSoft", "身体边缘光柔和度" },
            { "LightReduce", "降低光线影响" },
            { "LineColor", "描边颜色" },
            { "LineMask", "线条遮罩" },
            { "linetexon", "启用线条贴图" },
            { "LineWidth", "描边宽度" },
            { "LineWidthS", "线条宽度" },
            { "liquidbbot", "液体后侧下限" },
            { "liquidbtop", "液体后侧上限" },
            { "liquidface", "液体面部范围" },
            { "liquidfbot", "液体前侧下限" },
            { "liquidftop", "液体前侧上限" },
            { "liquidmask", "液体遮罩" },
            { "LiquidTiling", "液体平铺（u/v/us/vs）" },
            { "MainTex", "主贴图" },
            { "MatCap", "MatCap 贴图" },
            { "MatCapStrength", "MatCap 强度" },
            { "MaxOpacity", "最大不透明度" },
            { "Metallic", "金属度" },
            { "MetallicGlossMap", "金属/光滑图 (R=金属 A=光滑)" },
            { "nip", "启用乳首" },
            { "nip_specular", "乳首高光" },
            { "nipsize", "乳首大小" },
            { "NormalMap", "法线贴图" },
            { "NormalMapDetail", "细节法线贴图" },
            { "NormalMapScale", "法线强度" },
            { "NormalMask", "法线遮罩（G 通道）" },
            { "notusetexspecular", "不使用贴图高光" },
            { "OcclusionMap", "AO 图 R" },
            { "OpacityBias", "额外不透明度" },
            { "OutlineColor", "描边颜色" },
            { "OutlineOn", "启用描边" },
            { "overcolor1", "叠加颜色 1" },
            { "overcolor2", "叠加颜色 2" },
            { "overcolor3", "叠加颜色 3" },
            { "overtex1", "叠加贴图 1" },
            { "overtex2", "叠加贴图 2" },
            { "overtex3", "叠加贴图 3" },
            { "Parallax", "虹膜视差深度" },
            { "ReflectionTint", "反射染色" },
            { "Reflectivity", "基础反射率 F0" },
            { "RefractStrength", "折射强度" },
            { "RimColor", "边缘光颜色" },
            { "RimLight", "边缘光强度" },
            { "RimLight_FeatherOff", "边缘光羽化偏移" },
            { "RimLight_InsideMask", "边缘光内部遮罩" },
            { "RimLight_Power", "边缘光宽度指数" },
            { "RimPower", "边缘光锐度" },
            { "rimpower", "边缘光宽度" },
            { "RimStrength", "边缘光强度" },
            { "rimV", "边缘光强度" },
            { "ScleraColor", "眼白染色" },
            { "SecondShift", "次高光切线偏移" },
            { "SecondSpec", "次高光强度" },
            { "ShadowColor", "阴影颜色" },
            { "ShadowExtend", "阴影延伸" },
            { "ShadowStrength", "阴影强度" },
            { "SheenColor", "丝光颜色" },
            { "SheenPower", "丝光锐度" },
            { "SheenStrength", "丝光强度" },
            { "Smoothness", "光滑度" },
            { "Solidness", "实心程度" },
            { "Sparkle", "内部闪光" },
            { "SpecBoost", "高光增益" },
            { "SpecIntensity", "高光强度" },
            { "SpeclarHeight", "高光高度" },
            { "SpecReduce", "降低反光" },
            { "SpecTint", "高光染色" },
            { "SpecularColor", "高光颜色" },
            { "SpecularPower", "高光锐度" },
            { "SpecularPowerNail", "指甲高光锐度" },
            { "SSSColor", "次表面散射颜色" },
            { "SSSStrength", "次表面散射强度" },
            { "TearMaskOn", "启用破洞遮罩" },
            { "TearMaskTex", "破洞遮罩（白=完好）" },
            { "TessBias", "细分距离偏移" },
            { "TessMax", "最大细分" },
            { "TessMin", "最小细分" },
            { "TessSmooth", "细分平滑" },
            { "TessTex", "细分贴图" },
            { "tex1mask", "使用贴图 1 遮罩（1=是）" },
            { "TexAlpha", "使用贴图 Alpha" },
            { "Texture2", "液体贴图" },
            { "Texture3", "液体法线" },
            { "Thickness", "厚度" },
            { "ThicknessBase", "厚度（正视）" },
            { "ThicknessGain", "厚度（掠射增益）" },
            { "Tolerance", "位移容差" },
            { "TranslucencyColor", "透射颜色" },
            { "TranslucencyDistortion", "透射扰动" },
            { "TranslucencyPower", "透射锐度" },
            { "TranslucencyStrength", "透射强度" },
            { "UseAlphaMask", "使用透明遮罩" },
            { "UseCutoff", "Alpha 裁剪" },
            { "UseDetailRAsSpecularMap", "细节 R 通道作为高光遮罩" },
            { "UseIrisMask", "使用虹膜遮罩" },
            { "UseKKPRim", "启用 KKP 边缘光" },
            { "UseLightColorSpecular", "高光使用光源颜色" },
            { "UseMetallicMap", "使用金属/光滑图" },
            { "UseOcclusionMap", "使用 AO 图" },
            { "UseRampForLights", "光照使用渐变贴图" },
            { "UseRampForShadows", "阴影使用渐变贴图" },
            { "UseRampForSpecular", "高光使用渐变贴图" },
            { "Wetness", "湿感强度" },
            { "Wrap", "包裹漫反射" }
        };

        /// <summary>标签所在类型的候选名，按 MaterialEditor 版本从新到旧尝试</summary>
        static readonly string[] LabelRootTypeNames = new string[]
        {
            "MaterialEditorAPI.RowModel",   // ME 5.0+
            "RowModel",
            "MaterialEditorAPI.ItemInfo",   // ME 3.5 / 4.x
            "ItemInfo"
        };

        static Harmony harmony;
        static bool installed;
        static bool listening;
        static MethodInfo labelGetterPostfix;
        static MethodInfo labelSetterPrefix;

        void Awake()
        {
            labelGetterPostfix = typeof(Plugin).GetMethod("LabelGetterPostfix", BindingFlags.Static | BindingFlags.NonPublic);
            labelSetterPrefix = typeof(Plugin).GetMethod("LabelSetterPrefix", BindingFlags.Static | BindingFlags.NonPublic);
            TryInstall();
            if (!installed)
            {
                AppDomain.CurrentDomain.AssemblyLoad += OnAssemblyLoad;
                listening = true;
                Logger.LogInfo("[DWPBR-CN] 等待 MaterialEditor 加载…");
            }
        }

        void OnDestroy()
        {
            if (listening)
            {
                AppDomain.CurrentDomain.AssemblyLoad -= OnAssemblyLoad;
                listening = false;
            }
        }

        void OnAssemblyLoad(object sender, AssemblyLoadEventArgs args)
        {
            try
            {
                if (args.LoadedAssembly == null) return;
                string name = args.LoadedAssembly.GetName().Name;
                if (name != null && name.IndexOf("MaterialEditor", StringComparison.OrdinalIgnoreCase) >= 0)
                    TryInstall();
            }
            catch { }
        }

        void TryInstall()
        {
            if (installed) return;
            if (labelGetterPostfix == null || labelSetterPrefix == null) return;

            int hooked = 0;
            List<string> found = new List<string>();

            for (int i = 0; i < LabelRootTypeNames.Length; i++)
            {
                Type root;
                try { root = AccessTools.TypeByName(LabelRootTypeNames[i]); }
                catch { continue; }

                if (root == null || found.Contains(root.FullName)) continue;
                found.Add(root.FullName);

                hooked += PatchLabelFamily(root);
            }

            if (hooked > 0)
            {
                installed = true;
                if (listening)
                {
                    AppDomain.CurrentDomain.AssemblyLoad -= OnAssemblyLoad;
                    listening = false;
                }
                Logger.LogInfo("[DWPBR-CN] 汉化补丁已生效，挂点数量: " + hooked);
            }
            else if (found.Count > 0)
            {
                // 找到了类型却没挂上：版本结构变了，不要静默失败
                Logger.LogWarning("[DWPBR-CN] 找到类型（" + string.Join(", ", found.ToArray())
                    + "）但没挂上，MaterialEditor 版本可能不同");
            }
            // found 为空 = MaterialEditor 还没加载，继续等
        }

        /// <summary>
        /// 给 root 及其所有子类（声明了 LabelText 的）挂上 prefix/postfix。
        /// 子类可能用 new 隐藏属性，所以逐个类型按 DeclaredOnly 取，不只看基类。
        /// </summary>
        int PatchLabelFamily(Type root)
        {
            if (harmony == null) harmony = new Harmony(Guid);

            int hooked = 0;
            List<Type> candidates = new List<Type>();
            HashSet<MethodInfo> done = new HashSet<MethodInfo>();

            candidates.Add(root);
            foreach (Type t in GetLoadableTypes(root.Assembly))
            {
                if (t == root) continue;
                if (root.IsAssignableFrom(t)) candidates.Add(t);
            }

            for (int i = 0; i < candidates.Count; i++)
            {
                PropertyInfo prop;
                try
                {
                    prop = candidates[i].GetProperty("LabelText", BindingFlags.Public
                        | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.DeclaredOnly);
                }
                catch { continue; }

                if (prop == null) continue;

                MethodInfo getter = prop.GetGetMethod(true);
                MethodInfo setter = prop.GetSetMethod(true);

                // 虚拟属性只挂基类那一份，避免同一方法被 patch 多次
                if (getter != null) getter = getter.GetBaseDefinition();
                if (setter != null) setter = setter.GetBaseDefinition();

                if (getter != null && done.Add(getter))
                    hooked += PatchOne(getter, null, labelGetterPostfix);

                if (setter != null && done.Add(setter))
                    hooked += PatchOne(setter, labelSetterPrefix, null);
            }

            return hooked;
        }

        int PatchOne(MethodInfo target, MethodInfo prefix, MethodInfo postfix)
        {
            try
            {
                harmony.Patch(
                    target,
                    prefix == null ? null : new HarmonyMethod(prefix),
                    postfix == null ? null : new HarmonyMethod(postfix),
                    null, null, null);
                return 1;
            }
            catch (Exception e)
            {
                Logger.LogWarning("[DWPBR-CN] 挂接失败 " + target.DeclaringType.Name + "." + target.Name
                    + ": " + e.Message);
                return 0;
            }
        }

        /// <summary>GetTypes 遇到缺依赖会抛 ReflectionTypeLoadException，这里取能加载的那部分</summary>
        static IEnumerable<Type> GetLoadableTypes(Assembly asm)
        {
            if (asm == null) yield break;

            Type[] types;
            try
            {
                types = asm.GetTypes();
            }
            catch (ReflectionTypeLoadException e)
            {
                types = e.Types;
            }
            catch (Exception)
            {
                yield break;
            }

            if (types == null) yield break;
            for (int i = 0; i < types.Length; i++)
                if (types[i] != null) yield return types[i];
        }

        /// <summary>ItemInfo.get_LabelText() 的 postfix</summary>
        static void LabelGetterPostfix(ref string __result)
        {
            Translate(ref __result);
        }

        /// <summary>ItemInfo.set_LabelText(string) 的 prefix（先在源头改名）</summary>
        static void LabelSetterPrefix(ref string __0)
        {
            Translate(ref __0);
        }

        static void Translate(ref string s)
        {
            if (string.IsNullOrEmpty(s)) return;

            string key = s;
            if (key.Length > 1 && key[0] == '_') key = key.Substring(1);

            string zh;
            if (!Map.TryGetValue(key, out zh)) return;

            // 已经翻过（形如 "主贴图 (MainTex)"）就跳过，避免重复包裹
            if (s.Length > key.Length + 2 && s.EndsWith("(" + key + ")", StringComparison.Ordinal)) return;

            s = zh + " (" + key + ")";
        }
    }
}
