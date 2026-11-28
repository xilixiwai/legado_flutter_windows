#include "../../windows/runner/native_window_theme.h"
#include <dwmapi.h>
#include <iostream>

// Native API regression on an owned, hidden test window. This does not replace
// visual verification of the actual Flutter window or alter system preferences.
int main() {
  const auto instance = GetModuleHandle(nullptr);
  WNDCLASS wc{};
  wc.lpfnWndProc = DefWindowProc;
  wc.hInstance = instance;
  wc.lpszClassName = L"LegadoFrameThemeTest";
  if (!RegisterClass(&wc)) return 1;
  HWND window = CreateWindow(wc.lpszClassName, L"Frame test",
      WS_OVERLAPPEDWINDOW, 0, 0, 640, 480, nullptr, nullptr, instance, nullptr);
  if (!window) return 2;
  const LONG_PTR style = GetWindowLongPtr(window, GWL_STYLE);
  const LONG_PTR ex_style = GetWindowLongPtr(window, GWL_EXSTYLE);
  HIGHCONTRAST contrast{};
  contrast.cbSize = sizeof(contrast);
  SystemParametersInfo(SPI_GETHIGHCONTRAST, sizeof(contrast), &contrast, 0);
  const bool high_contrast = (contrast.dwFlags & HCF_HIGHCONTRASTON) != 0;
  int checked = 0;
  int unsupported = 0;
  int failures = 0;
  for (const auto& colors : {
      NativeFrameColors{false, RGB(218, 233, 242), RGB(20, 30, 40), RGB(218, 233, 242)},
      NativeFrameColors{true, RGB(23, 46, 66), RGB(235, 240, 245), RGB(23, 46, 66)},
      NativeFrameColors{false, RGB(241, 240, 237), RGB(30, 29, 35), RGB(241, 240, 237)}}) {
    const auto applied = ApplyNativeWindowTheme(window, colors);
    // Caption/text/border support DwmSetWindowAttribute only; a failed Get is
    // not evidence that setting the colors failed. Report the actual setters.
    if (applied.colors_applied) ++checked; else ++unsupported;
    if (applied.dark_applied) ++checked; else ++unsupported;
    BOOL dark = FALSE;
    auto hr = DwmGetWindowAttribute(window, 20, &dark, sizeof(dark));
    if (FAILED(hr)) hr = DwmGetWindowAttribute(window, 19, &dark, sizeof(dark));
    if (SUCCEEDED(hr)) {
      ++checked;
      if (!!dark != (colors.dark && !high_contrast)) ++failures;
    } else {
      ++unsupported;
    }
    if (GetWindowLongPtr(window, GWL_STYLE) != style ||
        GetWindowLongPtr(window, GWL_EXSTYLE) != ex_style) ++failures;
  }
  NativeWindowShape shape;
  HRGN region = CreateRectRgn(0, 0, 0, 0);
  if (!shape.Update(window, true) || GetWindowRgn(window, region) == ERROR ||
      PtInRegion(region, 0, 0) || !PtInRegion(region, 320, 240)) ++failures;
  RECT first{};
  GetRgnBox(region, &first);
  SetWindowPos(window, nullptr, 0, 0, 800, 600, SWP_NOACTIVATE | SWP_NOZORDER);
  if (!shape.Update(window, true) || GetWindowRgn(window, region) == ERROR) ++failures;
  RECT resized{};
  GetRgnBox(region, &resized);
  if (resized.right <= first.right || resized.bottom <= first.bottom) ++failures;
  // Fullscreen removes THICKFRAME; returning restores the ordinary shape.
  SetWindowLongPtr(window, GWL_STYLE, style & ~WS_THICKFRAME);
  if (!shape.Update(window, true) || GetWindowRgn(window, region) != ERROR) ++failures;
  SetWindowLongPtr(window, GWL_STYLE, style);
  if (!shape.Update(window, true) || GetWindowRgn(window, region) == ERROR) ++failures;
  if (!shape.Update(window, false) || GetWindowRgn(window, region) != ERROR) ++failures;
  if (GetWindowLongPtr(window, GWL_STYLE) != style ||
      GetWindowLongPtr(window, GWL_EXSTYLE) != ex_style) ++failures;
  DeleteObject(region);
  checked += 6;
  DestroyWindow(window);
  UnregisterClass(wc.lpszClassName, instance);
  std::cout << "checked=" << checked << " unsupported=" << unsupported
            << " failures=" << failures << " highContrast=" << high_contrast << '\n';
  return failures ? 3 : 0;
}
