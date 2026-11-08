# EPUB 第一阶段：成熟项目源码补充研究（2026-11-08）

本轮以现有引擎为前提，研究结论支持先做“单次查询复用已生成 EPUB 缓存”，不支持直接搬入 WebView、持久全文索引或 crengine。以下对照的是本项目 `8d58f3fe / 1.0.88+184`；实施后的数据由主报告单独给出。本子任务只读代码，未运行外部阅读器、未测外部产品性能、GUI 为 0。

## 来源与当前维护状态

2026-11-08 通过官方 GitHub REST API 实际返回确认：Thorium 稳定版为 `v3.5.1`（2026-09-02 发布），默认分支最近提交 `b00cee5e73381bc9ff4390ebabfa9da7f87de581`（2026-11-04）；KOReader 稳定版为 `v2026.07.1`（2026-08-01），默认分支最近提交 `9040116701c888889bd35233b23b83283be66745`（2026-11-07）。两者仍活跃。API URL、返回摘要与哈希在 `reference-sources.json` 的 `official_live_checks`；本轮 web.run 返回空内容，最初系统代理连接失败，后用 Python 直连官方 HTTPS 只读接口成功，未把空响应作为证据。

为保持可复核性，实际读取本地既有完整快照：Thorium `137e8901196bc47173580856105fe78b40473570`（v3.5.1，实际 vendored Readium），KOReader `b81b1576590b13445f6611d2e5a462455b97d917`（2026-11-06）；沿既有 gitlink 使用 base `1c9682506757d5fd30cfa01c5698929dcc35340f` → crengine `f335f7a97e240f505bb8a0dfb721fcb7912a7824`。**KOReader 研究对象是开发快照，不等于稳定版 2026.07.1；没有声称增强搜索已在该稳定版发布。** 本轮 20 份源码/许可文件的 SHA256、行数与实际符号行号已重新读取记录。

## 1. 加载、解压、首次可用

Thorium T1 `EpubParsePromise` 经 `zipLoadPromise` 建包容器，读取 container→OPF→spine/resources→TOC。T2 缓存 Publication；T3 资源协议按资源路径取得 ZIP entry stream，支持 range 分支，HTML、图像、字体沿资源请求路径读取。阅读阶段保留原 XHTML，不先转整本纯文本。

KOReader K1 `loadDocument` 用 `_loaded` 防重复加载；K7 `ImportEpubDocument` 打开归档并读必要包信息，先尝试 `openFromCache` 恢复已建 DOM，metadata-only 特意不读整份 DOM 缓存。无缓存时仍解析整书 DOM，并非一律懒加载；成熟引擎也有冷开成本，不能由架构推断更快。

本项目 `EpubParser.inspect/_openPackage`（37/191）已把元数据检查与正文生成分开，但两者仍 `readAsBytes` 读取整 ZIP；`parse`（103）提取全部图片、构造全部章节并写一份标记正文缓存。`ReadPage` 的 compute 路径能把初始解析移出主 isolate，已有磁盘格式缓存和同 isolate `_cacheBuilds` 合并；不是每次翻页都解压。`LocalBookReaderService._readEpubChapter`（175–216）在有效缓存情况下仍每章校验资源目录并 `readAsString` 整本，再 substring。

可借鉴：优先减去同一次批量操作重复校验/读取整本；无需立即改 ZIP 容器、目录结构或坐标。可观测指标是每次查询全文读次数、逻辑字节、查询时延及 RSS。按章磁盘缓存或资源按需解析会触及 UTF-16 章节区间、TOC 锚点、缓存迁移和私密库归属，范围更大，当前不推荐直接实施。

## 2. 长章节、解析与分页

Thorium T7 对同一 reflowable spine 文档保留 webview，发 `R2_EVENT_SCROLLTO`，不重载文档；普通翻页走 `navPreviousOrNext`→`R2_EVENT_PAGE_TURN`→webview 列/滚动位移。跨 spine 才换资源。浏览器内部 DOM、排版与字体缓存不等价于 Flutter 页对象，无法据此承诺本项目性能。

KOReader K6 部分重排可以仅排当前 EPUB fragment，再用后台进程生成完整布局缓存并重新载入；源码明确承认过渡期间目录、页数、统计等可降级。后台工作带状态机、共享内存、进程退出/取消和缓存校验，不是简单加 async。Windows Dart isolate 与 Unix fork 不同，且本轮不能降低位置正确性，故不搬用该状态机。

本项目 `PageProvider.paginate`（chapter_provider.dart:340/387/612）按章缓存 `TextPage`，普通同章翻页已有页列表复用；`_styleAt` 二分定位样式、普通汉字宽度捷径、非汉字宽度缓存已存在。初次章节分页仍同步创建全章 TextPage/TextLine/TextChar；长章是否出现真实帧阻塞必须由主测试量化，不能仅看到循环便认定。`_charWidthCache` 是静态无上限表，分页 `_cache` 也无数量预算；这给出了有界缓存的后续方向，尚不能独立证明实书常用设置下泄漏。

更小方案是先给预览页缓存加按章/字数预算和明确定义的配置失效，再考虑增量分页；后者会联动目录、书签、搜索、选择、TTS 和滚动边界，收益证据不足时不做。

## 3. 搜索、快照与位置映射

Thorium T4 的 `ICacheDocument` 同时保留原 XML 和 DOM，以 href 命中并刷新 60 秒存活计数；计时任务清理到期条目。`getResourceCacheAll` 遍历 spine 取文档。T5 搜索 request 采用 takeLatest，取消会取消搜索/焦点/结果监听；T6 每次仍从 `doc.body.textContent` 得到章节文本并跑正则，使用一个单向 NodeIterator，把命中起止 offset 还原成 DOM Range，再由 `convertRange` 得到 CSS selector 与节点 offset。搜索高亮及跳转共用这一 range。

因此 Thorium **不是“不再扫描的持久全文索引”**，DOM 缓存也有 XML+DOM 的额外内存成本；缓存范围、定位一致性和生命周期比“所有文本永远缓存”更值得借鉴。T2 的 Publication cache 还留有 TODO LRU，不能把成熟项目笼统描述为所有缓存均有界。

KOReader K3 缓存上一次查询结果，key 含查询、大小写、整词、搜索 flags 和 regex；新查询可取消子进程运行。K4 从已有 DOM 查询，返回 start/end XPointer、匹配文本及前后文，之后清掉临时选择。固定 crengine 开发快照 K5 的增强搜索逐 rendered block 构造临时 buffer，保存每字符来源 node+offset，跨文本节点命中仍映射为同一 DOM range，不拼整本巨型搜索文本。其默认 find-all 有 5000 上限，这属于该产品策略，本项目不得为了优化照搬而减少结果。

本项目 `ReadPage._searchAllChaptersIncremental`（4582）每五章交付一批、逐章检查取消，沿原 `_prepareChapterContent` 和 `page.displayTextForSearch` 产生可见文本，再交 `TextSearchService`；`_jumpToSearchHit` 使用同样的显示 offset 体系。真正已知冗余在读入层：每章均执行 `_readEpubChapter` 的整本读取；不是缺通用搜索引擎。当前每查询也重复正文清洗和可见文本转换，但其耗时/内存占比须与读入分开测。

建议先只让一次 EPUB 查询读取、验证一次已有缓存，并按原章节 UTF-16 区间取段，保留全部原清洗、匹配、结果字段、顺序、批次与取消行为。快照随查询结束/取消失去引用，避免跨书籍/配置的永久索引失效难题。若后续实测转换才是主要成本，再讨论按“书籍身份+内容代次+替换规则”键控的会话可见文本快照；先持有整本原文、各章副本、各章可见文本和位置数组会显著增加内存，当前没有必要。

需验证：全部字段逐项相同、跨行跨页高亮、同章/跨章跳转、连续更换关键词、取消后不回写、关闭阅读释放引用、异常缓存回退，以及一次查询读量。成熟项目只能支持设计方向，不能替代本项目四书实测，也不能把历史 74.3% 合成结果写成用户收益。

## 4. 图片、字体与资源释放

Thorium 按 XHTML 资源 URL 请求 ZIP entry，字体也通过该协议；浏览器负责解码/渲染，不能据此断言具体峰值。T2 `streamerUncachePublication` 调 `freeDestroy` 再删缓存；入口缓存尚无 LRU，关闭链和资源所有者仍是必要条件。

KOReader K10 在尺寸变化时 free 旧 Blitbuffer，平时复用窗口尺寸 buffer。K2 包装器区分会改变布局的 setter、只损坏绘制缓存的 selection 和按 page/pos 缓存的 getter；setter 触发清理，page/pos 子缓存仅 10 个 LRU 槽。K1 的磁盘缓存默认 64MiB、到限淘汰旧项，内存缓存增长预算可配；这里不建议直接采用其数字。

字体在 K8/K9 按 document 与 fragment 登记，文件重复登记可复用，缺资源失败返回 false；文档析构先释放 formatted-block/font 引用，再 `UnregisterDocumentFonts`。这解决同名 family 跨文档污染及引用拖住字体的问题，不等价于全局 FontLoader 能自动卸载。

本项目 `_loadEpubInlineImages`（read_page.dart:4008）按 path 去重，切章移除不再需要的图，generation/mounted 避免部分迟到结果保留，codec finally dispose，离开阅读时 image dispose；`_decodeEpubImage` 已限制宽度到 1600，但没有总像素/高度预算，长图和整章多图仍有峰值风险。预览 retainExisting 会扩展保留集合，必须用真正连续图章测量再决定预算。字体仍使用阅读器全局字体，没有完整 EPUB @font-face 生命周期；四书缺少可用内嵌字体，证据不足以优先实施。

## 5. 取舍矩阵

| 可借鉴机制 | 本项目已有/缺失 | 预期可观测改善 | 影响与最小办法 | 本轮建议 |
|---|---|---|---|---|
| 查询内资源复用 | 已有磁盘缓存；缺批量读取复用 | 全文读次数、逻辑字节、逐书查询中位/P95 | 只动 EPUB 查询入口/读取 helper，原语义保持 | 优先单项实施与对照 |
| 查询定位与显示同源 | 已有可见文本与 offset 路径 | 正确性，不能直接宣称加速 | 保留原 helper；全面比命中字段/高亮 | 必须保持 |
| 预览页有界缓存 | 已有缓存，无预算 | 连续浏览稳态 RSS/保留字符数 | 先简单章数或总字符预算；校验配置失效 | 待实测并另项实施 |
| 图片尺寸/生命周期 | 去重、1600 宽、dispose 已有；无总像素预算 | 长图/连续图峰值 | 目标尺寸与保留图片预算；验证画质 | 记录，不能顺手压质 |
| 惰性章节/资源读取 | 首次全书缓存；按章仍读整本 | 冷开/读章耗时与峰值 | 章节缓存格式变化、坐标和迁移风险大 | 当前不搬架构 |
| 部分重排+后台补全 | 现为整章分页 | 设置变更和长章首屏 | Unix fork/降级状态不可直接移植 | 不实施 |
| 持久全文索引 | 没有；外部选例也非普遍采用 | 仅大量重复查询可能收益 | 失效/内存/替换规则复杂，简单单查询快照先行 | 不实施 |
| EPUB 内嵌字体 | 全局字体渲染，缺完整加载 | 质量；性能收益未证 | 新资源身份、字体完成再分页、缓存失效 | 证据不足 |

许可证：Thorium 与其本轮读取的 vendored Readium 文件使用 BSD 类声明，Thorium 根 LICENSE 为 BSD-3-Clause；KOReader 与 base 根 COPYING 为 AGPLv3；crengine README.TXT 声明非 thirdparty 源码 GPLv2。逐文件存在不同历史声明，不能把项目许可证标签当成任意文件可直接移植授权。本轮只研究设计，没有复制外部实现、引入依赖或更换引擎。

## 精确源码入口

- T1：[EpubParsePromise](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-shared-js/parser/epub.ts#L146)
- T2：[streamerLoadOrGetCachedPublication / uncache](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/main/streamer/streamerNoHttp.ts#L2093)
- T3：[按需 ZIP entry stream](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/main/streamer/streamerNoHttp.ts#L1416)
- T4：[resourceCache](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/common/redux/sagas/resourceCache.ts#L27)
- T5：[searchRequest / searchEnable](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/renderer/reader/redux/sagas/search.ts#L87)
- T6：[searchDocDomSeek](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/renderer/reader/redux/sagas/search/searchWithDomSeek.ts#L17)
- T7：[loadLink 同文档复用](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-navigator-js/electron/renderer/location.ts#L1274)
- K1：[cacheInit / loadDocument / close](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/credocument.lua#L80)
- K2：[setupCallCache](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/credocument.lua#L1663)
- K3：[findAllText](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/apps/reader/modules/readersearch.lua#L749)
- K4：[findAllText C++ binding](https://github.com/koreader/koreader-base/blob/1c9682506757d5fd30cfa01c5698929dcc35340f/cre.cpp#L4116)
- K5：[block buffer 与 origin 映射](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvtinydom.cpp#L13579)
- K6：[partial rendering 限制与后台补全](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/apps/reader/modules/readerrolling.lua#L478)
- K7：[ImportEpubDocument](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/epubfmt.cpp#L1044)
- K8：[registerEmbeddedFonts](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvtinydom.cpp#L22425)
- K9：[RegisterDocumentFont](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvfntman.cpp#L8127)
- K10：[drawCurrentView](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/credocument.lua#L810)
- K11：[Document.close](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/document.lua#L104)

更多符号行号、哈希和固定 commit URL 见同目录 `reference-sources.json`。代码审查结论不等同实测：本研究没有给出未经运行的外部速度、内存或产品体验数字。
