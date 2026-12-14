# 由 manifest.xml + shader/*.shader 的 Properties 生成 参数说明.md
# 用法： powershell -ExecutionPolicy Bypass -File .\tools\genparams.ps1
# 改完 manifest / shader 的默认值后跑一次，保证文档和面板一致。

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

[xml]$mf = [IO.File]::ReadAllText((Join-Path $root 'manifest.xml'), [Text.Encoding]::UTF8)

$intro = @{
    'DWPBRSkin'         = '皮肤（身体 / 脸 / 手足）。移植自 KKShadersPlus 的 `SkinPlus` 并按本套装规则改名编译；保留 KK 原生乳首 / 贴花 / 液体槽位，PBR 部分沿用衣服着色器（DWPBRCommon / DWPBRClothesBody）的整套公式与默认参数。'
    'DWPBRSkinTess'     = '皮肤（曲面细分版）。移植自 KKShadersPlus 的 `SkinPlusTess`，在皮肤基础上做曲面细分与位移，PBR 部分同样与衣服着色器对齐。需要 d3d11（SM5），老设备请用 `DWPBRSkin`。'
    'DWPBRClothes'      = '衣服、裙子、鞋、包（不透明）。布料丝光 + 法线 + 金属/光滑贴图 + AO/自发光 + 可选描边。'
    'DWPBRClothesAlpha' = '蕾丝、薄纱、丝质罩衫。和 `DWPBRClothes` 同一套光照，只差渲染状态：透明队列 3300、Alpha 混合、默认写深度。'
    'DWPBRHair'         = '头发、眉毛、睫毛。各向异性 GGX（沿发流拉长）、主/次双层高光、根→梢渐变、双面。'
    'DWPBREye'          = '眼睛。虹膜视差（假球体）、眼白/虹膜分色、湿感反射、加法高光点。'
    'DWPBRAccessory'    = '眼镜、发饰、绑带、挂件。和衣服同一套光照，默认偏硬表面（高光滑度、可控金属度）。'
    'DWPBRMetal'        = '金属扣、链条、镜面、拉丝钢。金属度默认 1（F0 = 反照率）、各向异性拉丝、环境反射。'
    'DWPBRGlass'        = '窗、镜片、瓶、透明外壳。GrabPass 折射 + 厚度吸收 + 菲涅尔反射，双面，队列 2900。'
    'DWPBRGem'          = '宝石、水晶、钻石。三通道色散折射 + 内部刻面反射 + 吸收带色，队列 2900。'
    'DWPBRStockings'    = '连裤袜、长筒袜、网袜。光学厚度吸收（薄处透皮肤，边缘不发灰）+ 纱线丝光 + 破洞遮罩钩子，队列 2900。'
}

$sb = New-Object System.Text.StringBuilder
function Add-Line([string]$t) { [void]$sb.AppendLine($t) }

Add-Line '# DWPBR 参数说明'
Add-Line ''
Add-Line '每个着色器在 MaterialEditor 面板里的参数、分组、默认值和范围。'
Add-Line '面板里参数旁的 ⟲ 会把它重置成这里「默认」列的值。'
Add-Line ''
Add-Line '> 本文件由 `manifest.xml` 与 `shader/*.shader` 的 Properties 生成（`tools/genparams.ps1`），「说明」取自着色器里的中文属性名。'
Add-Line '> 改默认值要同时改 `manifest.xml` 的 `DefaultValue` 和着色器 `Properties` 的赋值，否则重置按钮和新建材质会对不上。'
Add-Line ''
Add-Line '## 目录'
Add-Line ''
foreach ($sh in $mf.manifest.MaterialEditor.Shader) {
    Add-Line ('- [`' + $sh.Name + '`](#' + ($sh.Name).ToLower() + ')')
}
Add-Line ''

foreach ($sh in $mf.manifest.MaterialEditor.Shader) {
    $name = $sh.Name
    Add-Line ('## ' + $name)
    Add-Line ''
    if ($intro.ContainsKey($name)) { Add-Line $intro[$name]; Add-Line '' }

    $shaderFile = Join-Path (Join-Path $root 'shader') ($name + '.shader')
    $labels = @{}
    if (Test-Path -LiteralPath $shaderFile) {
        $text = [IO.File]::ReadAllText($shaderFile, [Text.Encoding]::UTF8)
        foreach ($m in [regex]::Matches($text, '(?m)^\s*_(\w+)\s*\(\s*"([^"]*)"')) {
            $labels[$m.Groups[1].Value] = $m.Groups[2].Value
        }
    }

    $byCat = [ordered]@{}
    foreach ($p in $sh.Property) {
        $cat = $p.Category
        if (-not $cat) { $cat = '其他' }
        if (-not $byCat.Contains($cat)) { $byCat[$cat] = New-Object System.Collections.ArrayList }
        [void]$byCat[$cat].Add($p)
    }

    foreach ($cat in $byCat.Keys) {
        Add-Line ('### ' + $cat)
        Add-Line ''
        Add-Line '| 参数 | 类型 | 默认 | 范围 | 说明 |'
        Add-Line '|---|---|---|---|---|'
        foreach ($p in $byCat[$cat]) {
            $label = $labels[$p.Name]
            if (-not $label) { $label = '' }
            $def = $p.DefaultValue; if (-not $def) { $def = '—' }
            $range = $p.Range;     if (-not $range) { $range = '—' }
            Add-Line ('| `' + $p.Name + '` | ' + $p.Type + ' | ' + $def + ' | ' + $range + ' | ' + $label + ' |')
        }
        Add-Line ''
    }
}

$outPath = Join-Path $root '参数说明.md'
[IO.File]::WriteAllText($outPath, $sb.ToString(), $utf8)
Write-Host ('written: ' + $outPath + '  ' + (Get-Item -LiteralPath $outPath).Length + ' bytes')
