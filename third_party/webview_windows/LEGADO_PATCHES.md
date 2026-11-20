# Legado Windows 补丁记录

上游包：`webview_windows` 0.4.0（BSD 3-Clause，见 `LICENSE`）
上游仓库：<https://github.com/jnschulze/flutter-webview-windows>
挂载方式：`pubspec.yaml` 的 `dependency_overrides` 指向 `third_party/webview_windows`

> 本目录是**改过的**上游副本。`pubspec.yaml` 里 `webview_windows: ^0.4.0` 那行只是声明位，
> 实际用的永远是这份本地副本。不要直接把这个目录换成 pub 上的新版本，会静默丢掉下面的补丁。

## 补丁清单

相对上游 0.4.0，只有 6 个文件有内容差异（其余文件仅行尾 CRLF/LF 不同）：

| 文件 | 补丁 |
| --- | --- |
| `lib/src/webview.dart` | ①②③⑥ |
| `windows/webview.cc` | ①⑥ |
| `windows/webview.h` | ①⑥ |
| `windows/webview_bridge.cc` | ①⑥ |
| `windows/CMakeLists.txt` | ④ |
| `pubspec.yaml` | ⑤ |

### ① Cookie 读写（2026-07-08 引入读、2026-08-05 补齐写）

上游只有 `clearCookies()`，没有读也没有写。书源登录、Cloudflare 安全验证都需要在 WebView 和
Dart 侧的 cookie jar 之间搬 cookie，这是本 fork 存在的**主要原因**。

- Dart：`WebviewController.getCookies(url)` → HTTP Cookie 头字符串；
  `setCookies(url, cookieHeader)` 把 Cookie 头写回 WebView。
- C++：`Webview::GetCookies` / `SetCookies` 走 **CDP**（`CallDevToolsProtocolMethod`）的
  `Network.getCookies` / `Network.setCookies`；`webview_bridge.cc` 注册 `getCookies` /
  `setCookies` 两个 method channel 方法。

选 CDP 而不是 `ICoreWebView2CookieManager`，是因为 CDP 一次调用就能按 URL 批量读写，
不用逐个构造 `ICoreWebView2Cookie`；代价是依赖 WebView2 的 DevTools 协议表面。

调用点：`lib/loader/web_view_loader.dart:276`（写）、`:585`（读）、
`lib/ui/source/book_source_login_page.dart:691`、`lib/ui/subscription/article_list_page.dart:253`。

### ② Flutter 3.x API 迁移

上游 0.4.0 停在 Flutter 3.3 时代的 API，在当前 Flutter 上会报废弃或直接编译不过：

- `color.value` → `color.toARGB32()`（`Color.value` 已废弃）
- `window.devicePixelRatio` → `PlatformDispatcher.instance.views.first.devicePixelRatio`
  （顶层 `window` 已废弃）

这两处是**跟着 Flutter 版本走的**，升 Flutter 时优先检查。

### ③ `webviewCookieParamsForTest`

把 Cookie 头 → CDP `cookies` 数组的解析逻辑提成顶层函数，让
`test/loader/web_view_loader_test.dart` 能在不起 WebView 的情况下测它。
测的是「`cf_clearance=token==` 这种值里带 `=` 的 cookie 不会被截断」——
按第一个 `=` 切分，而不是 `split('=')`。

### ④ CMake：NuGet 依赖下载竞态（2026-07-13）

上游用 `add_custom_command(TARGET ... PRE_BUILD)` 下 NuGet 包，和插件目标之间**没有依赖边**，
并行构建时会出现「WebView2.targets 还没下载完就开始链接」。改成 `OUTPUT`-based 自定义命令
加 `add_dependencies`，把顺序变成 CMake 层面的硬依赖。

纯构建可靠性修复，不影响运行时行为。

### ⑤ `pubspec.yaml` SDK 约束

`sdk: ">=2.13.0 <3.0.0"` → `">=3.0.0 <4.0.0"`。上游约束把 Dart 3 排除在外，不改进不了 pub get。

### ⑥ 可选的导航前拦截（2026-11-20）

- Dart `setNavigationInterceptionPrefixes(List<String>)` 默认为空；只有订阅浏览器和文章详情配置两条 `yuedu/legado://booksource/importonline?` 前缀。
- C++ 在 `NavigationStarting` 取消匹配导航、在 `NewWindowRequested` 标记已处理，通过独立 `navigationIntercepted` 事件流交给已有书源导入。匹配忽略 ASCII 大小写，空数组关闭。
- 涉及 `lib/src/webview.dart`、`windows/webview.{h,cc}`、`windows/webview_bridge.cc`；不改 HTTP(S)、Cookie、登录或其他 WebView 默认策略。
- 专项 `test/ui/subscription_book_source_import_test.dart` 验证 Dart 通道和门禁；`tool/subscription_import/native_main.dart` 是受 marker 保护的真实 WebView2/隔离 DB 回归探针，原生验证状态另见本轮 WORK_LOG，不能用 mock 测试替代。

## 已知风险

- **CDP 依赖**：①走的是 WebView2 的 DevTools 协议。WebView2 Runtime 是随系统自动更新的，
  微软如果改了 `Network.getCookies` 的返回结构，表现是**静默失败**——`getCookies` 返回空串，
  Dart 侧 `_syncCookies` 里 `cookie.trim().isEmpty` 直接 return，日志只有一行 debug。
  症状会是「登录过的源突然又要登录」，不会有异常抛出。
- **`webviewCookieParamsForTest` 被生产代码调用**：名字带 `ForTest` 且标了
  `@visibleForTesting`，但 `setCookies()` 真在用它。改名或删除会连带弄坏写 cookie 的路径。
  这是个命名债，不是死代码。
- **上游已走远**：本 fork 基于 0.4.0，上游主干还在动。合并新版本时上面 5 组补丁**都得手工重放**，
  ①和④没有对应的上游 PR。
- **行尾**：目录内文件是 CRLF。用 `diff --strip-trailing-cr` 跟上游比，否则 43 个文件全报「differ」。

## 怎么验证 fork 还是好的

```bash
# 1. 确认相对上游只有这 6 个文件有内容差异
CACHE=~/AppData/Local/Pub/Cache/hosted/pub.flutter-io.cn/webview_windows-0.4.0
diff -rq --strip-trailing-cr "$CACHE" third_party/webview_windows | grep '^Files'

# 2. cookie 解析的单元测试
flutter test test/loader/web_view_loader_test.dart
```

Cookie 读写的端到端行为**没有自动化测试**（要真 WebView2 + 真站点），只能手动验：
打开一个需要登录的书源 → 登录 → 关掉登录页 → 正常取章节内容，说明 cookie 双向同步是通的。
