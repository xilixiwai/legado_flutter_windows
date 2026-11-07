# 结构化证据与执行计划

适用源码：`e37066da`，2026-11-08本机测量。主报告控制在2000字内；本附件承载明细。机器数据、原始采样、探针输出、覆盖率和保护摘要分别见本目录 JSON。完整日志和可执行探针留在 `build/quality-audit-20261108/`，没有合入产品测试或触发产品版本变更。

## 证据口径

- **C**：读取实际源码确认调用、条件或存储行为；不代表统计发生率。
- **A**：本轮隔离自动化运行确认；合成用例不代表所有实书/网络站点。
- **G**：模型GUI实测；本轮没有，耗时0分钟。
- **U**：用户人工验收；本轮没有。历史确认不算本轮。
- 自动化探针故意断言当前错误现象；绿色表示复现成功，不表示问题已修复。实施时将其改为正确行为契约并放入正式测试。

## 主要流程及实际成本

| 流程 | 实际入口、模块与调用 | 观察和边界 |
|---|---|---|
| 启动 | `main.dart:88`→Binding/SQLite预加载→PathUtils/日志/WindowUtils→PrivacySessionRoot；`:242 _switchDatabase`→临时进度ready→AppDataScope | `:213 firstFrameMs`可能只对应切库加载页，不包含进程创建成本。 |
| 数据库/书架 | `app_database.dart:467`→LazyDatabase→NativeDatabase.createInBackground；`bookshelf_provider.dart:58/101`→BookDao→实体转换/分组/排序→notify | schema16；数据库执行已后台化，映射仍在UI isolate。loadBooks已有Future合并，不可泛称重复刷新。 |
| 本地登记/识别 | `local_book_import_service.dart:102 addBookFromFile`→扩展名/存在/非空检查→Books；ReadPage打开才扫描 | TXT/EPUB按扩展名分流；EPUB内部检查ZIP/container/OPF/spine，不在导入时完整解析。 |
| TXT首开/重扫 | `read_page.dart:141/65`→compute worker→采样编码→quickScan/fullScan→splitOversize→ChapterInfo→保存目录 | 流式扫描已有isolate；不是整本扫描都堵UI。无标题兜底及无换行硬切有编码边界缺口。 |
| EPUB首开/缓存 | worker→`EpubParser.parse:103`→ZIP/DOM+每文档CSS→marker文本+图片+meta；`_EpubDocuments:1546`复用文档上下文 | `fullContent`已返回，quickInit仍在`:166`重读落盘缓存。worker未带私密根。 |
| 本地读章 | `local_book_reader_service.dart:67`→TXT随机区间读取；EPUB`:176`→ensureCache→资源目录计数→`:216 readAsString`→substring | EPUB offset是UTF-16字符位置，TXT是字节，不能直接互换成同一seek。EPUB目前每章O(全书字节)。 |
| 在线正文 | ReadPage初始化→BookChapterListService目录LRU/DAO→ChapterPreloader→WebService或`BookContentService.getContent:369`→Dio/WebView→规则→CacheDao | 目录缓存已有按库隔离；正文static inflight的URL键仍跨库。合成override验证，无真实网络。 |
| 清洗/结构化/布局 | `read_page.dart:1842 _prepareChapterContent`→清洗/重复标题/替换→图片→字数；`chapter_provider.dart:382 paginate`→StyledSegment→Paragraph→TextChar/Line/Page | 仍有完整章节多次字符串投影；分页同步位于UI isolate。不能将所有投影都视为可删除：锚点与搜索坐标有不同契约。 |
| 绘制/翻页 | TextPagePainter→共享character几何；ReadView→五种动画/选择/命中→ReadPage._nextPage/_nextChapter | 章内翻页复用pages；正常切章新建PageProvider，故微基准的同实例分页命中不能冒充实际切章速度。 |
| 滚动边界 | `read_page.dart:1990/2016`→读取目标章→独立PageProvider→`_boundaryPreviewPages`；`:2579`消费已有页 | 明确复用预览，不是每个滚动切章都重复分页；但Map无容量淘汰，只有`:2961`替换规则刷新整体清空。 |
| 搜索/高亮/链接 | `:4582 _searchAllChaptersIncremental`→每章读取/清洗→仅EPUB displayTextForSearch→TextSearchService→ReadView/Painter区间；链接`:2990`→anchor所属章→加载→定位 | 搜索单章又复制SearchHit对象；主要成本先处理EPUB重复IO。非EPUB样式投影不一致已复现。 |
| 阅读位置/书签 | `:2337 _saveCurrentPosition`页面串行写→DAO→Bookshelf内存；退出`:690`→ProgressWriteQueue；书签`:3616/3683`→Provider/DAO→Controller | 跨会话仍主要保存章索引/页码；窗口/字体变更的精确字符恢复为既定限制。书签标题身份是当前缺陷。 |
| 偏好/菜单/浮窗 | ReadConfigProvider预览防抖、保存偏好；ReadPage稳定菜单key；LyricsOverlayService→伴生进程/pipe worker→原生命令→TTS | 没有证据支持再改菜单状态机。原生悬停计时器有hide/destroy清理；本轮原生已有测试启用，真实鼠标体验未验收。 |

## 排序与候选项目

排序优先数据归属/文字完整性，其次可量化的普遍开销和身份错误。概率列为触发条件，而非捏造用户发生率。成本为单人开发加针对回归估算，不含发布/迁移和人工长读。

| 顺序/ID | 当前问题与证据 | 影响/触发条件 | 最小方向及修改范围 | 预期收益、成本/风险 | 相同条件验证 |
|---|---|---|---|---|---|
| 1a Q1 | 私密worker生成公共正文缓存，private文件不存在；C+A，`read_page:65/141/921`、`path_utils:8` | 私密EPUB首次解析/重扫；正文/图片归属错误，可能二次解析 | worker参数显式携带目标缓存根，在解析前初始化；检查构建去重键。ReadPage/PathUtils/Parser少量入口 | 阻止跨作用域落盘，消除该路径的重复构建；约0.5–1日，中风险 | 两章合成EPUB真实compute；public产物必须0，private有效；再测切库中迟到worker，不读真实私密书 |
| 1b Q2 | 两库不同正文规则并发只发1次请求，两者均得“甲库正文”，第二库缓存null；C+A，`book_content:395` | 同URL请求重叠，旧库请求尚未结束；规则/登录上下文可能不同 | inflight绑定DB/请求语义，明确forceRefresh与回调的归属；保留同请求去重 | 防跨库结果复用；约0.5–1日，中风险 | 原Completer+两内存库，甲乙各自内容和缓存；同库同语义仍1次，取消/失败可重试 |
| 2 Q3 | UTF8无标题30003字节切3段，10001汉字→9999正确+5替换；UTF16LE 15001→10000正确；C+A，`txt_parser:1008/1115` | 无目录/长段无换行；每个不对齐边界稳定复现 | 在选切分点处按检测编码对齐；保持连续覆盖与大小上限，不重写章节识别 | 防止正文损失和整段错码；1–2日，中风险，目录边界变化须隔离评估 | UTF8/GBK/GB18030/UTF16LE/BE、BOM、无换行，分段解码拼接等于原文；范围无缺口/重叠 |
| 3 Q4 | EPUB N章搜索读取N次整本；200章2.26MB，逻辑读取452.08MB；C+A，`reader_service:216` | 所有EPUB切章、搜索、字数预载，图多时还重复目录枚举 | 先给单次搜索/字数任务一个有界只读快照；正常阅读随后评估会话快照/字符索引。保留UTF16坐标、源指纹及库归属 | 算法对照2832→727ms、减74.3%；逻辑读量减99.5%。1–2日，中风险；不是产品已获收益 | 交替顺序、各3预热9样本；命中位置/文本必须全等；目标中位≤现基线50%、逻辑读≤2S，测RSS及取消；数值为验收目标 |
| 4 Q5 | chapterUrl保存显示标题；同名A/B均matches且先取A；C+A，`read_page:325/3656/3683`、`bookmark_controller:159` | 重复标题或标题替换；可能误跳/误删其他章书签 | 使用现有chapterUrl等稳定身份，显示名只展示；旧记录明确兼容，不自动迁移真实数据 | 消除确定性身份混淆；1–2日，中风险（旧书签/目录重扫） | 两同名章不同URL、替换前后标题，真实ReadPage跳转及删除只命中目标；Controller探针只是第一层 |
| 5 Q6 | 边界预览10/50/100章保存10/50/100项，100章480594字符对象；C+A，`read_page:435/2044` | 滚动模式连续访问不同章，窗口参数变化还增加键 | 有界相邻章或LRU/字符预算；审视字体族/规则版本失效；图片retainExisting同样纳入释放 | 内存保留由历史访问量改为固定预算；1–2日，中风险（双页/滚动/TTS衔接） | 同101章探针，10/50/100后缓存≤约定预算；反向切章/窗口缩放/搜索定位回归；RSS辅助、对象数主要 |
| 6 Q7 | “甲𠮷😀乙”→“甲乙”；C+A，`read_page:1806`；分页`:1012`按码元 | 所有正文格式的扩展汉字/emoji；不是坏编码输入 | 清洗复用保留有效代理对逻辑，布局/命中须同时处理codepoint/字素与UTF16 offset | 保留合法正文；1–3日，中高风险；仅换正则不足 | 清洗、布局、搜索、复制、翻页和组合字符/ZWJ；当前直接分页未抛错，不能宣称必崩 |
| 7 Q8 | `.hide{display:none}`标题隐藏而p仍出现；C+A，`epub_parser:911` | EPUB stylesheet隐藏普通元素/祖先 | 遍历入口统一尊重computed hidden；隐藏子树、锚点策略一起明确 | 补齐通用规则；0.5–1日，中风险，新解析offset变化 | 外部/内嵌CSS、inline、!important、祖先隐藏；既有标题/列表/链接回归；不自动升级旧缓存 |
| 8 Q9 | TXT `前文 **目标** 后文`原搜索offset5、显示offset3；4字EPUB强调计46字；C+A，`read_page:4690`、`word_count:225` | TXT/在线含样式标记，EPUB带元数据 | 统一可见文本投影与offset契约，字数计可见字符；保留作者标记，不随意清掉正文星号 | 消除跨格式行为差异；1–2日，中风险 | 不同格式相同内容命中offset/高亮/复制一致，字数=4；跨行跨页与关闭样式均测 |
| 9 Q10 | 字数加载getAllCaches再过滤；1000×1万字符SELECT中位93.9ms；C+A成本、C调用链，`word_count:202` | 在线缓存较多后打开本地书 | DAO按prefix/kind/bookUrl筛选；历史wordcount行缺kind须兼容 | 少传送无关大字符串，目标读量与本书字数行数相关；约0.5日，低中风险 | 同1/10MB无关cache夹具，数据结果相同、读取行数只含本书；测打开任务而非只SQL |

Q1/Q2作为一个“资料库归属”优先批次，分别小提交、分别验证；随后Q3、Q4。Q5/Q6已有明确价值，不因文件较大而做无目标拆分。每项实施前重跑自身基线，完成后仅在相同机器、配置、数据、模式下比较；性能提升必须伴随行为结果一致，不能靠删内容或缩小样本取得。

## 其余质量观察及不立项范围

| 分类 | 事实 | 处理 |
|---|---|---|
| 已证重复 | BookmarkProvider增删已reload，ReadPage随后再次loadBookmarksByBookUrl；相同查询/映射/通知至少两轮 | 随Q5收敛一次刷新责任；未单独量毫秒，不单开重构项目 |
| 已证重复、收益未知 | DB beforeOpen重复15次已存在列ALTER、默认分组upsert；已有后台连接 | 保留历史自愈能力；重开DB整体20.1ms，不能把它全部归因DDL。没有对照先不删 |
| 已证健壮性缺口 | EPUB缓存截成空串、meta及源未变，isCacheValid仍true | 新缓存未来记录长度/提交状态或原子写；不每次整本hash。未模拟真实磁盘故障，不提供发生率 |
| 已证有限实现 | 当前缓存v11没有涵盖此前各排版版本区别；旧缓存不会自动补最近样式；跨会话保存页码不保证重排后正文落点 | 既定兼容边界，不包装成“清历史缓存优化”；任何迁移需另立方案 |
| 可能风险 | 会话尾段异步保存不在退出进度屏障；Provider在await后notify；搜索Overlay退出时未立即remove | 本轮未注入慢DB/快速dispose验证；不称已数据丢失/泄漏 |
| 可能风险 | 边界预览key不含fontFamily；static字宽cache无容量上限；普通字宽测量TextPainter未显式dispose | 可随Q6增加字体切换/资源计数探针；不把源码迹象当RSS泄漏证明 |
| 非质量问题 | RSS和规则订阅、单书/整书源迁移、预留DAO有不同粒度与维护决策 | 保留；零import和代码长度不是收益依据 |
| 有效既有机制 | EPUB文档DOM/CSS上下文复用；目录20本LRU按DB隔离；预加载取消/任务合并；菜单key修复；监听器/定时器大多有释放 | 不为了统一抽象而替换，也不重复立项已修A1/A2 |

## 功能完整性检查矩阵

“回归通过”仅指本轮现有测试，不代表全部书籍均兼容。

| 能力 | C源码/A本轮自动化 | G模型 / U用户 | 剩余边界 |
|---|---|---|---|
| TXT编码/识别/大段 | 编码/章节/oversize既有测试通过；新增Q3复现字符切断 | 无/无 | GB18030/UTF16BE新增兜底矩阵留给修复 |
| EPUB正文、目录、样式 | archive/xml、heading/emphasis/script/paragraph/list/image pipeline与geometry通过 | 无/无 | Q8普通hidden遗漏；完整表格、SVG、ruby、竖排、float、内嵌字体不是现有限引擎承诺 |
| 在线正文 | book_content real_chain使用本机HTTP和规则；失败/回退/预载/取消既有测试通过；Q2复现 | 无/无 | 真实站点和登录挑战live用例未启用，不根据本机HTTP宣称互联网可用 |
| 中英/数字/URL断行 | word_wrap/跨行页高亮/命中几何既有测试通过 | 无/无 | Unicode保留/字素不足Q7；真实复杂文字字形未评估 |
| 搜索/高亮/选择/复制/链接 | EPUB各geometry、read_view_link、word_wrap、gesture通过；Q9跨格式offset差异 | 无/无 | 不代表系统剪贴板/真实鼠标手感验收 |
| 目录/进度/书签 | 章节导航、progress queue/temp scope、bookmark controller通过；Q5新探针证明身份缺口 | 无/无 | 跨会话重排位置、旧书签兼容、极端关闭竞态未全测 |
| 缓存 | scope/cache tests通过；Q1/Q2/Q4/Q6以及空缓存探针发现遗漏 | 无/无 | 本轮无真实旧缓存重建；图片大包缓存验证成本未测 |
| 菜单/浮窗/TTS | read_menu_layout、原生伴生程序self-test、TTS纯逻辑回归通过 | 无/无 | 多屏DPI、鼠标穿透/拖动、长时音频需用户体验；TTS插件缺失被既有测试按环境处理 |
| 异常输入/资源缺失 | 现有空文件、坏ZIP、缺OPF等测试通过；新增截短缓存仍判有效 | 无/无 | ZIP炸弹/恶意深嵌套/磁盘满并发写故障未做压力注入 |

## 性能测量边界与最小补充

| 指标 | 本轮状态 | 后续最小方案 |
|---|---|---|
| 真冷启动/热启动 | 未提供数值；当前首帧标记可能仅加载页，未运行日常EXE | 独立Release+独立profile/cwd；进程开始、首帧、书架ready分别记录。新profile和已建profile各≥10次；OS冷启动需明确重启/页缓存控制，否则只称进程冷启动 |
| 点击打开至首屏可用 | 未测真实端到端；已拆出解析、读章、分页、绘制组件 | 隔离入口/自动路由到合成书；记录点击/路由发起和正文已布局可命中事件，首次缓存缺失/已命中各≥10次 |
| 首次解析/缓存打开 | EPUB组件7次；每次删除合成txt/meta后解析，删除时间包含；OS缓存warm；TXT扫描7次 | 固定字体/窗口/内容散列复测；有图片包另做一组，不能外推无图片样本 |
| 切章 | 实际LocalBookReaderService+PageProvider连续10章，7次 | 再补ReadPage请求至正文ready；保持范围说明，不能把10章合计当单章P95 |
| 翻页/绘制 | 章内已有pages；离屏picture记录与raster各30次，分别16.37/35.35和18.49/40.54ms中位/P95 | Profile/Release FrameTiming、输入时间戳、动画中build/raster分别记录；离屏JIT不是GPU帧率，不用16.7ms直接判卡顿 |
| 搜索 | 5k/50k/500k稀疏及密集命中；EPUB50/200章；另9对算法对照 | 新实现同全部hit位置和文本比对，RSS/取消同步验证；真实网络搜索另列 |
| 内存 | benchmark当前/峰值RSS；实际ReadPage预览map加速访章10/50/100/100，确定保留对象规模 | 独立进程采空闲/开书/搜索/关闭/30分钟阅读；记录PrivateBytes/WorkingSet/GC与存活对象。当前测试RSS包含JIT/引擎/分配器，不能定位所有差额 |

覆盖率：非生成、已被LCOV采集的215个文件共35118可执行行，命中17360（49.43%）；仓库未被采集文件另列JSON，未伪造其可执行行分母。ReadPage43.28%、ReadView76.53%、分页91.53%、Painter88.48%、EPUB79.56%、TXT78.83%。这说明“部件覆盖高、编排契约缺失”，不代表百分比高就功能完整；新缺陷在全量绿色时仍能复现。

用户人工验收只需在相应修复交付后选择一轮：正常公开/私密切库；UTF多语言样本搜索并复制；重复标题书签跳转；连续滚动前后切章；正文注释链接；浮窗移入移出/拖动；高DPI和30分钟阅读/TTS。未修复前不要求用户反复点软件验证源码已确认问题。
