#ifndef RUNNER_CLOSE_DIAGNOSTICS_H_
#define RUNNER_CLOSE_DIAGNOSTICS_H_

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <memory>
#include <string>

namespace close_diagnostics {
void Initialize();
void Record(const char* event, const char* phase = "instant",
            const char* result = "observed", LONGLONG elapsed_us = 0);
LONGLONG NowUs();
void WindowMessage(HWND window, UINT message, WPARAM wparam);
void Finalize();
void DetachChannel();
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> CreateChannel(
    flutter::BinaryMessenger* messenger);
}  // namespace close_diagnostics

#endif
