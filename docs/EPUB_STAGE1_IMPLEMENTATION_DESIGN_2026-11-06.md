# EPUB 第一阶段实施设计：恢复文档上下文与 CSS 正确性

> 历史状态（2026-11-28 核对）：本文保留 2026-11-06 的设计快照，文中“未获实施批准”等表述按当时状态理解。
> 部分替代：[范围与风险复核](EPUB_STAGE1_SCOPE_RISK_REVIEW_2026-11-06.md) 修订第 10 节的缓存与历史定位方案，以及第 8、11、13、14 节中依赖该方案的范围、测试门槛和工作量；第 4–7、9 节的核心解析设计继续保留。
> 后继交付见 [第一阶段 1.0.78+174](EPUB_STAGE1_1.0.78.md)；后续阶段与当前任务见[本树工作日志](WORK_LOG.md)。

日期：2026-11-06。状态：**设计交付，未获实施批准**。产品基线：`master`，`306fccb51db4ef1f7c80b4a0d3425b458e29820e`，`1.0.77+173`。

本文所有“新增、替换、更新、测试、验收”均指批准后的拟议工作。本轮实际操作仅为只读核查、撰写本文、本地文档提交和 Git Bundle 备份；没有修改产品、测试代码、依赖、版本、缓存、用户配置，没有运行产品测试或构建。

## 简明摘要

- **可有限实现**：复用现有 `html` DOM，保留整份 XHTML 的祖先和属性；TOC 使用原树上的范围而非 HTML 字符串截取；为每份 XHTML 建独立规则集；复用已安装的 `csslib` AST，补充明确子集的选择器匹配、逐属性级联和继承；第一阶段只将正确的 `text-align` 接入现有段落标记。
- **明确限制**：当前中间格式仍不能完整传递标题、嵌套强调、上下标、相对字体尺寸、内嵌字体等信息。恢复上下文不等于这些显示能力已经恢复；中文无空格两端对齐、复杂 XHTML/XML 命名空间、RTL/竖排、完整 CSS 不在本阶段承诺中。
- **无需整体架构调整**：不换 WebView，不重写分页器、绘制器或偏好系统。建议两个 EPUB 专用小模块，加现有解析/缓存消费接口的有限调整。缓存、目录和定位一致性是必要工作，不能只修改 resolver 就发布。
- **范围可以控制，但有两道批准门槛**：未来直接使用 `csslib` 应把已有传递依赖声明为直接依赖；未来改变解析结果需要缓存版本失效、目录偏移同步以及精确的旧书签偏移兼容。两者本轮均未实施。如果不允许上述有限配套，第一阶段只能停留在隔离解析验证，不能安全上线。
- **正确性基准**：作者原 XHTML、CSS 语义及上一轮成熟实现机制；现有错误输出只用于定位和兼容分析，不作为样式正确性标准。

## 1. 当前项目基线与交付约束

### 1.1 实际核查结果

| 项目 | 2026-11-06 核查结果 |
| --- | --- |
| 分支 / HEAD | `master` / `306fccb51db4ef1f7c80b4a0d3425b458e29820e` |
| 本地远端关系 | 开始时比本地记录的 `origin/master` 领先 1 个提交；未 fetch，不能把本地远端跟踪引用当作服务器实时状态 |
| 工作区 / 暂存区 | 开始时无已跟踪修改、无已暂存修改；保留原有 9 个未跟踪文件 |
| 版本 | `pubspec.yaml:4` 为 `1.0.77+173`；`lib/config/app_version.dart` 同为 1.0.77 / 173 / Stable |
| 前序提交 | `306fccb5` 源码研究；`dbfbe8ae` 真实排版调查；`f2deda64` 已验收浮窗背景功能 |
| 上轮报告 | `docs/EPUB_REFERENCE_RESEARCH_STATUS_2026-11-06.md` 存在 |
| 上轮证据 | `docs/EPUB_REFERENCE_RESEARCH_EVIDENCE_2026-11-06.json` 存在，64 个关键文件条目 |
| 原调查 | `docs/EPUB_LAYOUT_INVESTIGATION_2026-11-06.md` 和对应 EVIDENCE JSON 均存在 |
| 源码一致性 | 上轮索引 L 类 13 个文件（12 个产品源码及 LICENSE）SHA256 全部相同；隔离研究输入中 547 个非 docs 已跟踪文件与当前文件一致 |
| 数据保护 | 对照上轮 `build/epub-reference-qa/evidence/protected-before.json`，421 个受保护文件无缺失、大小或 SHA256 变化 |

原未跟踪文件为 `.workbuddy-ai/memory/2026-10-29.md`、`.workbuddy/memory/2026-10-29.md`、三份 `AUDIT_*2026-10-29/30.md`、`logs/` 下三个诊断 JSONL 和根目录 `启动阅读桌面端.bat`。完整名单在上述保护基线，不纳入本轮提交。

已读 `AGENTS.md`、`docs/WORK_LOG.md`、`docs/DEVELOPMENT_LOOP.md` 和 `docs/VERSIONING.md`。本轮用户最新要求明确“仅暂存本轮新增的设计报告”，因此本轮仅交付本文，不回写 WORK_LOG、不改 CHANGELOG；这是一轮范围例外，不修改项目常规规范。纯文档不递增版本。本轮仅本地提交和 Bundle，不发起推送，不处理 SSH。

### 1.2 证据使用方式

本报告代码路径均以项目根 `E:/AI/AiCoding/legado_windows/` 为基准；行号对应上述 HEAD，实施前必须复核。成熟实现只引用上一轮已固定源码和证据，不重新下载或重研。没有继续截图或操作阅读器窗口。

本轮尝试读取 W3C Cascade/Selectors/CSS2 规范，网页工具无正文，命令行 HTTPS 返回连接拒绝；没有把失败请求记为在线核验。规范基准指定为 CSS Cascading and Inheritance Level 3 的 cascading/defaulting/inheritance、Selectors Level 3 的 grouping/combinators/specificity、CSS 2.2 的 `@import`/relative URI 规则；网址标识见第 15 节。本文是这些规则的**有限实现设计**，实施时以列出的输入/预期验收，未声称实现完整规范。库能力结论由当前本地固定版本源码核实。

## 2. 与上一轮研究的差异和继承关系

上一轮研究的产品基线为 `dbfbe8ae95cb2c210097d84eefbe3a0db5033bf2`。从该提交到当前 HEAD，仅增加研究报告、证据 JSON 和 WORK_LOG 记录，产品实现未变；关键类、函数及行号仍适用。不存在需要用新产品实现推翻上轮报告的差异。

本轮补充三项实施层证据：

1. `html 0.15.6` 的选择器代码并不具备可直接承诺的完整语义，不能用“已经依赖 html”推导“所有选择器可复用”。见第 7 节。
2. `PageProvider` 的定位坐标并非全部是纯可见字符偏移：链接/anchor 被去除，但 `_splitParagraphs()` 仍把段落标记长度计入 `sourceOffset`。将 `left` 改成 `justify`，即使文字完全相同，也可能改变之后的书签 `offset:`。见第 10 节。
3. `_readEpubChapter()` 和 `findEpubAnchorChapter()` 会调用 `ensureCache()`，但仍使用调用方旧目录的起止偏移；缓存重建与 DB 目录必须一起核对，不能认为升缓存版本自动解决定位问题。

已有成熟机制仅作为设计依据：

| 已固定实现 | 上轮确认的调用和机制 | 本阶段借鉴 |
| --- | --- | --- |
| Thorium v3.5.1，`137e8901196bc47173580856105fe78b40473570` | vendored navigator `electron/renderer/location.ts:741` 的 `loadLink()` 设置文档 src；streamer `streamProtocolHandler()` 按包路径读资源；`readiumCssTransformHtml():1066` 保留 body 后续正文 | 每份正文保持文档身份、原 body 和资源关系，不把全包 CSS 当成一个样式表 |
| 同版 navigator / Readium CSS | `readiumCSSSet():342` 检查作者样式；`appendCSS():929` 安排 before/default/after；独立 readium/css `803fea474b3c01ff26f1a93bc9568a02e1ad2b7d` 用变量存在性控制部分用户覆盖 | 区分作者计算结果与阅读器策略，不把历史默认值推断为显式覆盖意图 |
| KOReader `b81b1576590b13445f6611d2e5a462455b97d917` → base `1c9682506757d5fd30cfa01c5698929dcc35340f` → crengine `f335f7a97e240f505bb8a0dfb721fcb7912a7824` | `ImportEpubDocument()` 建 DocFragment；`ldomNode::applyNodeStylesheet():9086` / `updateStyleDataRecursive():20778` 在片段 push/pop；`LVCssSelectorRule::check():6658` 区分 child/descendant；`setNodeStyle():10362` 计算继承 | 文档边界隔离，selector 限定不能丢，继承传父计算值，不复制父级优先级 |

完整文件根、许可证和调用链见上一轮报告第 1–4、9 节及 EVIDENCE JSON。本阶段不复制上述项目代码，不移植 crengine 或浏览器引擎。

## 3. 当前问题的实际代码调用链

### 3.1 内容、样式与定位

| 文件 / 类 / 函数 | 当前行为与信息损失 |
| --- | --- |
| `lib/model/local_book/epub_parser.dart:101`，`EpubParser.parse()` | `_openPackage()` → `_extractImages()` → `_EpubStyleResolver.fromArchive()` → TOC/spine 建章；119 起拼接章名和正文，141 起写 txt/meta；章 start/end 是 Dart String UTF-16 code unit 偏移，不是 UTF-8 字节 |
| 同文件 `:471` `_buildChaptersFromToc()` / `:531` `_extractTocContent()` | 一章可能含当前 XHTML 尾部、中间 spine 和下一 XHTML 前缀；每一片必须保持自己的文档上下文，不能只给整章一个 resolver |
| 同文件 `:619` `_htmlRangeToPlainText()` | `withDocumentStyles(xhtml)` → `_cleanHtmlDocument()` → `body.innerHtml` → 用目标 `outerHtml` 做 `indexOf/substring` → 685 重新包装 body。body class/style/align 等丢失，祖先截断；字符串定位也不代表节点身份 |
| 同文件 `:703` `_cleanHtmlDocument()` | 解析后物理删除 script/style/noscript/template、hidden/inline display:none、rp。若此树用来匹配结构选择器，兄弟/空节点关系也被改变 |
| 同文件 `:721` `_htmlToPlainText()` / 内部 `walkNode()` | 再 parse；820 调 `alignmentFor()`，只传 inheritedAlignment/superscript。874 从 body 开始，html 根节点的可继承样式也未先计算；DOM 结构随后丢为文本/标记 |
| 同文件 `:1175` `_EpubStyleResolver.fromArchive()` | 按 ZIP entry 遍历全部 `.css`；没有当前文档 link 引用约束，B 可吃到 C 的规则 |
| 同文件 `:1197` `withDocumentStyles()` | 将全部 style 文本追加至全包规则，不与 link 交错；range 路径和回退中还有重复追加的风险 |
| 同文件 `:1211` `_parseCss()` | 正则匹配大括号；每条仅第一个 text-align；丢声明顺序、important、条件 at-rule、资源基础路径 |
| 同文件 `:1241` `alignmentFor()` | inline 先返回，align 属性再返回；未按同一属性统一比较，也不让作者 important 战胜普通 inline |
| 同文件 `:1282/1301/1323` `_specificity/_matches/_matchesSimple` | 十进制加权；`>` 当后代；属性条件未验证；删伪类后匹配扩大；不是 CSS selector 语义 |
| `lib/model/local_book/local_book_reader_service.dart:119/176` | anchor 查找和正文读取调用 ensureCache 后使用传入旧 ChapterInfo；249/286 保存目录/迁书签以 startByte 对齐 |
| `lib/ui/reader/read_page.dart:876/948/1620/1842` | DB 目录 → 检查缓存 → 必要时重建/保存目录 → 读取 → `_prepareChapterContent()` 去章名/替换规则 → PageProvider |
| `lib/ui/reader/provider/chapter_provider.dart:215/439/560` | paginate → `_splitParagraphs()` → `_paginateParagraph()`；保留 alignment，但字体、缩进、行高仍取用户配置 |
| `lib/ui/reader/painter/text_page_painter.dart:241` | 按 alignment 定位；250 起 EPUB 的 left 不通过全局 enableJustify 补成 justify；中文扩字距问题独立存在 |

当前 `_removeDuplicateLeadingTitle():946`、链接 `_resolveInternalLinkTarget()` 中 `.html → .xhtml` 回退、浮窗均不属于本阶段修改目标。

### 3.2 本阶段必须修正而不能保留为“兼容标准”的错误

作者 `.calibre {text-align:justify}` 不应因 TOC 切片丢失；`.parent > .child` 不应命中更深后代；`p[data-role="caption"]` 不应命中无属性的 p；同一规则 `left; right` 应由后一个有效声明获胜；普通 inline 不应战胜同元素作者 important；无 link 的 CSS 不应因存在于 ZIP 就生效。这些是上轮实书/合成证据已确认的问题。

## 4. 任务 A：XHTML 文档上下文恢复设计

### 4.1 保留原树，在最早的丢失点修复

新增 EPUB 专用 `EpubDocumentContext`，由当前解析会话按**规范包内 XHTML 路径**创建。最小替换点是 `_htmlRangeToPlainText()` 的 `innerHtml/outerHtml/substring/重新 parse`，而非在分页器里猜回 class 或祖先。

建议上下文仅有以下职责：

| 字段 / 能力 | 含义 |
| --- | --- |
| documentPath / sourceIdentity | 当前书、当前包、当前文档身份；path 大小写保留 |
| document / html / body | 复用 `package:html` 一次解析得到的节点；读完整树，不裁剪重建 |
| nodeOrder / subtreeEnd | DFS 事件序号，用于范围判断；身份使用 Node 对象，不用 outerHtml 文本 |
| id/name 索引 | body 显式入索引；同文档重复 id 记录诊断，定位采用首个文档顺序目标；name 仅作既有锚点兼容 |
| orderedStyleSources | 在过滤输出前从原树收集 link/style 节点及文档顺序 |
| resolver / computed memo | 仅属于这一文档；父子计算结果可缓存，离开会话即释放 |
| diagnostics | 缺资源、不支持条件、重复 id、无效范围等结构化原因；限量记录，不写正文 |

body/html 的 class、id、style、align、lang、dir、任意 data-*、保留的 xml:lang/epub:type 等属性留在原节点，不“挑几个属性重建 body”。原始标签、节点顺序、父关系均保留到计算阶段。html 根先计算，再 body，再后代；为后续格式扩展留下原节点访问能力，但本阶段不新增 block/run 持久化协议。

`html` 是 HTML5 解析器，可能修复不规范 XHTML、规范化大小写和部分命名空间；这里“原树”是**对原完整 XHTML 的一次现有解析结果**，不是字节级 XML 保真承诺。命名空间选择器与任意 XML 前缀需后续评估，不在这里偷偷换 XML DOM。

### 4.2 TOC 范围：原树上的半开区间

`EpubDocumentRange(context, startBoundary, endBoundary)` 表示 `[start, end)`：

1. start fragment 指向元素的进入事件（包括该元素自身 anchor），null 表示 body 开始；end fragment 指向元素进入事件并排除它，null 表示 body 结束。
2. 在完整树中查找边界，然后沿原树遍历。处于范围外的祖先只供 CSS、继承、链接及块归属计算，不发射正文、anchor、额外段落。
3. 同一祖先下两个 TOC 目标、深层嵌套目标、跨容器目标都按事件顺序处理；不能把截掉祖先标签后的 HTML 再交解析器“修复”。
4. 一个 TOC 章跨多个 spine，产生多个带各自 context 的 range，按现有 `_extractTocContent()` 的范围规划顺序串联；每片重新从自己的 html/body 继承，禁止继承上一片的最终样式或链接状态。
5. 保留现有 TOC 条目、顺序、level、parentId、isVolume 和无 TOC 时 spine 兜底，不顺手改变章节发现/去重规则。范围 `[body,body)` 为空，不发 body anchor；范围含 body 开始才发一次 body anchor。

遍历不是只从 start 元素向下走：还要涵盖其后、end 以前的节点及文本。可用原树 DFS 的 enter/text/exit 事件流判定与 range 的交集，正确处理祖先跨越边界。

边界异常采用确定策略：缺 start 的那个范围不猜成整文档；前一合法范围可延续到下一个可解析目标；缺 end 则寻找本章序列中下一合法边界或文档末；重复/逆序边界产生空范围和诊断，保留目录条目；整份文档不可解析才按现有文档失败策略处理。**不得 catch 后把完整文档追加到多个章节**。这对本身有损坏 TOC 的书可能改变旧错误输出，必须命中第 10 节的升级停止条件，而不是静默移动阅读进度。无 TOC 的书仍按 spine 全文，不受此边界规则影响。

### 4.3 输出过滤、段落和链接

把 `_cleanHtmlDocument()` 的“物理删节点”拆成“解析完整文档”和“发射时过滤”。保留现有 script/style/noscript/template、hidden、inline display:none、rp 的输出过滤策略，但这些节点仍留在匹配树内。`display:none` 元素仍参与结构选择器的文档关系；本阶段不另外增加完整 display/layout 计算。

发射器 `emitRange()` 维持当前块标签、换行、图片和链接标记协议。需要细化两个局部规则：

- 段落 alignment 取其**块容器的计算值**；不能由段内第一个 span 的 text-align 决定整个 p。正文直接位于 body/div 下时采用对应匿名文本块的容器上下文。现有固定 blockTags 仍是近似布局边界，不声称支持 CSS display 创建任意 box tree。
- 切片从 `<a><span id="target">…` 内开始时，继承原 a 的目标，以平衡的 open/close marker 包裹选中内容；切片结束在链接内时补闭合，下一片重新打开其上下文。祖先 a 的 id 不因重新打开链接而复制。链接目标继续交现有函数解析；所有 anchor 保留 `documentPath#fragment`，不改 `.html → .xhtml` 兼容逻辑。sup/noteref 的既有语义保留，但不借本阶段修复任意上下标布局。

元素 anchor 只有其进入事件属于范围才发射；body/祖先样式参与计算不等于它的 anchor 属于每章。空 anchor、连续 anchor 保留到下一可见块，避免新发射器破坏已修复的脚注目标。

不需要完整 DOM 重构：单次解析、原树引用、范围视图和输出过滤即可。不得复制每个片段的整棵 DOM 或建立可变的全书公共 DOM。上下文缓存仅在一次 EPUB parse 内复用；键包含书/包实例和文档路径；共享 CSS AST 不带 computed style。

## 5. 任务 B：文档作用域和样式加载顺序

### 5.1 复用 resolver 职责，替换全包规则来源

保留 `_EpubStyleResolver` 的“给元素求作者样式”职责，移到可独立测试的 EPUB 模块并改为 `EpubStyleResolver.forDocument(context, resourceLoader)`。取消 `fromArchive()` 全 ZIP 扫 CSS 和 `withDocumentStyles()` 追加模式。不需要一套全书 CSS 引擎。

每个 XHTML 有独立的 StyleSource 实例序列、规则实例、声明顺序和 computed memo。同一本书 B/C 引用同一 CSS 时可以复用不可变 parse AST，但两次引用各自实例化 source order；选择器只访问本 document 的祖先/兄弟。禁止以 class/id 为全书 computed 缓存键。不同书、不同资料库、不同 parse session 不共用 resolver。

### 5.2 样式来源算法

按完整文档中活跃树的文档顺序收集 `<link rel="stylesheet">` 与 `<style>`，交错处理；不是“所有 link 后面追加所有 style”。template 的惰性内容、脚本字符串不参与；noscript 中的资源需要明确脚本环境，本阶段不激活并记录限制。hidden/display:none 不等于其中 style 来源失效，不能直接沿用输出过滤来删样式源。rel 按空白分词、忽略 ASCII 大小写；没有 href 的 link 跳过；CSS 类型为空或 text/css 才接收。无引用 CSS、仅在 OPF manifest 出现的 CSS 均不自动激活。

普通无 title 样式是持久样式；若有样式集，按文档第一个非 alternate 的有 title 样式选择默认首选集，只有无 title 或 title 属于该集的样式可用；alternate 不因为位于 ZIP 就启用。显式禁用的来源跳过。此阶段不增加样式集切换 UI。

处理一个外部 CSS：读取 → 解码 → `csslib.parse(String)` → 按 AST 顶层顺序遍历。合法位置的 `@import` 在该位置深度展开，随后才是当前文件的普通规则。导入表自己的 import 使用**导入表文件所在目录**，不是最初 XHTML 目录。有效 `@charset` 可位于 import 前；位于普通规则等不允许位置之后的 import 不执行。`@layer` 相关现代 import 语法本阶段不支持，不能去掉 layer 条件后执行。

同一个文件被 link 两次、被两个 import 分支引用，不全局去重：合法的后次引用必须获得后次顺序。只缓存读取/AST，不能缓存“已应用过”。循环检测使用当前递归栈的规范资源身份；A→B→A 仅停止循环边，继续 B/A 各自的其余有效规则。

`<style>` 的 CSS 使用其文档基础路径。inline `style` 属性不作为最后一张样式表追加，作为元素自己的声明块保留；重要性仍参与统一比较。

### 5.3 资源路径契约

新增 CSS 专用 `resolveCssResource(baseResource, reference)`，不改共用 EPUB 链接回退函数：

1. 先把 URI 的 path/query/fragment 分开，再处理路径百分号编码；不能先 decode 整个 href 再按 `#` 截断，导致文件名中的 `%23` 被当成 fragment。
2. 使用包内虚拟根和 POSIX 规则解析相对路径；先消解点段，按段解码一次并复核越根；保留 Unicode、空格、大小写。拒绝编码斜杠/反斜杠等会使路径身份含混的引用，不双重 decode `%25`。
3. `/Styles/a.css` 指包根资源；`../Styles/a.css` 相对引用文件目录。去掉 query/fragment 后查 ZIP entry；入口必须唯一、存在且可读。ZIP 同名/规范化后冲突条目记录并拒绝歧义来源，不随 entry 顺序随机选。
4. 当前范围只加载包内资源；http/https/file/data 等不在本阶段加载。缺资源、读取失败、非法路径记诊断，跳过该来源，不拿包内其他同名 CSS 替代。
5. CSS 内未来 `url(...)` 的来源路径跟随声明的 source base 保存；本阶段不因此启用内嵌字体、背景图或 CSS image layout。
6. `<base href>` / `xml:base` 不是默认当作不存在。第一阶段尚不承诺这些改变基础 URI 的机制：检测到影响当前来源的非平凡 base 时，将该来源标为 unsupported-base 并不按错误目录加载；保留原引用用于诊断。全量支持须追加具体样本与 URI 规则测试，不能混入共享链接处理。普通无这些机制的 EPUB 路径可完整覆盖。

解码优先 UTF-8（支持 BOM），不能把 UTF-8 字节直接传给 csslib 的 List<int> 接口；它当前 `_inputAsString()` 用 `String.fromCharCodes`，不是 EPUB 编码解码器。非 UTF-8 `@charset`/BOM 不静默乱码后匹配：先诊断并跳过该 CSS；如真实样本必须支持，再评估现有 charset 库，不自动新增依赖或编码迁移。

### 5.4 条件、失败和资源上限

| 项目 | 第一阶段行为 |
| --- | --- |
| media 缺省、all、screen | 激活；支持逗号 OR 的这些简单分支 |
| print | 当前屏幕阅读不激活 |
| `screen and (min-width:...)`、not/only/未知媒体特性 | 整个该分支 unsupported，不删除后面的条件当 screen；OR 中其他独立可支持分支仍可判定 |
| `@media` / import media | 保留条件 AST，按同一规则决定是否递归应用 |
| `@supports`、`@layer`、`@scope`、nesting、keyframes、@page、字体规则 | 不解释其中声明为普通规则；完整保留来源/诊断，按未支持项跳过 |
| CSS 语法错误 | 根据 parser diagnostic span 拒绝受损声明/规则；无法证明恢复边界时拒绝整个来源，不在异常路径恢复成无条件 selector |
| 循环 import | 停止当前循环边，不影响其余规则；重复引用仍按顺序实例化 |
| 超限 | 拟设每文档 import 深度 32、展开来源 1024、CSS 解码总量 8 MiB 的显式资源上限；命中时标记该文档 CSS 不完整并停止超限展开，不声明完整还原；阈值在样本测试核定 |

这些是公开支持边界，可能少应用合法但暂不支持的样式；不允许以放宽条件换取“看起来有格式”。

## 6. 选择器、逐属性级联与用户设置

### 6.1 第一阶段选择器支持清单

使用 csslib 的 Selector/SelectorGroup AST，不用正则删条件。编译为 compound selector 和 combinator 链，先做整组能力校验，再匹配。

| 语法 | 拟议支持 / 规则 |
| --- | --- |
| `p`、`*` | 支持普通 XHTML/HTML 元素和通配符；不承诺 XML 任意命名空间与大小写语义 |
| `.a`、`#id`、`p.a.b#x` | 支持；同一 compound 的所有条件必须同时满足，class 按空白 token、id/class 值区分大小写 |
| `.a .b` | 支持后代；在完整原树中搜索祖先，组合链必须回溯，不能最近一个祖先匹配后就永远停止 |
| `.a > .b` | 支持子代，必须直接父元素，不能当成任意祖先 |
| `A, B` | 支持普通 selector list；每个分支分别匹配和计 specificity，取**命中的**最高分支，不取未命中分支权重 |
| `[attr]`、`[attr="v"]`、`[attr~="v"]`、`[attr\|="v"]`、`[attr^="v"]`、`[attr$="v"]`、`[attr*="v"]` | 存在性支持无命名空间属性；值比较第一阶段明确覆盖 id/class/name/title/href/src/style/role/data-*，区分值大小写；`~=` 用 CSS 空白 token；`^=/$=/*=` 的空比较串不匹配，`~=` 空/含空白词不匹配。dir/lang/rel/type 等值语义受文档语言影响的属性及其他未列属性暂不支持值比较，不能擅自统一转小写或扩大匹配 |
| 属性 `i` / `s` 标志、命名空间 `x\|p` / `[x\|a]` | 不支持，整组拒绝；保留原语法 |
| `:root`、`:first-child`、`:last-child`、`:only-child`、`:empty` | 支持小子集，由原树计算；root 为实际 documentElement；empty 按 Selectors 3：元素/非空文本使其非空，注释不影响，空白文本也算文本；兄弟仅数元素 |
| `:nth-*`、`:*-of-type`、`:lang()`、`:not()`、`:is()`、`:where()`、`:has()` | 本阶段不支持，包括 html 库部分实现的功能；不删除参数或降成简单 class |
| `+`、`~` combinator | 本阶段不支持，留原条件并拒绝规则；资源允许后可独立扩展，不是本阶段完成条件 |
| 动态伪类、伪元素 / 生成内容 | 本阶段不应用；不能把 `p::before` 当作 `p` |
| CSS identifier escape | 仅在 csslib AST 解码与原 token 完整消费的契约测试通过后启用；否则含 escape 的整组暂不支持，不按正则截取前缀猜名称 |

“组合选择器”在此明确包含同元素复合条件、后代/子代链及逗号列表；不意味着所有 Selectors Level 4。

对于普通 selector list，如果任一分支语法无效或含本阶段不支持条件，整条规则不应用并保留诊断。对规范有效但本实现不支持的分支采取此保守策略，会少应用其他分支，但不会扩大匹配。未实现 forgiving selector list，不能照搬 `:is()` 的特殊容错。

正确的匹配算法从右向左：`matchCompound(node)` 检查全部条件；child 递归直接父；descendant 对每个候选祖先递归验证剩余**完整链**，失败后试更远祖先。例如 `.a > .b .t` 在 `.a > .b > div.b > .t` 内，最近 b 不满足 `a > b`，仍必须找到外层 b；不能因一次贪心失败而漏匹配。该逻辑可实现为几十行独立 walker，复用 DOM 父子关系，不引入新 DOM。

### 6.2 声明数据与优先级

每个声明实例保留：`property`、已验证 value、原文/span、source 文件和基础路径、rule/branch、origin、important、是否 inline、specificity `(id, class/attribute/pseudo-class, type/pseudo-element)`、stylesheet occurrence/rule/declaration 的单调顺序。规则仍保存原 selector 和 conditions。

不以 `Map<String,String>` 合并所有 CSS 后再猜来源；可以用 `Map<Property, WinningDeclaration>` 保存**比较后的结果**，但必须保留赢家的来源及被拒绝原因用于测试。第一阶段计算属性限定 `text-align`；其他声明的 AST/来源保留在会话中，不提前实现字体、长度或 shorthand 计算。

对同一元素的同一属性，按下列顺序决定：

1. 当前条件匹配、selector 匹配、属性和值在支持范围内；不合法的值不参加比较，不能覆盖早先有效值。
2. 对作者来源，important 高于 normal；相同重要性内 inline 声明高于 selector 声明；再按 `(a,b,c)` **字典序**；最后按 source order，包括同一 block 内 declaration 顺序。不用 `100*a+10*b+c`，避免 11 个 class 错压一个 id。
3. 同一 rule 多个分支命中时取最高命中 specificity，再形成声明候选；声明顺序不因 selector 分支枚举而改变。
4. `align` HTML 展示属性作为支持元素上的 presentation hint，权重为 0、在作者普通样式表之前；作者 CSS 可覆盖。不要让所有标签上的非标准 align 属性凌驾 CSS。其 `middle` 兼容值仅在该 hint 解析，不把非法 CSS `text-align:middle` 视作 center。
5. 无本节点指定值时，text-align 继承父节点的**计算值**。父规则的 important/specificity 不继承给孩子；子节点普通声明可覆盖继承值。显式 inherit 取父值；initial 取初始逻辑 start；unset 对该可继承属性等同 inherit。根节点无父时取初始值。

级联 origin 字段区分作者来源和阅读器缺省；本阶段不把 ReadConfig 数值伪装为 W3C user-origin 样式表。若未来引入真正 user/UA origin，必须另实现规范的 normal/important 来源逆序、层和回退，不能只按“用户总最后覆盖”扩展此元组。本阶段没有 animations、transitions、layers、revert/revert-layer、custom property/var() 或 `all` 的支持；这类值/声明不悄悄换成普通值。

text-align 物理值支持 left/right/center/justify；start/end 在计算结果中保留逻辑值，不能一律转 left/right。现有绘制链固定 LTR：仅在可证明水平 LTR、无 RTL/竖排约束时 adapter 把 start/end 映射 left/right；显式 dir=rtl、CSS direction:rtl、writing-mode 或含未能判定的方向覆盖时记录 unsupported-layout，不把结果宣称正确。本阶段不增加双向布局。合法值无法呈现时保留计算结果与诊断，显示走既有 LTR 兼容路径；这是显示限制，不是把作者值改写为 left。物理 left/right 仍按字面语义，不能用全局 justify 代替。

### 6.3 继承与段落落地的最小边界

`computedStyleFor(element)` 递归父节点、逐属性算值；`alignmentForBlock(block)` 取该块计算结果；`emitRange()` 只在既有 EpubParagraphMarker 写四种可呈现值。inline 子 span 的 text-align 不控制父块，body/html 继承可到达 p。图片仍按现有块/容器策略处理，不实现 float/环绕。

这个接口未来可增加 font-weight 等属性，但**本阶段不写入新样式 marker，不改 PageProvider 的 StyledSegment、TextChar 或绘制几何**。标题层级、重复标题、嵌套粗斜体、上下标、内嵌字体仍是后续任务，不能在验收中算作已修复。

### 6.4 用户历史配置：保持原语义

`lib/providers/read_config_provider.dart:129–145/367–386` 只读数值和布尔，缺 key 才用缺省；198–212/421–432 写最终值。`ReadConfig` 无“跟随作者/来源/明确覆盖”字段。保存值等于默认、不同于默认、存在 key，均不能可靠证明当初是否主动选择覆盖。

第一阶段作者 resolver 不读用户设置；计算结果经现有 adapter 进入标记。字号、fontFamily、行距、段距、缩进、页边距、全局粗斜体继续由现有配置决定；不改 key、不补写默认、不迁移全局/按书配置、不添加“跟随原书”模式。

特别是现有 enableJustify 不是无条件覆盖 EPUB 的开关：painter 对已标记的 EPUB left 不追加 justify，明确 justify 即使开关为 false 也进入既有 justify 分支。因此新旧配置均保持这个**开关适用范围**；修复后 body 的作者 justify 变得可见属于本阶段目标，不等于把旧 false 设置改成 true。若用户期望此开关无条件压过 EPUB 作者对齐，应另行设计/批准偏好语义，不能在本阶段顺带改变。

## 7. 依赖复用评估

### 7.1 已安装版本与真实能力

| 依赖 | 当前状态 | 可复用 | 项目需补充 / 不可承诺 |
| --- | --- | --- | --- |
| html 0.15.6 | pubspec 直接 `^0.15.4`，lock 0.15.6 | HTML5 document、Node/Element、parent/nodes/attributes、id/class、顺序遍历 | 不负责 CSS 样式表加载或 cascade；非完整 XML DOM |
| csslib 1.0.2 | html 的传递依赖，产品未直接 import | `parser.dart:89 parse()`、`:115 parseSelectorGroup()`；`visitor.dart` 导出的 RuleSet/Selector/Declaration/ImportDirective/MediaDirective、span、important、声明数组顺序 | 资源读取、base URL、import 循环、selector 匹配、cascade、继承、computed value 和 renderer 均需应用层完成 |
| xml / path / archive / crypto | 已有直接依赖 | OPF/container、POSIX 路径、ZIP entry、SHA256 | 不用 xml 重建正文 DOM；不把路径规范化当完整 URI 解析；不新增依赖 |

csslib `tree.dart:1004` 的 Declaration 有 important、expression、span，`DeclarationGroup:1101` 保留数组；`ImportDirective:617` 有 import/mediaQueries；`MediaDirective:711` 有条件和规则。使用 `parse`，不使用 `compile/analyze/polyfill` 改写作者内容；`Parser:168` 的 baseUrl 参数源码明确未使用，不能靠传这个参数解决相对资源。

inline style 无成熟公开“只解析 declaration list”的当前接口：可在专用 adapter 中用唯一虚拟 selector 包裹后调用 parse，验证返回恰好一个对应 RuleSet、范围完整、无越界/嵌套规则；保留原属性 source span 的偏移换算，拒绝早闭括号注入等不合法 block。不能拿前一个可解析结果而丢掉剩余输入。若此契约测试不能可靠通过，停止该方案评估，不改成正则拼 Map。

### 7.2 为什么不直接调用 html 的选择器遍历

已读本机 `html-0.15.6/lib/src/query_selector.dart`：

- `visitSelector():64` 有 descendant/child/+ /~ 分支，但后代在 simple-selector 序列上推进，不可据此证明完整 compound 链回溯正确。
- `visitPseudoClassSelector():137` 中 root 使用 localName 和 parentNode==null；文档中的 html 实际有 Document 父；empty 使用 `any(...)`，空节点列表直接 false。不能拿这些分支当 CSS 正确性的证据。
- `visitPseudoClassFunctionSelector():211` 的 nth-child 未支持 An+B，且用 `parent.nodes.indexOf()` 而非仅元素的 1 基序号；lang 仅 startsWith 且不覆盖 xml:lang。
- `visitAttributeSelector():287` 的 `~=` 只 split 普通空格；`^=/$=/*=` 未排除空比较串。
- 未支持伪类会抛出 UnimplementedError。DOM public querySelector(All) 文档也明确不完整。

因此复用 DOM 和 csslib AST，**自己补一个第 6 节限定范围的 matcher**。不用私有 `src/` API，不修补 Pub cache，不复制库 matcher；不是重新实现 CSS parser。html 的 querySelector 可以继续用于简单内部固定标签查询，但不作为作者任意 selector 的执行入口。

### 7.3 依赖和许可证决策

本轮不改 pubspec/lock。未来如批准使用 `package:csslib/parser.dart` / `visitor.dart`，应把 csslib 作为直接依赖声明，保持已核查的 1.0.2 解析结果，不随手升级全依赖。**这是声明已有运行依赖，不是引入另一个完整引擎；仍需用户明确批准依赖配置变更。** 不应偷用传递依赖 import，或为了不声明依赖而保留已证伪的正则 CSS parser。

如果“后续也绝不允许任何依赖声明调整”，则目前 html 公开 API 无法暴露完整 declaration/import AST；本阶段 CSS 正确性目标没有同等可靠的零声明替代，需缩小范围或重新确认，不能假称已满足。

本地 csslib LICENSE 为 Dart 项目 BSD 三条款文本；本项目已有 THIRD_PARTY_NOTICES/LICENSE 流程，实施时复核分发署名。这里仅设计使用 API，不复制外部实现。没有充分理由增加新包、原生库、CSS 引擎或更换阅读引擎。

## 8. 拟议修改文件、类与函数清单（本轮未改）

| 文件 | 拟议最小改动 |
| --- | --- |
| `lib/model/local_book/epub_document_context.dart`（拟新增） | EpubDocumentContext / EpubDocumentRange；一次解析、节点索引、范围和过滤后的发射视图 |
| `lib/model/local_book/epub_style_resolver.dart`（拟新增） | EpubStyleResolver、StyleSource/DeclarationCandidate/ComputedAuthorStyle；CSS resource loader、有限 selector compiler/matcher 和逐属性比较；不建通用浏览器引擎 |
| `lib/model/local_book/epub_parser.dart` | parse 建 parse-session；TOC/spine 路径传 context/range；替换 `_htmlRangeToPlainText` 的字符串裁剪；`_htmlToPlainText` 接收原树范围；移出/替换原 resolver；按第 10 节生成一致的缓存快照和元数据 |
| `lib/model/local_book/local_book_reader_service.dart` | EPUB 分支取得新缓存快照后再切片/找 anchor；getChaptersFromDb/saveChaptersToDb 的 EPUB 目录核对；同源同拓扑的缓存更新禁止走 TXT startByte 猜测迁书签；保留 TXT 原路径 |
| 同文件 ChapterInfo / `epub_parser.dart` 的结果接口 | 可选 EPUB 文档范围身份、generation、章节序号；TXT 构造兼容默认 null；结果接口跨 isolate 仅传可序列化元数据，不传 DOM |
| `lib/ui/reader/read_page.dart` | 仅 EPUB 初始化/读取的 generation 握手、旧请求丢弃与重新取得章节；第 10 节规定的精确定位兼容。不得扩展为分页或偏好重构 |
| `lib/ui/reader/provider/chapter_provider.dart`（仅必要接口） | 为第10节偏移兼容开放现有定位文本的纯投影接口，使测试/兼容层复用同一规则；不改变 `_splitParagraphs` 偏移语义或 paginate/测量/绘制算法。若不能只抽取接口，先报告范围 |
| `pubspec.yaml` / `pubspec.lock`（需批准） | 直接声明已有 csslib，并按未来代码交付同步版本；本轮保持原样 |
| EPUB 专项测试（未来新增/扩展） | 文档范围、样式源顺序、selector/cascade、缓存一致性；复用第 11 节已有用例，不为文档设计实际写测试 |
| 未来版本记录 | 真正实施时按 VERSIONING 更新版本、CHANGELOG/WORK_LOG；本文不预先占用下个版本号 |

默认不改 `epub_content_marker.dart` 的协议、不改 `chapter_provider.dart` 的排版算法、不改 painter、read_view、字体加载、ReadConfig/provider、数据库 schema、TXT/在线业务。若验证证明必须改这些边界才能完成第一阶段，先报告具体调用和原因，再审范围。

## 9. 修改前后数据流

当前：

```mermaid
flowchart TD
  A[EPUB ZIP 全部 CSS] --> B[全书规则列表]
  C[XHTML] --> D[style 统一追加]
  B --> D
  C --> E[清洗后 body.innerHtml]
  E --> F[按 outerHtml 字符串截取]
  F --> G[只带部分 id 的新 body 再解析]
  D --> H[alignmentFor 简化匹配]
  G --> H
  H --> I[文本和对齐/链接/anchor标记]
  I --> J[缓存 txt 与目录偏移]
  J --> K[PageProvider 与 Painter]
```

拟议：

```mermaid
flowchart TD
  A[EPUB 包与现有 TOC/spine] --> B[按 XHTML 路径建立 DocumentContext]
  B --> C[完整原树和节点边界索引]
  B --> D[按文档顺序 link/style]
  D --> E[按各资源 base 展开合法 import]
  E --> F[每文档规则实例和声明来源]
  C --> G[有限 selector 与逐属性级联/继承]
  F --> G
  C --> H[TOC 半开范围视图]
  G --> I[原树范围发射器]
  H --> I
  I --> J[既有标记协议和文档路径 anchor]
  J --> K[缓存快照/目录一致性与定位兼容检查]
  K --> L[既有 PageProvider/Painter 和用户设置]
```

一章跨两文档时，D→I 各走各自上下文；只在 J 汇合已经完成各自样式计算的片段。原 DOM/AST 不进入 DB，也不要求分页器理解 CSS。

## 10. 缓存、进度、anchor 与书签兼容

### 10.1 不可回避的坐标变化

现有缓存版本为 11，meta 只有 version/sourceSize/sourceModified/imageCount。即使仍用同样 marker 协议，`left` 与 `justify` 长度不同，整书后续章节 start/end 会变化。`PageProvider._splitParagraphs():459–463` 的 textOffset/sourceOffset 还计入 block marker 长度；书签 `pagePos='offset:...'` 来自 `ReadPage:3652` 的当前页 startOffset。不能把它当作与 marker 无关的纯文本 offset。

读书进度另外存 `durChapterIndex/durChapterPos`；后者在 `ReadPage:2423` 作为页码恢复，临时进度 chapterPos 也如此。新格式不应把这些历史字段重解释为字符偏移。书签也有历史百分比、`#chapter=i` URL 和当前以 chapterName 作为 URL 的混合形态；`_jumpToBookmark():3677` 按章名查找，重复章名是既有局限，不借本阶段全面迁移书签模型。

### 10.2 最小持久化方案

不改正文 marker 协议、不存 DOM、不改 DB schema；未来**提升 EPUB cacheVersion**，新增 meta 字段兼容解析旧 meta：

| 新字段（拟议） | 用途 |
| --- | --- |
| generation / contentSha256 | 识别一次生成的正文快照，并发现 txt/meta 不成对 |
| source fingerprint | 保留 size/mtime；新代可补 sourceSha256，识别同源升级，复用已有 crypto |
| chapters[] | 章节序号、范围 key、title/level/parentId/isVolume、start/end；是可重建目录，不是阅读进度 |
| chapter range key | TOC/spine 来源及有序的 `(documentPath,startFragment,endFragment)`，不用文本长度作身份；重复项再含现有条目序号 |
| compatibility 信息（必要时） | 仅记录本次精确旧→新偏移映射和已验证条件/旧 generation，供一次升级核对；不是模糊全文重定位系统 |

旧字段仍能读取；缺新增字段的版本 11 缓存不直接被当成新格式有效。只在用户实际打开/读取该 EPUB 时重建，不扫描全书库或删除其他缓存。旧 EPUB 源文件、图片资源路径、数据库书籍 ID、bookUrl、已有书签和阅读记录保持其业务身份。

### 10.3 读取和发布一致性

拟新增返回契约 `EpubCacheSnapshot`：同一次读取获得 generation、正文、该正文的 chapters 元数据。现有 ensureCache 可保留兼容入口，但 service 需要取得这个快照，不能只 await void 后继续信任旧 offsets。

1. 在同书解析锁内先准备新正文/目录/meta 临时文件，校验区间合法、hash、范围身份和升级条件。旧已提交 txt/meta 以独立旧代副本保留至目录/定位事务完成；兼容映射和原值证据在发布前持久化到新 meta/临时材料，不能只放内存，否则进程中断会失去旧offset转换依据。
2. 发布时正文和 meta 分别使用同目录临时文件替换，meta 最后发布。**两个文件不是一个原子事务**：读取必须校验配对 generation/hash，任何失败不消费半成品；从已配对旧代副本恢复，或重建后取得新快照。Windows 替换失败保留旧数据，不做先删目录再重建；跨进程读取仍需相同的配对校验。
3. DB 目录是派生索引。取得有效 snapshot 时比较 DB 的章节序列/偏移与 snapshot，不只检查 cacheVersion。不同则用现有 DB transaction 更新目录；重启后即使 meta 有效也做核对，因此“文件已发布、DB 未更新”的中断可恢复。禁止把 DB 与文件操作宣称为跨介质原子提交。
4. `getChaptersFromDb()` 的 EPUB 路径返回与 snapshot 同代的 ChapterInfo；`_readEpubChapter()` / `findEpubAnchorChapter()` 校验传入 generation。仅在验证的稳定范围 key 下映射至新目录，无法证明则返回明确的目录需刷新结果，由 ReadPage 重新取得一次章节，禁止用旧 substring 或循环重试。
5. ReadPage 在确认新快照时清空该书旧的分页、章节内容和搜索位置内存缓存，取消/丢弃旧 generation 的预加载结果。只加 EPUB generation 握手，不重写通用分页缓存。TXT/在线缓存键和 DB CacheDao 数据不清空。
6. 同进程多入口和 isolate 不可仅依赖现有静态 `_cacheBuilds`（isolate 各自独立）；初始化 worker 生成结果与 service 重建必须串行交接，调用方等待同一有效快照。若实际调用仍能并行写同一书，则先统一 EPUB 缓存构建入口，未证明之前不得上线；不扩大为全应用任务调度重构。

### 10.4 旧目录、书签和阅读位置的升级规则

**首选受控路径：源文件未变、TOC/spine 章节序列未变，输出文字/段落/图片/链接目标序列相同，仅上下文/CSS 结果改变。**

- 通过源指纹、旧 DB 有序的 title/level/parentId/isVolume、旧缓存逐章内容/anchor 序列与新范围计划交叉证明；不能仅靠相同章名，尤其重复章名。旧 meta 没有范围 key 时此证明是升级前置条件，新代才有稳定 key。
- 同一序号对应同一范围时，更新目录 start/end，但保留章节序号、chapterUrl、标题、进度和书签内容。**禁止调用当前按旧 startByte 搜索新目录的 EPUB 迁移策略**，否则新章恰好有相同整数偏移也可能误迁。TXT 仍保留其原有按字节重扫规则。
- 对旧 `offset:` 书签，必须在其实际坐标流中做确定映射：使用与 `_prepareChapterContent()`、`parseStyledContent()`、anchor 去除及 `_splitParagraphs()` 相同的投影；链接/anchor 去除、段落标记保留、trim 等步骤不能省略。先断言两代可见块 payload、图片与块顺序一致，再只把改变的 marker token 长度转换成分段单调位移；落在可见文本处保留该块内字符位置。新增的公开纯函数仅用于共用现有投影规则，不另造一份“近似分页文本”。
- 映射验证同一原字符/块/anchor 后，未来可在目录更新的 DB transaction 中对确实需要变化的 `pagePos` 精确更新，其他字段不变；更新前比对原行未被并发修改，并保留原值及本次映射证据。已更新目录与书签必须一起提交，不允许崩溃后重复加位移。**这是需批准的定位兼容更新，不是本轮执行的数据迁移。** 如不批准此类精确更新，应先停在解析验证，不能声称旧 offset 自动兼容。
- 历史百分比/页码字段不改语义；在相同可见块、相同布局设置下，本阶段对齐本身不改变当前 paginator 的字符宽度/行高/折行，预期页数不变，但须实测图片、段落边界和替换规则后确认。会话内可利用旧页当前字符位置映射；跨会话仅有旧页码时不能承诺精确原字符，保留既有页码恢复及合法边界检查，不批量重写阅读进度。
- 全局/按书正文替换规则可能影响投影，测试必须覆盖。若旧书签对应的规则历史不可知、正文归一化/TOC 范围确实改变、旧缓存缺失或源文件已变，**不能猜测映射、更不能误用 TXT startByte 迁移**。保留记录与可用旧快照，对该异常升级停止自动替换并报告需确认的影响；不为了通过验收删书签、重置章节或模糊搜索搬迁。

此停止条件不把旧错误排版定义为正确：新解析必须通过原文语义测试，但是否能对已有进度无损部署是另一项门槛。若真实样本必须同时大改文本分块/标题/定位模型才能通过，则停止第一阶段发布设计，单列第二阶段定位方案和成本。

### 10.5 197 个链接与其他阅读模式

保留现有 `EpubAnchorMarker` / `EpubLinkMarker` 编码及 documentPath，更新后重新生成 marker 的**位置**，不改目标。197 条回归比较 href→规范 target、目标章节语义/非空目标行、点击/返回及高亮恢复；页码/行号是当前布局产物，不能硬套旧数字为永恒答案。body anchor 不得出现在前一章范围尾部，连续空 anchor 不能丢。

TXT 与在线仍走原先 readChapterContent/BookContentService 路径；新 DOM/CSS 模块只由 EpubParser 引入。当前字号、缩进、行距和正文替换规则保持配置读取和适用范围；不对书籍缓存全目录做删除或迁移。

## 11. 测试设计矩阵（本轮未执行）

所有 parse/缓存测试在 `build/` 下独立工作区与测试 DB 中运行；现有测试 `PathUtils.init()` 取 cwd，不能直接在真实资料库目录运行有写入副作用的样本 probe。实书只读来源，复制或解压到隔离区；不提交原书内容。每个用例必须断言语义结果和来源，不以“无异常/进程退出 0”代替正确性。

### 11.1 文档、作用域和资源

| ID | 输入 | 预期和通过判据 | 复用情况 |
| --- | --- | --- | --- |
| D1 实书 body | 《大数据时代》原 SHA256 `98fb6c011cb114a0dfd5910276322f4b982cca55490e05c333756832531d8799`；part0023 body.calibre、stylesheet.css `.calibre{text-align:justify}` | body 属性仍在原树；p 的 computed=justify 且 inheritedFrom 指向 body；输出 block/分页行=justify；对照原 XHTML/CSS，纯中文最终字距限制单独注明 | 复用上一轮 structure/trace/layout probe；新加语义断言 |
| D2 html/body/祖先 | html class=root→body class=book style=right→section.outer→div→p#start，前有 sibling，后有 p#end | `[start,end)` 仅选中目标正文，祖先 parent 链原样；body inline/祖先规则生效；end 不输出；祖先 id 不重复发射 | 扩展 epub_parser_test 包构造 |
| D3 范围边界 | start/end 为 body、同节点、嵌套、跨容器、逆序、缺失；重复 outerHtml 的两个不同节点 | body→body 空；start 包含/end 排除；不因重复字符串错切；无隐式整文档重复；缺失规则与第 4 节一致并有诊断 | 复用 epub_archive_xml_contract_test 的 TOC/spine fixtures，新断言 |
| D4 跨 spine | TOC 一章含 A 尾部+B 全部+C 前缀，各 body/style 不同 | 每片各继承本身 body；顺序与范围正确；下一章 C anchor 不落前章；统计可见节点/目标无丢失或重复 | 复用 epub_html_link_compatibility_test 跨文档切片 |
| D5 结构过滤 | hidden/style/注释/空白文本夹在 sibling 间；range 从第二段开始 | selector 用原树；first/last/empty 不因过滤或切片改变；过滤内容不显示 | 新增 context/matcher 单测 |
| D6 链接跨界 | `<a href="#f"><span id="s">文字</span>…`，范围从 s 开始或中途结束；连续空 anchor | 选中内容保同一 link target；open/close 平衡；不重发祖先 anchor；范围外文字不出现 | 复用 epub_content_marker_test、page_provider_format_test 连续 anchor 用例 |
| S1 B/C 隔离 | B link base+b，C link base+c；b.css `.scope{center}`，c.css `.scope{right}`；另放未引用 rogue.css | B=center、C=right；交换 ZIP entry 顺序或先读 C 再 B 不变；删 C link 后 C 不获得 c.css；同名 class/id 不串书 | 复用 build/epub-reference-qa/make_fixture.py 的设计，正式化必要 fixture |
| S2 文档顺序 | link a:left → style:center → link b:right；调换最后两者 | 相同 specificity 时分别 right / center；trace 的来源顺序等于 DOM 顺序 | 新增来源单测 |
| S3 import 顺序 | a.css 中 import x:center 后 p:right；下一个文档 style:left；import 置于普通规则后另做对照 | a 内 right 胜 x，后置 style left 胜 a；非法后置 import 不执行；嵌套 import 顺序可逐声明核对 | 新增 loader/cascade 单测 |
| S4 重复与循环 | link A → B → A；A import B，B import A | 第三次 A 仍有 source order；循环边诊断、有限终止；本文件后续普通规则仍生效，不能以全局 visited 去重 | 新增 loader 单测 |
| S5 路径 | XHTML 在 Text/，CSS 在 Styles/，import 在 Styles/sub/；%23、%20、%25、query、大小写、越根、编码分隔符 | 逐条核对 ZIP 精确 entry；base 来自当前 CSS；只 decode 一次；越根/歧义/外部失败只跳该来源，不读同名文件 | 复用 archive_xml_contract 和 html_link 路径 fixture，CSS 新断言 |
| S6 条件/异常 | print、screen、screen and未知特性、media OR、@supports/@layer、缺文件、损坏 CSS、超限、base/xml:base | 支持分支按表生效；未知限定完整保留并跳过；没有 print/unknown 内部声明泄漏；日志原因可定位 source/span | 新增；不能只断言不崩溃 |
| S7 编码/样式集 | UTF-8 中文类/BOM、非 UTF-8声明；无 title、首选 title、alternate、disabled | UTF-8 名称匹配无乱码；不支持编码诊断；只有选定可用样式集参加级联 | 复用 BOM fixture 并扩展 CSS |
| S8 活跃样式来源 | template内style、隐藏容器内style、script文本中的假link、noscript资源 | template/script不激活；hidden容器不使真实style失效；noscript按已声明限制诊断；源过滤不等于正文过滤 | 新增来源收集测试 |

### 11.2 selector、级联和输出

| ID | 输入 | 预期和通过判据 | 复用情况 |
| --- | --- | --- | --- |
| M1 基础/复合 | `p.a.b#x` 对四个仅差一个条件的节点；同 class 不同 tag | 仅全部条件满足者匹配；specificity=(1,2,1) | 新增 resolver 单测 |
| M2 后代/子代 | `.parent > .child` 对直接/深层 child；`.a > .b .t` 的嵌套 b 回溯例 | child 只命中直接孩子；descendant 保祖先完整链回溯 | 上轮合成样本设计可复用 |
| M3 属性 | 无属性、caption值、其它值，7种运算符；tab分词、空字符串、大小写敏感值 | 未匹配属性不泄漏；空前后缀不命中；`~=` 支持 CSS 空白；按属性契约核对大小写 | 上轮属性 probe 仅诊断，需新增正确期望 |
| M4 伪类 | html根、空p、含空白p、注释p、三 sibling；nth/is/unknown/伪元素 | 支持子集按原树判断；unsupported 整组拒绝并保原条件；`p,.x:unknown` 不退成 p | 新增；不能复用 html 当前错误行为为期望 |
| M5 列表/无效 | `#missing,.a` 命中 a；无效分支、escape、带属性 i 标志 | 只使用命中 a 的权重；完整能力校验先于匹配；不宽化有效分支 | 新增 AST 契约 |
| C1 specificity | 一个 #id 对 11 个 class，另做同元组先后规则 | id 获胜；同元组后出现有效声明获胜；不是十进制加权 | 新增 |
| C2 important | stylesheet right!important 对 inline left；两者 important；同块 important后普通 | 分别 right、inline值、important保留；来源/重要性字段正确 | 复用上轮 fixture，改为规范结果断言 |
| C3 声明顺序/合法值 | `left;right`、`right;bogus`、`right!important;left`、伪造inline提前闭括号 | right、right、right；无效inline不能注入另规则；不是第一条正则命中 | 新增 parser adapter/cascade |
| C4 继承 | body justify!important，p无规则，p普通left，p inherit/initial/unset；html/body分层 | 无规则继承justify；p普通left胜继承；inherit/unset=justify；LTR initial=start→left；父important不传优先级 | D1/D2扩展 |
| C5 hint与块归属 | p align=right，CSS p=center；p=center且第一个span=text-align:right | 两段均center；hint不压作者CSS，inline span不决定块对齐 | 新增 emission断言 |
| C6 逻辑方向 | LTR start/end；dir=rtl/vertical或未知方向覆盖 | LTR映射明确；其他保留逻辑值和unsupported-layout，不宣称实现RTL、不错误“start永远left” | 新增；不做新双向排版 |
| V1 真实效果 | 主书 part0013/part0023 与参考文献，固定字体、视口、配置；段/图片/脚注链 | computed来源→marker→TextLine→少量图像一致；center/right几何正确；中文justify缺口和粗斜/标题缺口明确保留，不以“接近截图”擅改字号 | 复用上轮3张Thorium代表图及layout probe；最多少量本项目输出图 |

### 11.3 定位、缓存和兼容性

| ID | 输入 | 预期和通过判据 | 复用情况 |
| --- | --- | --- | --- |
| L1 实书197链接 | 原197个href、同一主书hash，新生成缓存和目录 | 197/197规范目标匹配并定位非空正确目标行，目标片段文字/章节一致；高亮结束恢复；body anchor不归前章；不硬锁旧页数 | `build/epub-layout-qa/workspace/probes/actual_epub_probe_test.dart` 与 evidence/actual-epub-regression.json |
| L2 html回退 | .html缺失但.xhtml存在、两者均存在、错目录、错fragment、百分号路径 | 维持已修复的精确目标优先和回退范围，绝不跨目录猜测；未改函数也必须跑 | `test/local_book/epub_html_link_compatibility_test.dart` |
| K1 v11升级 | 旧txt/meta+DB目录+多章+三种bookmark；left→justify，后章偏移漂移 | 新目录区间匹配新正文；同章身份不变；不按碰巧相同start迁错章；offset定位仍指原字符；其它书/原EPUB字节不变 | 扩展 html_link 版本10升级用例及 bookmark_rescan_alignment_test（后者现只测TXT） |
| K2 generation | 准备新txt后/新meta后/DB事务前后中断；并发ensureCache/anchor/预读；旧ChapterInfo | 不读半成品、旧偏移不切新正文；重开可核对DB；旧请求不回填；失败保留已验证旧快照或明确失败，不循环重建 | 新增故障注入契约，不能只测happy path |
| K3 投影/书签 | 先left后justify、links/anchors、trim、多段、图片、正文替换规则、老百分比与重复章名 | 精确映射符合实际坐标流；offset只改变必需位移；百分比/页码不重解释；无法证明时停止兼容更新而非猜章 | 复用 epub_content_marker、bookmark_controller、read_page相关用例，补升级场景 |
| K4 异常旧数据 | 源已改、旧缓存丢失、无指纹、TOC/可见块改变、并发改书签 | 不批量删除/重置，不使用TXT迁移策略；给出确切无法证明项，按第10节停止自动升级 | 新增service测试 |
| P1 配置语义 | 缺key、显式默认值、显式不同值；全局/按书；enableJustify双态、font/size/lineHeight/indent/padding | 存储键和值不变；相同显式参数仍参与现有排版；作者对齐修复按第6.4节适用范围；不能把等于默认判为无偏好 | `test/reader/read_config_test.dart`、`test/providers/read_config_provider_appearance_test.dart`，补EPUB矩阵 |
| P2 TXT/在线 | TXT章节和在线返回正文，含普通粗斜标记/空行/图片；相同ReadConfig | 不创建EPUB context；正文、目录、定位和缓存行为与原逻辑相同；测试副本数据一致 | txt_parser_test、chapter_provider_source_lookup_test、web_service_reader_service_test |
| P3 章节/翻页 | 真实4书逐章、前后章、卷标题跳过、连续翻页；图片前后、脚注和参考文献 | 无丢段/重复拼接/串样式；anchor归属与范围计划一致；分页与进度合法；现有不支持样式不冒充修复 | page_provider_format_test、epub_image_test、read_view_link_test、epub_link_feedback/highlight、text_page_painter_test |

未来代码发布验证还需完整 `flutter test`、`dart analyze lib --fatal-infos` 和 Windows Release 构建，按版本规范执行；本轮不运行它们。旧的“4书131正文→129章、1825受控页、71相关回归、197链接、全量1347/5”等均为上轮/现版本已有记录，**不是本轮重新通过的结果**。

## 12. 回归风险与技术限制

| 风险 | 约束 / 停止条件 |
| --- | --- |
| 原DOM恢复改变旧错误切片 | 正确结果以原文为准；若影响已有可见块和定位，先列受影响书/范围，不夹带模糊迁移 |
| CSS支持不全 | 明确名单、原条件和诊断；未知整组拒绝；不声称所有EPUB还原 |
| html/csslib历史限制 | 固定版本契约测试；错误边界不能验证时缩小支持，不能直接信任库API名字 |
| 旧书签混合坐标 | 区分全书缓存偏移、分页投影偏移、页码、百分比；无法证明精确转换不更新记录 |
| 缓存并发/中断 | 快照一致性、DB目录核对、旧请求拒绝是上线门槛；不能只加version |
| 原有用户设置与作者样式冲突 | 本阶段不解释历史意图，不扩大开关适用范围；精细用户覆盖策略另议 |
| 字体/标题/行内格式 | 原树仍有信息，但既有文本输出不能承载全部；后续block/run设计单独审阅 |
| CJK/RTL/竖排/复杂图片和表格 | 不改现有绘制几何；报告限制，不能为截图强制统一字体、缩进、对齐 |
| 范围扩大 | 若要求完整CSS、XML命名空间、复杂回流、任意旧进度精确恢复才算完成，超出本方案；暂停并重新评估，不开始重构 |

## 13. 分步实施计划与每步验收标准

以下步骤需明确批准后开始，每个实际代码交付按 VERSIONING 递增版本/build，不能以“只做基础设施”为由跳过。

| 步骤 | 工作 | 完成标准 / 不能越过的门槛 |
| --- | --- | --- |
| 0 批准边界 | 确认第14节决策、重新核对HEAD/数据基线 | 允许的依赖和定位配套明确；未批准不改产品 |
| 1 解析契约 | 验证csslib原文/span/important/import AST与inline adapter；实现小范围selector compiler/matcher | M1–M5、C1–C4、编码/错误边界独立断言正确；不能只通过编译 |
| 2 文档与样式 | 建context/range，按link/style/import加载每文档规则，计算text-align | D1–D6、S1–S7通过；B/C隔离、body继承、父子选择器有正确来源证据 |
| 3 接既有标记 | emitRange对接原图片/链接/anchor/段落协议 | 正文/范围清单可对照；C5/C6和197链接通过；不改字体/标题/上下标、分页/绘制算法 |
| 4 缓存与定位 | 实现快照握手、meta增量字段、同源目录和精确offset兼容 | K1–K4；模拟中断/并发不会错切；特殊旧数据无猜测迁移；不满足则不发布到用户资料库 |
| 5 回归与验收材料 | P1–P3、全量/分析/Windows构建，固定条件少量视觉证据 | 正确性、兼容性、已知显示限制分列；用户数据保护清单一致；按后续授权再生成候选，正式dist仍须另行确认 |

步骤 1–3 可在隔离环境内验证，不先把未满足步骤4的解析结果放进真实缓存。若步骤4所需变更超出表列文件边界，停止并提交新的范围评估。

## 14. 预估工作量与需要确认的事项

按当前已核查架构、由熟悉项目的开发者实施估算，不是交付时间保证：

| 工作 | 预估 |
| --- | --- |
| 解析器契约、有限selector/cascade | 2–3 人日 |
| 原树范围、资源作用域和发射接入 | 2–3 人日 |
| 缓存快照/目录/旧offset兼容 | 2–3 人日，风险最高 |
| 实书、回归、故障注入与交付验证 | 2–3 人日 |
| 合计 | 约 8–12 人日；不含完整CSS、字体/绘制重构或异常旧数据的新定位体系 |

请审阅的决策项：

1. 是否批准“上下文 + 文档CSS + 有限selector/cascade + 现有text-align落地”的第一阶段范围；明确不包含标题/粗斜/上下标/内嵌字体完成效果。
2. 是否允许未来把当前已安装的 csslib 1.0.2 声明为直接依赖，保持锁定行为、核对许可证；本轮不改依赖。
3. 是否允许为安全上线配套更新可重建缓存 meta/version、目录偏移，并在严格证明后精确更新受影响的旧书签 offset；不修改偏好、不变DB schema、不重解释进度页码。
4. 是否接受未知CSS条件不应用、少量复杂base/namespace/方向限制，以及旧数据无法证明兼容时停止该升级并另报的边界。若要求无条件完整还原或所有历史定位精确恢复，需要另立方案。

**架构结论**：当前架构足够实施本阶段有限修复，不需要整体重构；但不能把 resolver 的局部替换当成完整 EPUB 排版能力。保留 DOM 上下文和声明来源是后续能力的必要基础。完成本文、本地提交和 Bundle 后停止，等待用户明确批准。

## 15. 源码引用、证据索引与本轮核验

### 15.1 本地可复核入口

- [上一轮研究报告](E:/AI/AiCoding/legado_windows/docs/EPUB_REFERENCE_RESEARCH_STATUS_2026-11-06.md)
- [上一轮固定源码证据](E:/AI/AiCoding/legado_windows/docs/EPUB_REFERENCE_RESEARCH_EVIDENCE_2026-11-06.json)
- [真实排版调查](E:/AI/AiCoding/legado_windows/docs/EPUB_LAYOUT_INVESTIGATION_2026-11-06.md)
- [EPUB parser](E:/AI/AiCoding/legado_windows/lib/model/local_book/epub_parser.dart:619)
- [缓存与章节服务](E:/AI/AiCoding/legado_windows/lib/model/local_book/local_book_reader_service.dart:176)
- [分页坐标](E:/AI/AiCoding/legado_windows/lib/ui/reader/provider/chapter_provider.dart:439)
- [用户设置与绘制边界](E:/AI/AiCoding/legado_windows/lib/ui/reader/painter/text_page_painter.dart:241)
- [已安装 html 选择器源码](C:/Users/yao/AppData/Local/Pub/Cache/hosted/pub.flutter-io.cn/html-0.15.6/lib/src/query_selector.dart:64)
- [已安装 csslib parser](C:/Users/yao/AppData/Local/Pub/Cache/hosted/pub.flutter-io.cn/csslib-1.0.2/lib/parser.dart:89)
- [csslib AST](C:/Users/yao/AppData/Local/Pub/Cache/hosted/pub.flutter-io.cn/csslib-1.0.2/lib/src/tree.dart:1004)

W3C 规范身份（本轮联网正文读取失败，非新增下载证据）：`https://www.w3.org/TR/css-cascade-3/`、`https://www.w3.org/TR/selectors-3/`、`https://www.w3.org/TR/CSS22/cascade.html`。实施时若解析边界存在规范疑义，针对疑点核实，不重新下载成熟阅读器全仓。

### 15.2 固定文件摘要

| 文件 | SHA256 |
| --- | --- |
| 上轮 REFERENCE_RESEARCH_STATUS | `d12b72bd92812f9ecd201d15fb6bd7f5ad05e2b8d75e17f44ea8bd5fa0ec790b` |
| 上轮 REFERENCE_RESEARCH_EVIDENCE | `1f2e98e9d683419282677de1553faf3fba8ba7ff74b81bb5ab095598239c5ddf` |
| epub_parser.dart | `6c9713cfb53fe08db317cdfea0f102a5376988c385fcb5964eba63e88cdcab09` |
| local_book_reader_service.dart | `b3520953042bb38703d76914b5633706cd0d8b70ab0eb65631f12e930f301608` |
| chapter_provider.dart | `c0414ab3f7634e718dd1fd088001e0307df249b1ffccd61e5958c467b913e4d9` |
| pubspec.yaml | `9fe83f3d61ae7349b683e1d7d6ec114a268a2c216229aa7fd4b48155f63e5d44` |
| pubspec.lock | `73ae3321f9d7b1b64d55950226c12aa80a21bb950a0776c54dd26378f3ed4708` |
| app_version.dart | `facd2f28e4b6a33d53a24a5671dd82b38e43154d36acdbf453f0aeb280d65ac2` |
| html query_selector.dart | `b9bfd1255ab7f254e5a6e832f3fb05c0700fa8ca8e1d822cd664671c65c9f45d` |
| csslib parser.dart | `e3eb8d662d3701811d46dea638fe069da40b02f9799f13c9fd7d8fb2833269c6` |
| csslib src/tree.dart | `6858e54e3b1bbd896ce85bf978608f3a4100b3cf26952868f054b32c14a422c9` |

csslib lock 包摘要 `09bad715f418841f976c77db72d5398dc1253c21fb9c0c7f0b0b985860b2d58e`，html lock 包摘要 `6d1264f2dffa1b1101c25a91dff0dc2daee4c18e87cd8538729773c073dbf602`。本轮未修改 Pub cache。

### 15.3 本轮交付核验边界

执行文档 UTF-8 检查、引用路径/关键符号检查、git diff whitespace 和文件白名单检查；复核产品文件/受保护文件哈希。仅暂存本文，中文本地提交；提交后的完整历史 Bundle 放 `build/local-backups/`，执行 `git bundle verify`、核对包含当前 HEAD 并计算 SHA256。提交号、Bundle 路径和校验值随最终交付消息提供，避免为把自身提交号写进本文而反复 amend。

本轮无产品功能测试、静态分析、Release、候选包或正式版更新；这些没有被“文档检查通过”替代。用户数据、阅读进度、书籍缓存、原有未跟踪文件和 `dist/` 不属于本轮写入范围。
