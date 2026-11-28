#include "../../windows/runner/native_window_theme.h"
#include <dwmapi.h>
#include <iostream>

namespace {
struct WindowState {
  NativeWindowShape shape;
  bool custom_frame = false;
  bool observe_shape = false;
  bool shape_failed = false;
  bool recursion_exceeded = false;
  int depth = 0;
  int max_depth = 0;
  int shape_messages = 0;
  int full_client_messages = 0;
  int delegated_nccalc = 0;
};

LRESULT CALLBACK TestWindowProc(HWND window, UINT message, WPARAM wparam,
                                LPARAM lparam) {
  if (message == WM_NCCREATE) {
    auto* create = reinterpret_cast<CREATESTRUCT*>(lparam);
    SetWindowLongPtr(window, GWLP_USERDATA,
                     reinterpret_cast<LONG_PTR>(create->lpCreateParams));
  }
  auto* state = reinterpret_cast<WindowState*>(
      GetWindowLongPtr(window, GWLP_USERDATA));
  if (!state) return DefWindowProc(window, message, wparam, lparam);
  struct DepthGuard {
    WindowState& state;
    explicit DepthGuard(WindowState& value) : state(value) {
      ++state.depth;
      if (state.depth > state.max_depth) state.max_depth = state.depth;
    }
    ~DepthGuard() { --state.depth; }
  } guard(*state);
  if (state->depth > 16) {
    state->recursion_exceeded = true;
    return 0;
  }
  // Exercise the production eligibility helper against actual NCCALCSIZE and
  // GetClientRect results. Other states intentionally use the system here:
  // this hidden fixture does not contain window_manager's fullscreen logic.
  if (message == WM_NCCALCSIZE && wparam) {
    if (UsesFullWindowClient(window, state->custom_frame)) {
      ++state->full_client_messages;
      return 0;
    }
    ++state->delegated_nccalc;
  }
  if (state->observe_shape &&
      (message == WM_SIZE || message == WM_STYLECHANGED ||
       message == WM_WINDOWPOSCHANGED)) {
    ++state->shape_messages;
    if (!state->shape.Update(window, state->custom_frame)) {
      state->shape_failed = true;
    }
  }
  return DefWindowProc(window, message, wparam, lparam);
}

bool ClientFillsWindow(HWND window) {
  RECT outer{}, client{};
  if (!GetWindowRect(window, &outer) || !GetClientRect(window, &client)) {
    return false;
  }
  POINT start{client.left, client.top}, end{client.right, client.bottom};
  if (!ClientToScreen(window, &start) || !ClientToScreen(window, &end)) {
    return false;
  }
  return start.x == outer.left && start.y == outer.top &&
      end.x == outer.right && end.y == outer.bottom;
}
}  // namespace

// Native API regression on an owned, hidden test window. This does not replace
// window_manager, actual Flutter mouse gestures, or visual verification, and
// does not show/activate a window or alter system preferences.
int main() {
  const auto instance = GetModuleHandle(nullptr);
  WNDCLASS wc{};
  wc.lpfnWndProc = TestWindowProc;
  wc.hInstance = instance;
  wc.lpszClassName = L"LegadoFrameThemeTest";
  if (!RegisterClass(&wc)) return 1;
  WindowState state;
  HWND window = CreateWindow(wc.lpszClassName, L"Frame test",
      WS_OVERLAPPEDWINDOW, 0, 0, 640, 480, nullptr, nullptr, instance, &state);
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
  auto check = [&](bool passed, const char* label) {
    ++checked;
    if (!passed) {
      ++failures;
      std::cerr << "FAIL: " << label << '\n';
    }
  };
  for (const auto& colors : {
      NativeFrameColors{false, RGB(218, 233, 242), RGB(20, 30, 40), RGB(218, 233, 242)},
      NativeFrameColors{true, RGB(23, 46, 66), RGB(235, 240, 245), RGB(23, 46, 66), true},
      NativeFrameColors{false, RGB(218, 233, 242), RGB(20, 30, 40), RGB(218, 233, 242), true},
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
      check(!!dark == (colors.dark && !high_contrast), "dark/high-contrast preference");
    } else {
      ++unsupported;
    }
    COLORREF border = 0;
    hr = DwmGetWindowAttribute(window, 34, &border, sizeof(border));
    if (SUCCEEDED(hr)) {
      const COLORREF expected = high_contrast ? 0xffffffff :
          (colors.custom_frame ? 0xfffffffe : colors.border);
      check(border == expected, "Moon DWM border suppression / old-color restoration");
    } else {
      ++unsupported;
    }
    check(GetWindowLongPtr(window, GWL_STYLE) == style &&
        GetWindowLongPtr(window, GWL_EXSTYLE) == ex_style,
        "DWM appearance leaves styles unchanged");
  }
  HRGN region = CreateRectRgn(0, 0, 0, 0);
  if (!region) {
    DestroyWindow(window);
    UnregisterClass(wc.lpszClassName, instance);
    return 2;
  }
  auto frame_changed = [&]() {
    check(SetWindowPos(window, nullptr, 0, 0, 0, 0,
        SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOZORDER |
        SWP_FRAMECHANGED) != FALSE, "recalculate hidden window frame");
  };
  auto rounded_region = [&]() {
    RECT bounds{};
    if (!GetWindowRect(window, &bounds) ||
        GetWindowRgn(window, region) == ERROR) return false;
    return !PtInRegion(region, 0, 0) && PtInRegion(region,
        (bounds.right - bounds.left) / 2, (bounds.bottom - bounds.top) / 2);
  };
  auto same_outer = [&](const RECT& expected) {
    RECT actual{};
    return GetWindowRect(window, &actual) && EqualRect(&actual, &expected);
  };
  check(!UsesFullWindowClient(nullptr, true), "null HWND is not eligible");
  check(!UsesFullWindowClient(window, false) && !ClientFillsWindow(window),
        "old profile retains a real nonclient area");
  RECT original_outer{};
  check(GetWindowRect(window, &original_outer) != FALSE, "read initial outer bounds");
  state.custom_frame = true;
  state.observe_shape = true;
  frame_changed();
  check(UsesFullWindowClient(window, true) && ClientFillsWindow(window),
        "ordinary Moon client maps to all four outer edges");
  check(rounded_region(), "ordinary Moon excludes native corner and keeps center");
  check(same_outer(original_outer), "Moon frame recalculation preserves outer geometry");
  const int unchanged_messages = state.shape_messages;
  check(state.shape.Update(window, true), "repeat ordinary shape update succeeds");
  check(state.shape_messages == unchanged_messages,
        "unchanged shape produces no additional synchronous size work");
  RECT first{};
  GetRgnBox(region, &first);
  check(SetWindowPos(window, nullptr, 0, 0, 800, 600,
      SWP_NOMOVE | SWP_NOACTIVATE | SWP_NOZORDER) != FALSE, "resize hidden owned window");
  check(rounded_region() && ClientFillsWindow(window), "resize keeps client and region aligned");
  RECT resized{};
  GetRgnBox(region, &resized);
  check(resized.right > first.right && resized.bottom > first.bottom,
        "region follows changed outer size");
  RECT stable_outer{};
  check(GetWindowRect(window, &stable_outer) != FALSE, "read resized outer bounds");

  // Keep dimensions unchanged: profile changes must invalidate the cached
  // rounded state even when width, height and DPI have not changed.
  state.custom_frame = false;
  frame_changed();
  check(!ClientFillsWindow(window) && GetWindowRgn(window, region) == ERROR,
        "same-size old-profile switch clears clip and restores nonclient area");
  check(same_outer(stable_outer), "old-profile switch preserves outer bounds");
  state.custom_frame = true;
  frame_changed();
  check(ClientFillsWindow(window) && rounded_region() && same_outer(stable_outer),
        "same-size Moon restoration reapplies client and clip");

  // Simulate state styles on a hidden HWND; do not ShowWindow/maximize a GUI.
  // Fallback geometry is system-defined here, not the plugin's work-area math.
  int delegated_before = state.delegated_nccalc;
  SetWindowLongPtr(window, GWL_STYLE, style | WS_MAXIMIZE);
  frame_changed();
  check(IsZoomed(window) && !UsesFullWindowClient(window, true),
        "zoomed style opts out of full-window client");
  check(GetWindowRgn(window, region) == ERROR &&
      state.delegated_nccalc > delegated_before,
      "zoomed style clears stale region and delegates NCCALCSIZE");
  SetWindowLongPtr(window, GWL_STYLE, style);
  frame_changed();
  check(!IsZoomed(window) && ClientFillsWindow(window) && rounded_region(),
        "restoring ordinary style returns full client and rounded region");

  delegated_before = state.delegated_nccalc;
  SetWindowLongPtr(window, GWL_STYLE, style & ~WS_THICKFRAME);
  frame_changed();
  check(!UsesFullWindowClient(window, true) &&
      GetWindowRgn(window, region) == ERROR &&
      state.delegated_nccalc > delegated_before,
      "fullscreen style delegates and clears native clipping");
  SetWindowLongPtr(window, GWL_STYLE, style);
  frame_changed();
  check(ClientFillsWindow(window) && rounded_region(),
        "fullscreen-style restoration reapplies ordinary geometry");
  state.custom_frame = false;
  frame_changed();
  check(!UsesFullWindowClient(window, false) && !ClientFillsWindow(window) &&
      GetWindowRgn(window, region) == ERROR, "final old profile has no Moon residue");
  check(GetWindowLongPtr(window, GWL_STYLE) == style &&
      GetWindowLongPtr(window, GWL_EXSTYLE) == ex_style,
      "all transitions restore original styles");
  check(state.full_client_messages > 0 && state.delegated_nccalc > 0,
        "fixture exercised intercepted and delegated NCCALCSIZE paths");
  check(!state.shape_failed && !state.recursion_exceeded &&
      state.depth == 0 && state.max_depth > 1 && state.max_depth <= 16,
      "synchronous shape messages reenter and terminate within bound");
  check(!IsWindowVisible(window), "owned fixture remained hidden");
  DeleteObject(region);
  DestroyWindow(window);
  UnregisterClass(wc.lpszClassName, instance);
  std::cout << "checked=" << checked << " unsupported=" << unsupported
            << " failures=" << failures << " highContrast=" << high_contrast
            << " maxMessageDepth=" << state.max_depth << '\n';
  return failures ? 3 : 0;
}
