# Legado Windows patch notes

Source package: `flutter_tts` 4.2.5 (MIT, see `LICENSE`).

## 2026-08-03: safe awaited speech completion

The Windows desktop implementation configured by `awaitSpeakCompletion(true)` could call `stop()` before the first `speak()`. Its `speakResult` native pointer is empty in that state, and the upstream code dereferenced it, terminating the Windows process.

This vendored copy only completes a result when one is pending, clears it after completion/cancellation, and catches WinRT synthesis failures to report `speak.onError` to Dart.
