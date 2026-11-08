# TXT、在线正文、其他实际入口及共享阅读流程只读审查

日期：2026-11-08。审查基线：`master / b63183a5`，`pubspec.yaml` 与 `app_version.dart` 均为 `1.0.89+185`。这是父任务委派的第二阶段只读子报告；不代替父任务最终实施、测量与交付报告。

只读取源码、已有测试及历史审计证据；本子任务没有运行 Flutter、性能基准或 GUI，没有修改产品、用户数据、正式 dist、BAT、版本及工作日志。输出仅本文件与相邻 `cross-format-findings.json`。初始工作区只有既有未跟踪文件，均未处理。

证据等级：**C**＝当前源码可直接确定；**H**＝`a9c796dd` 隔离探针历史实测，本次核对相关实现未改变；**R**＝仍需当前隔离运行确认触发条件/影响；**P**＝仅性能候选，尚无本轮计时。历史数据不能称作本轮重跑。

## 1. 实际支持范围及调用链

| 入口 | 当前真实调用链 | 已有机制与边界 |
|---|---|---|
| 本地 TXT | `local_book_import_service.dart:21/66/90` → Book/目录 → `read_page.dart:721` → `compute(_quickInitInIsolate):921` → 64KiB 编码采样、`quickScanFirstChapter:193`、兜底分章 → 首章预览 → `compute(_fullScanInIsolate):1129` → `TxtParser.fullScanChapters:644` → 保存目录 → `LocalBookReaderService.readChapterContent:106` | 扫描已放 isolate；按 64KiB 流式读，正常正文按章 RAF `setPosition/read`，不是每章重读整本。主流程保存识别编码；快速扫描另用默认 2000 字节检测，需补长 ASCII 前缀样本，不直接认定错误。 |
| 在线文本 | `BookInfoPage` → `ReadPage` → `BookChapterListService`/DAO → 内存预载 → 本机正文缓存 → `WebServiceReaderService.fetchContent` → 可选 `BookContentService.getContent` → `AnalyzeUrl`/Dio 或 WebView → 内容规则/下一页 → replaceRegex → CacheDao | 网络异步；规则/DOM/JS 处理没有因此自动移到 isolate。正文及原始 HTML 有不同持久化用途，不能直接删掉一份。单 nextUrl 循环有 10 页与 visited 集合。 |
| 共享文本显示 | `_prepareChapterContent:1842`（重复标题、字符清洗、替换）→ `PageProvider.paginate:382` → marker/StyledSegment → Paragraph → TextChar/TextLine/TextPage → `ReadView` / `TextPagePainter` / `_AnimationPainter` | 分页同步；当前章 `_pages` 翻页复用。样式查找已用二分，字宽及标题度量有缓存；窗口重排有 180ms 防抖。不是每次翻页整章重排。 |
| 共享搜索/位置 | `_searchAllChaptersIncremental:4582` → 逐章正文 → `_prepareChapterContent` → 仅 EPUB 做 `displayTextForSearch` → `TextSearchService` → 命中码元偏移 → 页起始偏移/绘制高亮 | 每 5 章批次及异步边界检查取消；EPUB 单次快照已于上一阶段实现。TXT 按章读取，不应照搬 EPUB 整本快照。 |
| 漫画/图片书源 | `book_info_page.dart:1046–1068` → `MangaReaderPage` → `BookContentService.getChapterImages` → image URL 列表 → `CachedNetworkImage` 或 imageDecode/Dio → `Image.memory` | 独立图片阅读器，不走文本分页。ListView/PageView builder 懒建；相邻章预载有 index 去重及 generation 检查；自定义字节缓存 24 项并有同 URL Future 去重。 |
| 视频资源 | 同一详情路由 → `VideoPlayerPage._loadCurrentChapter:198` → BookContentService → 资源 URL/网页 → WebView 原生播放 | 不走 TextPage 分页。上一/下一章及选集入口检查 `_isLoading`；dispose 取消监听、定时器并释放 controller。 |
| RSS/Atom/RDF | `RssProvider.refreshArticles:119` → `RssService.fetchFeed`/XML → Article DAO → 列表 → `rss_page.dart:504 launchUrl` | 文章在外部浏览器打开，不进入本项目 ReadPage。刷新启用源是串行循环，已有 RSS 1.0/2.0/Atom 契约测试。没有证据要求并行重构。 |

导入器白名单只有 `.txt`、`.epub`（`local_book_import_service.dart:27/49/70/101`），没有本地 MOBI/AZW/FB2/CBZ 引擎。PDF 本任务明确排除。`SourceTypeUtils` 的 audio/file 类型位并不证明实现了独立有声书或其他文件引擎；详情页实际只有视频/漫画/ReadPage 三路。TTS 是正文朗读能力，应单独测其原生生命周期，不当作新增格式。

## 2. 证据最强、适合优先独立处理的问题

### T1：TXT 兜底/无换行硬切缺少编码边界（优先级 P1，C+H）

`txt_parser.dart:1003/1008` 无标题时只按文件字节总长分块，接口根本没有文件/编码信息；`1031–1040` 直接使用等分字节边界。超大章 `1115 next ??= target` 在附近找不到换行时同样硬切。`LocalBookReaderService:128–144` 对各范围独立解码，不能补回被切断的字符。快速首屏 `read_page.dart:215–224` 的 102400 字节裁切也应使用同一边界策略。

历史探针 `build/quality-audit-20261108/evidence/probes.json`：UTF-8 10001 个“汉”分三段后仅保留 9999 个正确字符并产生 5 个替换字符；UTF-16LE 15001 字符仅 10000 个仍正确。它们是编码正确性合成夹具，不能作为真实阅读性能数据。相关 parser/service TXT 路径未发生修复。

最小修改方向：把选边界集中到编码感知辅助函数；同时覆盖无标题、超大章、预览三个入口，保证相邻范围连续无重叠、拼接后逐字符等于原文。必须处理 UTF-8、多字节 GBK/GB18030、UTF-16LE/BE 的字节及代理对边界；不能用 allowMalformed 或删字符掩盖。章节边界变化会影响既存目录/书签，隔离测试先行，不批量重扫真实书籍。

可复用：`test/local_book/chapter_fallback_consistency_test.dart`、`test/model/txt_oversize_split_test.dart`、`test/model/txt_encoding_detection_test.dart`、`test/fixtures/sample_chapters.txt`。现有 oversize 测试主要为换行丰富 UTF-8，不能证明无换行和其他编码正确。

### O1：正文全局进行中请求跨数据库合并（P1，C+H）

`book_content.dart:72/396–416` 静态 inflight 只用 bookUrl+chapterUrl。持久缓存查询本来使用调用方 DAO，但 cache miss 后第二库会接收第一请求的 Future；`_fetchContent` 捕获第一库的 source、cacheDao 和回调，最终 `780–803` 只写第一库。历史探针：两库并发只有 1 次获取，两方均得到“甲库正文”，第二库缓存为空。产品实现未改变。

最小修改：复用已成功采用的数据库身份作用域（`book_chapter_list.dart:27/33` 的 `Expando` + `cacheDao.attachedDatabase`），同库同语义继续去重，无 DAO 请求不与任何数据库共享。不需要 schema/cache key 迁移。source 规则版本、forceRefresh、更新回调语义也需明确测试，但先避免把归属修复扩展为整个网络层改造。

可复用：`test/model/chapter_cache_scope_test.dart` 的两个内存库/迟到请求模型；新增正文专属同库、跨库、两 DAO 同数据库、无 DAO、异常重试用例。`book_content_real_chain_test.dart` 已有本地 HTTP 真实规则链，但目录作用域测试不等于正文 inflight 已覆盖。

### S1：合法非 BMP 字符被共享清洗删除（P1，C+H；实施风险中）

`read_page.dart:1806–1811` 正则删除整个 D800–DFFF 范围，因此合法代理对也消失，且同时删私用区与替换字符。历史“甲𠮷😀乙”→“甲乙”。已有 `TextSanitizer.wellFormedUtf16:15` 能保留合法代理对，可复用逻辑。

不能只换正则即宣告全流程修复：`lib/ui/reader/provider/chapter_provider.dart:1012–1013` 仍按 `text[i]` 逐码元创建字符，`TextChar`/页偏移/高亮也需同一协议。修复必须保留 UTF-16 位置契约，验证代理对不会被拆成无效绘制输入，同时测跨行、跨页、选择复制、搜索与书签。历史 rawPaginatorError=null 只证明一个调用没抛异常，不证明几何和交互正确。

### S2：书签把标题当章节身份（P1，C+H；兼容风险中）

`bookmark_controller.dart:146–147` 仅比较 chapterName，`read_page.dart:3656` 将 chapterUrl 写成标题，`3687–3693` 只找第一个同名章节。历史同名两章均 matches=true。标题替换还可能造成保存显示标题与原始目录标题不同。

最小方向：新书签写稳定章节 URL/本地章节身份，匹配优先用身份；旧书签保留明确兼容回退。需要评估本地重扫迁移，不改真实书签。复用 `bookmark_controller_test.dart` 与 `bookmark_rescan_alignment_test.dart`；增加重复标题、标题替换、不同书及重扫的隔离用例。

## 3. 当前源码确定的不一致和重复工作

| ID / 优先级 | 证据、影响及最小方向 | 验证边界 |
|---|---|---|
| O2 / P2 | 搜索 `read_page:4643–4661` 跳过 `_loadWebServiceChapterContent` 并强制 `_activeSource!`，正常阅读 `1585/1868` 则先本机缓存→WebService→可选 source。绑定 WebService、目录及正文可用而 source=null 时可正常阅读，搜索却在每章参数求值时失败；有 source 时也可能不必要地直连网站。最小复用现有章节加载策略，不创建第二套搜索下载器。 | C；本轮未运行此分支。补离线缓存/source=null、服务可用、服务不可用回退与取消四组组件测试。 |
| S3 / P2 | `read_page:4710` 只有 EPUB 使用可见文本投影，PageProvider 对所有正文都执行 `parseStyledContent:395`。历史 TXT `前文 **目标** 后文` 搜索 offset=5、显示=3。应共享投影与偏移契约；先保持当前样式规则，勿顺带改变用户正文星号含义。 | C+H；TXT/在线、样式开关、跨页命中与复制必须一致。不要把旧 EPUB 搜索性能数据套到这里。 |
| S4 / P2 | 字数 `chapter_word_count_controller:222` 只剥 HTML 与空白，EPUB marker 元数据计入；历史 4 可见字计成 46。当前阅读记录的是处理后内容，预载读取原文再持久化，口径不同。 | C+H；与 S3 可见投影问题关联，但应独立确认缓存兼容与重算范围。 |
| S5 / P2 | 字数 `_loadCached:201` 与 `clear:62` 调 `getAllCaches()`，把所有正文/rawHtml 值从 SQLite 带到 Dart 后才筛本书 prefix。历史 1000 万无关字符 SELECT 中位 93.9ms；当前链路仍在。最小加精确前缀/归属查询，不能只按新 kind 丢掉 legacy wordcount 行。 | C+H；历史 SQL 数值不是本轮打开耗时。测读取行/字节数、计数相同与整个字数任务；避免 SQL LIKE 中 `%/_` 未转义误配。 |
| S6 / P3 | BookmarkProvider.add/delete 已 `_reloadCurrentView:83/96`，ReadPage 又 `loadBookmarksByBookUrl:3625/3662`。可省一次查询和通知。 | C；收益小，排在内容正确性之后。先确认当前 Provider view 已绑定本书，再删重复刷新。 |
| M1 / P3 | 视频 `_saveProgress:338–356` 先 BookshelfProvider.updateBookProgressSync，再直接 BookDao.updateBookProgress；在书架内时前者 `bookshelf_provider:312–319` 已入串行写队列。 | C；可观测重复写，但并非所有情况都写两次：未在书架时前者走临时进度。最小统一 existing queue/临时进度契约，独立于文本优化。 |

全格式搜索还会跳过 `isVolume` 与长度不足 10 的正文（`read_page:4635/4713`）；其代码行为明确，上一阶段《框架思维》和《剑来》已核对部分影响。这是已有质量规则而非本轮性能回归，不可通过删除结果“提速”。

## 4. 缓存、生命周期和待测性能候选

| 候选 | 当前证据 | 结论/最小后续 |
|---|---|---|
| TXT 无换行超长行扫描 | `_fullScanByteLines:707–740` 每块把增长 remainder 与新 64KiB 拼接并从头扫描；UTF-16 `:811` 也拼接整段 remainder。一个极长无换行段会重复复制/遍历，理论上接近二次成本。 | C+P；无本轮时间/RSS，不能称真实样本已卡顿。先找真实单长段/实书隔离文本测量，再考虑增量扫描位置与有界标题候选，避免截断正文。 |
| 预加载请求迟到回填 | `ChapterPreloader.clearCache:320` 清空并递增 generation；`_fetchAndCache:144–145` await 返回后无 generation 检查，仍回填。invalidate 同理，finally 也无请求身份。 | C+R；用 Completer 证明 clear/invalidate 后旧请求不得写回。当前每个 ReadPage 独立创建 preloader，不能仅凭 configure 不清空便声称已跨书污染。`clearBookCache` 前缀语义可疑但无调用方，不优先整理。 |
| 边界预览保留完整历史章 | `read_page:435/2044` Map 存整章正文和页对象，无容量淘汰；替换规则变化 `2961` 才清空。key `1967` 缺 fontFamily。 | C+H；历史 10/50/100 章保留等量条目，跨格式共享。上一阶段已有实书受控保留实验；必须沿用其限制，不能称永久泄漏。最小相邻章/LRU与字符预算，字体失效单独验；不重做分页引擎。 |
| 静态字宽度量缓存 | PageProvider `_charWidthCache:1416` 无上限；key 包含字体族等配置，样式二分查找已有；常见 CJK 快路径不测量。 | C+P；无真实稳态增长证据，不因无上限就立即加复杂淘汰。应先数 entry/字符集/配置变化；与边界预览 key 缺字体族区分。 |
| 漫画资源预算 | 24 项字节缓存有最近访问顺序与 Future 去重；不是 24 个 ui.Image 上限。`Image.memory:1608`、CachedNetworkImage:1497 没有目标解码尺寸；每次相邻页循环 `861–884` 可同时启动最多 40 个 precacheImage（设置范围 0–20）。URL 列表缓存无上限。 | C+P；需要真实大图/长图和系统 imageCache 指标。不能把 EPUB 334 图 856.6MiB 数据当漫画测量。候选为解码尺寸和字节预算，需保持缩放画质。 |
| 漫画/视频退出后请求 | 漫画相邻章缓存有 generation/isDisposed 门禁；imageDecode 字节请求完成存入 map 路径未检查 dispose（:1715）。视频 await 后先调用 native controller，稍后才 mounted 检查。 | C+R；暂未复现错误/长期泄漏。异步闭包可能延长状态生命至请求完成，不等于永久泄漏。用延迟 Fake 请求/原生替身单独验证。 |
| 在线多 nextUrl 数组 | `book_content:666–738` 数组分支串行全取，不走外层 pageCount/visited 的同等边界；仅排除 currentUrl。 | C+R；规则可能故意返回多项，不能贸然限数丢正文。先用合法重复 URL/循环数组与现实书源测试，评估重复请求及正确拼接。 |

已存在、无需为一致性而重做的机制：目录 `BookChapterListService` + MemoryStore 按 attachedDatabase 归属；ChapterPreloader 每实例最多 10 章、串行批次、140ms 间隔、三次失败退避、交互取消、WebView 自动预载规避；阅读页章请求 generation；ReadPage dispose 取消字数任务/预载/reflow/TTS 监听并释放资源；ProgressWriteQueue 串行保存并在退出等待 flush；公共/私密切换已有进度隔离测试。缓存持久化的 bookUrl/kind/deadline/touch 是生命周期规则，不能为少一次 I/O 顺手删掉。

## 5. 推荐执行顺序与最小验收

1. **单独完成 TXT 编码无损边界**：每种编码覆盖有/无 BOM、章标题/无标题、无换行、CRLF、尾部残留、非 BMP；比较原始全文与分章再拼接的码元序列，范围连续/完整，首屏与全扫一致。只测隔离副本。
2. **单独完成在线正文请求数据库归属**：两库反序完成、同库两 DAO 去重、无 DAO、失败重试、forceRefresh/callback 语义；实际请求数及各 DAO 内容均断言。
3. 再处理 WebService 搜索路径与共享 Unicode/可见投影/书签身份，各自独立验证；不能同时改清洗、分页和身份后仅看总测试全绿。
4. 有界边界预览和字数精确查询属于已有成本证据的下一批小优化；先把可观测预算定下来。TXT 超长行、漫画解码、视频尾请求仅列候选，先测后改。

可复用测试矩阵：TXT 上述三个文件+chapter recognition；在线 `book_content_service_test.dart`、`book_content_real_chain_test.dart`、`chapter_cache_scope_test.dart`、`chapter_preloader_test.dart`；共享 `text_sanitizer_test.dart`、`text_search_service_test.dart`、`bookmark_controller_test.dart`、`bookmark_rescan_alignment_test.dart`、`chapter_word_count_controller_test.dart`；归属/退出 `privacy_session_progress_test.dart`、`privacy_session_chapter_cache_test.dart`、`temp_progress_scope_test.dart`、`progress_write_queue_test.dart`；其他入口 `rss_service_test.dart`、`rss_xml_contract_test.dart`。本子任务仅核对这些测试的目的和缺口，未声称它们在本轮通过。

GUI 本子任务为 0 分钟。父任务如实施后需人工验收，最小步骤为：隔离多语言 TXT 首尾/搜索/复制；在线两资料库同 URL 分别阅读；无 source 的缓存 WebService 书搜索；重复标题书签；切字体后前后跨章及搜索高亮。不得用真实库进行破坏性复现。

## 6. 与 a9c796dd 的关系

`git diff a9c796dd HEAD --stat --` 核查 TXT parser、BookContentService、ChapterPreloader、BookmarkController、ChapterWordCountController、TextSanitizer 与共享 PageProvider，均无差异。ReadPage 的上一阶段变化集中 EPUB 搜索快照；本报告引用的清洗、TXT 边界入口、书签与在线搜索分支仍存在。历史隔离 probes.json 的原始值保留，不重新解释成当前测量。EPUB 单次搜索快照属于已完成优化，不能再次列为未实现，也不能因此掩盖其他格式问题。

本报告确认的是源码缺陷和历史证据仍适用；本轮尚没有新增性能中位数/P95、RSS、Release/GUI 数据。实际修改、自动化验证、版本、构建、Git/Bundle 及工作日志由父任务按所选独立项目完成。
