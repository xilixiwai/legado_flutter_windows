param([switch]$ResetAppearance, [ValidateSet('save','restore','window')][string]$Verify, [switch]$DesktopCheck)
$ErrorActionPreference = 'Stop'
$developmentRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$runtime = Join-Path $developmentRoot 'build/optical-controls/native-sandbox'
$executable = Join-Path $developmentRoot 'build/optical-controls/native-release/legado_windows.exe'
if (!(Test-Path -LiteralPath $executable)) { throw 'Build the moon_hidden_sea isolated entrypoint first.' }
if (!(Test-Path -LiteralPath (Join-Path $runtime '.liquid-integration-sandbox'))) { throw 'Existing isolated runtime marker is required.' }
$preferences = Join-Path $runtime 'preferences/shared_preferences.json'
if ($ResetAppearance -or !(Test-Path -LiteralPath $preferences)) {
  $values = if (Test-Path -LiteralPath $preferences) { Get-Content -LiteralPath $preferences -Raw | ConvertFrom-Json -AsHashtable } else { @{} }
  $values['flutter.app_visual_profile'] = 'moonHiddenSea'
  $values['flutter.app_dark_mode'] = $false
  $values['flutter.bookshelf_grid_columns'] = 6
  $values['flutter.app_background_preferences_v1'] = '{"backgroundId":"moon_lake","userImagePath":null,"fit":"cover","dim":0.15}'
  $values | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $preferences -Encoding utf8NoBOM
}
$launch = @{FilePath=$executable;WorkingDirectory=$runtime;WindowStyle='Hidden';PassThru=$true}
if ($Verify) { $launch.ArgumentList = "--verify-moon-$Verify" }
elseif ($DesktopCheck) { $launch.ArgumentList = '--desktop-check' }
$process = Start-Process @launch
if ($Verify) {
  if (!$process.WaitForExit(45000)) { throw 'Verification did not finish within 45 seconds; inspect the process.' }
  if ($process.ExitCode -ne 0) { throw "Sandbox verification failed: $($process.ExitCode)" }
  $result = Join-Path $runtime "evidence/moon/$Verify.json"
  $errorResult = Join-Path $runtime "evidence/moon/$Verify-error.txt"
  if (!(Test-Path -LiteralPath $result) -or (Get-Item -LiteralPath $result).LastWriteTime -lt $process.StartTime -or ((Test-Path -LiteralPath $errorResult) -and (Get-Item -LiteralPath $errorResult).LastWriteTime -ge $process.StartTime)) {
    throw 'Verification did not produce a successful fresh result.'
  }
  if ((Get-Content -LiteralPath $result -Raw | ConvertFrom-Json).passed -ne $true) { throw 'Verification result did not pass.' }
}
Write-Output "Development process: $($process.Id)"
Write-Output "Sandbox: $runtime"
