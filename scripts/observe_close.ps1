<#
.SYNOPSIS
Read-only external window/process observation. Does not terminate any process.
.EXAMPLE
pwsh -File scripts/observe_close.ps1 -TargetPid 1234 -DiagnosticDirectory .\logs
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][int]$TargetPid,
    [string]$DiagnosticDirectory = (Join-Path (Get-Location) 'logs'),
    [int[]]$ChildPid = @(),
    [ValidateRange(5,3600)][int]$ObserveSeconds = 120,
    [switch]$RequestClose
)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CloseObservationNative {
  [StructLayout(LayoutKind.Sequential)] public struct Point { public int X; public int Y; }
  [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hwnd);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
  [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
  [DllImport("user32.dll")] static extern bool GetCursorPos(out Point point);
  [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(Point point);
  [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr hwnd, uint flags);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg,
      IntPtr wp, IntPtr lp, uint flags, uint timeout, out IntPtr result);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
  public static bool MouseDown() { return (GetAsyncKeyState(1) & 0x8000) != 0; }
  public static bool OverClose(IntPtr hwnd) {
    Point p;
    if (!GetCursorPos(out p) || GetAncestor(WindowFromPoint(p), 2) != hwnd) return false;
    IntPtr hit;
    long packed = (long)(ushort)p.X | ((long)(ushort)p.Y << 16);
    return SendMessageTimeout(hwnd, 0x84, IntPtr.Zero, new IntPtr(packed), 2, 20, out hit) != IntPtr.Zero
        && hit.ToInt64() == 20;
  }
}
'@
$target = [Diagnostics.Process]::GetProcessById($TargetPid)
# Acquire the process handle before exit; creation time prevents PID reuse ambiguity.
$null = $target.Handle
$createdUtc = $target.StartTime.ToUniversalTime().ToString('o')
$resolvedDirectory = [IO.Path]::GetFullPath($DiagnosticDirectory)
New-Item -ItemType Directory -Path $resolvedDirectory -Force | Out-Null
$observerRun = [guid]::NewGuid().ToString('N')
$outputPath = Join-Path $resolvedDirectory "process-observer-$TargetPid-$observerRun.jsonl"
$writer = [IO.StreamWriter]::new($outputPath, $false, [Text.UTF8Encoding]::new($false))
$writer.AutoFlush = $true
$frequency = [Diagnostics.Stopwatch]::Frequency
$origin = [Diagnostics.Stopwatch]::GetTimestamp()
$window = [IntPtr]::Zero
$inputQpc = $null
$hiddenQpc = $null
$exitQpc = $null
$windowOrderingUnknown = $false
$children = @{}
$nativePath = $null
$script:reportedChildren = [Collections.Generic.HashSet[int]]::new()
$maxPollGapMs = 0.0
$previousPollQpc = $origin
function Write-Observation([string]$EventName, [hashtable]$Fields = @{}) {
    $row = [ordered]@{
        schema = 1; observerRunId = $observerRun; pid = $TargetPid; createdUtc = $createdUtc
        event = $EventName; qpc = [Diagnostics.Stopwatch]::GetTimestamp()
        qpcFrequency = $frequency; utc = [DateTime]::UtcNow.ToString('o'); pollMs = 20
    }
    foreach ($key in $Fields.Keys) { $row[$key] = $Fields[$key] }
    $writer.WriteLine(($row | ConvertTo-Json -Depth 8 -Compress))
}
function Difference-Ms($From, $To) {
    if ($null -eq $From -or $null -eq $To) { return $null }
    return [Math]::Round(($To - $From) * 1000.0 / $frequency, 3)
}
try {
    Write-Observation 'observer_start' @{processName=$target.ProcessName; inputPrecision='polling_not_exact_click'}
    Write-Host "观察 PID $TargetPid；关闭按钮正常点击即可。输出：$outputPath"
    $previousDown = [CloseObservationNative]::MouseDown()
    $lastChildCheck = 0L
    $requested = $false
    while (([Diagnostics.Stopwatch]::GetTimestamp() - $origin) / $frequency -lt $ObserveSeconds) {
        $pollQpc=[Diagnostics.Stopwatch]::GetTimestamp()
        $maxPollGapMs=[Math]::Max($maxPollGapMs,($pollQpc-$previousPollQpc)*1000.0/$frequency)
        $previousPollQpc=$pollQpc
        # Child discovery is a read-only best effort; restricted CIM is explicitly unknown.
        $now = [Diagnostics.Stopwatch]::GetTimestamp()
        if ($lastChildCheck -eq 0) {
            $lastChildCheck = $now
            $ids = @($ChildPid)
            if (-not $target.HasExited) {
                try { $ids += @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$TargetPid" -ErrorAction Stop | Select-Object -ExpandProperty ProcessId) }
                catch { if (-not $script:cimReported) { Write-Observation 'child_discovery' @{result='unavailable'; errorType=$_.Exception.GetType().Name}; $script:cimReported=$true } }
            }
            foreach ($childId in $ids) {
                if ($children.ContainsKey([int]$childId)) { continue }
                try {
                    $child = [Diagnostics.Process]::GetProcessById($childId); $null=$child.Handle
                    $children[[int]$childId]=$child
                    Write-Observation 'child_observed' @{childPid=$childId; childCreatedUtc=$child.StartTime.ToUniversalTime().ToString('o')}
                } catch { Write-Observation 'child_observed' @{childPid=$childId; result='already_exited_or_unavailable'} }
            }
        }
        if ($window -eq [IntPtr]::Zero -and -not $target.HasExited) {
            $target.Refresh()
            if ($target.MainWindowHandle -ne [IntPtr]::Zero -and
                [CloseObservationNative]::IsWindowVisible($target.MainWindowHandle)) {
                $window = $target.MainWindowHandle
                Write-Observation 'window_visible' @{hwnd=$window.ToInt64()}
            }
        }
        if ($window -ne [IntPtr]::Zero) {
            $down = [CloseObservationNative]::MouseDown()
            if ($null -eq $inputQpc -and $down -and -not $previousDown -and
                [CloseObservationNative]::OverClose($window)) {
                $inputQpc = [Diagnostics.Stopwatch]::GetTimestamp()
                Write-Observation 'close_input_observed' @{source='caption_mouse_poll'; inputQpc=$inputQpc}
            }
            $previousDown = $down
            if ($RequestClose -and -not $requested) {
                $requested = $true
                $inputQpc = [Diagnostics.Stopwatch]::GetTimestamp()
                $posted = [CloseObservationNative]::PostMessage($window,0x10,[IntPtr]::Zero,[IntPtr]::Zero)
                Write-Observation 'close_requested' @{source='observer_wm_close_not_mouse'; posted=$posted; inputQpc=$inputQpc}
            }
            if ($null -eq $hiddenQpc -and -not [CloseObservationNative]::IsWindowVisible($window)) {
                $hiddenQpc = [Diagnostics.Stopwatch]::GetTimestamp()
                Write-Observation 'window_no_longer_visible' @{hwnd=$window.ToInt64(); stillExists=[CloseObservationNative]::IsWindow($window)}
            }
        }
        foreach ($child in @($children.Values)) {
            if ($child.HasExited -and -not $script:reportedChildren.Contains($child.Id)) {
                $null=$script:reportedChildren.Add($child.Id)
                Write-Observation 'child_process_exit_observed' @{childPid=$child.Id; exitCode=$child.ExitCode}
            }
        }
        if ($target.WaitForExit(20)) {
            if ($null -eq $exitQpc) {
                $exitQpc=[Diagnostics.Stopwatch]::GetTimestamp()
                $maxPollGapMs=[Math]::Max($maxPollGapMs,($exitQpc-$previousPollQpc)*1000.0/$frequency)
                Write-Observation 'process_exit_observed' @{exitCode=$target.ExitCode; exitQpc=$exitQpc}
                if ($window -ne [IntPtr]::Zero -and $null -eq $hiddenQpc -and -not [CloseObservationNative]::IsWindowVisible($window)) {
                    $hiddenQpc=$exitQpc
                    $windowOrderingUnknown=$true
                    Write-Observation 'window_gone_at_exit_observation' @{ordering='within_poll_unknown'}
                }
            }
            if (@($children.Values | Where-Object { -not $_.HasExited }).Count -eq 0) { break }
            Start-Sleep -Milliseconds 20
        }
    }
    $nativeFile = Get-ChildItem -LiteralPath $resolvedDirectory -Filter "close-diagnostic-$TargetPid-*.jsonl" |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $nativeCloseId=$null; $nativeRunId=$null
    if ($nativeFile) {
        $nativePath=$nativeFile.FullName
        foreach ($line in Get-Content -Encoding UTF8 -LiteralPath $nativePath) {
            try { $entry=$line | ConvertFrom-Json; $nativeRunId=$entry.runId; if($entry.closeId){$nativeCloseId=$entry.closeId} } catch { }
        }
    }
    Write-Observation 'observation_end' @{
        runId=$nativeRunId; closeId=$nativeCloseId
        result=$(if($null -eq $exitQpc){'process_still_present_at_deadline'}else{'exit_observed'})
        inputToWindowMs=$(if($windowOrderingUnknown){$null}else{Difference-Ms $inputQpc $hiddenQpc})
        inputToWindowUpperBoundMs=$(if($windowOrderingUnknown){Difference-Ms $inputQpc $exitQpc}else{$null})
        inputToProcessMs=(Difference-Ms $inputQpc $exitQpc)
        windowToProcessMs=$(if($windowOrderingUnknown){$null}else{Difference-Ms $hiddenQpc $exitQpc})
        windowOrderingUnknown=$windowOrderingUnknown
        inputUnknown=($null -eq $inputQpc)
        maxPollGapMs=$maxPollGapMs
        childDiscovery='initial_snapshot_plus_explicit_pids_only'
        liveChildPids=@($children.Values | Where-Object { -not $_.HasExited } | ForEach-Object Id)
    }
    Write-Host "观察结束：$outputPath（poll=20ms；未捕获输入则点击耗时为 null）"
} finally {
    $writer.Dispose()
    $target.Dispose()
    foreach($child in $children.Values){$child.Dispose()}
}
