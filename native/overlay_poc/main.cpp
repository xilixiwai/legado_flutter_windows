#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <windowsx.h>

#include "ipc_pipe.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cmath>
#include <memory>
#include <string>
#include <thread>
#include <utility>
#include <vector>

namespace {

constexpr wchar_t kWindowClass[] = L"LegadoNativeOverlayPoc";
constexpr wchar_t kWindowTitle[] = L"Legado \u542c\u4e66\u60ac\u6d6e\u7a97";
constexpr int kToolbarHeight = 34;
constexpr int kControlButtonCount = 7;
constexpr int kResizeGrip = 14;
constexpr int kSettingsHeight = 500;
constexpr int kSettingsExpandedHeight = 76;
constexpr BYTE kReadingTextAlpha = 255;
constexpr BYTE kWindowAlpha = 255;
static_assert(kReadingTextAlpha == 255 && kWindowAlpha == 255,
              "Background opacity must never attenuate reading text or the window");
constexpr int kCompactContentHeight = 140;
constexpr int kMinimumContentHeight = 110;
constexpr int kSettingsHeaderHeight = 46;
constexpr int kSettingsRowGap = 38;
constexpr BYTE kSettingsSurfaceOpacity = 255;
constexpr int kOverlayFontFamilyCount = 4;
constexpr UINT_PTR kDemoTimer = 1;
constexpr UINT_PTR kClickThroughPollTimer = 3;
constexpr UINT kClickThroughPollIntervalMs = 40;
constexpr UINT kOverlayParentExitedMessage = WM_APP + 42;
constexpr LONGLONG kMaxDiagnosticLogBytes = 1024 * 1024;

volatile LONG g_diagnostic_stage = 0;

class DiagnosticStageScope {
 public:
  explicit DiagnosticStageScope(LONG stage)
      : previous_(InterlockedExchange(&g_diagnostic_stage, stage)) {}
  ~DiagnosticStageScope() { InterlockedExchange(&g_diagnostic_stage, previous_); }

 private:
  LONG previous_;
};

struct Rgb {
  BYTE red;
  BYTE green;
  BYTE blue;
};

constexpr Rgb kSettingsText{255, 255, 255};
constexpr Rgb kSettingsControlFill{24, 38, 58};
constexpr Rgb kSettingsSelectedFill{38, 85, 137};
constexpr Rgb kSettingsControlBorder{150, 184, 216};

struct OverlayThemePalette {
  Rgb background;
  Rgb settings_background;
  Rgb toolbar_text;
  Rgb body_text;
  Rgb active_text;
  Rgb accent;
  Rgb slider_track;
  Rgb control_surface;
  Rgb border;
  Rgb mountain;
};

constexpr OverlayThemePalette kMidnightTheme{
    {22, 46, 86}, {18, 28, 44}, {208, 224, 245}, {190, 210, 236},
    {245, 250, 255}, {111, 185, 255}, {84, 129, 185}, {71, 112, 172},
    {213, 231, 255}, {206, 225, 250},
};
constexpr OverlayThemePalette kSkyTheme{
    {46, 100, 174}, {24, 43, 69}, {248, 252, 255}, {227, 240, 255},
    {255, 255, 255}, {76, 158, 255}, {111, 157, 218}, {89, 139, 205},
    {225, 240, 255}, {220, 235, 255},
};
constexpr OverlayThemePalette kLagoonTheme{
    {18, 77, 103}, {16, 45, 55}, {219, 245, 249}, {205, 239, 246},
    {248, 255, 255}, {83, 202, 220}, {72, 145, 171}, {35, 119, 151},
    {218, 247, 252}, {202, 240, 247},
};

const OverlayThemePalette& ThemePalette(int theme) {
  switch (theme) {
    case 0: return kMidnightTheme;
    case 2: return kLagoonTheme;
    default: return kSkyTheme;
  }
}

const wchar_t* FontFamilyName(int index) {
  switch (index) {
    case 1: return L"Segoe UI";
    case 2: return L"SimSun";
    case 3: return L"Arial";
    default: return L"Microsoft YaHei UI";
  }
}

int FontFamilyIndex(const std::wstring& name) {
  for (int index = 0; index < kOverlayFontFamilyCount; ++index) {
    if (name == FontFamilyName(index)) return index;
  }
  return 0;
}

const char* FontFamilyJsonName(int index) {
  switch (index) {
    case 1: return "Segoe UI";
    case 2: return "SimSun";
    case 3: return "Arial";
    default: return "Microsoft YaHei UI";
  }
}

const wchar_t* ThemeName(int theme) {
  switch (theme) {
    case 0: return L"\u6df1\u591c";
    case 2: return L"\u6e56\u84dd";
    default: return L"\u6d45\u84dd";
  }
}

const wchar_t* TextColorName(int mode) {
  switch (mode) {
    case 1: return L"\u6df1\u8272";
    case 2: return L"\u767d\u8272";
    case 3: return L"\u6696\u9ec4";
    default: return L"\u81ea\u52a8";
  }
}

Rgb ContentTextColor(int mode, const OverlayThemePalette& palette, bool active) {
  switch (mode) {
    case 1: return Rgb{24, 61, 87};
    case 2: return Rgb{242, 255, 255};
    case 3: return Rgb{255, 214, 128};
    default: return active ? palette.active_text : palette.body_text;
  }
}

struct OverlayState {
  bool always_on_top = true;
  int font_size = 27;
  int font_family = 0;
  int active_line = 3;
  // The interactive POC keeps its demo copy, but the managed companion must
  // never present that copy as if it were the reader's current chapter.
  bool using_demo_lines = true;
  bool is_playing = false;
  bool show_settings = false;
  bool controls_visible = false;
  bool tracking_mouse_leave = false;
  bool click_through_active = false;
  // 0 means no active slider; otherwise this stores OverlayHitTarget's value.
  // Keep it integral because OverlayHitTarget is declared below this state type.
  int active_slider = 0;
  int content_height_before_settings = 0;
  // Protocol compatibility only: reading glyphs are always fully opaque.
  const double content_opacity = 1.0;
  double background_opacity = 0.62;
  bool hide_text_background = false;
  bool opacity_details_expanded = false;
  double line_height = 1.5;
  bool is_bold = false;
  bool is_italic = false;
  int text_align = 1;  // 0 = left, 1 = center, 2 = right.
  int theme = 1;  // 0 = midnight, 1 = sky, 2 = lagoon.
  int text_color_mode = 0;  // 0 = auto, 1 = dark, 2 = white, 3 = warm yellow.
  std::string close_reason = "user";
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


DWORD ParentPidFromCommandLine(PWSTR command_line) {
  if (command_line == nullptr) return 0;
  const wchar_t* marker = wcsstr(command_line, L"--parent-pid=");
  if (marker == nullptr) return 0;
  marker += wcslen(L"--parent-pid=");
  wchar_t* end = nullptr;
  const unsigned long parsed = wcstoul(marker, &end, 10);
  return end == marker || parsed == 0 ? 0 : static_cast<DWORD>(parsed);
}

std::wstring SettingsDirectory() {
  std::array<wchar_t, MAX_PATH> local_app_data{};
  const DWORD length = GetEnvironmentVariableW(
      L"LOCALAPPDATA", local_app_data.data(), static_cast<DWORD>(local_app_data.size()));
  if (length == 0 || length >= static_cast<DWORD>(local_app_data.size())) {
    return L".";
  }

  const std::wstring directory = std::wstring(local_app_data.data()) + L"\\LegadoWindows";
  CreateDirectoryW(directory.c_str(), nullptr);
  return directory;
}

std::wstring SettingsPath() {
  return SettingsDirectory() + L"\\overlay_poc.ini";
}

std::wstring DiagnosticLogPath() {
  return SettingsDirectory() + L"\\overlay_native.log";
}

void AppendDiagnosticEvent(const char* event, DWORD code = 0) {
  if (event == nullptr) return;
  const std::wstring path = DiagnosticLogPath();
  HANDLE file = CreateFileW(path.c_str(), FILE_APPEND_DATA,
                            FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                            OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return;

  LARGE_INTEGER size{};
  if (GetFileSizeEx(file, &size) && size.QuadPart > kMaxDiagnosticLogBytes) {
    CloseHandle(file);
    file = CreateFileW(path.c_str(), GENERIC_WRITE,
                       FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                       CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return;
  }

  SYSTEMTIME time{};
  GetLocalTime(&time);
  std::array<char, 320> line{};
  const int length = std::snprintf(
      line.data(), line.size(),
      "%04u-%02u-%02u %02u:%02u:%02u.%03u pid=%lu tid=%lu stage=%ld event=%s code=0x%08lx\r\n",
      time.wYear, time.wMonth, time.wDay, time.wHour, time.wMinute,
      time.wSecond, time.wMilliseconds, GetCurrentProcessId(),
      GetCurrentThreadId(), InterlockedCompareExchange(&g_diagnostic_stage, 0, 0),
      event, code);
  if (length > 0) {
    const int bytes = std::min(length, static_cast<int>(line.size() - 1));
    DWORD written = 0;
    WriteFile(file, line.data(), static_cast<DWORD>(bytes), &written, nullptr);
  }
  CloseHandle(file);
}

LONG WINAPI OverlayUnhandledExceptionFilter(EXCEPTION_POINTERS* exception_info) {
  const DWORD code = exception_info != nullptr && exception_info->ExceptionRecord != nullptr
      ? exception_info->ExceptionRecord->ExceptionCode
      : 0;
  AppendDiagnosticEvent("fatal_exception", code);
  return EXCEPTION_EXECUTE_HANDLER;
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

// Dart captures stdout as a regular process stream. Keep user interactions and
// style changes on this channel because the command pipe is intentionally
// write-only on the Dart side.
void EmitProcessEvent(std::string message) {
  message.push_back('\n');
  const HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
  if (output == nullptr || output == INVALID_HANDLE_VALUE) return;
  DWORD written = 0;
  WriteFile(output, message.data(), static_cast<DWORD>(message.size()), &written, nullptr);
}

void EmitControlAction(const wchar_t* action) {
  if (action == nullptr) return;
  std::string message = "{\"type\":\"action\",\"action\":\"";
  for (const wchar_t* cursor = action; *cursor != L'\0'; ++cursor) {
    const wchar_t value = *cursor;
    if (value < 0x20 || value > 0x7e || value == L'\\' || value == L'\"') return;
    message.push_back(static_cast<char>(value));
  }
  message += "\"}";
  EmitProcessEvent(std::move(message));
}

void EmitStyleChanged(const OverlayState& state) {
  EmitProcessEvent(
      std::string("{\"type\":\"styleChanged\",\"style\":{") +
      "\"opacity\":" + std::to_string(state.background_opacity) +
      ",\"contentOpacity\":" + std::to_string(state.content_opacity) +
      ",\"backgroundOpacity\":" + std::to_string(state.background_opacity) +
      ",\"hideTextBackground\":" + (state.hide_text_background ? "true" : "false") +
      ",\"fontSize\":" + std::to_string(state.font_size) +
      ",\"fontFamily\":\"" + FontFamilyJsonName(state.font_family) + "\"" +
      ",\"lineHeight\":" + std::to_string(state.line_height) +
      ",\"bold\":" + (state.is_bold ? "true" : "false") +
      ",\"italic\":" + (state.is_italic ? "true" : "false") +
      ",\"textAlign\":" + std::to_string(state.text_align) +
      ",\"textColorMode\":" + std::to_string(state.text_color_mode) +
      ",\"alwaysOnTop\":" + (state.always_on_top ? "true" : "false") + "}}");
}

RECT RestoreFrame() {
  const int width = std::clamp(ReadSetting(L"width", 680), 360, 1400);
  const int height = std::clamp(ReadSetting(L"height", kCompactContentHeight),
                                kMinimumContentHeight, 900);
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
  const OverlayState* state = StateFor(window);
  RECT persisted_frame = frame;
  if (state != nullptr && state->show_settings &&
      state->content_height_before_settings > 0) {
    persisted_frame.bottom = persisted_frame.top + state->content_height_before_settings;
  } else if (state != nullptr && state->controls_visible) {
    const int hover_height = MulDiv(kToolbarHeight + 4,
                                    static_cast<int>(GetDpiForWindow(window)), 96);
    persisted_frame.bottom -= hover_height;
  }
  WriteSetting(L"x", persisted_frame.left);
  WriteSetting(L"y", persisted_frame.top);
  WriteSetting(L"width", persisted_frame.right - persisted_frame.left);
  WriteSetting(L"height", persisted_frame.bottom - persisted_frame.top);
  if (state != nullptr) {
    WriteSetting(L"alwaysOnTop", state->always_on_top ? 1 : 0);
    if (state->pipe != nullptr) {
      state->pipe->SendFrameChanged(persisted_frame);
    }
  }
}

constexpr uint32_t PremultipliedColor(BYTE red, BYTE green, BYTE blue, BYTE alpha) {
  const uint32_t premultiplied_red = (static_cast<uint32_t>(red) * alpha) / 255U;
  const uint32_t premultiplied_green = (static_cast<uint32_t>(green) * alpha) / 255U;
  const uint32_t premultiplied_blue = (static_cast<uint32_t>(blue) * alpha) / 255U;
  // A 32-bit BI_RGB DIB is laid out in memory as BGRA. On little-endian
  // Windows, the packed value must therefore be AARRGGBB, not AABBGGRR.
  return (static_cast<uint32_t>(alpha) << 24U) | (premultiplied_red << 16U) |
         (premultiplied_green << 8U) | premultiplied_blue;
}

static_assert(PremultipliedColor(0x12, 0x34, 0x56, 0xff) == 0xff123456U,
              "BGRA pixel packing must preserve the intended RGB color");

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

HFONT CreateOverlayFont(HWND window, int points, int weight, bool italic = false,
                        const wchar_t* face = L"Microsoft YaHei UI",
                        DWORD quality = CLEARTYPE_QUALITY) {
  const UINT dpi = GetDpiForWindow(window);
  const int logical_height = -MulDiv(points, static_cast<int>(dpi), 72);
  return CreateFontW(logical_height, 0, 0, 0, weight, italic ? TRUE : FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                     OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, quality,
                     DEFAULT_PITCH | FF_DONTCARE, face);
}

HFONT CreateOverlayIconFont(HWND window, int points) {
  return CreateOverlayFont(window, points, FW_NORMAL, false, L"Segoe MDL2 Assets");
}

constexpr uint32_t BlendTextPixel(uint32_t destination, Rgb color, BYTE coverage) {
  const uint32_t inverse = 255U - coverage;
  const uint32_t destination_alpha = (destination >> 24U) & 0xffU;
  const uint32_t destination_red = (destination >> 16U) & 0xffU;
  const uint32_t destination_green = (destination >> 8U) & 0xffU;
  const uint32_t destination_blue = destination & 0xffU;
  const uint32_t source_red = (static_cast<uint32_t>(color.red) * coverage) / 255U;
  const uint32_t source_green = (static_cast<uint32_t>(color.green) * coverage) / 255U;
  const uint32_t source_blue = (static_cast<uint32_t>(color.blue) * coverage) / 255U;
  const uint32_t output_alpha = coverage + (destination_alpha * inverse) / 255U;
  const uint32_t output_red = source_red + (destination_red * inverse) / 255U;
  const uint32_t output_green = source_green + (destination_green * inverse) / 255U;
  const uint32_t output_blue = source_blue + (destination_blue * inverse) / 255U;
  return (output_alpha << 24U) | (output_red << 16U) | (output_green << 8U) |
         output_blue;
}

static_assert(BlendTextPixel(PremultipliedColor(234, 245, 255, 255), {24, 61, 87}, 255) ==
                  0xff183d57U,
              "Opaque text must retain its palette color in the layered bitmap");

void DrawTextLine(uint32_t* pixels, int canvas_width, int canvas_height,
                  const std::wstring& text, RECT bounds, HFONT font, Rgb color,
                  UINT format, BYTE opacity = 255, int outline_width = 0) {
  const int left = std::clamp(static_cast<int>(bounds.left), 0, canvas_width);
  const int top = std::clamp(static_cast<int>(bounds.top), 0, canvas_height);
  const int right = std::clamp(static_cast<int>(bounds.right), 0, canvas_width);
  const int bottom = std::clamp(static_cast<int>(bounds.bottom), 0, canvas_height);
  const int text_width = right - left;
  const int text_height = bottom - top;
  if (text.empty() || text_width <= 0 || text_height <= 0) return;

  // GDI draws color values into a 32-bit DIB but does not produce reliable
  // premultiplied alpha for UpdateLayeredWindow. Draw a white glyph mask first,
  // then blend the requested palette color into our premultiplied pixel buffer.
  BITMAPINFO mask_info{};
  mask_info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  mask_info.bmiHeader.biWidth = text_width;
  mask_info.bmiHeader.biHeight = -text_height;
  mask_info.bmiHeader.biPlanes = 1;
  mask_info.bmiHeader.biBitCount = 32;
  mask_info.bmiHeader.biCompression = BI_RGB;
  void* raw_mask = nullptr;
  HDC mask_context = CreateCompatibleDC(nullptr);
  HBITMAP mask_bitmap = CreateDIBSection(mask_context, &mask_info, DIB_RGB_COLORS, &raw_mask,
                                         nullptr, 0);
  if (mask_context == nullptr || mask_bitmap == nullptr || raw_mask == nullptr) {
    if (mask_bitmap != nullptr) DeleteObject(mask_bitmap);
    if (mask_context != nullptr) DeleteDC(mask_context);
    return;
  }
  const HGDIOBJ previous_bitmap = SelectObject(mask_context, mask_bitmap);
  auto* mask_pixels = static_cast<uint32_t*>(raw_mask);
  std::memset(raw_mask, 0, static_cast<size_t>(text_width) * static_cast<size_t>(text_height) *
                            sizeof(uint32_t));
  const HGDIOBJ previous_font = SelectObject(mask_context, font);
  SetTextColor(mask_context, RGB(255, 255, 255));
  SetBkColor(mask_context, RGB(0, 0, 0));
  SetBkMode(mask_context, OPAQUE);
  RECT mask_bounds{0, 0, text_width, text_height};
  DrawTextW(mask_context, text.c_str(), static_cast<int>(text.size()), &mask_bounds, format);
  GdiFlush();
  SelectObject(mask_context, previous_font);

  const auto glyph_coverage_at = [&](int x, int y) -> BYTE {
    if (x < 0 || x >= text_width || y < 0 || y >= text_height) return 0;
    const uint32_t glyph = mask_pixels[static_cast<size_t>(y) * text_width + x];
    return static_cast<BYTE>(((glyph >> 16U & 0xffU) +
                              (glyph >> 8U & 0xffU) + (glyph & 0xffU)) / 3U);
  };
  const bool light_text = color.red * 299 + color.green * 587 + color.blue * 114 >= 140000;
  const Rgb outline_color = light_text ? Rgb{12, 20, 32} : Rgb{245, 249, 255};
  if (outline_width > 0) {
    // The outline is glyph-shaped, never a text-box backing. Its outer edge
    // keeps grayscale antialiasing; every actual glyph pixel gets an opaque
    // underpaint so desktop text cannot bleed through thin strokes either.
    for (int y = -outline_width; y < text_height + outline_width; ++y) {
      for (int x = -outline_width; x < text_width + outline_width; ++x) {
        const int target_x = left + x;
        const int target_y = top + y;
        if (target_x < 0 || target_x >= canvas_width ||
            target_y < 0 || target_y >= canvas_height) continue;
        BYTE coverage = 0;
        for (int dy = -outline_width; dy <= outline_width; ++dy) {
          for (int dx = -outline_width; dx <= outline_width; ++dx) {
            coverage = std::max(coverage, glyph_coverage_at(x + dx, y + dy));
          }
        }
        if (coverage == 0) continue;
        auto& target = pixels[static_cast<size_t>(target_y) * canvas_width + target_x];
        target = BlendTextPixel(target, outline_color, coverage);
      }
    }
  }
  for (int y = 0; y < text_height; ++y) {
    for (int x = 0; x < text_width; ++x) {
      const BYTE glyph_coverage = glyph_coverage_at(x, y);
      const BYTE coverage = static_cast<BYTE>(
          (static_cast<uint32_t>(glyph_coverage) * opacity) / 255U);
      if (coverage == 0) continue;
      const size_t target_index = static_cast<size_t>(top + y) *
                                  static_cast<size_t>(canvas_width) +
                                  static_cast<size_t>(left + x);
      const uint32_t underpaint = outline_width > 0
          ? PremultipliedColor(outline_color.red, outline_color.green, outline_color.blue, 255)
          : pixels[target_index];
      pixels[target_index] = BlendTextPixel(underpaint, color, coverage);
    }
  }
  SelectObject(mask_context, previous_bitmap);
  DeleteObject(mask_bitmap);
  DeleteDC(mask_context);
}


bool TextRenderSmokeTest(HWND window) {
  constexpr int kWidth = 180;
  constexpr int kHeight = 60;
  const Rgb background{234, 245, 255};
  const Rgb text_color{24, 61, 87};
  const uint32_t background_pixel =
      PremultipliedColor(background.red, background.green, background.blue, 255);
  std::vector<uint32_t> pixels(static_cast<size_t>(kWidth) * static_cast<size_t>(kHeight),
                               background_pixel);
  HFONT font = CreateOverlayFont(window, 18, FW_SEMIBOLD);
  if (font == nullptr) return false;
  DrawTextLine(pixels.data(), kWidth, kHeight, L"\u6d4b\u8bd5", RECT{0, 0, kWidth, kHeight},
               font, text_color, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  DeleteObject(font);
  for (const uint32_t pixel : pixels) {
    const BYTE red = static_cast<BYTE>((pixel >> 16U) & 0xffU);
    const BYTE green = static_cast<BYTE>((pixel >> 8U) & 0xffU);
    const BYTE blue = static_cast<BYTE>(pixel & 0xffU);
    if (red < 100 && green < 140 && blue < 170) return true;
  }
  return false;
}

void FillPixelRect(uint32_t* pixels, int width, int height, int left, int top,
                   int right, int bottom, uint32_t color) {
  left = std::clamp(left, 0, width);
  right = std::clamp(right, 0, width);
  top = std::clamp(top, 0, height);
  bottom = std::clamp(bottom, 0, height);
  for (int y = top; y < bottom; ++y) {
    for (int x = left; x < right; ++x) {
      pixels[static_cast<size_t>(y) * static_cast<size_t>(width) +
             static_cast<size_t>(x)] = color;
    }
  }
}

void BlendPixel(uint32_t* pixels, int width, int height, int x, int y,
                Rgb color, BYTE alpha) {
  if (x < 0 || x >= width || y < 0 || y >= height || alpha == 0) return;
  const size_t index = static_cast<size_t>(y) * static_cast<size_t>(width) +
                       static_cast<size_t>(x);
  pixels[index] = BlendTextPixel(pixels[index], color, alpha);
}

void DrawLine(uint32_t* pixels, int width, int height, int x0, int y0,
              int x1, int y1, Rgb color, BYTE alpha, int thickness = 1) {
  const int dx = std::abs(x1 - x0);
  const int sx = x0 < x1 ? 1 : -1;
  const int dy = -std::abs(y1 - y0);
  const int sy = y0 < y1 ? 1 : -1;
  int error = dx + dy;
  const int radius = std::max(0, thickness - 1) / 2;
  for (;;) {
    for (int offset_y = -radius; offset_y <= radius; ++offset_y) {
      for (int offset_x = -radius; offset_x <= radius; ++offset_x) {
        BlendPixel(pixels, width, height, x0 + offset_x, y0 + offset_y, color, alpha);
      }
    }
    if (x0 == x1 && y0 == y1) break;
    const int twice_error = 2 * error;
    if (twice_error >= dy) { error += dy; x0 += sx; }
    if (twice_error <= dx) { error += dx; y0 += sy; }
  }
}

void FillCircle(uint32_t* pixels, int width, int height, int center_x,
                int center_y, int radius, Rgb color, BYTE alpha) {
  const int radius_squared = radius * radius;
  for (int y = center_y - radius; y <= center_y + radius; ++y) {
    for (int x = center_x - radius; x <= center_x + radius; ++x) {
      const int dx = x - center_x;
      const int dy = y - center_y;
      if (dx * dx + dy * dy <= radius_squared) {
        BlendPixel(pixels, width, height, x, y, color, alpha);
      }
    }
  }
}

void DrawCircleOutline(uint32_t* pixels, int width, int height, int center_x,
                       int center_y, int radius, Rgb color, BYTE alpha,
                       int thickness = 1) {
  const int outer_squared = radius * radius;
  const int inner_radius = std::max(0, radius - thickness);
  const int inner_squared = inner_radius * inner_radius;
  for (int y = center_y - radius; y <= center_y + radius; ++y) {
    for (int x = center_x - radius; x <= center_x + radius; ++x) {
      const int dx = x - center_x;
      const int dy = y - center_y;
      const int distance_squared = dx * dx + dy * dy;
      if (distance_squared <= outer_squared && distance_squared >= inner_squared) {
        BlendPixel(pixels, width, height, x, y, color, alpha);
      }
    }
  }
}

void FillRoundedPixelRect(uint32_t* pixels, int width, int height, int left, int top,
                          int right, int bottom, int radius, uint32_t color);

void DrawAudioBadge(uint32_t* pixels, int width, int height, int center_x,
                    int center_y, UINT dpi, const OverlayThemePalette& palette,
                    BYTE background_alpha) {
  const int glow_radius = MulDiv(22, static_cast<int>(dpi), 96);
  const int circle_radius = MulDiv(17, static_cast<int>(dpi), 96);
  for (int y = center_y - glow_radius; y <= center_y + glow_radius; ++y) {
    for (int x = center_x - glow_radius; x <= center_x + glow_radius; ++x) {
      const int dx = x - center_x;
      const int dy = y - center_y;
      const int distance_squared = dx * dx + dy * dy;
      if (distance_squared <= glow_radius * glow_radius) {
        const double falloff = 1.0 - std::sqrt(static_cast<double>(distance_squared)) /
                                       static_cast<double>(glow_radius);
        const BYTE alpha = static_cast<BYTE>(std::clamp(
            static_cast<int>(falloff * falloff * 48.0), 0, 48));
        BlendPixel(pixels, width, height, x, y, palette.accent,
                   static_cast<BYTE>(alpha * background_alpha / 255));
      }
    }
  }
  FillCircle(pixels, width, height, center_x, center_y, circle_radius,
             palette.accent, static_cast<BYTE>(110 * background_alpha / 255));
  DrawCircleOutline(pixels, width, height, center_x, center_y, circle_radius,
                    palette.border, static_cast<BYTE>(235 * background_alpha / 255),
                    MulDiv(1, static_cast<int>(dpi), 96));
  const int bar_width = std::max(2, MulDiv(2, static_cast<int>(dpi), 96));
  const int gap = std::max(2, MulDiv(4, static_cast<int>(dpi), 96));
  const int heights[] = {5, 10, 14, 8, 12};
  const int total_width = 5 * bar_width + 4 * gap;
  const int start_x = center_x - total_width / 2;
  const int base_y = center_y;
  for (int index = 0; index < 5; ++index) {
    const int x = start_x + index * (bar_width + gap);
    const int bar_height = MulDiv(heights[index], static_cast<int>(dpi), 96);
    FillRoundedPixelRect(pixels, width, height, x, base_y - bar_height / 2,
                         x + bar_width, base_y + bar_height / 2 + 1,
                         bar_width / 2, PremultipliedColor(255, 255, 255, background_alpha));
  }
}

void DrawPanelBorder(uint32_t* pixels, int width, int height,
                     const OverlayThemePalette& palette, BYTE background_alpha = 255) {
  for (int y = 0; y < height; ++y) {
    for (int x = 0; x < width; ++x) {
      const size_t index = static_cast<size_t>(y) * static_cast<size_t>(width) +
                           static_cast<size_t>(x);
      if (pixels[index] == 0) continue;
      const bool edge = pixels[index] != 0 &&
          (x == 0 || y == 0 || x == width - 1 || y == height - 1 ||
           pixels[index - 1] == 0 || pixels[index + 1] == 0 ||
           pixels[index - width] == 0 || pixels[index + width] == 0);
      if (edge) BlendPixel(pixels, width, height, x, y, palette.border,
                          static_cast<BYTE>(190 * background_alpha / 255));
    }
  }
}

void DrawRoundedOutline(uint32_t* pixels, int width, int height, RECT bounds,
                        int radius, Rgb color, BYTE alpha) {
  bounds.left = std::clamp(static_cast<int>(bounds.left), 0, width);
  bounds.right = std::clamp(static_cast<int>(bounds.right), 0, width);
  bounds.top = std::clamp(static_cast<int>(bounds.top), 0, height);
  bounds.bottom = std::clamp(static_cast<int>(bounds.bottom), 0, height);
  const int thickness = std::max(1, radius / 5);
  const int inner_radius = std::max(0, radius - thickness);
  const int inner_left = bounds.left + thickness;
  const int inner_top = bounds.top + thickness;
  const int inner_right = bounds.right - thickness;
  const int inner_bottom = bounds.bottom - thickness;
  for (int y = bounds.top; y < bounds.bottom; ++y) {
    for (int x = bounds.left; x < bounds.right; ++x) {
      const int outer_dx = x < bounds.left + radius ? bounds.left + radius - x - 1
          : x >= bounds.right - radius ? x - (bounds.right - radius) : 0;
      const int outer_dy = y < bounds.top + radius ? bounds.top + radius - y - 1
          : y >= bounds.bottom - radius ? y - (bounds.bottom - radius) : 0;
      const bool inside_outer = outer_dx == 0 || outer_dy == 0 ||
          outer_dx * outer_dx + outer_dy * outer_dy <= radius * radius;
      const int inner_dx = x < inner_left + inner_radius ? inner_left + inner_radius - x - 1
          : x >= inner_right - inner_radius ? x - (inner_right - inner_radius) : 0;
      const int inner_dy = y < inner_top + inner_radius ? inner_top + inner_radius - y - 1
          : y >= inner_bottom - inner_radius ? y - (inner_bottom - inner_radius) : 0;
      const bool inside_inner = x >= inner_left && x < inner_right &&
          y >= inner_top && y < inner_bottom &&
          (inner_dx == 0 || inner_dy == 0 ||
           inner_dx * inner_dx + inner_dy * inner_dy <= inner_radius * inner_radius);
      if (inside_outer && !inside_inner) BlendPixel(pixels, width, height, x, y, color, alpha);
    }
  }
}

void DrawMountainLineArt(uint32_t* pixels, int width, int height, UINT dpi,
                         const OverlayThemePalette& palette, BYTE background_alpha = 255) {
  const int scale = static_cast<int>(dpi);
  const int right = width - MulDiv(14, scale, 96);
  const int bottom = height - MulDiv(8, scale, 96);
  const int span = MulDiv(190, scale, 96);
  const int rise = MulDiv(45, scale, 96);
  const BYTE alpha = static_cast<BYTE>(54 * background_alpha / 255);
  const BYTE detail_alpha = static_cast<BYTE>(39 * background_alpha / 255);
  const POINT ridge[] = {
      {right - span, bottom}, {right - MulDiv(166, scale, 96), bottom - MulDiv(14, scale, 96)},
      {right - MulDiv(150, scale, 96), bottom - MulDiv(8, scale, 96)},
      {right - MulDiv(118, scale, 96), bottom - rise},
      {right - MulDiv(104, scale, 96), bottom - MulDiv(26, scale, 96)},
      {right - MulDiv(82, scale, 96), bottom - MulDiv(33, scale, 96)},
      {right - MulDiv(57, scale, 96), bottom - MulDiv(10, scale, 96)},
      {right, bottom - MulDiv(5, scale, 96)},
  };
  for (size_t index = 1; index < std::size(ridge); ++index) {
    DrawLine(pixels, width, height, ridge[index - 1].x, ridge[index - 1].y,
             ridge[index].x, ridge[index].y, palette.mountain, alpha, 1);
  }
  DrawLine(pixels, width, height, right - MulDiv(118, scale, 96), bottom - rise,
           right - MulDiv(126, scale, 96), bottom - MulDiv(24, scale, 96),
           palette.mountain, detail_alpha, 1);
  DrawLine(pixels, width, height, right - MulDiv(104, scale, 96), bottom - MulDiv(26, scale, 96),
           right - MulDiv(98, scale, 96), bottom - MulDiv(16, scale, 96),
           palette.mountain, detail_alpha, 1);
}

void FillRoundedPixelRect(uint32_t* pixels, int width, int height, int left, int top,
                          int right, int bottom, int radius, uint32_t color) {
  left = std::clamp(left, 0, width);
  right = std::clamp(right, 0, width);
  top = std::clamp(top, 0, height);
  bottom = std::clamp(bottom, 0, height);
  const int rect_width = right - left;
  const int rect_height = bottom - top;
  if (rect_width <= 0 || rect_height <= 0) return;
  const int clamped_radius = std::min(radius, std::min(rect_width, rect_height) / 2);
  const int radius_squared = clamped_radius * clamped_radius;
  for (int y = top; y < bottom; ++y) {
    for (int x = left; x < right; ++x) {
      int dx = 0;
      int dy = 0;
      if (x < left + clamped_radius) dx = left + clamped_radius - x - 1;
      else if (x >= right - clamped_radius) dx = x - (right - clamped_radius);
      if (y < top + clamped_radius) dy = top + clamped_radius - y - 1;
      else if (y >= bottom - clamped_radius) dy = y - (bottom - clamped_radius);
      if (dx == 0 || dy == 0 || dx * dx + dy * dy <= radius_squared) {
        pixels[static_cast<size_t>(y) * static_cast<size_t>(width) +
               static_cast<size_t>(x)] = color;
      }
    }
  }
}

int OverlayToolbarButtonWidth(UINT dpi) {
  // Seven concise labels still fit inside the minimum 360 px window.
  return MulDiv(46, static_cast<int>(dpi), 96);
}

RECT OverlayControlBounds(int width, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int control_width = OverlayToolbarButtonWidth(dpi) * kControlButtonCount;
  const int control_height = MulDiv(kToolbarHeight, static_cast<int>(dpi), 96);
  return RECT{std::max(padding, width - padding - control_width), padding,
              std::max(padding, width - padding), padding + control_height};
}

int OverlaySettingsHeight(const OverlayState& state, UINT dpi) {
  const int extra_height = state.opacity_details_expanded ? kSettingsExpandedHeight : 0;
  return MulDiv(kSettingsHeight + extra_height, static_cast<int>(dpi), 96);
}

bool IsOverlayInteractiveAt(HWND window, POINT screen_point) {
  const OverlayState* state = StateFor(window);
  if (state == nullptr) return true;
  RECT frame{};
  if (!GetWindowRect(window, &frame) || PtInRect(&frame, screen_point) == FALSE) {
    return true;
  }

  POINT point = screen_point;
  ScreenToClient(window, &point);
  RECT client{};
  GetClientRect(window, &client);
  const UINT dpi = GetDpiForWindow(window);
  const int resize_grip = MulDiv(kResizeGrip, static_cast<int>(dpi), 96);
  if (point.x < resize_grip || point.x >= client.right - resize_grip ||
      point.y < resize_grip || point.y >= client.bottom - resize_grip) {
    return true;
  }
  if (state->show_settings) return true;

  const RECT controls = OverlayControlBounds(client.right, dpi);
  return point.y >= controls.top && point.y < controls.bottom;
}

void SetOverlayClickThrough(HWND window, bool enabled) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  if (state->show_settings) enabled = false;
  if (state->click_through_active == enabled) return;

  LONG_PTR styles = GetWindowLongPtrW(window, GWL_EXSTYLE);
  const LONG_PTR updated = enabled ? styles | WS_EX_TRANSPARENT
                                   : styles & ~static_cast<LONG_PTR>(WS_EX_TRANSPARENT);
  if (updated != styles) {
    SetWindowLongPtrW(window, GWL_EXSTYLE, updated);
    SetWindowPos(window, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                     SWP_FRAMECHANGED);
  }
  state->click_through_active = enabled;
}

// One bounded poll also covers the transparent body, where WM_MOUSELEAVE is
// not reliable. Never wait for a second mouse move after re-enabling hit tests.
struct OverlayRenderProbe {
  BYTE background_alpha = 0;
  BYTE minimum_text_alpha = 255;
  BYTE window_alpha = 0;
  bool window_updated = false;
};

void RenderOverlay(HWND window, std::vector<uint32_t>* rendered_pixels = nullptr,
                   OverlayRenderProbe* probe = nullptr);
void SetControlsVisible(HWND window, bool visible);
int OverlayHoverHeight(UINT dpi);

void UpdateControlsHover(HWND window, POINT screen_point) {
  OverlayState* state = StateFor(window);
  if (state == nullptr || state->show_settings || GetCapture() == window) return;
  POINT point = screen_point;
  ScreenToClient(window, &point);
  RECT client{};
  GetClientRect(window, &client);
  const bool inside = PtInRect(&client, point) != FALSE;
  // Reveal controls over the whole overlay, including the click-through body.
  // The visible-window poll still observes hover while WS_EX_TRANSPARENT is set.
  const bool hovered = inside;
  SetOverlayClickThrough(window, inside && !IsOverlayInteractiveAt(window, screen_point));
  SetControlsVisible(window, hovered);
}

void ClearControlsHover(HWND window) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  TRACKMOUSEEVENT track{sizeof(TRACKMOUSEEVENT), TME_CANCEL | TME_LEAVE, window, 0};
  TrackMouseEvent(&track);
  state->tracking_mouse_leave = false;
  SetControlsVisible(window, false);
}

int OverlayOpacityDetailRows(const OverlayState& state) {
  return state.opacity_details_expanded ? 2 : 0;
}

int OverlayFontRow(const OverlayState& state) {
  return 1 + OverlayOpacityDetailRows(state);
}

int OverlayLineHeightRow(const OverlayState& state) {
  return 2 + OverlayOpacityDetailRows(state);
}

int OverlayFontFamilyRow(const OverlayState& state) {
  return 3 + OverlayOpacityDetailRows(state);
}

int OverlayThemeRow(const OverlayState& state) {
  return 4 + OverlayOpacityDetailRows(state);
}

int OverlayTextColorRow(const OverlayState& state) {
  return 5 + OverlayOpacityDetailRows(state);
}

int OverlayBoldRow(const OverlayState& state) {
  return 6 + OverlayOpacityDetailRows(state);
}

int OverlayItalicRow(const OverlayState& state) {
  return 7 + OverlayOpacityDetailRows(state);
}

int OverlayAlignmentRow(const OverlayState& state) {
  return 8 + OverlayOpacityDetailRows(state);
}

int OverlayHideBackgroundRow(const OverlayState& state) {
  return 9 + OverlayOpacityDetailRows(state);
}

int OverlaySettingsRowGap(UINT dpi) {
  return MulDiv(kSettingsRowGap, static_cast<int>(dpi), 96);
}

int OverlaySettingsRowY(int panel_top, int row, UINT dpi) {
  const int top = MulDiv(kSettingsHeaderHeight + 22, static_cast<int>(dpi), 96);
  return panel_top + top + OverlaySettingsRowGap(dpi) * row;
}

int OverlayOpacityRowY(int panel_top, UINT dpi) {
  return OverlaySettingsRowY(panel_top, 0, dpi);
}

enum SettingsOptionIndex {
  kOptionBold,
  kOptionItalic,
  kOptionAlignLeft,
  kOptionAlignCenter,
  kOptionAlignRight,
  kOptionReset,
  kOptionHideTextBackground,
  kOptionBack,
  kSettingsOptionCount,
};

std::array<RECT, kSettingsOptionCount> OverlaySettingsOptionBounds(
    int width, int panel_top, const OverlayState& state, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int chip_height = MulDiv(26, static_cast<int>(dpi), 96);
  const int bold_y = OverlaySettingsRowY(panel_top, OverlayBoldRow(state), dpi);
  const int italic_y = OverlaySettingsRowY(panel_top, OverlayItalicRow(state), dpi);
  const int align_y = OverlaySettingsRowY(panel_top, OverlayAlignmentRow(state), dpi);
  const int hide_y = OverlaySettingsRowY(panel_top, OverlayHideBackgroundRow(state), dpi);
  std::array<RECT, kSettingsOptionCount> bounds{};
  const int row_left = padding;
  const int row_right = width - padding;
  bounds[kOptionBold] = RECT{row_left, bold_y - chip_height / 2,
                             row_right, bold_y + chip_height / 2};
  bounds[kOptionItalic] = RECT{row_left, italic_y - chip_height / 2,
                               row_right, italic_y + chip_height / 2};
  const int alignment_label_width = MulDiv(104, static_cast<int>(dpi), 96);
  const int align_left = row_left + alignment_label_width;
  const int align_right = row_right;
  const int align_gap = MulDiv(8, static_cast<int>(dpi), 96);
  const int align_width = (align_right - align_left - align_gap * 2) / 3;
  for (int index = 0; index < 3; ++index) {
    const int left = align_left + index * (align_width + align_gap);
    bounds[static_cast<size_t>(kOptionAlignLeft + index)] =
        RECT{left, align_y - chip_height / 2, left + align_width,
             align_y + chip_height / 2};
  }
  const int header_y = panel_top + MulDiv(kSettingsHeaderHeight / 2,
                                          static_cast<int>(dpi), 96);
  const int action_width = MulDiv(96, static_cast<int>(dpi), 96);
  bounds[kOptionReset] = RECT{row_right - action_width, header_y - chip_height / 2,
                              row_right, header_y + chip_height / 2};
  const int back_width = MulDiv(32, static_cast<int>(dpi), 96);
  bounds[kOptionBack] = RECT{row_left, header_y - chip_height / 2,
                             row_left + back_width, header_y + chip_height / 2};
  bounds[kOptionHideTextBackground] = RECT{row_left, hide_y - chip_height / 2,
                                            row_right, hide_y + chip_height / 2};
  return bounds;
}

RECT OverlaySettingsTitleBounds(const RECT& back, const RECT& reset, UINT dpi) {
  const int gap = MulDiv(10, static_cast<int>(dpi), 96);
  return RECT{back.right + gap, back.top, reset.left - gap, back.bottom};
}

int OverlayCompactHeight(const OverlayState& state, UINT dpi) {
  const int font_size = std::clamp(state.font_size, 12, 48);
  const int line_height = std::max(
      MulDiv(static_cast<int>(font_size * state.line_height + 8.0),
             static_cast<int>(dpi), 96),
      MulDiv(28, static_cast<int>(dpi), 96));
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int minimum = MulDiv(kMinimumContentHeight, static_cast<int>(dpi), 96);
  return std::max(minimum, line_height * 2 + padding * 2);
}

int OverlayHoverHeight(UINT dpi) {
  return MulDiv(kToolbarHeight + 4, static_cast<int>(dpi), 96);
}

void SetControlsVisible(HWND window, bool visible) {
  OverlayState* state = StateFor(window);
  if (state == nullptr || state->controls_visible == visible || state->show_settings) return;
  const UINT dpi = GetDpiForWindow(window);
  state->controls_visible = visible;
  RECT frame{};
  if (GetWindowRect(window, &frame)) {
    const int current_height = frame.bottom - frame.top;
    const int hover_height = OverlayHoverHeight(dpi);
    const int next_height = std::max(
        MulDiv(kMinimumContentHeight, static_cast<int>(dpi), 96),
        current_height + (visible ? hover_height : -hover_height));
    SetWindowPos(window, nullptr, frame.left, frame.top,
                 frame.right - frame.left, next_height,
                 SWP_NOZORDER | SWP_NOACTIVATE);
  }
  RenderOverlay(window);
}

int OverlayThemeChipWidth(UINT dpi) {
  return MulDiv(58, static_cast<int>(dpi), 96);
}

int OverlayTextColorChipWidth(UINT dpi) {
  return MulDiv(54, static_cast<int>(dpi), 96);
}

int OverlaySliderLabelWidth(UINT dpi) {
  return MulDiv(92, static_cast<int>(dpi), 96);
}

int OverlayTextFormat(int text_align) {
  switch (text_align) {
    case 0: return DT_LEFT;
    case 2: return DT_RIGHT;
    default: return DT_CENTER;
  }
}

std::wstring SliderValueDisplay(double value, double minimum, double maximum) {
  if (maximum <= 1.0) {
    return std::to_wstring(static_cast<int>(value * 100.0 + 0.5)) + L"%";
  }
  if (maximum < 3.0) {
    const int tenths = static_cast<int>(value * 10.0 + 0.5);
    return std::to_wstring(tenths / 10) + L"." + std::to_wstring(tenths % 10);
  }
  return std::to_wstring(static_cast<int>(value + 0.5));
}

int NextFontSize(int current) {
  constexpr int values[] = {12, 14, 16, 18, 20, 22, 24, 28, 32, 36, 40, 48};
  for (const int value : values) {
    if (value > current) return value;
  }
  return values[0];
}

double NextLineHeight(double current) {
  constexpr double values[] = {1.15, 1.25, 1.35, 1.5, 1.65, 1.8, 2.0, 2.2};
  for (const double value : values) {
    if (value > current + 0.001) return value;
  }
  return values[0];
}

void DrawSlider(uint32_t* pixels, int width, int height, HFONT font,
                const OverlayThemePalette& palette,
                const wchar_t* label, double value, double minimum,
                double maximum, int y, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int label_width = OverlaySliderLabelWidth(dpi);
  const int slider_left = padding + label_width;
  const int slider_right = width - padding - MulDiv(56, static_cast<int>(dpi), 96);
  const int clamped_y = std::clamp(y, 0, height - 1);
  const int label_half_height = MulDiv(14, static_cast<int>(dpi), 96);
  DrawTextLine(pixels, width, height, label,
               RECT{padding, clamped_y - label_half_height, padding + label_width,
                    clamped_y + label_half_height},
               font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  const int track_y = clamped_y;
  const int track_height = MulDiv(4, static_cast<int>(dpi), 96);
  FillRoundedPixelRect(pixels, width, height, slider_left, track_y - track_height / 2,
                       slider_right, track_y + (track_height + 1) / 2,
                       track_height / 2,
                       PremultipliedColor(palette.slider_track.red,
                                          palette.slider_track.green,
                                          palette.slider_track.blue, 255));
  const double ratio = maximum <= minimum
      ? 0.0
      : std::clamp((value - minimum) / (maximum - minimum), 0.0, 1.0);
  const int thumb_x = slider_left + static_cast<int>((slider_right - slider_left) * ratio);
  FillRoundedPixelRect(pixels, width, height, slider_left, track_y - track_height / 2,
                       thumb_x, track_y + (track_height + 1) / 2,
                       track_height / 2,
                       PremultipliedColor(palette.accent.red, palette.accent.green,
                                          palette.accent.blue, 255));
  FillCircle(pixels, width, height, thumb_x, track_y,
             MulDiv(7, static_cast<int>(dpi), 96), palette.border, 230);
  FillCircle(pixels, width, height, thumb_x, track_y,
             MulDiv(4, static_cast<int>(dpi), 96), palette.active_text, 255);
  DrawTextLine(pixels, width, height, SliderValueDisplay(value, minimum, maximum),
               RECT{slider_right + 6, clamped_y - label_half_height,
                    width - padding, clamped_y + label_half_height},
               font, kSettingsText, DT_RIGHT | DT_VCENTER | DT_SINGLELINE);
}

RECT OverlayDropdownBounds(int width, int y, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int left = padding + OverlaySliderLabelWidth(dpi);
  return RECT{left, y - MulDiv(14, static_cast<int>(dpi), 96),
              width - padding, y + MulDiv(14, static_cast<int>(dpi), 96)};
}

void DrawOverlayIcon(uint32_t* pixels, int width, int height, HFONT icon_font,
                     const RECT& bounds, wchar_t glyph, Rgb color);

void DrawDropdown(uint32_t* pixels, int width, int height, HFONT font, HFONT icon_font,
                  const OverlayThemePalette& palette, const wchar_t* label,
                  const std::wstring& value, int y, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const RECT bounds = OverlayDropdownBounds(width, y, dpi);
  DrawTextLine(pixels, width, height, label,
               RECT{padding, bounds.top, bounds.left - MulDiv(8, static_cast<int>(dpi), 96),
                    bounds.bottom},
               font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  FillRoundedPixelRect(pixels, width, height, bounds.left, bounds.top,
                       bounds.right, bounds.bottom,
                       MulDiv(7, static_cast<int>(dpi), 96),
                       PremultipliedColor(kSettingsControlFill.red,
                                          kSettingsControlFill.green,
                                          kSettingsControlFill.blue, 255));
  DrawRoundedOutline(pixels, width, height, bounds,
                     MulDiv(7, static_cast<int>(dpi), 96), kSettingsControlBorder, 255);
  DrawTextLine(pixels, width, height, value,
               RECT{bounds.left + MulDiv(10, static_cast<int>(dpi), 96),
                    bounds.top, bounds.right - MulDiv(32, static_cast<int>(dpi), 96),
                    bounds.bottom},
               font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  DrawOverlayIcon(pixels, width, height, icon_font,
                  RECT{bounds.right - MulDiv(26, static_cast<int>(dpi), 96), bounds.top,
                       bounds.right - MulDiv(8, static_cast<int>(dpi), 96), bounds.bottom},
                  static_cast<wchar_t>(0xe70d), kSettingsText);
}

void DrawThemeChip(uint32_t* pixels, int width, int height, HFONT font,
                   const OverlayThemePalette& palette, const wchar_t* label,
                   int left, int top, int chip_width, int chip_height, bool selected) {
  const Rgb background = selected ? kSettingsSelectedFill : kSettingsControlFill;
  FillRoundedPixelRect(pixels, width, height, left, top, left + chip_width,
                       top + chip_height, chip_height / 2,
                       PremultipliedColor(background.red, background.green,
                                          background.blue, 255));
  DrawRoundedOutline(pixels, width, height,
                     RECT{left, top, left + chip_width, top + chip_height},
                     chip_height / 2,
                     selected ? palette.accent : kSettingsControlBorder, 255);
  DrawTextLine(pixels, width, height, label,
               RECT{left, top, left + chip_width, top + chip_height}, font,
               kSettingsText,
               DT_CENTER | DT_VCENTER | DT_SINGLELINE);
}

void DrawSettingsToggle(uint32_t* pixels, int width, int height, HFONT font,
                        const OverlayThemePalette& palette, const wchar_t* label,
                        const RECT& bounds, bool selected, UINT dpi) {
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int switch_width = MulDiv(38, static_cast<int>(dpi), 96);
  const int switch_height = MulDiv(20, static_cast<int>(dpi), 96);
  const int center_y = (bounds.top + bounds.bottom) / 2;
  const int switch_left = bounds.right - switch_width;
  DrawTextLine(pixels, width, height, label,
               RECT{bounds.left, bounds.top, switch_left - padding, bounds.bottom},
               font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  const Rgb track = selected ? kSettingsSelectedFill : kSettingsControlFill;
  FillRoundedPixelRect(pixels, width, height, switch_left, center_y - switch_height / 2,
                       bounds.right, center_y + (switch_height + 1) / 2,
                       switch_height / 2,
                       PremultipliedColor(track.red, track.green, track.blue, 255));
  DrawRoundedOutline(pixels, width, height,
                     RECT{switch_left, center_y - switch_height / 2,
                          bounds.right, center_y + (switch_height + 1) / 2},
                     switch_height / 2,
                     selected ? palette.accent : kSettingsControlBorder, 255);
  const int inset = MulDiv(3, static_cast<int>(dpi), 96);
  const int knob_radius = (switch_height - 2 * inset) / 2;
  const int knob_x = selected ? bounds.right - inset - knob_radius
                              : switch_left + inset + knob_radius;
  FillCircle(pixels, width, height, knob_x, center_y, knob_radius,
             kSettingsText, 255);
}

void DrawOverlayIcon(uint32_t* pixels, int width, int height, HFONT icon_font,
                     const RECT& bounds, wchar_t glyph, Rgb color) {
  DrawTextLine(pixels, width, height, std::wstring(1, glyph), bounds,
               icon_font, color, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
}

void RenderOverlay(HWND window, std::vector<uint32_t>* rendered_pixels,
                   OverlayRenderProbe* probe) {
  DiagnosticStageScope diagnostic_stage(20);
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
  HBITMAP bitmap = CreateDIBSection(screen, &bitmap_info, DIB_RGB_COLORS, &raw_pixels,
                                    nullptr, 0);
  if (memory == nullptr || bitmap == nullptr || raw_pixels == nullptr) {
    if (bitmap != nullptr) DeleteObject(bitmap);
    if (memory != nullptr) DeleteDC(memory);
    ReleaseDC(nullptr, screen);
    return;
  }

  const HGDIOBJ previous_bitmap = SelectObject(memory, bitmap);
  auto* pixels = static_cast<uint32_t*>(raw_pixels);
  const size_t pixel_count = static_cast<size_t>(width) * static_cast<size_t>(height);
  std::memset(raw_pixels, 0, pixel_count * sizeof(uint32_t));

  const UINT dpi = GetDpiForWindow(window);
  const OverlayThemePalette& palette = ThemePalette(state->theme);
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int settings_height = state->show_settings ? OverlaySettingsHeight(*state, dpi) : 0;
  const RECT controls = OverlayControlBounds(width, dpi);
  const int body_font_size = std::clamp(state->font_size, 12, 48);
  const int line_height = std::max(
      MulDiv(static_cast<int>(body_font_size * state->line_height + 8.0),
             static_cast<int>(dpi), 96),
      MulDiv(28, static_cast<int>(dpi), 96));
  const bool toolbar_visible = state->controls_visible && !state->show_settings;
  const int content_top = toolbar_visible
      ? controls.bottom + MulDiv(4, static_cast<int>(dpi), 96)
      : padding;
  const int content_bottom = std::max(content_top, height - settings_height - padding);
  const int available_height = std::max(0, content_bottom - content_top);
  const int line_count = static_cast<int>(state->lines.size());
  const int line_box_height = line_height * 2;
  const int visible_lines = line_count == 0
      ? 0
      : std::clamp(available_height / line_box_height, 1,
                   std::min(3, line_count));
  const int before = visible_lines >= 3 ? 1 : 0;
  const int first_line = line_count == 0
      ? 0
      : std::clamp(state->active_line - before, 0, line_count - visible_lines);

  // Background opacity has no effect on glyphs, including context lines.
  // Ignore legacy text-opacity preferences and keep the source alpha at 255.
  const BYTE content_alpha = kReadingTextAlpha;
  const int text_outline_width = std::max(1, MulDiv(1, static_cast<int>(dpi), 96));
  const BYTE background_alpha = static_cast<BYTE>(
      std::clamp(state->background_opacity, 0.0, 1.0) * 255.0);
  const bool show_glass = !state->hide_text_background && background_alpha > 0;
  if (probe != nullptr) {
    probe->background_alpha = show_glass ? background_alpha : 0;
    probe->minimum_text_alpha = content_alpha;
  }
  if (state->show_settings) {
    FillRoundedRect(pixels, width, height, MulDiv(18, static_cast<int>(dpi), 96),
                    PremultipliedColor(palette.settings_background.red,
                                       palette.settings_background.green,
                                       palette.settings_background.blue,
                                       kSettingsSurfaceOpacity));
    DrawPanelBorder(pixels, width, height, palette);
    DrawMountainLineArt(pixels, width, height, dpi, palette);
    if (state->opacity_details_expanded) {
      const int details_y = OverlayOpacityRowY(height - settings_height, dpi) +
          OverlaySettingsRowGap(dpi);
      const int content_y = OverlaySettingsRowY(height - settings_height, 2, dpi);
      RECT group_bounds{padding, details_y - MulDiv(17, static_cast<int>(dpi), 96),
                         width - padding, content_y + MulDiv(17, static_cast<int>(dpi), 96)};
      FillRoundedPixelRect(pixels, width, height, group_bounds.left, group_bounds.top,
                           group_bounds.right, group_bounds.bottom,
                           MulDiv(12, static_cast<int>(dpi), 96),
                           PremultipliedColor(palette.settings_background.red,
                                              palette.settings_background.green,
                                              palette.settings_background.blue, 255));
      DrawRoundedOutline(pixels, width, height, group_bounds,
                         MulDiv(12, static_cast<int>(dpi), 96), palette.border, 70);
    }
  } else if (show_glass) {
    FillRoundedRect(pixels, width, height, MulDiv(18, static_cast<int>(dpi), 96),
                  PremultipliedColor(palette.background.red, palette.background.green,
                                     palette.background.blue, background_alpha));
    DrawPanelBorder(pixels, width, height, palette, background_alpha);
    DrawMountainLineArt(pixels, width, height, dpi, palette, background_alpha);
  }

  HFONT toolbar_font = CreateOverlayFont(window, 12, FW_SEMIBOLD);
  HFONT icon_font = CreateOverlayIconFont(window, 17);
  HFONT normal_font = CreateOverlayFont(window, body_font_size,
                                        state->is_bold ? FW_BOLD : FW_NORMAL,
                                        state->is_italic,
                                        FontFamilyName(state->font_family), ANTIALIASED_QUALITY);
  HFONT active_font = CreateOverlayFont(window, body_font_size + 1, FW_BOLD,
                                        state->is_italic,
                                        FontFamilyName(state->font_family), ANTIALIASED_QUALITY);

  if (line_count == 0 && !state->show_settings) {
    const int center_y = content_top + available_height / 2;
    if (show_glass) {
      DrawAudioBadge(pixels, width, height, padding + MulDiv(24, static_cast<int>(dpi), 96),
                     center_y, dpi, palette, background_alpha);
    }
    RECT empty_bounds{padding + MulDiv(52, static_cast<int>(dpi), 96), content_top,
                      width - padding, content_bottom};
    DrawTextLine(pixels, width, height, L"\u7b49\u5f85\u6717\u8bfb\u5185\u5bb9\u2026", empty_bounds,
                 normal_font, ContentTextColor(state->text_color_mode, palette, false),
                 DT_LEFT | DT_VCENTER | DT_SINGLELINE, content_alpha, text_outline_width);
  }

  const int centered_rows_top = content_top +
      std::max(0, (available_height - visible_lines * line_box_height) / 2);
  const int active_slot = line_count == 0 ? 0 : state->active_line - first_line;
  const int badge_center_y = visible_lines <= 1
      ? content_top + available_height / 2
      : centered_rows_top + active_slot * line_box_height + line_box_height / 2;
  if (line_count > 0 && !state->show_settings && show_glass) {
    DrawAudioBadge(pixels, width, height,
                   padding + MulDiv(24, static_cast<int>(dpi), 96),
                   badge_center_y, dpi, palette, background_alpha);
  }
  for (int slot = 0; slot < visible_lines && !state->show_settings; ++slot) {
    const int line_index = first_line + slot;
    const int top = visible_lines <= 1 ? content_top : centered_rows_top + slot * line_box_height;
    RECT text_bounds{padding + MulDiv(52, static_cast<int>(dpi), 96), top,
                     width - padding, visible_lines <= 1 ? content_bottom : top + line_box_height};
    const bool active = line_index == state->active_line;
    const int format = OverlayTextFormat(state->text_align) |
        (visible_lines <= 1 ? DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS
                            : DT_TOP | DT_WORDBREAK);
    const BYTE line_opacity = kReadingTextAlpha;
    if (probe != nullptr) {
      probe->minimum_text_alpha = std::min(probe->minimum_text_alpha, line_opacity);
    }
    DrawTextLine(pixels, width, height, state->lines[static_cast<size_t>(line_index)], text_bounds,
                 active ? active_font : normal_font,
                 ContentTextColor(state->text_color_mode, palette, active), format,
                 line_opacity, text_outline_width);
  }

  if (toolbar_visible) {
    // Hover controls need their own readable backing even at 0% reading
    // background. It disappears with the controls, never with the body text.
    FillRoundedPixelRect(pixels, width, height, controls.left, controls.top,
                         controls.right, controls.bottom,
                         MulDiv(12, static_cast<int>(dpi), 96),
                         PremultipliedColor(palette.settings_background.red,
                                            palette.settings_background.green,
                                            palette.settings_background.blue, 245));
    const int button_width = OverlayToolbarButtonWidth(dpi);
    const wchar_t toolbar_glyphs[] = {
        static_cast<wchar_t>(0xe892),
        static_cast<wchar_t>(state->is_playing ? 0xe769 : 0xe768),
        static_cast<wchar_t>(0xe893),
        static_cast<wchar_t>(0xe71a),
        static_cast<wchar_t>(0xe718),
        static_cast<wchar_t>(0xe713),
        static_cast<wchar_t>(0xe711),
    };
    for (int index = 0; index < kControlButtonCount; ++index) {
      const int left = controls.left + index * button_width;
      const bool selected = (index == 1 && state->is_playing) ||
                            (index == 4 && state->always_on_top);
      if (index == 1) {
        DrawCircleOutline(pixels, width, height, left + button_width / 2,
                          (controls.top + controls.bottom) / 2,
                          MulDiv(14, static_cast<int>(dpi), 96), palette.border,
                          state->is_playing ? 230 : 118,
                          MulDiv(1, static_cast<int>(dpi), 96));
      }
      const Rgb icon_color = index == 4 && state->always_on_top
          ? palette.accent
          : selected ? palette.active_text : palette.toolbar_text;
      DrawOverlayIcon(pixels, width, height, icon_font,
                      RECT{left, controls.top, left + button_width, controls.bottom},
                      toolbar_glyphs[index], icon_color);
    }
    DrawLine(pixels, width, height, padding, controls.bottom + MulDiv(3, static_cast<int>(dpi), 96),
             width - padding, controls.bottom + MulDiv(3, static_cast<int>(dpi), 96),
             palette.border, 82, 1);
  }

  if (state->show_settings) {
    const int panel_top = height - settings_height;
    const int row_gap = OverlaySettingsRowGap(dpi);
    const auto option_bounds =
        OverlaySettingsOptionBounds(width, panel_top, *state, dpi);
    const RECT back_bounds = option_bounds[kOptionBack];
    const RECT reset_bounds = option_bounds[kOptionReset];
    DrawOverlayIcon(pixels, width, height, icon_font,
                    back_bounds, static_cast<wchar_t>(0xe72b), kSettingsText);
    DrawTextLine(pixels, width, height, L"\u5916\u89c2\u8bbe\u7f6e",
                 OverlaySettingsTitleBounds(back_bounds, reset_bounds, dpi),
                 toolbar_font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
    DrawThemeChip(pixels, width, height, toolbar_font, palette, L"\u91cd\u7f6e\u5916\u89c2",
                  reset_bounds.left, reset_bounds.top,
                  reset_bounds.right - reset_bounds.left,
                  reset_bounds.bottom - reset_bounds.top, false);
    DrawLine(pixels, width, height, padding, panel_top + MulDiv(kSettingsHeaderHeight, static_cast<int>(dpi), 96),
             width - padding, panel_top + MulDiv(kSettingsHeaderHeight, static_cast<int>(dpi), 96),
             palette.border, 85, 1);
    const int opacity_y = OverlayOpacityRowY(panel_top, dpi);
    DrawSlider(pixels, width, height, toolbar_font, palette, L"\u80cc\u666f\u900f\u660e\u5ea6",
               state->background_opacity, 0.0, 1.0, opacity_y, dpi);
    if (state->opacity_details_expanded) {
      const int details_y = opacity_y + row_gap;
      DrawTextLine(pixels, width, height, L"\u6587\u5b57\u6e05\u6670\u5ea6",
                   RECT{padding, details_y - MulDiv(13, static_cast<int>(dpi), 96),
                        width - padding, details_y + MulDiv(13, static_cast<int>(dpi), 96)},
                   toolbar_font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
      DrawOverlayIcon(pixels, width, height, icon_font,
                      RECT{width - padding - MulDiv(22, static_cast<int>(dpi), 96),
                           details_y - MulDiv(10, static_cast<int>(dpi), 96),
                           width - padding, details_y + MulDiv(10, static_cast<int>(dpi), 96)},
                      static_cast<wchar_t>(0xe70e), kSettingsText);
      const int text_y = OverlaySettingsRowY(panel_top, 2, dpi);
      DrawTextLine(pixels, width, height, L"\u6b63\u6587\u59cb\u7ec8\u4e0d\u900f\u660e 100%",
                   RECT{padding, text_y - MulDiv(14, static_cast<int>(dpi), 96),
                        width - padding, text_y + MulDiv(14, static_cast<int>(dpi), 96)},
                   toolbar_font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
    }
    DrawDropdown(pixels, width, height, toolbar_font, icon_font, palette,
                 L"\u5b57\u53f7", std::to_wstring(state->font_size) + L"pt",
                 OverlaySettingsRowY(panel_top, OverlayFontRow(*state), dpi), dpi);
    DrawDropdown(pixels, width, height, toolbar_font, icon_font, palette,
                 L"\u884c\u8ddd", SliderValueDisplay(state->line_height, 1.15, 2.2),
                 OverlaySettingsRowY(panel_top, OverlayLineHeightRow(*state), dpi), dpi);
    const int family_y = OverlaySettingsRowY(panel_top, OverlayFontFamilyRow(*state), dpi);
    DrawDropdown(pixels, width, height, toolbar_font, icon_font, palette,
                 L"\u5b57\u4f53", FontFamilyName(state->font_family), family_y, dpi);
    DrawLine(pixels, width, height, padding, family_y + MulDiv(21, static_cast<int>(dpi), 96),
             width - padding, family_y + MulDiv(21, static_cast<int>(dpi), 96),
             palette.border, 72, 1);
    const int theme_y = OverlaySettingsRowY(panel_top, OverlayThemeRow(*state), dpi);
    const int theme_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
    const int chip_width = OverlayThemeChipWidth(dpi);
    const int chip_height = MulDiv(20, static_cast<int>(dpi), 96);
    const int chip_gap = MulDiv(6, static_cast<int>(dpi), 96);
    DrawTextLine(pixels, width, height, L"\u4e3b\u9898",
                 RECT{padding, theme_y - chip_height / 2, theme_left - 4,
                      theme_y + chip_height / 2}, toolbar_font, kSettingsText,
                 DT_LEFT | DT_VCENTER | DT_SINGLELINE);
    for (int theme = 0; theme < 3; ++theme) {
      const int chip_left = theme_left + theme * (chip_width + chip_gap);
      DrawThemeChip(pixels, width, height, toolbar_font, palette, ThemeName(theme),
                    chip_left, theme_y - chip_height / 2, chip_width, chip_height,
                    state->theme == theme);
    }
    const int text_color_y = OverlaySettingsRowY(panel_top, OverlayTextColorRow(*state), dpi);
    const int text_color_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
    const int text_color_chip_width = OverlayTextColorChipWidth(dpi);
    DrawTextLine(pixels, width, height, L"\u6587\u5b57",
                 RECT{padding, text_color_y - chip_height / 2, text_color_left - 4,
                      text_color_y + chip_height / 2}, toolbar_font, kSettingsText,
                 DT_LEFT | DT_VCENTER | DT_SINGLELINE);
    for (int mode = 0; mode < 4; ++mode) {
      const int chip_left = text_color_left + mode * (text_color_chip_width + chip_gap);
      DrawThemeChip(pixels, width, height, toolbar_font, palette, TextColorName(mode),
                    chip_left, text_color_y - chip_height / 2, text_color_chip_width,
                    chip_height, state->text_color_mode == mode);
    }
    DrawSettingsToggle(pixels, width, height, toolbar_font, palette,
                       L"\u7c97\u4f53", option_bounds[kOptionBold], state->is_bold, dpi);
    DrawSettingsToggle(pixels, width, height, toolbar_font, palette,
                       L"\u659c\u4f53", option_bounds[kOptionItalic], state->is_italic, dpi);
    const RECT align_left = option_bounds[kOptionAlignLeft];
    DrawTextLine(pixels, width, height, L"\u5bf9\u9f50\u65b9\u5f0f",
                 RECT{padding, align_left.top, align_left.left - MulDiv(8, static_cast<int>(dpi), 96), align_left.bottom},
                 toolbar_font, kSettingsText, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
    const wchar_t* alignment_labels[] = {L"\u5de6\u5bf9\u9f50", L"\u5c45\u4e2d", L"\u53f3\u5bf9\u9f50"};
    for (int index = 0; index < 3; ++index) {
      const RECT bounds = option_bounds[static_cast<size_t>(kOptionAlignLeft + index)];
      DrawThemeChip(pixels, width, height, toolbar_font, palette,
                    alignment_labels[index], bounds.left, bounds.top,
                    bounds.right - bounds.left, bounds.bottom - bounds.top,
                    state->text_align == index);
    }
    DrawSettingsToggle(pixels, width, height, toolbar_font, palette,
                       L"\u9690\u85cf\u6587\u5b57\u80cc\u666f",
                       option_bounds[kOptionHideTextBackground],
                       state->hide_text_background, dpi);
  }

  DeleteObject(toolbar_font);
  DeleteObject(icon_font);
  DeleteObject(normal_font);
  DeleteObject(active_font);

  if (!show_glass && !state->show_settings) {
    // Zero-alpha pixels cannot receive mouse input on a layered window. Keep
    // the existing hover/drag strip and resize edges hit-testable (1/255 alpha),
    // without painting a reading background or changing any text pixels.
    const RECT transparent_controls = OverlayControlBounds(width, dpi);
    const int grip = MulDiv(kResizeGrip, static_cast<int>(dpi), 96);
    for (int y = 0; y < height; ++y) {
      for (int x = 0; x < width; ++x) {
        if (x < grip || x >= width - grip || y < grip || y >= height - grip ||
            (y >= transparent_controls.top && y < transparent_controls.bottom)) {
          auto& pixel = pixels[static_cast<size_t>(y) * width + x];
          if (pixel == 0) pixel = 0x01000000;
        }
      }
    }
  }
  // The existing native self-test uses the exact pixels sent to the compositor.
  if (rendered_pixels != nullptr) {
    rendered_pixels->assign(pixels, pixels + pixel_count);
  }

  RECT frame{};
  GetWindowRect(window, &frame);
  POINT destination{frame.left, frame.top};
  POINT source{0, 0};
  SIZE size{width, height};
  BLENDFUNCTION blend{AC_SRC_OVER, 0, kWindowAlpha, AC_SRC_ALPHA};
  const BOOL updated = UpdateLayeredWindow(
      window, screen, &destination, &size, memory, &source, 0, &blend, ULW_ALPHA);
  if (probe != nullptr) {
    probe->window_alpha = blend.SourceConstantAlpha;
    probe->window_updated = updated != FALSE;
  }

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


enum class OverlayHitTarget {
  none,
  previous,
  play,
  next,
  stop,
  topmost,
  settings,
  close,
  opacity_toggle,
  background_opacity,
  font_size,
  line_height,
  font_family,
  bold,
  italic,
  align_left,
  align_center,
  align_right,
  theme_midnight,
  theme_sky,
  theme_lagoon,
  text_color_auto,
  text_color_dark,
  text_color_white,
  text_color_warm,
  reset,
  hide_text_background,
  back,
};

OverlayHitTarget HitTestOverlay(HWND window, POINT point) {
  const OverlayState* state = StateFor(window);
  if (state == nullptr) return OverlayHitTarget::none;
  RECT client{};
  GetClientRect(window, &client);
  const UINT dpi = GetDpiForWindow(window);
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int button_width = OverlayToolbarButtonWidth(dpi);
  const RECT controls = OverlayControlBounds(client.right, dpi);
  if (state->controls_visible && !state->show_settings &&
      point.x >= controls.left && point.x < controls.right &&
      point.y >= controls.top && point.y < controls.bottom) {
    const int index = (point.x - controls.left) / button_width;
    switch (index) {
      case 0: return OverlayHitTarget::previous;
      case 1: return OverlayHitTarget::play;
      case 2: return OverlayHitTarget::next;
      case 3: return OverlayHitTarget::stop;
      case 4: return OverlayHitTarget::topmost;
      case 5: return OverlayHitTarget::settings;
      case 6: return OverlayHitTarget::close;
      default: break;
    }
  }
  if (!state->show_settings) return OverlayHitTarget::none;
  const int panel_top = client.bottom - OverlaySettingsHeight(*state, dpi);
  const int row_gap = OverlaySettingsRowGap(dpi);
  const int slider_left = padding + OverlaySliderLabelWidth(dpi);
  const int slider_right = client.right - padding - MulDiv(56, static_cast<int>(dpi), 96);
  auto slider_hit = [&](int y) {
    return point.x >= slider_left - 12 && point.x <= slider_right + 12 &&
           std::abs(point.y - y) <= MulDiv(12, static_cast<int>(dpi), 96);
  };
  const int opacity_y = OverlayOpacityRowY(panel_top, dpi);
  if (point.x >= padding && point.x < slider_left - 12 &&
      std::abs(point.y - opacity_y) <= MulDiv(12, static_cast<int>(dpi), 96)) {
    if (!state->opacity_details_expanded) return OverlayHitTarget::opacity_toggle;
  }
  if (slider_hit(opacity_y)) return OverlayHitTarget::background_opacity;
  if (state->opacity_details_expanded) {
    const int details_y = opacity_y + row_gap;
    if (point.x >= padding && point.x < slider_left - 12 &&
        std::abs(point.y - details_y) <= MulDiv(12, static_cast<int>(dpi), 96)) {
      return OverlayHitTarget::opacity_toggle;
    }
  }
  const RECT font_size_bounds = OverlayDropdownBounds(
      client.right, OverlaySettingsRowY(panel_top, OverlayFontRow(*state), dpi), dpi);
  if (point.x >= font_size_bounds.left && point.x < font_size_bounds.right &&
      point.y >= font_size_bounds.top && point.y < font_size_bounds.bottom) {
    return OverlayHitTarget::font_size;
  }
  const RECT line_height_bounds = OverlayDropdownBounds(
      client.right, OverlaySettingsRowY(panel_top, OverlayLineHeightRow(*state), dpi), dpi);
  if (point.x >= line_height_bounds.left && point.x < line_height_bounds.right &&
      point.y >= line_height_bounds.top && point.y < line_height_bounds.bottom) {
    return OverlayHitTarget::line_height;
  }
  const int family_y = OverlaySettingsRowY(panel_top, OverlayFontFamilyRow(*state), dpi);
  const RECT family_bounds = OverlayDropdownBounds(client.right, family_y, dpi);
  if (point.x >= family_bounds.left && point.x < family_bounds.right &&
      point.y >= family_bounds.top && point.y < family_bounds.bottom) {
    return OverlayHitTarget::font_family;
  }
  const int theme_y = OverlaySettingsRowY(panel_top, OverlayThemeRow(*state), dpi);
  const int theme_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
  const int chip_width = OverlayThemeChipWidth(dpi);
  const int chip_gap = MulDiv(6, static_cast<int>(dpi), 96);
  if (point.y >= theme_y - MulDiv(12, static_cast<int>(dpi), 96) &&
      point.y <= theme_y + MulDiv(12, static_cast<int>(dpi), 96)) {
    for (int theme = 0; theme < 3; ++theme) {
      const int left = theme_left + theme * (chip_width + chip_gap);
      if (point.x >= left && point.x < left + chip_width) {
        return theme == 0 ? OverlayHitTarget::theme_midnight
             : theme == 1 ? OverlayHitTarget::theme_sky
                          : OverlayHitTarget::theme_lagoon;
      }
    }
  }
  const int text_color_y = OverlaySettingsRowY(panel_top, OverlayTextColorRow(*state), dpi);
  const int text_color_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
  const int text_color_chip_width = OverlayTextColorChipWidth(dpi);
  if (point.y >= text_color_y - MulDiv(12, static_cast<int>(dpi), 96) &&
      point.y <= text_color_y + MulDiv(12, static_cast<int>(dpi), 96)) {
    for (int mode = 0; mode < 4; ++mode) {
      const int left = text_color_left + mode * (text_color_chip_width + chip_gap);
      if (point.x >= left && point.x < left + text_color_chip_width) {
        return mode == 0 ? OverlayHitTarget::text_color_auto
             : mode == 1 ? OverlayHitTarget::text_color_dark
             : mode == 2 ? OverlayHitTarget::text_color_white
                         : OverlayHitTarget::text_color_warm;
      }
    }
  }
  const auto option_bounds =
      OverlaySettingsOptionBounds(client.right, panel_top, *state, dpi);
  const OverlayHitTarget option_targets[kSettingsOptionCount] = {
      OverlayHitTarget::bold,
      OverlayHitTarget::italic,
      OverlayHitTarget::align_left,
      OverlayHitTarget::align_center,
      OverlayHitTarget::align_right,
      OverlayHitTarget::reset,
      OverlayHitTarget::hide_text_background,
      OverlayHitTarget::back,
  };
  for (int index = 0; index < kSettingsOptionCount; ++index) {
    if (PtInRect(&option_bounds[static_cast<size_t>(index)], point)) {
      return option_targets[index];
    }
  }
  return OverlayHitTarget::none;
}

void SendCurrentStyle(HWND window) {
  const OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  EmitStyleChanged(*state);
  if (state->pipe != nullptr) {
    state->pipe->SendStyleChanged(
        state->background_opacity, state->content_opacity, state->background_opacity,
        state->font_size, state->line_height, state->is_bold, state->is_italic,
        state->text_align, state->text_color_mode, state->always_on_top,
        state->hide_text_background);
  }
}

void ResizeForCurrentStyle(HWND window) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  const UINT dpi = GetDpiForWindow(window);
  const int compact_height = OverlayCompactHeight(*state, dpi);
  if (state->show_settings) {
    state->content_height_before_settings = compact_height;
    return;
  }
  RECT frame{};
  if (!GetWindowRect(window, &frame)) return;
  const int target_height = compact_height +
      (state->controls_visible ? OverlayHoverHeight(dpi) : 0);
  SetWindowPos(window, nullptr, frame.left, frame.top, frame.right - frame.left,
               target_height, SWP_NOZORDER | SWP_NOACTIVATE);
}

void SetSettingsVisible(HWND window, bool visible) {
  OverlayState* state = StateFor(window);
  if (state == nullptr || state->show_settings == visible) return;
  SetOverlayClickThrough(window, false);
  RECT frame{};
  if (!GetWindowRect(window, &frame)) return;
  const UINT dpi = GetDpiForWindow(window);
  if (visible) {
    ClearControlsHover(window);
    state->content_height_before_settings = OverlayCompactHeight(*state, dpi);
    state->opacity_details_expanded = false;
    state->show_settings = true;
    state->controls_visible = false;
    const int settings_height = OverlaySettingsHeight(*state, dpi);
    SetWindowPos(window, nullptr, frame.left, frame.top, frame.right - frame.left,
                 settings_height, SWP_NOZORDER | SWP_NOACTIVATE);
  } else {
    state->show_settings = false;
    state->controls_visible = false;
    const int compact_height = state->content_height_before_settings > 0
        ? state->content_height_before_settings
        : OverlayCompactHeight(*state, dpi);
    state->content_height_before_settings = 0;
    SetWindowPos(window, nullptr, frame.left, frame.top, frame.right - frame.left,
                 compact_height, SWP_NOZORDER | SWP_NOACTIVATE);
  }
  POINT cursor{};
  if (GetCursorPos(&cursor)) UpdateControlsHover(window, cursor);
  RenderOverlay(window);
}

void ApplySliderValue(HWND window, OverlayHitTarget target, POINT point,
                      bool notify_style = true) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  RECT client{};
  GetClientRect(window, &client);
  const UINT dpi = GetDpiForWindow(window);
  const int padding = MulDiv(18, static_cast<int>(dpi), 96);
  const int left = padding + OverlaySliderLabelWidth(dpi);
  const int right = client.right - padding - MulDiv(56, static_cast<int>(dpi), 96);
  const double ratio = right <= left
      ? 0.0
      : std::clamp(static_cast<double>(point.x - left) / static_cast<double>(right - left), 0.0, 1.0);
  switch (target) {
    case OverlayHitTarget::background_opacity:
      state->background_opacity = ratio;
      break;
    default: return;
  }
  if (notify_style) {
    SendCurrentStyle(window);
  }
  RenderOverlay(window);
}

void HandleOverlayClick(HWND window, POINT point) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return;
  const OverlayHitTarget target = HitTestOverlay(window, point);
  switch (target) {
    case OverlayHitTarget::previous:
      EmitControlAction(L"tts_previous");
      if (state->pipe != nullptr) state->pipe->SendAction(L"tts_previous");
      break;
    case OverlayHitTarget::play:
      // The reader owns playback state. Do not optimistically flip this label:
      // a failed/queued TTS operation must not make the overlay lie about it.
      EmitControlAction(L"tts_toggle");
      if (state->pipe != nullptr) state->pipe->SendAction(L"tts_toggle");
      break;
    case OverlayHitTarget::next:
      EmitControlAction(L"tts_next");
      if (state->pipe != nullptr) state->pipe->SendAction(L"tts_next");
      break;
    case OverlayHitTarget::stop:
      EmitControlAction(L"tts_stop");
      if (state->pipe != nullptr) state->pipe->SendAction(L"tts_stop");
      break;
    case OverlayHitTarget::topmost:
      state->always_on_top = !state->always_on_top;
      ApplyTopmost(window);
      PersistFrame(window);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::settings:
      SetSettingsVisible(window, true);
      break;
    case OverlayHitTarget::close:
      DestroyWindow(window);
      break;
    case OverlayHitTarget::opacity_toggle: {
      state->opacity_details_expanded = !state->opacity_details_expanded;
      RECT frame{};
      if (GetWindowRect(window, &frame)) {
        const int settings_height =
            OverlaySettingsHeight(*state, GetDpiForWindow(window));
        SetWindowPos(window, nullptr, frame.left, frame.top,
                     frame.right - frame.left, settings_height,
                     SWP_NOZORDER | SWP_NOACTIVATE);
      }
      RenderOverlay(window);
      break;
    }
    case OverlayHitTarget::background_opacity:
      ApplySliderValue(window, target, point);
      break;
    case OverlayHitTarget::font_size:
      state->font_size = NextFontSize(state->font_size);
      ResizeForCurrentStyle(window);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::line_height:
      state->line_height = NextLineHeight(state->line_height);
      ResizeForCurrentStyle(window);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::font_family:
      state->font_family = (state->font_family + 1) % kOverlayFontFamilyCount;
      ResizeForCurrentStyle(window);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::bold:
      state->is_bold = !state->is_bold;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::italic:
      state->is_italic = !state->is_italic;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::align_left:
      state->text_align = 0;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::align_center:
      state->text_align = 1;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::align_right:
      state->text_align = 2;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::theme_midnight:
    case OverlayHitTarget::theme_sky:
    case OverlayHitTarget::theme_lagoon:
      state->theme = target == OverlayHitTarget::theme_midnight ? 0
                   : target == OverlayHitTarget::theme_lagoon ? 2
                                                              : 1;
      WriteSetting(L"theme", state->theme);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::text_color_auto:
    case OverlayHitTarget::text_color_dark:
    case OverlayHitTarget::text_color_white:
    case OverlayHitTarget::text_color_warm:
      state->text_color_mode =
          target == OverlayHitTarget::text_color_auto ? 0
        : target == OverlayHitTarget::text_color_dark ? 1
        : target == OverlayHitTarget::text_color_white ? 2
                                                       : 3;
      WriteSetting(L"textColorMode", state->text_color_mode);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::back:
      SetSettingsVisible(window, false);
      break;
    case OverlayHitTarget::hide_text_background:
      state->hide_text_background = !state->hide_text_background;
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::reset:
      state->background_opacity = 0.62;
      state->hide_text_background = false;
      state->font_size = 16;
      state->font_family = 0;
      state->line_height = 1.5;
      state->is_bold = false;
      state->is_italic = false;
      state->text_align = 1;
      state->theme = 1;
      state->text_color_mode = 0;
      WriteSetting(L"theme", state->theme);
      WriteSetting(L"textColorMode", state->text_color_mode);
      ResizeForCurrentStyle(window);
      SendCurrentStyle(window);
      RenderOverlay(window);
      break;
    case OverlayHitTarget::none:
      break;
  }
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
      const OverlayState* state = StateFor(window);
      limits->ptMinTrackSize.y = state != nullptr && state->show_settings
          ? OverlaySettingsHeight(*state, dpi)
          : MulDiv(kMinimumContentHeight, static_cast<int>(dpi), 96);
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
    case WM_SHOWWINDOW:
      if (wparam) {
        SetTimer(window, kClickThroughPollTimer, kClickThroughPollIntervalMs, nullptr);
      } else {
        KillTimer(window, kClickThroughPollTimer);
        ClearControlsHover(window);
        SetOverlayClickThrough(window, false);
      }
      return DefWindowProcW(window, message, wparam, lparam);
    case WM_ACTIVATE:
      if (LOWORD(wparam) == WA_INACTIVE) ClearControlsHover(window);
      return DefWindowProcW(window, message, wparam, lparam);
    case WM_DPICHANGED: {
      const RECT* suggested = reinterpret_cast<const RECT*>(lparam);
      SetWindowPos(window, nullptr, suggested->left, suggested->top,
                   suggested->right - suggested->left, suggested->bottom - suggested->top,
                   SWP_NOZORDER | SWP_NOACTIVATE);
      RenderOverlay(window);
      return 0;
    }
    case WM_MOUSEMOVE: {
      OverlayState* state = StateFor(window);
      if (state != nullptr && state->active_slider != 0) {
        POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
        ApplySliderValue(window, static_cast<OverlayHitTarget>(state->active_slider),
                         point, false);
        return 0;
      }
      if (state != nullptr && !state->show_settings) {
        POINT cursor{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
        ClientToScreen(window, &cursor);
        UpdateControlsHover(window, cursor);
        if (!state->tracking_mouse_leave) {
          TRACKMOUSEEVENT track{};
          track.cbSize = sizeof(track);
          track.dwFlags = TME_LEAVE;
          track.hwndTrack = window;
          state->tracking_mouse_leave = TrackMouseEvent(&track) != FALSE;
        }
      }
      return 0;
    }
    case WM_MOUSELEAVE: {
      OverlayState* state = StateFor(window);
      if (state != nullptr) {
        state->tracking_mouse_leave = false;
        POINT cursor{};
        if (GetCursorPos(&cursor)) UpdateControlsHover(window, cursor);
        else ClearControlsHover(window);
      }
      return 0;
    }
    case WM_CAPTURECHANGED: {
      OverlayState* state = StateFor(window);
      if (state != nullptr && state->active_slider != 0) {
        state->active_slider = 0;
        SendCurrentStyle(window);
      }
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
      // Keep the whole hover row in the client area. Returning HTCAPTION here
      // makes Windows emit WM_MOUSELEAVE as soon as the controls appear, which
      // causes the bar to flash. Dragging from the blank row is started manually
      // in WM_LBUTTONDOWN instead.
      const OverlayState* state = StateFor(window);
      if (state != nullptr && state->show_settings &&
          point.y >= client.bottom - OverlaySettingsHeight(*state, dpi)) {
        return HTCLIENT;
      }
      const RECT controls = OverlayControlBounds(client.right, dpi);
      if (point.y >= controls.top && point.y < controls.bottom) {
        // Keep the compact control/drag strip interactive even while the
        // controls are hidden. The reading body below it must not consume
        // clicks intended for applications behind the overlay.
        return HTCLIENT;
      }
      SetOverlayClickThrough(window, true);
      return HTTRANSPARENT;
    }
    case WM_LBUTTONDOWN: {
      OverlayState* state = StateFor(window);
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      const OverlayHitTarget target = HitTestOverlay(window, point);
      if (state != nullptr && target == OverlayHitTarget::background_opacity) {
        state->active_slider = static_cast<int>(target);
        SetCapture(window);
        ApplySliderValue(window, target, point, false);
        return 0;
      }
      if (state != nullptr && state->controls_visible && !state->show_settings &&
          target == OverlayHitTarget::none) {
        RECT client{};
        GetClientRect(window, &client);
        const RECT controls = OverlayControlBounds(client.right, GetDpiForWindow(window));
        if (point.y >= controls.top && point.y < controls.bottom) {
          ReleaseCapture();
          SendMessageW(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
        }
      }
      return 0;
    }
    case WM_LBUTTONUP: {
      OverlayState* state = StateFor(window);
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      if (state != nullptr && state->active_slider != 0) {
        ApplySliderValue(window, static_cast<OverlayHitTarget>(state->active_slider), point);
        state->active_slider = 0;
        if (GetCapture() == window) ReleaseCapture();
        return 0;
      }
      HandleOverlayClick(window, point);
      return 0;
    }
    case kOverlayPipeCommandMessage: {
      DiagnosticStageScope diagnostic_stage(30);
      std::unique_ptr<OverlayPipeCommand> command(
          reinterpret_cast<OverlayPipeCommand*>(lparam));
      OverlayState* state = StateFor(window);
      if (command == nullptr || state == nullptr) {
        return 0;
      }
      switch (command->type) {
        case OverlayPipeCommand::Type::show:
          SetOverlayClickThrough(window, false);
          if (command->has_frame) {
            const UINT dpi = GetDpiForWindow(window);
            const int min_width = MulDiv(360, static_cast<int>(dpi), 96);
            const int min_height = MulDiv(kMinimumContentHeight, static_cast<int>(dpi), 96);
            SetWindowPos(window, nullptr, command->x, command->y,
                         std::max(command->width, min_width),
                         std::max(command->height, min_height),
                         SWP_NOZORDER | SWP_NOACTIVATE);
          }
          ShowWindow(window, SW_SHOWNA);
          RenderOverlay(window);
          return 0;
        case OverlayPipeCommand::Type::hide:
          SetOverlayClickThrough(window, false);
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
            state->font_size = std::clamp(command->font_size, 12, 48);
          }
          if (command->has_font_family) {
            state->font_family = FontFamilyIndex(command->font_family);
          }
          if (command->has_always_on_top) {
            state->always_on_top = command->always_on_top;
            ApplyTopmost(window);
          }
          if (command->has_opacity && !command->has_background_opacity) {
            // Legacy field is a background-only alias, including exact zero.
            state->background_opacity = std::clamp(command->opacity, 0.0, 1.0);
          }
          // Old senders may still include contentOpacity; it is deliberately
          // ignored. OverlayState's compatibility value is a constant 1.0.
          if (command->has_background_opacity) {
            state->background_opacity =
                std::clamp(command->background_opacity, 0.0, 1.0);
          }
          if (command->has_hide_text_background) {
            state->hide_text_background = command->hide_text_background;
          }
          if (command->has_line_height) {
            state->line_height = std::clamp(command->line_height, 1.15, 2.2);
          }
          if (command->has_bold) state->is_bold = command->bold;
          if (command->has_italic) state->is_italic = command->italic;
          if (command->has_text_align) state->text_align = std::clamp(command->text_align, 0, 2);
          if (command->has_text_color_mode) {
            state->text_color_mode = std::clamp(command->text_color_mode, 0, 3);
          }
          ResizeForCurrentStyle(window);
          RenderOverlay(window);
          return 0;
        case OverlayPipeCommand::Type::playback:
          if (command->has_playing) state->is_playing = command->playing;
          RenderOverlay(window);
          return 0;
        case OverlayPipeCommand::Type::shutdown:
          state->close_reason = "flutter_shutdown";
          AppendDiagnosticEvent("flutter_shutdown");
          DestroyWindow(window);
          return 0;
      }
      return 0;
    }
    case kOverlayParentExitedMessage: {
      OverlayState* state = StateFor(window);
      if (state != nullptr) state->close_reason = "parent_exit";
      AppendDiagnosticEvent("parent_exit");
      DestroyWindow(window);
      return 0;
    }
    case WM_TIMER: {
      OverlayState* state = StateFor(window);
      if (wparam == kClickThroughPollTimer) {
        POINT cursor{};
        if (IsWindowVisible(window) && GetCursorPos(&cursor)) UpdateControlsHover(window, cursor);
        return 0;
      }
      if (wparam == kDemoTimer && state != nullptr && state->using_demo_lines &&
          !state->lines.empty()) {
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
        if (!state->lines.empty()) {
          state->active_line = (state->active_line + 1) % static_cast<int>(state->lines.size());
          RenderOverlay(window);
        }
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
      ClearControlsHover(window);
      PersistFrame(window);
      OverlayState* state = StateFor(window);
      const std::string reason = state == nullptr ? "unknown" : state->close_reason;
      AppendDiagnosticEvent(reason.c_str());
      EmitProcessEvent(std::string("{\"type\":\"closed\",\"reason\":\"") +
                       reason + "\"}");
      if (state != nullptr && state->pipe != nullptr) {
        const wchar_t* wide_reason = reason == "flutter_shutdown" ? L"flutter_shutdown"
            : reason == "parent_exit" ? L"parent_exit"
            : reason == "user" ? L"user"
                               : L"unknown";
        state->pipe->SendClosed(wide_reason);
      }
      KillTimer(window, kDemoTimer);
      KillTimer(window, kClickThroughPollTimer);
      PostQuitMessage(0);
      return 0;
    }
    default:
      return DefWindowProcW(window, message, wparam, lparam);
  }
}

bool SaveRenderTestBitmap(const std::vector<uint32_t>& pixels, int width, int height,
                          const wchar_t* filename) {
  const DWORD pixel_bytes = static_cast<DWORD>(pixels.size() * sizeof(uint32_t));
  BITMAPFILEHEADER file_header{};
  file_header.bfType = 0x4d42;
  file_header.bfOffBits = sizeof(BITMAPFILEHEADER) + sizeof(BITMAPINFOHEADER);
  file_header.bfSize = file_header.bfOffBits + pixel_bytes;
  BITMAPINFOHEADER bitmap_header{};
  bitmap_header.biSize = sizeof(bitmap_header);
  bitmap_header.biWidth = width;
  bitmap_header.biHeight = -height;
  bitmap_header.biPlanes = 1;
  bitmap_header.biBitCount = 32;
  bitmap_header.biCompression = BI_RGB;
  bitmap_header.biSizeImage = pixel_bytes;
  const std::wstring path = SettingsDirectory() + L"\\" + filename;
  HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS,
                             FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  DWORD written = 0;
  const bool saved = WriteFile(file, &file_header, sizeof(file_header), &written, nullptr) &&
      written == sizeof(file_header) &&
      WriteFile(file, &bitmap_header, sizeof(bitmap_header), &written, nullptr) &&
      written == sizeof(bitmap_header) &&
      WriteFile(file, pixels.data(), pixel_bytes, &written, nullptr) && written == pixel_bytes;
  CloseHandle(file);
  return saved;
}

bool ReadingTextAlphaSelfTest(HWND window) {
  OverlayState* state = StateFor(window);
  if (state == nullptr) return false;
  KillTimer(window, kDemoTimer);
  const UINT dpi = GetDpiForWindow(window);
  const int width = MulDiv(680, static_cast<int>(dpi), 96);
  const int height = MulDiv(560, static_cast<int>(dpi), 96);
  SetWindowPos(window, nullptr, 0, 0, width, height,
               SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
  state->show_settings = false;
  state->controls_visible = false;
  state->hide_text_background = false;
  state->lines = {L"\u4e0a\u6587 Opaque context", L"\u6b63\u6587\u4e0d\u900f\u660e Opaque text",
                  L"\u4e0b\u6587 Opaque context"};
  state->active_line = 1;
  bool passed = true;
  for (const int size : {16, 48}) {
    state->font_size = size;
    for (const int mode : {1, 2}) {
      state->text_color_mode = mode;
      const Rgb color = ContentTextColor(mode, ThemePalette(state->theme), true);
      const uint32_t solid_text = PremultipliedColor(color.red, color.green, color.blue, 255);
      const int mask_width = MulDiv(420, static_cast<int>(dpi), 96);
      const int mask_height = MulDiv(100, static_cast<int>(dpi), 96);
      const int outline_width = std::max(1, MulDiv(1, static_cast<int>(dpi), 96));
      HFONT font = CreateOverlayFont(window, size, FW_NORMAL, false,
                                     FontFamilyName(state->font_family), ANTIALIASED_QUALITY);
      std::vector<uint32_t> glyph_mask(static_cast<size_t>(mask_width) * mask_height, 0);
      std::vector<uint32_t> outlined = glyph_mask;
      const RECT mask_bounds{outline_width, outline_width,
                             mask_width - outline_width, mask_height - outline_width};
      const std::wstring sample_text = L"\u5b9e\u5fc3\u5b57\u5f62 Opaque";
      DrawTextLine(glyph_mask.data(), mask_width, mask_height, sample_text, mask_bounds,
                   font, color, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
      DrawTextLine(outlined.data(), mask_width, mask_height, sample_text, mask_bounds,
                   font, color, DT_LEFT | DT_VCENTER | DT_SINGLELINE, 255, outline_width);
      DeleteObject(font);
      size_t glyph_pixels = 0, outline_pixels = 0;
      bool glyph_pixels_opaque = true;
      for (size_t index = 0; index < glyph_mask.size(); ++index) {
        if ((glyph_mask[index] >> 24U) != 0) {
          ++glyph_pixels;
          glyph_pixels_opaque = glyph_pixels_opaque && (outlined[index] >> 24U) == 255U;
        } else if ((outlined[index] >> 24U) != 0) {
          ++outline_pixels;
        }
      }
      std::vector<uint32_t> zero_background;
      std::vector<size_t> solid_positions;
      for (const double background : {0.0, 0.01, 0.62, 1.0}) {
        state->background_opacity = background;
        OverlayRenderProbe probe;
        std::vector<uint32_t> pixels;
        RenderOverlay(window, &pixels, &probe);
        size_t solid_pixels = 0;
        for (size_t index = 0; index < pixels.size(); ++index) {
          if (pixels[index] == solid_text) {
            ++solid_pixels;
            if (background == 0.0) solid_positions.push_back(index);
          }
        }
        bool pixels_stable = true;
        if (background == 0.0) {
          zero_background = pixels;
          const int sample_x = MulDiv(22, static_cast<int>(dpi), 96);
          const size_t sample = static_cast<size_t>(height / 2) * width + sample_x;
          passed = passed && probe.background_alpha == 0 && pixels[sample] == 0;
          if (size == 16 && mode == 2) {
            passed = SaveRenderTestBitmap(pixels, width, height, L"text-zero-white.bmp") && passed;
          }
        } else {
          for (const size_t index : solid_positions) {
            pixels_stable = pixels_stable && pixels[index] == zero_background[index];
          }
        }
        const bool scenario_passed = probe.window_updated && probe.window_alpha == 255 &&
            probe.minimum_text_alpha == 255 && solid_pixels > 100 && pixels_stable &&
            glyph_pixels > 100 && outline_pixels > 50 && glyph_pixels_opaque;
        passed = scenario_passed && passed;
        EmitProcessEvent("{\"type\":\"textAlphaSelfTest\",\"fontSize\":" + std::to_string(size) +
            ",\"textColorMode\":" + std::to_string(mode) +
            ",\"background\":" + std::to_string(background) +
            ",\"backgroundAlpha\":" + std::to_string(probe.background_alpha) +
            ",\"windowAlpha\":" + std::to_string(probe.window_alpha) +
            ",\"textAlpha\":" + std::to_string(probe.minimum_text_alpha) +
            ",\"solidTextPixels\":" + std::to_string(solid_pixels) +
            ",\"glyphPixels\":" + std::to_string(glyph_pixels) +
            ",\"outlinePixels\":" + std::to_string(outline_pixels) +
            ",\"glyphPixelsOpaque\":" + (glyph_pixels_opaque ? "true" : "false") +
            ",\"pixelsStable\":" + (pixels_stable ? "true" : "false") +
            ",\"passed\":" + (scenario_passed ? "true" : "false") + "}");
      }
    }
  }
  return passed;
}

}  // namespace

int APIENTRY wWinMain(HINSTANCE instance, HINSTANCE, PWSTR command_line, int show_command) {
  SetUnhandledExceptionFilter(OverlayUnhandledExceptionFilter);
  InterlockedExchange(&g_diagnostic_stage, 1);
  AppendDiagnosticEvent("process_start");
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);

  WNDCLASSEXW window_class{};
  window_class.cbSize = sizeof(window_class);
  window_class.lpfnWndProc = WindowProc;
  window_class.hInstance = instance;
  window_class.hCursor = LoadCursorW(nullptr, IDC_ARROW);
  window_class.lpszClassName = kWindowClass;
  if (RegisterClassExW(&window_class) == 0) {
    AppendDiagnosticEvent("register_class_failed", GetLastError());
    return 1;
  }

  auto state = OverlayState{};
  state.always_on_top = ReadSetting(L"alwaysOnTop", 1) != 0;
  state.theme = std::clamp(ReadSetting(L"theme", 1), 0, 2);
  state.text_color_mode = std::clamp(ReadSetting(L"textColorMode", 0), 0, 3);
  const RECT frame = RestoreFrame();
  HWND window = CreateWindowExW(WS_EX_LAYERED | WS_EX_TOOLWINDOW, kWindowClass, kWindowTitle,
                                WS_POPUP, frame.left, frame.top,
                                frame.right - frame.left, frame.bottom - frame.top,
                                nullptr, nullptr, instance, &state);
  if (window == nullptr) {
    AppendDiagnosticEvent("create_window_failed", GetLastError());
    return 2;
  }
  InterlockedExchange(&g_diagnostic_stage, 10);

  const bool managed_mode = command_line != nullptr && wcsstr(command_line, L"--managed") != nullptr;
  if (command_line != nullptr && wcsstr(command_line, L"--self-test-text-alpha") != nullptr) {
    const bool passed = ReadingTextAlphaSelfTest(window);
    DestroyWindow(window);
    return passed ? 0 : 8;
  }
  const bool action_self_test = command_line != nullptr &&
      wcsstr(command_line, L"--self-test-actions") != nullptr;
  const bool stress_self_test = command_line != nullptr &&
      wcsstr(command_line, L"--self-test-stress") != nullptr;
  const bool render_self_test = command_line != nullptr &&
      wcsstr(command_line, L"--self-test-render") != nullptr;
  const bool background_self_test = command_line != nullptr &&
      wcsstr(command_line, L"--self-test-background") != nullptr;
  const bool hover_self_test = command_line != nullptr &&
      wcsstr(command_line, L"--self-test-hover") != nullptr;
  if (hover_self_test) {
    KillTimer(window, kDemoTimer);
    ResizeForCurrentStyle(window);
    RECT client{};
    GetClientRect(window, &client);
    const UINT dpi = GetDpiForWindow(window);
    const RECT controls = OverlayControlBounds(client.right, dpi);
    const int y = (controls.top + controls.bottom) / 2;
    bool passed = true;
    for (int iteration = 0; iteration < 30; ++iteration) {
      RECT before{}, expanded{}, body_hovered{}, collapsed{};
      GetWindowRect(window, &before);
      POINT hover_point{controls.left + 5, y};
      ClientToScreen(window, &hover_point);
      UpdateControlsHover(window, hover_point);
      passed = passed && state.controls_visible;
      GetWindowRect(window, &expanded);
      passed = passed && expanded.bottom - expanded.top ==
          before.bottom - before.top + OverlayHoverHeight(dpi);
      POINT adjacent_point{controls.left + OverlayToolbarButtonWidth(dpi) + 5, y};
      ClientToScreen(window, &adjacent_point);
      UpdateControlsHover(window, adjacent_point);
      passed = passed && state.controls_visible;
      // Hovering the body keeps the controls visible while preserving click-through.
      GetClientRect(window, &client);
      POINT body_point{client.right / 2,
                       client.bottom - MulDiv(40, static_cast<int>(dpi), 96)};
      ClientToScreen(window, &body_point);
      UpdateControlsHover(window, body_point);
      GetWindowRect(window, &body_hovered);
      passed = passed && state.controls_visible && state.click_through_active;
      passed = passed && body_hovered.bottom - body_hovered.top ==
          before.bottom - before.top + OverlayHoverHeight(dpi);

      // Leaving the entire window collapses the toolbar and clears click-through.
      POINT outside_point{body_hovered.right + 25, body_hovered.bottom + 25};
      UpdateControlsHover(window, outside_point);
      GetWindowRect(window, &collapsed);
      passed = passed && collapsed.bottom - collapsed.top == before.bottom - before.top;
      passed = passed && !state.controls_visible && !state.click_through_active;
    }
    WindowProc(window, WM_MOUSEMOVE, 0, MAKELPARAM(controls.left + 5, y));
    WindowProc(window, WM_ACTIVATE, WA_INACTIVE, 0);
    passed = passed && !state.controls_visible && !state.tracking_mouse_leave;
    WindowProc(window, WM_MOUSEMOVE, 0, MAKELPARAM(controls.left + 5, y));
    WindowProc(window, WM_SHOWWINDOW, FALSE, 0);
    passed = passed && !state.controls_visible && !state.tracking_mouse_leave;
    DestroyWindow(window);
    return passed ? 0 : 7;
  }
  if (background_self_test) {
    KillTimer(window, kDemoTimer);
    bool passed = !state.hide_text_background;
    const UINT dpi = GetDpiForWindow(window);
    state.lines = {L"\u6587\u5b57\u80cc\u666f\u56de\u5f52\u9a8c\u8bc1"};
    state.active_line = 0;
    state.controls_visible = false;
    // Compare the production renderer with its existing transparent-background
    // setting across themes, font sizes, alignment and content opacity.
    for (int theme = 0; theme < 3; ++theme) {
      for (const int font_size : {16, 48}) {
        state.theme = theme;
        state.font_size = font_size;
        state.text_align = theme;
        auto* old_text_style = new OverlayPipeCommand{};
        old_text_style->type = OverlayPipeCommand::Type::style;
        old_text_style->has_content_opacity = true;
        old_text_style->content_opacity = theme == 0 ? 0.3 : 0.82;
        WindowProc(window, kOverlayPipeCommandMessage, 0,
                   reinterpret_cast<LPARAM>(old_text_style));
        passed = passed && state.content_opacity == 1.0;
        state.is_bold = theme == 1;
        state.is_italic = theme == 2;
        ResizeForCurrentStyle(window);
        state.background_opacity = 0.58;
        state.hide_text_background = false;
        std::vector<uint32_t> original, hidden, transparent, restored;
        RenderOverlay(window, &original);
        RECT before{};
        GetWindowRect(window, &before);
        auto* command = new OverlayPipeCommand{};
        command->type = OverlayPipeCommand::Type::style;
        command->has_hide_text_background = true;
        command->hide_text_background = true;
        WindowProc(window, kOverlayPipeCommandMessage, 0,
                   reinterpret_cast<LPARAM>(command));
        RenderOverlay(window, &hidden);
        RECT after{};
        GetWindowRect(window, &after);
        passed = passed && EqualRect(&before, &after) &&
            state.hide_text_background && state.background_opacity == 0.58;
        state.hide_text_background = false;
        state.background_opacity = 0.0;
        RenderOverlay(window, &transparent);
        size_t text_pixels = 0, transparent_pixels = 0, interaction_pixels = 0;
        passed = passed && hidden.size() == transparent.size() && hidden != original;
        for (size_t index = 0; index < hidden.size(); ++index) {
          if (transparent[index] == 0x01000000 && hidden[index] == 0x01000000) {
            ++interaction_pixels;
          } else if (transparent[index] != 0) {
            ++text_pixels;
            passed = passed && hidden[index] == transparent[index];
          } else {
            ++transparent_pixels;
            passed = passed && hidden[index] == 0;
          }
        }
        passed = passed && text_pixels > 50 && transparent_pixels > 100 &&
            interaction_pixels > 100;
        // At zero background the hover controls still have an independent,
        // readable surface and the same targets; leaving restores text-only pixels.
        state.controls_visible = true;
        std::vector<uint32_t> hovered, left_hover;
        RenderOverlay(window, &hovered);
        RECT client{};
        GetClientRect(window, &client);
        const RECT controls = OverlayControlBounds(client.right, dpi);
        const POINT button{controls.left + OverlayToolbarButtonWidth(dpi) / 2,
                           (controls.top + controls.bottom) / 2};
        const size_t sample = static_cast<size_t>(button.y) * client.right + button.x;
        passed = passed && sample < hovered.size() &&
            (hovered[sample] >> 24U) >= 245U &&
            HitTestOverlay(window, button) == OverlayHitTarget::previous &&
            state.background_opacity == 0.0 &&
            state.content_opacity == 1.0;
        state.controls_visible = false;
        RenderOverlay(window, &left_hover);
        passed = passed && left_hover == transparent;
        state.background_opacity = 0.58;
        RenderOverlay(window, &restored);
        passed = passed && restored == original;
      }
    }
    // A legacy IPC opacity-only command changes only background, even at zero.
    const double saved_content_opacity = state.content_opacity;
    auto* legacy_style = new OverlayPipeCommand{};
    legacy_style->type = OverlayPipeCommand::Type::style;
    legacy_style->has_opacity = true;
    legacy_style->opacity = 0.0;
    WindowProc(window, kOverlayPipeCommandMessage, 0,
               reinterpret_cast<LPARAM>(legacy_style));
    passed = passed && state.background_opacity == 0.0 &&
        state.content_opacity == saved_content_opacity;
    auto* explicit_style = new OverlayPipeCommand{};
    explicit_style->type = OverlayPipeCommand::Type::style;
    explicit_style->has_opacity = true;
    explicit_style->opacity = 1.0;
    explicit_style->has_background_opacity = true;
    explicit_style->background_opacity = 0.58;
    WindowProc(window, kOverlayPipeCommandMessage, 0,
               reinterpret_cast<LPARAM>(explicit_style));
    passed = passed && state.background_opacity == 0.58 &&
        state.content_opacity == saved_content_opacity;
    // Real setting hit-testing, toggle, reset and toolbar remain available.
    SetSettingsVisible(window, true);
    RECT client{};
    GetClientRect(window, &client);
    const auto bounds = OverlaySettingsOptionBounds(
        client.right, client.bottom - OverlaySettingsHeight(state, dpi), state, dpi);
    const RECT toggle = bounds[kOptionHideTextBackground];
    const POINT center{(toggle.left + toggle.right) / 2, (toggle.top + toggle.bottom) / 2};
    passed = passed && HitTestOverlay(window, center) == OverlayHitTarget::hide_text_background;
    HandleOverlayClick(window, center);
    passed = passed && state.hide_text_background;
    HandleOverlayClick(window, center);
    passed = passed && !state.hide_text_background && state.background_opacity == 0.58;
    HandleOverlayClick(window, center);
    const RECT reset = bounds[kOptionReset];
    HandleOverlayClick(window, POINT{(reset.left + reset.right) / 2,
                                     (reset.top + reset.bottom) / 2});
    passed = passed && !state.hide_text_background &&
        state.content_opacity == 1.0 && state.background_opacity == 0.62;
    state.background_opacity = 0.0;
    state.hide_text_background = true;
    std::vector<uint32_t> settings_surface;
    RenderOverlay(window, &settings_surface);
    GetClientRect(window, &client);
    const int surface_sample_y = MulDiv(10, static_cast<int>(dpi), 96);
    const size_t surface_sample_index =
        static_cast<size_t>(surface_sample_y) * static_cast<size_t>(client.right) +
        static_cast<size_t>(client.right / 2);
    const bool settings_surface_survives_transparent_reading_background =
        surface_sample_index < settings_surface.size() &&
        ((settings_surface[surface_sample_index] >> 24U) & 0xffU) ==
            kSettingsSurfaceOpacity;
    passed = passed && settings_surface_survives_transparent_reading_background;
    // The header and full-width setting row must not overlap at high DPI.
    for (const UINT test_dpi : {96u, 120u, 144u, 192u}) {
      for (const bool expanded : {false, true}) {
        state.opacity_details_expanded = expanded;
        const auto scaled = OverlaySettingsOptionBounds(
            MulDiv(360, test_dpi, 96), 0, state, test_dpi);
        passed = passed &&
            scaled[kOptionBack].bottom < scaled[kOptionHideTextBackground].top &&
            scaled[kOptionReset].bottom < scaled[kOptionHideTextBackground].top &&
            scaled[kOptionHideTextBackground].bottom < OverlaySettingsHeight(state, test_dpi);
      }
    }
    DestroyWindow(window);
    return passed ? 0 : 6;
  }
  if (render_self_test) {
    KillTimer(window, kDemoTimer);
    bool passed = TextRenderSmokeTest(window) &&
        SliderValueDisplay(1.5, 1.15, 2.2) == L"1.5";
    SetSettingsVisible(window, true);
    const UINT dpi = GetDpiForWindow(window);
    // Exercise the real settings renderer with transparent reading preferences.
    // Every interior pixel must still occlude both light and dark desktop text.
    state.background_opacity = 0.0;
    state.hide_text_background = true;
    for (const int logical_width : {360, 453}) {
      const int width = MulDiv(logical_width, static_cast<int>(dpi), 96);
      for (int theme = 0; theme < 3; ++theme) {
        state.theme = theme;
        for (const bool expanded : {false, true}) {
          state.opacity_details_expanded = expanded;
          const int height = OverlaySettingsHeight(state, dpi);
          SetWindowPos(window, nullptr, 0, 0, width, height,
                       SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
          state.lines = {L"\u6b63\u6587\u4e0e\u97f3\u9891\u5706\u6807\u4e0d\u5f97\u8986\u76d6\u8bbe\u7f6e"};
          state.active_line = 0;
          std::vector<uint32_t> with_content, without_content;
          RenderOverlay(window, &with_content);
          const int radius = MulDiv(18, static_cast<int>(dpi), 96);
          passed = passed && with_content.size() ==
              static_cast<size_t>(width) * static_cast<size_t>(height);
          for (int y = radius; y < height - radius && passed; ++y) {
            for (int x = 0; x < width; ++x) {
              if ((with_content[static_cast<size_t>(y) * width + x] >> 24U) != 255U) {
                passed = false;
                break;
              }
            }
          }
          state.lines.clear();
          RenderOverlay(window, &without_content);
          passed = passed && with_content == without_content;
          if (logical_width == 453 && theme == 1) {
            passed = SaveRenderTestBitmap(with_content, width, height,
                expanded ? L"settings-expanded.bmp" : L"settings-collapsed.bmp") && passed;
          }
        }
      }
    }
    // Measure the complete title with the production font, then check the
    // minimum-width header at 100%, 125%, 150% and 200% DPI.
    HDC metrics = CreateCompatibleDC(nullptr);
    HFONT title_font = CreateOverlayFont(window, 12, FW_SEMIBOLD);
    if (metrics == nullptr || title_font == nullptr) {
      passed = false;
    } else {
      const HGDIOBJ old_font = SelectObject(metrics, title_font);
      SIZE title_size{};
      passed = GetTextExtentPoint32W(metrics, L"\u5916\u89c2\u8bbe\u7f6e", 4,
                                     &title_size) && passed;
      for (const UINT test_dpi : {96u, 120u, 144u, 192u}) {
        const auto bounds = OverlaySettingsOptionBounds(
            MulDiv(360, test_dpi, 96), 0, state, test_dpi);
        const RECT title = OverlaySettingsTitleBounds(
            bounds[kOptionBack], bounds[kOptionReset], test_dpi);
        passed = passed && title.left > bounds[kOptionBack].right &&
            title.right < bounds[kOptionReset].left &&
            title.right - title.left >= MulDiv(title_size.cx, test_dpi, dpi) &&
            title.bottom - title.top >= MulDiv(title_size.cy, test_dpi, dpi);
      }
      SelectObject(metrics, old_font);
    }
    if (title_font != nullptr) DeleteObject(title_font);
    if (metrics != nullptr) DeleteDC(metrics);
    DestroyWindow(window);
    return passed ? 0 : 4;
  }
  if (stress_self_test) {
    // Route a burst of real button clicks through hit testing and action output.
    // The Dart integration test verifies all events arrive and the process exits
    // normally instead of crashing under rapid input.
    ResizeForCurrentStyle(window);
    RECT client{};
    GetClientRect(window, &client);
    const UINT dpi = GetDpiForWindow(window);
    const int button_width = OverlayToolbarButtonWidth(dpi);
    const RECT controls = OverlayControlBounds(client.right, dpi);
    const int button_center_y = (controls.top + controls.bottom) / 2;
    state.controls_visible = true;
    for (int iteration = 0; iteration < 250; ++iteration) {
      for (int index = 0; index < 4; ++index) {
        HandleOverlayClick(window, POINT{controls.left + index * button_width +
                                         button_width / 2, button_center_y});
      }
    }
    DestroyWindow(window);
    return 0;
  }
  if (action_self_test) {
    // Exercise the real hit-test and click path without displaying a window.
    // This is used by the Windows integration test to guard button routing.
    const UINT dpi = GetDpiForWindow(window);
    ResizeForCurrentStyle(window);
    RECT client{};
    GetClientRect(window, &client);
    const int expected_compact_height = OverlayCompactHeight(state, dpi);
    const bool compact_height_applied = client.bottom == expected_compact_height;
    const int padding = MulDiv(18, static_cast<int>(dpi), 96);
    const int button_width = OverlayToolbarButtonWidth(dpi);
    const RECT controls = OverlayControlBounds(client.right, dpi);
    const int button_center_y = (controls.top + controls.bottom) / 2;
    const bool controls_hidden = HitTestOverlay(
        window, POINT{controls.left + button_width / 2, button_center_y}) == OverlayHitTarget::none;
    state.controls_visible = true;
    HandleOverlayClick(window, POINT{controls.left + button_width / 2, button_center_y});
    HandleOverlayClick(window, POINT{controls.left + button_width + button_width / 2,
                                     button_center_y});
    HandleOverlayClick(window, POINT{controls.left + button_width * 2 + button_width / 2,
                                     button_center_y});
    HandleOverlayClick(window, POINT{controls.left + button_width * 3 + button_width / 2,
                                     button_center_y});
    POINT blank_row_point{padding, button_center_y};
    ClientToScreen(window, &blank_row_point);
    const bool hover_row_stays_client = WindowProc(
        window, WM_NCHITTEST, 0, MAKELPARAM(blank_row_point.x, blank_row_point.y)) == HTCLIENT;
    POINT content_point{client.right / 2,
                        std::min(client.bottom - padding, controls.bottom + padding)};
    ClientToScreen(window, &content_point);
    const bool reading_body_is_click_through = WindowProc(
        window, WM_NCHITTEST, 0,
        MAKELPARAM(content_point.x, content_point.y)) == HTTRANSPARENT;
    const bool reading_body_uses_transparent_style =
        (GetWindowLongPtrW(window, GWL_EXSTYLE) & WS_EX_TRANSPARENT) != 0;
    SetOverlayClickThrough(window, false);
    SetSettingsVisible(window, true);
    GetClientRect(window, &client);
    const int settings_height = OverlaySettingsHeight(state, dpi);
    const bool settings_height_applied = client.bottom == settings_height;
    RECT settings_frame{};
    GetWindowRect(window, &settings_frame);
    const int minimum_settings_width = MulDiv(360, static_cast<int>(dpi), 96);
    SetWindowPos(window, nullptr, settings_frame.left, settings_frame.top,
                 minimum_settings_width, settings_height,
                 SWP_NOZORDER | SWP_NOACTIVATE);
    GetClientRect(window, &client);
    const bool minimum_width_applied = client.right == minimum_settings_width;
    const int panel_top = client.bottom - settings_height;
    const int slider_left = padding + OverlaySliderLabelWidth(dpi);
    const int slider_right = client.right - padding - MulDiv(56, static_cast<int>(dpi), 96);
    const int opacity_y = OverlayOpacityRowY(panel_top, dpi);
    // Drive the actual pointer-message path: a setting must update before the
    // mouse button is released, and capture must be cleared on release.
    const double content_before_background_drag = state.content_opacity;
    WindowProc(window, WM_LBUTTONDOWN, MK_LBUTTON, MAKELPARAM(slider_left, opacity_y));
    const bool collapsed_zero_background = state.background_opacity == 0.0 &&
        state.content_opacity == content_before_background_drag;
    WindowProc(window, WM_MOUSEMOVE, MK_LBUTTON, MAKELPARAM(slider_right, opacity_y));
    const bool slider_live_updates = collapsed_zero_background &&
        state.background_opacity > 0.99 && state.active_slider != 0 &&
        state.content_opacity == content_before_background_drag;
    WindowProc(window, WM_LBUTTONUP, 0, MAKELPARAM(slider_right, opacity_y));
    const bool slider_release_clears_capture = state.active_slider == 0;
    const POINT opacity_toggle_point{padding + MulDiv(20, static_cast<int>(dpi), 96),
                                       opacity_y};
    const bool opacity_toggle_hit =
        HitTestOverlay(window, opacity_toggle_point) == OverlayHitTarget::opacity_toggle;
    HandleOverlayClick(window, opacity_toggle_point);
    GetClientRect(window, &client);
    const int expanded_settings_height = OverlaySettingsHeight(state, dpi);
    const bool opacity_details_expanded = state.opacity_details_expanded &&
        client.bottom == expanded_settings_height &&
        expanded_settings_height > settings_height;
    const int expanded_panel_top = client.bottom - expanded_settings_height;
    const int text_info_y =
        OverlaySettingsRowY(expanded_panel_top, 2, dpi);
    const bool text_opacity_is_read_only =
        HitTestOverlay(window, POINT{slider_right, text_info_y}) == OverlayHitTarget::none;
    WindowProc(window, WM_LBUTTONDOWN, MK_LBUTTON, MAKELPARAM(slider_right, text_info_y));
    WindowProc(window, WM_LBUTTONUP, 0, MAKELPARAM(slider_right, text_info_y));
    const bool text_opacity_stays_solid = state.content_opacity == 1.0 &&
        state.background_opacity > 0.99 && state.active_slider == 0;
    const int background_opacity_y =
        OverlayOpacityRowY(expanded_panel_top, dpi);
    WindowProc(window, WM_LBUTTONDOWN, MK_LBUTTON,
               MAKELPARAM(slider_right, background_opacity_y));
    WindowProc(window, WM_MOUSEMOVE, MK_LBUTTON,
               MAKELPARAM(slider_left, background_opacity_y));
    const bool zero_background_updates = state.background_opacity < 0.01 &&
        state.content_opacity > 0.99 && state.active_slider != 0;
    WindowProc(window, WM_LBUTTONUP, 0,
               MAKELPARAM(slider_left, background_opacity_y));
    // Restore the background so the final emitted style remains fully opaque.
    WindowProc(window, WM_LBUTTONDOWN, MK_LBUTTON,
               MAKELPARAM(slider_left, background_opacity_y));
    WindowProc(window, WM_MOUSEMOVE, MK_LBUTTON,
               MAKELPARAM(slider_right, background_opacity_y));
    WindowProc(window, WM_LBUTTONUP, 0,
               MAKELPARAM(slider_right, background_opacity_y));
    const int old_font_size = state.font_size;
    const int font_size_y = OverlaySettingsRowY(
        expanded_panel_top, OverlayFontRow(state), dpi);
    const RECT font_size_bounds = OverlayDropdownBounds(client.right, font_size_y, dpi);
    const POINT font_size_point{(font_size_bounds.left + font_size_bounds.right) / 2,
                                (font_size_bounds.top + font_size_bounds.bottom) / 2};
    const bool font_size_dropdown_hit =
        HitTestOverlay(window, font_size_point) == OverlayHitTarget::font_size;
    HandleOverlayClick(window, font_size_point);
    const bool font_size_dropdown_applied = state.font_size == NextFontSize(old_font_size);
    const double old_line_height = state.line_height;
    const int line_height_y = OverlaySettingsRowY(
        expanded_panel_top, OverlayLineHeightRow(state), dpi);
    const RECT line_height_bounds = OverlayDropdownBounds(client.right, line_height_y, dpi);
    const POINT line_height_point{(line_height_bounds.left + line_height_bounds.right) / 2,
                                  (line_height_bounds.top + line_height_bounds.bottom) / 2};
    const bool line_height_dropdown_hit =
        HitTestOverlay(window, line_height_point) == OverlayHitTarget::line_height;
    HandleOverlayClick(window, line_height_point);
    const bool line_height_dropdown_applied =
        state.line_height == NextLineHeight(old_line_height);
    const int font_family_y = OverlaySettingsRowY(
        expanded_panel_top, OverlayFontFamilyRow(state), dpi);
    const RECT font_family_bounds = OverlayDropdownBounds(client.right, font_family_y, dpi);
    const POINT font_family_point{(font_family_bounds.left + font_family_bounds.right) / 2,
                                  (font_family_bounds.top + font_family_bounds.bottom) / 2};
    const bool font_family_dropdown_hit =
        HitTestOverlay(window, font_family_point) == OverlayHitTarget::font_family;
    HandleOverlayClick(window, font_family_point);
    const bool font_family_dropdown_applied = state.font_family == 1;
    const POINT font_family_right_edge_point{font_family_bounds.right - 1,
                                              font_family_point.y};
    const bool font_family_right_edge_hit =
        HitTestOverlay(window, font_family_right_edge_point) ==
        OverlayHitTarget::font_family;
    HandleOverlayClick(window, font_family_right_edge_point);
    const bool font_family_right_edge_applied = state.font_family == 2;
    const int theme_y = OverlaySettingsRowY(
        expanded_panel_top, OverlayThemeRow(state), dpi);
    const int theme_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
    const int theme_chip_width = OverlayThemeChipWidth(dpi);
    const int theme_chip_gap = MulDiv(6, static_cast<int>(dpi), 96);
    const auto hit_theme = [&](int theme) {
      return HitTestOverlay(window, POINT{theme_left + theme * (theme_chip_width + theme_chip_gap) +
                                          theme_chip_width / 2, theme_y});
    };
    const bool themes_hit = hit_theme(0) == OverlayHitTarget::theme_midnight &&
        hit_theme(1) == OverlayHitTarget::theme_sky &&
        hit_theme(2) == OverlayHitTarget::theme_lagoon;
    const int text_color_y = OverlaySettingsRowY(
        expanded_panel_top, OverlayTextColorRow(state), dpi);
    const int text_color_left = padding + MulDiv(44, static_cast<int>(dpi), 96);
    const int text_color_chip_width = OverlayTextColorChipWidth(dpi);
    const auto hit_text_color = [&](int mode) {
      return HitTestOverlay(
          window, POINT{text_color_left + mode * (text_color_chip_width + theme_chip_gap) +
                            text_color_chip_width / 2,
                        text_color_y});
    };
    const bool text_colors_hit =
        hit_text_color(0) == OverlayHitTarget::text_color_auto &&
        hit_text_color(1) == OverlayHitTarget::text_color_dark &&
        hit_text_color(2) == OverlayHitTarget::text_color_white &&
        hit_text_color(3) == OverlayHitTarget::text_color_warm;
    HandleOverlayClick(
        window, POINT{text_color_left + 3 * (text_color_chip_width + theme_chip_gap) +
                          text_color_chip_width / 2,
                      text_color_y});
    const bool text_color_applied = state.text_color_mode == 3;
    const auto option_bounds = OverlaySettingsOptionBounds(
        client.right, expanded_panel_top, state, dpi);
    const OverlayHitTarget expected_option_targets[kSettingsOptionCount] = {
        OverlayHitTarget::bold,
        OverlayHitTarget::italic,
        OverlayHitTarget::align_left,
        OverlayHitTarget::align_center,
        OverlayHitTarget::align_right,
        OverlayHitTarget::reset,
        OverlayHitTarget::hide_text_background,
        OverlayHitTarget::back,
    };
    bool narrow_options_hit = true;
    for (int index = 0; index < kSettingsOptionCount; ++index) {
      const RECT bounds = option_bounds[static_cast<size_t>(index)];
      const POINT center{(bounds.left + bounds.right) / 2,
                         (bounds.top + bounds.bottom) / 2};
      narrow_options_hit = narrow_options_hit &&
          HitTestOverlay(window, center) == expected_option_targets[index];
    }
    const RECT back_bounds = option_bounds[kOptionBack];
    const POINT back_point{(back_bounds.left + back_bounds.right) / 2,
                           (back_bounds.top + back_bounds.bottom) / 2};
    const bool back_hit = HitTestOverlay(window, back_point) == OverlayHitTarget::back;
    HandleOverlayClick(window, back_point);
    GetClientRect(window, &client);
    const bool compact_height_restored = client.bottom == OverlayCompactHeight(state, dpi);
    DestroyWindow(window);
    return controls_hidden && themes_hit && text_colors_hit && text_color_applied &&
        font_size_dropdown_hit && font_size_dropdown_applied &&
        line_height_dropdown_hit && line_height_dropdown_applied &&
        font_family_dropdown_hit && font_family_dropdown_applied &&
        font_family_right_edge_hit && font_family_right_edge_applied &&
        back_hit && slider_live_updates && slider_release_clears_capture &&
        opacity_toggle_hit && opacity_details_expanded && text_opacity_is_read_only &&
        text_opacity_stays_solid &&
        zero_background_updates && compact_height_applied && settings_height_applied &&
        minimum_width_applied && narrow_options_hit && compact_height_restored &&
        hover_row_stays_client && reading_body_is_click_through &&
        reading_body_uses_transparent_style ? 0 : 5;
  }
  if (managed_mode) {
    KillTimer(window, kDemoTimer);
    state.using_demo_lines = false;
    state.lines.clear();
    state.active_line = -1;
  }
  ShowWindow(window, managed_mode ? SW_HIDE : (show_command == 0 ? SW_SHOW : show_command));
  UpdateWindow(window);

  OverlayPipeServer pipe(window);
  state.pipe = &pipe;
  if (!pipe.Start()) {
    state.close_reason = "pipe_start_failed";
    AppendDiagnosticEvent("pipe_start_failed", GetLastError());
    DestroyWindow(window);
    return 3;
  }
  AppendDiagnosticEvent("pipe_ready");

  const DWORD parent_pid = ParentPidFromCommandLine(command_line);
  if (parent_pid != 0) {
    HANDLE parent = OpenProcess(SYNCHRONIZE, FALSE, parent_pid);
    if (parent != nullptr) {
      std::thread([parent, window] {
        WaitForSingleObject(parent, INFINITE);
        CloseHandle(parent);
        if (IsWindow(window)) PostMessageW(window, kOverlayParentExitedMessage, 0, 0);
      }).detach();
    }
  }

  MSG message{};
  while (GetMessageW(&message, nullptr, 0, 0) > 0) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }
  state.pipe = nullptr;
  pipe.Stop();
  AppendDiagnosticEvent("process_exit", static_cast<DWORD>(message.wParam));
  return static_cast<int>(message.wParam);
}
