# EPUB 第一阶段范围收敛与风险复核（设计修订）

> 历史状态（2026-11-28 核对）：本文保留 2026-11-06 的修订设计快照，文中“等待明确批准，未实施”等表述按当时状态理解。
> 修订范围仅为[原设计](EPUB_STAGE1_IMPLEMENTATION_DESIGN_2026-11-06.md)第 10 节的缓存与历史定位方案，以及第 8、11、13、14 节中依赖该方案的范围、测试门槛和工作量；原设计第 4–7、9 节的核心解析设计保留。本阶段收敛为解析及隔离验证，未包含旧库上线或历史定位自动迁移。
> 后继实施见 [第一阶段 1.0.78+174 交付](EPUB_STAGE1_1.0.78.md)；后续阶段与当前任务见[本树工作日志](WORK_LOG.md)。

日期：2026-11-06。状态：**仅设计，等待明确批准，未实施**。

本轮基线：`master` / `75356734b5332f2aeea622b1696852721588d529` / `1.0.77+173`。开始时工作区和暂存区无已跟踪修改，原有 9 个未跟踪文件保留；相对本地 `origin/master` 领先 2 个提交，未查询服务器实时状态。

与上一轮基线相比，547 个非 docs 路径的已记录源码/配置文件哈希一致，研究证据索引中的 13 个本项目文件也一致；关键类、函数和行号没有发生产品修改。本轮变化是设计取舍和风险结论的收敛，不是产品实现变化。

本文修订 `docs/EPUB_STAGE1_IMPLEMENTATION_DESIGN_2026-11-06.md`，**替代其第 10 节的缓存与历史定位实施方案，以及第 8、11、13、14 节中依赖该方案的范围、测试门槛和工作量**。原报告作为历史设计保留，不再将其中“精确更新旧书签 offset”视为第一阶段前置条件。`docs/EPUB_REFERENCE_RESEARCH_STATUS_2026-11-06.md` 的成熟阅读器研究继续作为依据；本轮没有重做外部源码研究。

本文标签含义：**[事实]** 为已读当前源码或现有证据可直接确认；**[判断]** 为基于事实作出的设计选择；**[待验证]** 为尚无实际运行/修改后结果证明的假设。文中拟议函数名不是现有 API。行号对应本轮 HEAD，项目路径以 `E:/AI/AiCoding/legado_windows/` 为根。

## 1. 第一阶段最终范围

**[判断] 第一阶段可以先完成解析器和现有阅读链的隔离验证，不需要先解决所有旧库升级问题。** 第一阶段必须完成的能力只有：

1. 保留完整 XHTML 的 html/body、DOM 祖先、属性和节点顺序，在原树上确定 TOC 的半开范围；范围外祖先提供上下文，不重复输出其 anchor。
2. 按 XHTML 文档独立建立 CSS 作用域；一个章节跨 spine 时，各片段使用自己的文档上下文。link/style/import 按真实顺序和来源路径处理。
3. 按明确的有限 selector 子集匹配，逐属性比较 important、specificity 和 source order，继承父计算值；不支持的条件不删改、不放宽匹配。
4. 将计算出的正文块 text-align 写入既有 `EpubParagraphMarker`，通过现有 PageProvider/Painter 验证结果和链接定位。

**范围收敛决定：**

- 历史书签 `pagePos`、`pageIndex`、`chapterUrl` 和内容均不自动更新；不删除/重建书签，不新增历史坐标映射或迁移日志。
- 不把 generation、缓存内容 hash、持久化 chapters 表单、双文件恢复协议或跨 isolate 框架列为解析验证的必需项。
- 第一阶段结果在独立工作区生成并用现有阅读链检验。旧缓存、旧 DB、旧进度继续保留；不替换用户日常运行产物，不把“隔离通过”说成“所有旧书已升级”。
- 旧资料库接入是一个明确的后续放行点。若下一次任务要求同时对旧书启用修复，先提供单书差异证据和必要的最小接入补充；**不能默认为本次设计已经批准上线或数据更新**。

这不是保留两套长期产品引擎的方案：拟议实现使用同一套新的解析核心，验证入口只选择独立输出位置。既有正式/日常二进制继续运行，不在产品里建立双 parser 路由、用户实验开关或新阅读模式。

### 1.1 仍保留的解析设计

原设计第 4–7、9 节的核心原则继续有效：单次解析完整 DOM；原树范围视图；每文档 resolver；原 link/style/import 来源与顺序；csslib AST 和逐声明来源；作者计算结果与用户偏好分层。

第一阶段必要 selector 子集为元素/通配符、class、id、同元素复合条件、后代、子代、逗号列表，以及无命名空间属性存在性与原设计列明的值比较范围。`:root/:first-child/:last-child/:only-child/:empty` 可沿用原设计的小子集；更复杂伪类、命名空间、相邻/通用兄弟组合子、动态状态和伪元素不属于必须实现范围。整组能力检查在匹配前进行，未知条件保留并拒绝，不变成宽泛规则。

支持的 text-align 为 left/right/center/justify，以及可确定水平 LTR 时的 start/end 适配；inherit/initial/unset 按原设计计算。对于 RTL、竖排、复杂媒体条件等，保留不支持的诊断，不承诺完整呈现。保持原用户字号、字体、行距、缩进、页边距和 enableJustify 的适用范围，不推断旧设置是否显式覆盖作者。

现有 html/csslib 的版本及能力核验不变；**本轮不改依赖**。未来若直接 import csslib，仍须明确批准将已有传递依赖声明为直接依赖；不偷用传递依赖、不新增完整 CSS 引擎。

## 2. 现有缓存的真实调用链和写入入口

### 2.1 内容构建与写入

以下均为 **[事实]**，来自本轮重新读取的源码。

| 入口 / 位置 | 实际调用、前提和写入 |
| --- | --- |
| `EpubParser.parse()`，`lib/model/local_book/epub_parser.dart:101` | `_openPackage` → `_extractImages` → 建 TOC/spine 章节 → 拼完整正文 → 144 写缓存 TXT → 147 写 meta。parse 本身不检查旧缓存有效性，不经过 `_cacheBuilds` |
| `_quickInitInIsolate()`，`lib/ui/reader/read_page.dart:141–177` | EPUB 分支149直接 parse；随后166读取刚写的缓存做首章预览。`_initReader():876–948` 在目录为空或缓存失效后 await compute（或直接调用），返回后保存目录 |
| `_fullScanInIsolate()`，同文件65–86 | EPUB 分支74直接 parse，返回 ChapterInfo；供手动扫描入口调用 |
| `EpubParser.ensureCache()`，`epub_parser.dart:80–97` | isCacheValid=false 时构建；同 isolate 的 `_cacheBuilds[bookUrl]` 合并经此函数进入的在途任务；内部89调用 parse，丢弃 LocalBookResult |
| `LocalBookReaderService._readEpubChapter()`，`local_book_reader_service.dart:176–222` | 189调用ensureCache；随后仍用传入ChapterInfo.startByte/endByte切新读出的TXT。若正文重建，调用方旧目录不会自动更新 |
| `findEpubAnchorChapter()`，同文件119–148 | 130调用ensureCache；在完整TXT找anchor，再用传入旧chapters区间判断归属；也没有目录同步 |
| 旧路径兼容复制，同文件191–208 | ensureCache返回后，如果新路径不存在，可能将旧路径TXT复制到当前路径；不同时生成可靠配对meta。它不是主要重建入口，仍是一个文件写入分支 |
| `_extractImages()`，`epub_parser.dart:974–1013` | 979–980先删除整个原资产目录，再逐文件写入。正文或CSS计算失败之前就可能改变旧缓存资源；“parse后不保存DB”不能保证无数据写入 |

**[事实] 导入书架不是正文缓存构建入口。** `BookshelfProvider.importLocalBook/importFromFile/batchImportFiles`（585/605/626）调用 `LocalBookImportService.addBookFromFile():90`；后者142只保存书籍基本信息，不解析章节。`inspect():35` 是只读元数据方法，当前 lib 中没有查到调用方，不能把它当实际导入主链。

### 2.2 已打开阅读页的消费入口

| 消费者 | 到达缓存构建的路径 |
| --- | --- |
| 当前章加载 | `ReadPage._loadChapterContent()` 在1620调用 readChapterContent → EPUB service → ensureCache |
| 字数预加载 | `_startWordCountPreload():1775` 不 await controller；1782逐章读service。`ChapterWordCountController.preload():79` 内部逐章await，能与前台操作交错 |
| 边界预览 | `_loadBoundaryPreviewPages():1987` → `_createBoundaryPreviewPages():2013` → `_readChapterContentForPreview()` 的1957本地分支 → service |
| 搜索 | ReadPage4660读service，使用当前 `_chapters`；后续4679起按现有正文清洗规则处理 |
| EPUB 内链 | ReadPage3002调用 findEpubAnchorChapter；跨章后3025再次加载正文 |

`ChapterPreloader` 是另一套在线书源预加载路径；ReadPage736明确“仅在线书源生效”，该类需要 source/book 才执行网络内容加载。**不能把在线预加载器的 generation 当作 EPUB 已有协议或第一阶段必须照搬的结构。**

### 2.3 正常打开与手动重扫的区别

**[事实] 正常初始化是串行的。** `_initReader()` await `_quickInitInIsolate()`，再保存目录；EPUB 在968令 `_needsBackgroundScan=false`。因此不存在源码所显示的“正常打开同一 EPUB，快速扫描和 TXT 后台全扫必然同时写”的行为。已有目录的正常打开在1052先await加载当前章，再1054启动字数预加载。

**[事实] 手动入口仍可到 EPUB parse：**

- “章节规则”菜单4321起没有 EPUB 条件；设置页返回 true 时4337调用 `_backgroundScanChapters()`。该函数1129 await全扫worker，直到1179才取消字数预加载。不是在启动worker之前取消。
- “编码选择”菜单4227起没有 EPUB 条件；选择后4137先删除该书DB目录，4159调用全扫worker，4172保存新目录，4179才取消预加载。
- controller的取消是 `Future.any` 提前结束等待，不能中止已开始的 `readContent()` / parse。把取消调用前移也不能单独证明在途文件写入已经停止。

**[判断] 有同书多入口并发机会，但不能混同为已经观测到双写。** 当前章/预览/搜索/字数读取可交错；缓存有效时它们只有读取。缓存失效时，经ensureCache的同-isolate请求已有合并。直接parse绕过这层，手动worker与失效后的后台service读取具有重叠写入的可达路径。

**[待验证] 尚未复现跨 isolate 冲突。** 本轮未启动应用、未安排竞争实验、未取得双写时间线。Dart静态Map不跨isolate共享是机制事实，但它不能证明用户当前书籍已发生冲突。也未证明多阅读页/多进程同书写入实际发生。第一阶段不据此建设全应用调度或多进程锁系统。

### 2.4 TXT/meta 配对机制

`isCacheValid():45–73` 检查两文件存在、JSON可读、cacheVersion、源文件size/mtime、资产文件数不小于imageCount；**没有**TXT长度或内容hash、TXT与meta共同标识、DB目录一致性检查。`parse()` 直接写TXT再meta，不是二者原子发布。

**[事实] 现有校验不足以发现任意TXT/meta错配或同长度内容损坏。** 例如在源size/mtime和version相同的前提下，替换TXT不必改变校验结果。这是代码逻辑结论，未对真实缓存做破坏实验。旧代相同meta残留、部分写入、DB旧目录未更新是需要定向测试的故障条件，不是已在真实书库复现的事故。

### 2.5 DB章节目录生命周期

| 位置 | 真实行为 |
| --- | --- |
| `LocalBookReaderService.getChaptersFromDb():47` | 调DAO读取该书按index排序的目录，转ChapterInfo，读取start/end/title等 |
| `ReadPage._initReader():876/948` | 读旧目录；缓存失效仅先清空内存列表；快速parse成功后调用saveChaptersToDb |
| `_backgroundScanChapters():1203` / 编码重扫4172 | 扫描成功后保存；编码重扫4137还提前删除旧DB目录 |
| `saveChaptersToDb():168` → `_saveChapters():249` | 先读旧目录，尝试按startByte迁书签，259删除该书目录，280批量插入。当前外层没有把迁书签、删除和插入放进同一显式transaction |
| `BookChapterDao:12/49/70` | 读取按index排序、按bookUrl删除、batch.insertAll(insertOrReplace)。batch不代表它和此前delete构成一个事务 |
| `BookInfoPage:260` | 详情页也直接读取DB目录，不是只有ReadPage持有目录 |
| `BookshelfProvider.deleteBook():654` | 用户删书时事务删除该书和目录等；属于删除功能，不是第一阶段应借用的升级入口 |

**[判断]** 真正需要防止的是“新正文 + 旧目录偏移”的混用。它可以通过不在正文读取期间悄悄重建、失败时明确停止解决，不必先为整个应用添加generation。

## 3. 样式、marker与字符坐标：修订原结论

### 3.1 必须区分的四种位置

| 坐标 | 当前含义 | text-align改变是否必然影响 |
| --- | --- | --- |
| 可见正文字符序列 | 去掉控制标记后用户读到的字和标点 | **不必然**。仅left变justify可保持完全相同 |
| 全书缓存字符串offset | parse拼接的章名、正文、换行与所有marker；Dart UTF-16 code unit | alignment字符串长度改变会影响当前位置及后续章节start/end |
| PageProvider章内offset | parseStyledContent移除链接外壳、再去anchor；`_splitParagraphs():459–463`仍计入block marker长度 | 可改变，不能简单叫作“纯可见字符坐标” |
| 阅读进度页码/旧百分比 | `durChapterPos`、temp progress的chapterPos按页码恢复；老书签另有百分比形式 | 语义不变；页数/落点是否改变需实际比较，不能由原文字符相同直接推断 |

**[事实] marker协议可以保持不变。** `EpubParagraphMarker.encode()` 已支持left/right/center/justify；不需要为了四个值新增marker、固定宽度编码或给值填空格。新DOM/样式元数据在内存中参与计算，最终仍用原协议。

**[事实] 同一协议不等于字节/偏移不变。** `[[LEGADO_EPUB_BLOCK|left]]` 长26个字符，justify形式长29个字符；right长27、center长28。仅把一个现有left标记改为justify且其它内容不变，缓存长度增加3，之后的全书offset增加3。可见文字不增加3个字。多个段落局部位移会累计；不同方向变化的总长度即使相抵，也不能证明中途offset不变。

**[事实] 真实旧证据符合上述风险的输入条件。** 上轮 `build/epub-layout-qa/evidence/book-0-before.txt` 有1220个left、57个right、84个center、0个justify标记；`render-before.json` 中《大数据时代》零基第24章有60条left行/1条center行。原CSS body.calibre声明justify已由上轮确认。**[判断]** 恢复继承后预计有部分left标记变化；**[待验证]** 未生成修复后缓存，不能把1220当作本阶段必改数量，也没有证据证明所有历史书签都失效。

### 3.2 哪些变化会影响正文长度或后章偏移

1. **[事实/推导]** 对齐值改变长度；缓存和PageProvider保留该标记的坐标随之改变。
2. **[事实/推导]** 现有图片在left时可能没有block外壳，非left时加外壳（parser811–814）；恢复容器对齐可能增加整段包装，而不增加可见文字。
3. **[判断]** DOM范围恢复可能纠正旧片段重复/遗漏、段落边界、anchor归属或链接平衡，进而改变换行/marker乃至可见正文。这是范围问题，不应全归为text-align。须逐例对照原文。
4. **[判断]** 图片资源提取到新的独立目录会改变图片marker的绝对路径长度。隔离样本应记录这一差异，不能误判为CSS算法造成；不能为了消除差异把旧真实资产目录拿来写。
5. **[事实/限制]** 对齐没有直接参与 `_measureChar`，但 `_paginateParagraph():590` 会用包括block偏移的globalOffset查StyledSegment。marker长度变化的间接影响不能靠“对齐只改变x坐标”排除，必须复核链接、脚注和页面内容。若暴露独立的样式索引问题，报告并停在其影响范围，不顺手改分页器。

若计算结果仍相同、输出片段/marker/换行相同，则这些坐标可完全不变。是否失效必须看实际差异和落点，不能一概要求迁移，也不能一概保证无影响。

### 3.3 撤回原方案的自动映射要求

旧书签自动offset映射从第一阶段删除，不实现“近似历史投影”、不抽取分页投影API来服务迁移、不增加pagePos更新事务。观察差异时可直接调用现有PageProvider、链接查找和书签控制器，比较其真实输出；这属于验证，不复制旧算法。

若同一未修改pagePos在新结果中指向不同字符/块，记录书、章节、旧值和两侧实际落点；**停止该书自动升级，保留旧数据**。若无法确定旧规则/旧缓存，则记录“无法证明兼容”，不猜测、不强行迁移。精确映射、语义书签、任意旧数据恢复另立后续任务。

## 4. 十项缓存设计的必要性复核

“解析验证”指本次推荐的第一阶段完成范围；“持久接入”指以后若明确要求新结果写入真实阅读路径。后者不是本轮附带授权。

| 功能 | 是否第一阶段必需 | 依据 | 如果不实施的风险 / 边界 |
| --- | --- | --- | --- |
| cacheVersion提升 | 解析验证不需要；正式持久化新解析结果时需要区分解析版本 | [事实]旧缓存已固化错误样式，valid检查只比较version；[判断]版本用于区分结果，不负责迁移 | 不能只把11改大触发全量自动重建；这会进入旧破坏性parse路径。第一阶段独立输出不会与旧11混用 |
| generation | **暂缓**，不新增 | [事实]没有已复现跨isolate双写；[判断]一次parse的返回正文和chapters已可保持内存关联；既有ReadPage还有本地请求/预览令牌 | 日后热切换多代缓存可能需要它，但编号本身不能校验内容或保护文件；无此场景不预加 |
| contentSha256 | 解析验证不新增持久字段；将来保留现有TXT/meta格式并持久接入时，优先评估这一项 | [事实]当前无内容配对校验；[判断]同一次构建记录TXT字节hash可发现旧meta配新TXT | 能检测错配但不能恢复，也不能证明DB目录正确。独立测试可直接比较字节/测试hash；不因此建设恢复系统 |
| source fingerprint | **复用已有size/mtime**；不默认新增整书SHA字段 | [事实]已有sourceSize/sourceModified；实书验证已有SHA；[判断]不需重复持久化 | size/mtime不是强身份，不能证明被替换但同stat的源相同；遇不确定旧源就停止升级，不猜旧数据相容 |
| chapters元数据 | 运行时结果必需，**新增持久字段暂缓** | [事实]LocalBookResult已有List<LocalChapter>及start/end；DB已有目录 | 测试必须拿同次parse的目录；若未来要在重启时跨文件/DB重放事务，再单独证明需增加，不能先复制一套持久目录 |
| 双文件发布与恢复 | **通用恢复方案暂缓**；隔离输出不需要替换真实旧对 | [事实]现在TXT→meta不是原子配对；[判断]最安全的本阶段选择是根本不覆盖旧对 | 将来若持久接入，应最低做到临时写、校验、失败不消费错配；两个rename不等于事务。中断后先停止该书，恢复协议另评估 |
| DB章节目录核对 | 使用新结果时核对正文和目录是必需；**真实DB自动更新暂缓** | [事实]service可能重建正文后仍用旧offset | 隔离DB只从同次parse结果建立并校验；真实旧目录保持。任何未来接入必须先核对，不能借此自动清库重建 |
| 旧代缓存备份 | 保留旧缓存及资产必需；**新增多代备份机制不必需** | [事实]当前parse先删图片；[判断]独立输出根可避免触碰旧资料 | 保持原路径原文件就是保留，无需为未发生的覆盖再建generation目录。若未来批准覆盖，才需经验证的完整旧对/资产备份 |
| 旧书签offset映射 | **明确暂缓，未批准** | 可见文字未必变；内部offset可能变，但本阶段可以隔离运行并阻止不兼容升级 | 受影响旧书不能自动启用新缓存；保留原书签并报告，不删、不重建、不重置 |
| isolate并发协调 | **通用框架暂缓**；隔离验证逐书await；已有ensureCache合并先保留 | 正常EPUB没有自动全扫；手动重扫重叠仅源码可达、未运行复现 | 将来上线若证实竞争，优先修该入口/等待正在执行的读写；不能只调用cancel就宣称已终止IO，不先做全应用锁 |

**[判断] 最小方案不是原十项全部打折实现，而是第一阶段不执行旧缓存替换。** 若业务要求本阶段即在真实库自动应用，则必须先把这一新增要求明确化，不能以“测试要通过”为由暗中恢复原来的迁移/快照设计。

## 5. 缓存改动的最小必要方案

### 5.1 推荐：计算结果先与真实持久化分开

**[事实]** 当前 `parse()` 已在写文件之前拥有 `fullContent` 和 `localChapters`；但返回的 `LocalBookResult.fullContent` 在179设为空字符串，调用方再读文件。`LocalBookResult` 本身已有fullContent/chapters，无需为验证再新建“通用快照”模型。

**[判断]** 拟议最小分离只发生在 EPUB parser 内：

1. 把现有“读包→构建上下文/CSS→章节→fullContent”作为一个可独立调用的计算步骤（拟名 `buildContent`），返回同次生成的正文和已有LocalChapter列表。正常parse包装和验证入口都复用该核心，不复制旧parser。
2. 该步骤不默认写正式缓存。图片处理必须接收明确的独立输出目录或测试资产映射；**在调用 `_extractImages()` 之前**决定目标，禁止先删旧资产再拦截TXT写入。验证使用新建空目录，每次有独立目标，不能用真实资产目录作“临时路径”。
3. 内存验证直接将返回片段送现有PageProvider/Painter；需要覆盖Service/197链接链路时，在隔离工作区写当前协议的TXT/meta，从同次parse结果建立内存DB/测试DB目录。该测试存储不新增生产缓存字段。
4. 同一次验证按书顺序await，固定cwd和显式资产目标；不并行对同一输出写parse。使用测试库时不继承真实SharedPreferences，也不启动用户阅读会话写进度。
5. 记录旧证据与新结果差异。若准备进入真实旧库，单独做只读兼容复核；未过门槛不调用真实root下parse/saveChaptersToDb，更不能复用编码重扫入口。

只需一个EPUB内部计算/持久化边界，不需要依赖注入框架、通用缓存管理器或通用任务调度。若实施者发现不能在表列文件内完成这种分离，应先报告实际阻碍，不把整个服务层改造为快照架构。

### 5.2 真实库接入前的最小停止规则（不做自动修复）

本阶段不发布到真实资料库，所以不新增生产自动升级流程。以下是后续接入必须遵守的安全合同，不是要求现在实现全部UI/存储逻辑：

- 有旧缓存/目录/书签/进度时，禁止单独升cacheVersion后沿 `_initReader` 的旧无条件重建路径运行新parser。
- 阅读中发现缓存失效或TXT与目录不能证明对应，停止该次章节/anchor读取；不得先ensureCache重写TXT再用旧ChapterInfo切片。将来若要改此处，最小改动是明确返回“需要重新核对该书”，不是自动迁移。
- 检查失败不能被catch转换成普通正文字符串继续分页并保存页码；不能让默认第0章/第0页经 `_saveProgressSync()` 写回。后续如需产品级错误提示，只在该EPUB错误分支处理，不改变正常进度系统。
- 手动编码/规则入口不能绕过上述保护：特别是4137的先删目录和parse中的先删图片。首个安全接入可在EPUB分支阻止此类未获准升级，再按证据决定是否调整入口；不改TXT原操作。
- 未证明兼容时保持旧缓存、旧目录和记录，可在已确认配对有效的旧数据上继续旧版本阅读；若旧数据本身不可用，明确报告无法读取，不伪装为新结果成功，也不重置数据。

不添加“失败后每次翻页自动重试升级”，不扫描整库，不自动清理被保留的旧缓存或原测试文件。

## 6. 书签、阅读进度和旧目录策略

### 6.1 第一阶段保持什么

**[决定]** 真实书签表零写入；真实book进度、临时进度文件、原章节目录零迁移。新解析结果只在隔离数据中验证。旧原文件和缓存/资产保留，不迁移TXT、在线缓存或SharedPreferences。

### 6.2 如何做兼容判断而不发明历史投影

1. 读取已存在的旧缓存证据与对应目录副本；新解析写独立目录。先比较章节身份/顺序、原文范围、可见块、换行、anchor和链接目标。
2. 分开报告原始缓存长度、章节start/end和PageProvider实际输出offset。图片路径仅作为可解释的存储位置差异列出，不用“去掉所有marker”的单一字符串比较代替三种坐标。
3. 用当前真实PageProvider/书签控制器在两侧测试同一pagePos和固定配置，观察实际目标。无需复制历史投影函数、计算迁移表或写回bookmarks。
4. 旧缓存缺失、源变化、替换规则历史不可知、章节范围变化，均标记“兼容性未证明”。不要把字符串长度刚好相等、某几个书签未移动、现有页数相同当作全书兼容证明。

**[判断]** 仅body text-align的修复有希望保持可见文本不变，但不保证内部offset不变。即使某份书的全部现有定位都通过，第一阶段仍不自动写真实缓存；后续可根据证据决定更小的接入策略。新导入且没有历史定位的场景，不需要旧书签迁移，也不必因此设计整个历史迁移系统。

## 7. 拟议文件与函数修改清单（尚未实施）

| 文件 | 第一阶段拟议工作 | 本次收敛后不做 |
| --- | --- | --- |
| `lib/model/local_book/epub_parser.dart` | 保留原DOM范围；替换fromArchive/withDocumentStyles来源；`_htmlRangeToPlainText/_htmlToPlainText`接context；从parse分离可返回fullContent的计算步骤；图片输出显式指向验证目录 | 不做旧书签迁移；不默认提高cacheVersion触发旧库升级；不增加generation和chapters持久表单 |
| `lib/model/local_book/epub_document_context.dart`（拟新增） | 原DOM、文档路径、节点边界/anchor索引、range视图 | 不持久化DOM、不重写XML引擎 |
| `lib/model/local_book/epub_style_resolver.dart`（拟新增） | 每文档有序source、csslib AST、有限selector、逐声明级联、text-align计算 | 不建完整CSS/layout/font引擎 |
| `lib/model/local_book/local_book_result.dart` | 优先直接复用已有fullContent与chapters；只有类型契约确需补注释时修改 | 不新增通用EpubCacheSnapshot或generation模型 |
| `lib/model/local_book/epub_content_marker.dart` | 原协议复用，原则上不改 | 不填充固定宽度marker，不重新定义offset |
| `lib/model/local_book/local_book_reader_service.dart` | 第一阶段以隔离数据回归现有服务，原则上不改；若有真实接入任务，单独最小化失效读取停止分支 | 撤回全套snapshot握手、自动DB核对重建、书签映射 |
| `lib/ui/reader/read_page.dart` | 作为现有链路/纯隔离测试调用者；第一阶段不改生产初始化和重扫逻辑 | 撤回通用generation回填、自动升级流程、历史坐标投影接口 |
| PageProvider / Painter / ReadView / ReadConfig / DB schema | 作为验证对象保持算法和配置语义 | 不为历史迁移抽取一套投影，不改分页/字体/偏好架构 |
| EPUB专项测试/隔离probe | 新增context、scope、selector、cascade的准确断言，复用Service与197链接测试 | 不把缺少字体/标题/表格等能力写成新失败门槛 |
| pubspec.yaml / lock | 本轮不改；后续直接使用csslib所需声明仍需批准 | 不新增其它依赖，不进行升级清理 |

需要明确：以上是**实现和验证可批准的最小范围**，不包含在真实用户库自动启用新解析的授权。实施时若要更改上述“不做”项，必须给出新证据与范围说明。

## 8. 必须通过的测试清单与后续测试区别

本轮只设计测试，未运行产品、未构造修改版、未破坏缓存复现竞争。已有“197/197”等是上一轮结果，不冒充本轮通过。

### 8.1 第一阶段必需

| 类别 | 输入 | 预期和通过判据 | 可复用材料 |
| --- | --- | --- | --- |
| 原始上下文 | html/body class/style、外层section/div、深层TOC start/end；body起止、重复片段文本 | 原parent链参与匹配；只输出[start,end)，不复制祖先anchor，不串文档；异常边界有诊断，不偷偷追加整篇 | epub_parser_test、epub_archive_xml_contract_test；原设计D1–D6 |
| 真实body继承 | 《大数据时代》原SHA `98fb6c011cb114a0dfd5910276322f4b982cca55490e05c333756832531d8799`；part0023 body.calibre | 原CSS→computed justify→block marker→TextLine逐层对应；记录来源。中文无空格扩字距不是本阶段修复条件 | 上轮structure/trace、layout probe；固定条件少量图像辅助 |
| B/C隔离 | B link base+b.css、C link base+c.css，同名.scope；无引用rogue.css；交换ZIP顺序 | B=center/C=right；先读C再B结果同；未引用CSS不生效；跨spine各自继承 | 上轮合成fixture设计 |
| 样式顺序 | link→style→link；合法/后置非法import；嵌套、重复引用、循环、相对目录、媒体条件 | source order按实际来源展开；重复引用不能全局去重；循环有限停止；未知条件不宽化；相对路径按当前资源文件 | 原设计S2–S8，新增准确source trace断言 |
| selector | tag/class/id/compound、后代、直接子代、属性存在/值比较；不支持伪类/命名空间/组合子 | 命中集合符合支持清单，属性不泄漏，child不等于descendant；未知整组拒绝保条件 | 原设计M1–M5；不拿html库错误实现作期望 |
| cascade | 一个id对11个class；inline normal对sheet important；重复声明；inherit/initial/unset | 元组字典序、important、同block后有效声明；继承只传值不传优先级；块对齐不被首个span冒充 | 原设计C1–C6 |
| 现有链路 | 返回正文+同次chapters→隔离TXT/meta/DB→Service→PageProvider/Painter | 章节区间对应新正文；页/行alignment来自作者计算；有代表性center/right/justify对照，不以无异常为通过 | epub_parser、page_provider_format、text_page_painter测试 |
| 197真实链接 | 原197个href与原目标，使用新结果的同次目录 | 197/197找到准确规范target、所属章节、非空目标行；高亮结束恢复；页码不硬锁旧数字 | actual_epub_probe_test.dart、actual-epub-regression.json |
| html/xhtml回退 | .html缺失/.html与.xhtml共存/错fragment/错目录/编码路径 | 保持现有精准回退；本阶段不改目标解析函数仍需回归 | epub_html_link_compatibility_test |
| 图片/脚注/参考文献 | 既有图片、连续空anchor、脚注链接、参考文献段落 | 不丢内容、anchor、可点击目标及既有图片尺寸；不要求新增上标、斜体、内嵌字体、环绕 | epub_image、epub_content_marker、read_view_link、feedback/highlight测试 |
| TXT/在线 | 原样例和配置、普通样式字符串与缓存读取 | 新DOM/CSS不进入该路径；正文、目录、定位和缓存行为不改变 | txt_parser、chapter_provider_source_lookup、web_service_reader_service测试 |
| 用户配置 | 缺key、显式默认/非默认、全局/按书；justify/indent/字号/行距 | 不改键或值，不把默认当未选择；原开关适用范围保持；按固定配置观察新作者对齐 | read_config、read_config_provider_appearance；旧设计P1 |
| 数据保护 | 有旧TXT/meta/资产/目录/进度/书签的受保护测试目录，生成隔离结果 | 旧文件hash和旧记录逐项不变；输出路径全部落独立根；失败时不写第0章/第0页，不调用迁书签路径 | 现有保护清单和隔离DB方法；新增白名单副作用断言 |
| 坐标风险复核 | 真样本旧缓存副本与新结果；left→justify、图片对齐包装、嵌套range；代表性pagePos | 分开记录可见文字/原始长度/章节区间/真实分页offset；发现差异可正确报告并停止升级，**不要求自动修好旧offset** | 调现有PageProvider/BookmarkController，禁止复刻历史投影 |

代码实施后的常规全量测试和静态分析仍属交付质量要求；它们不证明未实现的排版正确。Windows Release/候选/旧库上线应按后续明确授权决定，不在本轮执行或暗含于本文结论。

### 8.2 不作为第一阶段验收条件

| 暂缓能力 / 测试 | 原因 |
| --- | --- |
| 作者h1–h6完整字号/层级、重复标题彻底修复 | 需要中间格式和标题策略；第一阶段只保上下文和现有输出，不补齐全部显示 |
| 嵌套粗体/斜体、任意sup/sub基线、字体族和内嵌字体 | 需要行内样式与字体/几何链路；不把这些旧缺陷归咎于本阶段失败 |
| 复杂表格、float/环绕、分页规范、RTL/竖排、完整CSS | 超出有限selector/text-align和现有renderer能力 |
| 历史offset精确映射、旧规则历史恢复、语义书签系统 | 本轮明确未批准迁移；第一阶段以保留和停止为合格处理 |
| 自动缓存恢复、持久generation、跨进程写入锁、通用调度 | 未证明为解析验证所需；只在明确接入故障或复现后定向处理 |
| 大规模截图或重新运行成熟阅读器 | 上轮机制研究已完成；第一阶段用source→computed→现有输出的证据链 |

原设计K1–K4中“精确更新offset”“新旧目录/书签联合事务”“generation恢复”从本阶段必需测试删除，改为本节的**不写旧数据、差异可识别、升级可停止**。图片、脚注等仍做既有行为回归，但不把新增能力混进去。

## 9. 风险、停止条件及架构结论

| 条件 | 行动 |
| --- | --- |
| 新结果与旧文字/范围/内部offset不同，历史定位不能证明兼容 | 记录单书原因，停止该书自动升级，旧资料保持。隔离解析正确性测试可继续，不启动迁移任务 |
| 当前parse会触碰真实资产/缓存，独立输出目标无法证明 | 在 `_extractImages` 前停止；不得靠事后restore证明安全 |
| 新标记暴露StyledSegment索引/分页几何问题 | 给具体输入和错误位置；如果会破坏197链接或现有脚注，阻止该版本放行，不自动重构分页器 |
| 需要在本阶段支持旧库热切换/中断恢复/多进程并发 | 先明确新增需求，再用真实触发条件提出局部方案；不以架构完整性加字段 |
| parser核心无法与持久写入有限分离，或必须改偏好/DB/字体系统才能完成目标 | 停止实施计划扩展，列影响文件和成本，等待确认 |
| 真实CSS依赖未知selector、media、namespace等 | 保留条件/诊断，不放宽；列本书支持限制，不偷偷美化作者样式 |

**[判断] 当前证据不支持“第一阶段必须依赖大规模缓存、分页或定位架构重构”。** 同次parse已经有正文和章节列表；现有renderer已接受text-align。有限的解析分离和隔离验证足以验证目标能力。旧库部署有真实风险，但它不等于必须先开发迁移系统。若实际修改后证据推翻这一判断，再暂停报告。

## 10. 修订后实施顺序与工作量

以下仅为批准后估算，不是本轮动作：

| 步骤 | 工作 / 验收 | 预估 |
| --- | --- | --- |
| 1 | 核对HEAD；分离EPUB计算步骤/独立资产目标；证明旧文件零写入 | 0.5–1人日 |
| 2 | 完整DOM、TOC范围、每文档link/style/import与路径作用域 | 1–2人日 |
| 3 | 已有csslib契约、有限selector、逐属性cascade与text-align接入 | 1.5–2人日 |
| 4 | 真书/B-C/197链接/配置/TXT在线回归、坐标差异报告、全量/分析 | 1–2人日 |
| 合计 | 第一阶段解析及隔离阅读链验证，**不含旧库上线与历史迁移** | 约4–7人日 |

原设计8–12人日中缓存快照、自动offset兼容和故障恢复工作撤下，不是把它们压缩进更短时间。若随后批准真实库接入，应基于第一阶段单书输出差异再估算；目前没有足够运行证据给出可靠迁移成本。

本轮完成后等待确认的是上述收敛范围及未来csslib直接声明；不请求或默认取得历史书签更新权限。用户批准前不开始编码。

## 11. 本轮证据、检查与交付边界

### 11.1 核查依据

- [成熟阅读器研究](E:/AI/AiCoding/legado_windows/docs/EPUB_REFERENCE_RESEARCH_STATUS_2026-11-06.md)及相邻固定源码EVIDENCE JSON。
- [被修订的第一阶段设计](E:/AI/AiCoding/legado_windows/docs/EPUB_STAGE1_IMPLEMENTATION_DESIGN_2026-11-06.md)，本轮保留原文件，冲突项以本文为准。
- [EPUB构建与写缓存](E:/AI/AiCoding/legado_windows/lib/model/local_book/epub_parser.dart:101)、[旧图片目录处理](E:/AI/AiCoding/legado_windows/lib/model/local_book/epub_parser.dart:974)。
- [正文读取与目录](E:/AI/AiCoding/legado_windows/lib/model/local_book/local_book_reader_service.dart:176)、[目录保存](E:/AI/AiCoding/legado_windows/lib/model/local_book/local_book_reader_service.dart:249)。
- [初始化worker](E:/AI/AiCoding/legado_windows/lib/ui/reader/read_page.dart:141)、[初始化顺序](E:/AI/AiCoding/legado_windows/lib/ui/reader/read_page.dart:875)、[手动重扫](E:/AI/AiCoding/legado_windows/lib/ui/reader/read_page.dart:4087)。
- [字数预加载取消](E:/AI/AiCoding/legado_windows/lib/ui/reader/chapter_word_count_controller.dart:45)与[读取](E:/AI/AiCoding/legado_windows/lib/ui/reader/chapter_word_count_controller.dart:79)、[实际分页offset](E:/AI/AiCoding/legado_windows/lib/ui/reader/provider/chapter_provider.dart:439)。
- [现有结果类型](E:/AI/AiCoding/legado_windows/lib/model/local_book/local_book_result.dart:3)、[DB目录DAO](E:/AI/AiCoding/legado_windows/lib/data/dao/book_chapter_dao.dart:12)。

本轮只读复查的旧实书证据：

| 文件 | SHA256 |
| --- | --- |
| `build/epub-layout-qa/evidence/book-0-before.txt` | `468b83c4c43513e54b92b93f76bdaf8a46a6995ee888e2beaf006231df44772a` |
| `build/epub-layout-qa/evidence/render-before.json` | `f13d3581e42e930fa6473bb81b634ca938fe77d676a74c8283272539228a11f5` |
| `build/epub-layout-qa/evidence/loaded-resources-summary.json` | `b33f6bf289f85d1a093f64ece4f37e6c28ce1d260794d8a758e7f9ff7565f38f` |

这些是修改前结果，不含新parser实测。未下载成熟项目，未运行GUI，未执行真实缓存删除/损坏实验。

### 11.2 本轮范围

仅新增本文，检查UTF-8、源码引用、文件白名单和保护哈希，做本地中文文档提交及Bundle本地备份。按本任务“仅暂存新增设计报告”的明确白名单，不另改WORK_LOG、产品、依赖、版本、测试代码。421 个保护文件哈希已复核一致，原 9 个未跟踪文件均保留；正式dist、候选、Release、用户DB/偏好、阅读进度和书籍缓存保持原样。提交与Bundle验证信息放最终交付消息，不为了写入自身提交号反复修改本文。

**本轮没有实施产品修复或旧书升级。第一阶段是否编码，等待用户明确批准。**
