# 书源兼容能力矩阵

本文档把源项目的书源能力拆成可检查模块，并记录 Windows 版当前状态。后续修复按“高风险、高频、可验证”优先级推进。

## 当前状态

| 模块 | 源项目能力 | 当前状态 | 说明 | 下一步 |
| --- | --- | --- | --- | --- |
| URL 解析 | `{{}}` 模板、`<js>`、`@js:`、分页选择器、URL option JSON | 已支持 | 已统一到 `LegadoUrlParser`，搜索、发现、正文逐步接入 | 遇到新 option 时补测试 |
| 响应处理 | `bodyJs` | 已支持 | 支持二阶段执行，JS 可通过 HTTP 桥取额外数据 | 用真实失败书源补回归测试 |
| JS HTTP | `java.ajax/get/post/ajaxAll` | 已支持 | JS 请求会转成 Dart HTTP 请求并缓存响应 | 扩展 uncommon ajax 参数 |
| 发现页 | JSON、多行 `title::url`、`pushUI/newUrl/newButton/newToggle/newSelect/newTitle/newText` | 已支持 | 可生成基础发现页入口 | 表单型动态 UI 仍需进一步补齐 |
| WebView | `webView: true` | 部分支持 | 能加载页面 HTML，但生命周期和脚本执行不完整 | 完善 `webJs`、等待条件、失败提示过滤 |
| WebView 脚本 | `webJs` | 部分支持 | WebView 加载后会执行脚本，脚本返回字符串时作为响应内容 | 补真实书源回归测试，完善等待条件和 DOM 变更型脚本 |
| 登录 | `loginUrl/loginUi/loginCheckJs` | 部分支持 | 登录 WebView 可保存 Cookie 并执行 `loginCheckJs`；`loginUi` 可显示 text/password/button 并保存表单输入 | 下一步补表单登录 JS 的网络请求闭环和 loginHeader 写入 |
| Cookie | CookieJar、`java.getCookie/putCookie` | 部分支持 | 有数据库与内存 Cookie 存储，JS API 已桥接到内存 Cookie Store | 验证登录、搜索、发现、目录、正文请求都复用 Cookie，必要时持久化 JS 写入 |
| 变量 | `getVariable/putVariable/getVariables` | 部分支持 | JS helper 已桥接，部分搜索/发现/详情/目录/正文路径可收集回写变量 | 补齐所有运行路径的自动持久化 |
| Args | `getArgs/saveArgs` | 已支持 | 已接入 `SourceArgsStore`，规则执行间按书源共享，并可通过 `CacheDao` 持久化 | 新增规则入口需调用 `setSource` 以自动加载和保存 args |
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

1. Cookie 自动注入和 JS Cookie API：影响登录后仍反复验证、搜索/目录/正文请求未带 Cookie。
2. `loginUi` 登录 JS 闭环：影响账号密码/Token 类书源真正提交登录。
3. `webJs` 等待条件和 DOM 变更型脚本：影响复杂动态渲染站点。
4. `getVariable/putVariable`：影响需要源变量保存 token、配置或临时状态的书源。
5. 未知 `java.*` API：通过扫描器按真实书源频率逐个补桥接。
