#ifndef RUNNER_NATIVE_WINDOW_THEME_H_
#define RUNNER_NATIVE_WINDOW_THEME_H_
#include <windows.h>

struct NativeFrameColors {
  bool dark;
  COLORREF caption;
  COLORREF text;
  COLORREF border;
  bool custom_frame = false;
};

struct NativeFrameThemeResult {
  bool dark_applied;
  bool colors_applied;
};

// Unsupported DWM attributes are harmless: Windows 10 retains its own colors
// while still receiving the dark/light preference. No nonclient hit testing,
// window styles, or system-wide theme settings are changed.
NativeFrameThemeResult ApplyNativeWindowTheme(
    HWND window, const NativeFrameColors& colors);

// Moon paints its ordinary frame in Flutter; zoomed/fullscreen use the plugin.
bool UsesFullWindowClient(HWND window, bool enabled);

// Per-window shape cache; SetWindowRgn itself can send more size messages.
// Ordinary profiles and maximized/fullscreen windows retain the system region.
class NativeWindowShape {
 public:
  bool Update(HWND window, bool enabled);
 private:
  int width_ = -1, height_ = -1;
  UINT dpi_ = 0;
  bool rounded_ = false;
};
#endif
