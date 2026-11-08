# 阅读流程第二阶段：成熟源码研究补充（2026-11-08）

本轮研究支持先修复有可复现实证的字符边界、资料库归属，以及已有实书内存证据的预览资源保留；锚点反馈必须按明确的目标范围定义实施。没有证据支持更换引擎、把所有格式合并成新的模型，或引入持久全文索引。

本地检查基线为 `b63183a5 / 1.0.89+185`。仅写本报告和 `reference-sources.json`；未改产品、测试、版本、真实数据、旧报告，未跑 Flutter、未做 GUI。既存实验均明确标为沿用，不当作本轮重跑。

## 研究对象和证据可信度

继续用两个有实际产品代码、近期维护活动的项目：Thorium `v3.5.1 / 137e8901196bc47173580856105fe78b40473570`，KOReader 开发快照 `b81b1576590b13445f6611d2e5a462455b97d917`，沿原 gitlink 到 base `1c9682506757d5fd30cfa01c5698929dcc35340f` 和 crengine `f335f7a97e240f505bb8a0dfb721fcb7912a7824`。KOReader 开发快照的实现不能误称为稳定版已发布。

2026-11-08 再查官方 REST API：Thorium 稳定 `v3.5.1`，2026-09-02 发布，默认分支最新返回 `b00cee5e…`（2026-11-04）；KOReader 稳定 `v2026.07.1`，2026-08-01 发布，默认分支最新返回 `90401167…`（2026-11-07）。已按要求尝试 web.run 打开官方固定源码，工具返回空；随后只读直连官方 HTTPS 成功。额外下载至内存核对 Thorium `preload.ts`、KOReader `cache.lua`、crengine `lvxml.cpp`：与原本地固定快照逐字节相同。23 份源码/许可的 hash、精确符号行号、全部 URL 和实时返回摘要在 JSON。

## 一、参考锚点跳转和高亮范围

**成熟项目怎么做。** Thorium `scrollElementIntoView` 调 `tempLinkTargetOutline(element, 2000, false)`，把临时类加到真正的目标 DOM 元素，先撤掉旧目标，再设置/清理计时器；对应 CSS 为目标元素灰色 outline，搜索命中则另用 DOM Range。这是“导航目标元素”与“文本匹配范围”分开的实现，不能推导为“参考文献整段或后面全部条目都应高亮”。同文档导航复用已有 webview，按 range/element 几何滚动。（S1–S2；前阶段 location.ts）

KOReader `ReaderLink:onGotoLink` 先用 `isXPointerInDocument` 检查目标，保存返回位置，再发 `GotoXPointer(xpointer, marker_xpointer)`；全文搜索、普通链接和返回位置共用定位入口。`ReaderRolling:onGotoXPointer` 取消旧标记任务，按 XPointer 实际屏幕 y 在页边画行高标记，默认 1 秒恢复原位图；不自动选中目标段落。来源锚点还会反查坐标的 link，防止不相干 XPointer 用于回退。（S3–S4）

**当前项目。** `ReadPage._handleEpubLinkTap`（2967）已有 request/load-generation 防迟到，优先当前页 anchorIds，跨章由 `findEpubAnchorChapter` 查标记；成功后 `_jumpToEpubAnchorPage`（3075）用 ValueNotifier 反馈 2 秒。`TextPage.anchorLineIndices` 只存起始行；`TextPagePainter._drawPageContent`（149）从目标行涂到本页 `isParagraphEnd`，下一页没有续段范围信息。`PageProvider`（572）普通无行内图段落把所有 anchorIds 放到第一个布局行；标题/行内图分支才按 anchorOffsets 定位。

**证据与边界。** 代码已确认“只存开始、不存结束”的表达能力限制，以及普通段内锚点可能被定位至段首；这不是本子任务新跑出来的实书缺陷。既存 197 链接回归主要证明可到达，不能证明语义范围/跨页持续高亮。段落在一页内时已有完整段落背景；不能误报为总是只高亮一行。若用户要求整条参考文献跨页反馈，现模型不足；若锚点是空 inline 标记，仅凭 id 无法决定“参考文献整条”的结束位置。

**最小方案与观测指标。** 先定义目标单位（目标元素、当前段落、条目或精确范围），保留文档身份和可见文本 start/end，分页仅与每行可见区间求交；跨页延续必须来自同一范围，不能在后续页任意涂到段尾。若本轮只需段落范围，可复用 paragraph 的 start/end 与已有 TextLine 几何，不重建 DOM 引擎。验证同页不跳、段中锚点、同名跨文档锚点、单条多页、紧邻条目不串色、图片前后及取消/切章；指标为目标页/offset 准确率、绘制区域与目标区间交集一致性、点击到反馈时延。主要风险是原 marker 坐标、替换规则、旧缓存没有结束范围、跨章同 id；性能改善不是本项主要收益。

## 二、TXT 编码边界及长文本

**成熟项目怎么做。** crengine `LVTextFileBase::ReadChars` 按解码器实际消费字节推进；UTF-8 未完整序列保留未消费字节，GBK 缺第二字节时回退源位置，下轮填充；`LVFileParserBase::FillBuffer` 把未消费尾部搬到缓冲头再读取。`fillCharBuffer` 保留未消费字符，`LVTextParser::Parse` 经行队列向共用 DOM writer 输出 FictionBook 结构。其流式读取/解码与之后整书 DOM/布局是不同阶段，不能称端到端常量内存，更不能由此认定它的所有 UTF-16 代理对情形已经符合本项目要求。（S5–S7）

**当前项目及实际缺陷。** `TxtParser.fullScanChapters` 已有分块、换行/编码分支以及大章按行分段，读章使用字节起止，不能说缺流式扫描。失败点是 `splitByFixedLength(fileSize)`（1008）只按文件字节数等分，不接编码信息；`readChapterContent` 分段独立解码。沿用 `docs/quality-audit-2026-11-08/defect-probes.json` 的实际结果：UTF-8 10001 个汉字重组只剩 9999 个正确汉字、出现 5 个替代符；UTF-16LE 15001 个汉字只剩 10000 个正确汉字。该结果是已有隔离测试，本子任务未重跑。

**小范围借鉴。** 保持字节偏移为持久坐标，仅把兜底切点移到已验证的编码边界（UTF-8 连续字节、UTF-16 对齐和代理对、GBK/GB18030 状态）；更稳妥是扫描解码时记录安全边界，不对整个文件重新解码再估算字节。避免“截到合法字节但丢弃两边内容”。指标为所有分段合并与整本按同一编码解码的码点序列/哈希相同、每个原始字节恰被覆盖一次、扫描中位/P95与峰值。影响现有章节区间、阅读进度/书签映射，旧库不能自动重扫，需明确只修新扫描或另行迁移。

**长章范围。** 现 `maxChapterBytes=1500000` 不是 UI 帧时间保证；旧质量报告的 50 万字分页约 452ms 是 JIT 组件结果，不能当成流畅承诺。新《剑来》实书最长可见 43719 码元的热分页中位 165.94ms（`large-pipeline.json`，历史本日数据），只说明该样本仍有可量化成本。逐段增量分页牵涉页总数、书签、搜索、TTS、滚动边界，比边界修复大得多，应留到根任务新的复测/目标确认后。

## 三、多格式共享引擎和位置一致性

**成熟项目怎么做。** KOReader `DocumentRegistry` 按 provider/后缀选择文档后端，并对同文件引用计数；CreDocument 同一套引擎服务 TXT、HTML、EPUB 等 reflowable 格式，但 TXT/FB2 和 HTML/EPUB 使用不同默认 CSS。PDF 等采用其他后端并共享 Document 接口；没有为了统一界面而要求所有格式转成同一 EPUB 文本。（S8–S9）

Thorium `PublicationParsePromise` 负责格式派发，Reader 仍区分 PDF、Divina、EPUB 路径，搜索/位置 UI 按能力分支；该入口没有原生 TXT parser，可借鉴公共接口和能力边界，不能把它当 TXT 读取性能参考。（S10–S11）

**当前项目和证据。** TXT/EPUB 入口不同，在线由 BookContentService 供给，之后共享 `_prepareChapterContent`→PageProvider→TextPagePainter/ReadView，已具备共享几何，没必要再引入新的抽象层。沿用旧 probe：普通样式正文原始搜索 offset=5、可见 offset=3；4 字强调内容计为 46，Unicode `甲𠮷😀乙` 被清成 `甲乙`。这些是同一可见内容在清洗/搜索/计数阶段不一致，不能用“新增公共引擎”解决。

**最小方案。** 复用现有 visible-text/helper 和定义明确的 offset 单位，让格式适配器只提供原内容/章节身份，不先重构全部 Provider。针对已有错位增加同一输入在显示、搜索、计数、复制、TTS 上的一致性对照；修 Unicode 时保留合法代理对，仅处理非法序列。每项单独验证并排序，不能同时修改搜索、计数、编码和分页后混算收益。共享层会影响三格式，是主要回归风险；此处推荐接口一致性，不推荐新依赖或新引擎。

## 四、在线加载、取消与增量处理

**成熟项目怎么做。** Thorium downloader 以下载任务 id 组织 saga，AbortController 处理中止，HTTP readable stream pipe 到文件，等待 write `finish/close/error`，取消通道时 destroy read stream；输入提供长度/哈希时再核验下载完整性。该链路是出版物下载和导入，资源协议按本地 ZIP entry 请求。（S12）

特别核查实际 `zipFactory.ts`：HTTP/Zip2 分支已注释，当前通过 `fs.lstatSync` 选择本地展开目录或 Zip1；`zip2RandomAccessReader_Http.ts` 的远程 range 代码也已注释。因此不能因为仓库里有 Http 名称，就声称 Thorium 当前支持远程 EPUB 按需下载首章。KOReader 的本轮核心是本地文档，OPDS 是出版物获取，不覆盖本项目动态网页规则、Cookie、JS、正文多页和站点节流。两者不构成本项目网络小说引擎替代方案。（S13）

**当前项目和实证。** `ChapterPreloader` 已有 10 项内存缓存、顺序预载队列、generation、失败次数和 WebView 跳过，不能重新宣称“新增异步/缓存”作为优化。`BookContentService` 有持久缓存和 inflight 去重，且正文多页循环有 visitedUrls/maxPages。已知实际缺陷是 inflight key 仅 `bookUrl|chapterUrl`，未含 DAO/资料库/规则身份；旧 `online_scope` probe 两库同章并发只有一次请求，第二库拿到第一库正文且未缓存。此缺陷比猜测某站点网络快慢更确定。

`_fetchAndCache` await 返回后直接 `_addToCache`；generation 在外部队列检查，不等于已取消底层网络或阻止迟到写缓存。是否在真实切书/退出路径可复现污染，须主流程独立延迟请求 probe，本子任务仅记录代码风险，不冒称已复现。

**最小方案与指标。** 请求身份与资料库、来源规则/变量作用域绑定；只合并相同请求语义，finally 移除对应代次，防止迟到旧请求删新请求。对切书/退出的响应以 owner/generation 检查后再写会话缓存，底层取消需用现有 Dio 能力且不影响共享请求。观测命中内容/落盘归属、重复请求数、退出后活跃请求数、首章可用延时和切章缓存命中；不要把整本出版物下载百分比当网络小说增量阅读指标。新增通用调度器不如修现有 key/owner 简单。

## 五、图片预算、预览与资源释放

**成熟项目怎么做。** KOReader `Cache` 支持数量或字节预算，值插入给出实际 size；超大单项不入缓存；DocCache 按可用内存及上下限设置预算，`enable_eviction_cb` 让 `TileCacheItem:onFree` 立即释放 Blitbuffer。`RenderImage:scaleBlitBuffer` 按请求尺寸缩放并可释放原 buffer。必须区分：DocCache 的 tile 主要服务 Document/PDF 等缓存路径，不能把它说成 crengine EPUB 每张图片共用这个预算。CreDocument 另有可复用屏幕 buffer、布局缓存及退出释放。（S14–S17）

Thorium 的 DOM/资源协议复用是另一种技术栈；本轮没有找到可直接映射到 Flutter `ui.Image` 的统一字节预算，不能凭浏览器管理资源就假设没有峰值或泄漏。其 Publication map 尚有 LRU TODO，学习对象也有局限。

**当前项目及实证。** 已有按 path 去重、1600 像素宽度限制、codec finally dispose、切章/退出 ui.Image.dispose，以及部分 generation 检查；缺的是预览保留集合的预算和所有权关系。沿用第一阶段实书受控实验：逐章 retainExisting 可保留 334 图、估计解码像素约 856.6MiB，dispose 能清零；不是永久泄漏，也不是日常路径一定达到的稳态。`_boundaryPreviewPages` 保留整章分页无上限，是同一预览生命周期中的另一大对象集。

**更简单方案。** 先按当前/前后边界真正引用的页集合回收预览，图片由仍存活的可绘制页引用集合保留；在淘汰页后立即释放无人引用的图片。必须覆盖正在绘制的翻页动画和迟到预览任务，不能只删 Map 让 Painter 使用已 dispose 句柄。先减少不需要的保留，比缩小所有图片分辨率更能保持显示质量；若有单章长图峰值，再单独测像素预算/分片需求。记录实际 retained image 数、sum(width×height×4)、进程 RSS、解码次数/缓存命中、当前页像素与分页几何一致性、切回耗时；像素估计不是进程峰值。缓存预算数字不能照抄移动/e-ink 产品。

## 研究后的排序和明确不采用项

| 方向 | 本轮证据等级 | 小范围实现及收益指标 | 风险/边界 |
|---|---|---|---|
| TXT 兜底编码边界 | 旧隔离数据实证＋当前代码仍对应 | 安全边界；字符零损失，扫描时延/内存 | 新旧目录坐标必须分开 |
| 在线 inflight 资料库归属 | 旧并发 probe 实证＋当前 key 核对 | 现有 key/owner；正确正文与落盘 | 来源变量、forceRefresh、迟到请求 |
| 预览页/图片有界生命周期 | 第一阶段实书受控峰值＋当前所有权 | 引用集合回收；保留量/RSS/命中 | 动画/预览迟到回调、已释放句柄 |
| 锚点目标范围 | 代码确认模型限制；本子任务未复现实书新异常 | 原 paragraph/offset 表达结束范围；准确页和高亮交集 | 先定需求，别高亮整个后续文献区 |
| 多格式可见内容一致性 | 旧 probe 实证＋共用调用链 | 复用现有 helper；搜索/计数/复制一致 | 公共路径回归范围大 |
| 长章增量分页 | 既有 JIT 成本；没有本轮帧基线 | 先测目标场景，不直接实施 | 页总数/坐标/TTS/滚动重构风险 |

不采用：更换 WebView/crengine、把所有格式强行同化、照搬 KOReader 5000 搜索命中上限、Unix fork 后台降级重排、永久全文索引、把注释掉的 HTTP ZIP 实现当当前功能。成熟实现用于解释机制与风险，不能代替本项目真实数据的前后对照。

许可：Thorium 根 LICENSE BSD-3-Clause；相关 vendored Readium 保留 BSD 类文件声明；KOReader/base 根 AGPLv3，crengine README 声明非 thirdparty GPLv2。此次只学习设计，未移植任何外部实现或新增依赖；实际移植仍须逐文件和依赖核查。

## 固定源码位置

- S1：[T src/r2-xxx-js/r2-navigator-js/electron/renderer/webview/preload.ts:1326 — const tempLinkTargetOutline](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-navigator-js/electron/renderer/webview/preload.ts#L1326)
- S2：[T src/r2-xxx-js/r2-navigator-js/electron/common/styles.ts:1710 — export const targetCssStyles](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-navigator-js/electron/common/styles.ts#L1710)
- S3：[K frontend/apps/reader/modules/readerlink.lua:842 — function ReaderLink:onGotoLink](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/apps/reader/modules/readerlink.lua#L842)
- S4：[K frontend/apps/reader/modules/readerrolling.lua:778 — function ReaderRolling:onGotoXPointer](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/apps/reader/modules/readerrolling.lua#L778)
- S5：[C crengine/src/lvxml.cpp:393 — int LVTextFileBase::ReadChars](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvxml.cpp#L393)
- S6：[C crengine/src/lvxml.cpp:940 — bool LVFileParserBase::FillBuffer](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvxml.cpp#L940)
- S7：[C crengine/src/lvxml.cpp:2718 — bool LVTextParser::Parse](https://github.com/koreader/crengine/blob/f335f7a97e240f505bb8a0dfb721fcb7912a7824/crengine/src/lvxml.cpp#L2718)
- S8：[K frontend/document/documentregistry.lua:229 — function DocumentRegistry:openDocument](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/documentregistry.lua#L229)
- S9：[K frontend/document/credocument.lua:1606 — function CreDocument:register](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/credocument.lua#L1606)
- S10：[T src/r2-xxx-js/r2-shared-js/parser/publication-parser.ts:18 — export async function PublicationParsePromise](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-shared-js/parser/publication-parser.ts#L18)
- S11：[T src/renderer/reader/components/Reader.tsx:564 — if (this.props.isPdf)](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/renderer/reader/components/Reader.tsx#L564)
- S12：[T src/main/redux/sagas/downloader.ts:172 — function* downloaderServiceProcessTaskStreamPipeline](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/main/redux/sagas/downloader.ts#L172)
- S13：[T src/r2-xxx-js/r2-utils-js/_utils/zip/zipFactory.ts:18 — export async function zipLoadPromise](https://github.com/edrlab/thorium-reader/blob/137e8901196bc47173580856105fe78b40473570/src/r2-xxx-js/r2-utils-js/_utils/zip/zipFactory.ts#L18)
- S14：[K frontend/cache.lua:38 — function Cache:init](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/cache.lua#L38)
- S15：[K frontend/document/doccache.lua:15 — local function calcCacheMemSize](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/doccache.lua#L15)
- S16：[K frontend/document/tilecacheitem.lua:8 — function TileCacheItem:onFree](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/document/tilecacheitem.lua#L8)
- S17：[K frontend/ui/renderimage.lua:303 — function RenderImage:scaleBlitBuffer](https://github.com/koreader/koreader/blob/b81b1576590b13445f6611d2e5a462455b97d917/frontend/ui/renderimage.lua#L303)

详细函数锚点、字节校验和本地基线文件 SHA256 见 `reference-sources.json`。本报告为只读研究，不代替主流程自动化回归、实际性能复测或用户人工验收。
