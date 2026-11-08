#ifndef RUNNER_BOOK_DROP_H_
#define RUNNER_BOOK_DROP_H_

#include <windows.h>
#include <commctrl.h>
#include <functional>
#include <string>
#include <vector>

// Small lifetime-bound bridge for Explorer's file drops on the runner and view.
class BookDropTarget {
 public:
  using Callback = std::function<void(std::vector<std::wstring>)>;
  BookDropTarget(HWND window, HWND view, Callback callback);
  ~BookDropTarget();
  void SetEnabled(bool enabled);

 private:
  static LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wparam,
                                    LPARAM lparam, UINT_PTR id, DWORD_PTR data);
  HWND window_;
  HWND view_;
  bool enabled_ = false;
  Callback callback_;
};

#endif
