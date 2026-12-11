# DWPBR · Koikatsu / Koikatsu Sunshine 的 PBR 着色器套装

一套手写的物理光照（GGX）着色器，按**材质类型**分成 9 个，覆盖 KK / KKS 角色身上会出现的所有部件。
不用 BepInEx 插件，装成 zipmod 后在 MaterialEditor 的着色器下拉里直接选（`DWPBR` 开头那一组）。

| 着色器 | 用在 | 特点 |
|---|---|---|
| `DWPBRClothes` | 衣服、裙子、鞋、包（不透明） | 布料丝光 + 法线 + 金属/光滑贴图 + AO/自发光 + 可选描边 |
| `DWPBRClothesAlpha` | 蕾丝、薄纱、丝质罩衫 | 同上，透明队列 + Alpha 混合 + 可关深度写入 |
| `DWPBRHair` | 头发、眉毛、睫毛 | 各向异性 GGX（沿发流拉长）、主/次双层高光、根→梢渐变、双面 |
| `DWPBREye` | 眼睛 | 虹膜视差（假球体）、眼白/虹膜分色、湿感反射、加法高光点 |
| `DWPBRAccessory` | 眼镜、发饰、绑带、挂件 | 和衣服同一套光照，默认偏硬表面（高光滑度、可控金属度） |
| `DWPBRMetal` | 金属扣、链条、镜面、拉丝钢 | 金属度默认 1（F0 = 反照率）、各向异性拉丝、环境反射 |
| `DWPBRGlass` | 窗、镜片、瓶、透明外壳 | GrabPass 折射 + 厚度吸收 + 菲涅尔反射，双面 |
| `DWPBRGem` | 宝石、水晶、钻石 | 三通道色散折射 + 内部刻面反射 + 吸收带色 |
| `DWPBRStockings` | 连裤袜、长筒袜、网袜 | 光学厚度吸收（薄处透皮肤，边缘不发灰）+ 纱线丝光 + 破洞遮罩钩子 |

## 安装

```
<游戏根目录>/mods/KK_DWPBR.zipmod     # Koikatsu（Unity 5.6.2f1 编译）
<游戏根目录>/mods/KKS_DWPBR.zipmod    # Koikatsu Sunshine（Unity 2019.4.9f1 编译）
```

两个包**不要装进同一个游戏**（bundle 的 Unity 版本必须和游戏一致，装错会加载失败）。
装完重启游戏，MaterialEditor → 材质 → Shader 下拉里找 `DWPBR`。

## 光照模型说明

* 直接光：GGX 法线分布 + Smith 高度相关可见性 + Schlick 菲涅尔，和 Unity 内置 Standard 同一亮度基准；
* 间接光：场景 SH 打底（KK 里就是环境光）+ **假天空**（`EnvSkyColor` / `EnvGroundColor` / `EnvSkyStrength`
  给的上下渐变，金属和玻璃全指望它），再叠一层可选的 MatCap / Cube 环境反射；
* 半透明：丝袜走 Beer-Lambert 光学厚度，玻璃/宝石走 GrabPass 折射，两者都会**自己抓背景合成**，
  所以不会出现「边缘一圈灰」；
* 所有着色器都带投影通道（能投出自己的阴影 / 接收场景阴影），描边是可选的反向外扩 Pass。

## 自检（改完 shader 一定要跑）

```powershell
# 1) 重新打包（会顺带同步源码到两个 Unity 工程）
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target Both

# 2) 加载 bundle + 对照 manifest + 每个着色器渲一张预览图 → preview/
powershell -ExecutionPolicy Bypass -File .\tools\preview.ps1                       # KK (Unity 5.6)
powershell -ExecutionPolicy Bypass -File .\tools\preview.ps1 `
    -Unity 'E:\Unity\2019.4.9f1\Editor\Unity.exe' -Project .\UnityProjectKKS       # KKS (2019)
```

`PreviewDWPBR` 会做四件事：从 bundle 里把 9 个着色器读出来（版本不对会立刻失败）、
用 `LoadAsset<Shader>(manifest 的 Name)` 复核一遍（MaterialEditor 就是这么取着色器的，
返回 `null` 就等于游戏里切不过来）、
逐个检查 `manifest.xml` 里写的属性在着色器里真的存在（防手滑写错名字）、
再用程序化贴图给每个着色器渲一张 384×384 的球/柱预览（丝袜会额外放一层"皮肤"在下面）。

> 预览用的参数是演示值（金属给了金色、宝石降了吸收密度），不代表材质默认值。

## 参数分组（ME 面板）

| 组 | 内容 |
|---|---|
| 1 贴图 | 主贴图、染色、法线、透明遮罩 |
| 2 透明度 | 不透明度、Alpha 裁剪、阈值、（丝袜）破洞遮罩 |
| 3 高光 | 光滑度、金属度、金属/光滑图、F0、高光/漫反射强度、丝光 |
| 4 环境与自发光 | MatCap、环境 Cube 权重、自发光、边缘光、环境光底色、暗部提亮、阴影强度 |
| 5 渲染 | 描边颜色/宽度、剔除模式、写深度 |
| 6 专用 | 头发各向异性 / 眼睛视差 / 金属拉丝 / 玻璃宝石折射 / 丝袜厚度 |

逐个参数的默认值、范围、中文名见 **[参数说明.md](参数说明.md)**（9 个着色器 × 全部分组，
和 manifest 一致；那里也写了哪些值被 KK 室内光照校正过）。

## 面板值 ≠ 默认值（发白先看这里）

ME 面板显示的是**材质上的当前值**，不是 manifest 里的 `DefaultValue`：

- 默认值只在“把材质切到这个着色器”的那一刻写入一次，之后改 manifest 不会回头覆盖已有材质；
- 每个属性右侧的「重置」按钮才把值改回 `DefaultValue`；
- **不要用「复制材质 / 粘贴编辑内容」跨着色器搬参数**：ME 按属性名匹配，
  撞名的属性（`Color`、`MainTex`、`Smoothness`、`AmbientColor`…）会被一起搬过来。
  比如把 Az/Standard 材质的 `AmbientColor`（≈0.49）贴到 DWPBR 上，环境光直接吃掉暗部，
  整件衣服发白、变平——不是着色器算错，点一次「重置」即可。

默认值里和环境亮度相关的三个量，按 KK 室内光照校正过：

| 属性 | 旧 | 现 | 说明 |
|---|---|---|---|
| `AmbientBoost`（场景 SH 强度） | 1 | 0.5 | KK 的 SH 本身就有 0.4~0.6，×1 会把暗部填平，只剩白 |
| `EnvSkyStrength`（假天空强度） | 0.5 | 0.3 | 布料不需要那么强的假反射；金属/玻璃/宝石仍是 0.5 |
| `SheenStrength`（丝光，半透明衣服） | 0.3 | 0.15 | 掠射丝光叠在 alpha 混合上容易糊成一片白边 |
| `SpecBoost`（高光增益，布料类） | 1 | 0.75 | 室内灯下布料高光过亮会像塑料 |

## 已知限制

- KK 没有反射探针：金属/玻璃的反射主要来自「假天空」（上下渐变）+ 场景 SH，**没有真实环境反射**；
  想要更具体的反射就挂 MatCap（2D）——`EnvWeight` 那条走 Cube，ME 面板不支持 Cube 类型，
  要用别的工具（或直接改材质）设；
- 玻璃/宝石用 GrabPass，同屏多个时反射质量会下降，移动端/低端机别大面积用；
- 丝袜/玻璃/宝石靠 GrabPass 抓背景，**渲染队列已分层固化**：GrabPass 类 2900（先画、先抓背景）、
  头发 3000、半透明布料 3300（最后画）。不要手动改回 3000，否则和 GrabPass 挤在同一队列、
  按距离随机排序，会整块盖成黑色；ME 面板的「渲染队列」点「重置」即可回到 shader 默认值；
- 描边是「世界空间沿法线外扩」，遇到硬边模型（方块、薄片）会露出内层，调小 `LineWidth` 或关掉；
- 阴影强度靠 `ShadowStrength`，KK 的部分场景没有实时阴影，这时它不起作用。

## 从源码构建

需要 Windows PowerShell + 两个 Unity 编辑器（bundle 必须和游戏同版本）：

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1                 # KK
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target KKS     # KKS
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target Both -Deploy
```

参数：`-Unity` / `-UnityKKS` 覆盖编辑器路径（默认 `E:\Unity\5.6.2f1` 与 `E:\Unity\2019.4.9f1`），
`-Deploy` 复制 zipmod 到 `E:\game\GDAkk\Koikatu\mods` 与
`E:\game\GDAkk\Koikatsu Sunshine EX BetterRepack R12\mods`。

改 shader 只改 `shader/` 下的源码，`build.ps1` 会自动同步到两个工程（`tools/sync.ps1`），
不要直接改 `UnityProject*/Assets/Shaders/`（下次构建会被覆盖）。

### 命名约束（改名字前必看）

MaterialEditor 拿着色器的方式是 `AssetBundle.LoadAsset(manifest 里 <Shader Name> 的值)`，
而 Unity 5.6 的 `AssetBundleBuild` 没有 `addressableNames`，bundle 内的资源名只能是文件名。
所以**这三者必须完全相同**：

```
Assets/Shaders/DWPBRClothes.shader        ← 文件名
Shader "DWPBRClothes"                     ← 着色器内部名
<Shader Name="DWPBRClothes" ...>          ← manifest.xml
```

任何一处不一致，ME 拿到的 Shader 就是 `null`，表现为「下拉里能看到名字但选不动」，
BepInEx 日志里是 `[Material Editor] Could not load shader:xxx`。
`BuildDWPBR.cs` 打包前会校验这三者，不一致直接中止；`PreviewDWPBR.cs` 还会用
`bundle.LoadAsset<Shader>(Name)`（和 ME 同一条路径）逐个复核，返回 `null` 就算失败。

## 目录

```
shader/                    着色器源码（唯一可编辑的一份）
  DWPBRCommon.cginc        公共库：BRDF、间接光、假天空、描边、顶点结构
  DWPBR*Body.cginc         各材质类型的像素主体
  DWPBRShadowCaster.cginc  投影通道（只依赖 UnityCG，不碰光照）
  DWPBR*.shader            9 个 ShaderLab 外壳（Properties + 渲染状态 + Pass）
editor/BuildDWPBR.cs       批处理打包入口（同步进两个 Unity 工程）
editor/PreviewDWPBR.cs     bundle 自检 + manifest 对照 + 预览渲染
manifest.xml               MaterialEditor 参数清单（分组 / 范围 / 默认值）
参数说明.md                每个着色器的全部参数（默认值 / 范围 / 中文名），由 tools/genparams.ps1 生成
build.ps1                  同步 + 打包 bundle + 生成 zipmod（KK/KKS）
tools/sync.ps1             只做源码同步
tools/genparams.ps1        重新生成参数说明.md（改完默认值跑一次）
tools/preview.ps1          跑 PreviewDWPBR 并打印结果
UnityProject/              Unity 5.6.2f1 工程 → abdata/chara/dwpbr.unity3d
UnityProjectKKS/           Unity 2019.4.9f1 工程 → abdata_kks/chara/dwpbr.unity3d
preview/                   自检渲出来的预览图（KKS 的带 kks_ 前缀）
out/                       zipmod 产物
```

## 已验证

| 项目 | 结果 |
|---|---|
| Unity 5.6.2f1 编译（KK） | 9/9 着色器，d3d9 / d3d11 零报错 |
| Unity 2019.4.9f1 编译（KKS） | 9/9 着色器，零报错 |
| bundle 加载 | 9 个着色器全部 `isSupported=True`，属性数 24~45 |
| ME 取用路径（`LoadAsset<Shader>(Name)`） | KK / KKS 各 9/9 命中，名称回读一致 |
| manifest 对照 | 全部属性在着色器里都存在（0 处不匹配） |
| 预览渲染 | 9 张图（含丝袜叠皮肤、玻璃/宝石折射背景） |
