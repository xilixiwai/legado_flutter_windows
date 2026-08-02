# Native overlay POC

This directory contains an isolated Win32 proof of concept for the listening overlay described in `docs/adr/ADR-0001-native-overlay-companion.md`.

It is deliberately not wired into Flutter, TTS, user preferences, or application packaging. The executable uses a per-pixel layered window and Windows non-client hit testing so the operating system, rather than a Flutter pointer loop, owns moving and resizing.

## Build

Run a normal Windows debug build from the repository root:

```powershell
flutter build windows --debug
```

The POC target is built with the existing Windows C++ project. The executable is produced under the generated Windows build directory as `legado_overlay_poc.exe`; its exact subdirectory depends on the local CMake generator.

## Manual checks

- Drag the top toolbar for 30 seconds. The window should follow the pointer without a white or black backing surface.
- Drag the lower-right corner to resize. The amount of surrounding context should change with height.
- Press `F` to toggle always-on-top, `+`/`-` to change font size, and `H` to move the highlighted demo line.
- Close and reopen the POC. Its frame and always-on-top state should be restored.
- Move the POC between monitors configured at 100%, 125%, 150%, and 200% scaling.

This POC intentionally does not implement IPC. Adding named-pipe JSON Lines is the second POC stage, after the window behavior passes manual verification.