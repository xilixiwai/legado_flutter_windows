$ErrorActionPreference = 'Stop'
$worktree = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$runtime = Join-Path $worktree 'build/subscription-import-development/sandbox'
$exe = Join-Path $worktree 'build/subscription-import-development/release/legado_windows.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) {
    throw 'Build the isolated subscription import development EXE first.'
}
New-Item -ItemType Directory -Force -Path $runtime,(Join-Path $runtime 'preferences') | Out-Null
# Reuse the existing production-app storage isolation entry, not a copy of main.
$marker = Join-Path $runtime '.epub-development-sandbox'
if (!(Test-Path -LiteralPath $marker)) {
    Set-Content -LiteralPath $marker -Value 'Subscription import acceptance sandbox only' -Encoding utf8NoBOM
}
$preferences = Join-Path $runtime 'preferences/shared_preferences.json'
if (!(Test-Path -LiteralPath $preferences)) {
    Set-Content -LiteralPath $preferences -Value '{"flutter.app_visual_profile":"optical","flutter.app_dark_mode":false}' -Encoding utf8NoBOM
}
$process = Start-Process -FilePath $exe -WorkingDirectory $runtime -WindowStyle Hidden -PassThru
Write-Output "Development process: $($process.Id)"
Write-Output "Sandbox: $runtime"
