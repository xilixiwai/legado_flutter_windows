#include "ipc_pipe.h"

#include <sddl.h>

#include <array>
#include <climits>
#include <cwchar>
#include <cwctype>
#include <cmath>
#include <memory>
#include <string_view>
#include <utility>

namespace {

constexpr wchar_t kPipeName[] = L"\\\\.\\pipe\\legado_overlay_poc_v1";
constexpr int kProtocolVersion = 1;
constexpr size_t kMaxMessageBytes = 64 * 1024;

bool CreatePipeSecurityDescriptor(PSECURITY_DESCRIPTOR* descriptor) {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  DWORD size = 0;
  GetTokenInformation(token, TokenLogonSid, nullptr, 0, &size);
  if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || size == 0) {
    CloseHandle(token);
    return false;
  }
  std::vector<BYTE> storage(size);
  const BOOL queried = GetTokenInformation(token, TokenLogonSid, storage.data(), size, &size);
  CloseHandle(token);
  if (!queried) {
    return false;
  }
  const auto* groups = reinterpret_cast<const TOKEN_GROUPS*>(storage.data());
  if (groups->GroupCount != 1 ||
      (groups->Groups[0].Attributes & SE_GROUP_LOGON_ID) != SE_GROUP_LOGON_ID) {
    return false;
  }
  LPWSTR logon_sid = nullptr;
  if (!ConvertSidToStringSidW(groups->Groups[0].Sid, &logon_sid)) {
    return false;
  }
  // The logon SID also passes the restricted-token SID check. GR|GW includes
  // SYNCHRONIZE and FILE_CREATE_PIPE_INSTANCE, as requested by the .NET client.
  // OW:RC suppresses the owner's implicit WRITE_DAC; no ACL-management grant.
  const std::wstring sddl = L"D:P(A;;GRGW;;;" + std::wstring(logon_sid) + L")(A;;RC;;;OW)";
  LocalFree(logon_sid);
  return ConvertStringSecurityDescriptorToSecurityDescriptorW(
      sddl.c_str(), SDDL_REVISION_1, descriptor, nullptr) != FALSE;
}

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) {
    return L"";
  }
  const int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                                         static_cast<int>(text.size()), nullptr, 0);
  if (length <= 0) {
    return L"";
  }
  std::wstring result(static_cast<size_t>(length), L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()),
                      result.data(), length);
  return result;
}

std::string WideToUtf8(const std::wstring& text) {
  if (text.empty()) {
    return "";
  }
  const int length = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, text.data(),
                                         static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  if (length <= 0) {
    return "";
  }
  std::string result(static_cast<size_t>(length), '\0');
  WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()),
                      result.data(), length, nullptr, nullptr);
  return result;
}

void SkipSpace(const std::wstring& text, size_t* position) {
  while (*position < text.size() && iswspace(text[*position]) != 0) {
    ++(*position);
  }
}

bool SeekValue(const std::wstring& text, std::wstring_view key, size_t start, size_t* value_position) {
  const std::wstring token = L"\"" + std::wstring(key.data(), key.size()) + L"\"";
  const size_t key_position = text.find(token, start);
  if (key_position == std::wstring::npos) {
    return false;
  }
  size_t cursor = key_position + token.size();
  SkipSpace(text, &cursor);
  if (cursor >= text.size() || text[cursor] != L':') {
    return false;
  }
  ++cursor;
  SkipSpace(text, &cursor);
  *value_position = cursor;
  return true;
}

bool ParseJsonString(const std::wstring& text, size_t position, std::wstring* value, size_t* next) {
  if (position >= text.size() || text[position] != L'\"') {
    return false;
  }
  std::wstring result;
  for (size_t cursor = position + 1; cursor < text.size(); ++cursor) {
    const wchar_t character = text[cursor];
    if (character == L'\"') {
      *value = std::move(result);
      *next = cursor + 1;
      return true;
    }
    if (character != L'\\') {
      result.push_back(character);
      continue;
    }
    if (++cursor >= text.size()) {
      return false;
    }
    switch (text[cursor]) {
      case L'\"': result.push_back(L'\"'); break;
      case L'\\': result.push_back(L'\\'); break;
      case L'/': result.push_back(L'/'); break;
      case L'b': result.push_back(L'\b'); break;
      case L'f': result.push_back(L'\f'); break;
      case L'n': result.push_back(L'\n'); break;
      case L'r': result.push_back(L'\r'); break;
      case L't': result.push_back(L'\t'); break;
      case L'u': {
        if (cursor + 4 >= text.size()) {
          return false;
        }
        unsigned int codepoint = 0;
        for (size_t digit = 1; digit <= 4; ++digit) {
          const wchar_t hex = text[cursor + digit];
          codepoint <<= 4U;
          if (hex >= L'0' && hex <= L'9') {
            codepoint |= static_cast<unsigned int>(hex - L'0');
          } else if (hex >= L'a' && hex <= L'f') {
            codepoint |= static_cast<unsigned int>(hex - L'a' + 10);
          } else if (hex >= L'A' && hex <= L'F') {
            codepoint |= static_cast<unsigned int>(hex - L'A' + 10);
          } else {
            return false;
          }
        }
        result.push_back(static_cast<wchar_t>(codepoint));
        cursor += 4;
        break;
      }
      default:
        return false;
    }
  }
  return false;
}

bool FindString(const std::wstring& text, std::wstring_view key, std::wstring* value) {
  size_t position = 0;
  if (!SeekValue(text, key, 0, &position)) {
    return false;
  }
  size_t ignored = 0;
  return ParseJsonString(text, position, value, &ignored);
}

bool FindInteger(const std::wstring& text, std::wstring_view key, int* value) {
  size_t position = 0;
  if (!SeekValue(text, key, 0, &position)) {
    return false;
  }
  const wchar_t* begin = text.c_str() + position;
  wchar_t* end = nullptr;
  const long parsed = wcstol(begin, &end, 10);
  if (end == begin || parsed < INT_MIN || parsed > INT_MAX) {
    return false;
  }
  *value = static_cast<int>(parsed);
  return true;
}

bool FindDouble(const std::wstring& text, std::wstring_view key, double* value) {
  size_t position = 0;
  if (!SeekValue(text, key, 0, &position)) {
    return false;
  }
  const wchar_t* begin = text.c_str() + position;
  wchar_t* end = nullptr;
  const double parsed = wcstod(begin, &end);
  if (end == begin || !std::isfinite(parsed)) {
    return false;
  }
  *value = parsed;
  return true;
}

bool FindBoolean(const std::wstring& text, std::wstring_view key, bool* value) {
  size_t position = 0;
  if (!SeekValue(text, key, 0, &position)) {
    return false;
  }
  if (text.compare(position, 4, L"true") == 0) {
    *value = true;
    return true;
  }
  if (text.compare(position, 5, L"false") == 0) {
    *value = false;
    return true;
  }
  return false;
}

std::vector<int> FindIntegers(const std::wstring& text, std::wstring_view key) {
  std::vector<int> values;
  size_t search_from = 0;
  while (search_from < text.size()) {
    size_t position = 0;
    if (!SeekValue(text, key, search_from, &position)) {
      break;
    }
    const wchar_t* begin = text.c_str() + position;
    wchar_t* end = nullptr;
    const long parsed = wcstol(begin, &end, 10);
    if (end != begin && parsed >= INT_MIN && parsed <= INT_MAX) {
      values.push_back(static_cast<int>(parsed));
      search_from = static_cast<size_t>(end - text.c_str());
    } else {
      search_from = position + 1;
    }
  }
  return values;
}

std::vector<std::wstring> FindStrings(const std::wstring& text, std::wstring_view key) {
  std::vector<std::wstring> values;
  size_t search_from = 0;
  while (search_from < text.size()) {
    size_t position = 0;
    if (!SeekValue(text, key, search_from, &position)) {
      break;
    }
    std::wstring value;
    size_t next = 0;
    if (ParseJsonString(text, position, &value, &next)) {
      values.push_back(std::move(value));
      search_from = next;
    } else {
      search_from = position + 1;
    }
  }
  return values;
}

std::wstring EscapeJson(const std::wstring& value) {
  std::wstring escaped;
  for (const wchar_t character : value) {
    switch (character) {
      case L'\"': escaped += L"\\\""; break;
      case L'\\': escaped += L"\\\\"; break;
      case L'\n': escaped += L"\\n"; break;
      case L'\r': escaped += L"\\r"; break;
      case L'\t': escaped += L"\\t"; break;
      default: escaped.push_back(character); break;
    }
  }
  return escaped;
}

std::wstring RequestIdOrEmpty(const std::wstring& line) {
  std::wstring request_id;
  FindString(line, L"requestId", &request_id);
  return request_id;
}

}  // namespace

OverlayPipeServer::OverlayPipeServer(HWND target_window)
    : target_window_(target_window), pipe_name_(kPipeName) {}

OverlayPipeServer::~OverlayPipeServer() {
  Stop();
}

bool OverlayPipeServer::Start() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (worker_.joinable()) {
    return false;
  }
  stopping_ = false;
  worker_ = std::thread(&OverlayPipeServer::Run, this);
  return true;
}

void OverlayPipeServer::Stop() {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!worker_.joinable()) {
      return;
    }
    stopping_ = true;
  }
  worker_.join();
}

void OverlayPipeServer::SendFrameChanged(const RECT& frame) {
  if (!client_events_enabled_.load()) return;
  SendJsonLine(L"{\"version\":1,\"type\":\"frameChanged\",\"frame\":{\"x\":" +
               std::to_wstring(frame.left) + L",\"y\":" + std::to_wstring(frame.top) +
               L",\"width\":" + std::to_wstring(frame.right - frame.left) + L",\"height\":" +
               std::to_wstring(frame.bottom - frame.top) + L"}}");
}

void OverlayPipeServer::SendInteraction(const wchar_t* action, bool value) {
  if (!client_events_enabled_.load()) return;
  SendJsonLine(L"{\"version\":1,\"type\":\"interaction\",\"action\":\"" +
               EscapeJson(std::wstring(action)) + L"\",\"value\":" +
               (value ? L"true" : L"false") + L"}");
}

void OverlayPipeServer::SendAction(const wchar_t* action) {
  if (!client_events_enabled_.load()) return;
  SendJsonLine(L"{\"version\":1,\"type\":\"interaction\",\"action\":\"" +
               EscapeJson(std::wstring(action)) + L"\"}");
}

void OverlayPipeServer::SendStyleChanged(double opacity, double content_opacity,
                                         double background_opacity, double font_size,
                                         double line_height, bool bold,
                                         bool italic, int text_align, int text_color_mode,
                                         bool always_on_top, bool hide_text_background) {
  if (!client_events_enabled_.load()) return;
  SendJsonLine(std::wstring(L"{\"version\":1,\"type\":\"styleChanged\",\"style\":{") +
               L"\"opacity\":" + std::to_wstring(opacity) +
               L",\"contentOpacity\":" + std::to_wstring(content_opacity) +
               L",\"backgroundOpacity\":" + std::to_wstring(background_opacity) +
               L",\"hideTextBackground\":" + (hide_text_background ? L"true" : L"false") +
               L",\"fontSize\":" + std::to_wstring(font_size) +
               L",\"lineHeight\":" + std::to_wstring(line_height) +
               L",\"bold\":" + (bold ? L"true" : L"false") +
               L",\"italic\":" + (italic ? L"true" : L"false") +
               L",\"textAlign\":" + std::to_wstring(text_align) +
               L",\"textColorMode\":" + std::to_wstring(text_color_mode) +
               L",\"alwaysOnTop\":" + (always_on_top ? L"true" : L"false") + L"}}");
}

void OverlayPipeServer::SendClosed(const wchar_t* reason) {
  if (!client_events_enabled_.load()) return;
  SendJsonLine(L"{\"version\":1,\"type\":\"closed\",\"reason\":\"" +
               EscapeJson(std::wstring(reason)) + L"\"}");
}

bool OverlayPipeServer::SendJsonLine(const std::wstring& json) {
  const std::string utf8 = WideToUtf8(json + L"\n");
  if (utf8.empty()) {
    return false;
  }
  std::lock_guard<std::mutex> lock(mutex_);
  if (active_pipe_ == INVALID_HANDLE_VALUE) {
    return false;
  }
  DWORD written = 0;
  return WriteFile(active_pipe_, utf8.data(), static_cast<DWORD>(utf8.size()), &written, nullptr) &&
         static_cast<size_t>(written) == utf8.size();
}

void OverlayPipeServer::Run() {
  PSECURITY_DESCRIPTOR security_descriptor = nullptr;
  if (!CreatePipeSecurityDescriptor(&security_descriptor)) {
    return;
  }
  const std::unique_ptr<void, decltype(&LocalFree)> security_guard(security_descriptor, LocalFree);
  SECURITY_ATTRIBUTES attributes{};
  attributes.nLength = sizeof(attributes);
  attributes.lpSecurityDescriptor = security_descriptor;

  while (true) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (stopping_) {
        return;
      }
    }

    HANDLE pipe = CreateNamedPipeW(pipe_name_.c_str(), PIPE_ACCESS_DUPLEX,
                                   PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_NOWAIT |
                                       PIPE_REJECT_REMOTE_CLIENTS,
                                   1, 64 * 1024, 64 * 1024, 0, &attributes);
    if (pipe == INVALID_HANDLE_VALUE) {
      Sleep(50);
      continue;
    }

    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (stopping_) {
        CloseHandle(pipe);
        return;
      }
      active_pipe_ = pipe;
    }

    bool connected = false;
    while (!connected) {
      {
        std::lock_guard<std::mutex> lock(mutex_);
        if (stopping_) {
          break;
        }
      }
      if (ConnectNamedPipe(pipe, nullptr)) {
        connected = true;
        break;
      }
      const DWORD error = GetLastError();
      if (error == ERROR_PIPE_CONNECTED) {
        connected = true;
        break;
      }
      if (error == ERROR_PIPE_LISTENING) {
        Sleep(20);
        continue;
      }
      break;
    }

    if (connected) {
      std::string buffered;
      std::array<char, 4096> bytes{};
      while (true) {
        {
          std::lock_guard<std::mutex> lock(mutex_);
          if (stopping_) {
            break;
          }
        }

        DWORD received = 0;
        if (ReadFile(pipe, bytes.data(), static_cast<DWORD>(bytes.size()), &received, nullptr) &&
            received > 0) {
          buffered.append(bytes.data(), received);
          if (buffered.size() > kMaxMessageBytes) {
            SendJsonLine(L"{\"version\":1,\"type\":\"error\",\"code\":\"message_too_large\",\"message\":\"JSON line exceeds 64 KiB\"}");
            buffered.clear();
          }
          size_t line_end = 0;
          while ((line_end = buffered.find('\n')) != std::string::npos) {
            std::string line = buffered.substr(0, line_end);
            buffered.erase(0, line_end + 1);
            if (!line.empty() && line.back() == '\r') {
              line.pop_back();
            }
            const std::wstring wide_line = Utf8ToWide(line);
            if (wide_line.empty() && !line.empty()) {
              SendJsonLine(L"{\"version\":1,\"type\":\"error\",\"code\":\"invalid_utf8\",\"message\":\"Message must be UTF-8\"}");
            } else {
              HandleLine(wide_line);
            }
          }
          continue;
        }

        const DWORD error = GetLastError();
        if (error == ERROR_NO_DATA) {
          Sleep(20);
          continue;
        }
        if (error == ERROR_BROKEN_PIPE || error == ERROR_PIPE_NOT_CONNECTED) {
          break;
        }
        break;
      }
    }

    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (active_pipe_ == pipe) {
        active_pipe_ = INVALID_HANDLE_VALUE;
      }
      DisconnectNamedPipe(pipe);
      CloseHandle(pipe);
      if (stopping_) {
        return;
      }
    }
  }
}
void OverlayPipeServer::HandleLine(const std::wstring& line) {
  const std::wstring request_id = RequestIdOrEmpty(line);
  const auto send_error = [this, &request_id](const wchar_t* code, const wchar_t* message) {
    SendJsonLine(L"{\"version\":1,\"type\":\"error\",\"requestId\":\"" +
                 EscapeJson(request_id) + L"\",\"code\":\"" +
                 EscapeJson(std::wstring(code)) + L"\",\"message\":\"" +
                 EscapeJson(std::wstring(message)) + L"\"}");
  };

  int version = 0;
  std::wstring type;
  if (!FindInteger(line, L"version", &version) || version != kProtocolVersion) {
    send_error(L"unsupported_version", L"Protocol version must be 1");
    return;
  }
  if (request_id.empty()) {
    send_error(L"missing_request_id", L"requestId is required");
    return;
  }
  if (!FindString(line, L"type", &type)) {
    send_error(L"missing_type", L"type is required");
    return;
  }
  if (type == L"hello") {
    bool receive_events = true;
    if (FindBoolean(line, L"receiveEvents", &receive_events)) {
      client_events_enabled_.store(receive_events);
    }
    SendJsonLine(L"{\"version\":1,\"type\":\"ready\",\"requestId\":\"" +
                 EscapeJson(request_id) +
                 L"\",\"capabilities\":{\"jsonLines\":true,\"perMonitorDpi\":true,\"transparentSurface\":true,\"lyrics\":true,\"style\":true}}");
    return;
  }

  auto command = std::make_unique<OverlayPipeCommand>();
  if (type == L"show") {
    command->type = OverlayPipeCommand::Type::show;
    int x = 0;
    int y = 0;
    int width = 0;
    int height = 0;
    const bool has_x = FindInteger(line, L"x", &x);
    const bool has_y = FindInteger(line, L"y", &y);
    const bool has_width = FindInteger(line, L"width", &width);
    const bool has_height = FindInteger(line, L"height", &height);
    command->has_frame = has_x && has_y && has_width && has_height;
    command->x = x;
    command->y = y;
    command->width = width;
    command->height = height;
  } else if (type == L"hide") {
    command->type = OverlayPipeCommand::Type::hide;
  } else if (type == L"lyrics") {
    command->type = OverlayPipeCommand::Type::lyrics;
    if (!FindInteger(line, L"currentIndex", &command->current_index)) {
      send_error(L"missing_current_index", L"lyrics requires currentIndex");
      return;
    }
    const std::vector<int> indexes = FindIntegers(line, L"index");
    const std::vector<std::wstring> texts = FindStrings(line, L"text");
    if (indexes.empty() || indexes.size() != texts.size()) {
      send_error(L"invalid_lyrics", L"lines must contain matching index and text values");
      return;
    }
    for (size_t index = 0; index < texts.size(); ++index) {
      command->lines.push_back(OverlayPipeLyric{indexes[index], texts[index]});
    }
  } else if (type == L"style") {
    command->type = OverlayPipeCommand::Type::style;
    command->has_font_size = FindInteger(line, L"fontSize", &command->font_size);
    command->has_font_family = FindString(line, L"fontFamily", &command->font_family);
    command->has_always_on_top = FindBoolean(line, L"alwaysOnTop", &command->always_on_top);
    command->has_opacity = FindDouble(line, L"opacity", &command->opacity);
    command->has_content_opacity =
        FindDouble(line, L"contentOpacity", &command->content_opacity);
    command->has_background_opacity =
        FindDouble(line, L"backgroundOpacity", &command->background_opacity);
    command->has_hide_text_background =
        FindBoolean(line, L"hideTextBackground", &command->hide_text_background);
    command->has_line_height = FindDouble(line, L"lineHeight", &command->line_height);
    command->has_bold = FindBoolean(line, L"bold", &command->bold);
    command->has_italic = FindBoolean(line, L"italic", &command->italic);
    command->has_text_align = FindInteger(line, L"textAlign", &command->text_align);
    command->has_text_color_mode =
        FindInteger(line, L"textColorMode", &command->text_color_mode);
  } else if (type == L"playback") {
    command->type = OverlayPipeCommand::Type::playback;
    command->has_playing = FindBoolean(line, L"playing", &command->playing);
  } else if (type == L"shutdown") {
    command->type = OverlayPipeCommand::Type::shutdown;
  } else {
    send_error(L"unknown_type", L"Unsupported command type");
    return;
  }

  OverlayPipeCommand* raw_command = command.release();
  if (!PostMessageW(target_window_, kOverlayPipeCommandMessage, 0,
                    reinterpret_cast<LPARAM>(raw_command))) {
    delete raw_command;
    send_error(L"window_unavailable", L"Native overlay window is unavailable");
  }
}
