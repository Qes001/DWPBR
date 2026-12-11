param([string]$Unity = 'E:\Unity\5.6.2f1\Editor\Unity.exe', [string]$Project = 'E:\Dowond\013\UnityProject')

$log = 'E:\Dowond\013\unity-preview.log'
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

$p = Start-Process -FilePath $Unity -PassThru -Wait -ArgumentList @(
    '-quit', '-batchmode',
    '-projectPath', $Project,
    '-executeMethod', 'PreviewDWPBR.Run',
    '-logFile', $log
)
Write-Output ('unity exit = ' + $p.ExitCode)

if (Test-Path -LiteralPath $log) {
    $lines = Get-Content -LiteralPath $log -Encoding UTF8
    Write-Output '--- 末尾 ---'
    $lines | Select-Object -Last 30
}
Get-ChildItem -LiteralPath 'E:\Dowond\013\preview' | Select-Object Name, LastWriteTime | Format-Table -AutoSize
