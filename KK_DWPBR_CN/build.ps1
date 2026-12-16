param(
    [string]$GameRoot = "E:\game\GDAkk\Koikatu",
    [string]$OutName = "",
    [switch]$Deploy
)

# NOTE: keep this file ASCII-only (Windows PowerShell 5.1 reads BOM-less .ps1 as ANSI).

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = "C:\Windows\Microsoft.NET\Framework64\v3.5\csc.exe"
if (-not (Test-Path $csc)) { $csc = "C:\Windows\Microsoft.NET\Framework\v3.5\csc.exe" }
if (-not (Test-Path $csc)) { throw ".NET 3.5 csc.exe not found" }

# KK uses Koikatu_Data, KKS uses KoikatsuSunshine_Data
$managed = Join-Path $GameRoot "Koikatu_Data\Managed"
if (-not (Test-Path $managed)) { $managed = Join-Path $GameRoot "KoikatsuSunshine_Data\Managed" }
if (-not (Test-Path $managed)) { throw "managed dir not found under $GameRoot" }

$core = Join-Path $GameRoot "BepInEx\core"
$refs = @()
# KK: single UnityEngine.dll; KKS: UnityEngine.dll facade + CoreModule
foreach ($name in @("UnityEngine.dll", "UnityEngine.CoreModule.dll")) {
    $p = Join-Path $managed $name
    if (Test-Path $p) { $refs += $p }
}
$refs += (Join-Path $core "BepInEx.dll")
$refs += (Join-Path $core "0Harmony.dll")
foreach ($r in $refs) { if (-not (Test-Path $r)) { throw "missing reference: $r" } }

if (-not $OutName) {
    # decide by the data folder we actually found, not by the install path (KKS repacks are named inconsistently)
    if ($managed -match 'KoikatsuSunshine_Data') { $OutName = "KKS_DWPBR_CN.dll" } else { $OutName = "KK_DWPBR_CN.dll" }
}

$outDir = Join-Path $root "out"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$dll = Join-Path $outDir $OutName

$args = @("/nologo", "/target:library", "/platform:anycpu", "/optimize+", "/out:$dll")
foreach ($r in $refs) { $args += "/r:$r" }
$args += (Join-Path $root "DWPBRChineseLabels.cs")

& $csc $args
if ($LASTEXITCODE -ne 0) { throw "compile failed: $LASTEXITCODE" }
Write-Host ("built: " + $dll + " (" + (Get-Item $dll).Length + " bytes)")

if ($Deploy) {
    $dstDir = Join-Path $GameRoot "BepInEx\plugins\MUSE"
    New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
    Copy-Item -LiteralPath $dll -Destination $dstDir -Force
    Write-Host ("deployed: " + (Join-Path $dstDir $OutName))
}
