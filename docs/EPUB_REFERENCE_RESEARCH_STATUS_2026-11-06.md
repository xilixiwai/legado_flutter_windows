# EPUB 成熟阅读器源码研究与当前架构评估

日期：2026-11-06。产品基线：`dbfbe8ae95cb2c210097d84eefbe3a0db5033bf2`，`master`，`1.0.77+173`。**本阶段完成研究，不实施产品修复。** 最新用户要求取代早期“研究后立即修复”的安排；产品代码、正式测试、依赖、版本和缓存格式均不变。

**结论：现有 Flutter 架构可通过有限扩展支持基本 EPUB 排版，但当前“字符串标记＋全局参数”模型不足以保留格式。** 需要文档作用域、DOM 上下文、计算样式和 block/run 数据贯通，并让分页、绘制、点击共用几何结果。不是几个格式 bool 就能解决，也没有证据要求现在更换整个引擎。完整 CSS、复杂表格、浮动环绕、竖排应另行评估。

本报告补充 [真实文件调查](EPUB_LAYOUT_INVESTIGATION_2026-11-06.md) 和 [原结构证据](EPUB_LAYOUT_EVIDENCE_2026-11-06.json)。旧草稿的网络阻塞状态已过时：官方 HTTPS 后来恢复，固定源码已下载并阅读。本轮增加实际 Thorium 对照与合成样本；不把合成问题说成四本真实书都已复现。

## 1. 固定版本与证据定位

所有外部源码在 `build/epub-reference-qa/research/`，不提交 Git。来源 URL、ZIP 大小/SHA256、关键文件 SHA256、函数与行号见 [证据索引](EPUB_REFERENCE_RESEARCH_EVIDENCE_2026-11-06.json)。下文路径相对于各根，T/N/S/R/K/B/C/L 是明确的路径缩写。

2026-11-26 定位补充：上段记录的是研究时的原位置；重新归并后，选定的 20 份研究源码和许可证位于当前开发树的 `build/retained-archive/2026-11-13/reference-sources.tar.xz`，按 [归并与恢复索引](ARCHIVE_RETENTION_2026-11-26.md) 校验并单文件恢复。包内 KOReader Git 存储仅为 partial/promisor 元数据，不能据此认为原外部源码树全部保留或可完整离线恢复；本报告的固定版本与原证据哈希继续保留。

| 缩写 | 仓库与固定版本 | research 下源码根 |
| --- | --- | --- |
| T | edrlab/thorium-reader **v3.5.1**，`137e8901196bc47173580856105fe78b40473570` | `edrlab__thorium-reader-v3.5.1/files/` |
| N | T 实际 vendored navigator | `T/src/r2-xxx-js/r2-navigator-js/` |
| S | T 实际 vendored shared | `T/src/r2-xxx-js/r2-shared-js/` |
| R | readium/css `803fea474b3c01ff26f1a93bc9568a02e1ad2b7d` | `readium__css/files/` |
| K | koreader/koreader `b81b1576590b13445f6611d2e5a462455b97d917` | `koreader__koreader/files/` |
| B | koreader/koreader-base `1c9682506757d5fd30cfa01c5698929dcc35340f` | `koreader__koreader-base/files/` |
| C | koreader/crengine `f335f7a97e240f505bb8a0dfb721fcb7912a7824` | `koreader__crengine-pinned/files/` |
| L | 本项目 `dbfbe8ae95cb2c210097d84eefbe3a0db5033bf2` | 项目根 |

K、B 的依赖不是任意主干：已用 `git ls-tree` 核实 K 的 base gitlink 为 B，B 的 `thirdparty/kpvcrlib/crengine` gitlink 为 C。K 是固定开发快照，未运行对应二进制。T 的 annotated v3.5.1 tag 解引用到137e；package.json为3.5.1，package-lock锁定Electron41.10.7，没有从运行进程核实Chromium内部版本。

T `tsconfig.json:70` 起将 `@r2-*` 指向仓库内源码；旁边 `.md` 记载 edrlab fork来源：navigator `01a5d14e44b2daab78ea16270b35a2fe9c36490a`、shared `7290c47baddc2a8e2cabb17b8d00dcfc274f403a`、streamer `97b8a0967d514f95228cb909a6764416fa4cea11`。**本报告以T实际文件为准，不用独立readium主干代替。**

T `src/resources/ReadiumCSS/README.md:5` 标注历史来源 `1c92824bdaa7ee37b1ce912336bf45a4c9729cb5`/PR80，随包文件有后续改动；实际行为引用T的CSS，R仅作独立设计参考。先前下载的Thorium3.6.0-beta.1、独立crengine主干不作为运行版依据，尤其lvrend.cpp已重新按C核对。

## 2. Thorium 3.5.1：实际调用链

```mermaid
flowchart LR
  A[EPUB ZIP] --> B[PublicationParsePromise / EpubParsePromise]
  B --> C[container OPF / Spine Resources]
  C --> D[loadLink 设置 webview src]
  D --> E[streamProtocolHandler 读取资源]
  E --> F[TransformerHTML / readiumCssTransformHtml]
  F --> G[原 XHTML 正文与 CSS 引用]
  G --> H[Electron WebView 排版]
  H --> I[columns 页内滚动与跨 spine 导航]
```

**加载。** T `src/main/converter/publication.ts:191` 是缓存失败时 `PublicationParsePromise(epubPath)` 的回退，不是每次开书必经。T `src/main/streamer/streamerNoHttp.ts:2093` 的 `streamerLoadOrGetCachedPublication()` 在缓存未命中时同样调用解析。S `parser/publication-parser.ts:19` 分派格式；S `parser/epub.ts:146` 的 `EpubParsePromise()` 在282读取container、325读取OPF、343调用 `fillSpineAndResource()`。S `parser/epub-daisy-common.ts:468` 按spine IDref查manifest，在495创建Spine、523收集其余Resources，保留媒体类型和包内路径。

**文档与资源。** N `electron/renderer/dom.ts:305` 的 `createWebViewInternal()` 创建真实webview，设置session/preload。N `electron/renderer/location.ts:741` 的 `loadLink()` 在1762/1764将目标文档URL设为src。T `streamerNoHttp.ts:440` 的 `streamProtocolHandler()` 解析请求，EPUB资源分支1203取得ZIP，1220检查entry，1422读stream，1451调用 `Transformers.tryStream()`。正文、CSS、字体、图片保留原资源关系；不是把所有CSS读入一张全书规则表。

**启用分支校正。** T同文件70的 `USE_NEW_PROTOCOL_HANDLER=false`，`initSessions()` 在1971/1990用 `registerStreamProtocol(..., streamProtocolHandler__)`；424的wrapper再调440公共handler。1968/1987的 `protocol.handle()` 是未启用分支；旧streamerHttp也不是此次主链。研究不能只列看起来相关的函数名。

**正文保留。** T `streamerNoHttp.ts:153` 的 `transformerReadiumCss` 取得设置，208调用 `readiumCssTransformHtml()`，213注册为TransformerHTML。N `electron/common/readium-css-inject.ts:1066` 的该函数只解析head到body开始标签：1090构造暂用DOM、1119调用 `readiumCSSSet()`、1126加入阅读器基础交互样式，1138保留原body后续字符串，1158拼回。h1/strong/em/sup/sub/a等正文结构没有转为纯文本，body属性也参与序列化。

**样式注入。** N `readiumCSSSet()` 342–378检查head中style/link及body自身style；380–385选择CJK横排/竖排/RTL目录；387–391注入before、可选default、after。`appendCSS():929` 在968把before插到head最前，其余追加。检测没有遍历所有后代inline style，不能声称它完整判断了“整份书完全无样式”。

**用户偏好。** T `src/common/computeReadiumCssJsonMessage.ts:15` 把ReaderConfig的font/fontSize/lineHeight/pageMargins/paged/paraSpacing等转成消息，100的textAlign允许undefined。N注入器485–506对DEFAULT移除USER fontFamily，541–558对100%字号/0行高移除覆盖变量，非默认值才写入。438的advanced flag本身固定开启，不能仅凭该flag判断用户是否主动选择了某项覆盖。

**分页。** N `electron/renderer/webview/preload.ts:947` 的 `onEventPageTurn()` 使用文档实际滚动/视口尺寸，结合列宽、RTL/竖排改变滚动位置；N `location.ts:276` 的 `locationHandleIpcMessage()` 处理页边界，在303–333选前后Spine项，经 `handleLink()`→`loadLink()`导航。作者样式改变排版结果，翻页使用其结果。追踪止于浏览器职责边界，没有审计Chromium全套CSS/字形代码，也未声称所有EPUB像素正确。

## 3. Readium CSS：组织和覆盖机制

R `css/src/ReadiumCSS-before.css:1` 导入base/HTML5 patch/safeguards；`ReadiumCSS-default.css:1` 面向无作者样式的书；`ReadiumCSS-after.css:1` 导入分页和用户覆盖。顺序说明在 `docs/CSS06-stylesheets_order.md`。CSS没有类/函数，对应实现位置是入口、模块、选择器与变量。

| 层 | 实现目的 | 借鉴点 |
| --- | --- | --- |
| before | 在作者规则前设置基础语义和防护 | 补缺省，不删除DOM |
| 作者CSS | link/style/inline按文档关系参加层叠 | 按XHTML作用域、原顺序计算 |
| default | 缺少作者样式时提供标题/段落等样式 | 不能把其中比例强套所有书 |
| after | 阅读视口、分页及条件式用户覆盖 | 区分必要布局约束与用户主动偏好 |

具体源码表明成熟项目也使用强制覆盖：

- R `modules/user-settings-submodules/ReadiumCSS-textAlign_pref.css:9` 用 `--USER__textAlign` 存在性触发；14–25对正文p/li/dd等important覆盖，排除blockquote/figcaption/header/hgroup内p等特殊块。该文件是构建源，含实验选择器宏，不能直接原样用于浏览器。
- R `ReadiumCSS-after-cjk-horizontal.css:1` 不导入Latin textAlign/paraIndent/wordSpacing/hyphens模块。N的CJK分支清变量后，后续代码也可能再设变量；要结合实际CJK CSS才可判断效果，不能把西文规则自动推给中文。
- T随包 `src/resources/ReadiumCSS/cjk-horizontal/ReadiumCSS-after.css:501` 在font flag与family变量同时存在时覆盖字体；537采用body zoom。593的字号/标题normalize处在 `@supports not (zoom:1)` 内，不能说默认总强制统一标题比例。
- 同T文件555对root line-height使用important，559–563对body/p/li/div的inherit却没有important；574用户段距带important。覆盖并非一条通用优先级规则，须按属性核查。
- R `modules/ReadiumCSS-pagination.css:20` 重置@page margin，28–67约束视口、根margin/padding和columns。保留可重排内容设计不等于照搬印刷页尺寸。

当前L `ReadConfig`只存最终数值/开关，缺少默认、跟随原书、用户显式指定的来源。值恰好等于默认也可能是用户主动选择；不能据此清空既有设置。可借鉴分层和按属性限定覆盖，不应复制一组固定字号来追求截图相似。

## 4. KOReader：DOM到绘制的信息传递

```mermaid
flowchart LR
  A[CreDocument Lua] --> B[base cre.cpp]
  B --> C[LVDocView / ImportEpubDocument]
  C --> D[每个 spine 的 DocFragment DOM]
  D --> E[片段 CSS 栈 / 匹配 / 继承]
  E --> F[计算样式与 FontRef]
  F --> G[带字体 基线 缩进 源节点的 fragments]
  G --> H[LVFormatter 排行与分页]
  H --> I[LFormattedText.Draw / DrawTextString]
```

### 4.1 入口和设置

K `frontend/document/credocument.lua`：`CreDocument:engineInit():102`加载cre，初始化172调用 `cre.newDocView()`；`loadDocument():298`→`_document:loadDocument()`；`render():312`→`renderDocument()`；`drawCurrentView():811`在835→`drawCurrentPage()`。

B `cre.cpp`：`newDocView():466`创建LVDocView；`loadDocument():690`→`LVDocView::LoadDocument()`；`renderDocument():707`→Render；`drawCurrentPage():3863`在3893/3894 Resize/Render，3898创建LVColorDrawBuf，3902 Draw，再转换BGRA/inverted alpha到目标buffer。API注册表在4422起。Lua负责调用，排版在原生引擎。

K `frontend/apps/reader/modules/readertypeset.lua:27` 的 `ReaderTypeset:onReadSettings()` 将默认CSS和tweaks交 `setStyleSheet()`，42–46默认允许原书字体/CSS；115/130开关调用引擎并发UpdatePos重排。B `cre.cpp:1814` 的 `setStyleSheet()` 读默认文件、追加tweaks，1830交LVDocView。K48–64对有last_xpointer的旧书保留legacy模式，新书默认web模式，避免排版升级破坏位置。

### 4.2 文档、路径与样式隔离

C `crengine/src/lvdocview.cpp:4430` 的 `LVDocView::LoadDocument(stream)` 在4509调用 `ImportEpubDocument()`。C `crengine/src/epubfmt.cpp:1044` 导入包，在1572–1635用 `ldomDocumentFragmentWriter`/`LVHTMLParser` 把每个spine项包在DocFragment中，构建单一DOM但保留子树；1601起为ID/href/src加片段前缀和路径映射。1621–1626说明失败项仍保留位置，防止以后支持该项时使后续xpointer整体位移。

C `crengine/src/lvtinydom.cpp:9086` 的 `ldomNode::applyNodeStylesheet()` 从当前片段StyleSheet属性/stylesheet子节点恢复link/style与codeBase，9120/9130 push；`updateStyleDataRecursive():20778` 在片段入口应用样式、initNodeStyle、递归孩子，退出pop。选择器在DocFragment边界停止。合并DOM不等于全书混用作者CSS。

### 4.3 CSS解析、优先级与计算继承

C `crengine/src/lvstsheet.cpp:8235` 的 `LVStyleSheet::parseAndAdvance()` 解析selector/declaration，source order编入序号；6372–6385用分开的位段表示ID/class-attribute/element权重（仍有位宽限制，不是无限完备）。`LVCssSelectorRule::check():6658` 对child6688只走一层，descendant6704逐层查并回溯；属性存在/值等有独立分支，不把限定删除后匹配。

`LVStyleSheet::apply():8040` 在8111起按specificity/顺序合并规则链。`LVCssDeclaration`逐属性写 `css_style_rec_t`；`crengine/include/lvstyles.h:316` 的 `Apply()` 检查important及来源保护位，普通声明不能覆盖已有important；lvstsheet8272将useragent/tweaks来源传入。并非“最后写的全部赢”。

C `lvtinydom.cpp:21297` 的 `ldomNode::initNodeStyle()` 取父计算style/FontRef，交 `lvrend.cpp:10362` 的 `setNodeStyle()`：10525先stylesheet，10530–10542再inline（仍经important保护），10833起按属性计算继承。font-style/text-align在10873/10877，family10956，weight11003处理inherit/normal/bold/bolder/lighter，font-size11035按父计算值解析相对单位；line-height区分单位语义。**传递的是计算值，不是复制父CSS字符串或简单OR所有强调bool。**

也有局限：10537说明inline background-image缺codeBase；10964的font features部分采用自定合并。不能把参考实现当作完全无误的标准实现。

### 4.4 内嵌字体链

C `lvstsheet.cpp:3177` 的 `parse_font_face_rule()` 解析family/weight/style/src/codeBase，3276调用 `lvtinydom.cpp:22482` 的 `ldomDocument::registerFontFace()`，按当前DocFragment注册包内URL或local别名。22503记录缓存并清style→font缓存。该parser只取其支持的首个src候选，不等同完整现代font-face候选回退。

C `crengine/src/lvfntman.cpp:6836` 的 `LVFreeTypeFontManager`：`RegisterDocumentFont():8127` 从EPUB container读文件，检查大小，8162 `FT_New_Memory_Face`建字体面；`GetFont():8013`经 `LVFontSelector::select()` 按weight/italic/family/documentId/docFragmentIdx选择，再建立实例缓存。`lvrend.cpp:getFont():2407` 将计算字号、粗细、斜体、family/features和片段ID传入。

`lvtinydom.cpp:21303` 在片段边界清fontMap，避免不同章同名family映射污染；22425 `registerEmbeddedFonts()` 在缓存重开时恢复注册。字体的加载时机、范围和缓存都参与正确排版，不是画字时临时传一个family名称。

### 4.5 排版与像素

C `LVDocView::Render():lvdocview.cpp:3107`→`ldomDocument::render():lvtinydom.cpp:5580`→5736 `renderBlockElement()`→`ldomNode::renderFinalBlock():22720`。22758调用 `lvrend.cpp:3407` 的递归 `renderFinalBlock()`，22800调用 `LFormattedText::Format()`。

递归在lvrend4672取文本父元素FontRef/style，4747 `AddSourceLine()` 携带文字、font、语言、颜色、flags、line_h、valign_dy、indent、源DOM节点、textOffset、letter_spacing。`lvtextfm.cpp:239` 的 `lvtextAddSourceLine()` 保存这些字段，没有将整段/整个链接压成唯一样式。

`LFormattedText::Format():lvtextfm.cpp:5939`创建LVFormatter，其断行用语言/libunibreak和CSS断行参数；`alignLine():2755`在4887调用，按可用宽度调整行/词位置，包含CJK与标点处理。`LFormattedText::Draw():6235`在6552经 `word->src_text_index`取回source，6637恢复font，6693/6694组合行/词坐标、行baseline、字体baseline、word.y，6729调用font的 `DrawTextString()`。

sup/sub是字号与基线两个维度：C `cr3gui/data/html5.css:234/240`给默认语义，`lvrend.cpp:3848`按vertical-align计算上下偏移，传入fragment。链接源节点独立保留。标题语义在html5.css365起，强调在214/218；实际默认 `cr3gui/data/epub.css:1` 先import html5.css，再在19–24设h1–h6为150%至100%并调整间距。B `Makefile:107/123` 将这套文件提供到输出data目录，对应K的default_css。作者样式继续参加计算，不能把html5.css单独的2em当成KOReader最终h1字号，也不能把epub.css比例强套本项目所有书。

## 5. 本项目逐项对照与最小方向

```mermaid
flowchart LR
  A[ZIP container OPF] --> B[TOC截取或spine]
  B --> C[重包body / 丢祖先上下文]
  C --> D[全包CSS / 仅text-align]
  D --> E[文本及少量标记缓存]
  E --> F[LocalBookReaderService]
  F --> G[PageProvider全局参数]
  G --> H[TextPagePainter / ReadView命中]
```

L入口：`lib/model/local_book/epub_parser.dart:99` parse、183 `_openPackage`、471/531 TOC、588 spine fallback；缓存经 `lib/model/local_book/local_book_reader_service.dart:176` `_readEpubChapter()`、`read_page.dart:1842` `_prepareChapterContent()`，到 `lib/ui/reader/provider/chapter_provider.dart:215` `PageProvider.paginate()`。**不存在一份浏览器默认CSS注入；主要是转换丢失、简化规则错误和后续固定参数绘制。**

### 5.1 标题层级与重复

真实《大数据时代》`OEBPS/Text/part0023.xhtml`只有一个h2#b017，1.29167em/bold/center；当前零基第24章同名标题显示两次。part0013有h1/h2/h3不同设计。Thorium两张代表图分别看到单次标题与不同层级。

T保留h节点再导航；C保存DOM与作者计算字号，默认CSS补缺省。L `_htmlToPlainText():721/731`只将h1–h6当flush块；`_removeDuplicateLeadingTitle():946`未剥anchor导致比较失败。PageProvider `_splitParagraphs():439`全部isTitle=false/titleLevel=0，paginate又在258附近加目录标题，`_paginateTitle():533`固定1.2，Painter228固定居中。现有TextParagraph.titleLevel未收到原书层级。

最小方向：保留作者标题块/锚点/计算字号/间距，只在缺对应可见标题时补展示标题。比较可见文字用于判断“是否补标题”，不能先删掉有样式的原标题。同文档TOC分片须保留祖先样式和正确锚点归属。影响有标题及TOC转换的EPUB，不需书名特判。

### 5.2 粗斜体与嵌套

实书参考文献含i.calibre12；四书前轮粗斜标志为0。本轮strong>em、链接内强调、CSS-only bold/italic都丢失。直接调用现有 `parseStyledContent('<strong>Bold <em>Both</em></strong>')` 得到粗体文本 `Bold <em>Both</em>`、italic=false。

T保留DOM；C默认语义→作者规则/继承→getFont(weight,italic)→source→DrawTextString，normal可取消粗体。L EpubParser721没生成强调信息，1211只解析对齐；PageProvider `parseStyledContent():82`用第一个结束标签截整段，95链接分支也吞整段，不能组合嵌套。

最小方向：DOM遍历维护computed style栈，生成独立run；font-weight/style与linkTarget分别保留，支持CSS重置。分页和绘制共用run，不能仅向缓存塞HTML字符串。是通用语义缺口。

### 5.3 上下标与脚注

实书a>sup注号落基线；诊断sup>a进入既有圆角注号，a>sup失效，普通x的sup、H2O的sub都落基线。T保留嵌套，C将font-size与vertical-align分别计算并传递，链接不决定整段baseline。

L EpubParser824递归sup布尔值，855进入a时先写link open，后见子sup无法回写；普通sup/sub无独立输出。EpubLinkMarker仅链接级sup，TextChar无sub或独立baseline；Painter `_drawSuperscriptLinkRunAt():505`固定0.72字号加圆角框，属于阅读器设计而非作者样式。

最小方向：run基线/字号独立于link；混合链接可同时有正文和sup。行高容纳真实ascent/descent/偏移，命中与绘制同位置。特定noteref外观与通用sup/sub应先确定策略，不用“整链接抬高”凑效果。不改html/xhtml回退。

### 5.4 继承、选择器、层叠

实书body.calibre丢class，justify无法继承。诊断非直接后代被 `.parent > .child`错设right；important right输inline普通left；`left;right`只取第一个left。

**属性问题校正：** `p[data-role="caption"]` 对无属性普通p也产生center，因为_matchesSimple不查属性；但Dart实际权重测试给该selector `classes=0/tags=1`，所以带.attribute的两个控制段都仍left。不能把这两个控制段误报成center污染。属性匹配遗漏和权重漏计是两个缺陷。

T靠文档引擎；C parseAndAdvance/check/Apply/setNodeStyle区分结构、important、source order和继承。L `_htmlRangeToPlainText():619`取body.innerHtml，在684仅保部分anchor重包body，class/style及祖先结构丢失；`_parseCss():1211`首个text-align；`alignmentFor():1241`inline/align属性提前返回；`_specificity():1282`十进制加权且属性正则错误；`_matches():1301`混同child/descendant，1324去掉pseudo继续匹配，扩大命中。

最小方向：完整XHTML上下文先算样式，再按章范围取block/run；按属性存origin/important/specificity元组/order，重复声明按有效性/顺序处理。明确支持的selector集合，未知限定不能删掉再宽泛匹配。csslib已有传递依赖可评估AST，但它不是层叠引擎，产品直接用须声明直接依赖并另行验证；本轮未改依赖。实书证明继承丢失，其余明确冲突主要由合成样本证明。

### 5.5 对齐、缩进、行距及英文断行

恢复body justify不等于中文视觉两端对齐。既有参考文献首行模型宽683.08、可用610而溢出。部分原书center/right段自身声明2em缩进，不能看到缩进就判错。

T使用浏览器实际列尺寸，Readium CSS的用户覆盖有范围/条件；C styleToTextFmtFlags→LVFormatter/alignLine结合方向、语言、可断点和metrics。L PageProvider `_paginateParagraph():560`用全局字号/缩进，`_createLine():710`固定行高；Painter `_drawJustifiedLine():607`只扩ASCII空格。`_shouldBreakBefore():786`附近连续英文策略可能使溢出后的单词仍留当前行。用户主动偏好应保留，但当前没有作者值供组合。

最小方向：正文偏好与标题/引文/图注分别合成，缩进作为布局量，避免伪造空格改偏移；完整run测量/断行，先整词移行、超长词兜底，几何共享。共享断行影响TXT/在线/EPUB，须独立回归，不在Painter靠裁剪掩盖。

### 5.6 内嵌字体

四实书无字体文件；《创新者的窘境》三个url越出包根且不存在，但有local候选。原书资源缺失与阅读器不支持同时存在。合成有/无字体PNG相同，但探针显式选全局微软雅黑，**不能据此宣称默认字体路径/回退已验证正确**。

T保留font-face/资源请求且DEFAULT不覆盖family；C解析→片段注册→字体选择→清缓存链见4.4。L EpubParser无font-face/family模型；全lib未发现FontLoader/loadFontFromList调用，分页771和Painter295/488/521/735只取config.fontFamily。

最小方向：按CSS codeBase解析资源，书/文档范围family别名及weight/style/fallback，加载完成再测量，字体变化使分页缓存失效。本机Flutter `packages/flutter/lib/src/services/font_loader.dart:16` 的FontLoader在36/58/75提供addFont/load/loadFontFromList，底层可加载字节，但产品没有接通。重名/缺失/混淆字体/生命周期需独立验证。不能拿缺字体实书作为正常嵌入字体已验收的替代。

### 5.7 章节CSS隔离

诊断B引用base.css+b.css，scope应center；C引用base.css+c.css，应right。当前B/C皆right，c.css污染B。四实书实际读取范围与link不符，但未证实等价冲突。

T每spine独立文档资源关系；C合并DOM但DocFragment push/pop，字体另有片段注册与缓存隔离。L `_EpubStyleResolver.fromArchive():1175`扫全ZIP CSS按archive顺序合并，`withDocumentStyles():1197`仅追加style，不按文档link顺序及@import展开。

最小方向：resolver以XHTML为单位，按head link/style顺序处理本地@import，每CSS保留自己的base，循环/缺失受控回退。一阅读器章节跨多个spine时保留片段document归属。先修作用域再加属性，否则放大污染。无需书名特判。

### 5.8 图片、列表、参考文献的边界

图片资源已有读取/绘制；诊断固有240px图声明120px，模型仍240，因为EpubParser806只传固有尺寸。li仅flush，项目符号/编号丢失。参考文献斜体/溢出分别见5.2/5.5；原书纯文本网址没有a，不可点击不能一概算链接bug。基本图片尺寸/列表可在block阶段评估，float/表格/环绕不顺带扩展。

## 6. 样本和少量显示证据

四真实书为《大数据时代》《框架思维》《创新者的窘境》《生成式人工智能基础与实战》；container/OPF、131正文、CSS引用及实际加载路径沿用旧证据。本轮2个自编4章包补机制，不能代替实书验收。

| 本地证据 | 已观察 | 限度 |
| --- | --- | --- |
| `build/epub-reference-qa/evidence/thorium-book0-part0013.png` | 原书标题层级、居中和右对齐导读 | 不证明四书/所有字体已对照 |
| 同目录 `thorium-book0-part0023.png` | 同名标题仅一次 | 不证明所有重复场景 |
| 同目录 `thorium-book0-part0024.png` | 参考文献在视口内换行 | 具体i标签文字未定位，不声称该斜体已验证 |
| `build/epub-layout-qa/evidence/book-0-chapter-13-before.png`、`book-0-chapter-24-before.png`、`book-0-chapter-25-before.png` | 当前产品绘制器层级/重复/溢出 | 离屏，非完整Windows Release人工验收 |
| `build/epub-reference-qa/evidence/fixture-render.json` | 8章10页段/字/链接记录与嵌套parser结果 | probe通过不是排版通过 |

Thorium为隔离官方3.5.1包、独立书库，URL证据记录font=DEFAULT、fontSize=100%、lineHeight=0、paraSpacing=0、paged=true、pageMargins=1、a11yNormalize=false。约1014×764窗口与本项目650×650离屏不同，只比较同章节结构/语义，不做像素差判分。官方安装包签名Valid EDRLab，解包EXE本身NotSigned；没有安装到真实书库。研究重心调整后没有继续大量窗口操作或截图。

合成包 `semantics-and-cascade.epub` SHA256 `519097051479ca53a61146677e9d0222064968d30ffb7779e5aa26cdeda35822`；`missing-font-control.epub` SHA256 `e929fb997ebbe4348af2c376914cc63c2b9488eb5edd16e6488e5cd468c53988`。ZIP CRC/XML/manifest检查通过，未EPUBCheck。字体来自本机SDK，仅本地诊断，未审计再分发许可；不提交字体/EPUB/真实整章文本。合成包未在Thorium/KOReader运行。

## 7. 架构可行性和最小实施顺序（未实施）

| 方向 | 评估 |
| --- | --- |
| 几个标签/固定字号补丁 | 不足：DOM截取、标记、分页、绘制多次丢信息，嵌套和混合baseline仍失败 |
| 现有Flutter界面＋有限block/run/computed style | 基本排版可行方向；需要分阶段贯通，不是单行修复 |
| 改WebView/Readium引擎 | 只有范围扩大后再选型；牵涉分页/选择/TTS/书签/资源协议/生命周期，已有WebView依赖不等于可直接切换 |
| 移植crengine | 非最小方案；C++/Lua、FreeType/HarfBuzz/FriBidi/libunibreak、buffer、FFI与许可证一起评估 |

建议依赖顺序：

1. 文档作用域与计算样式：保留完整祖先，有限selector与属性，验证B/C、实书body继承和既有197链接；未知规则不扩大匹配。
2. block/run：保留作者标题，独立粗斜/重置、sup/sub、缩进/间距/图片尺寸；每run保留document、anchor、linkTarget、可见偏移。
3. 共用布局几何：分页、Painter、ReadView命中/选择、搜索/TTS高亮都使用同一测量结果。L `read_view.dart:668`的_lineStartX固定居中标题，681有脚注专门命中；只改画面会留下错位。SDK TextPainter有 `computeLineMetrics():1786`、`getBoxesForSelection():1658`、`getPositionForOffset():1706`（本机painting/text_painter.dart），可作工程依据，混合baseline仍需验证。
4. 偏好兼容：旧值不暗改；明确跟随原书/用户指定，正文与特殊块分别合成，字号缩放保留相对层级。不能推测旧值来源，须设计显式迁移/选择。
5. 字体与共享断行单独验收：字体加载/回退/作用域，英文整词移行/超长词兜底；后者覆盖TXT/在线。

缓存格式改变需版本化重建，同时保护锚点、阅读进度、书签。不能删原标题改变偏移后假定旧位置还有效。未来代码修复须版本/build、EPUB/链接回归、实书/翻页/用户设置、全量/静态分析/Windows Release/独立候选。本轮都未实施。

若目标变为完整CSS、复杂表格/float/竖排/MathML，或基本方案需要重做整个分页/选择机制，应先再次提交架构选型与迁移成本，不自动大重构。

## 8. 许可证与技术适配

只记录实际读到的许可和采用边界，不作移植兼容性的法律结论。

| 组件 | 已读文本 | 本轮边界 |
| --- | --- | --- |
| T Thorium | 根LICENSE为BSD-3-Clause；vendored文件保留版权提示 | 研究调用链，无代码复制；移植需逐文件及依赖核查 |
| R Readium CSS及独立r2 navigator/shared/streamer快照 | 根LICENSE为BSD-3-Clause | 借鉴分层，不能丢构建宏/条件直接搬CSS |
| K / B | 根COPYING为AGPL v3 | 学习数据结构传递，无实现复制 |
| C crengine | README.TXT称非thirdparty代码GPL version2；lvrend等头部指向GPL/See LICENSE，根未找到LICENSE文本 | 不能简单等同GPLv3或判定可直接复制；移植前逐组件核授权/版本/声明 |
| L | 根LICENSE为GPLv3文本 | 本轮无新外部代码/依赖 |

B `cmake/crengine/CMakeLists.txt`启用FreeType/HarfBuzz/FriBidi/libunibreak等，完整效果依赖原生栈；未做Windows移植实验。Flutter现有字体/文字接口支持有限扩展的可行性判断，不等于已实现EPUB完整排版。

## 9. 验证、Git及数据保护

- 本轮新诊断probe **1项通过**，只断言输入哈希/章节/页索引，输出缺陷而非接受缺陷。2包8章10页走真实Parser→隔离缓存→内存DB→Service→PageProvider→TextPagePainter。属性权重用原Dart表达式另核，见 `build/epub-reference-qa/evidence/selector-probe.txt`。
- 前轮沿用：4实书129章/1825受控页、71相关回归、197链接定位和lib分析；不冒充本轮重跑。无新Release构建。
- 文档验证：固定版本/符号/文件hash、JSON、UTF-8、diff。普通推送钩子如运行全量/分析，其结果单列delivery证据与最终回复。
- 只交付本报告、证据索引、WORK_LOG。保持1.0.77+173，不写CHANGELOG，不生成新候选/标签，不更新dist。中文白名单提交，普通push最多一次，失败停止。最终commit/push/Bundle写入 `build/epub-reference-qa/evidence/git-delivery.json`。
- 隔离工作均在 `build/epub-reference-qa/`。原保护基线421文件/9既有未跟踪，包含真实数据/缓存/进度/偏好/日志/原书/BAT/dist；逐文件哈希复核。研究源码、字体、书籍、临时脚本、窗口全文不入Git。

## 10. 遗留与暂停点

产品F1–F7及新增选择器/跨章问题均**未修复**。KOReader未运行对应二进制；另三实书/合成包未做Thorium效果验收；正常嵌入字体默认路径、复杂表格/环绕/竖排无端到端验收；用户最初具体异常页是否都对应报告仍需人工确认。

源码证据已足以确定设计方向，不需要继续大量截图。研究交付后暂停，等待用户验收并决定下一轮修复范围。
