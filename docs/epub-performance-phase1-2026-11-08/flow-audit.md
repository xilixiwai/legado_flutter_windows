# EPUB 全流程只读代码审查（2026-11-08）

审查源码基线：`master / 8d58f3fe / 1.0.88+184`。本附件只说明本轮实际读取的代码及实书资源目录；没有修改产品、测试、真实数据、现有缓存或 dist，没有 GUI 操作。历史实验另行标注，不能充作本轮重跑。本轮主流程负责性能实验与搜索实施，最终结论须与其结果合并。

## 真实调用链与已具备机制

1. **导入**：`LocalBookImportService.addBookFromFile`（`lib/model/local_book/local_book_import_service.dart:93`）校验扩展名、存在和非零大小，写书籍路径与基本信息；不解压、不创建正文对象。`BookshelfProvider` 导入后通过 `ReadPage` 路由打开。不能把导入时间与 EPUB 首次解析时间混为一谈。
2. **首次打开**：`ReadPage._initReader`（`lib/ui/reader/read_page.dart:721`）初始化服务、读取本地目录，并在 EPUB 旧目录存在时调用 `EpubParser.isCacheValid`。目录缺失或缓存失效时，`compute(_quickInitInIsolate,args)`（`:918`）→`EpubParser.parse`（`lib/model/local_book/epub_parser.dart:103`）。parse 读取整个 ZIP 压缩文件→OPF/manifest/spine→提取全部支持的位图→NCX/nav TOC→逐章转换→拼接全书 marker 文本→写正文与 meta→返回目录及 fullContent。首屏必须等全书转换、图片落盘和目录持久化；CPU 密集解析通常在 worker isolate，不能称全部在 UI 线程。`archive 4.2.0` 的 `ZipDecoder` 建立惰性条目，条目 `readBytes()` 才解压，所以准确表述是“整包读入且遍历提取所需内容”，不能断言 `decodeBytes` 当场解压每个字体/无关条目。
3. **解析对象**：`_EpubDocuments`（`epub_parser.dart:1544`）每次 parse 按文档路径缓存 `EpubDocumentContext` 与 `EpubStyleResolver`；同一 XHTML 的多个 TOC 范围共用原 DOM，不复制 DOM fragment。`EpubDocumentContext`（`epub_document_context.dart:16`）一次 DFS 建节点前后序及锚点；范围用 `intersects/includes`。Resolver 每节点 computed style 缓存（`epub_style_resolver.dart:105,550`），有 CSS import 环检测、32 层/1024 源/8MiB 限额；这些机制已经具备，不应重新实现。
4. **再次打开/普通切章**：`_loadChapterContent`（`read_page.dart:1513`）→`LocalBookReaderService.readChapterContent`→`_readEpubChapter`（`local_book_reader_service.dart:176`）→`ensureCache`→读取**整本**缓存字符串→按章节 UTF-16 区间 substring→`_prepareChapterContent`（去重复标题、净化和正文替换）→加载该章图片→`PageProvider.paginate`。缓存里的 `startByte/endByte` 在 EPUB 实为字符码元偏移，不能改为 UTF-8 字节随机读取而不设计映射。
5. **字数与预览**：`_startWordCountPreload`（`read_page.dart:1775`）逐章调用同一正文服务，每20章让出50ms，支持取消，持久化已有字数可复用；其“后台”是 UI isolate 异步任务，不是独立 CPU worker。边界预览 `ReadView._prepareIdleScrollPages`（`read_view.dart:210`）→`_loadBoundaryPreviewPages`→`_readChapterContentForPreview`→同一服务→净化→图片→整章分页。相同预览 key 有 Future 合并及 generation 检查，普通正文读取/字数/预览没有共同的章内容 in-flight 合并。
6. **分页**：`PageProvider.paginate`（`chapter_provider.dart:382`）同步执行 marker→样式段→可见文字→段落→逐字符测量/断行→TextPage。`_styleAt` 用样式段结束点二分；EPUB 精确字符测量由实例 `_headingMetrics` 复用（`:1381`），其 config 是 final，字号/字重/斜体进 key，字体族属于实例不变项。普通测量另有静态 `_charWidthCache`（`:1416`）。章内翻页直接使用现成 `_pages`，**不是每页都整章分页**。当前章改变、设置重排及窗口重排会新建 PageProvider；窗口拖动有180ms防抖（`read_page.dart:2253`），设置保存也避免重复已预览重排。
7. **渲染与位置**：`ReadView._buildPainter`（`read_view.dart:1019`）选择 `TextPagePainter` / 滚动预览 / `_AnimationPainter`；动画直接通过 Listenable repaint。EPUB 正文逐字符 `TextPainter.layout/paint/dispose`（`text_page_painter.dart:316,593`）；翻页动画每帧重新绘制前后页，不重分页。TextLine 的字符矩形、justify 位置、图片矩形共用于绘制/命中；搜索按可见投影的 UTF-16 区间定位和逐页相交高亮。`_pageIndexForOffset`（`read_page.dart:2178`）是顺序扫页，调用在恢复/重排/跳转等事件，未见逐帧全章查页，暂无理由仅为改成二分而动它。
8. **释放**：`ReadPage.dispose`（`:605`）取消字数/预载/重排/链接高亮任务，撤监听、终止会话，逐图 dispose，清背景；`ReadView.dispose` 释放动画控制器。DOM/resolver/解析全书对象只属于 parse 生命周期。边界预览内容/页列表随 State 释放，但会话内没有容量限制。磁盘缓存有意持久化，不能把退出不删除磁盘缓存当泄漏。

## 发现、证据强度与排序

| 排序 | 项目 | 证据与影响 | 最小下一步 / 本轮决定 |
|---|---|---|---|
| 1 | 每章重复校验、读整本 EPUB | 代码确定：service `:189,216`；`isCacheValid :61` 每次递归数全部图片。读 C 章产生 C 次全文解码/分配及资源目录枚举；搜索和字数放大该成本。前轮四书有真实搜索对照支持。 | 单次搜索内只校验/读取一次；复用当前投影与匹配器，保留每次查询新快照。优先由主流程实施并验证。普通切章和字数改造另列，避免多模块同时改。 |
| 2 | 会话内边界预览与图片无界保留 | `_boundaryPreviewPages :435,2044` 永久保留访问的整章内容及逐字对象；仅替换规则改变时 clear（`:2961`）。预览图片使用 retainExisting=true（`:2031`）；跨章复用 preview（`:2588,2631`）跳过普通图片淘汰。普通 `_loadEpubInlineImages` 会清非当前图，连续预览路径不会。 | 后续独立做当前/相邻章窗口与图片引用集合的有界淘汰；先测真实图片书连续边界访问的峰值/稳定RSS、存活图片数、返向命中率。历史合成100章测试保留480594 TextChar、RSS316→403MiB；是历史证据，不是本轮实书内存实测。 |
| 3 | 首次解析后重新读刚写的全文 | `_quickInitInIsolate :149` 得到 result.fullContent，却在`:166–167`再 readAsString。这是可直接消除的额外读/解码；不会改变首次必须全书转换的整体架构。 | 最简单是复用 result.fullContent；与搜索无依赖，应独立基准后再实施，当前只记录。 |
| 4 | 全章图片先解码，阻塞正文 ready | `_loadChapterContent :1634` / 首开`:982`等待该章所有图片后才分页/显示。按路径去重、最大宽1600、codec finally dispose已有；无总像素/总内存预算、无高度上限、未按当前页和目标DPR解码。 | 实书图片密集章节拆出读图/解码时间和存活像素，再考虑当前+下一页资源准备。必须保持图片分页几何和长图质量，不能无证降采样。 |
| 5 | EPUB 开书阶段整本处理，长章同步分页 | 首次 parse 完成全部章/全部位图；所有 PageProvider 分页在 UI isolate 同步。多种中间文本副本与每字符 TextChar 对象的成本随实际章长上升。 | 当前四书最大可搜索章49008码元；不足以证明百万字符长章卡顿。沿用真实最长章组件测量，再决定章节级缓存或增量分页；不更换引擎。 |
| 6 | 字体改变可能复用旧边界分页 | `_boundaryPreviewKey :1967`缺 fontFamily，`_requiresRepagination :5126`包含字体。设置预览只新建当前 PageProvider，未清 boundary map；因此旧字体预览 key 与新字体相同。 | 代码明确的 key 缺项，实际错误位置待固定字体A→预览→字体B→跨章自动化复现。不把该 key 修复夹进搜索性能提交。 |
| 7 | 同文档多范围仍有重复工作 | DOM/resolver已缓存，但 `_readArchiveText :549,1450`每范围UTF-8解码；`_htmlToPlainText :671–705`每范围重新查询全部list/li并用 indexOf生成id；无TOC spine路径另用 `_extractTitleFromXhtml` 再 parse DOM（`:1264`）；每文档resolver重新建资源名表并解析共同CSS。 | 最多70章的四书尚无逐环节 CPU 占比；先计数多TOC单XHTML，可能缓存list信息/字符串；不要破坏文档CSS作用域或为了数量一致缓存一切。 |
| 8 | 字形反复绘制测量 | EPUB styled行每字符每次绘制新TextPainter并layout，动画前后页反复如此；已在本地源码确认，不能据此直接报“掉帧”。 | 需Release帧时延与准确几何对照；优先考虑页级display list/有限绘制缓存，而非改逐字坐标或全文渲染架构。此处目前证据不足以实施。 |

另有已知**质量**缺口应保留独立队列：worker没有传入private作用域（`_quickInitInIsolate`参数只有URL和规则，PathUtils worker静态默认public）；`isCacheValid`不核验正文非空/哈希且仅按资源数量确认完整；Unicode净化删除完整代理对；CSS hidden普通段落遗漏。上述在2026-11-08整体审计的隔离探针已复现，本轮源码仍存在，但本次没有重新运行这些故障注入。它们不是性能指标，也不能用搜索结果字段相同掩盖。私密作用域修复应是高优先级独立任务，不能改真实私密库做验证。

尚未复现的边界：首开只返回前102400**带marker码元**的首章预览（`read_page.dart:169–175`），EPUB无后台补全且该分支没有赋 `_currentContent`；超过上限时存在首章内容/重排/TTS不完整风险。当前四书首章是否触发由主流程数据检查确定，不把存在分支当现成用户复现。并发预览/当前章若同图未入map可重复解码并addAll覆盖，尚无并发原生image存活量证据。保留最小复现计划，不扩大本轮。

## 四书只读核验与图像覆盖

本轮重新逐字节核对 `build/epub-search-audit-20261108/inputs/book-{0..3}.epub` 与 `docs/epub-search-audit-2026-11-08/inputs.json`，四个SHA256均相同。未重新解析正文，本节章长/可搜索字符引用此前已冻结统计，当前资源数量和尺寸来自直接读取ZIP目录与Pillow图片header。

| 样本 | ZIP字节 / 解压条目总字节 | 正文章数 / 最大可搜索章码元 | 位图数 | 全部图按1600宽上限的RGBA估算 |
|---|---:|---:|---:|---:|
| 大数据时代 | 608203 / 936872 | 26 / 21655 | 7 | 10107784 bytes |
| 框架思维 | 394089 / 739464 | 70 / 49008 | 1 | 1920000 bytes |
| 创新者的窘境 | 4552833 / 5667190 | 19 / 19617 | 50 | 275091352 bytes |
| 生成式人工智能基础与实战 | 16203740 / 22155300 | 14 / 23043 | 335 | 898319836 bytes |

**RGBA数字仅为资源尺寸估算，不是RSS、GPU占用或同时已加载量**，公式为 `min(width,1600) * round(height*min(width,1600)/width) * 4`，包含封面及可能未被正文引用的资源。它说明有必要给图片保留做实测，不能声称已出现856MiB泄漏。最大单图分别563×751、600×800、1536×2048、1536×2383。四包均未发现ttf/otf/woff/woff2；现引擎未抽取/注册EPUB嵌入字体，作者font-family/@font-face不在有限CSS支持范围。用户配置fontFamily直接进入Flutter TextStyle，缺字/缺字体回退未有这四书可验证的嵌入字体样本，不把缺失支持说成资源加载性能bug。

## 验证边界与建议

本附件完成代码检查、输入哈希重核、ZIP/图片header只读统计；没有宣称本轮GUI、Release帧率、磁盘冷启动、进程冷启动、长时RSS或新增自动化通过。建议本轮只落地单次搜索快照，主流程完成逐书对照、完整hit字段、跨页位置、取消与生命周期回归；其后优先针对边界预览和图片有界保留做单独实书实验。普通切章与字数快照要保持独立风险判断，不能把这次搜索收益外推成整本打开/翻页收益。
