# 书源兼容性审计快照 2026-07-08

本次审计目标是减少“加一个书源发现一个问题”的被动修补，把源项目 `D:\BigModel\legado-beta` 的书源能力拆成可检查项，并标出 Windows 版当前还需要修补的高风险缺口。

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

## 建议修补顺序

1. 先补 JSoup `ElementsSingle` 语义，并把源项目注释里列出的索引规则全部变成探针测试。
2. 再补 `TocRule.preUpdateJs/isVolume/formatJs`，这会直接减少目录未就绪、目录为空、卷标题错读的问题。
3. 然后补登录态生命周期和 WebView 资源嗅探，解决登录成功但请求仍异常、动态页面获取不完整的问题。
4. 最后补 `imageDecode/payAction/getArgs/saveArgs` 这类低频但会卡死特定书源的能力。

