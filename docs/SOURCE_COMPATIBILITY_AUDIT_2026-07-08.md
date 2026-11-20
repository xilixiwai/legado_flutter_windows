# 书源兼容性审计快照 2026-07-08（已于 2026-08-29 全面复核）

> **读这份文档前必看。**
>
> 这份文档 2026-07-08 写成时是一份**待办清单**，列了 13 项相对上游的缺口。2026-08-29复核认为这13项里11项主体已实现、1项是平台硬限制、1项未实现；**这仅是旧清单范围内的结论，不是整个规则引擎只剩一个缺口**。2026-11-20已用失败回归确认更多语义/请求消费差异并修复一批，当前覆盖与边界见 `source_compatibility_matrix.md`。
>
> 原始清单已移到文末「原始清单（存档）」，**不要再照它排活**。下面「复核结果」为历史快照，不替代新版语义回归与真实入口验证。
>
> **踩过的坑，别再踩一次**：1.0.56+152 的 CHANGELOG 里写过一句"抽查确认（卷标题识别、目录预处理 JS、章节标题格式化 JS、加密图片解码）目前确实都还没做"，**这句是错的**——那四项 2026-07-09 就实现了。错因是抽查只 grep 到实体字段和数据库列（`toc_rule.dart`、`content_rule.dart`、`app_database.g.dart`），没往消费方 `book_chapter_list.dart` / `book_content.dart` 里看。**判断一个规则字段有没有接线，必须找到消费点，不是找到声明点。**

## 复核结果（2026-08-29，逐条对代码验证）

### 已实现（11 项，原清单里的缺口）

| 原优先级 | 能力 | 消费点（验证依据） |
| --- | --- | --- |
| P0 | JSoup 索引语法 `!0` / `:0:3` / `[0,2,-1]` / 根级 `[0]` | `analyzer/analyze_by_jsoup.dart:394,515-556,637-652,733-742`；测试 `test/analyzer/analyze_by_jsoup_test.dart` |
| P0 | `ruleToc.preUpdateJs` | `model/book_chapter_list.dart:707-729`，带 book/source 上下文执行并回收变量 |
| P0 | `ruleToc.isVolume` | `book_chapter_list.dart:630` 提取 → `:640` 判真值 → `:664` 落库；`chapter_preloader.dart:231` 跳过卷标题 |
| P1 | `ruleToc.formatJs` | `book_chapter_list.dart:739-766`，逐章格式化，失败保留原标题 |
| P1 | `loginCheckJs` 请求生命周期 | `utils/source_login_check_evaluator.dart`，接在目录 `book_chapter_list.dart:235`、正文 `book_content.dart:1021`、详情 `book_info.dart:71`、`web_book.dart:1298`、登录页 `book_source_login_page.dart:700` |
| P1 | `ContentRule.sourceRegex` | `book_content.dart:596-601`；WebView 侧补 DOM/srcset/performance/fetch-XHR 嗅探 `loader/web_view_loader.dart:959-1024` |
| P1 | `ContentRule.imageDecode` | `book_content.dart:234-243` 解码字节；`ui/reader/manga_reader_page.dart:1587` 消费。封面走同一条 `coverDecodeJs` 路径 |
| P2 | `ContentRule.payAction` | `book_content.dart:170-204` 执行；`ui/reader/read_page.dart:1248` 判定入口 |
| P2 | `getArgs/saveArgs` | `utils/source_args_store.dart`，按书源隔离，经 `CacheDao` 持久化 |
| P2 | `putVariable/getVariable` 持久化 | `utils/source_variable_store.dart`，经 `BookSourceDao` 持久化 |
| P2 | 内联 `@put/@get` | `analyzer/analyze_rule.dart:479-508` |

订阅源侧原列的 P0/P1 同样已补：`_parseWithRules` 现在 **AnalyzeRule 优先、正则兜底**（`model/subscription/subscription_parser.dart:305`），分页已成链（`_parseNextPageUrl`，`:370-385`，支持 `PAGE` 字面量和规则求值）。

### 平台硬限制（1 项，不要当缺口修）

**单源代理 `header` 内的 `proxy`。** Dio 全链路已应用（`utils/source_request_headers.dart:58-80` 把 proxy 从 header 里摘出来单独处理）。但 WebView2 的代理**只能在环境创建时指定**，不支持按源切换，除非为每个源起独立 WebView 环境。现状规避办法：依赖代理的源先打开，早于任何其他 WebView。

### 真缺口（1 项）

**WebView2 原生请求拦截 `WebResourceRequested` 未实现。** 全仓验证：`lib/`、`native/`、`windows/` 零命中，唯一提及是扫描器的建议文本（`source_compatibility_scanner.dart:459`）。

当前资源嗅探全靠页面侧插桩——DOM 属性、`srcset`、`performance.getEntriesByType('resource')`、劫持 `window.fetch` 与 `XMLHttpRequest.prototype.open`（`web_view_loader.dart:959-1024`）。**页面 JS 之外发起的请求看不见。**

影响面：动态资源型书源（视频、部分漫画图床）可能抓不到地址。**目前没有具体书源反馈这个问题**，属于"有缺口但无实例"。建议等真实书源报错再修，届时能拿到明确的验收标准。

若要动手：`third_party/webview_windows` 已暴露 `url` / `loadingState` / `onLoadError` / `historyChanged` / `securityStateChanged` / `webMessage` 六条流（`lib/src/webview.dart:136-185`），但没有请求拦截，需要在 C++ 侧加 `ICoreWebView2::add_WebResourceRequested` 并新开一条通道。

## 关于 `SourceCompatibilityScanner` 的状态值（重要）

`lib/model/source_compatibility/source_compatibility_scanner.dart` 最后一次改动是 **2026-07-11**，和本文档、`source_compatibility_matrix.md` 是同一批提交的产物，之后再没跟进。**它的 34 项状态值同样冻在 7-11，不能当作当前状态的依据。**

已知偏差：它把 `login_flow`、`content_source_regex`、`content_pay_action`、`content_image_decode` 标为 `partial`，但按上表这些的主体功能都已实现。它的 `partial` 现在的实际含义是"主体已实现，缺真实书源验证或缺 WebView 生命周期对齐"，不是"没做"。

**这不影响开发进度判断**（扫描器是给用户扫单个书源的运行时功能，状态偏保守只会多提示，不会让人重做已完成的工作），所以没有随本次复核一起改。要改的话是独立一件活：34 项逐个对代码核，且 `test/model/source_compatibility/source_compatibility_scanner_test.dart` 逐项断言了状态值，改状态必须同步改测试。

## 已确认较稳的能力（原文保留，复核无异议）

- URL 模板、分页变量、URL option JSON、`bodyJs`、基础 `@js/<js>` 已有实现。
- Cookie 已能通过 `enabledCookieJar` 注入到主要请求链路。
- JS HTTP bridge 已覆盖 `java.ajax/get/post/ajaxAll`。
- `.chapter-list.1`、`.bd.2`、`ul.list.0` 这种旧式点号索引已修复并有测试。
- `replaceRegex`、正文多页 `nextContentUrl` 已有基础实现。

## 复核之后发生的兼容性修复

这些不在原清单内，是 8 月单独发现并修掉的，记在这里避免下次复核时以为是遗漏：

- `1.0.18+114`：`text.关键词@href` 一类规则匹配错祖先元素，导致 `<html>`/`<body>` 被取用而必然失败。已与上游 `getElementsContainingOwnText` 对齐。同一处顺带修掉 O(n²) 的后代文本拼接，正文页单次匹配从 700ms~1s 降下来。
- `1.0.44+140`：RSS 1.0（RDF）源刷不出文章。**这条的真实 feed 验证仍在人工验收队列里。**
- `1.0.14+110` / `1.0.16+112` / `1.0.17+113`：WebView 安全验证失败回退普通请求、内置浏览器 Cookie 冲掉登录态、浏览器错误页被当成正文。

---

## 原始清单（存档，2026-07-08 写成，勿照此排活）

保留原文用于追溯当时的判断依据。参考资料：

- 书源规则说明：https://www.yckceo.com/yuedu/tools/index/id/shuyuan.html
- 订阅源规则说明：https://www.yckceo.com/yuedu/tools/index/id/rss.html

原始高优先级修补项 13 条：JSoup `ElementsSingle` 索引语法、`ruleToc.preUpdateJs`、`ruleToc.isVolume`、`ruleToc.formatJs`、`loginCheckJs` 生命周期、`webView/webJs` 生命周期、`ContentRule.sourceRegex`、`ContentRule.imageDecode`、`ContentRule.payAction`、`getArgs/saveArgs`、`putVariable/getVariable` 持久化、`header` 内 JS 与 `proxy`、内联 `@put/@get` 语义。

原始订阅源缺口 5 条：`_parseWithRules` 未接 `AnalyzeRule`、`articleNextPageRule/ruleNextArticles` 未成翻页循环、`injectJs`/`jsUrlInterceptor` 导航限制、`loginUi` 表单自动登录、`style` 与内容过滤。

原始建议修补顺序（1 补 JSoup、2 补 TocRule 三项、3 补订阅源 `_parseWithRules`、4 补登录态与资源嗅探、5 补 `imageDecode/payAction/getArgs/saveArgs/header proxy`）**已基本执行完毕**，仅第 4 项的 WebView 资源嗅探留下 `WebResourceRequested` 这一段。
