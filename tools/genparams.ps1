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
    'DWPBRHair'         = '头发、眉毛、睫毛。各向异性 GGX（沿发流拉长）、主/次双层高光、根→梢渐变、双面。默认不接收阴影，避免发片互相投影发黑。'
    'DWPBREye'          = '眼睛。虹膜视差（假球体）、眼白/虹膜分色、湿感反射、加法高光点。'
    'DWPBRAccessory'    = '眼镜、发饰、绑带、挂件。和衣服同一套光照，默认偏硬表面（高光滑度、可控金属度）。'
    'DWPBRMetal'        = '金属扣、链条、镜面、拉丝钢。金属度默认 1（F0 = 反照率）、各向异性拉丝、环境反射。'
    'DWPBRGlass'        = '窗、镜片、瓶、透明外壳。GrabPass 折射 + 厚度吸收 + 菲涅尔反射，双面，队列 2900。'
    'DWPBRGem'          = '宝石、水晶、钻石。三通道色散折射 + 内部刻面反射 + 吸收带色，队列 2900。'
    'DWPBRStockings'    = '连裤袜、长筒袜、网袜。光学厚度吸收（薄处透皮肤，边缘不发灰）+ 纱线丝光 + 破洞遮罩钩子，队列 2900。'
}

# 皮肤着色器移植自 KKShadersPlus，ShaderLab 属性名是英文，这里统一写成中文说明。
$skinDesc = @{
    'MainTex'                     = '主贴图'
    'overcolor1'                  = '叠加颜色 1'
    'overtex1'                    = '叠加贴图 1'
    'overcolor2'                  = '叠加颜色 2'
    'overtex2'                    = '叠加贴图 2'
    'overcolor3'                  = '叠加颜色 3'
    'overtex3'                    = '叠加贴图 3'
    'NormalMap'                   = '法线贴图'
    'NormalMapDetail'             = '细节法线贴图'
    'DetailMask'                  = '细节遮罩'
    'LineMask'                    = '线条遮罩'
    'AlphaMask'                   = '透明遮罩'
    'EmissionMask'                = '自发光遮罩'
    'EmissionColor'               = '自发光颜色'
    'EmissionIntensity'           = '自发光强度'
    'ShadowColor'                 = '阴影颜色'
    'SpecularColor'               = '高光颜色'
    'DetailNormalMapScale'        = '细节法线强度'
    'NormalMapScale'              = '法线强度'
    'SpeclarHeight'               = '高光高度'
    'SpecularPower'               = '高光锐度'
    'SpecularPowerNail'           = '指甲高光锐度'
    'ShadowExtend'                = '阴影延伸'
    'rimV'                        = '边缘光强度'
    'nipsize'                     = '乳首大小'
    'alpha_a'                     = '透明度 A 开关'
    'alpha_b'                     = '透明度 B 开关'
    'linetexon'                   = '启用线条贴图'
    'notusetexspecular'           = '不使用贴图高光'
    'nip'                         = '启用乳首'
    'liquidmask'                  = '液体遮罩'
    'Texture2'                    = '液体贴图'
    'Texture3'                    = '液体法线'
    'LiquidTiling'                = '液体平铺（u/v/us/vs）'
    'liquidftop'                  = '液体前侧上限'
    'liquidfbot'                  = '液体前侧下限'
    'liquidbtop'                  = '液体后侧上限'
    'liquidbbot'                  = '液体后侧下限'
    'liquidface'                  = '液体面部范围'
    'nip_specular'                = '乳首高光'
    'tex1mask'                    = '使用贴图 1 遮罩（1=是）'
    'NormalMask'                  = '法线遮罩（G 通道）'
    'Cutoff'                      = '透明裁剪阈值'
    'CustomAmbient'               = '自定义环境光'
    'UseRampForLights'            = '光照使用渐变贴图'
    'UseRampForSpecular'          = '高光使用渐变贴图'
    'UseRampForShadows'           = '阴影使用渐变贴图'
    'UseLightColorSpecular'       = '高光使用光源颜色'
    'UseDetailRAsSpecularMap'     = '细节 R 通道作为高光遮罩'
    'LineWidthS'                  = '线条宽度'
    'OutlineOn'                   = '启用描边'
    'OutlineColor'                = '描边颜色'
    'UseKKPRim'                   = '启用 KKP 边缘光'
    'KKPRimColor'                 = '身体边缘光颜色'
    'KKPRimSoft'                  = '身体边缘光柔和度'
    'KKPRimIntensity'             = '身体边缘光强度'
    'KKPRimAsDiffuse'             = '边缘光作为漫反射'
    'KKPRimRotateX'               = '边缘光 X 旋转'
    'KKPRimRotateY'               = '边缘光 Y 旋转'
    'Alpha'                       = '不透明度'
    'AmbientBoost'                = '环境光增益'
    'Brightness'                  = '暗部提亮'
    'BumpScale'                   = '法线强度'
    'DiffuseIntensity'            = '漫反射强度'
    'EnvIntensity'                = '环境反射强度'
    'EnvSkyStrength'              = '假天空强度'
    'EnvWeight'                   = '环境 Cube 权重'
    'Metallic'                    = '金属度'
    'Reflectivity'                = '基础反射率 F0'
    'RimColor'                    = '边缘光颜色'
    'RimPower'                    = '边缘光锐度'
    'RimStrength'                 = '边缘光强度'
    'Smoothness'                  = '光滑度'
    'SpecBoost'                   = '高光增益'
    'SpecIntensity'               = '高光强度'
    'SheenColor'                  = '丝光颜色'
    'SheenStrength'               = '丝光强度'
    'SheenPower'                  = '丝光锐度'
    'SSSColor'                    = '次表面散射颜色'
    'SSSStrength'                 = '次表面散射强度'
    'Wrap'                        = '包裹漫反射'
    'TranslucencyColor'           = '透射颜色'
    'TranslucencyStrength'        = '透射强度'
    'TranslucencyPower'           = '透射锐度'
    'TranslucencyDistortion'      = '透射扰动'
    'ShadowStrength'              = '阴影强度'
    '1st_ShadeColor_Feather'      = '一级阴影柔化'
    '1st_ShadeColor_Step'         = '一级阴影分界'
    '2nd_ShadeColor_Feather'      = '二级阴影柔化'
    '2nd_ShadeColor_Step'         = '二级阴影分界'
    'RimLight'                    = '边缘光强度'
    'RimLight_FeatherOff'         = '边缘光羽化偏移'
    'RimLight_InsideMask'         = '边缘光内部遮罩'
    'RimLight_Power'              = '边缘光宽度指数'
    'TessTex'                     = '细分贴图'
    'TessMax'                     = '最大细分'
    'TessMin'                     = '最小细分'
    'TessBias'                    = '细分距离偏移'
    'TessSmooth'                  = '细分平滑'
    'Tolerance'                   = '位移容差'
    'DisplaceTex'                 = '位移贴图'
    'DisplaceMultiplier'          = '位移强度'
    'DisplaceNormalMultiplier'    = '位移法线强度'
    'DisplaceFull'                = '完全位移'
    'Clock'                       = '动画位移倍率（W 分量）'
}

$sb = New-Object System.Text.StringBuilder
function Add-Line([string]$t) { [void]$sb.AppendLine($t) }

Add-Line '# DWPBR 参数说明'
Add-Line ''
Add-Line '每个着色器在 MaterialEditor 面板里的参数、分组、默认值和范围。'
Add-Line '面板里参数旁的 ⟲ 会把它重置成这里「默认」列的值。'
Add-Line ''
Add-Line '> 本文件由 `manifest.xml` 与 `shader/*.shader` 的 Properties 生成（`tools/genparams.ps1`）。「说明」取自着色器属性名；皮肤着色器为移植代码，已统一译为中文。'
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
        foreach ($m in [regex]::Matches($text, '(?m)^\s*(?:\[[^\]]+\]\s*)*_(\w+)\s*\(\s*"([^"]*)"')) {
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
            if ($name -like 'DWPBRSkin*') {
                if ($p.Name -ceq 'rimpower') { $label = '边缘光宽度' }
                elseif ($skinDesc.ContainsKey($p.Name)) { $label = $skinDesc[$p.Name] }
            }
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
