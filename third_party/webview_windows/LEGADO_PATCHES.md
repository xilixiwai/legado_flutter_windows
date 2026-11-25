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
| `lib/src/webview.dart` | ①②③⑥⑦ |
| `windows/webview.cc` | ①⑥⑦ |
| `windows/webview.h` | ①⑥⑦ |
| `windows/webview_bridge.cc` | ①⑥⑦ |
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

### ⑦ 首次顶层请求通道（2026-11-25，235批）

- 新增`WebviewController.loadRequest(url, method, headers, body)`及独立MethodChannel；普通`loadUrl`和其它WebView调用点保留原路径。C++用锁定SDK已有的`ICoreWebView2Environment2::CreateWebResourceRequest`及`ICoreWebView2_2::NavigateWithWebResourceRequest`，POST正文经可定位的COM流传递原始字节。
- WebView2 API只支持GET/POST，HEAD和非POST正文明确返回错误。原生层再次校验HTTP(S)地址、请求头名称/换行和浏览器保留头；订阅页面在调用前也拒绝代理、retry、bodyJs、type等无法保持语义的选项。Cookie由①既有CDP通道预装，UA走既有设置API。
- 自定义头和POST正文可能随重定向被WebView2继续发送。真实回环证实`NavigationStarting`改头或取消均不足以阻止目标服务器收到请求，因此有自定义头或正文的loadRequest临时安装`WebResourceRequested`顶层Document守卫；跨origin时在发送前提供预建的本地403响应，并按navigationId映射为`RedirectFailed`，由页面显示重试入口。同origin重定向仍由浏览器处理方法及正文转换；iframe/frame和其它资源保持浏览器路径。导航完成、替换或释放时移除守卫，不建立通用资源执行器。
- Cookie保存在共享WebView2配置文件中，按浏览器域规则生效，可能继续用于后续同域浏览；本补丁不提供每次请求或每个订阅源的独立cookie jar。
- Dart通道、请求准备与真实页面回归分别在`test/ui/subscription_book_source_import_test.dart`、`test/model/subscription_webview_request_test.dart`、`test/ui/subscription_webview_request_page_test.dart`。`tool/subscription_import/native_main.dart`用隔离DB及本机HTTP记录方法、正文、头和重定向；235最终探针29项全部通过、运行异常0，跨origin302/307/308目标服务器均未收到请求，普通GET/Cookie-only浏览及原导入链通过。证据在`build/task-tmp/subscription-webview-request-235-20261125/native-sandbox-resume-guard/result.json`；完整2280/22/0及严格分析0问题，普通Release/运行同步/Git终态另见WORK_LOG和任务目录。

## 已知风险

- **CDP 依赖**：①走的是 WebView2 的 DevTools 协议。WebView2 Runtime 是随系统自动更新的，
  微软如果改了 `Network.getCookies` 的返回结构，表现是**静默失败**——`getCookies` 返回空串，
  Dart 侧 `_syncCookies` 里 `cookie.trim().isEmpty` 直接 return，日志只有一行 debug。
  症状会是「登录过的源突然又要登录」，不会有异常抛出。
- **`webviewCookieParamsForTest` 被生产代码调用**：名字带 `ForTest` 且标了
  `@visibleForTesting`，但 `setCookies()` 真在用它。改名或删除会连带弄坏写 cookie 的路径。
  这是个命名债，不是死代码。
- **上游已走远**：本 fork 基于 0.4.0，上游主干还在动。合并新版本时上面 7 组补丁**都得手工重放**，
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

本机WebView2探针覆盖首次Cookie注入及重定向边界，最终运行结果见对应批次记录。真实站点Cookie双向登录仍须人工验证：打开需要登录的书源→登录→关闭登录页→正常取章节内容。本机回环不能替代站点验证。
