# 书源兼容能力矩阵

> **状态口径已合并，不要在这份文档里查"还差什么"。**
>
> 这份文档 2026-07-10 写成，它的「当前状态」列冻在那一天。**当前兼容状态的唯一权威是 `docs/SOURCE_COMPATIBILITY_AUDIT_2026-07-08.md` 的「复核结果」一节**（2026-08-29 逐条对代码验证）。
>
> 为什么合并：这份矩阵和那份审计原本各有一张状态表，内容重叠但更新节奏不同，两个月后双双过期，还互相印证出一个错结论（把 2026-07-09 就实现的四项当成未实现）。**一件事只留一处状态记录。**
>
> 这份文档保留的是审计里没有的东西：按模块的实现位置和注意事项，以及扫描器的设计说明。下表的「状态」列已删除，只留实现说明。

## 各模块实现位置与注意事项

| 模块 | 源项目能力 | 实现说明与注意事项 |
| --- | --- | --- |
| URL 解析 | `{{}}` 模板、`<js>`、`@js:`、分页选择器、URL option JSON | 已统一到 `LegadoUrlParser`。遇到新 option 时补测试 |
| 响应处理 | `bodyJs` | 支持二阶段执行，JS 可通过 HTTP 桥取额外数据 |
| JS HTTP | `java.ajax/get/post/ajaxAll` | JS 请求转成 Dart HTTP 请求并缓存响应 |
| 发现页 | JSON、多行 `title::url`、`pushUI/newUrl/newButton/newToggle/newSelect/newTitle/newText` | 转成 `ExploreUrlItem` 条目。表单型动态 UI 仍需补渲染器 |
| WebView | `webView: true` | 加载页面 HTML、`webViewDelayTime`、等安全验证与脚本后 DOM 稳定。失败会回退普通请求（`1.0.14+110`） |
| WebView 脚本 | `webJs` | 加载后执行；返回字符串或 Promise 结果作为响应内容，只改 DOM 时等稳定后重读 HTML |
| WebView 资源嗅探 | `sourceRegex` + 动态资源 | 静态响应匹配 + DOM/`srcset`/脚本样式文本/performance 提示/劫持 `fetch` 与 `XHR`（`web_view_loader.dart:959-1024`）。**缺 `WebResourceRequested` 原生拦截，见审计「真缺口」** |
| 登录 | `loginUrl/loginUi/loginCheckJs` | WebView 登录存 Cookie、`loginUi` 表单、`source.login()`、多轮 JS 请求、`loginHeader` 回写。`loginCheckJs` 判定走 `SourceLoginCheckEvaluator`，已接四条请求路径加登录页 |
| Cookie | CookieJar、`java.getCookie/putCookie` | 走 `SourceCookieStore`，经 `CookieDao` 持久化。**新增 Cookie 写入路径必须统一走它** |
| 变量 | `getVariable/putVariable/getVariables` | 走 `SourceVariableStore`，经 `BookSourceDao` 持久化。**新规则入口需调 `setSource`** 才会自动加载和保存 |
| Args | `getArgs/saveArgs` | 走 `SourceArgsStore`，经 `CacheDao` 持久化。同样需要 `setSource` |
| infoMap | 动态发现页 `infoMap.get/put/save` | 走 `SourceInfoMapStore`，经 `CacheDao` 持久化。需继续走 `ExploreUrlItem` |
| 规则变量 | `@put/@get`、`{{...}}` 动态补齐 | `analyze_rule.dart:479-508`。**新规则入口需统一走 `AnalyzeRule`** |
| 单源代理 | `header` 内 `proxy` | Dio 全链路已应用。**WebView2 的代理是环境级的，不支持按源切换**——这是平台限制不是缺口，详见审计 |
| 导入协议 | `yuedu://booksource/importonline`、`legado://booksource/importonline` | `SourceImportLinkResolver`。确保 WebView 导航委托统一拦截 |

四个 store 都在 `lib/utils/` 下（`source_cookie_store.dart`、`source_variable_store.dart`、`source_args_store.dart`、`source_info_map_store.dart`），不在 `lib/model/`。

## 扫描器

`SourceCompatibilityScanner` 静态扫描单个 `BookSource` 的规则字段，输出用到的兼容能力、所属模块、支持状态、命中字段位置和修复建议。

**它的状态值也冻在 2026-07-11，不要用它判断开发进度**，原因和已知偏差见审计文档「关于 `SourceCompatibilityScanner` 的状态值」一节。它是给用户扫单个书源的运行时功能，状态偏保守只会多提示。

后续可以把扫描器接到书源列表或书源编辑页，批量找出高风险书源。

## 待办

按审计的复核结果，兼容性侧只剩三件事，按可动手程度排：

1. **未知 `java.*` API**：通过扫描器按真实书源频率逐个补桥接。长尾，遇到就补。
2. **扫描器 34 项状态值对齐代码**：独立一件活，需同步改 `test/model/source_compatibility/source_compatibility_scanner_test.dart` 的逐项断言。
3. **`WebResourceRequested` 原生拦截**：真缺口，但目前无具体书源反馈。建议等真实报错再动，届时有明确验收标准。
