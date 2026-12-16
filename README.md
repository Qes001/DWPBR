# DWPBR · Koikatsu / Koikatsu Sunshine PBR 着色器套装

11 个着色器，按材质类型覆盖 KK / KKS 角色身上会用到的部件。装成 zipmod 后在 MaterialEditor 的 Shader 下拉里选 `DWPBR` 那一组即可，不需要 BepInEx 插件。

| 着色器 | 用在 | 特点 |
|---|---|---|
| `DWPBRSkin` | 身体、脸、手足 | 保留 KK 原生乳首 / 贴花 / 液体槽位 |
| `DWPBRSkinTess` | 同上，需要几何细节 | 曲面细分 + 高度位移 + 位移法线；需 d3d11 |
| `DWPBRClothes` | 衣服、裙子、鞋、包 | 布料丝光 + 法线 + 金属/光滑贴图 + AO / 自发光 + 可选描边 |
| `DWPBRClothesAlpha` | 蕾丝、薄纱、罩衫 | 同上，透明队列 + Alpha 混合 + 可关深度写入 |
| `DWPBRHair` | 头发、眉毛、睫毛 | 各向异性 GGX + 双层高光 + 根梢渐变 |
| `DWPBREye` | 眼睛 | 虹膜视差、眼白/虹膜分色、湿感反射、加法高光点 |
| `DWPBRAccessory` | 眼镜、发饰、挂件 | 与衣服同套光照，默认偏硬表面 |
| `DWPBRMetal` | 金属扣、链条、镜面 | 金属度默认 1、各向异性拉丝、环境反射 |
| `DWPBRGlass` | 窗、镜片、瓶 | GrabPass 折射 + 厚度吸收 + 菲涅尔反射 |
| `DWPBRGem` | 宝石、水晶、钻石 | 三通道色散折射 + 内部刻面反射 |
| `DWPBRStockings` | 连裤袜、长筒袜、网袜 | 光学厚度吸收 + 纱线丝光 + 破洞遮罩 |

## 安装

```
<游戏根目录>/mods/KK_DWPBR.zipmod     # Koikatsu，Unity 5.6.2f1 编译
<游戏根目录>/mods/KKS_DWPBR.zipmod    # Koikatsu Sunshine，Unity 2019.4.9f1 编译
```

两个包**不要装进同一个游戏**：bundle 的 Unity 版本必须和游戏一致。装完重启，MaterialEditor → 材质 → Shader 下拉找 `DWPBR`。

每个着色器的全部参数（默认值 / 范围）见 **[参数说明.md](参数说明.md)**，由 `tools/genparams.ps1` 从 manifest 和 ShaderLab 属性生成；改完默认值跑一次生成脚本。

### 参数名汉化（可选）

ME 面板默认显示英文属性名。可选的 BepInEx 插件 **`KK_DWPBR_CN`** 会把 DWPBR 的参数行显示成「中文 (English)」，例如 `主贴图 (MainTex)`：

```
<游戏根目录>/BepInEx/plugins/MUSE/KK_DWPBR_CN.dll   # Koikatsu
<游戏根目录>/BepInEx/plugins/MUSE/KKS_DWPBR_CN.dll  # Koikatsu Sunshine
```

前置条件：BepInEx 5 + MaterialEditor。两个 DLL 从同一份源码编译，按游戏选一个即可。源码、构建方式与翻译范围见 [KK_DWPBR_CN/README.md](KK_DWPBR_CN/README.md)；翻译表覆盖全部 169 个参数，只改面板显示文本，不改材质数据。发行版里这两个 DLL 作为单独附件提供。

## 自检

```powershell
# 重新打包（顺带同步源码到两个 Unity 工程）
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target Both

# bundle + manifest 自检 + 每个 Shader 渲一张预览图 → preview/
powershell -ExecutionPolicy Bypass -File .\tools\preview.ps1
powershell -ExecutionPolicy Bypass -File .\tools\preview.ps1 `
    -Unity 'E:\Unity\2019.4.9f1\Editor\Unity.exe' -Project .\UnityProjectKKS
```

`PreviewDWPBR` 会读 bundle 里全部 11 个 Shader，用 `AssetBundle.LoadAsset<Shader>(manifest 的 Name)` 复核（MaterialEditor 就是这么取的），逐个检查 manifest 里的属性确实存在，再渲 384×384 预览图。预览用的是演示参数，不代表材质默认值。

当前状态：KK / KKS 均 11/11 编译通过，`LoadAsset` 全部命中，`PreviewDWPBR` 自检问题数 = 0。属性数：`DWPBRSkin` 95、`DWPBRSkinTess` 106、其余 9 个 25~42 不等。

## 面板值 ≠ 默认值

ME 面板显示的是材质当前值，不是 manifest 的 `DefaultValue`：

- 默认值只在把材质切到这个 Shader 的那一刻写入，之后改 manifest 不会覆盖已有材质；
- 属性右侧「重置」按钮才把值改回 `DefaultValue`；
- 不要用「复制材质 / 粘贴编辑内容」跨着色器搬参数：ME 按属性名匹配，撞名的属性（`Color`、`MainTex`、`Smoothness`、`AmbientColor` 等）会被一起搬过来，容易发白。

## 已知限制

- KK 没有反射探针：金属/玻璃反射来自假天空渐变 + 场景 SH，不是真实环境反射；要具体反射可挂 MatCap（`EnvWeight` 那条走 Cube，ME 面板不支持 Cube 类型）。
- 玻璃/宝石/丝袜用 GrabPass，同屏多个时质量下降；渲染队列已分层固化，不要手动改回 3000。
- d3d9 的 `ps_3_0` 只有 16 个 sampler，公共库只声明真会采样的贴图；皮肤细分版已用掉 11 个，加贴图前先数槽位。
- `DWPBRSkinTess` 前向通道是 SM5（hull/domain），不支持 d3d11 的环境请用 `DWPBRSkin`。

## 从源码构建

需要 PowerShell + 两个 Unity 编辑器（默认 `E:\Unity\5.6.2f1`、`E:\Unity\2019.4.9f1`）：

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1                       # KK
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target KKS           # KKS
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target Both -Deploy  # 顺带部署到游戏 mods
```

`-Unity` / `-UnityKKS` 可覆盖编辑器路径。只改 `shader/` 下的源码，`build.ps1` 会用 `tools/sync.ps1` 同步到两个 Unity 工程，不要直接改 `UnityProject*/Assets/Shaders/`。

**命名约束**：文件名、`Shader "..."` 内部名、manifest 的 `<Shader Name>` 三者必须完全一致，否则 ME 报 `Could not load shader`。`BuildDWPBR.cs` 打包前校验，`PreviewDWPBR.cs` 用 ME 同一条路径复核。

## 目录

```
shader/                    着色器源码（唯一可编辑的一份）
  DWPBRSkin*.shader / KKP*.cginc / DWPBRSkinPBR.cginc  皮肤与 PBR 层
  DWPBRCommon.cginc        公共库：BRDF、间接光、描边、顶点结构
  DWPBR*Body.cginc         各材质像素主体
  DWPBRShadowCaster.cginc  投影通道
editor/                    BuildDWPBR.cs / PreviewDWPBR.cs（同步进 Unity 工程）
manifest.xml               MaterialEditor 参数清单
参数说明.md                全部参数说明（tools/genparams.ps1 生成）
build.ps1                  同步 + 打包 bundle + 生成 zipmod
tools/                     sync.ps1 / genparams.ps1 / preview.ps1
KK_DWPBR_CN/               参数名汉化插件（源码 + build.ps1，KK / KKS 共用一套）
UnityProject/              Unity 5.6.2f1 工程
UnityProjectKKS/           Unity 2019.4.9f1 工程
preview/                   自检预览图
out/                       zipmod 产物（不入库，走 Release）
```
