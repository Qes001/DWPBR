<#
    DWPBR 构建脚本

    KK  (Koikatsu)           Unity 5.6.2f1   → abdata/chara/dwpbr.unity3d    → KK_DWPBR_v<ver>.zipmod
    KKS (Koikatsu Sunshine)  Unity 2019.4.9f1 → abdata_kks/chara/dwpbr.unity3d → KKS_DWPBR_v<ver>.zipmod

    用法：
        powershell -ExecutionPolicy Bypass -File .\build.ps1                  # 只打 KK
        powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target KKS      # 只打 KKS
        powershell -ExecutionPolicy Bypass -File .\build.ps1 -Target Both     # 两个都打
        powershell -ExecutionPolicy Bypass -File .\build.ps1 -PackOnly        # 跳过 Unity，只重打包
        powershell -ExecutionPolicy Bypass -File .\build.ps1 -Deploy          # 构建完复制到游戏 mods\
#>
param(
    [string]$Unity = "E:\Unity\5.6.2f1\Editor\Unity.exe",
    [string]$UnityKKS = "E:\Unity\2019.4.9f1\Editor\Unity.exe",
    [ValidateSet("KK", "KKS", "Both")]
    [string]$Target = "KK",
    [switch]$PackOnly,
    [switch]$Deploy
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$ver = "1.0.0"

$KKMods = "E:\game\GDAkk\Koikatu\mods"
$KKSMods = "E:\game\GDAkk\Koikatsu Sunshine EX BetterRepack R12\mods"

# ---------------------------------------------------------------- 工具函数

function Build-Bundle {
    param(
        [string]$UnityExe,
        [string]$Project,
        [string]$Method,
        [string]$LogPath,
        [string]$ExpectedBundle
    )

    if (-not (Test-Path -LiteralPath $UnityExe)) { throw "找不到 Unity: $UnityExe" }
    if (Test-Path -LiteralPath $ExpectedBundle) { Remove-Item -LiteralPath $ExpectedBundle -Force }

    # 用 Start-Process -Wait：2019 第一次导入要几十秒，靠轮询文件容易误判成失败
    $proc = Start-Process -FilePath $UnityExe -PassThru -Wait -ArgumentList @(
        '-quit', '-batchmode', '-nographics',
        '-projectPath', $Project,
        '-executeMethod', $Method,
        '-logFile', $LogPath
    )
    $code = $proc.ExitCode

    for ($i = 0; $i -lt 40; $i++) {
        if (Test-Path -LiteralPath $ExpectedBundle) { break }
        Start-Sleep -Milliseconds 250
    }
    if (-not (Test-Path -LiteralPath $ExpectedBundle)) {
        $hint = ''
        if (Test-Path -LiteralPath $LogPath) {
            $tail = Get-Content -LiteralPath $LogPath -Tail 30 -ErrorAction SilentlyContinue
            if ($tail -match 'License|activated') { $hint = "`n（日志里是 Unity 授权问题：打开 Unity Hub 登录一次 / 激活个人版再重跑）" }
        }
        throw "Unity 打包失败（没生成 $ExpectedBundle），详见 $LogPath$hint"
    }
    if ($null -ne $code -and $code -ne 0) {
        Write-Warning "Unity 返回码 $code，但产物已生成，继续"
    }
    Write-Host ("== bundle: " + $ExpectedBundle + "  (" + (Get-Item -LiteralPath $ExpectedBundle).Length + " bytes)")
}

function Pack-Zipmod {
    param(
        [string]$Manifest,
        [string]$BundleFile,
        [string]$Stage,
        [string]$ZipPath
    )

    if (-not (Test-Path -LiteralPath $BundleFile)) { throw "找不到 $BundleFile" }
    if (Test-Path -LiteralPath $Stage) { Remove-Item -LiteralPath $Stage -Recurse -Force }
    New-Item -ItemType Directory -Path (Join-Path $Stage "abdata\chara") -Force | Out-Null
    Copy-Item -LiteralPath $Manifest -Destination (Join-Path $Stage "manifest.xml") -Force
    Copy-Item -LiteralPath $BundleFile -Destination (Join-Path $Stage "abdata\chara\dwpbr.unity3d") -Force
    $kkpLicense = Join-Path $root "shader\KKShadersPlus-LICENSE.txt"
    if (Test-Path -LiteralPath $kkpLicense) {
        Copy-Item -LiteralPath $kkpLicense -Destination (Join-Path $Stage "KKShadersPlus-LICENSE.txt") -Force
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Add-Type -AssemblyName System.IO.Compression
    if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }

    # 手写条目：CreateFromDirectory 会写反斜杠，Sideloader 解析 abdata 路径会踩坑
    $fs = [IO.File]::Open($ZipPath, [IO.FileMode]::Create)
    $zip = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($f in (Get-ChildItem -LiteralPath $Stage -Recurse -File)) {
            $rel = $f.FullName.Substring($Stage.Length + 1).Replace('\', '/')
            $entry = $zip.CreateEntry($rel, [IO.Compression.CompressionLevel]::Optimal)
            $es = $entry.Open()
            $src = [IO.File]::OpenRead($f.FullName)
            $src.CopyTo($es)
            $src.Close()
            $es.Close()
        }
    }
    finally {
        $zip.Dispose()
        $fs.Close()
    }
    Write-Host ("== 完成: " + $ZipPath + "  (" + (Get-Item -LiteralPath $ZipPath).Length + " bytes)")
}

function New-KksManifest {
    param([string]$Source, [string]$Dest)

    $text = Get-Content -LiteralPath $Source -Raw -Encoding UTF8
    $text = $text -replace "<guid>KK_DWPBR</guid>", "<guid>KKS_DWPBR</guid>"
    $text = $text -replace "<name>KK_DWPBR</name>", "<name>KKS_DWPBR</name>"
    $text = $text -replace "<version>[^<]*</version>", "<version>$ver</version>"
    if ($text -notmatch "<guid>KKS_DWPBR</guid>") { throw "生成 KKS manifest 失败：没替换到 guid" }
    $dir = Split-Path -Parent $Dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($Dest, $text, (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------- KK / KKS

function Build-KK {
    if (-not $PackOnly) {
        Write-Host "== 打包 KK 着色器资源包 (Unity 5.6.2f1) =="
        Build-Bundle -UnityExe $Unity -Project (Join-Path $root "UnityProject") `
            -Method "BuildDWPBR.Build" `
            -LogPath (Join-Path $root "unity-build.log") `
            -ExpectedBundle (Join-Path $root "abdata\chara\dwpbr.unity3d")
    }
    Pack-Zipmod -Manifest (Join-Path $root "manifest.xml") `
        -BundleFile (Join-Path $root "abdata\chara\dwpbr.unity3d") `
        -Stage (Join-Path $root "out\stage") `
        -ZipPath (Join-Path $root "out\KK_DWPBR_v$ver.zipmod")

    if ($Deploy) {
        Copy-Item -LiteralPath (Join-Path $root "out\KK_DWPBR_v$ver.zipmod") -Destination (Join-Path $KKMods "KK_DWPBR.zipmod") -Force
        Write-Host ("== 已复制到 " + (Join-Path $KKMods "KK_DWPBR.zipmod") + "（重启游戏生效）")
    }
}

function Build-KKS {
    if (-not $PackOnly) {
        Write-Host "== 打包 KKS 着色器资源包 (Unity 2019.4.9f1) =="
        Build-Bundle -UnityExe $UnityKKS -Project (Join-Path $root "UnityProjectKKS") `
            -Method "BuildDWPBR.BuildKKS" `
            -LogPath (Join-Path $root "unity-build-kks.log") `
            -ExpectedBundle (Join-Path $root "abdata_kks\chara\dwpbr.unity3d")
    }
    $manifest = Join-Path $root "out\manifest_kks.xml"
    New-KksManifest -Source (Join-Path $root "manifest.xml") -Dest $manifest

    Pack-Zipmod -Manifest $manifest `
        -BundleFile (Join-Path $root "abdata_kks\chara\dwpbr.unity3d") `
        -Stage (Join-Path $root "out\stage_kks") `
        -ZipPath (Join-Path $root "out\KKS_DWPBR_v$ver.zipmod")

    if ($Deploy) {
        if (-not (Test-Path -LiteralPath $KKSMods)) { throw "找不到 KKS 的 mods 目录: $KKSMods" }
        Copy-Item -LiteralPath (Join-Path $root "out\KKS_DWPBR_v$ver.zipmod") -Destination (Join-Path $KKSMods "KKS_DWPBR.zipmod") -Force
        Write-Host ("== 已复制到 " + (Join-Path $KKSMods "KKS_DWPBR.zipmod") + "（重启游戏生效）")
    }
}

# ---------------------------------------------------------------- 入口

if (-not $PackOnly) {
    & (Join-Path $root "tools\sync.ps1")
}

switch ($Target) {
    "KK"   { Build-KK }
    "KKS"  { Build-KKS }
    "Both" { Build-KK; Build-KKS }
}
