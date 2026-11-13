param([Parameter(ValueFromRemainingArguments=$true)][string[]]$FlutterArguments)
$ErrorActionPreference = 'Stop'
$worktree = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$tooling = Join-Path $worktree 'build/liquid-integration-preflight'
$pubCache = if ($env:PUB_CACHE) { $env:PUB_CACHE } else { Join-Path $env:LOCALAPPDATA 'Pub/Cache' }
$env:APPDATA = Join-Path $tooling 'Roaming'
$env:LOCALAPPDATA = Join-Path $tooling 'Local'
$env:PUB_CACHE = $pubCache
$env:DART_SUPPRESS_ANALYTICS = 'true'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CI = 'true'
$workspace = Split-Path (Split-Path $worktree -Parent) -Parent
$env:PATH = "$worktree;$workspace;" + $env:PATH
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
Push-Location $worktree
try {
    & flutter --suppress-analytics @FlutterArguments
    exit $LASTEXITCODE
} finally { Pop-Location }
