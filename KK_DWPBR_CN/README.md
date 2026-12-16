# DWPBR 参数名汉化（KK / KKS）

给 **Koikatsu（KK）** 和 **Koikatsu Sunshine（KKS）** 的 **MaterialEditor** 面板加中文名的 BepInEx 5 插件：
把 **DWPBR 着色器**的参数行显示成「中文 (English)」。

```
主贴图 (MainTex)
阴影强度 (ShadowStrength)
降低光线影响 (LightReduce)
```

## 为什么需要它

MaterialEditor 面板里每一行的标签，就是 manifest 里写的 Property Name，也就是材质属性名（`"_" + Name`）。

KK / KKS 用的 Unity 5.6 着色器编译器**不接受中文标识符**，属性名只能写英文，所以 shader 侧没法写中文——只能在运行时改 UI 上显示出来的那串文字。

本插件在运行时把 DWPBR 的参数名替换成中文，英文原名用括号保留，方便对照和对老教程/老预设。

## 安装

**前置条件**（缺一不可）：

1. 游戏已装 **BepInEx 5（x64）**；
2. 已装 **MaterialEditor**（`KK_MaterialEditor` 或 `KKS_MaterialEditor`）；
3. 已装配套的 **DWPBR 着色器** zipmod（否则面板里没有可翻译的参数行）。

**安装步骤**：

1. 把 DLL 放进 `BepInEx\plugins\` 下任意子目录（例如 `BepInEx\plugins\MUSE\`）：
   * KK → `KK_DWPBR_CN.dll`
   * KKS → `KKS_DWPBR_CN.dll`
   * 两个文件来自同一份源码，只是按对应游戏编译，**按游戏挑一个**即可，文件名仅用于区分。
2. 启动游戏，打开 MaterialEditor → 材质 → Shader 选 DWPBR 组，参数行应显示为 `主贴图 (MainTex)` 这种格式。
3. 想看是否装好：`BepInEx\LogOutput.log` 里应有 `[DWPBR-CN] 汉化补丁已生效，挂点数量: 2`。

**卸载**：删掉该 DLL 即可。插件没有配置文件，不改材质数据、不写存档，删了立刻恢复英文面板。

## 实现方式

对 MaterialEditor 的标签属性 `LabelText` 打 Harmony 补丁，双向挂接：

| 挂点 | 类型 | 作用 |
|---|---|---|
| `set_LabelText(string)` | prefix | 在标签写入时改名（最可靠，从源头改） |
| `get_LabelText()` | postfix | 在标签读取时改名（兜底，覆盖补丁生效前已经建好的行） |

翻译表是源码里的一个 `Dictionary<string, string>`（169 条，覆盖 DWPBR 全部参数），按「英文属性名 → 中文名」精确匹配（大小写敏感，`rimpower` 与 `RimPower` 分开）；匹配前会去掉可能存在的 `_` 前缀。翻译是幂等的——已经变成 `主贴图 (MainTex)` 的字符串不会被重复包裹。

**只改显示用的标签文本**，不修改材质属性名、不修改材质数据、不修改序列化结果，也不会影响已保存的卡片和场景。

## 版本适配

MaterialEditor 在 5.0 做过一次大重构，标签所在的类型换了，插件会按版本自动选择挂点：

| 游戏 | MaterialEditor 版本 | 标签类型 |
|---|---|---|
| KK | 3.5 / 4.x | `MaterialEditorAPI.ItemInfo` |
| KK | 5.0+ | `MaterialEditorAPI.RowModel` |
| KKS | 3.7 / 3.12 | `MaterialEditorAPI.ItemInfo` |

插件会扫描标签类型的**整个继承族**，并对同一个方法去重，避免重复打过补丁；找不到新类型时保留旧路径，同一份 DLL 可直接在 KK / KKS 各版本下使用。

## 加载时机

- 插件 `Awake` 时先尝试安装；成功即结束。
- 若此时 MaterialEditor 尚未加载，则监听 `AppDomain.AssemblyLoad`，等名字包含 `MaterialEditor` 的程序集出现后再安装。
- 安装失败会打日志：

```
[DWPBR-CN] 汉化补丁已生效，挂点数量: 2
[DWPBR-CN] 等待 MaterialEditor 加载…
[DWPBR-CN] 找到类型（…）但没挂上，MaterialEditor 版本可能不同
[DWPBR-CN] 挂接失败 Xxx.set_LabelText: …
```

## 翻译范围

覆盖 DWPBR 的 11 个着色器（皮肤、衣服、头发、眼睛、饰品、金属、玻璃、宝石、丝袜）的全部参数，按属性名匹配。

注意：由于 MaterialEditor 的标签只有属性名、没有 shader 信息，本插件按属性名全局匹配，因此其它 shader 里同名的属性（如 `MainTex`、`Color`、`Alpha`、`Smoothness` 等）也会一并显示成「中文 (English)」，通常不影响使用。

没有列在表里的名字（包括 MaterialEditor 自己的 UI 文案、渲染器行如 `Renderer` / `Enabled`）一律原样显示。

## 构建

需要 .NET Framework 3.5 的 `csc.exe`（Windows 自带）和已安装 BepInEx 的游戏目录：

```powershell
# KK
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Deploy

# KKS
powershell -ExecutionPolicy Bypass -File .\build.ps1 `
    -GameRoot 'E:\game\GDAkk\Koikatsu Sunshine EX BetterRepack R12' -Deploy
```

产物输出到 `out/`：`KK_DWPBR_CN.dll` / `KKS_DWPBR_CN.dll`。

## 文件

```
DWPBRChineseLabels.cs   插件全部逻辑（翻译表 + 补丁安装）
build.ps1               本地构建脚本
out/                    构建产物（KK_DWPBR_CN.dll / KKS_DWPBR_CN.dll）
```

插件 GUID：`muse.dwpbr.cn`，日志前缀 `[DWPBR-CN]`。
