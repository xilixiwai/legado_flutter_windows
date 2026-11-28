#include "flutter_window.h"

#include <optional>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  theme_channel_.reset();
  book_drop_target_.reset();
  book_drop_channel_.reset();
  // Observe the existing member destruction, before base HWND destruction.
  close_diagnostics::DetachChannel();
  diagnostics_channel_.reset();
  if (flutter_controller_) {
    const auto start = close_diagnostics::NowUs();
    close_diagnostics::Record("controller_engine_destructor", "begin", "running");
    flutter_controller_.reset();
    close_diagnostics::Record("controller_engine_destructor", "end", "success",
                              close_diagnostics::NowUs() - start);
  }
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  theme_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "legado/window_theme",
      &flutter::StandardMethodCodec::GetInstance());
  theme_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const auto* values = call.arguments()
        ? std::get_if<flutter::EncodableMap>(call.arguments()) : nullptr;
    if (call.method_name() != "setTheme") {
      result->NotImplemented();
      return;
    }
    if (!values) { result->Error("arguments", "Expected frame colors"); return; }
    auto dark_it = values->find(flutter::EncodableValue("dark"));
    const bool* dark = dark_it == values->end() ? nullptr : std::get_if<bool>(&dark_it->second);
    auto color = [values](const char* key) -> std::optional<COLORREF> {
      auto it = values->find(flutter::EncodableValue(key));
      if (it == values->end()) return std::nullopt;
      int64_t rgb = -1;
      if (const auto* v = std::get_if<int32_t>(&it->second)) rgb = *v;
      if (const auto* v = std::get_if<int64_t>(&it->second)) rgb = *v;
      if (rgb < 0 || rgb > 0xffffff) return std::nullopt;
      return RGB((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255);
    };
    auto caption = color("caption"), text = color("text"), border = color("border");
    if (!dark || !caption || !text || !border) {
      result->Error("arguments", "Invalid frame colors");
      return;
    }
    auto rounded_it = values->find(flutter::EncodableValue("rounded"));
    const bool* rounded = rounded_it == values->end() ? nullptr : std::get_if<bool>(&rounded_it->second);
    SetAppFrameColors({*dark, *caption, *text, *border, rounded && *rounded});
    if (!SetAppWindowRounded(rounded && *rounded)) {
      result->Error("window_shape", "Unable to apply window region");
      return;
    }
    result->Success();
  });
  diagnostics_channel_ = close_diagnostics::CreateChannel(flutter_controller_->engine()->messenger());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  book_drop_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "legado/book_drop",
      &flutter::StandardMethodCodec::GetInstance());
  book_drop_target_ = std::make_unique<BookDropTarget>(
      GetHandle(), flutter_controller_->view()->GetNativeWindow(),
      [this](std::vector<std::wstring> paths) {
        flutter::EncodableList values;
        for (const auto& path : paths) values.emplace_back(Utf8FromUtf16(path.c_str()));
        book_drop_channel_->InvokeMethod("filesDropped",
            std::make_unique<flutter::EncodableValue>(values));
      });
  book_drop_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "setEnabled" && call.arguments()) {
      const auto* enabled = std::get_if<bool>(call.arguments());
      if (enabled) {
        book_drop_target_->SetEnabled(*enabled);
        result->Success();
        return;
      }
    }
    result->NotImplemented();
  });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  theme_channel_.reset();
  book_drop_target_.reset();
  book_drop_channel_.reset();
  if (flutter_controller_) {
    const auto start = close_diagnostics::NowUs();
    close_diagnostics::Record("controller_engine_on_destroy", "begin", "running");
    close_diagnostics::DetachChannel();
    diagnostics_channel_.reset();
    flutter_controller_ = nullptr;
    close_diagnostics::Record("controller_engine_on_destroy", "end", "success",
                              close_diagnostics::NowUs() - start);
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message != WM_DESTROY && message != WM_NCDESTROY) {
    close_diagnostics::WindowMessage(hwnd, message, wparam);
  }
  // Hidden captions in window_manager retain a nonclient band. Moon's region
  // and Flutter clip must share the full HWND bounds. Leave system work-area
  // and fullscreen calculations to the existing plugin for those states.
  if (message == WM_NCCALCSIZE && wparam && UsesAppFullWindowClient()) {
    return 0;
  }
  // Keep shape in sync before plugins can consume a native size/style event.
  // Region updates are cached to avoid recursive WINDOWPOS/WM_SIZE work.
  if (message == WM_SIZE || message == WM_STYLECHANGED ||
      message == WM_WINDOWPOSCHANGED) {
    UpdateAppWindowShape();
  }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
