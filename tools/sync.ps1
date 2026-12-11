# 把 shader/ 与 editor/ 下的源码同步到两个打包工程
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$shaderSrc = Join-Path $root 'shader'
$editorSrc = Join-Path $root 'editor'

foreach ($proj in @('UnityProject', 'UnityProjectKKS')) {
    $dstShader = Join-Path $root (Join-Path $proj 'Assets\Shaders')
    $dstEditor = Join-Path $root (Join-Path $proj 'Assets\Editor')
    New-Item -ItemType Directory -Path $dstShader -Force | Out-Null
    New-Item -ItemType Directory -Path $dstEditor -Force | Out-Null

    Get-ChildItem -LiteralPath $shaderSrc -File | Where-Object { $_.Extension -in '.shader', '.cginc' } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $dstShader -Force
    }
    Get-ChildItem -LiteralPath $editorSrc -File -Filter *.cs | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $dstEditor -Force
    }
    Write-Output ('synced ' + $proj)
}

Write-Output ('shader 文件: ' + ((Get-ChildItem -LiteralPath (Join-Path $root 'UnityProject\Assets\Shaders') -Name) -join ', '))
