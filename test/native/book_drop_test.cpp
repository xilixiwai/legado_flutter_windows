// Build with MSVC /std:c++17, book_drop.cpp, user32.lib shell32.lib comctl32.lib.
#include "../../windows/runner/book_drop.h"
#include <shellapi.h>
#include <shlobj.h>
#ifdef NDEBUG
#undef NDEBUG
#endif
#include <cassert>
#include <cstring>
#include <iostream>

HDROP MakeDrop(const std::vector<std::wstring>& paths) {
  size_t chars = 1;
  for (const auto& path : paths) chars += path.size() + 1;
  const auto memory = GlobalAlloc(GHND, sizeof(DROPFILES) + chars * sizeof(wchar_t));
  assert(memory);
  auto* data = static_cast<DROPFILES*>(GlobalLock(memory));
  data->pFiles = sizeof(DROPFILES);
  data->fWide = TRUE;
  auto* text = reinterpret_cast<wchar_t*>(data + 1);
  for (const auto& path : paths) {
    std::memcpy(text, path.c_str(), (path.size() + 1) * sizeof(wchar_t));
    text += path.size() + 1;
  }
  GlobalUnlock(memory);
  return reinterpret_cast<HDROP>(memory);
}

int main() {
  // Hidden windows only: exercise the real shell HDROP decoding and subclass.
  const HWND parent = CreateWindowExW(0, L"STATIC", L"drop-test", WS_OVERLAPPED,
      0, 0, 400, 300, nullptr, nullptr, nullptr, nullptr);
  const HWND child = CreateWindowExW(0, L"STATIC", L"view", WS_CHILD,
      0, 0, 400, 300, parent, nullptr, nullptr, nullptr);
  assert(parent && child);
  std::vector<std::vector<std::wstring>> received;
  {
    BookDropTarget target(parent, child, [&](auto paths) { received.push_back(paths); });
    target.SetEnabled(true);
    for (const auto window : {parent, child}) {
      assert(GetWindowLongPtr(window, GWL_EXSTYLE) & WS_EX_ACCEPTFILES);
    }
    const std::vector<std::wstring> one{L"E:\\books\\\u4e2d\u6587.epub"};
    SendMessage(parent, WM_DROPFILES, reinterpret_cast<WPARAM>(MakeDrop(one)), 0);
    assert(received.size() == 1 && received.back() == one);
    const std::vector<std::wstring> many{one[0], L"E:\\books\\b.txt",
        L"E:\\" + std::wstring(300, L'x') + L".epub"};
    SendMessage(child, WM_DROPFILES, reinterpret_cast<WPARAM>(MakeDrop(many)), 0);
    assert(received.size() == 2 && received.back() == many);
    target.SetEnabled(false);
    assert(!(GetWindowLongPtr(parent, GWL_EXSTYLE) & WS_EX_ACCEPTFILES));
    assert(!(GetWindowLongPtr(child, GWL_EXSTYLE) & WS_EX_ACCEPTFILES));
    target.SetEnabled(true);
  }
  assert(!(GetWindowLongPtr(parent, GWL_EXSTYLE) & WS_EX_ACCEPTFILES));
  assert(!(GetWindowLongPtr(child, GWL_EXSTYLE) & WS_EX_ACCEPTFILES));
  DestroyWindow(parent);
  std::cout << "PASS: parent/child, Unicode, long path, multi-file, enable/dispose\n";
}
