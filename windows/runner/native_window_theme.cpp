#include "native_window_theme.h"
#include <dwmapi.h>

NativeFrameThemeResult ApplyNativeWindowTheme(
    HWND window, const NativeFrameColors& colors) {
  HIGHCONTRAST high_contrast{};
  high_contrast.cbSize = sizeof(high_contrast);
  const bool system_contrast =
      SystemParametersInfo(SPI_GETHIGHCONTRAST, sizeof(high_contrast),
                           &high_contrast, 0) &&
      (high_contrast.dwFlags & HCF_HIGHCONTRASTON);
  BOOL dark = colors.dark && !system_contrast;
  // 20 is DWMWA_USE_IMMERSIVE_DARK_MODE; older Windows 10 used 19.
  auto dark_result = DwmSetWindowAttribute(window, 20, &dark, sizeof(dark));
  if (FAILED(dark_result)) {
    dark_result = DwmSetWindowAttribute(window, 19, &dark, sizeof(dark));
  }
  // Windows 11: border=34, caption=35, text=36. Use SDK-independent values
  // so builds also work with older installed Windows SDK headers.
  constexpr COLORREF kDefault = 0xffffffff;
  const COLORREF caption = system_contrast ? kDefault : colors.caption;
  const COLORREF text = system_contrast ? kDefault : colors.text;
  const COLORREF border = system_contrast ? kDefault : colors.border;
  const auto border_result = DwmSetWindowAttribute(window, 34, &border, sizeof(border));
  const auto caption_result = DwmSetWindowAttribute(window, 35, &caption, sizeof(caption));
  const auto text_result = DwmSetWindowAttribute(window, 36, &text, sizeof(text));
  RedrawWindow(window, nullptr, nullptr, RDW_INVALIDATE | RDW_FRAME);
  return {SUCCEEDED(dark_result), SUCCEEDED(border_result) &&
          SUCCEEDED(caption_result) && SUCCEEDED(text_result)};
}
