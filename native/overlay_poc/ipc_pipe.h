#pragma once

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <atomic>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

constexpr UINT kOverlayPipeCommandMessage = WM_APP + 41;

struct OverlayPipeLyric {
  int index = 0;
  std::wstring text;
};

struct OverlayPipeCommand {
  enum class Type {
    show,
    hide,
    lyrics,
    style,
    playback,
    shutdown,
  };

  Type type = Type::show;
  bool has_frame = false;
  int x = 0;
  int y = 0;
  int width = 0;
  int height = 0;
  int current_index = 0;
  bool has_font_size = false;
  int font_size = 0;
  bool has_font_family = false;
  std::wstring font_family;
  bool has_always_on_top = false;
  bool always_on_top = false;
  bool has_playing = false;
  bool playing = false;
  bool has_opacity = false;
  double opacity = 0.92;
  bool has_content_opacity = false;
  double content_opacity = 0.92;
  bool has_background_opacity = false;
  double background_opacity = 0.92;
  bool has_hide_text_background = false;
  bool hide_text_background = false;
  bool has_line_height = false;
  double line_height = 1.5;
  bool has_bold = false;
  bool bold = false;
  bool has_italic = false;
  bool italic = false;
  bool has_text_align = false;
  int text_align = 1;
  bool has_text_color_mode = false;
  int text_color_mode = 0;
  std::vector<OverlayPipeLyric> lines;
};

class OverlayPipeServer {
 public:
  explicit OverlayPipeServer(HWND target_window);
  ~OverlayPipeServer();

  OverlayPipeServer(const OverlayPipeServer&) = delete;
  OverlayPipeServer& operator=(const OverlayPipeServer&) = delete;

  bool Start();
  void Stop();

  void SendFrameChanged(const RECT& frame);
  void SendInteraction(const wchar_t* action, bool value);
  void SendAction(const wchar_t* action);
  void SendStyleChanged(double opacity, double content_opacity,
                        double background_opacity, double font_size,
                        double line_height, bool bold, bool italic,
                        int text_align, int text_color_mode, bool always_on_top,
                        bool hide_text_background);
  void SendClosed(const wchar_t* reason);

 private:
  void Run();
  void HandleLine(const std::wstring& line);
  bool SendJsonLine(const std::wstring& json);

  HWND target_window_ = nullptr;
  std::wstring pipe_name_;
  HANDLE active_pipe_ = INVALID_HANDLE_VALUE;
  bool stopping_ = false;
  std::atomic_bool client_events_enabled_{true};
  std::thread worker_;
  std::mutex mutex_;
};
