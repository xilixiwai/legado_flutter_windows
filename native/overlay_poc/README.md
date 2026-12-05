# Native overlay companion

This directory contains the production Win32 listening overlay described in `docs/adr/ADR-0001-native-overlay-companion.md`.

The companion is launched by Flutter, receives TTS context and style through IPC, and uses a per-pixel layered window so native Windows hit testing and composition own moving, resizing, transparency, and high-DPI behavior.

## Build

Run a normal Windows debug build from the repository root:

```powershell
flutter build windows --debug
```

The POC target is built with the existing Windows C++ project. The executable is produced under the generated Windows build directory as `legado_overlay_poc.exe`; its exact subdirectory depends on the local CMake generator.

## Reader integration

The production reader launches this executable with `--managed`. In that mode the native window starts hidden, Flutter connects through the current-user named pipe, sends the actual TTS lyric context and style, then sends `show`. The old Flutter child window is no longer used as a user-facing overlay or automatic fallback.

The companion process is installed beside `legado_windows.exe`. If startup or IPC fails, the reader logs the failure and continues TTS without opening the obsolete overlay.

The compact toolbar/drag strip and resize border remain interactive. While the
pointer is over the lyric body, the window combines transparent hit testing
with the Win32 transparent extended style so clicks can reach applications in
other processes; moving to the toolbar, border, or Settings restores normal
interaction.

## Diagnostics

The native companion writes a bounded diagnostic log to `%LOCALAPPDATA%\LegadoWindows\overlay_native.log`. It records process lifecycle stages, normal close reasons, startup failures, and unhandled Windows exception codes. The file rotates when it exceeds 1 MiB, and Flutter includes its path when the companion exits unexpectedly.

Flutter runtime diagnostics are written to `logs/legado-runtime.log` beside the application working directory. The active runtime log is capped at 2 MiB and keeps only one `legado-runtime.previous.log` generation, so neither diagnostic stream grows permanently.

## IPC

The companion starts a current-user-only duplex named pipe at `\\.\pipe\legado_overlay_poc_v1`. It uses UTF-8 JSON Lines and validates protocol version `1`, `requestId`, and supported message types.

Supported inbound messages are `hello`, `show`, `hide`, `lyrics`, `style`, `playback`, and `shutdown`. The managed overlay applies lyric context plus font size, background opacity (0–100%), line height, bold/italic, alignment, text-color mode, and always-on-top state. The legacy `opacity` field is a background-only alias; explicit `backgroundOpacity` takes precedence. Reading text and window alpha are fixed at 255; legacy `contentOpacity` is ignored and reported as 1.0. Glyph outlines and hover controls remain readable at 0% background. Native actions and style changes are returned through stdout JSON Lines while the command pipe remains write-only for the Flutter client.

Use this PowerShell sample after starting `legado_overlay_poc.exe`:

```powershell
$pipe = [System.IO.Pipes.NamedPipeClientStream]::new('.', 'legado_overlay_poc_v1', [System.IO.Pipes.PipeDirection]::InOut)
$pipe.Connect(3000)
$utf8 = [System.Text.UTF8Encoding]::new($false)
$writer = [System.IO.StreamWriter]::new($pipe, $utf8, 1024, $true)
$reader = [System.IO.StreamReader]::new($pipe, $utf8, $false, 1024, $true)
$writer.AutoFlush = $true
$writer.WriteLine('{"version":1,"type":"hello","requestId":"hello-1"}')
$reader.ReadLine()
$writer.WriteLine('{"version":1,"type":"lyrics","requestId":"lyrics-1","currentIndex":12,"lines":[{"index":11,"text":"Previous context"},{"index":12,"text":"Current highlighted line"},{"index":13,"text":"Next context"}]}')
$writer.WriteLine('{"version":1,"type":"style","requestId":"style-1","style":{"fontSize":32,"alwaysOnTop":true}}')
```

## Automated IPC smoke test

After a Windows Debug build, run:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test_native_overlay_poc.ps1
```

The script starts only the hidden POC executable, verifies `ready` and `unknown_type` responses, sends lyrics and style messages, then checks that `shutdown` exits with code `0`. It does not run the Flutter application or access application data.
## Manual checks

- Drag the top toolbar for 30 seconds. The window should follow the pointer without a white or black backing surface.
- Drag the lower-right corner to resize. The amount of surrounding context should change with height.
- Click through the lyric body and confirm the application behind it receives the click; then confirm the top control strip, resize border, and Settings panel still respond.
- Press `F` to toggle always-on-top, `+`/`-` to change font size, and `H` to move the highlighted demo line.
- Send the sample IPC messages and confirm the named-pipe response plus current-line highlight.
- Close and reopen the POC. Its frame and always-on-top state should be restored.
- Move the POC between monitors configured at 100%, 125%, 150%, and 200% scaling.

The production reader uses managed mode; the standalone demo and self-test flags remain available for native rendering, action-routing, and stress verification.
