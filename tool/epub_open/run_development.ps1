param([string]$Sample)
$ErrorActionPreference = 'Stop'
$worktree = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$runtime = Join-Path $worktree 'build/epub-open-development/sandbox'
$exe = Join-Path $worktree 'build/epub-open-development/release/legado_windows.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) {
    throw 'Build the EPUB development entry first.'
}
New-Item -ItemType Directory -Force -Path $runtime,(Join-Path $runtime 'preferences') | Out-Null
$marker = Join-Path $runtime '.epub-development-sandbox'
if (!(Test-Path -LiteralPath $marker)) {
    Set-Content -LiteralPath $marker -Value 'EPUB performance acceptance sandbox only' -Encoding utf8NoBOM
}
$preferences = Join-Path $runtime 'preferences/shared_preferences.json'
if (!(Test-Path -LiteralPath $preferences)) {
    Set-Content -LiteralPath $preferences -Value '{"flutter.app_visual_profile":"optical","flutter.app_dark_mode":false}' -Encoding utf8NoBOM
}
$launch = @{ FilePath=$exe; WorkingDirectory=$runtime; WindowStyle='Hidden'; PassThru=$true }
if ($Sample) {
    $source = (Resolve-Path -LiteralPath $Sample).Path
    if ([IO.Path]::GetExtension($source) -ine '.epub') { throw 'Sample must be an EPUB.' }
    $launch.ArgumentList = '"' + $source + '"'
}
$process = Start-Process @launch
Write-Output "Development process: $($process.Id)"
Write-Output "Sandbox: $runtime"
