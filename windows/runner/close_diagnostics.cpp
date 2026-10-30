#include "close_diagnostics.h"

#include <flutter/standard_method_codec.h>
#include <iomanip>
#include <sstream>
#include <variant>

namespace close_diagnostics {
namespace {
bool enabled = false;
HANDLE file = INVALID_HANDLE_VALUE;
LONGLONG frequency = 1;
LONGLONG origin = 0;
std::string run_id;
std::string close_id;
std::wstring file_path;
std::string version;
std::string startup_utc;
DWORD last_error = 0;
unsigned long request_sequence = 0;
unsigned long writes_failed = 0;
unsigned long dropped = 0;
unsigned long long bytes_written = 0;
constexpr unsigned long long kLimit = 4 * 1024 * 1024;
flutter::MethodChannel<flutter::EncodableValue>* channel = nullptr;

LONGLONG Qpc() {
  LARGE_INTEGER value{};
  QueryPerformanceCounter(&value);
  return value.QuadPart;
}

std::string Utf8(const std::wstring& input) {
  if (input.empty()) return {};
  const int length = WideCharToMultiByte(CP_UTF8, 0, input.data(),
      static_cast<int>(input.size()), nullptr, 0, nullptr, nullptr);
  std::string output(length, '\0');
  WideCharToMultiByte(CP_UTF8, 0, input.data(), static_cast<int>(input.size()),
      output.data(), length, nullptr, nullptr);
  return output;
}

std::string Quote(const std::string& value) {
  std::ostringstream out;
  out << '"';
  for (const unsigned char c : value) {
    if (c == '"' || c == '\\') out << '\\' << c;
    else if (c < 32) out << "\\u" << std::hex << std::setw(4)
                       << std::setfill('0') << static_cast<int>(c) << std::dec;
    else out << c;
  }
  out << '"';
  return out.str();
}

std::string Utc() {
  SYSTEMTIME time{};
  GetSystemTime(&time);
  char text[40]{};
  snprintf(text, sizeof(text), "%04u-%02u-%02uT%02u:%02u:%02u.%03uZ",
      time.wYear, time.wMonth, time.wDay, time.wHour, time.wMinute,
      time.wSecond, time.wMilliseconds);
  return text;
}

bool Write(const std::string& payload) {
  if (!enabled || file == INVALID_HANDLE_VALUE) return false;
  if (bytes_written > kLimit) { ++dropped; return false; }
  const auto qpc = Qpc();
  std::ostringstream line;
  line << "{\"schema\":1,\"runId\":" << Quote(run_id)
       << ",\"closeId\":" << (close_id.empty() ? "null" : Quote(close_id))
       << ",\"pid\":" << GetCurrentProcessId()
       << ",\"tid\":" << GetCurrentThreadId()
       << ",\"qpc\":" << qpc << ",\"qpcFrequency\":" << frequency
       << ",\"monoUs\":" << NowUs() << ",\"utc\":" << Quote(Utc())
       << ",\"writerFailures\":" << writes_failed << ",\"dropped\":" << dropped
       << ",\"data\":" << payload << "}\n";
  const std::string text = line.str();
  DWORD written = 0;
  const bool success = WriteFile(file, text.data(), static_cast<DWORD>(text.size()),
                                 &written, nullptr) && written == text.size();
  bytes_written += written;
  if (!success) {
    last_error = GetLastError();
    ++writes_failed;
    OutputDebugStringA("Legado close diagnostic write failed\n");
  }
  return success;
}

void Flush() {
  if (!enabled || file == INVALID_HANDLE_VALUE) return;
  Record("diagnostic_flush", "begin", "running");
  const auto start = NowUs();
  const bool success = FlushFileBuffers(file) != FALSE;
  const DWORD error = success ? 0 : GetLastError();
  if (!success) { last_error = error; ++writes_failed; }
  Record("diagnostic_flush", "end", success ? "success" : "failed", NowUs() - start);
  // The result record is written after the flush: no self-proof of final durability.
}

flutter::EncodableMap Status() {
  using flutter::EncodableValue;
  return {{EncodableValue("runId"), EncodableValue(run_id)},
      {EncodableValue("path"), EncodableValue(Utf8(file_path))},
      {EncodableValue("qpc"), EncodableValue(Qpc())},
      {EncodableValue("qpcFrequency"), EncodableValue(frequency)},
      {EncodableValue("error"), last_error == 0 ? EncodableValue() :
          EncodableValue("win32_" + std::to_string(last_error))}};
}
}  // namespace

void Initialize() {
  if (origin != 0) return;
  LARGE_INTEGER value{};
  QueryPerformanceFrequency(&value);
  frequency = value.QuadPart;
  origin = Qpc();
  startup_utc = Utc();
  FILETIME created{};
  GetSystemTimeAsFileTime(&created);
  run_id = std::to_string(GetCurrentProcessId()) + "-" +
      std::to_string((static_cast<unsigned long long>(created.dwHighDateTime) << 32) |
                     created.dwLowDateTime);
}

LONGLONG NowUs() {
  return static_cast<LONGLONG>((Qpc() - origin) * 1000000.0L / frequency);
}

void Record(const char* event, const char* phase, const char* result, LONGLONG elapsed_us) {
  if (!enabled) return;
  Write("{\"event\":" + Quote(event) + ",\"phase\":" + Quote(phase) +
        ",\"result\":" + Quote(result) + ",\"elapsedUs\":" + std::to_string(elapsed_us) + "}");
}

void WindowMessage(HWND window, UINT message, WPARAM wparam) {
  if (!enabled) return;
  if ((message == WM_NCLBUTTONDOWN && wparam == HTCLOSE) ||
      (message == WM_SYSCOMMAND && (wparam & 0xfff0) == SC_CLOSE) || message == WM_CLOSE) {
    if (close_id.empty()) close_id = run_id + "/close-1";
    if (message == WM_CLOSE) {
      ++request_sequence;
      Write("{\"event\":\"wm_close\",\"phase\":\"begin\",\"result\":\"received\","
          "\"elapsedUs\":0,\"requestSequence\":" + std::to_string(request_sequence) + "}");
      if (channel != nullptr) {
        channel->InvokeMethod("nativeClose", std::make_unique<flutter::EncodableValue>(
            flutter::EncodableMap{{flutter::EncodableValue("closeId"), flutter::EncodableValue(close_id)}}));
      }
    } else {
      Record(message == WM_NCLBUTTONDOWN ? "caption_close_input" : "sc_close");
    }
  }
  if (message == WM_DESTROY) Record("wm_destroy");
  if (message == WM_NCDESTROY) Record("wm_ncdestroy");
  (void)window;
}

void DetachChannel() { channel = nullptr; }

void Finalize() {
  Record("runner_scope_end", "end", "returning_not_process_exit");
  Flush();
  if (file != INVALID_HANDLE_VALUE) { CloseHandle(file); file = INVALID_HANDLE_VALUE; }
}

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> CreateChannel(
    flutter::BinaryMessenger* messenger) {
  Initialize();
  auto owned = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "legado/close_diagnostics", &flutter::StandardMethodCodec::GetInstance());
  channel = owned.get();
  owned->SetMethodCallHandler([](const auto& call, auto result) {
    using flutter::EncodableValue;
    if (call.method_name() == "configure") {
      const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
      if (args == nullptr) { result->Error("arguments", "map required"); return; }
      const bool next = std::get<bool>(args->at(EncodableValue("enabled")));
      version = std::get<std::string>(args->at(EncodableValue("version")));
      if (!next) {
        Record("diagnostics_disabled");
        Flush();
        enabled = false;
        if (file != INVALID_HANDLE_VALUE) { CloseHandle(file); file = INVALID_HANDLE_VALUE; }
      } else if (!enabled) {
        enabled = true;
        last_error = 0;
        wchar_t current[32768]{};
        const DWORD length = GetCurrentDirectoryW(32768, current);
        if (length == 0 || length >= 32768) {
          last_error = GetLastError();
        } else {
          const std::wstring directory = std::wstring(current) + L"\\logs";
          CreateDirectoryW(directory.c_str(), nullptr);
          file_path = directory + L"\\close-diagnostic-" + std::wstring(run_id.begin(), run_id.end()) + L".jsonl";
          file = CreateFileW(file_path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE,
              nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
          if (file == INVALID_HANDLE_VALUE) last_error = GetLastError();
        }
        Write("{\"event\":\"session\",\"phase\":\"begin\",\"result\":\"enabled\","
              "\"elapsedUs\":0,\"version\":" + Quote(version) +
              ",\"build\":" + std::to_string(FLUTTER_VERSION_BUILD) +
              ",\"startupUtc\":" + Quote(startup_utc) +
              ",\"nativeOriginQpc\":" + std::to_string(origin) + "}");
      }
      result->Success(EncodableValue(Status()));
    } else if (call.method_name() == "event") {
      const auto* payload = std::get_if<std::string>(call.arguments());
      if (enabled && payload != nullptr && payload->size() < 32768) Write(*payload);
      if (last_error != 0) result->Error("diagnostic_io", std::to_string(last_error));
      else result->Success();
    } else { result->NotImplemented(); }
  });
  return owned;
}
}  // namespace close_diagnostics
