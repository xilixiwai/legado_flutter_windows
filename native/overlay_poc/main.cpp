#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <windowsx.h>

#include "ipc_pipe.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstring>
#include <memory>
#include <string>
#include <vector>

namespace {

constexpr wchar_t kWindowClass[] = L"LegadoNativeOverlayPoc";
constexpr wchar_t kWindowTitle[] = L"Legado Overlay POC";
constexpr int kToolbarHeight = 42;
constexpr int kResizeGrip = 14;
constexpr UINT_PTR kDemoTimer = 1;

struct OverlayState {
  bool always_on_top = true;
  int font_size = 27;
  int active_line = 3;
  bool using_demo_lines = true;
  OverlayPipeServer* pipe = nullptr;
  std::vector<std::wstring> lines = {
      L"\u4e0a\u4e00\u53e5\uff1a\u591c\u8272\u4ece\u7a97\u8fb9\u7f13\u6162\u6d41\u8fc7",
      L"\u4e0a\u4e00\u53e5\uff1a\u4e66\u9875\u7ffb\u52a8\uff0c\u58f0\u97f3\u4ecd\u5728\u7ee7\u7eed",
      L"\u4e0a\u4e00\u53e5\uff1a\u8fd9\u662f\u684c\u9762\u6b4c\u8bcd\u7684\u4e0a\u4e0b\u6587",
      L"\u5f53\u524d\u53e5\uff1a\u6717\u8bfb\u5185\u5bb9\u4f1a\u5728\u8fd9\u91cc\u9ad8\u4eae\u663e\u793a",
      L"\u4e0b\u4e00\u53e5\uff1a\u7a97\u53e3\u9ad8\u5ea6\u589e\u52a0\u65f6\u663e\u793a\u66f4\u591a\u6587\u672c",
      L"\u4e0b\u4e00\u53e5\uff1a\u62d6\u52a8\u548c\u7f29\u653e\u4ea4\u7531\u7cfb\u7edf\u7a97\u53e3\u5904\u7406",
      L"\u4e0b\u4e00\u53e5\uff1aFlutter \u4e3b\u7a0b\u5e8f\u4e0d\u53c2\u4e0e\u7a97\u53e3\u91cd\u7ed8",
      L"\u4e0b\u4e00\u53e5\uff1a\u8fd9\u662f\u72ec\u7acb\u539f\u751f POC \u7684\u6f14\u793a\u5185\u5bb9",
      L"\u4e0b\u4e00\u53e5\uff1a\u6309 H \u53ef\u5207\u6362\u5f53\u524d\u9ad8\u4eae\u53e5",
  };
};

OverlayState* StateFor(HWND window) {
  return reinterpret_cast<OverlayState*>(GetWindowLongPtrW(window, GWLP_USERDATA));
}

std::wstring SettingsPath() {
  std::array<wchar_t, MAX_PATH> local_app_data{};
  const DWORD length = GetEnvironmentVariableW(
      L"LOCALAPPDATA", local_app_data.data(), static_cast<DWORD>(local_app_data.size()));
  if (length == 0 || length >= static_cast<DWORD>(local_app_data.size())) {
    return L"legado_overlay_poc.ini";
  }

  const std::wstring directory = std::wstring(local_app_data.data()) + L"\\LegadoWindows";
  CreateDirectoryW(directory.c_str(), nullptr);
  return directory + L"\\overlay_poc.ini";
}

int ReadSetting(const wchar_t* key, int fallback) {
  const std::wstring path = SettingsPath();
  return GetPrivateProfileIntW(L"overlay", key, fallback, path.c_str());
}

void WriteSetting(const wchar_t* key, int value) {
  const std::wstring path = SettingsPath();
  const std::wstring text = std::to_wstring(value);
  WritePrivateProfileStringW(L"overlay", key, text.c_str(), path.c_str());
}

RECT RestoreFrame() {
  const int width = std::clamp(ReadSetting(L"width", 680), 360, 1400);
  const int height = std::clamp(ReadSetting(L"height", 300), 180, 900);
  const int x = ReadSetting(L"x", 160);
  const int y = ReadSetting(L"y", 160);

  RECT work_area{};
  MONITORINFO monitor_info{};
  monitor_info.cbSize = sizeof(monitor_info);
  const RECT candidate{x, y, x + width, y + height};
  if (GetMonitorInfoW(MonitorFromRect(&candidate, MONITOR_DEFAULTTONEAREST), &monitor_info)) {
    work_area = monitor_info.rcWork;
  } else {
    SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0);
  }

  const int restored_x = std::clamp(x, static_cast<int>(work_area.left) - width + 80, static_cast<int>(work_area.right) - 80);
  const int restored_y = std::clamp(y, static_cast<int>(work_area.top), static_cast<int>(work_area.bottom) - 60);
  return RECT{restored_x, restored_y, restored_x + width, restored_y + height};
}

void PersistFrame(HWND window) {
  RECT frame{};
  if (!GetWindowRect(window, &frame)) {
    return;
  }
  WriteSetting(L"x", frame.left);
  WriteSetting(L"y", frame.top);
  WriteSetting(L"width", frame.right - frame.left);
  WriteSetting(L"height", frame.bottom - frame.top);
  const OverlayState* state = StateFor(window);
  if (state != nullptr) {
    WriteSetting(L"alwaysOnTop", state->always_on_top ? 1 : 0);
    if (state->pipe != nullptr) {
      state->pipe->SendFrameChanged(frame);
    }
  }
}

uint32_t PremultipliedColor(BYTE red, BYTE green, BYTE blue, BYTE alpha) {
  const uint32_t premultiplied_red = (static_cast<uint32_t>(red) * alpha) / 255U;
  const uint32_t premultiplied_green = (static_cast<uint32_t>(green) * alpha) / 255U;
  const uint32_t premultiplied_blue = (static_cast<uint32_t>(blue) * alpha) / 255U;
  return (static_cast<uint32_t>(alpha) << 24U) | (premultiplied_blue << 16U) |
         (premultiplied_green << 8U) | premultiplied_red;
}

void FillRoundedRect(uint32_t* pixels, int width, int height, int radius, uint32_t color) {
  const int clamped_radius = std::min(radius, std::min(width, height) / 2);
  const int radius_squared = clamped_radius * clamped_radius;
  for (int y = 0; y < height; ++y) {
    for (int x = 0; x < width; ++x) {
      int dx = 0;
      int dy = 0;
      if (x < clamped_radius) {
        dx = clamped_radius - x - 1;
      } else if (x >= width - clamped_radius) {
        dx = x - (width - clamped_radius);
      }
      if (y < clamped_radius) {
        dy = clamped_radius - y - 1;
      } else if (y >= height - clamped_radius) {
        dy = y - (height - clamped_radius);
      }
      if (dx == 0 || dy == 0 || dx * dx + dy * dy <= radius_squared) {
        pixels[static_cast<size_t>(y) * static_cast<size_t>(width) + static_cast<size_t>(x)] = color;
      }
    }
  }
}

HFONT CreateOverlayFont(HWND window, int points, int weight) {
  const UINT dpi = GetDpiForWindow(window);
  const int logical_height = -MulDiv(points, static_cast<int>(dpi), 72);
  return CreateFontW(logical_height, 0, 0, 0, weight, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                     OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
                     DEFAULT_PITCH | FF_DONTCARE, L"Microsoft YaHei UI");
}

void DrawTextLine(HDC context, const std::wstring& text, RECT bounds, HFONT font, COLORREF color,
                  UINT format) {
  const HGDIOBJ previous_font = SelectObject(context, font);
  SetTextColor(context, color);
  SetBkMode(context, TRANSPARENT);
  DrawTextW(context, text.c_str(), static_cast<int>(text.size()), &bounds, format);
  SelectObject(context, previous_font);
}

void RenderOverlay(HWND window) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) {
    return;
  }

  RECT client{};
  GetClientRect(window, &client);
  const int width = client.right - client.left;
  const int height = client.bottom - client.top;
  if (width <= 0 || height <= 0) {
    return;
  }

  BITMAPINFO bitmap_info{};
  bitmap_info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bitmap_info.bmiHeader.biWidth = width;
  bitmap_info.bmiHeader.biHeight = -height;
  bitmap_info.bmiHeader.biPlanes = 1;
  bitmap_info.bmiHeader.biBitCount = 32;
  bitmap_info.bmiHeader.biCompression = BI_RGB;

  HDC screen = GetDC(nullptr);
  HDC memory = CreateCompatibleDC(screen);
  void* raw_pixels = nullptr;
  HBITMAP bitmap = CreateDIBSection(screen, &bitmap_info, DIB_RGB_COLORS, &raw_pixels, nullptr, 0);
  if (memory == nullptr || bitmap == nullptr || raw_pixels == nullptr) {
    if (bitmap != nullptr) {
      DeleteObject(bitmap);
    }
    if (memory != nullptr) {
      DeleteDC(memory);
    }
    ReleaseDC(nullptr, screen);
    return;
  }

  const HGDIOBJ previous_bitmap = SelectObject(memory, bitmap);
  const size_t pixel_count = static_cast<size_t>(width) * static_cast<size_t>(height);
  std::memset(raw_pixels, 0, pixel_count * sizeof(uint32_t));
  FillRoundedRect(static_cast<uint32_t*>(raw_pixels), width, height, 18,
                  PremultipliedColor(17, 20, 29, 238));

  const UINT dpi = GetDpiForWindow(window);
  const int toolbar_height = MulDiv(kToolbarHeight, static_cast<int>(dpi), 96);
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int body_font_size = state->font_size;
  const int line_height = std::max(MulDiv(body_font_size + 12, static_cast<int>(dpi), 96), 28);
  const int available_height = std::max(0, height - toolbar_height - padding * 2);
  const int visible_lines = std::clamp(available_height / line_height, 1,
                                       static_cast<int>(state->lines.size()));
  const int before = visible_lines / 2;
  const int first_line = std::clamp(state->active_line - before, 0,
                                    static_cast<int>(state->lines.size()) - visible_lines);

  HFONT toolbar_font = CreateOverlayFont(window, 11, FW_SEMIBOLD);
  HFONT normal_font = CreateOverlayFont(window, body_font_size, FW_NORMAL);
  HFONT active_font = CreateOverlayFont(window, body_font_size + 2, FW_BOLD);

  RECT title_bounds{padding, 0, width - padding, toolbar_height};
  const std::wstring toolbar = state->always_on_top
      ? L"LEGADO  |  Native overlay POC  |  Topmost  |  F: toggle  H: highlight  +/-: font"
      : L"LEGADO  |  Native overlay POC  |  Normal  |  F: toggle  H: highlight  +/-: font";
  DrawTextLine(memory, toolbar, title_bounds, toolbar_font, RGB(166, 178, 202),
               DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS);

  for (int slot = 0; slot < visible_lines; ++slot) {
    const int line_index = first_line + slot;
    const int top = toolbar_height + padding + slot * line_height;
    RECT text_bounds{padding, top, width - padding, top + line_height};
    const bool active = line_index == state->active_line;
    DrawTextLine(memory, state->lines[static_cast<size_t>(line_index)], text_bounds,
                 active ? active_font : normal_font,
                 active ? RGB(124, 196, 255) : RGB(215, 221, 234),
                 DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS);
  }

  DeleteObject(toolbar_font);
  DeleteObject(normal_font);
  DeleteObject(active_font);

  RECT frame{};
  GetWindowRect(window, &frame);
  POINT destination{frame.left, frame.top};
  POINT source{0, 0};
  SIZE size{width, height};
  BLENDFUNCTION blend{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
  UpdateLayeredWindow(window, screen, &destination, &size, memory, &source, 0, &blend, ULW_ALPHA);

  SelectObject(memory, previous_bitmap);
  DeleteObject(bitmap);
  DeleteDC(memory);
  ReleaseDC(nullptr, screen);
}

void ApplyTopmost(HWND window) {
  const OverlayState* state = StateFor(window);
  if (state == nullptr) {
    return;
  }
  SetWindowPos(window, state->always_on_top ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}

LRESULT CALLBACK WindowProc(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  switch (message) {
    case WM_NCCREATE: {
      const CREATESTRUCTW* create = reinterpret_cast<const CREATESTRUCTW*>(lparam);
      SetWindowLongPtrW(window, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(create->lpCreateParams));
      return TRUE;
    }
    case WM_CREATE:
      SetTimer(window, kDemoTimer, 2600, nullptr);
      ApplyTopmost(window);
      RenderOverlay(window);
      return 0;
    case WM_ERASEBKGND:
      return 1;
    case WM_GETMINMAXINFO: {
      MINMAXINFO* limits = reinterpret_cast<MINMAXINFO*>(lparam);
      const UINT dpi = GetDpiForWindow(window);
      limits->ptMinTrackSize.x = MulDiv(360, static_cast<int>(dpi), 96);
      limits->ptMinTrackSize.y = MulDiv(180, static_cast<int>(dpi), 96);
      return 0;
    }
    case WM_PAINT: {
      PAINTSTRUCT paint{};
      BeginPaint(window, &paint);
      EndPaint(window, &paint);
      RenderOverlay(window);
      return 0;
    }
    case WM_SIZE:
      RenderOverlay(window);
      return 0;
    case WM_DPICHANGED: {
      const RECT* suggested = reinterpret_cast<const RECT*>(lparam);
      SetWindowPos(window, nullptr, suggested->left, suggested->top,
                   suggested->right - suggested->left, suggested->bottom - suggested->top,
                   SWP_NOZORDER | SWP_NOACTIVATE);
      RenderOverlay(window);
      return 0;
    }
    case WM_NCHITTEST: {
      const LRESULT default_result = DefWindowProcW(window, message, wparam, lparam);
      if (default_result != HTCLIENT) {
        return default_result;
      }
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      ScreenToClient(window, &point);
      RECT client{};
      GetClientRect(window, &client);
      const UINT dpi = GetDpiForWindow(window);
      const int resize_grip = MulDiv(kResizeGrip, static_cast<int>(dpi), 96);
      const int toolbar_height = MulDiv(kToolbarHeight, static_cast<int>(dpi), 96);
      const bool on_left = point.x < resize_grip;
      const bool on_right = point.x >= client.right - resize_grip;
      const bool on_top = point.y < resize_grip;
      const bool on_bottom = point.y >= client.bottom - resize_grip;
      if (on_bottom && on_right) return HTBOTTOMRIGHT;
      if (on_bottom && on_left) return HTBOTTOMLEFT;
      if (on_top && on_right) return HTTOPRIGHT;
      if (on_top && on_left) return HTTOPLEFT;
      if (on_left) return HTLEFT;
      if (on_right) return HTRIGHT;
      if (on_top) return HTTOP;
      if (on_bottom) return HTBOTTOM;
      if (point.y < toolbar_height) return HTCAPTION;
      return HTCLIENT;
    }
    case kOverlayPipeCommandMessage: {
      std::unique_ptr<OverlayPipeCommand> command(
          reinterpret_cast<OverlayPipeCommand*>(lparam));
      OverlayState* state = StateFor(window);
      if (command == nullptr || state == nullptr) {
        return 0;
      }
      switch (command->type) {
        case OverlayPipeCommand::Type::show:
          if (command->has_frame) {
            const UINT dpi = GetDpiForWindow(window);
            const int min_width = MulDiv(360, static_cast<int>(dpi), 96);
            const int min_height = MulDiv(180, static_cast<int>(dpi), 96);
            SetWindowPos(window, nullptr, command->x, command->y,
                         std::max(command->width, min_width),
                         std::max(command->height, min_height),
                         SWP_NOZORDER | SWP_NOACTIVATE);
          }
          ShowWindow(window, SW_SHOWNA);
          RenderOverlay(window);
          return 0;
        case OverlayPipeCommand::Type::hide:
          ShowWindow(window, SW_HIDE);
          return 0;
        case OverlayPipeCommand::Type::lyrics: {
          state->lines.clear();
          for (const OverlayPipeLyric& line : command->lines) {
            state->lines.push_back(line.text);
          }
          const auto active = std::find_if(command->lines.begin(), command->lines.end(),
                                           [command = command.get()](const OverlayPipeLyric& line) {
                                             return line.index == command->current_index;
                                           });
          state->active_line = active == command->lines.end()
              ? 0
              : static_cast<int>(std::distance(command->lines.begin(), active));
          state->using_demo_lines = false;
          RenderOverlay(window);
          return 0;
        }
        case OverlayPipeCommand::Type::style:
          if (command->has_font_size) {
            state->font_size = std::clamp(command->font_size, 16, 48);
          }
          if (command->has_always_on_top) {
            state->always_on_top = command->always_on_top;
            ApplyTopmost(window);
          }
          RenderOverlay(window);
          return 0;
        case OverlayPipeCommand::Type::shutdown:
          DestroyWindow(window);
          return 0;
      }
      return 0;
    }
    case WM_TIMER: {
      OverlayState* state = StateFor(window);
      if (state != nullptr && state->using_demo_lines && !state->lines.empty()) {
        state->active_line = (state->active_line + 1) % static_cast<int>(state->lines.size());
        RenderOverlay(window);
      }
      return 0;
    }
    case WM_KEYDOWN: {
      OverlayState* state = StateFor(window);
      if (state == nullptr) {
        return 0;
      }
      if (wparam == VK_ESCAPE) {
        DestroyWindow(window);
      } else if (wparam == 'F') {
        state->always_on_top = !state->always_on_top;
        ApplyTopmost(window);
        PersistFrame(window);
        if (state->pipe != nullptr) {
          state->pipe->SendInteraction(L"toggleAlwaysOnTop", state->always_on_top);
        }
        RenderOverlay(window);
      } else if (wparam == 'H') {
        state->active_line = (state->active_line + 1) % static_cast<int>(state->lines.size());
        RenderOverlay(window);
      } else if (wparam == VK_ADD || wparam == VK_OEM_PLUS) {
        state->font_size = std::min(state->font_size + 2, 48);
        RenderOverlay(window);
      } else if (wparam == VK_SUBTRACT || wparam == VK_OEM_MINUS) {
        state->font_size = std::max(state->font_size - 2, 16);
        RenderOverlay(window);
      }
      return 0;
    }
    case WM_EXITSIZEMOVE:
      PersistFrame(window);
      return 0;
    case WM_DESTROY: {
      PersistFrame(window);
      OverlayState* state = StateFor(window);
      if (state != nullptr && state->pipe != nullptr) {
        state->pipe->SendClosed(L"user");
      }
      KillTimer(window, kDemoTimer);
      PostQuitMessage(0);
      return 0;
    }
    default:
      return DefWindowProcW(window, message, wparam, lparam);
  }
}

}  // namespace

int APIENTRY wWinMain(HINSTANCE instance, HINSTANCE, PWSTR command_line, int show_command) {
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);

  WNDCLASSEXW window_class{};
  window_class.cbSize = sizeof(window_class);
  window_class.lpfnWndProc = WindowProc;
  window_class.hInstance = instance;
  window_class.hCursor = LoadCursorW(nullptr, IDC_ARROW);
  window_class.lpszClassName = kWindowClass;
  if (RegisterClassExW(&window_class) == 0) {
    return 1;
  }

  auto state = OverlayState{};
  state.always_on_top = ReadSetting(L"alwaysOnTop", 1) != 0;
  const RECT frame = RestoreFrame();
  HWND window = CreateWindowExW(WS_EX_LAYERED | WS_EX_TOOLWINDOW, kWindowClass, kWindowTitle,
                                WS_POPUP, frame.left, frame.top,
                                frame.right - frame.left, frame.bottom - frame.top,
                                nullptr, nullptr, instance, &state);
  if (window == nullptr) {
    return 2;
  }

  const bool managed_mode = command_line != nullptr && wcsstr(command_line, L"--managed") != nullptr;
  ShowWindow(window, managed_mode ? SW_HIDE : (show_command == 0 ? SW_SHOW : show_command));
  UpdateWindow(window);

  OverlayPipeServer pipe(window);
  state.pipe = &pipe;
  if (!pipe.Start()) {
    DestroyWindow(window);
    return 3;
  }

  MSG message{};
  while (GetMessageW(&message, nullptr, 0, 0) > 0) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }
  state.pipe = nullptr;
  pipe.Stop();
  return static_cast<int>(message.wParam);
}