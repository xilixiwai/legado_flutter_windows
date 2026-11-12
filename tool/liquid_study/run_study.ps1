param([switch]$CaptureAll)
$ErrorActionPreference = 'Stop'
$studyRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$exe = Join-Path $studyRoot 'build/windows/x64/runner/Release/legado_windows.exe'
if (!(Test-Path -LiteralPath $exe)) {
    throw 'Build the isolated study entry point first; see README.md.'
}
$oldRoaming = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
try {
    $env:APPDATA = Join-Path $studyRoot 'build/liquid-study/sandbox/Roaming'
    $env:LOCALAPPDATA = Join-Path $studyRoot 'build/liquid-study/sandbox/Local'
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $launch = @{FilePath=$exe; WorkingDirectory=$studyRoot; WindowStyle='Hidden'; PassThru=$true}
    if ($CaptureAll) { $launch.ArgumentList = '--capture-all' }
    $process = Start-Process @launch
    Write-Output "Isolated Liquid study process: $($process.Id)"
} finally {
    $env:APPDATA = $oldRoaming
    $env:LOCALAPPDATA = $oldLocal
}
