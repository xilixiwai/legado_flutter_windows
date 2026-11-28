#include "native_window_theme.h"
#include <dwmapi.h>

bool UsesFullWindowClient(HWND window, bool enabled) {
  return enabled && window && !IsZoomed(window) &&
      (GetWindowLongPtr(window, GWL_STYLE) & WS_THICKFRAME) != 0;
}

bool NativeWindowShape::Update(HWND window, bool enabled) {
  if (!window || IsIconic(window)) return true;
  RECT bounds{};
  if (!GetWindowRect(window, &bounds)) return false;
  const int width = bounds.right - bounds.left;
  const int height = bounds.bottom - bounds.top;
  const UINT dpi = GetDpiForWindow(window);
  // window_manager removes THICKFRAME in fullscreen. Zoomed windows should
  // fill their work area, without rounded regions clipping the taskbar edge.
  const bool rounded = UsesFullWindowClient(window, enabled);
  if (width_ == width && height_ == height && dpi_ == dpi && rounded_ == rounded) return true;
  const int radius = MulDiv(24, dpi ? dpi : 96, 96);
  HRGN region = rounded ? CreateRoundRectRgn(0, 0, width + 1, height + 1,
                                           radius * 2, radius * 2) : nullptr;
  if (rounded && !region) return false;
  // Set the cache first: synchronous WINDOWPOS/WM_SIZE must be a no-op.
  width_ = width; height_ = height; dpi_ = dpi; rounded_ = rounded;
  if (SetWindowRgn(window, region, TRUE) == 0) {
    if (region) DeleteObject(region);
    width_ = -1;
    return false;
  }
  // Windows owns a successful region. Do not delete it here.
  return true;
}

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
  constexpr COLORREF kNoBorder = 0xfffffffe;
  const COLORREF border = system_contrast ? kDefault :
      (colors.custom_frame ? kNoBorder : colors.border);
  const auto border_result = DwmSetWindowAttribute(window, 34, &border, sizeof(border));
  const auto caption_result = DwmSetWindowAttribute(window, 35, &caption, sizeof(caption));
  const auto text_result = DwmSetWindowAttribute(window, 36, &text, sizeof(text));
  RedrawWindow(window, nullptr, nullptr, RDW_INVALIDATE | RDW_FRAME);
  return {SUCCEEDED(dark_result), SUCCEEDED(border_result) &&
          SUCCEEDED(caption_result) && SUCCEEDED(text_result)};
}
