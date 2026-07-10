# 书源兼容能力矩阵

本文档把源项目的书源能力拆成可检查模块，并记录 Windows 版当前状态。后续修复按“高风险、高频、可验证”优先级推进。

## 当前状态

| 模块 | 源项目能力 | 当前状态 | 说明 | 下一步 |
| --- | --- | --- | --- | --- |
| URL 解析 | `{{}}` 模板、`<js>`、`@js:`、分页选择器、URL option JSON | 已支持 | 已统一到 `LegadoUrlParser`，搜索、发现、正文逐步接入 | 遇到新 option 时补测试 |
| 响应处理 | `bodyJs` | 已支持 | 支持二阶段执行，JS 可通过 HTTP 桥取额外数据 | 用真实失败书源补回归测试 |
| JS HTTP | `java.ajax/get/post/ajaxAll` | 已支持 | JS 请求会转成 Dart HTTP 请求并缓存响应 | 扩展 uncommon ajax 参数 |
| 发现页 | JSON、多行 `title::url`、`pushUI/newUrl/newButton/newToggle/newSelect/newTitle/newText` | 已支持 | 可生成基础发现页入口 | 表单型动态 UI 仍需进一步补齐 |
| WebView | `webView: true` | 部分支持 | 能加载页面 HTML，支持 `webViewDelayTime`，并会等待安全验证与脚本后 DOM 稳定 | 继续补失败提示过滤和完整生命周期 |
| WebView 脚本 | `webJs` | 部分支持 | WebView 加载后会执行脚本；脚本返回字符串时作为响应内容，脚本只改 DOM 时会短暂等待稳定后返回新 HTML | 补真实书源回归测试，完善长链异步脚本 |
| WebView 资源嗅探 | `sourceRegex` + WebView 动态资源 | 部分支持 | 正文 `sourceRegex` 可匹配静态响应；WebView 会追加 DOM、`srcset`、脚本/样式文本和 performance 资源提示，覆盖常见视频与漫画图片 URL | 仍需 WebView2 网络请求拦截以完全对齐源项目 `onLoadResource` |
| 登录 | `loginUrl/loginUi/loginCheckJs` | 部分支持 | 登录 WebView 可保存 Cookie 并执行 `loginCheckJs`；`loginUi` 可显示 text/password/button，保存表单输入，并通过 `source.login()`/`source.putLoginHeader()` 完成多轮 JS 请求闭环 | 继续补复杂验证码、状态确认和 WebView 登录生命周期 |
| Cookie | CookieJar、`java.getCookie/putCookie` | 已支持 | 已接入 `SourceCookieStore`，HTTP/WebView/JS 写入可通过 `CookieDao` 持久化，主请求链路自动复用 | 新增 Cookie 写入路径需统一走 `SourceCookieStore` |
| 变量 | `getVariable/putVariable/getVariables` | 已支持 | 已接入 `SourceVariableStore`，规则执行间按书源共享，并可通过 `BookSourceDao` 持久化 | 新增规则入口需调用 `setSource` 以自动加载和保存变量 |
| Args | `getArgs/saveArgs` | 已支持 | 已接入 `SourceArgsStore`，规则执行间按书源共享，并可通过 `CacheDao` 持久化 | 新增规则入口需调用 `setSource` 以自动加载和保存 args |
| infoMap | 动态发现页 `infoMap.get/put/save` | 已支持 | 已接入 `SourceInfoMapStore`，动态发现脚本可按书源共享并通过 `CacheDao` 持久化 | 新增动态发现入口需继续走 `ExploreUrlItem` |
| 规则变量 | `@put/@get`、`{{...}}` 动态补齐 | 已支持 | `@put:{...}` 可嵌入普通规则并在执行前保存变量，`@get:{key}` 和 `{{...}}` 会在选择器、正则、JS 执行前补齐 | 新增规则入口需继续统一走 `AnalyzeRule` |
| 导入协议 | `yuedu://booksource/importonline`、`legado://booksource/importonline` | 已支持 | 已有 `SourceImportLinkResolver` | 确保 WebView 导航委托统一拦截 |

## 扫描器

新增 `SourceCompatibilityScanner`，用于静态扫描单个 `BookSource` 的规则字段，输出：

- 使用到的兼容能力。
- 所属模块。
- 支持状态：`supported`、`partial`、`unsupported`、`unknown`。
- 命中的字段位置。
- 修复建议。

后续可以把扫描器接到书源列表或书源编辑页，批量找出高风险书源。

## 修复顺序建议

1. `webJs` 长链异步脚本和失败提示过滤：影响复杂动态渲染站点。
2. `loginUi` 复杂验证码/状态确认：影响需要人工验证或二次确认的登录源。
3. 未知 `java.*` API：通过扫描器按真实书源频率逐个补桥接。
