[CmdletBinding()]
param(
  [string]$ExecutablePath
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
  $scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
  $ExecutablePath = Join-Path $scriptDirectory '..\build\windows\x64\runner\Debug\legado_overlay_poc.exe'
}
$resolvedExecutable = [IO.Path]::GetFullPath($ExecutablePath)
if (-not (Test-Path -LiteralPath $resolvedExecutable)) {
  throw "Native overlay POC executable was not found: $resolvedExecutable"
}

$process = Start-Process -FilePath $resolvedExecutable -ArgumentList '--managed' -WindowStyle Hidden -PassThru
$pipe = $null
$writer = $null
$reader = $null
try {
  $pipe = [System.IO.Pipes.NamedPipeClientStream]::new(
    '.',
    'legado_overlay_poc_v1',
    [System.IO.Pipes.PipeDirection]::InOut
  )
  $pipe.Connect(5000)

  $utf8 = [System.Text.UTF8Encoding]::new($false)
  $writer = [System.IO.StreamWriter]::new($pipe, $utf8, 1024, $true)
  $reader = [System.IO.StreamReader]::new($pipe, $utf8, $false, 1024, $true)
  $writer.AutoFlush = $true

  $writer.WriteLine('{"version":1,"type":"hello","requestId":"hello-smoke"}')
  $ready = $reader.ReadLine()
  if ($ready -notmatch '"type":"ready"' -or $ready -notmatch '"requestId":"hello-smoke"') {
    throw "Unexpected hello response: $ready"
  }

  $writer.WriteLine('{"version":1,"type":"notSupported","requestId":"error-smoke"}')
  $pipeError = $reader.ReadLine()
  if ($pipeError -notmatch '"type":"error"' -or $pipeError -notmatch '"code":"unknown_type"') {
    throw "Unexpected unknown-type response: $pipeError"
  }

  $writer.WriteLine('{"version":1,"type":"lyrics","requestId":"lyrics-smoke","currentIndex":12,"lines":[{"index":11,"text":"Previous context"},{"index":12,"text":"Current highlighted line"},{"index":13,"text":"Next context"}]}')
  $writer.WriteLine('{"version":1,"type":"style","requestId":"style-smoke","style":{"fontSize":32,"alwaysOnTop":true}}')
  $writer.WriteLine('{"version":1,"type":"shutdown","requestId":"shutdown-smoke"}')

  if (-not $process.WaitForExit(5000)) {
    throw 'Native overlay POC did not exit after shutdown.'
  }
  if ($process.ExitCode -ne 0) {
    throw "Native overlay POC returned exit code $($process.ExitCode)."
  }

  Write-Output 'Native overlay IPC smoke test passed.'
} finally {
  if ($reader -ne $null) { $reader.Dispose() }
  if ($writer -ne $null) { $writer.Dispose() }
  if ($pipe -ne $null) { $pipe.Dispose() }
  if (-not $process.HasExited) {
    Stop-Process -Id $process.Id -Force
  }
}