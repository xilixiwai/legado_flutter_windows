param([Parameter(ValueFromRemainingArguments=$true)][string[]]$FlutterArguments)
$ErrorActionPreference = 'Stop'
$studyRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$env:APPDATA = Join-Path $studyRoot 'build\liquid-study\sandbox\Roaming'
$env:LOCALAPPDATA = Join-Path $studyRoot 'build\liquid-study\sandbox\Local'
$env:DART_SUPPRESS_ANALYTICS = 'true'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CI = 'true'
$env:PUB_CACHE = 'C:\Users\yao\AppData\Local\Pub\Cache'
$env:PATH = "$studyRoot;E:\AI\AiCoding\legado_windows;D:\software\Git\bin;" + $env:PATH
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
Push-Location $studyRoot
try {
  & 'D:\flutter\bin\flutter.bat' --suppress-analytics @FlutterArguments
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
