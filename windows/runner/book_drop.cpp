#include "book_drop.h"

#include <shellapi.h>
#include <utility>

BookDropTarget::BookDropTarget(HWND window, HWND view, Callback callback)
    : window_(window), view_(view), callback_(std::move(callback)) {}

BookDropTarget::~BookDropTarget() { SetEnabled(false); }

void BookDropTarget::SetEnabled(bool enabled) {
  enabled_ = enabled;
  for (HWND hwnd : {window_, view_}) {
    if (!IsWindow(hwnd)) continue;
    if (enabled) {
      if (SetWindowSubclass(hwnd, WindowProc, reinterpret_cast<UINT_PTR>(this),
                            reinterpret_cast<DWORD_PTR>(this))) {
        DragAcceptFiles(hwnd, TRUE);
      }
    } else {
      DragAcceptFiles(hwnd, FALSE);
      RemoveWindowSubclass(hwnd, WindowProc, reinterpret_cast<UINT_PTR>(this));
    }
  }
}

LRESULT CALLBACK BookDropTarget::WindowProc(HWND hwnd, UINT message,
    WPARAM wparam, LPARAM lparam, UINT_PTR id, DWORD_PTR data) {
  auto* target = reinterpret_cast<BookDropTarget*>(data);
  if (message == WM_DROPFILES) {
    const auto drop = reinterpret_cast<HDROP>(wparam);
    // Always release the shell-owned block, including disabled/empty drops.
    struct FinishDrop {
      HDROP value;
      ~FinishDrop() { DragFinish(value); }
    } finish{drop};
    if (target->enabled_) {
      const UINT count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
      std::vector<std::wstring> paths;
      paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT length = DragQueryFileW(drop, i, nullptr, 0);
        std::wstring path(length + 1, L'\0');
        const UINT copied = DragQueryFileW(drop, i, path.data(), length + 1);
        if (copied == 0) continue;
        path.resize(copied);
        paths.push_back(std::move(path));
      }
      if (!paths.empty()) target->callback_(std::move(paths));
    }
    return 0;
  }
  if (message == WM_NCDESTROY) RemoveWindowSubclass(hwnd, WindowProc, id);
  return DefSubclassProc(hwnd, message, wparam, lparam);
}
