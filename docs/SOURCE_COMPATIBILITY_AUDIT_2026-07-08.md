# 书源兼容性审计快照 2026-07-08

本次审计目标是减少“加一个书源发现一个问题”的被动修补，把源项目 `D:\BigModel\legado-beta` 的书源能力拆成可检查项，并标出 Windows 版当前还需要修补的高风险缺口。

参考资料：

- 书源规则说明：https://www.yckceo.com/yuedu/tools/index/id/shuyuan.html
- 订阅源规则说明：https://www.yckceo.com/yuedu/tools/index/id/rss.html

## 高优先级修补项

| 优先级 | 模块 | 缺口 | 影响 | 源项目参考 |
| --- | --- | --- | --- | --- |
| P0 | JSoup 规则 | `tag.div!0`、`tag.div:0:3`、`tag.div[0,2,-1]`、根级 `[0]` 等索引语法未完整对齐 | 发现页、详情页、目录页拿到 HTML 但列表匹配为 0 | `AnalyzeByJSoup.kt` 的 `ElementsSingle.findIndexSet/getElementsSingle` |
| P0 | 目录规则 | `ruleToc.preUpdateJs` 未执行 | 部分书源目录 URL 或变量需要刷新后才能请求 | `WebBook.kt` 执行 `preUpdateJs` 后再更新目录 |
| P0 | 目录规则 | `ruleToc.isVolume` 未接入 | 卷标题会被当成普通章节，阅读、预加载、跳章可能异常 | `BookChapterList.kt` 的 `isVolumeRule` |
| P1 | 目录规则 | `ruleToc.formatJs` 未接入 | 章节标题无法按源规则二次格式化 | `BookChapterList.kt` 的 `formatJs` |
| P1 | 登录状态 | `loginCheckJs` 只部分接入请求生命周期 | 登录成功后，搜索/发现/详情/目录/正文可能仍解析到登录页或验证页 | 源项目请求后会结合 `loginCheckJs` 判断登录态 |
| P1 | WebView | `webView/webJs` 生命周期不完整，缺少等待条件、DOM 变化、资源嗅探闭环 | 动态渲染、防护页、视频/漫画资源页容易获取到半成品 HTML | `AnalyzeUrl`、WebView 相关加载链路 |
| P1 | 正文资源 | `ContentRule.sourceRegex` 字段存在但资源嗅探未完整实现 | 视频、漫画或动态资源地址可能抓不到 | `WebBook.getContent` 传入 `sourceRegex` |
| P1 | 正文图片 | `ContentRule.imageDecode` 未建模 | 加密图片 bytes 无法二次解码 | `ContentRule.kt` 的 `imageDecode` |
| P2 | 正文付费 | `ContentRule.payAction` 未运行 | 付费/订阅章节无法触发购买或解锁动作 | `ReadBookActivity.payAction` |
| P2 | JS bridge | `getArgs/saveArgs` 未实现 | 交互式发现页、复杂登录页的源级参数不能持久化 | 源项目 `JsExtensions` |
| P2 | 源变量 | `putVariable/getVariable` 已桥接但持久化仍需补齐 | token、配置、临时状态重启后可能丢失 | `BaseSource.setVariable/getVariable` |
| P2 | 请求头 | `header` 中的 JS、模板和 `proxy` 未完整处理 | 动态 UA、动态 Cookie、单源代理配置可能无效 | 书源规则说明的 header/JS 规则 |
| P2 | 规则变量 | 内联 `@put/@get` 与源项目 `splitPutRule/makeUpRule` 语义未完全一致 | 详情、目录、正文规则之间传递变量可能失败 | `AnalyzeRule.kt` 的 `splitPutRule/makeUpRule` |

## 订阅源/RSS 额外缺口

订阅源规则说明页显示，RSS/订阅源也有 `sourceUrl/sourceName/sourceIcon/sourceGroup/header/sortUrl/loginUrl/loginUi/injectJs/jsUrlInterceptor/style` 等字段，并通过 `ruleArticles/ruleTitle/ruleDescription/ruleContent/ruleLink/ruleImage/rulePubDate/ruleNextArticles` 提取文章。

本项目目前能导入不少字段，也有普通 RSS/Atom 解析和基础 HTML/JSON 自动解析；但自定义规则解析链路还不完整：

| 优先级 | 模块 | 缺口 | 影响 |
| --- | --- | --- | --- |
| P0 | 订阅源规则解析 | `_parseWithRules` 主要按正则 `RegExp` 处理 `articleListRule`，没有接 `AnalyzeRule` | 使用 JSoup/JSONPath/XPath/JS 的订阅源规则会解析失败 |
| P1 | 订阅源分页 | `articleNextPageRule/ruleNextArticles` 没形成完整翻页抓取循环 | 分页资讯源只能取第一页或取不到 |
| P1 | 订阅源 WebView | `injectJs` 已在页面加载完成后执行，链接和 `window.open` 可通过 `jsUrlInterceptor` 拦截；原生重定向与带请求体的表单提交仍受 Windows WebView 插件导航 API 限制 | 需要完整导航回调的动态资讯源仍需实源验证 |
| P1 | 订阅源登录/Cookie | HTTP 刷新与分页已复用动态 header、代理和共享 Cookie，WebView 登录完成后会回写 Cookie；`loginUi` 表单自动登录与完整登录态检查尚未单独实现 | 复杂登录源仍需手动完成 WebView 登录并实源验证 |
| P2 | 订阅源样式/内容过滤 | 文章详情已通过本地 HTML WebView 应用 `style`，并按黑名单优先、白名单兜底过滤正文资源 URL；`articleStyle` 的紧凑、大图资讯流和双列网格均已接入 | 富文本正文、资源过滤与列表布局可用，仍需真实订阅源验证 |

## 已确认较稳的能力

- URL 模板、分页变量、URL option JSON、`bodyJs`、基础 `@js/<js>` 已有实现。
- Cookie 已能通过 `enabledCookieJar` 注入到主要请求链路，但还需要继续用真实登录书源验证全链路复用。
- JS HTTP bridge 已覆盖 `java.ajax/get/post/ajaxAll`。
- `.chapter-list.1`、`.bd.2`、`ul.list.0` 这种旧式点号索引已修复并有测试。
- `replaceRegex`、正文多页 `nextContentUrl` 已有基础实现。

## 新增扫描器覆盖

`SourceCompatibilityScanner` 现在会额外识别以下规则语法风险：

- `jsoup_legacy_dot_index`: 已支持的旧式点号索引。
- `jsoup_legacy_exclude_index`: 未支持的 `!0` 排除索引。
- `jsoup_legacy_colon_index`: 未支持的 `:0:3` 旧式范围索引。
- `jsoup_bracket_multi_index`: 部分支持的 `[0,2,-1]` 多索引。
- `jsoup_root_index_selector`: 部分支持的根级 `[0]`。
- `content_image_decode`: 未支持的 `imageDecode`。
- `header_js_rule`: 部分支持的动态 header。
- `header_proxy_option`: 未支持的单源代理配置。
- `rule_put_get`: 部分支持的 `@put/@get` 变量规则。

## 建议修补顺序

1. 先补 JSoup `ElementsSingle` 语义，并把源项目注释里列出的索引规则全部变成探针测试。
2. 再补 `TocRule.preUpdateJs/isVolume/formatJs`，这会直接减少目录未就绪、目录为空、卷标题错读的问题。
3. 然后补订阅源 `_parseWithRules`，让 RSS 自定义规则也走 `AnalyzeRule`，避免订阅源成为下一批集中爆点。
4. 继续补登录态生命周期和 WebView 资源嗅探，解决登录成功但请求仍异常、动态页面获取不完整的问题。
5. 最后补 `imageDecode/payAction/getArgs/saveArgs/header proxy` 这类低频但会卡死特定书源的能力。
