param([switch]$ResetAppearance, [ValidateSet('save','restore','fixture','drawer')][string]$Verify)
$ErrorActionPreference = 'Stop'
$worktree = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$runtime = Join-Path $worktree 'build/optical-final/native-sandbox'
$exe = Join-Path $worktree 'build/optical-final/native-release/legado_windows.exe'
if (!(Test-Path -LiteralPath $exe)) { throw 'Build the isolated optical controls EXE first.' }
New-Item -ItemType Directory -Force -Path $runtime,(Join-Path $runtime 'preferences') | Out-Null
$marker = Join-Path $runtime '.liquid-integration-sandbox'
if (!(Test-Path -LiteralPath $marker)) { Set-Content -LiteralPath $marker -Value 'Optical final development fixtures only' -Encoding utf8 }
$fixtureTarget = Join-Path $runtime 'fixtures'
if (!(Test-Path -LiteralPath $fixtureTarget)) {
  Copy-Item -LiteralPath (Join-Path $worktree 'tool/liquid_study/fixtures') -Destination $fixtureTarget -Recurse
}
$preferences = Join-Path $runtime 'preferences/shared_preferences.json'
if ($ResetAppearance -or !(Test-Path -LiteralPath $preferences)) {
  Set-Content -LiteralPath $preferences -Encoding utf8NoBOM -Value '{"flutter.app_visual_profile":"optical","flutter.app_dark_mode":false,"flutter.bookshelf_grid_columns":6,"flutter.bookshelf_sort_mode":0}'
}
$launch = @{ FilePath=$exe; WorkingDirectory=$runtime; WindowStyle='Hidden'; PassThru=$true }
if ($Verify) { $launch.ArgumentList = "--verify-$Verify" }
$process = Start-Process @launch
if ($Verify) {
  if (!$process.WaitForExit(60000)) { throw 'Sandbox verification has not exited after 60s; inspect the process.' }
  if ($process.ExitCode -ne 0) { throw "Sandbox verification failed: $($process.ExitCode)" }
}
Write-Output "Development process: $($process.Id)"
Write-Output "Sandbox: $runtime"
