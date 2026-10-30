#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  close_diagnostics::Initialize();
  struct DiagnosticExit {
    ~DiagnosticExit() { close_diagnostics::Finalize(); }
  } diagnostic_exit;
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // Create at the final position and size. The former (10, 10) native window
  // was shown before window_manager centered it, causing a visible top-left flash.
  constexpr int kInitialWidth = 1200;
  constexpr int kInitialHeight = 800;
  RECT work_area{};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0);
  const UINT dpi = GetDpiForSystem();
  const double scale = dpi == 0 ? 1.0 : static_cast<double>(dpi) / 96.0;
  const int logical_work_width =
      static_cast<int>((work_area.right - work_area.left) / scale);
  const int logical_work_height =
      static_cast<int>((work_area.bottom - work_area.top) / scale);
  Win32Window::Point origin(
      std::max(0, (logical_work_width - kInitialWidth) / 2),
      std::max(0, (logical_work_height - kInitialHeight) / 2));
  Win32Window::Size size(kInitialWidth, kInitialHeight);
  if (!window.Create(L"legado_windows", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  close_diagnostics::Record("message_loop_exit", "end", "quit_received");
  const auto com_start = close_diagnostics::NowUs();
  close_diagnostics::Record("com_uninitialize", "begin", "running");
  ::CoUninitialize();
  close_diagnostics::Record("com_uninitialize", "end", "success",
                            close_diagnostics::NowUs() - com_start);
  return EXIT_SUCCESS;
}
