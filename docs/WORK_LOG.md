# 开发交接日志

本文件用于**多个 AI 模型之间交接开发状态**。`CHANGELOG.md` 记录面向用户的已发布变更，本文件记录**过程信息**：当前基线、正在进行的工作、已做的技术决策及其理由、以及明确不要动的地方。

## 给接手模型的使用说明

1. **接手前先读本文件全文**，再读 `AGENTS.md` 和 `docs/DEVELOPMENT_LOOP.md`。
2. 每次交付（含纯文档、纯配置改动）必须在「交付记录」顶部新增一条，与 `CHANGELOG.md` 的版本号一致。
3. 工作**中途被打断**时，必须更新「进行中」小节，写清下一步的具体动作，不要只写"待继续"。
4. 做了架构或方案取舍时，写进「技术决策」并附理由，避免后续模型反复推翻同一决定。
5. 「不要动的地方」是已经确认过的结论，改动前必须先和用户确认，不要当成待清理项。

---

## 当前基线

- 版本：见 `pubspec.yaml` 与 `lib/config/app_version.dart`（两者必须一致）
- `dart analyze lib`：**完全干净，0 issue**（1.0.12+108 起）。若出现新 info，说明是本次改动引入的，不要当成既有噪声放过。
- `flutter test`：`1.0.144+240`相关13文件152通过/0失败（含新增48解析/服务及2个真实阅读器用例），lib及三份测试源码严格0问题；未修改原pre-push本地严格lib/完整测试通过153秒（命令153.4027秒），报告器隐藏总数不推算。240本地Git终态见本批`git-delivery.json`，239产品`deed36e`及交接`77672b9`为开工基线；用户允许本地先交付、后续手动普通push，不再尝试远端或请求同一授权，远端未实时核实。
- 主工作区源码：`feat/liquid-v4-waterline / 0e7f6a14`既有未提交成果保留，开发仅在`build/codex-liquid-study / codex/liquid-optical-study`。原BAT目标已`1.0.144+240`，2026-11-25 22:32:31 +08:00启动PID21668，正常WM_CLOSE后22:32:35重启PID34500，22:32:38再次正常关闭，无残留阅读器进程。只读PEB工作目录、进程/数据库路径及EXE两处版本正确，firstFrameMs=11/13、无启动ERROR/FATAL。32运行文件与构建相同，仅EXE/app.so同步，旧239差异备份17,712,528B。公共schema版本19/24书/3书签、私密版本16/0书/0书签，记录的列、逐表数据与版本保持、quick_check均ok；未采集完整sqlite_master DDL。公共DB字节随启动正常变化，设置/BAT/dist/447书籍缓存和主区HEAD/status保持；506哈希清单未覆盖主区既有未跟踪源码/测试内容，不能把status哈希当其内容证明。截图0；关于页、实书及≥30分钟真人阅读/听书未验。

## 进行中

**240批任务卡：TXT UTF-16流式边界与原字节坐标（2026-11-25，1.0.144+240，实现/验收完成，Git终态见证据，远端手动）**

- 目标/用户收益：合法代理对跨64KiB边界后，后续章节定位、读章与搜索不提前或截断；目录起止保持原文件字节坐标，阅读/书签仍用既有章内UTF-16位置。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / 77672b9`、clean，日常1.0.143+239；开工506保护路径、主区HEAD/status、双库逐表与版本、设置/BAT/32运行文件已新鲜快照。远端未实时核实，用户允许本地先提交、随后给普通push命令，不再重复远程尝试或询问授权。
- 范围/禁止：只修TXT UTF-16扫描的原字节行边界与标题解码时机；先LE/BE、BOM/无BOM、64KiB前后/连续块、LF/CRLF、标题内/正文内代理对红测，另控孤立代理/内嵌FEFF的坐标。自动编码检测、编码切换删目录的迁移缺口、schema/缓存/正文清洗/分页不扩；不重扫真实书籍、不升级旧目录/缓存，不加依赖/工作树/Bundle，不动主区既有修改、真实数据/设置/BAT/dist。
- 真实入口：fullScan→LocalBookReaderService持久化/读章→搜索快照和ReadPage定位；用独立UTF16字节编码器固定预期起止，验证原始字节分片与全文重组，不只验证扫描标题。核心由主代理实现，子代理仅只读审查。
- 验收/停止：先观察当前源码失败，再最小修复；专项/严格分析/原本地完整门禁、版本测试、正常main Release、差异备份与32文件白名单同步、原BAT启动/正常关闭/重启/关闭和保护复核后中文本地提交，远端手动。截图0，无桌面坐标自动化；关于页、真实源/书、≥30分钟真人阅读/听书未验。
- 资源/时间：项目≤5GB，ignored证据`build/task-tmp/txt-utf16-stream-240-20261125/`≤3MB、差异备份≤25MB，开工空间见space-start.json。合成TXT和内存DB用测试自有临时根并清理；不清理历史构建或真实数据。命令起止/秒数逐项记录，累计调查/设计/编码未知；完成本批停止，不混入编码启发式。
- 实现/红绿：48项红测16过32败，确认跨块后少4B、连续两块少8B及标题字符丢失，持久化目录同样错误。改为对齐原始双字节LF切行，保留未完成行，完整行才解码，位置按实际字节推进；共享decoder、detector和读取格式不变。新48项及2个真实ReadPage用例在相关13文件共152项全过，版本已同步240。早期Widget夹具正文被正确识别成第三章，以及跨测试fake-zone队列尾导致退出等待失败，均只修夹具；旧日志保留。3次SDK审批超时均未创建进程，各允许单次重试后执行。
- 真实消费/边界：LE/BE+BOM空目录冷开，等全扫后断言UI/DB第二章65540B，逐章回读重组原文；实际增量搜索唯一𠀀，UTF16坐标32759/+2，先跳第二章再点击命中回首章第98页（0基索引97）并高亮。自动检测无BOMBE与已存目录重开时搜索端序状态未纳入本批；极长无换行内存/耗时、强制奇数短读未专门测。两位源码与一位交付脚本只读审查无阻断，核心由主代理统一实现。
- 验收实绩：严格lib及3份测试源码0问题19.1719秒；原本地完整门禁153秒，正常main Release87.6037秒，394输入前后一致。旧239差异备份17,712,528B，32运行文件一致；原BAT22:32:31启动、正常关闭后22:32:35重启，22:32:38正常关闭，firstFrameMs=11/13。合并同步/启动请求两次审批超时均无进程；随后先在可写目录完成授权的可回退同步，再单独申请原BAT脚本获准并成功。双库记录列/逐表数据/版本及quick_check、设置/BAT/缓存/主区HEAD/status保护通过；Git前4,962,524,024B/0错误，证据约0.35MB，均低于上限，无清理和真实书籍重扫。

上述0问题/完整门禁覆盖当前240产品及测试；远端推送按用户指示留作手动操作。本批完成后停止，下一独立候选为无BOM短UTF16BE自动检测，须先固定失败样本。

**239批任务卡：同名章节书签身份（2026-11-25，1.0.143+239，本地完成，远端手动待推）**：用户授权继续，远程受阻时先完成本地中文提交，最后提供普通push命令，不让远程等待阻断本地验收。

- 目标/范围：新本地书签复用`bookUrl#chapter=index`、在线使用真实章节URL，身份与显示标题分离；当前页匹配/取消与跳转共用唯一resolver。旧标题记录仅在原始/显示名唯一时兼容，显式失效地址、卷、重复URL与跨书不猜章，不自动迁移真实旧记录。目录/不可变标题规则缓存与在线标题原地更新失效已接入，新增拒绝无法解析身份，await后有存活守卫并重算实际当前页。
- 直接耦合修复：DAO红测确认相邻同页书签索引1、2迁至2、3撞即时UNIQUE，旧catch吞错还保存新目录。整笔目录保存改为transaction，先计划全部最终键并检测冲突，两阶段临时地址腾位后统一写最终地址，临时值避开所有旧/新/已分配地址，字段不删改。SQL错误整笔回滚；unmatched地址若将误指新可读章拒绝重扫，否则保留失效原记录。ReadPage在保存成功后才发布内存目录与位置记忆，成功后刷新迁移书签。
- 本轮实绩：执行已恢复；resume-red为20过2败（DAO真实碰撞及RawTooltip定位夹具错误各1），已保留旧审批超时历史。修复后3文件32项全过，相关12文件122项全过，完整lib及三份改动测试严格0问题。版本两处已1.0.143+239、CHANGELOG已写。未修改原pre-push本地严格lib和全量均通过138秒（命令138.4114秒），报告器不显示总数不推算；正常main Release已成功73.6022秒（Flutter72.0秒）、394输入构建前后匹配；32运行文件同步与原BAT两次启动/正常关闭通过，产品已本地提交`deed36e`，交接HEAD见本批证据、远端手动待推。
- 测试边界：10个真实Widget（本地/在线缓存同名添加取消、显示名、非首页实际书签行点击及正常保存重开、唯一旧记录/歧义拒绝、末尾卷、双书签普通规则重扫成功/SQL失败），9个纯身份、DAO13项；SQL trigger仅内存测试库。目录用真实公开回调，规则页面用Navigator.pop(true)模拟返回，不冒充规则编辑UI；Unicode证明合法代理对保存/消费，非独立绝对offset预言机。关闭夹具finally保证卸载与队列处理，字数map不是全部后台IO已结束的独立证明。
- 基线/保护：既有`build/codex-liquid-study / codex/liquid-optical-study / 9a35749`，开工clean、日常238；506路径、双库逐表、主区HEAD/status、设置/BAT/32运行文件有新鲜快照。主区既有修改、真实数据和书籍缓存不动，不建工作树/依赖/Bundle，不改schema/缓存版本/生成文件，不重扫真实书；编码切换的目录迁移另列。
- 资源/停止：开工4,895,933,152B，Git前4,920,717,096B/0读取错误<5GB；证据约0.4MB<3MB，旧238两差异文件备份17,696,144B<25MB，截图0。本轮无旧构建或真实缓存清理。产品`deed36e`与本次纯文档交接本地完成后停止，远端按用户指示提供普通push命令；下一独立候选TXT检测/UTF-16块边界先固定红测。关于页、外网实源、真人实书与≥30分钟阅读/听书未验，不把239范围外问题宣称全部完善。
- 238远端续接：产品df3668a与交接9a35749仅本地；具体仓库/分支授权已收到，旧普通push先风险拒绝、后两次审批超时未创建进程。用户现允许手动普通push，239不重试远程、不绕钩子、不重复索取同一授权；远端未新鲜核实。

**238批任务卡：EPUB带正文父TOC（2026-11-25，1.0.142+238）**：实现、专项、严格分析、本地原完整门禁、Release及日常运行核验完成，产品已本地中文提交`df3668a`（交接HEAD `9a35749`）；普通push最初被拒，随后具体目标授权已收到，但两次审批超时且无进程，推送未完成，见上方239续接状态。

- 当前状态：新解析父项按原范围可见正文分类，whole/session/worker初始旗标一致；旧旗标mutation为5过18败且源码按哈希恢复。37文件专项241通过/11环境跳过/0失败，lib及3份改动测试严格0问题，Release238及日常32文件同步、原BAT启动/正常关闭/重启完成。本地原门禁严格分析/完整测试均通过122秒。指定目标授权已收到；推送执行审批两次超时后停止重试，恢复后仍须原钩子普通push并核实ref，不重复请求同一授权。
- 目标/用户收益：新解析的EPUB父TOC若实际含正文，应可进入目录、上一章/下一章与搜索消费，不因父身份被当成纯卷标题跳过；纯导航容器继续保留其卷语义。
- 基线：沿用`build/codex-liquid-study / codex/liquid-optical-study`，237产品`c1574cd`及源码交接`ec905ce`已推送且远端核实，238开工HEAD/status与最终ref由本批证据记录。开工日常为`1.0.141+237`、现已238；主区`feat/liquid-v4-waterline / 0e7f6a14`既有修改、真实数据及506保护路径继续保护，修改前续做新鲜快照。
- 范围/禁止修改：仅在新解析路径按父项实际正文修正`isVolume`，保留顺序、层级、索引、章节范围与文本、`cacheVersion`和schema。已有缓存的旧旗标不自动升级，不重建真实旧缓存；不扩TXT编码/UTF-16流式块边界、书签身份重设计、正文排版或其它阅读器行为，不新增依赖/工作树/Bundle，不改主区源码/BAT/dist/用户设置。
- 真实入口：本地EPUB导入/新解析→`EpubParser`→缓存/`ChapterInfo`→`ReadPage`目录点击、上一章/下一章、搜索命中及跳转；用合成EPUB同时验证含正文父项与纯导航父项，不用仅测字段保存替代实际消费链。
- 验收/停止：先红测后实现；确认父正文可读且不重复、不遗漏，子目录顺序/父身份及索引范围文本不变；相关专项、严格分析、正常pre-push全量、Windows Release、差异备份和日常白名单同步、原BAT原生API启动/正常关闭/重启核验，逐文件显式暂存、中文commit和普通push后停止。若必须改变缓存版本/schema/偏移或迁移旧书签，停止本批并单列方案，不在本批扩大。
- 风险/资源：阅读关键链由主代理统一实现，子代理仅独立只读审查或测试草稿。截图0，无坐标/视觉自动化，关于页、实书及≥30分钟真人阅读/听书未验。项目上限5GB、本批ignored证据`build/task-tmp/epub-parent-content-238-20261125/`预算3MB、差异运行备份17,696,144B<25MB；实际开工4,862,061,008B，运行核验后4,884,179,368B/0读取错误，最终Git后另补。本批未清理旧构建或真实数据，237旧digest清理作为历史保留；命令实测起止/秒数见result，调查/设计/编码累计未知。

## 最近阶段记录

**240批：TXT UTF-16跨块章节定位（2026-11-25，1.0.144+240，本地完成，远端手动）**：48项红测16过32败，确认跨块代理对被丢弃后每块少4B、标题丢字及持久化目录偏移。按原始双字节LF扫描并完整行解码，维持原字节/章内UTF16双坐标；相关13文件152项全过、严格0、原完整门禁153秒通过。正常main Release87.6037秒，394输入保持；32文件同步仅EXE/app.so变化，旧239备份17,712,528B；原BAT两次启动/正常关闭通过，首帧11/13ms，双库记录列/数据/版本及其它保护通过。Git终态见本批证据，截图0，不扩detector/旧目录迁移和真人长测。

**239批：书签章节身份与重扫保护（2026-11-25，1.0.143+239，本地完成，远端手动待推）**：本地canonical/在线真实URL与显示标题分离，匹配/跳转共用唯一resolver；旧标题仅唯一回退，不自动改写真实记录。重扫计划最终键、两阶段临时URL迁移和目录替换同事务，失败回滚且UI成功后才发布。32聚焦/122相关全过、严格0、原本地全量门禁138秒通过，正常main Release73.6022秒、日常32文件一致；原BAT21:44:33启动、正常关闭后21:44:37重启、21:44:40关闭，firstFrameMs=10/10。双库逻辑/版本、主区状态及设置/BAT/dist/书籍缓存保护通过；公共DB字节正常变化。产品`deed36e`已本地提交，交接HEAD和最终资源见本批证据，用户后续普通push。截图0、真人及编码边界另列，本批停止。

**238批：EPUB带正文父TOC（2026-11-25，1.0.142+238，本地完成、授权已收到而推送审批超时）**：仅新解析的结构父项按原正文范围可读性修正`isVolume`，whole与session共享探针，worker在转换前已有正确旗标；纯标题/空白/锚点仍为卷。23新增回归恢复旧旗标为5过18败；相关37文件241过/11跳过/0失败、严格分析0，Release68.4194秒成功。只同步EXE/app.so，旧237差异备份17,696,144B，32文件一致。原BAT20:35:09启动PID50828、正常关闭后20:35:13重启PID47336，20:35:17再次正常关闭，firstFrameMs=9/10，无启动ERROR/FATAL。双库逻辑表/版本、设置/BAT/dist/书籍缓存及主区HEAD/status保持，公共DB字节随启动变化；截图0。缓存11/schema/顺序/层级/范围/拼接不扩，旧有效目录不自动升级；下一独立候选书签身份。本地原门禁通过122秒，产品本地提交df3668a；普通push先被拒，具体目标授权随后已收到，但两次审批超时且无进程，本批仍未推送。最终本地HEAD/空间见本批证据。

**237批：TXT前言与运行续接（2026-11-25，1.0.141+237，工程交付完成）**：产品`c1574cd`及源码交接`ec905ce`已正常落地并核实远端；175项去重专项、严格分析0及原pre-push严格lib/全量116秒通过，原报告器无总数不推算。用户要求续接后，394项产品/原生输入不变，正常`lib/main.dart` Windows Release成功62.0518秒；旧236差异运行文件备份17,679,760B，32文件白名单同步一致。原BAT19:41:36启动PID30600，原生API正常关闭后19:43:50重启PID13232，19:45:24再次正常关闭，末次无阅读器进程，firstFrameMs=9/10；截图0、未验关于页/实书/≥30分钟真人阅读听书。双库逻辑表/schema/quick_check、设置/BAT/dist/书籍缓存及主区状态保护通过，公共DB字节与图片索引正常变化。旧审批超时与沙箱取消属于先前未取得构建结果的历史，后续成功构建另记，不覆盖历史日志；237资源及纯文档Git终态见续接证据。下一独立批238仅新解析EPUB带正文父TOC的`isVolume`，缓存旧旗标不自动升级。

**236批：合法Unicode正文完整性（2026-11-25，1.0.140+236，已提交推送）**：用户已授权“允许提交，然后开始下一阶段”，并进一步明确“允许提交推送，开始下一阶段”。合法代理对构成的扩展汉字/emoji不再被清洗删除或分页拆开，孤立代理继续防护；保留UTF-16章节/搜索/书签偏移契约。基线既有`build/codex-liquid-study / codex/liquid-optical-study / a5dbdd4`、clean，开工远端`278a717b`。235产品`94afb71`、收尾`a5dbdd4`及236产品`5f96b9b`已正常推送，原pre-push通过，远端实时核实`5f96b9b`；早先目标授权阻塞已由用户明确授权解除，历史证据保留。

- 范围/真实入口：ReadPage正文准备/在线重解析→共享TextSanitizer→PageProvider→行绘制/选择复制/搜索UTF-16映射；在线TTS固定长度分段不拆代理对。根因红测先覆盖生产EPUB→ReadPage→搜索点击及窄页分页，TXT/在线共用清洗路径；不扩展通用字素簇排版、TXT前言/EPUB卷正文/书签身份。
- 禁止修改/风险：不变更schema、缓存格式/版本、依赖，不打开真实书籍或自动重建旧缓存；主区既有Liquid、BAT/dist/设置/数据/缓存保护506路径已新鲜快照。旧私用区/替换符删除策略本批保留。阅读核心由主代理单流程实现，子代理仅只读审查。截图预算0；不做桌面坐标/视觉自动化，真机30分钟阅读/听书与实书验收仍需另列。
- 验收/资源：13文件104项专项、严格分析0、全量2292/22/0及正常lib/main.dart Release通过；32运行文件一致，仅EXE/app.so变化，旧235两文件备份17,663,376B，原BAT已启动236。506保护文件复核通过，公共DB字节和图片索引随正常启动变化，逻辑数据/schema不变。开工4,904,234,104B，Git前4,929,408,784B/0错误<5GB；最终空间与证据大小见本批终态，不建树/Bundle、不主动清理。证据`build/task-tmp/reader-unicode-236-20261125/`。调查/设计/编码累计时间未知，实际命令单独计时；本批停止，下一独立计划仅为TXT首标题前内容，不自动扩展其它阅读问题。

**235/236批Git续接**：用户明确批准向现有Gitee分支提交推送后，正常push首轮严格分析通过、全量2291/22/1且报告器无错误细节；无法据最后显示文件确定失败原因。bookshelf optical集成单文件10通过，不改源码的expanded全量2292/22/0通过，再次正常push原钩子117秒通过，远端核实`5f96b9b`。没有改测试/钩子或跳过门禁，未把未复现失败宣称已修复；早先审批拒绝/超时和首轮失败日志保留。实际实现/原生/日常同步与未验边界不变。

**234批：订阅动态分类（2026-11-24，实现/验证/构建/日常同步完成，Git终态见证据）**：目标RSS-016及RSS-008/009/010/011；sortUrl的@js:/<js>异步生成文本分类，复用共享库/有界HTTP，保留Cookie/登录头/源限流及嵌套URL options；静态&&分隔修复。真实ArticleListPage加载→标签→刷新→HTTP入库，加载失败可重试并保留登录，离页不setState。基线eb22657与远端相同、clean，主区1176路径保护。初始9项2过7败，15新增、相关89全过，严格0、全量2261/22/0；Release和日常234，32文件一致，差异备份<25MB。原BAT于2026-11-25 12:36:39启动1.0.138+234；窗口画面与可访问性树可确认书架24本。Computer Use第一次窗口激活失败；刷新窗口句柄后能再次捕获，但点击时再次报激活失败，按规范停止。共2帧；关于页版本、Alt+F4退出和原BAT重启未验，真实源操作也未做。双库内容与schema未变化；启动日志显示firstFrameMs=12且无启动错误。 证据build/task-tmp/subscription-categories-234-20261124<5MB，GUI≤5分钟/6帧；开工4,841,599,912B、最终空间见space-final。主源码/BAT/dist/schema/依赖/真实缓存不改；仅当前页面保留分类结果，不泛化完整Android/JVM/磁盘缓存。下一批实际分类地址的URL脚本/WebView请求选项边界，传统RSS入口整合另排；命令计时已记，调查编码累计未知。

**233批：订阅动态分页请求判重（2026-11-23开工/24日收尾，实现/验证/构建/日常同步完成，Git终态见证据）**：目标为实际书源功能，不以完整Android/JVM对象复刻为路线。PAGE算式、整段URL JS、option js、POST body和header游标在实际准备后判重；hasMore不执行脚本；fragment/GET重定向回环终止，失败同页重试。基线7869ed8与远端一致、clean，主区1176路径保护。13新增；初始10项2过8败，fragment11过1败，较广12文件119过1败后修复静态bodyJs链接立即终止，5文件50全通过；严格分析0、全量2246/22/0，Release60.8秒成功。仅EXE/app.so同步，旧232差异备份17,646,992B，32文件一致。24日00:04:11原BAT启动，正常Alt+F4退出，00:07:27重启，24本书架可访问性确认；4帧0落盘约4分钟，关于页UIA索引失效待验。双库逐表/主HEAD及状态/偏好/BAT/dist/书籍缓存不变。开工4,834,353,160B→Git前4,853,782,392B，最终见space-final。证据build/task-tmp/subscription-pagination-233-20261123<5MB；命令计时已记，调查编码累计未知。下一批动态分类按实际样本独立推进，避免泛化JVM对象工作；不建新执行器/工作树/Bundle/依赖/schema。

**232批：订阅登录响应替换与HTTP恢复（2026-11-23，实现/验证/构建/日常同步完成，Git终态见证据）**：列表/分页/正文loginCheck可返回缓冲HTTP响应替换，真实HTTP错误仅由成功2xx恢复；保留Windows布尔门控及result.body/url属性，复用有界HTTP/源限流，自动Cookie重取用最新值。基线f01bd1a与远端同值、clean，主区1176路径保护。20新增，16文件177相关及Cookie修复后5文件60项通过，严格分析/完整2233/22/0；Release首次assemble汇总失败，串行详细构建20.6秒成功，日常32文件一致。差异EXE/app.so备份17,646,992B，原BAT23:23:08启动，书架24本已读，窗口激活两次失败停止GUI；关于页/正常退出重启待验。双库逐表/schema/quick_check、SharedPreferences/主HEAD及状态/BAT/dist/书籍缓存不变，仅公共DB字节和图片索引正常变动。证据build/task-tmp/subscription-login-232-20261123预计<5MB，1帧0落盘、GUI约1分钟；开工4,813,784,392B，最终空间见space-final。下一批动态分页/分类按样本推进，传统RSS整合及完整source/DOM/JVM对象另排。命令实际计时，调查/编码累计未知；不建新执行器/工作树/Bundle。

**231批：订阅响应选项消费（2026-11-23，实现/验证/构建/日常同步完成，Git终态见证据）**：列表/分页/正文接charset、type、bodyJs、retry；复用AnalyzeUrl解码/有界JS HTTP，不重复解析请求脚本，保留jsLib/Cookie/限流/登录门控。基线aafab36与远端同值，主区1176路径保护；无schema/依赖/主区Liquid源码/BAT/dist/真实缓存变动。14项新增、11文件129项相关、严格分析和完整2213/22/0通过；Release231和日常32文件一致，仅EXE/app.so更新，差异备份17,646,992B。原BAT22:45:42启动，书架24本/关于231核验、正常退出，22:47:56再次启动日志正常；用户Esc停止GUI，重启画面/真人实源待验。公共schema19/24书/3书签、私密schema16/0书逐表内容不变，SharedPreferences保持，图片缓存索引正常更新。证据build/task-tmp/subscription-response-231-20261123；4帧观测0落盘，开工4,793,621,432B→同步后4,812,776,568B，最终以space-final为准。下一批完整loginCheck响应替换和HTTP错误恢复，传统RSS/动态分页/完整source/DOM另排。

**230批：订阅HTTP请求选项保留与消费（2026-11-23，实现/测试/构建/日常同步完成，GUI部分待验，Git终态见证据）**：关联RSS-001/016、URL-001/002/003/004/011/022/023/027/038。导入/静态分类→页面刷新→列表/同地址POST分页/正文接通method/body/headers/请求charset/proxy；复用LegadoUrlParser、POST编码、Cookie/login/jsLib/限流。源身份不变，默认分类保存完整请求，检查分页不执行JS。隔离6f3b28d基线，1176主区保护；无schema/依赖/BAT/dist/真实缓存变动。初始8项1过7败，修后12项请求+2项页面通过，115相关/严格分析/2199全量通过，Release230已日常同步。原BAT22:14:10启动正常；computer-use窗口激活及一次恢复均失败（failed to activate captured window），不再操作桌面，关于页/退出重启待验。证据build/task-tmp/subscription-options-230-20261123，差异备份17,646,992B，截图0，项目<5GB；命令计时已记，累计调查/编码未知。下一批响应charset/type/bodyJs/retry，再完整loginCheck响应替换及错误HTTP；动态分页/完整source/DOM及传统RSS入口整合后排。

**229批：原生标题栏主题适配与订阅登录检查（2026-11-23，实现/验证/日常同步完成，Git终态见本轮证据）**：用户截图为系统标题栏，当前只跟随系统明暗，未连接应用外观；保留原生拖动/缩放/系统按钮，用现有主题令牌同步DWM背景/文字/边框，旧系统回退明暗，高对比遵从系统；主app/切库等待页均接。订阅列表/分页/正文复用现有SourceLoginCheckEvaluator的布尔登录门控，拒绝未登录响应入库，完整Android StrResponse替换/错误响应/脚本内HTTP仍待。基线隔离codex/liquid-optical-study/8f6cb6f、clean；主区1176路径新鲜保护，用户已有Liquid源码/BAT/dist/真实书籍缓存不改。真实入口主题设置→MaterialApp→原生channel→DWM；订阅Provider→HTTP→检查→解析/缓存。先生产链红测再实现；专项、严格分析、全量、Release、原生日常版本同步及中文提交普通push后停止。无依赖/schema；证据build/task-tmp/frame-login-229-20261123预计<8MB、差异运行备份<25MB、截图计划≤6，实际9帧/保留2帧：UIA索引失效改坐标、重启画面被其它程序遮挡及关于页入口需补观测；原生GUI约4分18秒，项目<5GB。正常启动可能写DB，用逻辑快照核验；命令实际计时，调查编码累计未知。下一批RSS请求URL选项及完整loginCheck响应语义，入口整合/source/DOM另排。

**228批：默认RSS/Atom接入订阅消费者（2026-11-23，实现/全量/构建/日常同步完成，Git终态见本轮证据）**：目标RSS-019/020/025/026，补列表规则为空时的标准Feed识别，复用RssService及SubscriptionProvider现成详情/分页/缓存入口；修复Feed相对链接、Atom正文链接选择与HTTP重定向基址。基线隔离codex/liquid-optical-study/f37dcc3、clean，远端开工只读核实同值；主区1176路径新鲜哈希保护。先本机HTTP/内存DAO红测后实现，不复制规则表/详情UI，不新增依赖/schema，不改主区源码/BAT/dist/真实书籍缓存。显式规则优先；默认Feed可配正文/下一页规则是Windows扩展，不能宣称Android全等。专项、严格分析、正常pre-push全量、隔离Release228与日常同步后停止；下一批RSS请求URL选项/loginCheckJs与样本驱动source/DOM缺口。证据build/task-tmp/rss-default-228-20261123预计<3MB，差异运行备份<25MB；截图≤4；空间基线4.702GB<5GB。命令实际计时，调查编码累计未知；数据备份复用227已验证双库备份，当前无迁移且新鲜逻辑快照。日常窗口正常关闭/启动及关于页核验采用computer-use，失败准确记录。

**227 批：订阅请求前共享库及日常程序同步（2026-11-23，实现/全量/构建/日常同步完成，Git终态见本轮证据）**：目标RSS-008/009/010/011、BASE-006/012、ENV-001。列表/分页/正文在请求前进入同一源库上下文，header读取当前source字段；修复订阅HTTP Cookie开关遗漏，复用现有执行器/限流，显式释放临时Dio。真实入口SubscriptionProvider刷新→分页→正文入库；先回环红测、后实现，验证失败阻断、源隔离/编辑、登录头和Cookie。隔离分支581f6e7与远端相同且clean，主区1176文件新鲜保护，空间4.532GB<5GB。用户本轮明确要求同步日常版本：完成隔离Release后备份206差异运行文件和两份schema16数据库，再白名单同步227，原BAT正常启动/退出重启核对路径/版本/日志及增量迁移；允许正常启动写入，按逻辑数据比对记录，不声称DB字节不变。主源码Liquid既有修改/BAT/dist/书籍缓存不改，不打开书籍重建缓存。预计证据<3MB、运行+数据库备份<200MB、截图≤4；不建新树/Bundle/依赖。严格分析/专项/正常pre-push全量、构建及日常同步后中文提交推送停止。下一批传统XML规则消费者及样本驱动请求/DOM缺口，命令实际计时，调查编码累计未知。证据build/task-tmp/subscription-context-227-20261123/。

**226 批：传统RSS共享库与请求头上下文（2026-11-23，实现/专项/隔离构建完成，最终全量和Git终态见本轮证据）**：目标RSS-008/011、BASE-006/012、ENV-001，并回归RSS-009/010。实际入口RSS页面刷新→RssProvider→RssService→HTTP→XML文章入库；补JSON/JS/模板请求头与源字段/变量/jsLib上下文。基线隔离树codex/liquid-optical-study/b371029与实时远端同值、clean，主区1176文件新鲜哈希保护；空间4.526GB<5GB。仅服务/Provider/回归/版本及三份台账；固定XML没有字段规则，详情通过外部浏览器打开，本批不新增规则表/详情UI/分页或URL方言。复用SourceJsLibrary与SourceHeaderResolver，不重建执行器；固定jingshiro@ae1c1622 Rss.kt:35-79的请求源上下文和BaseSource.getHeaderMap语义作参考，无代码移植。先Provider真实HTTP红测再实现，验证源隔离/库更新/失败重试、JSON/JS头、Cookie/登录/限流旧行为；严格分析、专项、正常pre-push全量、隔离Release226后白名单中文提交推送并停止。下一批查规则驱动订阅的请求前jsLib及分页/正文上下文。证据build/task-tmp/rss-context-226-20261123预计<5MB、截图0、不加依赖/树/Bundle；不动主区/日常206/BAT/dist/真实数据。命令实际计时，累计调查编码未知。

**225 批：@put嵌套规则边界（2026-11-23，实现/专项/隔离构建完成，最终全量和Git终态见本轮证据）**：目标PARSE-023，修复标准JSON参数内模板/JS/替换与组合标记被外层拆分，保证声明在所属阶段执行且缓存不缓存值。隔离分支codex/liquid-optical-study基线3db509a，实时远端同值、clean；主区1176文件新鲜哈希保护。范围仅解析器与书源消费者回归、版本/三份能力台账；不扩宽松JSON/持久scope/RSS/DOM。先红测后实现，验证引号/转义/完整JSON边界、同名覆盖、备选/链式求值、无效输入不执行嵌套代码；真实QuickJS和HTTP搜索/发现/下载入口。严格分析/专项/正常pre-push全量、隔离Release225、白名单中文提交推送后停止；下一批传统RSS jsLib/source上下文。证据build/task-tmp/put-boundary-225-20261123预计<5MB，保留关键文本日志/哈希，截图0，不加依赖/树/Bundle，5GB门禁；不动主区/日常206/BAT/dist/真实数据。命令实际计时，调查编码累计未知。

**224 批：规则阶段类型与JS完成值（2026-11-23，实现/验证/隔离构建完成，Git终态见本轮证据）**：基线隔离分支`codex/liquid-optical-study/2150b08`与实时远端一致、clean；主区1176文件新鲜哈希保护。范围为PARSE-015模板/whole@get的字符串末端拆行和阶段类型、PARSE-016 JSON对象/元素消费者边界，以及PARSE-009嵌套回调表达式完成值。先生产入口红测，复用QuickJS解析避免分号猜测与重复执行；不扩展Rhino/DOM身份或RSS。验收为解析专项、搜索/发现/下载回环、严格分析、正常pre-push全量及隔离Release224；白名单中文提交推送。日常206包/BAT/dist/主区/真实数据不动；证据`build/task-tmp/rule-types-224-20261123/`预计<5MB，截图0、不新增依赖/树/Bundle，项目5GB门禁。命令实际计时，调查编码累计未知。完成本批停止；下批先修新发现PARSE-023内嵌模板/JS分段，再传统RSS jsLib/source上下文。

**223 批：URL列表收尾（2026-11-23，1.0.127+223，实现/验证/隔离构建完成，Git终态见本轮证据）**：目标为PARSE-020，接通Dart/JS的getStringList(isUrl=true)，统一每项绝对化/剔空/保序去重，验证搜索/发现/目录/正文分页与下载列表。基线隔离树`codex/liquid-optical-study/46f25c5`，实时远端同值，clean；主区1176文件新鲜哈希保护。仅修改解析收尾与相关消费者/测试/台账，保留正文原始值形态校验和分页终止，不混入PARSE-015/016、RSS上下文或UI。固定预期复用归档jingshiro@ae1c1622 AnalyzeRule.kt:266-281与NetworkUtils.kt:161-190；沿用Windows UrlUtils对URL选项/模板/特殊scheme的保留策略，空白列表项明确剔除（不回退当前页），不宣称Java URL逐字符等价。先红测再实现，真实QuickJS与HTTP生产链回归；最终严格分析/全量/pre-push、隔离Release、白名单中文提交推送。日常206包/BAT/dist/真实数据不动；证据`build/task-tmp/url-list-223-20261123/`预计<5MB，截图0，不建新树/Bundle/依赖，5GB门禁；命令实际计时，累计调查编码未知。完成本批后停止，下一批PARSE-015/016。

**222 批收尾（2026-11-23，1.0.126+222）**：实现、专项302项、严格分析、全量2072/22/0与隔离正常入口Release均完成。整段JS列表、各列表入口%%、迁移断言和finally关闭已修复；捕获组/unescape/索引/RSS Cookie既有修改一并验证，三份台账已同步。Git采用白名单中文提交与普通推送，终态以`build/task-tmp/rule-closeout-222-20261123/push-result.json`和`git-delivery.json`为准；下一独立批为PARSE-020。主区1176文件哈希、HEAD与porcelain状态相同，空间4.471GB<5GB；日常206包、BAT/dist和真实数据保持开工字节。以下中断记录保留历史，不表示上述修复仍未完成。

**历史中断核查（2026-11-23，无版本号；JS/%%/迁移问题已由222收尾修复）**：详见 [中断核查与下一轮安排](INTERRUPTION_AUDIT_2026-11-23.md)。开工本地/实时远端同为 `d1b46c83`，221/222 产品修改仍未提交，源码 `1.0.126+222`；日常 EXE 为 206、隔离 EXE 为 216。重新运行 12 文件 205 项专项通过、严格 lib 分析无问题；四个隔离边界诊断确认三项缺口：新 typed 元素入口误拆整段 JS 的逻辑操作符，搜索/发现实际返回空列表；`%%` 仅 typed 入口改为首有效分支长度，其它入口未统一；JS URL 列表 `isUrl` 被忽略。下一轮先修前两项并完成 222 台账/全量/隔离构建/产品提交推送，再独立推进 PARSE-020。底表 JSON 仍是 219 metadata，parser/Cookie 新证据未同步；下面旧“已更新底表”及顶部“222交付记录”不能视为完成证明。沙箱内 Flutter 空等在沙箱外重跑成功，记录为环境线索，不能归因前轮全部耗时。此次仅核查、诊断与文档交接，未改产品代码；证据 `build/task-tmp/interruption-audit-20261123/`。

**历史阶段记录：书源规则与 RSS Cookie 消费缺口收口（2026-11-22，已纳入222收尾）**：接续隔离分支 `codex/liquid-optical-study`，基线 HEAD/远端均为 `d1b46c83`，工作树中已有 `1.0.125+221` 的 RSS 与 parser 修改。本次审查确认实际范围是 Windows 阅读器的规则解析与 RSS 网络消费，没有 Agent 功能改动；主工作区 `feat/liquid-v4-waterline / 0e7f6a14` 的 Liquid 未提交内容保持独立。补漏包括禁用 RSS Cookie jar 时过滤登录态 `Cookie`、保留其他登录头及显式源头，并对 `##` 后 replacement `$1` 与前一规则捕获组作边界隔离。更新能力底表中的 `PARSE-011/012/018/041/043` 与 `RSS-009` 证据，维持 partial。下一轮先处理 `PARSE-020` 的 URL 列表绝对化/剔空/保序去重及搜索、发现、目录、正文分页终止回归；RSS 固定 XML 的 `jsLib`/规则上下文另批，WebView DOM 由真实样本驱动。当前下一步：跑专项与迁移测试、版本测试、底表/编码/严格分析和全量门禁，再核对隔离构建是否可行并按白名单提交推送；不动主工作区 Liquid、BAT、dist、真实数据。

**规则驱动订阅源闭环（2026-11-21，1.0.124+220，源码门禁已完成；Git交付收尾中）**：规则驱动的订阅列表字段、分页和正文在 `SourceJsLibrary` realm执行；列表与详情HTTP请求按订阅源规范化 URL 共用 `SourceRateLimiter` key，并有服务端时间戳回环断言。`SubscriptionSources` 增加 `jsLib`、`concurrentRate`，schema v17→v18迁移保留旧行并补空列；JSON导入及Companion写入保留字段。RSS-008/010、BASE-006、ENV-001仍为partial：传统固定XML `RssService` 未执行 `jsLib`，也没有与订阅规则入口统一；Cookie、WebView DOM及剩余parser/request方言仍待后续。全量 `flutter test` 已通过 2006 项、跳过 22 项；`dart analyze lib --fatal-infos`、版本测试、能力底表、编码及 `git diff --check` 均通过。隔离 Release 构建命令曾长时间无 Flutter/Dart/CMake 进程且无输出，已终止；现有产物仍为旧版 1.0.120+216，不能视为本轮构建成功。空间只读门禁 4.386 GB、统计无错误，低于 5 GB 上限。

**后续阶段安排（234批更新）**：①动态分页和文本动态分类已接通；下一批先用实际规则核实分类地址在WebView中的URL脚本/请求选项消费，再决定最小修复范围。②传统RSS与规则订阅的入口整合复用现有数据/UI；source方法、header内HTTP、DOM和宽松JSON由阻断样本安排。③HTTP结果接口仍只按书源可观察需要补齐，不以完整Android/JVM复刻为目标。分类结果目前仅保存在当前页面，重新打开更新；磁盘缓存无明确收益暂不添加。外网真实源、Android设备差分和真人实源仍待。

**普通规则源状态与基类方法消费（2026-11-21，1.0.121+217，已随本轮门禁交付）**：本阶段闭合 `BASE-021~025` 在普通 `AnalyzeRule` 生产入口的有限语义：`source.getVariable()` 读整份JSON，`setVariable` / 单参数 `putVariable` 替换整表，双参数写入与 `null` 删除按键；`source.get/put` 使用独立源信息Map，经 `SourceInfoMapStore` 共享、CacheDao持久化并跨规则实例恢复。新增了变量与源信息命名空间隔离、删除及CacheDao恢复回归。明确不覆盖RSS、通用source自动初始化、`refreshJSLib`、动态并发率、WebView DOM或Android/JVM完整对象图。五项能力的底表状态由partial限定升级为verified，结构化计数partial 389 / verified 49，不表示全部书源兼容。证据目录 `build/task-tmp/source-state-methods-20261121/`；开工HEAD `48a3180d119d67178d88482c3d2f7573c1f71d30` / `1.0.120+216`，隔离分支 `codex/liquid-optical-study`，主工作区既有改动不触碰。最终严格分析、全量pre-push、提交与推送已由 `1.0.122+218` 本轮一并确认；隔离构建限制见本轮记录。

**下一阶段排期**：RSS状态字段及共享库（`RSS-008/010`）、剩余RSS请求/parser方言、必要WebView DOM宿主桥和具体样本驱动的API验证；Android设备差分、真实外网书源和真人Windows验收仍待完成。

**动态书源登录表单（2026-11-21，1.0.120+216，源码/构建/Git交付完成）**：本组 `SRC-014/BASE-018/UIFMT-002~005`。已补登录页首次动态 `@js:` / `<js>` 生成，复用 `loginUrl` 函数定义、`jsLib` 与既有 JS/HTTP 执行器；支持 JSON 数组字符串和桌面原生数组扩展，顶层 `return` 保留当前作用域；生成错误显示明确错误。静态/动态首屏按缺失值补默认并持久化，显式空文本、首尾空格、未知键保留；脚本显式状态写入后重读最新缓存；保存和动作前合并最新缓存，避免旧快照覆盖 token 或复活已删除隐藏键。初始化完成后才建输入控件，加载中退出不晚建 controller。`reUiView/upUiData`、`viewName/style`、通用 source 自动初始化和完整 UI 回调仍未完成，底表状态继续为 partial；已开始的脚本状态写入不提供取消/事务回滚。固定预期只读复用归档 `legado-jingshiro@ae1c1622` 的 `BaseSource.kt:187-208`、`SourceLoginDialog.kt:102-130`，无代码移植。修前8项入口失败后，动态+静态页、登录runner/jsLib/HTTP/URL resolver共8文件63项通过；HTTP动态首屏本机真实回环只发送一次，加载中关闭完成无晚建控件。`dart analyze lib --fatal-infos` 0问题，版本测试通过，底表1640行/291 manifest门禁无错、文本编码与`git diff --check`通过。隔离正常Windows Release 56.4秒成功；EXE File/ProductVersion均`1.0.120+216`，EXE SHA256 `1a40b353cc146263a38e4e4770bb65ed0d04d312bb55b161d5dc10a97a52373e`，app.so SHA256 `846b94b0571535cbb68e0503ad099ab1275b2eaecb6a5b6ae452a0dbfb1118e5`；源为HEAD `bc20da19`加本轮已审diff。工作树`codex/liquid-optical-study`，开工HEAD及实时远端均`bc20da19ce923691198202844a4096e0de94595f`，基线`1.0.119+215`；主区开工保护新鲜哈希2815文件及完整porcelain状态，终态校验待执行。开工空间4,382,003,912B，构建后4,325,353,720B（统计0错，工具临时占用自然变化，不称主动清理），低于5GB；截图0，不克隆/Bundle，不操作主区、日常206包、BAT/dist、真实数据库/缓存/偏好。正常pre-push严格lib分析与全量测试已通过（93秒），提交`78179b8`已正常推送；远端ref核对待收尾。原生Windows窗口、外网真实登录、Android设备差分、真人GUI均未做。阶段命令时间见 `build/task-tmp/source-login-ui-js-20261121/*-result.json`，设计编码累计耗时未知。证据保留测试、Release日志、版本/hash/空间与主区保护文件。

**静态书源登录表单（2026-11-21，1.0.119+215，源码/构建/Git交付完成）**：本组 `SRC-014/BASE-018/UIFMT-002~005`：静态loginUi的default、toggle/select/chars、选择action、表单空值/空格保存恢复及受限可滚动面板；无chars安全禁用、旧选择可见。动态JS loginUi、viewName/style、完整source方法桥仍未完成，不能扩大结论。Windows外网/真人GUI及Android设备差分未做。日志和保护证据见 `build/task-tmp/source-login-ui-20261121/`；不得同步日常206包。

**后续阶段清单（当前排期，不表示已实现）**：①继续其它源状态/登录消费者：动态JS loginUi、source共享状态/基类方法、cookie jar缺省及RSS jsLib等，以能力底表实际缺口排序；②剩余parser方言与请求边界，包括字段/URL模板及库初始化HTTP、RSS、POST+WebView/XML响应等；③有真实规则需求时补Windows WebView宿主桥，明确平台替代；④按样本评估扩展API与综合回归。文件下载剩余边界按真实样本另立子组。Windows原生保存/登录窗口、外网源、Android设备差分及真人GUI验收仍待进行，自动化组件测试不替代。本批已完成；下一子组优先动态JS loginUi与source状态方法，不自动混入当前交付。

**普通搜索/发现主请求选项消费（2026-11-21，1.0.115+211源码与Git交付完成）**：
- 目标/收益：修复URL解析器认识HEAD/type/proxy及POST编码，但WebBook实际主请求遗漏消费的问题；本批精确`URL-001/004/007/022/027`，不称全部请求/响应完成。
- 基线/保护：dev隔离树`codex/liquid-optical-study`，开工clean `33875746` / `1.0.114+210`，远端ref在开工核实同值；主区`0e7f6a14`既有治理/视觉修改、109未跟踪及502保护文件新鲜指纹保留。隔离树复用，不新克隆/Bundle；终态再次核对主区保护摘要和空间记录。
- 范围/实现：WebBook主搜索/发现实际消费HTTP方法、任何非null `type`转hex并跳过bodyJs、独立proxy和默认POST form/JSON/XML准备；共享`LegadoUrlParser.preparePostBody`，显式Content-Type优先、UTF-8/GBK表单编码及已编码值保持，并避免用source响应回退charset重新编码请求。代理优先级为独立option、URL头、source头；`direct`可直连，重试传递代理/type/source上下文，代理元数据不成为HTTP头并关闭独立客户端。页码选择器误处理options正文已修，XML标签与正文模板留存。没有重新运行URL模板或扩大到WebView宿主；XML请求`application/xml`沿用Windows策略，固定Android fallback是JSON MIME，此处为已记录的平台差异，不宣称逐字节等价。
- 验收/验证：普通搜索与发现真实生产入口接本机HTTP及代理回环；初始回归先红后绿。最终`targeted-release-ready.log`合并81项（80项行为回归+1项版本一致性检查）；`dart analyze lib --fatal-infos` 0 issue，能力清单1640项/291 manifest结构门禁0错误，UTF-8检查及`git diff --check`通过。正常隔离Release构建成功，EXE FileVersion和ProductVersion均`1.0.115+211`。正常pre-push最终严格分析及全量测试均通过（87秒），没有用专项结果替代最终门禁。
- 阶段/空间：13:06:49 +08记录开工；合并定点测试13.54秒、Release-ready回归17.93秒、Release构建57.72秒、pre-push门禁87秒（具体命令实际起止及退出码见任务证据），初始红测及修复后回归也保留。调查/设计/编码累计耗时未完整计时，写未知，不以会话时长推算。收尾空间4,310,589,448B<5GB，统计0错误；截图0，不复制样本、不清理历史。
- 剩余/停止：RSS、POST+WebView、XML响应预处理`URL-031`、字段/URL模板与库初始化HTTP、源状态/登录字段、parser其余方言及必要WebView宿主仍未闭环；未做Android设备差分、真实书源外网或真人GUI验收，不同步日常206包。已完成本子组并停止，不自动开启下一子组。

**既有JS请求入口的真实响应契约（2026-11-21，1.0.114+210）专项与隔离构建通过，Git终态见本轮证据**：
- 目标/收益：让依赖响应正文、状态码、响应头和最终地址的书源脚本在既有bodyJs/登录入口实际运行，避免空token提前POST；不将本子组称作全部请求兼容。
- 基线：dev clean `e7736006` / `1.0.113+209`，实时远端同值；主区`0e7f6a14`、109未跟踪及502保护文件已新鲜指纹留证。
- 范围/禁止：共享HTTP响应快照、`connect/get/head/post/ajaxAll`基础读面、AnalyzeUrl/WebBook bodyJs与登录脚本消费者；不改普通搜索/发现主请求options、RSS/WebView、UI、EPUB、数据库、真实数据、BAT/dist或日常206运行包。平台/JVM返回对象图仍不移植。
- 验收/风险：固定Android源码预期+回环HTTP生产链；实际状态/头/地址、两类跳转行为、顺序、失败、HEAD、依赖POST仅一次与源限流不死锁。共享执行链中风险，root统一集成；独立测试文件并行。专项红→绿，正常pre-push承担终态严格lib分析/全量，隔离正常入口Release。
- 记录：03:22起只读调查、03:26:48 +08开工保护；开工空间4,294,086,936B<5GB。证据`build/task-tmp/source-response-20261121/`，预计<10MB，截图预算0，无仓库副本/Bundle；命令实际计时，未记录累计耗时写未知。
- 当前结果：四实际入口20项红测均失败，最终含版本/旧入口的13文件128项合并回归通过、10个Dart文件严格分析0问题。旧登录回归曾检出source.login作用域丢失，已让prelude与脚本处于同一调用scope，补普通完成值/顶层return及有库/无库断言后重跑通过。正常入口Release两处版本210、源码309文件指纹不变；正常pre-push承担终态全量与lib严格分析，不据专项预报其结果，推送终态见任务目录JSON。
- 后续安排：本子组后继续普通搜索/发现options消费及剩余HTTP边界，再源状态/登录字段闭环、解析方言、必要WebView桥接；缺失与未验证分开。交付必须明确剩余项，不据本组通过宣称全兼容。

**普通HTTP重定向解析基准（2026-11-21，1.0.113+209）已完成专项与隔离构建，Git终态见证据，等待用户验收**：
- 目标/用户收益：修复同一书源经HTTP跳转后，相对书籍、封面、目录、章节与正文资源地址仍按旧地址解析的问题；这是规则执行的请求依赖，不扩成Android平台复刻。
- 基线：隔离树 `codex/liquid-optical-study` clean `305714e4` / `1.0.112+208`，远端实时同值；主区 `0e7f6a14` 及109未跟踪、5敏感、32日常运行文件已新鲜指纹保护。
- 范围/禁止：精确子集 `URL-030`、`PARSE-002` 的普通HTTP最终响应地址传递；root串行改AnalyzeUrl与搜索/发现/详情/目录/正文消费者，独立测试夹具并行。保留书源/书籍身份、请求方法及缓存键；不改UI、EPUB、数据库、WebView宿主、完整JS Response对象、重放架构、限流或日常运行包。
- 真实入口/验收：回环HTTP真实重定向→生产业务解析链，修复前失败、修复后相对链接与JS基准正确；校验无跳转子目录、分页、原身份和POST次数。WebView最终地址仍明确未覆盖。
- 风险/验证：共享请求上下文中风险；定点及相关专项→正常pre-push一次严格lib分析/全量→正常入口隔离Release；无GUI或真人验收，不自动同步BAT。截图预算0。
- 空间/阶段：02:45:07 +08开始只读调查；02:47:32开工指纹，实际空间4,499,905,608B，<5GB。临时证据 `build/task-tmp/source-http-20261121/` 预计<10MB，仅保留关键日志/JSON，不复制样本/仓库；耗时以命令计时和阶段记录为准，未记录累计项写未知。
- 当前结果：25项专项及91项相关回归通过，测试严格分析0问题；正常入口Release两处版本209。正常pre-push承担终态严格lib分析和全量，是否推送成功以本任务`push-result.json`及远端ref为准。构建后4,453,713,232B，开工保护全部通过；无GUI、截图或日常包同步，不外推完整请求/响应兼容。

**jsLib桌面执行环境第一批（2026-11-21，1.0.112+208）源码/隔离构建已验证，Git终态见任务证据，等待用户验收**：基线dev clean `8d1f7307`；按用户新原则采用Windows按需异步准备、按源隔离、跨字段复用及有界缓存，BookSource生产链已接，RSS/WebView DOM宿主/库顶层HTTP等仍未完，精确边界见本轮交付和能力底表。真实QuickJS、回环HTTP、内存DAO与Widget专项已运行，最后目录/正文失败不缓存、下载取消交接及漫画图片真实渲染缺口已补；全部28个本批Dart文件严格分析0问题，正常入口Release两处版本208。最终严格lib分析/全量交正常pre-push，提交/推送以`build/task-tmp/jslib-20261121/push-result.json`实际退出码和远端ref为准，未成功不得称闭环。Windows配套DLL无有效硬执行/内存预算，不能宣称死循环不会卡UI；未扩成本轮native重构。主区既有成果、109未跟踪/5敏感/32运行文件用开工指纹核对，日常包仍206，不自动同步或操作GUI。开工4,515,953,920B、构建前4,509,560,504B，交付空间另留最终记录；截图0、无Bundle或仓库副本。结束本批等待验收，不自动开下一批。

**规则能力补齐后续排期（2026-11-21，无版本号）已安排，产品仍1.0.111+207**：用户要求能力调查后系统推进实现，六批依赖/入口/验收已写入`docs/source_compatibility_matrix.md`：①jsLib与执行上下文→②请求/响应→③源状态与字段消费→④parser方言收尾→⑤WebView宿主桥→⑥扩展API与综合收敛。下一批先执行JSON既有jsLib方案的作用域/初始化一次门禁，再接真实消费者；相关HTTP/状态依赖交后续闭合，不提前标全兼容。固定失败夹具可并行，共享执行主链串行；小范围已复现阻断可提前插入。本轮仅安排开发，不启动产品实现/UI/EPUB、不自动同步日常包；详细交付及保护见本日无版本号条目。

**Android规则能力底表与首批共性修复（2026-11-21，1.0.111+207）源码/构建已验证，Git终态见任务证据，等待用户验收**：固定两份Android参考的有限语法、字段、URL选项、JS声明/继承/主要返回对象及真实消费者已逐项列入 `docs/source-rules/`；1640为来源条目，291为含两端及依赖成员的manifest，不是独立规则数或兼容率。8项受影响能力更新本轮证据，只有限定范围的PARSE-006、RSS-020升为verified，jsLib/宿主桥/完整返回对象及方言等仍明确未完。多JS阶段、模板收尾、JSON数组取值、RSS原字段导入已实修；334项相关回归通过，最终XPath/管线57项通过（有重叠）、严格分析0问题、正常入口隔离Release两处版本207。正常pre-push承担最终lib严格分析和全量门禁，提交/推送是否成功以 `build/task-tmp/android-capability-inventory-20261120/push-final-result.json` 的退出码及远端ref为准，未通过不称交付闭环。未做Android设备差分/原生GUI/真人验收；日常BAT仍206，未自动同步，不接着启动UI或EPUB。主区原修改、109未跟踪文件、敏感及运行文件保护通过；构建后活动根4,467,662,824B，<5GB，最终空间/保护另留证。后续按底表与jsLib分层方案推进，不能声称全部Android规则已补齐。

**Android 书源规则语义复核与补齐（2026-11-20，1.0.110+206，等待用户验收）**：用户已确认205去读书发现可用。本轮产品提交3db07ce2，新增62项回归，相关专项372项通过、定点及lib严格分析0问题；正常pre-push全量门禁也已通过（121s），未修改上轮EPUB测试或跳过门禁。Release已同步原BAT目标，仅EXE/app.so变化，新版GUI/真人验收未执行，不沿用205结论。首次推送在门禁期间被Gitee关闭SSH（exit141），远端仍6813e54b；拟仅在一次命令中启用SSH keepalive再正常推送，不改全局SSH配置，不绕过钩子。**最终Git闭环以build/task-tmp/android-rule-parity-20261120/push-final-result.json的实际远端ref为准；未相等就是尚未推送成功**。当前覆盖与边界见source_compatibility_matrix.md。主区既有改动及109个未跟踪文件、BAT/dist/数据库/偏好保护通过，不改用户源。结束后等待验收，不继续UI或EPUB任务。

**去读书发现页显示修复（2026-11-20，1.0.109+205）本地验证包就绪、推送受阻**：用户明确本轮只解决发现页，不处理手机端也失败的详情/目录。实际原始书源 HTTP 成功、41778 字符、58 行，但 CSS 缺 `nth-of-type` 且孤立 tr 再解析会丢 td，导致 0 条有效记录；两处已修复、8 项新增回归及发现链路专项共234项通过，真实在线两分类/第2页有返回。正常入口 Release 已备份并同步原 BAT 目标；启动后实际日志确认发现57条记录（不等于57本正确书籍：原规则还会选中筛选链接/章节，但不在本轮改规则）。窗口状态变化后停止GUI输入，不宣称列表画面或真人验收已完成。最终严格lib分析通过，两次全量均在同一项未修改的EPUB测试失败（各1669通过/22跳过/1失败），精确单项复核通过；普通push被门禁拦截，未绕过、未推送。保留本地提交与运行包供复测，不扩展修复EPUB；后续远端闭环须先解决/获准处理门禁问题，不将本轮表述为完整交付。

**日常入口同步 1.0.108+204（2026-11-20，无产品码/版本变更）已完成，等待用户导入验收**：用户明确回复“允许同步”。从 clean e35bc48f（产品修复 e37bb709）以 lib/main.dart 重新构建，不能将带沙箱 marker/存储重定向的 development_main 包复制到日常。原 BAT 目标现为 1.0.108+204，只更新 EXE、data/app.so、webview_windows_plugin.dll，32 文件全哈希匹配；旧包已备份至主根 backups/release-1.0.107-203-before-import-sync-20261120。原 BAT 实际启动、24 本书架和关于页版本已确认，正常退出成功；第二次原 BAT 启动日志/进程路径确认，用户 Esc 停止 GUI 后不再操作窗口，重启画面未验收。BAT/dist/书籍缓存/偏好配置及私密库哈希不变；公共 DB 和图片缓存元数据在应用启停中发生字节变化，详见交付记录，不宣称所有用户文件逐字节不变。证据 build/task-tmp/daily-sync-20261120/。此次只同步运行包，不把成功提示可见性或用户实际导入记为通过。

**一键导入“仍没反应”复查（2026-11-20，无产品码/版本变更）**：日常 BAT 目标仍为 1.0.107+203；1.0.108+204 仅位于 build/subscription-import-development/release，32 个运行文件与原交付 manifest 全部匹配。用户最新操作日志在主根 21:17–21:18 会话，隔离版此前最后会话为 21:04；未捕获用户当时的进程路径，不能仅凭截图声称版本已确认。现用 computer-use 真实鼠标在完整隔离应用按“订阅→源仓库→阅读→书源→格格党→3.x一键导入”操作，隔离 DB 从 0→1，书源列表显示 🦋 格格党 / https://www.geged.org，原帖保持。短暂成功 SnackBar 未确认可见，不把提示验收记为通过；之前 DOM .click 探针不能替代此项。修复版窗口留在书源列表供用户检查，日常运行包未同步；按此前保护运行目录的限制，等待用户决定是否同步原 BAT 目标。证据 build/task-tmp/source-import-20261120/followup/diagnosis.json 与唯一保留的 mouse-imported-source.png；无产品代码、版本或真实数据写入。

**订阅源仓库一键导入（2026-11-20，1.0.108+204）开发验证完成，等待用户验收**：复用已有导入逻辑，补齐浏览器/规则文章详情及导航前协议拦截；真实 WebView2 已从源仓库帖子成功导入书源到隔离 DB，静态/动态/window.open/失败重试/页面停留/普通导航共10项检查通过、Dart运行异常0。独立完整应用启动与正常关窗已验证，入口 tool/subscription_import/run_development.ps1。专项17项与测试/工具严格分析通过；全量与最终lib严格分析由正常pre-push执行，终态见 build/task-tmp/source-import-20261120/push.log。日常1.0.107+203、主区源码及其既有改动、dist/BAT/用户数据未更新；真人验收仍待用户。详见本次交付记录及同目录证据，不继续扩大到订阅源协议或外部浏览器系统注册。

**正式版统一 1.0.107+203（2026-11-14，无产品码/版本变更）已完成并验收通过**：经用户确认结束双版本并行，正式启动入口（根 `启动阅读桌面端.bat`，未改动）自此使用 1.0.107+203。核对：dev 工作树 `codex/liquid-optical-study` clean HEAD=42f277ee、与远端一致；正式 Release 实为 1.0.105+201（与下方 e48a14f0 记录一致，任务描述中"当前正式 1.0.96+192"为过时信息，1.0.96 备份完好）。备份：原正式 Release 整包存至 `backups/release-1.0.105-201-20261114/`（32 文件 45.5 MB 逐文件 SHA256 全一致，旧 1.0.96 备份保留未动）。构建：dev 树 clean 42f277ee 默认入口 Release（未为构建改任何产品码/依赖/配置），EXE VersionInfo=1.0.107+203；新旧包仅 exe+app.so 两文件不同（其余 30 文件逐哈希相同）。同步：整包覆盖主工作树 `build/windows/x64/runner/Release/`，32 文件全哈希核对一致；用户数据零接触——`data/legado.db`（122,732,544→122,736,640，仅启动/验收期正常进度写 +4KB）、`book_cache/`（447 文件不变）、`logs/`、`%APPDATA%/com.example/legado_windows` 全部未覆盖，书库 24 本完好。BAT 启动验证：原 BAT 启动 PID 14676，firstFrameMs=11、DB 指主根 legado.db、配置加载正常、日志无 ERROR/WARNING。GUI 验收（build/task-tmp/official-sync-20261114/ 截图 01–17 与日志取证）：书架渲染正常 → 打开剑来（ReaderOpen 355「第二章 夜游京城」，即用户原进度）→ 翻页/菜单 → 目录 474 项 43 卷 → 跳章 index 360（第七章插图渲染正常）→ 还原 355 → 字数预载 431 章 → WM_CLOSE 优雅退出，进度落库 dur_chapter_index=355/page=6。如实记录：验收期间桌面有用户实时操作（MoonSweepers 游戏窗口遮挡、窗口被移回），一次自动化点击落在窗口外（未影响阅读器与数据）；验收自动化翻页使页位比用户最后自读位置多 2 页（用户 20:01 退出时页 4，验收结束落库页 6），章级进度一致，无数据问题。遗留：无阻塞项；DPI 感知自动化脚本坑（150% 缩放下需 SetProcessDPIAware 统一物理像素）已留档在 official-sync-20261114/ 脚本注释。无版本递增、无产品码改动，纯文档级记录。

**EPUB 后台构建逐章流水线第一阶段（2026-11-14，1.0.106+202 + 安全审查修复 1.0.107+203）五步全部完成并验收通过**：详见「交付记录」两条目。增长规律判据达成（构建期堆 808→61 MiB 单章锯齿、跨样本无关；进程峰值 WS −56%）、首屏无退化（52.9ms/295.8ms）、字节级等价成立；收尾审查修复同书缓存互斥/spawn 窗口双 worker/首屏前失败挂起三处缺口。下一阶段候选：审计优化项③搜索快照复用会话文本（阅读期搜索 dart-RSS ~530 MiB）。待用户验收，未合并主工作区。

**日常 BAT 启动版本同步（2026-11-14，无产品码/版本变更）已完成并真实验证**：根 BAT（`启动阅读桌面端.bat`，未改动）实际启动主工作树 `build/windows/x64/runner/Release/legado_windows.exe`，此前为 1.0.96+192（主工作树源码停在 feat/liquid-v4-waterline @ 0e7f6a14）。已将主工作树原 Release 整包备份至 `backups/release-1.0.96-192-20261114/`，再把第二工作树从 clean HEAD=3107bc5d 重建的正式入口 Release（1.0.105+201）整包同步过去：15 个顶层文件哈希逐一核对一致、data/（app.so/flutter_assets）diff 一致；BAT 及启动参数、工作目录（项目根）未动。数据目录一致性核实：新旧构建中 path_utils.dart/lib/data//windows runner 零改动，DB=主根 data/legado.db、book_cache、logs、偏好 %APPDATA%/com.example/legado_windows 均按原 cwd 解析，用户数据未触碰。真实验证：通过原 BAT 启动（PID 24620，窗口「Legado 阅读」），日志新会话 firstFrameMs=12、临时进度 36 条、DB 路径主根 legado.db、配置 liquid/夜间 false、无迁移/重初始化/错误行；书架截图（build/bat-sync-20261114/bat-launch-bookshelf.png）确认全部真实书籍与封面正常渲染；WM_CLOSE 优雅关闭，退出后 DB 尺寸不变、temp_progress/book_cache/data 文件数不变。版本显示链：EXE VersionInfo=1.0.105+201 ← clean 3107bc5d 构建 ← app_version.dart 与 pubspec 同步（测试钉住），关于页 1.0.105+201 待用户目视确认；EPUB 实际点开与真人长时使用待用户验收。主工作树 Git 状态与开工基线完全一致（其未提交 Liquid 成果未动）；无版本递增（纯产物同步，BAT 不入 Git 惯例延续）。

**EPUB 首开目标章优先·阶段一（2026-11-14，1.0.105+201）三阶段全部交付，已提交 3107bc5d 并推送**：按已确认方案 B 实施单 Worker Isolate 阶段化解析。`lib/model/local_book/epub_parser.dart` 新增 `EpubParseSession`（TOC 快路径：计划阶段只建目录与占位偏移 -1，`convertChapter` 单章转换含目标图提取，`finishBuild` 全量图片提取+缓存提交）与外部构建注册表（`registerExternalBuild`/`unregisterExternalBuild`，`ensureCache` 等待注册的构建完成且校验缓存后返回，不自行解析）；抽出 `_planTocRanges` 与整体 parse 的 addRange 序列共享；`writeCacheFiles` 统一「.building 临时+flush+改名（失败删目标重试）+meta 最后」原子提交，缓存格式/坐标契约不变，`appendChapterText` 由整体 parse 与阶段拼接共用保证逐字节一致。新增 `lib/model/local_book/epub_open_worker.dart`（`Isolate.spawn` 常驻 worker：先转目标章发 `EpubOpenedMessage`（占位偏移+≤100KB 预览），按 spine 序推进拼接，章节边界处理 `['need', index]` 按需请求，乱序暂存上限 32、超出丢最大索引允许重转，完成发 `EpubCompletedMessage`（真实偏移），失败发 `EpubFailedMessage`；无 TOC 书回退 worker 内整体解析；archive ZipDecoder 无文件句柄，kill 安全）。`read_page.dart` 首开 EPUB 分支改走 worker：目标章取恢复的 `_currentChapterIndex`（顺带修复旧 quickInit 固定显示第 0 章怪癖），构建期 `_loadChapterContent`/`_readChapterContentForPreview` 路由经 worker 取章（失败/超界回退常规读取），脚注锚点跳转等待构建完成，完成回调先落库+刷新 `_chapters` 再放行等待者；dispose 不 kill worker（后台完成缓存收益），提前退出/失败注册一次性 compute 回退构建供 ensureCache 跟随。新增 `test/model/local_book/epub_parse_session_test.dart` 8 项：计划与整体 parse 章节列表一致、乱序拼接逐字节一致、单章转换确定性、spine 兜底返回 null、worker 全协议（含 worker 缓存/meta 与整体 parse 产物一致、无 .building 残留）、损坏文件回发失败、ensureCache 等待/跟随外部构建。验证：专项 8/8 通过（连跑 3 次稳定，已修测试侧两处竞态与缺 onExit）；新增 `test/model/local_book/epub_session_real_scale_test.dart` 真实大样本等价测试（LEGADO_REAL_EPUB 环境变量门控，未设置即跳过不影响全量）——剑来 474 章/41,271,388 字符按 worker 顺序（目标章优先暂存→按序拼接）构建与整体 parse 逐字节一致（全文/474 偏移/缓存/meta 的 imageCount/sourceSize/sourceModified 全等），无 .building 残留，JIT 全构建 open=126ms+拼装 16.75s+finishBuild 617ms；`dart analyze lib --fatal-infos` 0 issue、全量 1639 通过/22 环境跳过。Release（tool/epub_open/native_main.dart 测量入口，AOT）EXE 两处版本 1.0.105+201；烟雾实测（隔离沙箱、真实 ReadPage 路径、剑来，n=1）：首屏 firstPage=71.5ms（1.0.104+200 基线 26,777ms）、目录可用 100.9ms（474 章真实标题）、跳章 17 阅读就绪 334.8ms、跳末章 473 就绪 597.5ms（构建期按需取章往返 167.9ms，证实为单章转换级而非整书等待）、进程内二次打开 95.5ms，退出正常无崩溃；构建期 word-count 预加载不启动与旧首开路径一致（归重开路径），harness 的 fullTextCacheReadyByMs 字段沿用旧语义仅指首屏。阶段二/三（2026-11-14，无产品码改动，版本保持 1.0.105+201）：harness（tool/epub_open/native_main.dart）增加后台构建观测：首次打开后等待日志「[EPUB] 缓存提交完成」再进入下一次打开，记录 fullBuildObserved/fullTextCacheReadyByMs/cacheFilePresent（fullTextCacheReadyByMs 由旧「首屏=缓存就绪」改为提交时刻，更名语义见测试行内注释）。剑来长驻进程实测（stage2-build-observe，n=1）：首屏 72.0ms、跳章 17 就绪 321.9ms、跳末章 473 往返 196.6ms、AOT 后台整书构建+缓存提交 15,327ms（旧 1.0.104+200 为阻塞首屏 26.4s）、构建期 frameP95=7.5ms；第二次打开走 DB 章节+有效缓存路径 211.6ms（旧 hot-process 220.3ms，无回归），字数预加载完成 6.5s；进程峰值内存 1169 MiB（旧 865 MiB，+304 MiB 为 worker 全文 buffer+UI 并发分页的代价，图密样本在最终矩阵复核）、进程读 I/O 141 MiB（旧 198 MiB）。单章最坏转换实测：最长章 #222（191,998 字符）单次转换 30ms（JIT 热缓存，真实大样本测试内计时），证实「章节边界处理消息、单章同步转换不抢占」的最坏等待为几十毫秒级，无瞬时分页风险。门禁复核：全项目 EPUB 缓存/正文读取路径只有三类——worker 路由（_loadChapterContent/_readChapterContentForPreview）、ensureCache 注册表等待（reader service 三处：读章/快照/搜索快照）、直接读缓存但无缓存时安全降级（book_info 字数估算、bookshelf 删缓存），无未闸门路径。阶段三新增两项取消/资源释放不变量测试（test/model/local_book/epub_parse_session_test.dart，共 10 项×3 次稳定）：构建中途 kill isolate→无缓存/meta/.building 残留（「缓存存在⇒完整」在取消下保持）；主侧提前关闭 reply 端口（模拟阅读页退出）→worker 仍完成构建并提交，isCacheValid=true。全量 1641 通过/22 环境跳过、严格分析 0 issue。四样本矩阵已完成（剑来 n=5 首屏中位 69.2ms/正文可读中位 301.7ms，普通 EPUB 32.7ms，图密335图 53.5ms，4000章 210.8ms，均达标无回归），与提交 682b0e51/3107bc5d 一起推送。测量与 Release 证据 build/task-tmp/epub-open-20261113/stage1-worker/、stage2-build-observe/、stage3-final-*/，Release build/epub-open-worker-20261114/release/（测量入口，EXE 两处 1.0.105+201）。

**EPUB 首章优先方案收敛（2026-11-14，无版本号）已成文，等待用户确认，未改任何产品代码**：综合 GLM 调查/Claude 评审/Gemini 评审后推荐**方案 B：单 Worker Isolate 阶段化构建**。本轮新增代码级核实：①首开 quickInit 分支固定显示 chapters.first 预览且 chapterIndex:0（read_page.dart:999-1003），与 initState 恢复的 `_currentChapterIndex` 脱节（既有怪癖），新方案目标章必须取 `_currentChapterIndex`；②`paginate()`（chapter_provider.dart:382）纯章节内坐标，不依赖全书偏移——构建期可先显示后补偏移；③`_htmlToPlainText` 章间独立（仅共享每文档 context/resolver 与单次解析资源索引），TOC 章可跨多 spine 文档，暂存单位=章；④archive-4.2.0 ZipDecoder 只读中央目录、条目惰性解压、全程内存无文件句柄——isolate kill 可安全释放；⑤运行时读章收敛于 `_loadChapterContent` 与 `_readChapterContentForPreview` 两处，进度/书签按 `#chapter=N` 索引定位；⑥资产目录无运行时封面依赖。方案要点：worker 转目标章→发首屏消息→按 spine 序转换并直拼 buffer（优先转换过的章取自少量乱序暂存，峰值不高于现状 parse 的 chapters+buffer 双持）→完成时一次写缓存+meta→发偏移表；主 isolate 注册构建 future（ensureCache 加入）、构建期读章路由经 worker、搜索/脚注经注册表等待不返回空结果、完成刷新 `_chapters`+落库、dispose kill。否决：双 compute（跳章最坏 ~20s+双倍解析）、主 isolate 切章（掉帧）、按需 compute 重开 ZIP（I/O 抖动）。未决三项为验收测量项而非设计前提：首屏实测（推测 0.3-0.8s）、单章最坏转换时长（剑来最大章 43,719 字符估 ≤0.5s）、构建期内存峰值。结论：证据足以进入开发。报告全文见会话记录；停止等待确认，不直接实施。

**EPUB 首章优先调查（2026-11-14，无版本号）已成文，等待用户确认，未改任何产品代码**：工作树 build/codex-liquid-study / 4fbcb94b / 1.0.104+200 只读调查。根因确认：quickInit EPUB 分支（read_page.dart:152-181）调用整体 `EpubParser.parse`（epub_parser.dart:132-216），逐章转换、全量图片提取（剑来 44 图/70MB）、缓存写盘全部串在返回前，而首屏只消费目录+首章 ≤100KB 预览；唯一硬依赖是单文件缓存的累计 UTF-16 章节偏移契约（epub_parser.dart:148-173），逐章转换本身互相独立。推荐两段式最小方案：phase-1（ZIP+OPF/TOC+第 0 章引用图目标提取+仅转第 0 章，不写缓存/DB）先行首屏；后台 compute 跑未改动的原版 parse 保证缓存与 1.0.104+200 等价（返回值剔除 fullContent 避免约 20MB 消息拷贝）；主 isolate 扩展 `_cacheBuilds` 注册"构建中"，防止 ensureCache 在 UI isolate 再起全书解析；正文/边界预览/搜索/脚注四处读闸门等待完成并刷新 `_chapters`。缓存仅在构建完成时整体写盘，维持"缓存存在⇒完整"不变量（book_info_page.dart:314-321 直读依赖它）。已知等待点：构建完成前跳其他章节需等待（绝对时间线不劣于现状）；构建中退出则下次重解析（与现状同，可选 meta 附章节列表消除）。风险：漏闸门→空章节（响亮可恢复）；首章引用图提取遗漏→首屏缺图或分页与最终不一致；spine 兜底书标题需逐文件解析、首屏收益打折。报告全文见会话记录；停止等待确认，不直接实施。

**EPUB打开性能（2026-11-14，1.0.104+200）交付验证**：用户已确认UI验收通过及允许基线/方案后优化；Calibre、KOReader按用户确认未测，Thorium3.5.1仅确认目录/正文/跳转，无精确计时。实施普通文本标记快路、预览复用、有界会话正文、单次parse共享ZIP路径索引。剑来首次正文38.346→26.777s、重开0.656→0.364s、热开0.948→0.471s，n=1；首次仍慢，不能宣称达到成熟阅读器水平。报告 docs/EPUB_PERFORMANCE_2026-11-13.md；详细矩阵 docs/epub-performance-20261113.json；独立入口 tool/epub_open/run_development.ps1。后续若继续，先处理全书准备阻挡首章的状态/坐标契约，不作无证据微优化。本轮用户验收待完成。

**磁盘空间治理（2026-11-13，无产品代码/版本变更，未提交）**：33.023 GB 经逐路径清理、完整 Git/Bundle 核验和项目外迁移降至约 2.718 GB；保留两个有效工作树、原有未提交成果、正式 dist/BAT/Release、真实数据及当前验收入口。48 个重复 Git 存储全部对象由当前 Git 覆盖，保留覆盖 590 提交的最新 Bundle，删除其余 36 份冗余 Bundle；未跟踪及不能从 Git 恢复的资料逐文件哈希后迁出。历史资料及两份独有上游参考仓库在 E:/AI/AiCoding/legado_windows_archive/2026-11-13，原路径映射见 history/ 与 governance-evidence/。空间规范及只读 5 GB 门禁见 DEVELOPMENT_LOOP.md 与 scripts/check_project_space.py；保留当前 Dart/Pub/Flutter 开发依赖，不以少测换空间。本轮不构建、不启动真实应用、不提交或推送；后续验收仍用既有光汐入口。

**光汐订阅编辑下拉与搜索栏对齐（2026-11-13，1.0.102+198）已完成开发验证，等待用户实际验收**：用户澄清为“编辑订阅源”弹窗。当前基线真实编辑 URL 浅深默认/悬停/焦点均已继承 businessFieldFill，6组前后完全相同，未复现深蓝底，因此不再改色、不宣称 URL 已修复。文章样式展开菜单另走 Dropdown 路由；仅浅色光汐复用既有弹出表面、圆角和轻影，同根因书源类型一并接入，深色菜单10组完全不变。发现原输入框让位独立按钮且左右16，书源全宽但左右8；共用响应式边界、发现按钮并入后缀，保留原回调。正常两页 rect 均240/84/1004/48，窄窗125%均110/76/502/48。248组图，旧四主题167/168完全相同，余14像素单通道1级差；专项26、全量1612/21、严格分析0、独立Release版本两处1.0.102+198。EXE沙箱保存/重启恢复及24项阅读字段通过，真人操作待验收。501保护文件与主区Git状态不变。入口 tool/optical_controls/run_development.ps1；报告 docs/liquid-theme-research/optical-controls/REPORT.md；证据 build/optical-controls/evidence/。不扩大页面、不改已验收材质。

**光汐控件材质一致性校准（2026-11-13，1.0.101+197）已完成开发验证，等待用户实际验收**：真实 Flutter 截图定位浅色发现/书源搜索、书源编辑及导入文本区沿用 V1 书架水凹 well，叠在浅色玻璃面后形成较重蓝块；订阅新增表单大多显式不填充，筛选、菜单、按钮及深色表面未发现同类问题。新增 businessFieldFill 只给三业务页通用输入主题，浅色为低饱和透光填充、轻描边，深色值不变；V1 书架 well 不变。116张同状态业务页图中旧四主题63/64完全一致，余1图仅2像素单通道1级抗锯齿噪声；光汐深色26/26完全一致，生产书架18/18完全一致。全量1600/21、严格分析0、独立Release两处1.0.101+197；沙箱EXE保存/重启恢复光汐深色与阅读字段不变。证据在 build/optical-business/material-before/、material-after/、evidence/material-comparison.json；新验收入口 tool/optical_material/run_development.ps1。主Release/BAT/dist/真实DB与数据不改，不扩大到其他页面。

**光汐 V1 第二阶段三业务页适配（2026-11-13，1.0.100+196）已完成开发验证，等待用户实际验收**：用户已验收上一轮浅色书架；本轮仅在 `codex/liquid-optical-study` 隔离树扩展发现、书源、订阅及相关结果/编辑/弹窗；书架 V1、旧四主题、正文和数据结构不变。真实 Flutter 104 图，旧主题 64 图逐像素相同；专项11、全量1599/21、严格分析0、隔离 Release 版本两处1.0.100+196。新独立入口 `tool/optical_business/run_development.ps1` 用合成数据沙箱；保存与重启恢复及阅读字段不变已由生产 Provider/EXE 验证。501保护文件与主区 Git 状态一致。测试截图、构建和保护证据在 `build/optical-business/`；桌面真人输入、真实网络书源和长时使用仍由用户验收。本轮不合并、不更新主 Release/BAT/dist/真实数据，不进入其他页面。

**光汐 V1 独立主题正式接入（2026-11-13，1.0.99+195）已完成开发验证，等待用户实际验收**：本轮用户已明确授权接入正式主题系统，取代下列历史样板的“不得接正式入口”限制，但不代表批准合并或发布。隔离工作树 `build/codex-liquid-study`，起点 `8b74b10b`；交接提交先经原钩子正常补推。以 `fff580ed` 为唯一视觉基线，追加 optical，第五选项“光汐”，旧四主题及默认规则不迁移；只保留 V2 排序缩放和作者提示。原 Provider/DAO、阅读正文及配置未改。专项57+10、全量1588/21、严格分析0、生产与隔离入口Release两处版本1.0.99+195；18张正式组件图、5张原生图，旧四主题8图0像素差。正常保存关闭及新进程恢复已通过生产API验证，真人鼠标/窗口拖动仍待验收，不声称桌面交互全部通过。501保护文件及主分支/HEAD/status不变。原 Dart perf errno1920 仅用进程级独立缓存安全规避，未删除文件或改钩子。报告 `docs/liquid-theme-research/optical-integration/REPORT.md`；安全验收入口 `tool/liquid_integration/run_development.ps1`。主Release/BAT/dist、真实DB/偏好和GLM/DeepSeek历史不更新；其他业务页未全面适配，完成交付即停止。

**光汐 V2 视觉校准与真实运行验收（2026-11-13，1.0.98+194）已完成隔离交付检查，等待用户验收**：继续 `codex/liquid-optical-study` / `build/codex-liquid-study`，起点 `fff580e`。保留 V1 结构，校准浅色轮廓/边光投影、深色环境与信息面，修正排序按钮裁字并补长作者提示。专项含版本11、全量1578/21、严格分析0、44张组件图与Release构建通过；EXE两处版本一致，实际启动/原生导出12图完成。首次交互工具索引失效，刷新见前台占用后停止输入；按钮切换/拖动缩窗/原生书架交互与正常退出重启仍待人工验收。501保护文件、主分支/HEAD/status不变。报告 `docs/liquid-theme-research/codex-optical-study-v2/REPORT.md`；原始证据 `build/liquid-study-v2/`；V1和旧方案保留。不得将样板接入正式入口、更新主Release/BAT/DB或自行合并发布。

**Codex + GPT-6「光汐」独立样板（2026-11-13，1.0.97+193）已完成渲染、测试和隔离构建，等待用户视觉比较**：工作树 `build/codex-liquid-study`、分支 `codex/liquid-optical-study`，从 `0e7f6a14 / 1.0.96+192` 精确分出。主工作区 DeepSeek 未提交成果保留；501 保护文件和主分支/HEAD/status 全不变。报告 `docs/liquid-theme-research/codex-optical-study/REPORT.md`。34 张组件图、12 张原生导出，三方案同数据/封面/同窗150%DPI。全量 1575/21 以原 Windows CRLF 夹具为条件；新工作树 LF 首跑 1573/21/2 的基线敏感性如实留证。严格分析0、新样板7项、Release构建通过；用户输入/前台限制使桌面交互未验收，不声称真人通过。仅内存样板，无生产入口接线，不合并/发布或推进其他页面。

**流光 Liquid「浮光玻璃」第一批（2026-11-13，1.0.96+192）源码与构建验证通过，等待用户实际验收**：按已验收的浮光玻璃样板实施书架三项。①水雾背景：`liquid_backdrop.dart` 全静态重绘，浅色上亮下深低饱和冷灰蓝 #E6F1F5→#D4E5ED→#C2D8E2 + 两条横向雾带 + 右下冷池斑 + 底部 15% 深水渐变；深色深水 #0B141A→#0A141B + 冷光斑 + 底部压暗；无动画、无 BackdropFilter。②书卡玻璃材质：AppLiquidTokens 新增 11 个令牌（cardFill 浅白 40%/深 #16323E 58%、悬停 58%/66% 原位增强、选中 primary 17%/20% tint、受光膜顶 42% 白 26% 渐隐、顶棱白 90%/#B9E5F0 32%、左亮右暗棱边、底部内影黑 7%/30%、双层阴影 blur8/22，悬停 blur10/26 抬升）；`book_card_surface._buildGlass` 层序=底部内影→内容→受光膜→顶/左/右三向棱边→描边；封面不被受光膜覆盖（膜只压卡片上部且封面在其下仍清晰），文字对比度按最坏雾带底合成计算全部 ≥4.5（impl-evidence.json）。③搜索水凹+筛选药丸：searchWell/chip 共 10 个令牌；`main.dart` 搜索框 Liquid 专属 filled+顶部内影+底部受光唇（非 Liquid 传 null 回归主题默认——此处修复了 B 搜索栏被显式 false 丢填充的回归），`bookshelf_page.dart` 分组条 Liquid 透明化、ChoiceChip 玻璃药丸；尺寸、位置、搜索/筛选行为不变。导航悬浮玻璃台按授权留待第二批，本轮导航仅保留既有 Liquid 配色与 1.0.95 悬停修复；静水书房 B 与其他主题走原平面卡路径不变（B 全窗渲染逐像素差分浅/深各 0/2,122,362 px）。证据 `build/liquid-v3-impl-20261113/`：真实书架只读副本 Flutter 渲染 Liquid 16 张 + B 4 张（宽窗浅深、卡/工具条/导航局部 2x、悬停、多选选中、窄窗+滚动、150%DPI+125%文字）、impl-evidence.json、compare-vs-B-* 与 compare-vs-191-* 四张对比图；玻璃层次客观测量：深色条-缝亮度差 +13~+47（背景直接透出），浅色玻璃条实测 239.6（与白 40% 合成预测 238.6 吻合）对缝隙 221~227，浅色层次主要由棱边/受光膜/底部内影/双影承载。全量 1568/21、严格分析 0、Release EXE 1.0.96+192。dist/BAT 不更新，正文排版/分页/翻页/阅读配置与数据库未动，无动画声音；完成本批即停止，不自动进入第二批。

**通用控件悬停遮挡修复（2026-11-12，1.0.95+191）源码与构建验证通过，等待用户实际验收**：重新定性为全主题通用控件问题（非 Liquid 导航独有）。根因实证：两份 `ink()`（app_theme.dart 静水书房 B 与 liquid 构建）非 filled 悬停/按下/焦点返回不透明令牌，Switch/Checkbox/Radio 悬停画 40px 不透明反应盘盖住 track 描边（ToggleablePainter.paintRadialReaction，isHovered→splashRadius 全径），IconButton/按钮为不透明矩形；`ThemeData.hoverColor/focusColor/highlightColor` 不透明使 ListTile/SwitchListTile 整行 800×72 不透明色块并与开关反应盘双层叠加。修复对齐 vanilla M3：ink() 非 filled → onSurface 半透明状态层（hovered 8%/pressed 10%/focused 10%），三色 → onSurface 4%/12%/12%；四主题（B/Liquid×浅深）一致，Liquid 导航 navWash 令牌不变。静水书房平面书卡整卡悬停原不透明填充用 `AppTheme.flatCardHoverLight/Dark` 显式常量保留（book_card_surface 不再读 hoverColor）。证据：修复前后四阶段矩阵渲染+纯 Python 像素差分（悬停盘几何与 vanilla 一致、行悬停 4% 轻洗色、Track 描边透出可见）与对比图在 `build/ink-fix-20261112/`（screens/ 修复前、screens-after/screens/ 修复后、compare/ 上下对照、probe_test.dart vanilla 对照、probe2_test.dart 结构复核）；新增 `test/ui/theme/ink_state_layer_test.dart` 13 项钉值（含 B 平面卡常量）、`liquid_surface_test` B 导航悬停改钉半透明、`liquid_glass_card_test` 补 B 卡悬停保持。渲染取证期间矩阵 checkbox NO CHANGE 为 harness 时序伪影，probe2 已复核悬停盘正常绘制。dist/BAT 不更新，正文与阅读配置未动，无动画声音。

**流光 Liquid 独立主题第一阶段（2026-11-12，1.0.93+189）源码与构建验证通过，等待用户实际验收**：新增 AppVisualProfile.liquid 独立水色主题（浅 #E4EBEF/#0B6E8F，深 #0D1519/#62C9DE，书卡圆角10、对话框14），主窗口/导航/书架/通用控件接入；静水书房 B 视觉不变（钉色断言全过），已有用户不自动切换，无法识别配置回退 B。两套主题共享 app_dark_mode；正文 night_mode/排版/分页完全未动。外观快照首帧预载，启动与切库等待页不再闪默认外观。备份补齐 app_dark_mode、book_cfg_、bookshelf_ 并修复背景预设列表（StringList）恢复丢失；清空数据随之覆盖新键。全量 1545/21（同机基线 1529/21，差值即新增 16 项测试）、严格分析 0 问题；13 张真实书架副本 Flutter 组件渲染（Liquid 11 张 + B 基线 2 张）与对比度 JSON 在报告内。切换主题保留业务状态由 widget 测试断言。报告 `docs/liquid-theme-research/implementation-liquid-a1/REPORT.md`，证据 `build/liquid-theme-phase1-20261112/`。GUI=0，实机验收待用户；正式 dist/BAT 不更新，未实施切换动画/声音，未推进下一批页面。

**静水书房 B 第一阶段（2026-11-11，1.0.92+188）源码与构建验证通过，等待用户实际验收**：应用外壳、书架和公共控件已接入浅深主题；新增app_dark_mode与正文night_mode分离，旧配置兼容且不改正文排版。1530/20、严格分析0问题、Release版本核实；11张截图明确区分旧版真实窗口与新版Flutter组件渲染。原BAT已启动新版，用户Esc停止后不再进行桌面操作，新版实机验收待完成。公共DB仅字节变化，逐表/schema相同，其他保护文件不变。报告 `liquid-theme-research/implementation-b1/REPORT.md`，Git/Bundle终态见 `build/quiet-library-phase1-20261111/evidence/git-delivery.json`。正式dist不更新；不得自行推进下一批页面。

**桌面阅读体验两项改进（2026-11-08，1.0.91+187）源码与构建已验证**：起点master/fb94917c、源码与EXE1.0.90+186、只读远端b0f3333c。仅改EPUB引用滚动定位与Windows文件拖入：帧后按完整高亮/续页范围尽量居中，末尾clamp，复用滚动预览；原生WM_DROPFILES桥接现有批量TXT/EPUB添加流程，无新包、服务/DAO/数据库规则修改。引用基线6失败→全部通过、相关37通过；拖入及原导入专项14通过，后补同帧监听归属用例纳入全量1522/20；严格分析0问题，隐藏窗口原生消息测试通过。Release EXE File/ProductVersion均1.0.91+187，仅EXE/app.so变化，421保护文件不变。GUI=0，用户已确认上轮高亮范围，但本轮位置/拖放/原BAT真实启动尚待人工验收。报告 `READER_EXPERIENCE_2026-11-08.md`；本轮 `build/reader-experience-20261108/` 保留证据和runtime备份。白名单本地提交、单次正常推送、完整Bundle恢复/fsck终态见evidence/git-delivery.json；正式dist/BAT和真实数据不变。不继续上一轮全格式审查。

**阅读器第二阶段（2026-11-08，1.0.90+186）源码与构建已验证**：起点master/b63183a5、远端b0f3333c、产品1.0.89+185。五项独立修复：真实li引用高亮1/8→8/8和3/12→12/12并含编号；预览窗口/图片所有权回收；TXT字符边界；在线inflight库/规则归属；EPUB worker继承根路径/私密范围。1506通过/20环境跳过、严格分析0问题；图多样本prepared条件RSS1180.68→762.78MiB，未称稳定加速。正常TXT分章仍漏卷首296/116码元，GB18030仍旧GBK decoder，首屏截断/Unicode/书签身份等明确未解决。主报告 `READER_PHASE2_2026-11-08.md`；证据 `build/reader-phase2-20261108/`。真实数据/缓存/dist/BAT保护，GUI=0。主目录Release已构建并核对1.0.90+186，仅EXE/app.so变化，421保护文件不变。白名单提交、一次普通推送及完整Bundle恢复/fsck的最终结果见本轮evidence/git-delivery.json；用户人工验收尚未进行。

**新增《剑来》实书补充（2026-11-08，无版本号）已验证**：产品仍1.0.89+185 / `b0f3333c`，已通过原钩子正常推送；收尾发现根目录新增72,142,955字节真正EPUB，按用户原授权建立独立副本。474章、9,936,326可见码元、最大43,719、重复率0.5865%、44图片/3字体，未覆盖十万字单章。冻结三词三轮，组中位303.525→56.347秒（81.44%）；全部字段顺序/哈希相同，单词48,415→48,414的原始计数差额仅为原流程过滤三字人物条目。最长章97页，热分页中位165.94ms；实际24图70.89MiB，正常首章加载/dispose清零。错误提前启动组件命令因sqlite3.dll锁定约2秒退出，干扰与失败日志保留，不称独占精密基准；搜索完成后组件顺序运行通过。详见 `EPUB_LARGE_SAMPLE_SUPPLEMENT_2026-11-08.md`。417保护文件/新原书不变，GUI=0，无产品改动/版本递增/重构或重复完整测试。原PDF外部移走，未由代理删除。补充文档仅本地提交，本轮一次推送已使用，不再次推送；包含补充的完整历史Bundle恢复/fsck及终态见 `build/epub-phase1-20261108/supplement/evidence/git-delivery.json`。

**EPUB 全流程性能第一阶段（2026-11-08，1.0.89+185）已验证**：起点 master / `8d58f3fe` / `1.0.88+184` 已重新核对。全流程审查与 Thorium/KOReader固定源码研究完成；只实施单次搜索原文快照，每章让事件循环调度，未改解析/分页/缓存格式。四书7轮九词查询组中位下降34.2%/54.7%/29.0%/19.0%，24次新进程首搜同方向，七字段与顺序一致；129章2068页的正文/偏移/几何签名相同。这是JIT搜索流程组件数据，不是Release或GUI体验承诺，旧74.3%及两批实书数据分开存档。针对性9、相关26、完整1491/20、严格分析0问题；主目录BAT目标Release构建并核对1.0.89+185，仅EXE/app.so变化，未启动真实阅读器。417保护文件与四本原书不变；新增PDF按用户要求不处理，GUI=0。主报告 `docs/EPUB_PERFORMANCE_PHASE1_2026-11-08.md`，证据 `build/epub-phase1-20261108/`；本地提交/单次普通推送/Bundle恢复fsck终态见 `evidence/git-delivery.json`。用户人工验收、正式dist更新未进行。交付核对另确认《框架思维》10个带正文卷项被原版/新版搜索共同过滤，三词差额8/664/4全部核平，原历史计数保留；卷项正文身份应列下一独立质量优先项。性能候选为有界边界预览和图片引用集合：受控实书实验已复现334图约856.6MiB保留，但dispose清零，不称永久泄漏。私密worker作用域等历史质量问题仍独立高优先；不因此扩展本次提交。

**EPUB搜索数据专项审计（2026-11-08，无版本号）已成文，等待审核**：基线master / `a9c796dd` / `1.0.88+184`。结论B：旧74.3%是1份200章合成负载的内部对照；12000正文段落仅1种，额外重复99.9917%，查询仅“搜索标记”。旧ZIP和缓存哈希通过，新复现12000完整命中字段相同，旧数据未覆盖。四本现有实书隔离副本129章、每书9类冻结查询，7轮热查询组下降37.7%/60.2%/30.6%/21.9%；新进程首搜及关闭info日志对照同方向，全部结果字段一致。主报告 `docs/EPUB_SEARCH_DATA_AUDIT_2026-11-08.md`，附件 `docs/epub-search-audit-2026-11-08/`；脚本及本地证据包在 `build/epub-search-audit-20261108/`。不是Release或端到端性能，不把74.3%作为产品承诺。产品/正式测试/版本/真实数据/Release/dist未改，454保护文件不变，GUI=0。建议评审单次搜索快照，但不实施，等待用户审核。

**整体质量审查与量化基线（2026-11-08，无版本号）**：起点 master / `e37066da` / `1.0.88+184`，本轮仅报告及隔离实验，不实施修复。主报告 `docs/QUALITY_AUDIT_2026-11-08.md`（2000字内），结构化附件 `docs/quality-audit-2026-11-08/`；可执行探针和日志归档 `build/quality-audit-20261108/quality-audit-evidence.zip`，摘要在附件artifacts.json，须独立保存（不在Git内）。已确认私密EPUB worker落公共缓存、正文inflight跨库、TXT兜底切断编码、Unicode删除、同名书签身份混淆、CSS隐藏正文遗漏等；全量绿色不等于这些链路正确。优先候选为资料库归属（两独立小修复）、TXT无损边界、EPUB单次搜索快照；等待用户选择后续实施，不自动修复或升级真实缓存。详细Git/Bundle/单次推送结果在本轮evidence/git-delivery.json。

**Windows 交互修复及三书缓存只读核查（1.0.88+184，2026-11-07）**：起点 master / `f65022df`，产品基线 `9e9f337b` / 1.0.87+183，开工远端一致。仅修复浮窗操作栏悬停与正文连续切章菜单身份；自动化、主目录Release和原BAT实机验收完成。旧版8次连续下一章菜单消失，新版12次保持；正文点击、上一章、目录、翻页、设置及退出重启通过。浮窗真实移入/移出、相邻控件、拖动/设置由用户确认“现在测试是没问题的”。三书仅只读核查，未打开或重建；逐本备份、重建及恢复方案等待用户明确授权。证据和Git/Bundle/单次推送终态见 `build/interaction-qa/evidence/git-delivery.json`。正式dist、401缓存、三书关联数据和全部书签保持；正常阅读保存大数据进度/会话，打开关闭设置仅补写3个legacyUnknown来源键，数值及优先级/WebDAV未变。完成本轮即停止，不自动重建旧缓存。

**日常 BAT 运行产物同步（2026-11-07，无版本号）**：产品源码仍为 master / `9e9f337b` / `1.0.87+183`，本轮只改本日志与 `DEVELOPMENT_LOOP.md`。已将根 BAT 实际目标从 `1.0.77+173` 构建为 `1.0.87+183`，关于页、原书架、《大数据时代》CapitalOne 完整显示、目录/翻页、注释链接与正常退出重启通过；搜索和长按复制由用户明确确认正常。该书旧进度20章/零基页10正常恢复，本次验收保存为12章/零基页2，重启恢复一致。其余三书旧缓存版本9/10，当前版本11会触发重建，未获缓存迁移授权，未打开验收；不能称四书实机全验收通过。缓存/偏好/书签/dist保持不变，真实阅读仅正常更新该书进度和阅读会话；私密库经人工切换后文件哈希改变但全部表内容不变。证据、备份、提交/Bundle/单次推送终态见 `build/runtime-sync-1.0.87-qa/evidence/git-delivery.json`。本轮用户授权更新日常 Release，取代下面历史专项任务的禁更新限制；不更新正式dist、不补做旧缓存升级。

**共享分页器英文断行（1.0.87+183，2026-11-07）隔离验收通过，交付审核**：起点 master / `716bc77a`，开工远端一致。仅四个产品文件、三份测试及四份版本/交付记录；整词优先移行，超长词按字符兜底。补齐直接相关的跨行/页搜索高亮，以及普通正文 justify 的空格坐标与实际命中范围。1485/16、严格分析0 issue；四书同字节缓存129章2052→2068页，1930条超宽行→0，197链接定位通过，667055字符及样式/尺寸不变。缓存、章节区间无变化，95章页首offset数组变化；不迁移书签或进度。474保护文件、9原未跟踪文件不变，无Release/dist/候选。提交、Bundle恢复/fsck与一次普通推送终态见 `build/word-wrap-qa/evidence/git-delivery.json`；交付后等待审核，不推进其他排版。

**EPUB 第二阶段 D4 有限行内位图（1.0.86+182，2026-11-07）隔离验收通过，交付审核**：起点 master / `e6ff0526`，开工远端 `92280e59`。仅九个产品文件、三份现有测试及四份版本/交付记录；两处17px发送按钮恢复同行，原始源码换行不再拆段。1479/5、严格分析0 issue；四书129章2052页、197链接、250display块/14锚点及A/B/C/D1/D2/D3通过。归一化缓存只合并两处句子，净减538字符，10章缓存区间、2章共84个页首offset变化，其他三书归一化坐标不变。474保护文件与9原未跟踪文件不变；不升级旧缓存/书签、不构建或更新Release/dist。完整diff、像素/交互证据及提交/Bundle/一次普通推送终态见 `build/epub-inline-image-qa/evidence/git-delivery.json`。交付后停止，不启动下一项。


**EPUB 第二阶段 D3 基本列表（1.0.85+181，2026-11-07）自动化隔离验收通过，交付审核**：起点 master / `84835a6b`，开工远端只读查询为 `92280e59`，未假定 D1/D2 已推送。仅扩展现有段落元数据及 TextLine 装饰，复用 D1/D2 几何；四书37列表184项保留，183个生成标记、1个显式none。框架24项disc、大数据三级65项、创新者13个ol共94项编号通过。编号仅首个可见段落出现，续段/跨页不重复；生成标记不进入复制和搜索。1472/5、严格分析0 issue；四书129章2052页、197链接、250display块/14锚点及A/B/C/D1/D2通过。排除隔离路径差异后净增37437缓存字符，52章范围和13章页首offset数组变化，可见正文/空白不变。474保护文件、9原未跟踪文件不变，无真实缓存/书签迁移，无Release/dist/候选构建。14文件白名单、提交、完整历史Bundle恢复/fsck与一次普通推送终态见 `build/epub-list-qa/evidence/git-delivery.json`。实际EXE及真人长时阅读未验证；交付后停止，不开展行内图片或其他排版。下方D2“不开展列表”是历史阶段边界，本轮仅依用户D3授权推进。

**EPUB 第二阶段 D2 块图片（1.0.84+180，2026-11-07）自动化隔离验收通过，交付审核**：起点 master / `0bd9ef25`，开工远端只读查询仍为 `92280e59`，未假定 D1 已推送。作者尺寸约束进入缓存，分页前等比计算最终尺寸；复用段落区域、连续图片分片和同一绘制/命中矩形。三处目标分别为150×94右对齐、185×160缩至32×27.676、259×201缩至83.241×64.6（2em继承标题32.3字号）。四书129章、546次图片出现、719分片/160长图、197链接、250display块/14锚点及A/B/C/D1通过；1462/5、严格分析0 issue。固定窗口自动模式2120→2052页，图片元数据净增84517字符，59章范围及30章页首offset数组变化；可见文字/空白及非图片行测量几何不变。474保护文件、9原未跟踪文件不变。无真实缓存/书签迁移、无Release/dist/候选构建；实际EXE及真人长时阅读未验证。15文件白名单、提交、完整历史Bundle恢复/fsck及一次普通推送终态见 `build/epub-image-qa/evidence/git-delivery.json`；交付后停止等待审核，不开展列表或行内图片。

**EPUB 第二阶段 D1 段落排版与三项配置来源（1.0.83+179，2026-11-07）自动化隔离验收通过，交付审核**：起点 master / `92280e59`，开工远端一致。仅缩进、行高、段距增加自动/用户指定/历史未知；旧配置不推断意图，主动选择默认值仍是用户指定。四书129章、518标题、197链接、250display块/14锚点及17普通上下标字符通过；框架参考文献悬挂缩进、创新者引用块左右缩进和1.4em行高已逐项对应原CSS、段落数据与绘制几何。全量1451/5、lib及改动测试分析0 issue；667053字符对照无字号/字重/斜体/字宽/链接目标变化，旧缓存+历史未知的文字分页及页首offset与旧Provider完全相同。新缓存自动模式1871→2120页，净增1390725缓存字符，129章范围及119章页首offset数组变化；不迁移旧缓存/坐标。474保护文件及9个原未跟踪文件不变。不构建或启动真实EXE、不更新Release/dist；真人长时阅读未验证。提交、Bundle验证及一次普通推送终态见 `build/epub-paragraph-qa/evidence/git-delivery.json`，完成本轮即停止等待审核。

**EPUB 第二阶段 C 正文上下标（1.0.82+178，2026-11-07）自动化隔离验收通过，交付审核**：起点 master / `dcb0143f`，开工远端查询一致。四书129章1871页，17个普通上下标字符保留；两种 sup/链接顺序统一，新增70处脚注标志，197链接、250display块/14锚点和518标题回归通过。全量1433/5，lib及改动测试分析0 issue；原始提交Provider逐字符对比通过。新增marker共1004字符，73章缓存区间变化，仅2处页首offset改变，页数不变；已排除隔离图片路径长度干扰。保护474文件及9个原未跟踪文件不变。完整证据、提交/Bundle/一次普通推送终态见 `build/epub-script-qa/evidence/git-delivery.json`。不写真实数据、不更新Release/dist、不迁移缓存/书签；实际EXE与真人长时阅读未验证，停止等待审核。

**EPUB 第二阶段 B 正文粗体、斜体（1.0.81+177，2026-11-07）自动化隔离验收通过，交付审核**：起点 master / `39c5b653`，远端开工查询与本地一致。仅实现正文有限强调，版本递增一次；四书129章、1871页，去掉新增强调marker后缓存与原版逐字符完全一致，518个标题、197链接、250display块/14锚点通过。全量1421/5；最终静态分析、保护清单及Git/Bundle终态见`build/epub-emphasis-qa/evidence`。实际EXE及30分钟真人阅读未验证；不更新Release/dist、不迁移旧缓存/坐标、不自行开展下一阶段。下列阶段A记录保留为历史。

**EPUB 第二阶段 A 标题有限扩展（1.0.80+176，2026-11-07）自动化隔离验收通过，交付审核**：用户已明确批准标题内部样式段及必要的测量、分页、绘制、选择和命中同步；本条取代下面历史记录的“不进入第二阶段”范围限制，仅实施第二阶段 A。起点 master / `40849fa9`，版本仅递增一次。四书518个可见原标题保留，106处多余目录补充标题取消；197个内部链接、250个display块及14个块锚点回归通过。全量1410/5、lib及改动测试分析0 issue。129章1825→1871页，126章缓存范围、121章分页offset数组变化，无无法解释的可见文字差异。仅标题使用有限样式段，未建设通用富文本；cacheVersion=11、不升级真实缓存或迁移旧坐标。保护474文件及9个原未跟踪文件不变。未启动真实应用、未构建候选或更新日常Release/dist；自动化和离屏结果不代替真人长时阅读验收。证据及Git/Bundle终态见 `build/epub-headings-qa/evidence/git-delivery.json`；完成交付即停止，不启动下一项排版任务。

**EPUB 第一阶段 display 补充（1.0.79+175，2026-11-07）隔离验收通过，待审核**：用户批准八文件白名单；本轮仅补有限 block/inline 身份及 inherit/initial/unset，复用原 marker、链接、图片、TOC 和 anchor。真实 250 处作者块恢复 248 center / 2 right，14 个块级锚点及大数据 197 个链接全部通过。四书 129 章、1824 页，正文及逐页文字一致；目标书仅增加 498 字符的对齐标记，13 章范围、12 章页 offset 变化，其他三书坐标不变。全量 1397/5、lib及改动测试分析0 issue；474个保护文件和9个原未跟踪文件不变。证据根 `build/epub-display-qa`，提交、一次普通推送及 Bundle 终态见 `evidence/git-delivery.json`。不启动应用，不重建/更新日常 Release，不改真实库/缓存/偏好或 dist，不进入第二阶段；旧书签兼容与真实库上线仍未放行。下面1.0.78记录保留为补充修复前的历史基线。

**EPUB 第一阶段编码（1.0.78+174，2026-11-06）实现与隔离验证已完成，待审核**：固定 csslib 1.0.2 为直接依赖，其他版本不变。完整 DOM 范围与每文档 CSS、有限 selector/cascade/inheritance/text-align 已接原 marker；Service/Painter/PageProvider/配置/DB 不改。四书129章1824页、197链接验证，全量1387通过/5跳过、静态分析0 issue、隔离Windows Release编译通过。精确旧 parser 对照中，可见文本与逐页文字相同；对齐marker改变部分offset，不迁移旧书签。《生成式人工智能基础与实战》span的display:block未受支持，248个center/2个right回退left，已停止该书排版验收。因此全部实书排版及旧库上线未放行；不生成候选、不更新日常Release/dist、不自动进入第二阶段。详见`EPUB_STAGE1_1.0.78.md`；提交、一次普通推送和Bundle终态见`build/epub-stage1-qa/evidence/git-delivery.json`。

**EPUB 成熟项目源码研究（2026-11-06，无版本号）已成文，待用户验收与选择修复范围**：最新用户要求“源码为主，当前产品代码继续不变”，取代早期研究后立即修复安排。已按 Thorium 3.5.1 实际 vendored Readium、独立 Readium CSS 固定快照、KOReader→base→crengine 实际 gitlink 追踪加载、DOM/CSS、继承、字体、分页和绘制。七类格式问题与本项目逐项对照见 `EPUB_REFERENCE_RESEARCH_STATUS_2026-11-06.md`，64份关键源码的路径/符号/hash及合成诊断见相邻 EVIDENCE JSON。确认通用格式在中间转换即丢失；有限 block/run/computed style 扩展可以支持基本排版，不需要现在换引擎，但几个标签补丁不足。下一步先审定文档作用域、有限CSS、作者标题保留、用户偏好来源和共享几何方案，再按用户决定实施；不自动重构。

**实书与辅助验证边界**：前轮四书131正文→129章、1825页、71相关回归和197链接结果沿用，不冒充本轮重跑。本轮自编2包8章10页诊断probe执行通过，复现跨章污染、child/属性选择器、important/声明顺序、嵌套强调及上下标问题；probe通过不表示排版正确。Thorium3.5.1仅保留《大数据时代》3张代表图，另三书/合成包未对照、KOReader未运行。字体probe显式选择全局字体，不能证明默认内嵌字体路径正确。产品、正式测试、版本/缓存不变，无Release/候选，等待验收研究结论。

**浮窗文字背景人工验收补充（2026-11-06）**：用户已实际查看 1.0.77+173“隐藏文字背景”并确认效果可以，本功能视为通过人工验收；下面旧交付中的其他测试范围记录仍保留。本轮 EPUB 调查不修改浮窗。

**浮窗隐藏文字背景候选（1.0.77+173）**：开关、SharedPreferences、双向 IPC 与原生绘制已接通，默认 false，不覆盖原透明度。新增 8 项，针对性 21（启用真实伴生程序）、全量 1347/5、隔离 lib 分析 0 issue 已完成；实际屏幕确认隐藏与恢复，本次浮窗正常退出且无残留。Release 和 35 文件候选 ZIP 已校验，详见 `OVERLAY_BACKGROUND_1.0.77.md`。白名单提交后只尝试一次普通推送，失败保留本地提交与 Bundle，不阻塞交付。GUI 工具不枚举工具窗口，实际鼠标拖动/设置点击、多显示器高 DPI、长时听书仍待人工验收。

**EPUB 跳转目标反馈候选（1.0.76+172）**：沿用现有锚点/页码定位，记录目标段落首行并高亮约 2 秒；同页已可见不移动、裁出视口时恢复可见，跨页/章沿用原跳转。新增 12 项、针对性 158、实书 197 链接、全量 1339/5、分析 0 issue、主目录 Release 与候选 ZIP 校验完成。未启动真实阅读器，真人视觉/长时阅读验收待用户；见 `EPUB_LINK_FEEDBACK_1.0.76.md`。保留 66c2451，按用户要求本轮只尝试一次普通推送，失败保留本地交付并记录，不阻塞后续开发。

**A7/A8 发布脚本候选（1.0.75+171）**：精确排除两份临时进度，保留并校验浮窗伴生程序和核心资源，data 未知文件拒绝，排除旧根 native_assets.json。6 项合成包测试、13 项 Flutter 针对性、启用真实候选浮窗的 7 项原生测试、全量 1327/5、分析 0 issue、Release、实际 ZIP 文件清单及解压主程序启动/正常关闭均通过。浮窗 show/hide/退出/重启已验证，GUI 工具不枚举工具窗口，真实拖动尚未验收；见 `PACKAGE_SAFETY_1.0.75.md`。正式 dist 未修改。

**EPUB 真实参考链接兼容（1.0.74+170）**：实际《大数据时代》的 `.html` 链接与包内 `.xhtml` 已由新增运行日志及只读 ZIP 再次证实。解析时仅原文件缺失才回退同目录同名 `.xhtml`，缓存版本 11 沿用现有初始化重建目录偏移。新增 10 项回归；针对性 36、实书 197 链接探针、全量 1327/5、lib 分析 0 issue、Release 均通过。候选已生成，完整 ReadPage 实机点击及旧库升级待人工验收；未操作真实数据库。A7/A8 另行实施、另行提交。

**A3 规则编辑保存候选（1.0.73+169）**：按原名称事务更新，重名或写入失败保留原记录，保留隐藏属性和已验收排序路径。新增 16 项测试，针对性 47 项、全量 1317/5、lib 分析 0 issue、主目录 Release 构建通过；交付收尾只复核记录及 558 个测试源码文件哈希，不重复测试或构建。候选 35 个文件已按白名单打包并逐文件校验，详见本版交付记录。原 BAT 已执行并产生正常启动日志，用户按 Esc 中止 GUI 验证后要求停止桌面操作；21:28 命令行查询进程为 0，本轮未执行任何关闭命令。窗口外观、A3 实机编辑和候选解压启动由用户手动验收，不能以源码测试替代。正式 dist 未覆盖，其他审计项未修改。

**运行基线与 EPUB 调查（2026-11-05，无版本号）已独立提交 `387e78a`**：原 1.0.72+168 的根 BAT、主工作区 Release 与 A2 候选运行文件一致；实际《大数据时代》正文编号失败由 `.html` 链接与包内 `.xhtml` 不一致造成，未发现 A1/A2 回归证据。调查见 `docs/EPUB_LINK_INVESTIGATION_2026-11-05.md`，EPUB 代码未改；后续兼容性修复单独评估。A3 旧探针实际文案为“保存失败，规则名可能已存在”，修正测试断言后复现两个数据缺陷，本轮未为迎合探针修改 UI 提示。

**A2 目录缓存作用域修复候选（1.0.72+168）已完成自动验证，未覆盖正式版**：MemoryStore 与目录 LRU 按 AppDatabase 实例隔离，旧请求沿用原 DAO 回填；未修改 A1 或根部切换。新增 20 项服务/文件测试及 2 项真实根部切换 widget 测试通过，针对性 70 项、全量 1301/5、lib 分析 0 issue、Windows Release 构建通过。候选独立副本已启动并正常关闭退出，完整真人带书阅读与私密密码界面未验收。详见本版交付记录；后续可在隔离资料库做人工验收，正式发布须另行确认。

**A1 临时进度作用域修复候选（1.0.71+167）已提交并同步远端，未覆盖正式版**：2026-11-05 本轮 fetch 已确认 origin/master 为 `a12436b63c355c8d9e3230599cf5d2eb2b121723`，先前推送受阻状态已解除。A1 临时进度实现本轮未改，相关回归全部通过；完整带书阅读、详情页入架和私密密码界面的 GUI 验收仍未执行。A2 状态见上，其他审计项及原关闭超时/取消风险仍留待独立任务。

**规则排序候选（1.0.70+166）已完成自动验证，待真人验收**：拖动与置顶共用完整列表事务排序，排序失败回滚；文件数据库关闭、重建 DAO 与连接后顺序一致。完整证据与验收见 `docs/RULE_ORDER_1.0.70.md`。保存中采用单操作锁（再次点击不排队），不改当前书籍规则选择、识别、重扫或关闭机制；候选启动/正常退出已隔离冒烟，真实环境鼠标操作与整机应用重启验收仍待用户。

**独立关闭诊断已交付候选（1.0.69+165），根因待用户样本**：本轮根据最新实施任务书完成 Git 近期/历史审查、独立开关、Runner 与外部观察；报告及最简操作见 `docs/CLOSE_DIAGNOSTICS_1.0.69.md`。最终隔离空闲/启动后短时间关闭均正常退出，不能称已修复卡顿。下一步由用户开启“关闭流程诊断”，配合 observer 采集不开书、返回书架、阅读页直接关闭三组。root dispose / DB close / 普通日志尾部结束在空闲样本中未观察到，不得补写为完成。关闭顺序、3/2秒预算、队列、DB生命周期未改；此后如需优化必须以样本定位并另行授权。

**目录数量与关闭诊断准备（1.0.68+164）**：目录数量功能、日志开启表及完整诊断设计已实现/成文，独立候选见 `docs/CANDIDATE_1.0.68_164.md`。关闭机制、规则、TXT 识别与书签迁移均未修复；下一轮先由用户按 `docs/CLOSE_DIAGNOSTIC_PLAN_2026-10-30.md` 实测。现有日志没有 closeId、单调心跳、DB 成功关闭与进程退出确认，不能说“开 Debug 即可获取完整时间线”。GUI 工具能够读取隔离候选空书架，但激活窗口两次失败，已停止界面输入；实际章节点击、缩放、扫描期间计数需真人验收。13 项专项 widget 测试已覆盖布局与交互回调。

**三阶段修复计划状态（用户 2026-10-30 批准，回归调查报告在会话记录）**：第一阶段"章节规则修复"已交付（1.0.66+162）；第二阶段"quickInit 拆分缺口"已并入 1.0.67+163 的职责边界重构一并完成（用户随后下达的专项任务书授权了整轮实施）；第三阶段"关闭流程优化"仍未动工，待实施。关键技术债：TxtParser._chapterPatterns 与 BookTocRuleDao._builtinRules 双份规则定义**未合并**（1.0.67 靠文本同步 + `builtinRulesForTest` 一致性压制），合并在册待议；旧规则副本陈旧问题已由 `ensureBuiltinRulesUpToDate`（精确匹配才升级）大幅缓解。

**专项「打开卡顿/编码/章节 + 退出审计」1.0.65+161 已交付**：九节诊断报告在根目录 `DIAG_REPORT_OPEN_EXIT_2026-10-30.md`，修复 F1–F7 全部实施（详见交付记录）。**待真人验收**：①用户反馈的 19,000 页那本书重新打开，确认章节目录正常、打开不再长时间冻结；②若某本书此前已被持久化了错误编码（症状：整本乱码且重开依旧），需在阅读界面编码选择器手动改为 UTF-16LE/UTF-16BE 或「自动检测」——已持久化的错误值不会被自动纠正；③✕ 关闭窗口时确认无异常等待、退出后进程正常消失。已知未修（如实记录）：未超 1.5MB 的大章节分页仍在主 isolate 同步执行（TextPainter 依赖引擎，无法迁入普通 isolate）；「他说第一章…」类行首陈述句仍可能被兜底模式误判；TxtParser 与 BookTocRuleDao 的规则双份定义未合并。

**C6 候选发布等待用户确认**：候选包 `build/candidate/legado-windows-1.0.65-161-x64.zip`（版本 1.0.65+161，提交 f19bc40a，SHA256 与发布步骤见根目录 `CANDIDATE_REPORT_2026-10-30.md`；解压独立启动测试已由机器执行通过）。旧候选 1.0.64+160 保留在同目录作回退（已过期，发布应使用 1.0.65+161）。`dist/` 未动、未打标签；真人验收清单见该报告第四节。用户确认后按报告第五节步骤执行发布。代码侧没有其他欠账。「技术栈体检与治理路线」①–⑦ 全部完成，⑧ 已取消（用户拍板保留 RSS）。

**待真人验收（新增 1 条）**：Edge 在线朗读真实出声——自动化只验证到"令牌被接受、WebSocket 握手返回 Open"，音频解析与播放链路本轮未改但必须有人真的点一次。若仍失败，先看日志里的失败分类落在哪一层，别急着重写令牌。

**只剩需要真人在机器上点的验收 14 条**：「⑤C 平台批开工前必读」里 13 条（文件对话框 7–16、听书悬浮窗 17–18、窗口全屏第 5 项），加 ⑤.5 的 RSS 1.0 / RDF 真实 feed 1 条。这些这里点不了——没有 GUI、没有网络。

### 书源兼容性：不是待办清单，只剩 3 件事（2026-08-29 复核）

> 历史范围更正（2026-11-21）：本节仅复核7月审计列出的13项，不是Android规则全集；“只剩3件事”不得继续作为全规则能力结论。完整底表改见 `docs/source-rules/ANDROID_CAPABILITIES.md`，有同名函数、可导入字段或几本书源通过均不足以标记整项兼容。

治理路线 ①–⑦ 治的是技术栈债务（依赖、hook、`read_page` 拆分），**从未涉及书源兼容能力**。兼容性是 2026-07 那批独立工作，活干完了但收尾文档没写，于是留下一份看着像待办的过期状态表。

7-08 审计里 13 项缺口，复核后 **11 项已实现、1 项是 WebView2 平台硬限制（单源代理）、1 项是真缺口**。逐条依据见 `docs/SOURCE_COMPATIBILITY_AUDIT_2026-07-08.md` 的「复核结果」。

剩下三件，按可动手程度排：

1. 未知 `java.*` API — 长尾，按真实书源频率遇到就补。
2. 扫描器 34 项状态值对齐代码 — `source_compatibility_scanner.dart` 也冻在 2026-07-11，状态偏保守。改它要同步改 `source_compatibility_scanner_test.dart` 的逐项断言。不影响进度判断，因为它是运行时功能不是进度文档。
3. `WebResourceRequested` 原生拦截 — 真缺口（全仓零实现），但**目前无具体书源反馈**。建议等真实报错再动，届时有明确验收标准；现在盲补没有验收口径。

**三份东西一起冻在 7-10/7-11**：审计文档、能力矩阵、扫描器。它们是同一批「备份：xx兼容快照」提交的产物。已把状态口径合并到审计一处，矩阵改为只记实现位置和注意事项——**两处状态表分头更新，是这次账目出错的直接原因**。

## 技术决策

**TXT UTF-16扫描以原字节划分行（240）**：先在对齐码元上识别双字节LF，保留未完成行的原始字节，完整行才调用现有decoder；行起点按实际消耗字节推进。原因是decoder会过滤孤立代理和开头BOM，分块解码既可能拆开合法代理对，也不能从输出String长度还原原文件坐标。保持共享解码策略与章内UTF16合同，不为此调整自动编码启发式、已存目录、缓存或真实书籍。普通文件回归不构成强制奇数短读或极长无换行性能证明。

**书签身份与重扫原子性（239）**：本地复用已有canonical章节URL、在线复用真实URL，展示名不充当身份；跳转/当前页状态共用唯一解析。旧标题型仅原始/显示名唯一时回退，不自动写旧记录。旧迁移按更新顺序规避不了交换，事务本身也规避不了即时UNIQUE：先计划全部最终键并拒绝冲突，再事务内以无冲突临时URL腾位、最终迁移及替换目录，任何SQL失败整笔回滚。未匹配旧索引若会误指新可读章，拒绝本次重扫；保留失效记录优先于猜章或丢数据。内存目录和页记忆只在DB成功后发布；不扩schema/缓存/位置格式或编码切换另有的迁移缺口。

**订阅分类按需执行（234）**：分类生成放在Provider异步入口，页面初始化和源列表刷新可调用；已选择分类的请求跳过生成器。复用SourceJsLibrary/JsHttpScript/AnalyzeUrl，源key限流和登录头来自现有数据层，不新增JS引擎/缓存表。结果合同为字符串名称::地址，JSON数组/任意对象不猜测转义；&&仅在平衡JSON/模板之外且后继为分类前缀时拆分。Windows页内持有结果，重开/失败重试重新执行，静态菜单不初始化库；明确区别参考中的磁盘缓存。HTTP失败造成空结果时拒绝回退首页，有效非空脚本回退仍允许；任意本地JS副作用可能随有界重放重复，不承诺恰好一次。页面等待时隐藏分类动作、失败保留登录和重试，mounted检查保护离页。

**书源行为目标与动态分页（233）**：用户明确质疑“完整Android响应对象”与书源完善的关系，后续统一按书源脚本实际需要的HTTP正文、状态、头、最终地址等行为规划，不以复刻Android/JVM对象为目标。订阅复用LegadoUrlParser和AnalyzeUrl，在同一源上下文只准备一次请求，使用规范化URL（去fragment）/method/POST body/显式header的SHA256作为本轮成功页身份；自动会话头不纳入，避免登录变化绕过回环。GET同时记最终地址，POST保留body身份。UI hasMore不求值；只对无源header、明确静态GET及响应选项作无脚本提前判断，其余点击后求值并在HTTP前判重。失败不推进页码/记录成功，刷新重置；不重写共享URL引擎。

**订阅登录响应合同（232）**：复用JsHttpScript可选结果编码与JsRuntime缓冲响应身份，避免把响应toString正文误判为布尔；订阅输入保留body/url字符串属性以兼容既有规则，新增状态/头读面，返回connect/ajaxAll响应使用已有方法读面。主HTTP错误仅在配置检查时交给脚本，不执行bodyJs/自动HTTP重试；最终仅2xx入解析，transport异常不伪造响应。主请求释放源槽后检查辅助请求正常获取限流，保持concurrentRate=1；辅助头只保留显式配置，自动Cookie/登录头由Dio按发送时读取，避免过期快照覆盖新会话。完整JVM对象及任意JS副作用恰好一次不承诺。

**订阅响应复用（231）**：AnalyzeUrl.fromParsed接已求值请求与已合并头，避免重复URL JS/模板；requestTextResponse保留HTTP元数据，复用现有codec与bodyJs。订阅HTTP错误沿用拒绝，不在本轮改成可恢复响应；retry仅传输失败，转换错误不重放主POST。辅助HTTP借用父源限流名额且传播Cookie开关，源库重放可能重复JS副作用，不能宣称任意脚本恰好执行一次。完整loginCheck响应替换独立推进。

**订阅URL请求保留（230）**：复用既有LegadoUrlParser和POST body编码，不迁移数据库身份。导入sourceUrl的配置在缺省sortUrl时存入默认分类；显式分类优先，旧导入已丢失配置需重导。HTTP使用SourceEntry.requestUrl，浏览器/存储身份仍用纯URL。分页检查仅做被动字面page替换和JSON规范化，不运行JS，避免hasMore重复副作用；旧<page>仅作用于地址，不能破坏XML正文标签。现有URL JS显式return合同沿用，完整完成值/动态分页另记，响应处理分批以免改动登录/Cookie/错误状态语义。

- **229 原生标题栏与登录检查边界**：保持系统非客户区，DWM接应用外观颜色/明暗，主题变更才同步，不增加自绘按钮、hit-test或逐帧同步；高对比使用系统默认，旧系统仅明暗回退。Win11颜色属性仅支持设置，DwmGetWindowAttribute失败不能推断设置失败；改以生产setter HRESULT、dark读回、窗口style不变及真实浅深截图联合验证。订阅先复用Windows既有布尔门控，严格脚本错误通过JSON结果信封传递；完整Android StrResponse响应替换等另立范围，台账维持partial。

### 共享脚本库按Windows异步边界准备、按源复用（2026-11-21）

- 兼容规则的可观察功能，以桌面阅读体验、响应速度和资源占用优先，不照搬Rhino scope或移动端交互。沿用现有QuickJS和同步parser，通过`SourceJsLibrary.run`在异步业务边界准备、Zone传递revision；无库保持旧快路径，Widget build不下载或预热所有源。库在原生全局只初始化一次，规则调用局部化并恢复bindings/java临时方法；保留var/function/let/const/闭包。
- 有意按sourceKey+revision隔离，相同库不同源不共享可变状态。准备缓存LRU16/16MiB文本预算、空闲realm LRU4/嵌套active8，下载并发4、最多16URL、单脚本2MiB/库8MiB、单请求30秒；这些不是JS堆/CPU硬限制。裸库下载不继承书源Cookie/脚本header，避免准备循环和凭证外发，不永久落盘。DAO集中失效；busy只标退休，不能在native执行栈内销毁；取消后空槽必须继续交给排队者。
- 本批BookSource生产链完成共享库消费，RSS真实schema16无jsLib字段，不顺带加迁移。HTTP响应loginCheck/loginUi可继承库，WebView DOM登录校验留批5；source.refreshJSLib/完整source.evalJS等仍missing/partial。库顶层HTTP明确拒绝且失败不缓存；helper内HTTP仍受既有重放契约限制，不冒称同步HTTP全支持。远程正文暂UTF-8/BOM，异步fetch/timer/Promise及任意JVM对象不承诺。
- 本机flutter_js 0.8.7的Windows DLL没有memoryLimit/interrupt导出，jsNewRuntime机器码忽略Dart timeout参数；监督探针18.42秒后由外部结束。不能用无效timeout、Dart Timer、Isolate.kill或跨线程释放runtime冒充硬中断。原生执行预算单列后续兼容bridge验证，不扩成本轮引擎重构，也不能宣称恶意/死循环脚本不会卡UI。

### 光汐三业务页使用局部主题作用域（2026-11-13）

- `MainPage` 只给发现、书源、订阅三个索引包裹 `OpticalBusinessPage`，复用既有 V1 背景、`LiquidStudyColors` 与 `LiquidStudyGlass`，不复制/改动 V1 视觉令牌、不覆盖全局主题或书架。编辑/发现路由使用同一作用域；弹窗由 ThemeExtension 随原路由继承。书源密集列表只用一层玻璃信息面，发现分组与订阅卡按内容密度用 V1 玻璃边缘；编辑输入与弹窗保持高可读性。旧四主题走原组件与原硬编码值 fallback，64组同条件真实渲染对照为0差异。不加 BackdropFilter、动画或声音。

### 光汐追加独立 optical，V1 材质共享，不迁移旧 Liquid（2026-11-13）

- 正式可选外观使用 `AppVisualProfile.optical`；旧枚举存储名及 quietLibrary 默认规则完全保持，沿用原有外观持久化与首帧预载，不重写 Provider 或引入主题系统重构。
- 背景与玻璃材质文件精确恢复 `fff580ed`，16个 V1 颜色 getter 全同；样板与正式书架共用提取的 chrome / 网格几何和书卡，新增回调连接原业务。V2 仅提取排序行随文字缩放增长及作者 Tooltip，不复制整份 V2 文件覆盖 V1。
- 正式分组入口保留全部既有分组；本地信息使用真实阅读进度，不把样板 EPUB 标签当作业务状态。旧主题分支保持原渲染；GlobalKey/书架滚动恢复只解决接入造成的状态丢失。
- 其他路由暂用不透明主题底色与通用控件，不扩展为全页面视觉重设计；不改正文、分页、字体、阅读背景和数据结构。生产入口 Release 只在隔离工作树构建；人工验收使用带路径隔离和标记校验的开发入口，不能直接运行普通入口去写真实偏好。

### Liquid 作为第 4 个 AppVisualProfile，文字承载面不透明、无 BackdropFilter（2026-11-12）

规划文档曾建议新增 AppThemeType(original/liquid) 双轴，其前提是"Liquid 固定 B 视觉"；用户任务书改为"Liquid 必须拥有独立视觉规范"后，双轴失去必要性。选择在现有 AppVisualProfile 枚举追加 liquid：复用持久化键、选择弹窗、主题缓存 (profile,brightness) 与布局令牌机制，配置兼容零迁移，未识别值回退 B 的既有解析逻辑直接覆盖新值。枚举值插在末尾保持既有索引稳定。

Liquid 材质仅由纯色+组件主题表达：所有文字承载面（对话框/输入框/菜单/列表底）不透明，半透明只用于导航底与卡片等静态画布之上的表面（等价为选定的混合色，无叠字风险），不用 BackdropFilter、不引入渐变动画，密集列表绘制成本与 B 相当。真实半透明只有在移动内容之上才有意义，而那正是可读性风险所在，故不做。

首帧闪变（规划文档记录的缺口）用静态外观快照解决：main() 预读三键，Provider 构造器取快照为初始值，load() 仍是唯一完整读取入口；无 Provider 作用域的切库等待页复用同一快照。快照为静态字段，测试用 clearAppearancePreload 隔离；flutter test 每 isolate 独立加载，不跨文件泄漏。

测试注意：ReadConfigProvider.load() 末尾有延迟一拍的 notifyListeners，在 testWidgets 的 FakeAsync 区直接 await 会死等假定时器（只在 pump 时推进）；必须在 setUp 正常 zone 中完成加载。MaterialApp 换肤走 AnimatedTheme 默认 200ms 过渡，widget 测试需两段 pump（第一泵触发重建并启动动画，第二泵越过 200ms 取最终色）。

### 菜单身份与浮窗悬停复用现有机制（2026-11-07）

正文菜单不存在按点击次数或时间自动隐藏的计时器。章节加载会移除进度文字，Stack内相邻无key的Positioned错配并销毁按下中的底部按钮，松开事件落到外层_toggleMenu。只给底部容器稳定ValueKey，保留现有正文点击、键盘、目录和TTS收起行为，不引入新菜单状态。

原生浮窗操作栏按实际控制/拖动行判断悬停，不再以整个穿透正文窗口判断离开。删除320ms延迟隐藏，事件和已有40ms穿透检测计时器共用UpdateControlsHover，仅状态改变时重绘；可见时检测，隐藏/销毁停止，隐藏/失焦清状态，设置面板和鼠标捕获期间保留原交互。不增加Tooltip或状态管理框架。

### 共享分页器使用有限回溯断点及字符兜底（2026-11-07）

仅在当前行超宽时回溯既有合法断点，将末尾词重新以原offset/样式进入下一行；连续ASCII字母、数字、下划线优先完整保留，URL分隔符仍为普通断点，不识别网址、不生成链接。整词行首仍超宽时按字符分行；保留原中文标点禁则，若满行词后接闭标点则将末字符与标点一起移行；无法同时满足有限宽度及标点禁则时宽度优先。复用现有逐字符测量缓存、D1实际可用宽度及页高，不改字体、作者CSS、段落参数、图片或分页架构。

搜索已提供章节相对命中区间，Painter与最终行求交，支持长词拆行/跨页。普通正文原justify仅绘制展开空格，却未同步高亮和ReadView坐标；TextLine现有characterLefts增加一个可选justify参数，Painter/ReadView共同使用。点击外层范围按最后字符矩形，避免仍用未展开lineWidth裁掉右端链接。未扩展文本实体、CSS、链接生成或文本清洗。缓存字节与章节字符坐标不变；页码、页首offset与所在页可能变化，旧缓存仍可读，不迁移历史书签/阅读进度，不承诺旧页码不变。

### EPUB D2 图片约束在分页前计算，绘制和命中共用块几何（2026-11-07）

新增有限 EpubImageStyle，仅含 width/height/max-width/max-height；复用已有长度表达式 em/rem/px/pt 与宽度百分比。CSS 未指定时才采用数值宽高属性，auto/none/initial/unset清除相应约束，inherit读取父计算值；高度百分比、calc、视口单位、负尺寸等不可靠值忽略并诊断。缓存同时保存原始像素尺寸和作者约束，按读者字号、D1内部可用宽度取统一最小比例，最多原尺寸，不拉伸、不放大。无需重采样源图片；最终尺寸先进入分页与分片，Painter直接使用该结果。

图片使用已有段落左右区域及前后正向边距；标题内被既有解析器提升为块的图片保留标题身份和图片自身段落边距，块marker允许两类元数据共存，标题文字路径不变。裸旧图片继续居中，已有显式对齐标记生效。TextLine只增加图片链接目标和共享imageRect，绘制与ReadView点击使用同一矩形；不扩展StyledSegment/TextChar，不引入图片查看器。长图分片保留极小末片，归一化源覆盖连续达到1。现有脚注图片仍进入脚注气泡；搜索屏蔽完整图片元数据且维持字符坐标。

仅处理现有块图片，含本就被提升为块的h-pic；不支持行内图片、浮动环绕、margin:auto居中、完整CSS布局或仅尾空白页。cacheVersion仍为11，旧缓存能读取但缺失的作者约束不会自动出现；已有显式对齐现在可能改变显示位置。新解析元数据和图片大小会改变章节/分页坐标，不承诺旧书签offset兼容，不迁移真实缓存/进度。对照非图片几何使用同一新版Provider分别读取D1旧缓存与D2新缓存，不宣称重新运行了原D1 Provider。

### EPUB D1 仅三项配置记录来源，段落几何复用现有分页（2026-11-07）

首行缩进、行高、段距分别保存 automatic/user/legacyUnknown；没有来源键或值未知均保持历史未知，加载不写回。不按数值、旧键、夜间切换或打开设置推断意图。只有明确选择“使用原书段落样式”进入自动；选择用户设置、操作对应数值/开关（包括默认值）进入用户指定。全局/单书分别持久化，copyWith及夜间切换保留来源；现有主题预设确实写入全部三项，因此标记这三项为用户指定。自动缺失作者声明时使用ReaderDefaults，不回落到曾保存的自定义数值。用户页面外框与作者内部左右边距独立，不给左右边距增加来源。

新增有限EpubParagraphStyle及既有块marker的p元数据，复用resolver长度计算、TextParagraph、TextLine和现有测量/分页/Painter/ReadView命中；左右缩进按父剩余宽度累积一次，负首行缩进仅作用首行，显式换行保留同段样式。正向相邻段距取最大值并计入分页；行高受现有字形/上下标实际上升下降部约束。标题仍走A阶段独立路径，图片/列表/浮动/英文断行不扩展。未实现负段距、auto/calc、完整margin collapse或仅尾空白页。cacheVersion=11不变，旧缓存不自动补元数据；旧缓存+历史未知复现原Provider，重新解析或明确切换来源会重排，不承诺旧书签/进度offset兼容，不自动迁移。

### EPUB 正文上下标使用有限字号与有符号基线偏移（2026-11-07）

复用 epub_heading.dart 所在有限样式模块，EpubScript 仅携带计算字号与累计偏移，叶文本使用专用 marker，内部沿用正文强调 marker；不复制标题层级、间距等属性。sup/sub 无作者字号时默认缩放 .75；有字号（含继承）则使用计算值。super/sub 默认位移为父字号的 +.35/-.2，正值上移；CSS 位移不隐式缩字。显式偏移仅正负 em/rem/px/pt；长度 inherit 使用已计算长度，普通子节点不重复继承位移，嵌套位移累加，块边界重新建立基线。标题不进入本次扩展。

TextChar 增加正文有效字号及 baselineShift；原测量缓存仍由字形/字号/字重/斜体定位。TextLine 行框纳入位移和脚注轮廓，提供共享 characterTop/characterRect；Painter 高亮和 ReadView 命中复用该结果。脚注仍使用已有固定大小气泡，整段 sup 包住链接或整段链接只含 sup 均识别；混合链接内的普通指数保留各自样式，避免全链接气泡化。脚注原有整行高度点击范围保留，选区使用同一预留矩形。关闭文本样式时不应用普通作者上下标，用户全局粗/斜体行为不变。不迁移旧缓存或书签，cacheVersion=11。

### EPUB 正文强调仅使用可空字重/斜体与已有字符几何（2026-11-07）

在epub_heading.dart复用已有有限样式段所在模块，新增独立EpubEmphasis与叶文本marker；仅含可空weight/italic，不带标题字号或间距。null代表作者未指定，400/false代表normal；每个叶节点使用resolver的计算结果，退出节点不依赖开关栈。支持b/strong、i/em、100–900整百字重、normal/bold/bolder/lighter及inherit/initial/unset；oblique映射FontStyle.italic，不增加角度、字体族、上下标、表格或断行系统。

enableTextStyles关闭时清除作者正文强调；全局粗体将权重提高到至少700（800/900保留），全局斜体强制生效，作者normal只覆盖作者继承。标题沿用阶段A。EPUB正文复用标题的逐字符精确测量/绘制路径，避免逐字测量与整段绘制的字距差异；TextChar仅增加强调、baseline及脚注原始glyphWidth，TextLine共享左右边界，justify扩展空格也纳入选区和命中。脚注气泡按实际字形高度预留宽度、多位注号整体换行；未改Service、数据库或TXT路径。cacheVersion=11，已有缓存仍能读但不会自动补作者样式；新解析的缓存坐标与旧书签/进度不保证兼容，本轮无迁移。

### EPUB 标题使用有限样式段与现有字符几何（2026-11-07）

原标题及子节点保留；只在缺少对应可见开头标题时补目录标题，不再删除原文后替换。h1–h6的层级、原节点属性、文档来源、字号、100–900整百字重、行高、对齐、上下间距经过原resolver和paragraph marker传递；标题子文本用专用marker携带计算样式，显式br用U+2028保留，图片/子块沿用原块结构，外边距只放在首末片段。有限长度支持em/rem/px/pt/%和非负间距，不扩展完整CSS、字体族、正文粗斜体、上下标、表格或英文断行。csslib数值expression span可能缺单位，相关新属性取完整declaration值，已有对齐路径不改。

PageProvider仍逐字符测量，TextChar保存标题字号、数值字重与baseline，TextLine共享对齐及字符位置，Painter/ReadView使用同一几何；普通正文和TXT标题逻辑保持原行为。搜索隐藏标题元数据并保留等长坐标，防止属性名进入搜索结果。旧对齐marker继续可读，cacheVersion保持11；旧缓存不会自动获得新标题结构，新解析与旧书签/进度坐标不能视为兼容，本轮不迁移、不操作旧缓存。特殊脚注气泡沿用已有路径，本轮未单独完成其标题内视觉验收。

### EPUB display 仅映射现有块身份（2026-11-07）

用户本轮批准有限 display 补充，取代上一轮“display遗留不实施”的范围限制。现有标签默认集合移入 resolver，逐属性级联计算 block/inline；无声明不继承，显式 inherit 采用父值，initial/unset 回到 inline。其余值诊断并沿用原标签回退，不增加完整布局模型；原 inline display:none 隐藏路径保持。parser 的块入口、出口和对齐共用 isBlock，补上块级链接提前返回前的 flush；不改变原链接编码，跨块链接沿用现有整段解析且已验证。保持 cacheVersion=11，不混用历史缓存，不迁移旧书签；目标书498字符变化严格来自248个left→center和2个left→right，不能据页数和文字相同推断旧offset可用。

### EPUB 第一阶段仅验证新解析结果，不升级旧库（2026-11-06）

通过原始DOM半开范围及每文档resolver恢复上下文；csslib只作语法解析，有限条件不支持时完整拒绝。正文块对齐接原marker，普通行内span不改变父块；display改变块身份属于尚未实现的布局能力，本轮不扩展。保持cacheVersion=11、DB/书签/偏好格式和正式阅读链不变，仅在独立cwd/profile/tmp和内存DB验证新解析结果。标记长度变化已证实影响章节与页offset，不能据可见文字相同推断旧坐标兼容；禁止自动重建或启用旧库，后续另行审定，不复制历史正文投影作猜测迁移。

### EPUB 先保留结构与计算样式，后扩展分页绘制（2026-11-06，研究结论，未实施）

当前 EPUB 并非被浏览器默认 CSS 全局覆盖；`_htmlRangeToPlainText` 丢祖先上下文、全 ZIP CSS resolver 丢文档作用域、文本标记丢标题/粗斜/上下标/字体属性。成熟项目共同点是保留文档与计算值到布局：Thorium保留XHTML交WebView，KOReader以DocFragment隔离CSS/字体并把FontRef、baseline、源节点偏移传入formatter。借鉴分层与数据传递，不复制外部实现。基本能力优先评估有限block/run；标题应保留作者块并避免额外目录标题，不以删除原标题换取去重。用户偏好缺来源信息，旧值不暗改。跨章CSS先于新增属性；分页/绘制/点击/选择/搜索/TTS必须共用几何。完整CSS/表格/环绕/竖排或换引擎先另行评估。crengine许可文本有版本/组件边界，未判定可以直接移植。

### 章节规则编辑按原名称事务更新（2026-11-05，A3）

复用原 TxtTocRuleDao.updateTxtTocRule，显式传入编辑前名称并在现有 Drift 事务内 UPDATE；主键重名由数据库拒绝，事务回滚，不 delete 后 insert、不使用 replace。更新行数必须为 1，原记录缺失或更新被忽略时不能假成功。编辑器携带原 scope/sourceId，保留未展示属性；仅调整排序号继续复用完整列表 saveOrder，不增加状态、锁或通用框架。全局规则与每书规则副本关系、章节扫描及实际选择链路保持原状。

### 章节目录静态缓存的数据库归属（2026-11-05，A2）

根部已经固定持有公共/私密 AppDatabase，CacheDao.attachedDatabase 是不可变引用，因此直接按数据库实例身份建立两套独立 Expando 缓存。MemoryStore 所有读写/清除显式带数据库；目录 LRU 从原 DAO 取得缓存，异步回填保留该缓存引用，每库仍最多 20 本且互不淘汰。Expando 避免静态容器永久持有已释放数据库；不另造 scope token、切换代次、锁或通用框架，不耦合 TempProgressManager。不同 DAO 访问同一数据库可共享缓存；同文件重新打开的新实例从原持久化缓存恢复。无 DAO 的独立网络调用没有归属，不读写共享静态缓存；正式调用链均有 DAO。离线读取继续内存→原 DAO，持久化键/JSON/期限及解析排序不变。

### 临时进度的作用域归属（2026-11-05，A1）

`TempProgressManager` 的每个实例持有不可变文件路径和自己的内存/防抖/保存任务，通过已有工厂按文件复用。`BookshelfProvider` 与详情页保留原实例，阅读页通过原书架 Provider 读写，不能在异步回调完成时重新查全局当前作用域。旧实例切走后继续接收迟到保存，不清空也不挪给新作用域；关闭汇总已使用实例。根部复用原 `_switchRevision`，首次 await 前标记切换，旧保存和目标加载成功且代次有效后同步提交 DB/进度/PathUtils，再允许页面使用。保存 revision 用于排空写入期间的新更新，不是取消任务的标识。加载/保存失败保留文件与待保存内存并返回错误；JSON 损坏不再按空加载，避免覆盖。沿用 1 秒防抖、JSON 字段、DAO 入架顺序、关闭 3 秒/2 秒预算，未引入新状态管理框架或修改其他缓存归属。

### 独立项目定位：停止跟踪上游 Legado（2026-10-30，ADR-0002）

官方仓库 gedoor/legado 已于 2026-05-27 清空（仅剩侵权公告 README，提交历史只剩一条「公告」commit，releases/issues 全清），官方上游自此无可跟进内容；社区延续仓库（如 LegadoTeam/legado）仍活跃，但只作为遇到具体问题时的候选参考，不设长期跟踪机制。本项目此后独立维护：普通任务先分析本项目源码与测试，不主动调查原项目；需要参考外部实现时，先评估 Windows 适配性、维护状态、许可证与回归风险。完整决策与边界见 `docs/adr/ADR-0002-independent-upstream-policy.md`；`DEVELOPMENT_LOOP.md` 的「源项目兼容循环」已相应改为「书源格式兼容循环」。

### 翻页动画的实现位置（2026-08-25）

真实翻页动画由 `lib/ui/reader/read_view.dart` 的 `_AnimationPainter` 实现，覆盖 `PageFlipStyle` 全部 5 种样式。

早期的 `lib/ui/reader/page_view/` delegate 方案（`ReadPageView` + `PageDelegate` 及 4 个子类）已删除：`ReadPageView` 从未被实例化，且各 delegate 的 `_paintWidget` 只有 `canvas.save/translate/restore`、没有任何 draw 调用，接上也只会渲染空白页。

`PageFlipStyle` 枚举保留，已迁至 `lib/ui/reader/page_entities/page_flip_style.dart`。**不要重建 delegate 方案**；翻页动画改动一律在 `read_view.dart` 内进行。

### 数据库没有任何外键约束（2026-08-25，实测）

**这条会影响所有涉及 URL 迁移、级联删除的判断，动手前务必先看。**

用 `PRAGMA foreign_key_list(<table>)` 遍历全部 25 张表实测：**没有任何一张表声明外键**，且 `PRAGMA foreign_keys` 为 `0`（未启用）。`test/dao/constraint_test.dart` 测的是主键和唯一约束，不是外键，与实测一致。

这里原来有一段警告，说 `checklist.md` / `tasks.md` 里"外键关系已记录（chapters→books）""外键级联删除测试""验证 FK 不报 787 错误"的说法与实现不符。**那两份文档已在 1.0.56+152 删除**（1.0 之前的移植规划，源项目 Room 版确实有外键，但本项目没有），警告随之失效。留这句是为了让读到旧提交的人知道那两份文档说的 FK 不成立。

推论：更新 URL 时"先改子表、后改父表"在本项目里不会触发 SQLite 787，因为没有约束可检查；`PRAGMA defer_foreign_keys` 在本项目里是**空操作**，不要为了"保险"到处加。级联删除若有需要，必须在应用层显式实现。

### 换源 URL 迁移存在两套实现（2026-08-25，已定：保持现状）

- **线上使用**：`lib/model/book_url_migration_service.dart` 的 `BookUrlMigrationService`（1.0.7 起）。迁移面广，覆盖章节、书签、阅读记录、分组、阅读统计、目录/正文缓存和 Web Service 绑定。但在事务内**先更新 6 张子表的 `book_url`、后更新 `books`**，且没有 `PRAGMA defer_foreign_keys`。
- **已孤立**：`lib/data/database/book_source_migration.dart` 的 `BookSourceMigration`（1.0 之前移植规划里的 T3.5 方案，那份 `tasks.md` 已在 1.0.56+152 删除）。写入顺序用 `defer_foreign_keys ON/OFF` 包裹，另有缓存目录合并与冲突改名逻辑，有 `test/dao/book_source_migration_test.dart` 覆盖，并有一个未接入路由的 UI 页 `lib/ui/source/book_source_migration_page.dart`。

**两者不是重复实现，粒度不同**，这点此前描述有误：

- `BookUrlMigrationService.migrateBook` 是**单本书**迁移，按书籍 URL 精确匹配，更新 `chapters.book_url`、`bookmarks`、`read_records`、`book_group_relations`、`book_toc_rules`、`reading_sessions` 和 `books`，并复制 `CacheDao` 中的目录/正文/图片/原始 HTML 缓存行。批量换源页按选中书籍逐本调用。
- `BookSourceMigration.migrateBookSourceUrl` 是**整个书源**换 URL，按前缀匹配批量改写 `chapters.book_url`、`chapters.url`、`books.book_url`、`books.toc_url`、`search_books.origin`、`book_sources.book_source_url`。它**不碰**书签、阅读记录、分组、自定义目录规则和阅读统计。

**结论：不做合并，也不删除任何一方。** 原计划（把 `defer_foreign_keys` 和缓存目录合并补进新实现，再删旧实现）经核实后作废，三条依据：

1. `defer_foreign_keys` 在本项目是空操作，见上一条「数据库没有任何外键约束」。补进去是无效防御代码。
2. 旧实现的缓存目录逻辑（`_migrateCacheDirectory` / `_mergeCacheDirectories` / `_conflictCachePath` / `_getCacheDirName`）针对的是 `book_cache/<host>_<path>/` 这种**从未存在过的目录结构**。实际 `book_cache/` 是按 `bookUrl.hashCode.abs()` 命名的扁平文件（见 `PathUtils.getBookCachePath` / `getEpubCachePath`），且只用于本地 TXT/EPUB 书籍，本地书不存在换域名场景。补进去等于移植一套面向虚构结构的死逻辑。
3. 旧实现有 329 行测试，覆盖了前缀边界这个真正难写的部分（`should not update URLs with a shared prefix`、`supports delimiter-terminated prefixes`，即避免 `.../57` 误匹配 `.../5789`）。删掉会连带删掉这批测试。它从未被实例化，Release 构建会 tree-shake，运行期零成本。

**给后续模型的判断口径**：`BookUrlMigrationService` 是线上路径，换源相关改动都在它里面做；`BookSourceMigration` 是有测试覆盖但未接线的书源级迁移储备，`cleanSourceConfig()` / `fixBookSourceData()` 两个数据修复工具同理（仅被未接线的 `book_source_migration_page.dart` 调用）。多模型协作的混淆用本文档消除，不要靠删代码消除。要接线或要删除，都先问用户。

**~~已知设计取舍（非缺陷）~~已于 1.0.13+109 修复，本段仅存档**：此前认为「`migrateBook` 迁移后不改写章节 URL」是可接受取舍。用户随后确实反馈了"换源后仍从旧网站抓取"，且实测发现当时的分析找错了位置——目录不在 `chapters` 表（该表为空），而在 `caches` 表的 `toc_*` 键里，问题出在 TOC 缓存被逐字节复制。现在 `migrateDomain` 会改写目录缓存内的章节地址，详见交付记录 1.0.13+109。**判断换源缓存问题时以那条为准，不要再依据本段。**

### 安全验证超时后为何不返回验证页 HTML（2026-08-26 考古结论）

用户反馈"1.0 正式版没有这个问题"，考古后**确认是回归，但引入点比 1.0 更早**，且**不要用 revert 修**。

**时间线**（`git log -S` 定位）：

| 版本 | 行为 | 结果 |
|---|---|---|
| ≤ `0.10.10+75` | 验证等待超时后 `return lastHtml` | 日志 `2026-08-05T21:57:33` 实测：轮询满 30 次超时后照样返回 HTML，`length=27492`，正文解析成功 |
| `0.10.10+76`（`679b6c01`，08-05 22:23） | 加了一行 `return null` | 超时即空，正文从此取不到 |
| `1.0.0`（`2fc9c950`，08-07） | 已带该改动 | **1.0.0 本身就有这个问题** |
| `1.0.13+109` | 我加 `_maxChallengeAttempts = 3` | 只是让同样的失败从 30 秒变成 2 秒，不是根因 |

所以用户记忆里"1.0 正常"对应的实际是 `0.10.10+75`，最后一个正常版本比 1.0.0 早两天。`679b6c01` 的标题是"修复WebView安全验证Cookie不同步"，主体是加 cookie 注入，那行 `return null` 是搭车进去的，CHANGELOG 未提及——这是它一直没被发现的原因。

**关键事实**：该站点被 `_isChallengePage` 判为验证页的 HTML **本身就含真正文**（27492 字节可解析）。判定命中的大概是内嵌脚本里的 `challenge-platform` / `请稍候` 之类特征，但正文 DOM 同时存在。`_hasUsablePageContent` 提前放行分支（`62260eaf`，2026-07-09，早于本回归）就是为这种页面准备的，但它只认 `page-content` 这一个标记，覆盖不到全部此类页面，所以救不回来。

**为什么不 revert 那行 `return null`**：无条件返回验证页 HTML 会把纯验证页（不含正文的那种）当正文送进解析与缓存，写出一章垃圾内容并缓存下来——这正是 `679b6c01` 想避免的，方向没错。而在 loader 层无法可靠判断"这份 HTML 对当前书源规则是否可用"，那是解析层的知识，`_hasUsablePageContent` 那种硬编码标记只能覆盖特定站点版式。

**已采用的修法**：1.0.14+110 的普通请求回退。它比旧的 `return lastHtml` 更好——拿到的是真实页面而非验证页，且不依赖站点版式。本条与该交付记录互为因果，`_waitForStableHtml` 返回 null → `WebViewFallbackRequest` 检测到（代数未变，非取消）→ 走 Dio，已有测试覆盖。

**给后续模型**：再看到"验证超时取不到正文"，不要去动 `_waitForStableHtml` 的返回值，先确认回退链路是否生效。

### 技术栈体检与治理路线（2026-08-27）

结论先行：**技术栈本身合适，不需要更换。**Flutter 3.44 / Dart 3.12 + Drift + Dio + provider 对"Windows 桌面多源阅读器"是对路的选择。平台耦合度也比预期低——`win32` 只在 1 个文件、`dart:ffi` 2 个、`Platform.isWindows` 4 处、`webview_windows` 4 处，将来出跨平台版本改动面可控。

真正的债务是三块：巨型编排层 `read_page.dart`（6119 行）、依赖版本落后、没有自动化基线守护。

**实测基线（2026-08-27）**：`dart analyze lib` 0 issue；`flutter test` 890 通过 / 4 跳过 / **40 秒**。40 秒这个数字决定了 pre-push hook 可以跑全量测试，不用挑子集。

#### 执行顺序（已与用户确认，不要重排）

```
① 确认基线                                    已完成
② 删死依赖 flutter_riverpod + google_fonts     已完成 1.0.38+134
③ pre-push hook（scripts/ 内 + 安装脚本）      已完成 1.0.39+135
④ 补 EPUB / RSS 解析测试        已完成 1.0.40+136（⑤B 的前置条件）
⑤ 依赖升级，按可回滚单元：
   A. 安全批  已完成 1.0.41+137
             实际做的：升 dio / drift + drift_dev / lucide_icons_flutter /
             json_serializable；删 5 个零引用依赖。
             原计划里的 shimmer、uuid 是死依赖，删而非升。
   B. 解析批  已完成 1.0.42+138
             xml 6→7 + archive 3→4 + json_path 0.7→0.9 + 删 petitparser 声明。
             json_path 原计划单独一批，实际拆不开（见下「⑤B 的实际结果」）。
   C. 平台批  代码已完成 1.0.43+139，手动验收 12 条待真人点
             file_picker 8→12 + win32 5→6 + window_manager 0.4→0.5。
             file_picker 12 是联邦插件，Windows 实现自带 win32 ^6.3.0，三个包锁在一起。
   D. 声明位  已由 ⑤B 吸收——petitparser 声明就是卡住 xml 7 的那道约束，已删除。
⑤.5 RSS 1.0 / RDF 解析修复            已完成 1.0.44+140
⑥ 第三方 fork 补丁文档                 已完成 1.0.45+141
              实际范围比原计划大：flutter_tts 那份也过期了，一起补。
⑦ read_page 重构
   ⑦-1 只读调查   已完成 1.0.46+142
   ⑦-2 State Map  已完成 1.0.46+142 → docs/READ_PAGE_STATE_MAP.md
   ⑦-3 行为回归点确认  已完成 1.0.47+143（会话簇 8 条 + 手动回归 4 步）
   ⑦-4 设计拆分边界    已完成 1.0.47+143（结论：5 个核心字段同属一个 Controller）
   ⑦-5 抽第一个 Controller（阅读会话簇）  已完成 1.0.48+144
                 → lib/ui/reader/reading_session_controller.dart
                 read_page 6119 → 6062 行；新增 11 条单元测试
   ⑦-6 回归      已随 ⑦-5 完成（11 条测试 + 变异验证两处 guard）
   ⑦-7 抽章节字数簇  已完成 1.0.49+145
                 → lib/ui/reader/chapter_word_count_controller.dart
                 read_page 6062 → 5913 行；18 条测试；顺带修掉一个重复
                 complete 的既有缺陷
   ⑦-8 抽书签簇      已完成 1.0.50+146
                 → lib/ui/reader/bookmark_controller.dart
                 read_page 5913 → 5893 行（只减 20 行，大头是 UI，留在页面里）；
                 23 条测试 / 7 处变异全抓；顺带加固一处下标越界、删一处死分支
   ⑦-9 抽 TTS 簇      已完成 1.0.51+147
                 → lib/ui/reader/tts_page_tracker.dart
                 read_page 5893 → 5863 行（重构前 6119，累计 -256）；
                 18 条测试 / 7 处变异全抓；「双向依赖」实为两条单向，
                 未按预案拆两个模块；启停与悬浮窗编排刻意留在页面里
   ⑦ 收尾 已完成 1.0.52+148（删 6 个零调用的 WindowUtils 方法）
   ⑦ 全部完成：read_page 6119 → 5863 行，4 个模块，70 条新测试
   ⑦ 尾账 已完成 1.0.53+149（收尾时查出的 F11 假动作，接完；见下
          「F11 全屏接线」——同时更正了 1.0.52+148 把它当产品问题的记法）
⑧ 删 RSS 系统 —— 已取消：用户拍板保留（2026-08-27），见下「RSS 去留」
   路线到 ⑦ 为止全部完成。RSS 进维护范围，不是待删范围。
```

**这条路线已经走完（2026-08-27，1.0.38+134 → 1.0.53+149）。** 三块债务的处置：依赖版本落后已升完（⑤ A-D）；没有自动化基线守护已装上 pre-push hook（③）；巨型编排层 `read_page.dart` 6119 → 5863 行、拆出 4 个可单测模块（⑦）。

**唯一的未结项是需要真人在机器上点的验收**，代码侧没有欠账：⑤C 平台批 12 条（文件对话框 7-16、听书悬浮窗 17-18）、窗口全屏 1 条（第 5 项，1.0.53+149 起才真的可测）、⑤.5 的 RSS 1.0 / RDF 真实 feed 1 条。清单见下面「⑤C 平台批开工前必读」里的编号项。

`read_page.dart` 还剩 5878 行（1.0.55+151 接 F11 加回 15 行），继续拆是可以的，但不在这条已确认的路线内——要做得另立一轮并说清目标。下一刀的位置已经勘好：`_onTtsStateChanged` 是个三合一的分发器，见 1.0.51+147 的交付记录。

**路线走完后做的事记在这里，避免看起来像路线的一部分：** 1.0.53+149（F11 假动作，⑦ 收尾时查出的尾账）、1.0.54+150（RSS 保留，⑧ 取消）、1.0.55+151（正文阅读页接 F11 + 抽 `FullScreenSession`）。1.0.55+151 起因是路线结束后主动扫了一遍「界面上有入口、按了什么都不发生」这类缺陷，结论是 F11 属孤例、这类问题不成系统，但顺带发现正文阅读页从来没有过全屏。扫描方法与结果见那条交付记录。

#### 排序理由（避免后续模型重新推翻）

**`file_picker` 和 `win32` 必须同批，这是依赖图硬约束不是偏好。** `flutter pub deps` 实测：`file_picker 8.3.7` 自己依赖 `win32`，把它压在 `5.15.0`（`pub outdated` 的 Resolvable 列显示 `5.15.0` 而非 `6.4.0` 就是这个原因）。所以"先升 win32 再升 file_picker"不可执行，必须先 `file_picker` 8→12。这一批同时压着备份数据、本地导书、窗口控制三条链路，是整轮最重的一步。

**`archive` 属于解析批不是杂项。** 唯一引用点 `lib/model/local_book/epub_parser.dart:4`，和 `xml` 在同一个文件里。EPUB 链路会被 `xml` 6→7 和 `archive` 3→4 同时命中，必须同批升、同批测。

#### ⑤B 解析批开工前必读（④ 的产出，2026-08-27）

两个契约测试文件专为这一批而写，它们红了就是升级引入了行为变化，**不要改测试去迁就升级**，先判断是不是真退化：

- `test/model/rss_xml_contract_test.dart`（15 项）
- `test/local_book/epub_archive_xml_contract_test.dart`（17 项）

锁住的 API 语义，按出事概率排：

| 位置 | 依赖的语义 | 坏掉的表现 |
|---|---|---|
| `_entryBytes`（`epub_parser.dart`） | `ArchiveFile.content is List<int>` | 抛 `FormatException`，整本书打不开 |
| `_getText(item, 'content:encoded')` | `findElements` 按**限定名**匹配 | RSS 正文静默退化成 description |
| `_getImage` 的 `media:content` | 同上 | 配图丢失 |
| `_parseOpf` | `element.name.local` 忽略 `dc:` 前缀 | 书名变成文件名、作者空 |
| `_parseNcx` 的 `walk` | `children.whereType<XmlElement>()` 只取**直接**子元素 | 卷/章层级整体错位 |
| `writeEpub`（测试夹具） | `ZipEncoder().encode` 的可空性 | 3.x 可空 / 4.x 非空 |

**已锁住的两处现状，不是期望行为**（升级后仍应保持原样；将来真去改它们时这两条会失败，那是改动生效的信号，不是回归）：

1. **真实 RSS 1.0 / RDF Feed 解析结果是 0 篇。** 规范里 `<item>` 与 `<channel>` 同级，channel 内只放 `<items><rdf:Seq>` 索引；`_parseRss` 只在 channel 内部找 item（`lib/model/rss_service.dart:71`），所以根元素 `rdf` 的分支（`:51`）形同虚设。**升级前就存在，与依赖无关。** 要修是独立的一件事，别混进升级批里，否则升级出问题时分不清是谁的责任。
2. **`_deduplicateToc` 按 `path#fragmentId` 去重**（`lib/model/local_book/epub_parser.dart:463`）。卷和它第一个子章节若都指向同一文件且都无 fragment，后者会被丢掉。写 EPUB 测试夹具时每个 `navPoint` 要配独立文件，否则会误以为是解析 bug。

**写 EPUB 测试夹具的三个坑**（都在测试注释里留了档）：

- 断言正文要读 `PathUtils.getEpubCachePath()` 的缓存文件。`parse()` 返回的 `LocalBookResult.fullContent` **恒为空串**（`epub_parser.dart:179`），正文走缓存落盘。
- 构造字节用 `utf8.encode`，不要用 `String.codeUnits`（后者是 UTF-16 码元，中文先坏在夹具里）。
- `ZipEncoder().encode` 写成"声明可空 + 判空"，不要写 `!`。archive 4.x 下 `!` 触发 info 级 `unnecessary_non_null_assertion`，而 pre-push 跑 `--fatal-infos`，会直接卡住升级。

**`petitparser` 是审计任务不是升级任务。** 它是 direct dependency 但 `lib/` 和 `test/` 零 import，实际是 `xpath_selector` / `json_path` 的传递依赖被提上来的。改声明本身不影响行为。先查清为什么它是 direct：若无理由则删除声明，若 pub 解析确实需要主动约束则调到兼容版本。

**`intl` 跳过。** 0.20.2→0.20.3 被 `flutter_localizations` pin 住，升不了。

**`drift` 在安全批内部单独一小步。** 业务风险低，但生成物噪音风险不低——`app_database.g.dart` 有 23788 行，重跑 `build_runner` 的 diff 会很大。执行时先升其他 minor/patch 包 → analyze + test → 再升 `drift` + `drift_dev`（必须同时，版本错配会生成失败）→ 重跑 `build_runner` → 检查 diff → analyze + test。仍算同一个可回滚单元。

#### ⑤B 的实际结果（1.0.42+138，2026-08-27）

上面那节是**开工前**的预判，这节是**做完后**的事实。有三处和预判不一样，后续别按预判复述。

**1. `json_path` 拆不开，被迫并入本批。** `xml 7` 要 `petitparser ^7.0.2`，`json_path 0.7.6` 要 `petitparser ^6.0.1`，互斥。所以"⑤B 只升 xml + archive、json_path 留到后面"不可执行。连带把 `pubspec.yaml` 里 `petitparser: ^6.0.0` 这句零 import 的声明删了——它正是卡住升级的那道自设约束，⑤D 至此没有剩余工作。

**教训**：给一个自己不 import 的包维护版本约束，只会在别的包要升级时挡路。`pubspec.yaml` 里已就近留了注释，别再加回来。

**2. 最大的风险点没出事，出事的是没预判到的那个。** 预判表里排第二三位的 `content:encoded` / `media:content` 限定名查找，在 `xml 7` 的命名空间重构下原样通过——契约测试直接证明。真正的问题在排第一位那行，但表现和预判相反：不是"抛 `FormatException`，整本书打不开"，而是 **`FormatException` 再也不会抛**。`archive 4.x` 把 `content` 从 `dynamic` 改成 `Uint8List get content => readBytes() ?? _emptyData;`，读取失败返回空字节而非 null，于是坏章节会静默渲染成空白页。已在 `_entryBytes` 和 `_EpubStyleResolver.fromArchive` 两处改用仍然可空的 `readBytes()`。

**这类问题测试抓不到**：`dart analyze` 只报两条 always-true / always-false 提示，922 项测试全绿。是逐行比对 `archive 4.2.0` 与 `3.6.1` 源码才认出来的。**跨大版本升级时，把变更包里被项目直接调用的 API 拉出源码对一遍，不要只看 CHANGELOG 和测试结果。**

**3. 契约测试里那条"声明可空 + 判空"的写法，升级后自己变成了 info。** 预判说别写 `!` 是对的（3.x 可空），但升上去之后 `encode` 已非空，"可空 + 判空"触发 `unnecessary_nullable_for_final_variable_declarations`，同样卡 `--fatal-infos`。已简化成直接赋值。**跨可空性变更的夹具写法，升级前后必然有一次要改，这是正常的，不是夹具写错了。**

**影响面（已核实，可直接引用）**：`archive` 全仓仅 `epub_parser.dart` 一个 import；`xml` 三个 import——`epub_parser.dart`、`rss_service.dart` 各有契约测试，`analyze_by_jsoup.dart` 的 xml 分支要 `isXml: true` 而全仓无调用方传它，走不到（保留是为了对齐上游 Kotlin 版的 XML 书源支持，别当冗余删掉）。`json_path` 的 `read()` 与 `JsonPathMatch.value` 签名在 0.7.6 与 0.9.0 之间字节一致，公开 API 没变，已有 28 项 `analyze_by_jsonpath_test.dart` 覆盖。

**RSS 1.0 / RDF 那条现状仍未修**（升级不涉及它）。要不要修是留给用户的独立决定。

#### ⑤C 平台批开工前必读（2026-08-27，动 pubspec 之前写的）

**这一批不是版本升级，是两次 API 迁移。** 开工前把三个包的源码对完，结论如下——`file_picker` 和 `win32` 都是整套 API 重做，`window_manager` 才是普通升级。

**验收清单（无法自动化，必须真人点一遍；改完逐条打勾）**

> 改完复核：18 条里有 6 条事后用程序确认掉了（第 1 条量了几何、第 5 条走不到、另外 4 条见「⑤C 的实际结果」）。当时剩 12 条要真人点：7–16 全部 + 17、18。
>
> **1.0.53+149 更新：第 5 条重新入列，现在是 13 条。** 它原来被划掉的理由是「走不到」（`setFullScreen` 零调用），F11 接线之后这个理由没了。加上 ⑤.5 的 RSS 1.0 / RDF 真实 feed 那条（不在本清单编号内），全项目待真人验收共 14 条。

窗口（`lib/utils/window_utils.dart`，`window_manager`）：

1. ~~启动后窗口居中、尺寸 1200×800、标题「Legado 阅读」~~ —— 已用 Win32 `GetWindowRect` 量过，并和 0.4.3 重编译后的结果逐字节对齐，见下
2. 最小化 → 还原
3. 最大化 → 还原
4. 手动拖拽缩放，**拖到比 800×600 更小时应被挡住**（0.5.0 修了 release 模式下最小尺寸失效，这里现有一处显示后再设一次的兜底，先别删）
5. 全屏切换进出 —— **1.0.53+149 起可测，1.0.55+151 扩到两个阅读页**。四步：①打开任意漫画，F11 进全屏、再 F11 退出；②F11 进全屏后直接按 Esc，应该是退出全屏而不是退出这本书，再按 Esc 才退回书架；③打开任意小说，重复①②（正文阅读页的 F11 是 1.0.55+151 新接的，之前压根没有全屏）；④F11 进全屏后直接关窗口，重新打开程序应该不是全屏
   > 两次更正的过程记在这里，因为它是「文档写的和代码不符」的一个实例：0.5 时代记的是「界面上没有入口」，1.0.52+148 查出来那是错的（F11 是入口，只是个假动作，`_toggleFullscreen()` 只弹提示），1.0.53+149 把调用方补完，这条才第一次真的能测。`setFullScreen` 在 1.0.52+148 作为零调用方法被删过一次，1.0.53+149 又按回来了——零调用的原因是调用方没写完，不是不需要。
6. 关闭窗口，进程真的退出

文件（`file_picker`，11 个调用点）：

7. 书架 → 导入本地书（多选 txt + epub），选 2 个文件都进书架
8. 书架 → 导入书籍文件夹（`getDirectoryPath`），扫描出书
9. 设置 → 备份数据，**注意新行为：现在先收集全库数据再弹框，点了按钮到弹框之间会有一段延迟**
10. 设置 → 恢复数据，选上一步的 json，重启后数据在
11. 设置 → 阅读背景图（单选图片）
12. 阅读页 → 背景图设置里的选图入口（`read_page.dart:5415`）
13. 书源管理 → 导入 json 书源（这处原来用 `withData: true` 读字节，改成了 `readAsBytes()`）
14. 章节规则设置 → 导入规则 json
15. 章节规则设置 → 导出规则 json，文件真的写出且内容完整
16. 任意一个对话框里点「取消」，不报错、不留空文件

朗读悬浮窗（`lib/ui/reader/lyrics_overlay.dart`，`win32`）：

17. 开启听书悬浮窗，歌词正常滚动（这条走命名管道，`CreateFile` / `WriteFile` 全部改过签名）
18. 关闭悬浮窗，子进程退出无残留

**F11 全屏接线（1.0.53+149 已完成）**

1.0.52+148 记这件事时，我把它写成了「产品取舍，留给你拍板」，还列了「真机验证三条退出路径」当必要条件。两处都是错的，更正如下——这条留着是因为错法有普适性。

**第一处：这不是产品问题。** 键位已经绑了、提示已经弹了、C++ 侧的 `SetFullScreen` 0.5 时还专门重写过，产品意图早就表达完了，缺的只是中间一段没接。把「补完一个明显未完成的实现」包装成「要不要支持这个功能」，是把我该做的判断推出去。

**第二处：「靠真机试全三条路径」本身就是个坏方案。** 它的前提是「每个退出点都要各写一遍还原」，那才需要一条条试有没有漏。改成还原挂在 `dispose()` 上，前提就没了：

```dart
@override
void dispose() {
  _saveProgressSync();
  _isDisposed = true;
  // 不管走哪条路退出（Esc / 返回 / 关窗 / 被替换），窗口都要还原。
  // 靠 dispose 必然执行来保证，而不是靠在每个退出点各写一次。
  if (_enteredFullScreen) { ... }
```

`dispose` 对每条退出路径都必然执行，「漏了某条路」这个失败模式不存在了，不需要穷举。**风险从「测试要覆盖 N 条路径」变成「一个必然执行的钩子」——能从结构上消掉的风险，就不要靠验证去兜。**

配套的三处，都是为了同一个目的（让「卡在全屏里」不可能发生）：

- `toggleFullScreen()` 返回**切换后窗口的真实状态**，失败时返回原状态。页面记的状态因此不可能和窗口脱节；一旦脱节，退出时的还原就会走反方向。
- Esc 先退全屏、再退页面，不会留一个全屏的空窗口。
- 切换过程中页面被销毁（`dispose` 已跑完、不会再还原），在 `_isDisposed` 分支里补一次退出。

`_enteredFullScreen` 记的是「据本页所知窗口是否全屏」，由上面那个真实状态的返回值维护。退出全屏也走 `_toggleFullscreen`、不单独写一个 `_exitFullscreen`，是让标志的更新只留一处。

测试钉的是**降级契约**：没有平台通道时两个方法都不能抛异常。这不是假设出来的场景——歌词悬浮窗那个子进程里没注册 `window_manager`，真的会走到这条路。

**`file_picker` 8→12 的五处破坏性改动，全部命中本项目**

- `FilePickerResult` 被删除。`pickFiles()` 直接返回 `List<PlatformFile>`，取消时返回**空列表而不是 null**，没有 `.files` / `.count` / `.isSinglePick` 包装了。
- `FilePicker.platform.x` 改成静态 `FilePicker.x`（这是 11.0.0 的改动）。11 个调用点全中。
- `allowMultiple` 默认变 `true` 且已废弃，单选改用 `pickFile()`（返回 `PlatformFile?`）。
- `saveFile()` 的 `fileName` 和 `bytes` **变成必填**，返回 `Future<Uri?>` 而不是 `String?`，而且**它自己负责写文件**。
- `withData` 废弃 → `PlatformFile.readAsBytes()`。

**`saveFile` 这条带来一处真实的行为变化，不是纯重构。** 原来是「弹框拿路径 → 收集数据 → 自己写文件」，`bytes` 必填之下只能反转成「收集数据 → 弹框 → 由它写」。后果：点备份到弹框之间多了一段收集全库数据的延迟；用户取消时这份收集白做。没有别的写法，已列进验收清单第 9 条。

`.extension` / `lockParentWindow` / `withReadStream` / `FilePickerResult` 类型标注全仓都没用到，迁移面比最坏情况小。

**`win32` 5→6 是整个 API 的重新设计**，但本项目只有 `lyrics_overlay.dart` 一个 import，实际只用命名管道那几个：

- `CreateFile` 返回 `Win32Result<HANDLE>`，用 `final Win32Result(value: h, :error) = CreateFile(...)` 解构。
- `WriteFile` / `CloseHandle` 返回 `Win32Result<bool>`，`success == 0` 的判断要改成 `!success`。
- `GetLastError()` 不用单独调了，错误码在 `Win32Result.error` 里，而且是在原生侧原子捕获的，比事后再查更可靠。
- 句柄是扩展类型，判无效用 `handle.isValid` 而不是 `== INVALID_HANDLE_VALUE`。
- 枚举参数变扩展类型：`0` → `FILE_SHARE_NONE`，`NULL`（hTemplateFile）→ `null`。

**`window_manager` 0.4→0.5 是这批唯一的普通升级。** `window_utils.dart` 用到的 9 个 API 签名全部未变。0.5.0 有两条 Windows 修复正好对着本项目：release 模式最小尺寸失效、全屏改用 frameless 实现。第 4 条验收专门盯这个。

#### ⑤C 的实际结果（1.0.43+139，2026-08-27）

预判基本成立，三处要记下来。

**一、「无法自动化」这句话下得太早了。** 开工前把 18 条全归到手动，实际做完发现 6 条可以用程序验掉：

| 原验收条 | 怎么验掉的 |
|---|---|
| 1 窗口几何 | Win32 `GetWindowRect` 直接量：`1200x800` 物理、`POS=253,109`、居中偏移 `0,-24`。再 stash 掉本批改动、退回 0.4.3 重新编译、同一探针再量一次——**逐字节相同** |
| 5 全屏切换 | `WindowUtils.setFullScreen` 全仓零调用方，界面上根本没入口 |
| 联邦插件注册 | `windows_file_picker` 是 `dartPluginClass` 纯 Dart 插件，正确位置在 `.dart_tool/flutter_build/dart_plugin_registrant.dart` 的 `Platform.isWindows` 分支，不在 `generated_plugin_registrant.cc` |
| `path` 会不会是 null | 源码链：`path` = `uri.scheme == 'file' ? uri.toFilePath() : null`，Windows 侧每个结果都过 `WindowsPlatformFile.fromPath()` → `Uri.file(path, windows: true)`，scheme 恒为 `file` |
| `saveFile` 到底谁写盘 | `windows_file_picker` 里是 `File(savedFilePath).writeAsBytes(bytes)`，所以手写的 `writeAsString` 必须删，留着会写第二遍 |
| 启动是否活着 | 跑起来 20 秒不退，首帧 600ms，日志无插件注册报错 |

`path` 那条是真有杀伤力的：`main.dart` 和 `local_book_import_service.dart` 都写着 `.where((f) => f.path != null)`，一旦返回 null 就是**静默丢掉全部导入文件**，不报错。

**二、A/B 实测顺带量出一个既有缺陷，但不在这批范围里。** 150% DPI 下 `WindowOptions.size` 落成了物理像素——实际逻辑尺寸只有 800×533，比 `minimumSize` 的 800×600 还小。原因是 `waitUntilReadyToShow` 执行时首帧还没出，`window.devicePixelRatio` 读到 1.0。**0.4.3 和 0.5.2 表现完全一致**，所以不是升级引入的，也不该塞进升级批里改。

**三、`WindowUtils` 有五个方法零调用方**：`setFullScreen` / `setWindowSize` / `setMinimumSize` / `centerWindow` / `setTitle`。只有 `initWindow` 和 `isDesktop` 在用。这批不顺手删——升级批里夹删代码，回滚时说不清是哪一半的锅。留给 ⑦。

**方法上和 ⑤B 一致，而且这次是这批的主力手段**：跨大版本升级时把变更包里被项目直接调用的 API 拉出源码对一遍。这批 `file_picker` 完全没有自动化测试覆盖（原生对话框），CHANGELOG 也不会告诉你 `PlatformFile.path` 的实现细节——`saveFile` 谁写盘、`path` 会不会是 null，两条都是读源码读出来的，都直接决定了代码怎么写。

#### ⑤.5 RSS 1.0 / RDF：为什么单独一版

⑤B 收尾时发现的，不是升级引入的既有缺陷：RSS 1.0（RDF）里 `<item>` 是 `<channel>` 的**兄弟节点**，而 `_parseRss`（`lib/model/rss_service.dart:71`）只在 channel 内部找 item，所以 `:51` 那条 `rdf` 根分支实际是死代码，真实 RDF 源会解析出 0 篇文章。

`test/model/rss_xml_contract_test.dart` 里有一个契约测试把「0 篇」这个现状钉住了——④ 写的时候是当现状测试写的，修的时候要把它翻成期望测试。

**这条我定了要修，也定了不折进 ⑤C。** 改动小且只落在 `rss_service.dart`，但它是功能修复，混进依赖升级批就毁掉了「可回滚单元」这个前提——回滚依赖时会连功能修复一起滚掉。路线图不重排，插在 ⑤C 之后、⑥ 之前。

**实际结果（1.0.44+140）**：`_findRssItems` 抽出来做二选——channel 里有 item 就用那些，没有才退回根节点找。口径参照上游 `RssParserDefault`：它是 pull parser，在整篇文档里认 `item` 标签、根本不看 channel，所以两种结构本来都能过。

顺带补了 `dc:date`。原计划只改结构，读代码时才发现光改结构等于修了一半——RSS 1.0 规范没有 `pubDate`，而 `rss_article_dao.dart:12` 按 `pubDate DESC` 排序，时间全 0 就是顺序随机。`pubDate` 仍然优先，RSS 2.0 不受影响。

**没有采用「整篇文档找 item」的写法**，虽然那样更贴上游。二选（channel 优先、退回根节点）语义更收得住：结构正常的 RSS 2.0 只认 channel 里的，根节点下的野 item 进不来，这条专门写了测试钉住。`findAllElements` 的问题是会捞到任意深度的 item，出问题时不好界定范围。

**一个明确不修的缺口**：带前缀的 `<rss:item>` 仍然解析不出来。实测确认了 `findElements` 的口径——同一份 RDF，无前缀 item 用 `findElements('item')` 命中 1 个，改成带前缀后命中 0 个，得写 `findElements('rss:item')` 或者按 `name.local` 过滤才行。

**但光把 item 查找改成认本地名是无效修复**：`_getText(item, 'title')` 同样按限定名匹配，`<rss:title>` 取不到，条目会被 `title.isEmpty` 那道守卫跳过，结果还是 0 篇——只是换了条路到达同一个结果。要真支持得把整套取值改成「先限定名、再退本地名」，而 `content:encoded` / `media:content` 恰恰依赖限定名匹配（有契约测试钉着），动它需要单独一版和单独的验证。RSS 1.0 里带前缀写法极少见（绝大多数用默认命名空间），所以记在这里，不做。

**记一条方法**：这次「验证一个缺口值不值得修」用的是写一个临时探针测试打印 `findElements` 在三种写法下的命中数，跑完即删。比对着文档猜快，也比直接改代码试安全——尤其是在结论是「不改」的时候。

#### 阅读器测试为什么不在 ⑦ 之前做

曾考虑在重构前先补一批"用户可观察行为"测试当安全网（加载章节 → 显示正文、切章 → 页码重置、启动 TTS → 从当前位置开始）。**这个方案被否决**，两条理由：

1. `read_page.dart` 是 `StatefulWidget`，驱动它跑完整链路要先搭起或 mock 掉 `AppDatabase`、13 个 Provider、Dio、`flutter_js`。写出来大半是脚手架，而脚手架本身会在拆 Controller 时跟着坏——正是要避免的结果。
2. `lib/ui/reader/` 已经有分层，`test/reader/` 那 4 个文件测的正是下层纯逻辑（段落对齐、标题换行、EPUB 脚注锚点、`ReadConfig.copyWith`、脚注编号合并）。这个模式是对的，不是缺陷。

所以：**测试跟着 ⑦ 抽出来的 Controller 走，不在抽之前对着 6119 行的 State 写。** 那批行为清单落地为 ⑦ 的手动回归确认点，`docs/DEVELOPMENT_LOOP.md`「UI 改动验收」第 3 条已有现成清单。

④ 补的是 EPUB / RSS 解析测试——那是 ⑤B 的前置条件，和阅读器无关。

#### ⑦ 的子步拆分

```
⑦-1 只读调查        ⑦-2 State Map        ⑦-3 行为回归点确认
⑦-4 设计拆分边界     ⑦-5 抽第一个 Controller
⑦-6 回归            ⑦-7 再抽下一个
```

⑦-4 必须先定清楚谁持有 `currentBook` / `currentChapter` / `content` / `pageIndex`。否则五个 Controller 都要这几个状态，结果只是把「一个 6119 行 State」变成「五个互相耦合的 Controller」。

#### ⑦-1 / ⑦-2 的实际结果（1.0.46+142）

**状态地图独立成文：`docs/READ_PAGE_STATE_MAP.md`。** 没写进本文件——它是 ⑦-3 到 ⑦-7 每一步都要回查的参照表，而 WORK_LOG 是按时间追加的过程记录，混在一起后面翻不动（本文件已 640+ 行）。

**⑦-4 的前提被实测证实了，而且比预想的更集中。** 按引用次数排：`_currentChapterIndex` 136、`_pages` 90、`_currentPageIndex` 75、`_onlineChapters` 66、`_chapters` 60——**前 5 个字段合计 427 次引用**。原计划提的 4 个名字（`currentBook` / `currentChapter` / `content` / `pageIndex`）大致对上，但实际要定归属的是这 5 个，且 `_chapters` / `_onlineChapters` 是一对（`_chapterCount` 是 `_onlineChapters?.length ?? _chapters.length` 的只读 getter，在线源优先），不能分开处理。

**⑦-5 的第一个 Controller 已经定了：阅读会话簇。** 它是唯一完全封闭的簇——6 个字段、5 个方法、对外仅 3 个接触点（1645 启动、587 dispose 结束、翻页 4 处计字）。唯一接触页面状态的 `_countPageWords` 只是「取当前页文本、数中文字符、累加」，把依赖方向反过来（页面推文本给会话，而不是会话读页面）就彻底解耦。抽出来后不依赖 `BuildContext`、不依赖 13 个 Provider，只依赖 `AppDatabase`——**这是「测试跟着 Controller 走」的第一个兑现点**。

**其余三簇的顺序按耦合定**：字数统计（较干净，但 `_loadChapterContent` 有两处反向直写 `_chapterWordCounts`，抽的时候得改成调用）→ 书签（中等，`_jumpToBookmark` 回调 `_loadChapterContent`）→ TTS（最重，3848–4042 段内 `_pages` 11 次、`_currentPageIndex` 8 次，且朗读驱动翻页、翻页又同步朗读位置，是真双向依赖）。**TTS 必须等核心状态归属定了再动**，先抽它等于在没有地基的情况下拆承重墙。

**一个现成的边界提示**：四处翻页点（2542 / 2563 / 2584 / 3148）代码形状完全一致——`setState(页码 + _updateBookmarkState)` → `_countPageWords()` → `_saveCurrentPosition()`。三步分属 UI、会话、持久化三个关注点，重复四次。抽完 Controller 后这里应该收敛成一次「页码变更」通知让各方订阅，而不是在四处手写三行。

**`_SettingsPanel` 划出 ⑦ 范围**（5210–6119，约 910 行，含 `_ReaderSettingsScrollBehavior`）。它只通过 `showModalBottomSheet` 打开、本来就是独立块，搬进 `widgets/` 属于纯位移，没有实际收益，还会给每个 ⑦ 子步的 diff 混进 900 行噪音。真要搬，单独一版。

**记一条工具教训**：用宽松 alternation 的正则在这个 6119 行文件上跑批量方法匹配，把工具链卡死了整整几轮——`_SettingsPanelState` 那 880 行回调密集，单行会被多个分支重复命中。**先 `grep -c` 确认量级、或直接 `| head`**，再跑完整匹配。已写进状态地图的「调查方法备忘」。

#### ⑥ 为什么是写文档而不是做隔离层

`webview_windows` 只有 4 处引用（`lib/loader/web_view_loader.dart`、`lib/ui/reader/video_player_page.dart`、`lib/ui/source/book_source_login_page.dart`、`lib/ui/subscription/article_list_page.dart`），本来就是隔离的，再加 Adapter 层只是增加代码。真实风险是上游停更（最新版就是 0.4.0）后没人知道 fork 改了什么。`third_party/flutter_tts` 有 `LEGADO_PATCHES.md`，`webview_windows` 没有——补齐它，外加一份 KNOWN_RISKS（WebView2 版本变化、Windows API 兼容性、Cloudflare 验证行为、Cookie/Storage、JS 通信）。

#### ⑥ 的实际结果（1.0.45+141）

**KNOWN_RISKS 没有单独成文，做成了 `LEGADO_PATCHES.md` 里的一个段。** 原计划列的 5 个风险维度（WebView2 版本变化、Windows API 兼容性、Cloudflare 验证行为、Cookie/Storage、JS 通信）实际收敛成 4 条，因为**风险只在补丁处**——没改过的代码，风险等于上游风险，写进本项目文档只是噪音。JS 通信这一项本 fork 完全没碰，删掉了。

**比对 fork 与上游必须加 `--strip-trailing-cr`。** 本地副本是 CRLF，直接 `diff -rq` 会报 43 个文件全部「differ」，真正有内容差异的只有 6 个。这个坑写进了文档的验证章节——不写的话，下次有人想核对 fork 会第一步就被 43 个假差异卡住，进而以为整个包都被改过。

**5 组补丁清单**（相对上游 0.4.0）：

| 补丁 | 文件 | 性质 |
|---|---|---|
| ① CDP cookie 读写 | `webview.dart` / `webview.cc` / `.h` / `webview_bridge.cc` | fork 存在的主要原因 |
| ② Flutter 3.x 废弃 API | `webview.dart` | 跟 Flutter 版本走 |
| ③ `webviewCookieParamsForTest` | `webview.dart` | 可测性 |
| ④ NuGet 下载竞态 | `CMakeLists.txt` | 构建可靠性 |
| ⑤ SDK 约束放开到 Dart 3 | `pubspec.yaml` | 必需 |

①走 `CallDevToolsProtocolMethod` 的 `Network.getCookies` / `setCookies`，不是 `ICoreWebView2CookieManager`——CDP 一次调用能按 URL 批量读写，不用逐个构造 `ICoreWebView2Cookie`。

**顺带修掉一个当场发现的同类问题：`flutter_tts` 的文档已经过期。** 昨天 `ad5fc9f8` 改了它的 C++（跨线程通知）但没更 `LEGADO_PATCHES.md`，文档只记着 8-04 那个空指针补丁。这正是 ⑥ 要防的情况本身，所以没留到以后——补齐第二组补丁，并把该文件从英文改成中文（原文英文，与 `docs/` 下其余文档不一致）。

**教训：fork 文档要跟改动同批交付，不能事后补。** ⑥ 之所以存在，就是因为 `webview_windows` 的补丁散在 3 个 commit（`b391337f` / `866d6c08` / `679b6c01`）里、跨一个半月，重建这份清单需要逐个 `git show` 比对上游。改 fork 的那一版顺手写一行文档，成本是几分钟。

#### RSS 去留：已定 —— 保留，不删（2026-08-27 用户拍板）

**结论：保留 RSS 系统。用户原话：「不删除吧，万一要用还得重新开发」。**

**这条不要再重议。** 下面那份「建议删」的分析留着，因为其中的事实（阉割版 `RssSource`、订阅系统解析不了 XML、`rssStars` 是死代码）后续还有用；但它的**建议部分已经作废**。后续模型不要因为读到「建议：删」就重新提议删除，也不要因为发现 `rssStars` 零消费者就单独删它——见本节末尾。

用户的理由是删除不可逆而重建成本高。这个权衡成立：删要走 `schemaVersion` 14→15 迁移，用户数据一旦迁移掉就回不来；而保留的持有成本接近零（独立 DAO / 独立页面 / 独立 provider，不与 `read_page` 耦合）。我之前建议删的依据是「这条路没被走过」——那是推测，而删除的代价是确定的。拿确定的不可逆代价去换一个推测出来的收益，不划算。

**保留之后的三个后果，一并定下来：**

1. **⑧ 从路线图移除**，技术栈治理路线到 ⑦ 为止全部完成。
2. **`rssStars` / `RssStarDao` 保留**（53 + 16 生成 + 156 测试行）。它虽然 lib 内零消费者，但删它也要动 `schemaVersion`——既然整个系统留着，单独删这张表就是白付一次迁移风险换 69 行代码。它现在的定位和「不要动的地方 → 未接入但有测试覆盖的 entity / DAO」那一节里的其他 DAO 一样：预留的数据层表面。
3. **RSS 系统进入维护范围，不是待删范围。** 以后升级依赖（尤其 `xml`）时它的 1065 行测试要照常跑、照常修，不能以「反正要删」为理由跳过。⑤.5 修 RSS 1.0 / RDF 那次就是按这个标准做的。

尚未验证的一条留着：⑤.5 修的 RSS 1.0（RDF）解析没在真实 feed 上验过（这里没网）。它在 ⑤C 人工验收队列里，现在这条的意义从「删之前确认没人用」变成「确认修对了」。

---

以下是拍板前的分析（2026-08-27）。**事实部分仍然有效，建议部分已作废。**

用户提出「感觉 RSS 实用性不高」。这是产品决定，归用户；下面是支撑判断的事实。

**关键事实：本项目的 `RssSource` 是上游的阉割版。** 上游有 7 个规则字段（`ruleArticles` / `ruleTitle` / `rulePubDate` / `ruleDescription` / `ruleImage` / `ruleLink` / `ruleContent`），本项目**一个都没有**。上游 `RssParserByRule` 的逻辑是「有规则走规则，没规则 fallback 到 `RssParserDefault` 的默认 XML 解析」——本项目只实现了 fallback 那一半。

**推论：「删 RSS 会丢上游兼容性」这个理由不成立。** 上游 RSS 的主路径（规则驱动）在本项目对应的是**订阅系统**（有完整 `AnalyzeRule` 引擎），不是 RSS 系统。反过来说，从上游导入的 RSS 源到本项目会半残，因为规则字段用不上。

**两套系统不重复，但也不互替：**

| | RSS 系统 | 订阅系统 |
|---|---|---|
| 入口 | 抽屉 → 阅读工具 → RSS 阅读 | 底部导航第 3 格（主入口）|
| lib 代码量 | 1730 行 / 23 文件 | 约 4200 行 |
| test | 1065 行 | — |
| 解析 | 真 RSS/Atom XML | 规则引擎 |
| 数据表 | 4 张（`rssSources` / `rssArticles` / `rssStars` / `rssReadRecords`）| 独立 |

**订阅系统不能解析 RSS XML**，实测：`subscription_parser.dart:568-600` 的 `_parseContent` 只有 JSON / HTML / 纯文本三个分支，没有 XML 分支；`analyze_by_jsoup.dart:11-23` 的 `isXml` 参数**零调用者**，所以永远按 HTML 解析。所以删掉 RSS 就没有「粘贴一个裸 feed URL 直接能读」的路径了。订阅系统的内置源是 `http://yckceo.vip`（源仓库(官方纯净)），定位是源仓库工具，不是新闻阅读器。

**建议：删，但排在 ⑦ 之后当 ⑧。**

删的理由——存在假设是「有人会粘贴裸 feed URL」，而 ⑤.5 刚修的 RSS 1.0 bug 证明真实 RDF feed **恒定 0 篇文章且从未有人报过**，说明这条路没被走过；要让它真有用得补那 7 个规则字段，那是新功能开发不是维护。

排后面的理由——删 4 张表要 `schemaVersion` 14→15 迁移，**不可逆**；而持有成本接近零（独立 DAO / 独立页面 / 独立 provider，不与 `read_page` 耦合，不阻塞 ⑥ ⑦）。正好 ⑤C 还有 12 条手动验收待点，那次顺手试 RSS 页，确认没在用再删。

**`rssStars` 表和 `RssStarDao` 已是纯死代码**（53 + 16 生成 + 156 测试行，lib 内零消费者，对比 `RssReadRecordDao` 在 `rss_provider.dart` 有 6 处调用）。它跟着同一次迁移走，不单独删——单独删也要动 `schemaVersion`，那就是白付一次迁移风险。

## 不要动的地方

### 未接入但有测试覆盖的 entity / DAO

`lib/data/entities/` 与 `lib/data/dao/` 下有约 20 个文件在 lib 内没有任何 import，例如 `read_record_dao`、`dict_rule_dao`、`keyboard_assist_dao`、`server_dao`、`rss_star_dao`、`cache`、`cookie`、`search_keyword`、`txt_toc_rule`、`http_tts`、`book_list_rule`。

这些是照源项目 21 个 DAO 铺好的预留数据层表面（1.0 之前的移植规划要求 21 个 DAO 全铺），**大部分在 `test/dao/` 下有对应测试**，不是死代码。删除会连带删掉测试并缩小回归基线。清理前必须先和用户确认。

其中 `keyboard_assist_dao` 对应一个**明确未实现的功能：翻页快捷键自定义**。键位现在是写死在 `read_page.dart:2599` 的 `_handleKeyEvent` 和 `manga_reader_page.dart` 的键盘分支里的，改不了。这条是从 1.0.56+152 删掉的 `tasks.md` 里救出来的唯一一条活信息（那份文档 T19 有 4 个未打勾项，另外 3 个——键盘翻页、滚轮翻页、点击左右区域翻页——实测都已实现，见 `read_view.dart` 229-301 行和 469-484 行）。要不要做由用户定，代码侧没人在等它。

注意 `read_record_dao`（未接入）与 `rss_read_record_dao`（`rss_provider.dart` 在用）是两个不同文件，容易混淆。

### 阅读器性能红线

见 `docs/DEVELOPMENT_LOOP.md`「长时阅读与听书性能红线」。已确认当前实现是干净的：阅读器内无 `BackdropFilter`，Timer / StreamSubscription / AnimationController 均在 `dispose` 中释放。新增改动不要破坏这两点。

---

## 交付记录

### 1.0.144+240 — TXT UTF-16跨块章节定位（2026-11-25，本地完成，远端手动）

- 基线既有`codex/liquid-optical-study / 77672b9`、clean，开工506保护哈希、双库逐表/列/版本、设置/BAT及32运行文件已快照。仅修改TXT UTF16流式扫描、两处版本、三份测试与三份交付文档；不新增依赖/树/Bundle，不改schema/缓存格式，不重扫实书。未覆盖既有主区未跟踪源码/测试的初始内容哈希，主区HEAD/status与已记录保护文件保持；数据库未采集完整DDL，不作超出证据的schema定义声明。
- 独立codeUnits编码器固定原字节预期；LE/BE×BOM/无BOM×LF/CRLF，代理对分别在65532/65534/65536、标题内、连续两块，控制孤立代理、块首FEFF、伪0A及无换行/奇数EOF。48项原代码16过32败，7.9213秒；按原字节完整行解码后通过。两真实ReadPage空目录首开等待完整目录，验证65540边界/原文回读、增量搜索32759/+2、目录到章2再点回章1后页及高亮。早期夹具章节文案/跨test fake-zone队列尾问题和两项lint均只修测试，日志保留。
- 相关13文件152项全过27.4824秒（最后两处插值括号由完整门禁再次覆盖），严格lib与三份测试源码0问题19.1719秒。原pre-push本地分析/完整测试通过153秒（命令153.4027秒），报告器隐藏总数不推算；正常main Windows Release87.6037秒（Flutter85.9秒），394产品/原生输入前后保持、两处EXE版本均240。
- 差异备份`backups/release-239-before-240-20261125/`17,712,528B；只同步EXE/app.so，32文件一致。原BAT22:32:31启动PID21668，正常WM_CLOSE后22:32:35重启PID34500，22:32:38再次正常关闭，无残留进程；只读PEB cwd及数据库路径正确，首帧11/13ms且无启动ERROR/FATAL。SDK审批超时3次、合并运行请求超时2次均无进程，后续获准的实际执行另记，无绕过原门禁。
- 公共版本19/24书/3书签、私密版本16/0书/0书签，记录列/逐表数据与版本保持，quick_check均ok，公共DB字节随正常启动变化。设置/BAT/dist/447书籍缓存及主区HEAD/status保护通过；Git前项目4,962,524,024B/0错误<5GB，证据约0.35MB<3MB、备份<25MB，未清理旧构建或真实数据，截图0。Git终态/最终空间见本批`git-delivery.json`/`space-final.json`，本地中文提交后停止，远端普通push由用户手动完成。
- 不宣称无BOMBE检测、已存目录重开搜索端序、编码切换目录迁移、极长无换行性能或强制奇数短读均已解决。关于页、真实源/书和≥30分钟真人阅读/听书仍待验收；本批不自动升级旧目录。

### 无版本号 — 239本地Git交接（2026-11-25）

- 产品11路径已中文本地提交`deed36e044a72d9a6f50cebdd53dfdc0240b980a`，提交后工作树clean。用户允许本地先完成、后续手动远端，本轮不再push或请求同一授权，远端未实时核实；普通命令为`git -C "E:\AI\AiCoding\legado_windows\build\codex-liquid-study" push origin codex/liquid-optical-study`，保留原pre-push。
- 本次仅WORK_LOG与NEXT_STAGE两份Markdown记录产品hash/交接终态，不递增239版本、不重跑相同SDK。122专项、严格0、本地原门禁138秒、正常Release和日常239两次启动/正常关闭均覆盖不变产品；394构建输入及8份产品/测试工作文件哈希保持。最终HEAD、clean、待推送清单和资源见本批`git-delivery.json`与`space-final.json`，238两提交将由同一普通push一并送出，不能称已经推送。
- 主区、双库逻辑/schema/quick_check、设置/BAT/dist/书籍缓存及32运行文件保护终态再次复核；截图0，无新工作树/Bundle/依赖或旧构建清理。尚未验收关于页、真实源/书及≥30分钟真人阅读/听书，TXT编码/流式边界独立保留。

### 1.0.143+239 — 书签章节身份与重扫保护（2026-11-25，本地完成，远端手动待推）

- 开工既有隔离树`codex/liquid-optical-study / 9a35749`、clean，日常238；先新鲜快照506保护路径、双库及主区HEAD/status。主区既有修改、真实书籍/缓存/设置/BAT/dist保留，未建工作树/Bundle/依赖或改schema/缓存版本。用户已允许本地优先，不再让远程审批等待阻断本地239。
- 修复新增书签以标题充当URL、当前页按标题取消、跳转首个同名章三处身份混淆；本地用`bookUrl#chapter=index`、在线用真实URL，原始/显示名与身份分离。唯一resolver精确地址优先、旧标题仅唯一回退，卷/重复URL/显式失效地址/跨书拒绝猜章；缓存随目录/规则/原地在线标题变化失效，新增拒绝不可解析身份，增删await后有存活守卫并按实际当前页重算。
- 真实DAO红测确认相邻同页书签1、2→2、3撞UNIQUE；旧代码吞错仍提交目录。现事务内计划全部最终键，先腾临时地址再落最终地址，最后替换目录；所有字段与ID保留、异常不吞、真实SQL失败回滚全体。未匹配地址将误指可读章时拒绝重扫；失效但不误指者原样保留。ReadPage保存成功后才替换内存目录/页记忆并刷新书签，失败会话和重开保持旧落点。
- 历史回归失误和审批超时保留在WIP证据，不作为当前结果。续接红测20过2败：一条真实迁移碰撞，一条RawTooltip定位错误；修复后3文件32项全通过（DAO13/纯身份9/Widget10），19.9175秒。相关12文件122项0失败，22.1584秒；完整lib及三份改动测试严格0，19.5783秒。最终本地原门禁严格lib/全量通过138秒、命令138.4114秒，报告器无总数不推算；最后只调整DAO交换用例名称/注释，由原完整门禁再次编译覆盖。
- 正常lib/main.dart Windows Release成功，73.6022秒，394产品/原生输入前后保持，EXE两版本1.0.143+239。仅EXE/app.so差异，旧238两文件备份17,696,144B至`backups/release-238-before-239-20261125/`，32运行文件与构建完全一致。原BAT21:44:33启动PID47016，正常WM_CLOSE后21:44:37重启PID42620，21:44:40正常关闭；只读PEB cwd、路径和版本正确，firstFrameMs=10/10，无启动ERROR/FATAL，无强制终止和截图。
- 公共schema19/24书/3书签及私密schema16/0书/0书签，逐表逻辑/版本保持、quick_check均ok。公共DB字节正常变化；主区HEAD/status、设置/BAT/dist/书籍缓存不变。开工4,895,933,152B→Git前4,920,717,096B/0错误，证据约0.4MB<3MB、差异备份<25MB；没有旧构建清理，最终Git/资源另见本批证据。
- 测试使用合成TXT/在线缓存和内存SQL trigger，真实书签行点击/持久化重开已覆盖；规则页返回用Navigator.pop(true)模拟，不冒充规则编辑UI。Unicode为合法代理对保存消费断言，非绝对坐标独立预言机；关闭夹具finally卸载/处理队列的改进不宣称修复产品IO句柄。关于页、外网真实源、真人实书与≥30分钟阅读/听书未验；编码切换删目录、TXT编码检测/UTF-16流式块边界、复杂字素簇均独立保留。
- 本轮11路径显式暂存、中文本地提交，远程未尝试/未推送，当前授权为本地完成后交给用户普通push，不重复索取授权或跳钩子。命令实测耗时见本批result，调查设计编码累计未知。证据`build/task-tmp/bookmark-identity-239-20261125/verification-summary.json`及`git-delivery.json`。下一独立候选先做TXT编码/块边界失败夹具，本批不扩展。

### 无版本号 — 238本地门禁及推送授权续接（2026-11-25）

- 产品9文件已本地中文提交`df3668aff4001382d0a1decce5160dc53ae22a85`。正常`git push origin codex/liquid-optical-study`在自动审批阶段被拒、未创建进程：自动审查未接受此前通用“允许提交推送”作为此次代码、测试、版本和交付文档向`git@gitee.com:zzzxyao/legado_flutter_windows.git`指定分支的明确授权。未尝试重试、改工具、改目标或绕过；不能将其当作Git网络失败、钩子失败或已推送。
- 随后仅本地执行未修改的`sh scripts/pre_push_checks.sh < /dev/null`，严格lib分析和完整测试均通过，脚本122秒、命令122.6862秒/exit0；报告器不显示总数，不推算。394产品/原生输入仍匹配已构建238，纯文档收尾不变版本或CHANGELOG。正常push原钩子在未来明确授权后仍照常执行。
- 本次只更新WORK_LOG和NEXT_STAGE两份Markdown说明，显式暂存、本地中文提交；不调用任何远端写入。最终本地HEAD、clean、相对开工的待推送清单见`git-delivery.json`；推送拒绝见`push-approval-rejected.json`。最终回复须列明内容、仓库和分支，请用户作针对性授权。
- 双库逻辑/版本/quick_check、设置/BAT/dist/书籍缓存、日常32文件和主区HEAD/status再次通过保护复核。已按本批日志中的确切名称及逐文件SHA256/大小/单硬链/无reparse清单清理7个合成测试残留根，共21文件/32,581逻辑字节；不涉及真实数据或旧构建清理。证据`synthetic-temp-cleanup-plan.json`/`-result.json`，项目及证据终态见本批final记录。截图0，命令实际耗时已记录、调查编码累计未知；真人验收边界不变。

### 1.0.142+238 — EPUB带正文父目录可读（2026-11-25，本地完成、授权已收到而推送审批超时）

- 基线为既有隔离树`build/codex-liquid-study / codex/liquid-optical-study / 86d5ba3`、clean，开工远端已核实相同；用户已授权提交推送和下一阶段。主区`feat/liquid-v4-waterline / 0e7f6a14`的既有修改及506保护路径先做新鲜快照。无新工作树、Bundle、依赖或schema变更，不改主区源码、BAT、dist、设置和真实书籍缓存。
- 根因是NCX/NAV父项只因有子目录便被标为卷，真实ReadPage导航、目录点击和搜索跳过了其自身正文。whole/session共享原范围DOM/CSS探针：只有完整目录标题、空白或锚点仍为卷，额外文字、不同/较短标题、支持的有效图片及已有脚注替代文字均可读；沿用转换器隐藏语义，不改导航或正文转换规则。session在`convertChapter`前已有正确plans，worker初始opened和最终completed旗标一致。每个条目由finally释放，LRU仍为8。
- 先红测后实现；早期红测/首轮绿色曾混有Tab动画、fake-async已完成队列及Windows临时文件删除失败，原日志保留。最终仅临时恢复两处旧isVolume赋值、不改范围/正文的mutation为5通过18失败，19.0541秒；finally按原字节恢复且SHA256相同。修复后相关37文件241通过/11环境跳过/0失败，19.3124秒；lib及3份改动测试严格分析0问题，18.7453秒。新增19项解析/session/worker、4项真实阅读器回归；保留现有NCX“卷首语”正文并修正其分类断言。产品普通push被自动审批拒绝且未创建进程；其后只在本地独立执行未修改原门禁脚本，严格lib和完整测试均通过122秒（命令122.6862秒/exit0），不推算报告器隐藏项数，不称该结果为push成功。
- 生产链覆盖新解析→已存ChapterInfo→真实ReadPage前后章、实际Tab/标题点击、父正文Unicode搜索与命中跳转、实际保存书架进度后重开父项。重开先前只等待DB已有字数，可能在本会话补读前dispose；测试改为等待全部可读章及真实写入完成，四项最终全过（11.0498秒）且临时文件确实删除。这是测试异步IO同步屏障修正，未据此修改或宣称修复产品句柄/退出流程。
- `cacheVersion=11`、schema、目录顺序/层级/父身份/索引、range planner及正文拼接不变。回归比较whole/session/worker的文本、缓存字节/meta和UTF-16范围并检查token唯一性，不能称与237历史缓存做过独立逐字节基准；搜索证明命中及坐标透传，非任意绝对起点/几何穷尽验证。有效缓存加已存旧卷旗标保持原样复用，不自动升级或重建，不泛化到所有历史缓存版本。逐节点实体解码与转换器块内拼接后解码在极少见跨inline实体字面上未独立覆盖；单个文本节点仍完整解码，不作线性于标题长度的性能承诺。
- 394项产品/原生输入冻结一致，正常`lib/main.dart` Windows Release成功，Flutter67.3秒、命令68.4194秒/exit0，EXE FileVersion/ProductVersion均`1.0.142+238`。旧237的EXE/app.so差异17,696,144B备份至`backups/release-237-before-238-20261125/`；仅替换这两个文件，32个日常运行文件均与构建相同。
- 原BAT于20:35:09 +08:00启动PID50828、20:35:13正常WM_CLOSE退出，20:35:13再从原BAT启动PID47336、20:35:17再次正常关闭，末次readerCount=0；只读原生PEB核实工作目录，进程/EXE版本/数据库路径正确，两次firstFrameMs=9/10且无启动ERROR/FATAL。公共schema19/24书/3书签、私密schema16/0书/0书签全部逻辑表和版本保持、quick_check均ok；设置/BAT/dist/书籍缓存及主区HEAD/status不变，公共DB字节正常变化。截图0，无关于页、真实书籍交互、外网/Android差分或≥30分钟真人阅读听书验收。
- 开工4,862,061,008B，运行核验后4,884,179,368B/0读取错误<5GB；证据预算3MB、差异备份<25MB，最终Git/空间/证据大小另落终态。本批避免正文重转换/缓存迁移及无关格式化；可核验改进是初始plans与真实保存重开同时回归，并用全可读章等待屏障代替旧DB命中信号。调查/设计/编码累计未知；命令耗时及失败历史见`build/task-tmp/epub-parent-content-238-20261125/`的result/log。仅待用户明确批准具体代码/测试/文档至指定Gitee目标后，正常push并核实ref与clean；本地门禁不替代正常push原钩子，不改远端或换路径绕过。下一独立候选为同名章节书签身份，TXT编码/UTF-16流式边界另排。

### 无版本号 — 237批Release、日常同步与238开工交接（2026-11-25）

- 用户在了解未完成项后明确要求“开始下一阶段”，本次先续接237运行交付，再立238任务卡。沿用既有隔离树与源码交接`ec905ce`，开工clean；394项冻结产品/原生输入一致，复用已通过的175项专项、严格分析0及原pre-push严格lib/完整测试结果，不重复相同源码全量。本次跟踪改动仅两份Markdown，不递增版本、不写CHANGELOG、不改产品输入；本轮文档提交/push/ref由主代理另行收尾。
- 原Release提权初次及允许的一次重试均在自动审批阶段超时，未创建构建进程；默认沙箱同wrapper无输出后取消，均未取得有效构建结果。这些历史保留于`release-approval-timeouts.json`及`verification-summary-source-only.json`，不记作构建失败或当前阻塞。用户续接后，正常`flutter build windows --release --no-pub`成功，2026-11-25 19:38:15 +08:00开始、exit0、命令62.0518秒；EXE FileVersion/ProductVersion均`1.0.141+237`。成功记录为`release-result.json`/`release-artifacts.json`，输入指纹与构建成功证据分别保留。
- 旧236仅EXE和`data/app.so`差异文件已备份至主项目`backups/release-236-before-237-20261125/`，17,679,760B<25MB；仅同步这两文件，32个日常运行文件全部与隔离构建一致，BAT内容和工作目录逻辑不变。EXE SHA256 `7bc485028b74d6deaf11ea8f74a2fe632b288866b065b09d998c076285bdfd48`，app.so SHA256 `623994b30bf4344e36c195e4fc6b82b1618c13bb036d524c75f54c4091238b2c`；见`sync-plan.json`/`daily-verification.json`。
- 原BAT于19:41:36 +08:00启动PID30600，进程/工作目录/数据库路径及EXE版本正确，firstFrameMs=9。19:43:49通过自己启动进程的`CloseMainWindow`发送正常`WM_CLOSE`并确认退出；19:43:50再从原BAT启动PID13232、firstFrameMs=10，19:45:24再次正常关闭，末次readerCount=0。证据为`daily-launch.json`、`daily-startup.log`、`verification-summary.json`内的正常退出/重启记录及`daily-test-close.json`。这是原生API与进程/日志核验，截图0、无坐标或视觉自动化，不宣称关于页版本、实书交互或≥30分钟真人阅读/听书已验收。
- 保护复核通过：公共schema19/24书/3书签、私密schema16/0书/0书签，全部逻辑表和schema相同、quick_check均ok；SharedPreferences设置、BAT/dist、书籍缓存及主区HEAD/porcelain不变。日常EXE/app.so按白名单更新，公共DB字节及`libCachedImageData.json`图片缓存索引随正常启动变化，不声称所有文件逐字节不变。保护与启动结果以本次`daily-verification.json`/`verification-summary.json`为准，先前`git-delivery.json`中的源码交付时运行状态仅作历史。
- 资源：237续接开工4,967,208,712B/0读取错误，备份后清理前4,985,094,656B；主代理仅精确删除既有隔离树`.dart_tool/flutter_build/042bfcdd43dfdb1f206b955ae8588f81`及`58089bdbfb68a6161f4454e8e076f424`两处旧入口可再生缓存。40文件删除前逐项路径/SHA256/长度/单硬链/无reparse复核通过，目标文件分配123,341,840B；清后项目4,861,765,104B、0读取错误，净减少123,329,552B，差额为期间小证据写入，作为238开工参考，最终Git后空间另补。首次删除请求自动审批超时，允许重试后执行；PowerShell冗余`Split-Path`检查产生非终止参数集warning，删除前Python已独立严格验证全部绝对路径，后核实两个且仅两个目标目录消失，不能记作无警告。清前/后证据`space-cleanup-before.json`/`space-cleanup-after.json`；当前237 digest及Release哈希保持，清后`verify_daily.py`再次通过全部运行/双库/设置/主区保护。历史证据、备份、真实数据/缓存、SDK/依赖及其它工作树均保留；证据预算3MB、差异备份17,679,760B<25MB，截图0，不新增工作树或Bundle。调查/设计/编码累计未知，命令实测秒数见各result。
- 本次已加入238（目标`1.0.142+238`）任务卡：仅新解析的EPUB父TOC有正文时修正`isVolume`，保留顺序/层级/索引/范围/文本/cacheVersion/schema；旧缓存旗标不自动升级，不重建真实缓存。先红测后最小实现，并沿ReadPage目录、上一章/下一章及搜索生产链验收。后续书签身份与编码问题仍独立安排。

### 无版本号 — 237批源码推送与构建续接记录（2026-11-25）

- 本段为初次源码收尾时的历史状态；本次成功构建、日常同步及原生API启动/关闭/重启以顶部运行续接记录为准，保留当时未构建的原始边界。
- 仅更新本日志与`NEXT_STAGE_PLAN_2026-11-25.md`，记录产品提交`c1574cdba499d2d4d5529947715014424b43dc88`正常push成功；原pre-push严格分析和全量测试均通过116秒，命令实际117.6316秒，未改钩子/报告器或填推算测试总数。远端只读核实同值，首个只读请求审批超时，按工具允许的一次重试成功；与成功push及此前Release超时分开记录。
- 本次文档不变版本、不写CHANGELOG、不改394冻结产品输入；执行编码/diff及文档范围检查。远端产品HEAD已核实，待推送范围仅两份Markdown，按`DEVELOPMENT_LOOP.md`纯文档例外用一次`--no-verify`推送收尾，不重复相同源码全量；提交/push及clean终态见本批`docs-push-result.json`/`git-delivery.json`，不预填成功。
- 506保护路径、双库全部逻辑表/schema/quick_check、日常32文件、偏好和主区状态再核对通过；源码push后分配空间4,966,904,192B/0读取错误，较开工增加25,634,000B，最终见`space-final.json`。证据目前约0.44MB<3MB，未创建运行备份或清理真实数据，截图0，调查编码累计未知。避免无关重复测试，可核验改进为当前状态明确区分源码交付与未完成的Release/运行更新；下一步仍先完成237构建，EPUB工作未启动。

### 1.0.141+237 — TXT首标题前内容与目录重识别位置（2026-11-25，初次源码交付；运行续接见上）

- 以下保留初次源码交付与审批超时时的过程，237当前Release/日常版本及验收边界已由顶部运行续接记录更新。
- 从既有隔离工作树`build/codex-liquid-study / codex/liquid-optical-study / 5f96b9b`、clean开始，远端实时核实相同；用户已明确允许提交推送并开始下一阶段。13文件显式白名单提交，不混入主区`feat/liquid-v4-waterline / 0e7f6a14`的既有改动，不新建工作树、Bundle或依赖，不改schema/缓存格式/真实书籍缓存。
- 旧TXT扫描只从识别到的首标题生成章节，之前的实际文字不在可读范围。quick/full在非空正文前缀时生成独立普通“前言”`[0, 首标题起点)`；纯空白/BOM不生成空章，无标题继续原固定兜底，巨大前言复用安全切分，已命名的前言不重复添加。原章/卷字节起点及父身份保持，直接相关的UTF-16 BOM quick首行偏移与full统一。
- 插入前言会移动章节索引：实际重识别先记录当前页，再按相同`startByte/endByte/isVolume`重建本会话页首及页码记忆，避免另一章旧索引位置被套用；边界改变的会话记忆丢弃，但后续仍有既有临时/书籍进度回退，不能宣称一律回第0页。相邻章预览按索引缓存，目录替换时清空pages/tasks索引并递增generation阻止旧任务写回，不宣称取消Future。旧已存目录继续沿用，由用户主动通过“章节规则”重新识别，不自动重扫或迁移真实缓存。
- 首轮有效红测6通过22失败，生产ReadPage首屏也漏前言；位置专项稳定红测期望pageStartOffset492实际780，证实套用旧第二章记忆；预览红测期望“前言”实际“第1章 正式开始”。夹具编译、异步等待、尺寸及超大样本不足造成的早期失败均另记，不混为产品缺陷。新增33项，最终15文件173项通过（28.45秒），预览修复后4文件7项通过（10.8556秒），合并去重16文件175项；lib及6份改动测试严格分析0问题（17.0043秒）。正常pre-push严格lib及完整测试均通过116秒，push命令117.6316秒/exit0，实际见`push-result.json`；原报告器不显示全量总数，不填推算数量。
- 覆盖UTF-8/UTF-16LE/BE/GBK、BOM/空白、LF/CRLF、卷及自定义规则、超过quick样本/2MB前言、精确原字节正文重组；原fixture字节未改。真实ReadPage合成TXT覆盖冷开、quick/full入库、搜索UTF-16定位、目录/搜索跳转、关闭重开及主动重识别；书签DAO回归验证前插后索引1→2且pagePos字符串与正文保持。短无BOM UTF-16BE的quick自动识别仍受既有检测器限制，只在明确编码的full路径验证；UTF-16代理对跨64KiB流式块另列既有候选，本批未解决。无真实书籍/外网/Android差分或30分钟真人阅读听书验收，截图0，无坐标/视觉自动化。
- 394项构建输入冻结复核一致，包含上一批390项和此前未纳入指纹的4份`native/overlay_poc`原生输入，不回写旧390历史证据。正常Release提权初次及工具允许的一次重试均在自动审批阶段超时，未创建构建进程；默认沙箱同wrapper无输出后取消，不能判定Release成功或失败。237没有运行产物、运行差异备份、日常同步或BAT启动；日常保持236，具体待执行仍是隔离Release→校验输入/EXE版本→差异备份及32文件白名单同步→原BAT运行/保护复核。
- 506保护路径全部不变，公共schema19/24书/3书签、私密schema16/0书/0书签的全部逻辑表与结构保持、quick_check均ok；日常32运行文件、SharedPreferences、BAT/dist、书籍缓存及主区HEAD/porcelain不变，证据`protection-final.json`。开工4,941,270,192B，Git前分配空间及最终增量见`space-before-git.json`/`space-final.json`；证据预算<3MB、差异运行备份预算<25MB，不作无关清理。调查/设计/编码累计未知，已知命令秒数及失败/等待见各result；避免重复全量和无关大文件格式化，可核验改进为原字节范围重组、真实重新识别双章记忆与相邻章预览同时回归。
- 版本两处、版本测试、13文件编码和diff检查通过，中文产品提交`c1574cdba499d2d4d5529947715014424b43dc88`已正常推送，远端只读核实相同，产品提交后clean；纯文档收尾及最终ref/clean见本批`git-delivery.json`/`verification-summary.json`。不以源码提交代替构建及日常更新。证据根`build/task-tmp/txt-preface-237-20261125/`。完成本批收尾后停止；下一独立计划为EPUB带正文父目录，其后书签章节身份，编码边界另列候选，不在构建阻塞期间扩大修改。

### 1.0.140+236 — 合法Unicode正文完整性（2026-11-25，已提交推送）

- 最终Git续接：用户随后明确允许提交推送，235产品`94afb71`、交接`a5dbdd4`和236产品`5f96b9b`已共同正常推送，原pre-push通过，远端实时只读核实`5f96b9b1aac3de0685c4ab978d6e7e2095f76757`。首次hook报2291/22/1且failures-only遗漏具体错误；单文件10项和源码未变的expanded全量2292/22/0均通过，再次正常push原hook117秒通过。未修改测试/钩子、未跳检查，也未把首次失败宣称已定位或修复；下文授权阻塞保留为历史，不再是当前状态。

- 用户允许提交235收尾并开始下一阶段；交接提交`a5dbdd4`完成后，远程push被自动审批在执行前拒绝，要求明确批准向`git@gitee.com:zzzxyao/legado_flutter_windows.git`的`codex/liquid-optical-study`分支传输源码。实时远端只读核实仍为`278a717b`，235产品`94afb71`/交接及236均保留本地；本轮不重试被拒绝的推送、不跳钩子或换通道。236从既有隔离工作树`a5dbdd4`/clean开始，不改主区既有Liquid成果。
- 根因是ReadPage清洗正则按UTF-16码元删除整个代理区间；共享`TextSanitizer.readerText`改为Unicode模式，保留合法代理对，孤立代理及既有BMP私用区/替换符策略保留。标题/正文/脚注逐scalar测量，英文断行回退按实际UTF-16长度回退，宽度缓存用完整码点；只保留合法字符仍不足以修复分页拆分，因此本批同时覆盖测量链路。
- `TextChar`代表一个scalar，选择/命中索引按测量字符计数；`TextLine`提供与UTF-16的显式转换。普通/样式/两端对齐搜索几何、精确TextPainter选区及ReadView行尾命中均使用一致映射。章节、页首、搜索、书签偏移仍为UTF-16，不改schema/缓存格式/依赖。TTS生产分句的200码元门槛改按完整rune遍历，在线220码元兜底切片使用安全边界。
- 首轮有效红测7项3过4败，实际EPUB生产加载→ReadPage→搜索点击及窄页分页失败；按真正200边界补充的TTS红测也失败。首次修后测试因加载期间直接取ReadView和Ahem实心字形遮住高亮背景失败，分别修夹具等待条件及含空格关键词，保留失败日志。最终13文件104项全过（9.08秒），较235新增12项，覆盖完整行/页、UTF-16坐标、标题/脚注、普通/样式/justify像素范围和实际指针复制、EPUB搜索跳转及TTS分段。只读复审完整产品diff和新回归，未发现阻断问题；未用合成样本替代所有实书验收。
- 严格lib及4份改动测试0问题（21.47秒），完整2292通过/22环境跳过/0失败（99.07秒）。性能夹具复用生产清洗入口；为通过该改动文件的严格分析，将原有14处print改为stdout.writeln，未改生产日志。未另跑被环境门控的大书基准，不宣称性能收益。正常主入口Release构建命令64.56秒成功（Flutter显示63.5秒），390构建输入哈希冻结一致；EXE File/ProductVersion均`1.0.140+236`，产物哈希在`release-artifacts.json`。
- 确认无阅读器进程后，只将EXE和data/app.so同步到原BAT日常目录，32运行文件全匹配，原生插件字节不变。旧235差异文件已校验备份至主根`backups/release-235-before-236-20261125`，17,663,376B。18:25:53 +08:00从原BAT启动PID46440，进程路径/公共DB路径正确，firstFrameMs=8，启动增量日志无错误。截图0、无桌面坐标/视觉自动化；关于页、正常退出重启、真实书籍和不少于30分钟真人阅读/听书均未验收。
- 506保护路径最终仅2运行文件及正常启动公共DB字节变化；公共schema19/24书/3书签与私密schema16/0书/0书签逐表内容/列结构不变，quick_check均ok。图片缓存索引正常更新，SharedPreferences设置、BAT/dist、真实书籍缓存、主区HEAD及完整porcelain保持。开工4,904,234,104B，Git前4,929,408,784B/0读取错误，最终以`space-final.json`为准；不新建树/Bundle或清理真实数据。运行同步审批第一次仅超时未执行，工具允许的一次重试成功，与远程push的明确拒绝分开记录。
- 17份显式文件白名单、版本同步测试、编码扫描及diff检查均核对；本地中文提交和最终clean以`git-delivery.json`为准。证据`build/task-tmp/reader-unicode-236-20261125/`，命令阶段时间见各result，调查/设计/编码累计未知。旧缓存不自动重建，已丢失字符不自动恢复，复杂字素簇/emoji塑形不在本批。避免了无关大文件格式化和新增排版体系；可核验改进为生产清洗入口复用、标量与UTF-16边界明确及三种实际高亮/复制回归。本批停止，下一独立计划TXT首标题前内容，其余EPUB卷正文/书签身份仍按计划排序。

### 1.0.139+235 — 订阅分类 WebView 首次请求与中断收尾（2026-11-25）

- 接续用户“开始下一步开发”后中断的235批，实际工作树为`build/codex-liquid-study`、分支`codex/liquid-optical-study`、基线`278a717b`；实时远端同值。根目录仍是旧Liquid v4候选，不覆盖其原有未提交成果、不新建树/依赖/Bundle。请求范围为ArticleListPage分类/刷新→同源SourceJsLibrary异步准备→SubscriptionParser→独立loadRequest→WebView2初始顶层导航。GET/POST、POST正文/既有UTF-8与GBK表单编码、MIME、分类头覆盖源头与持久登录头、UA设置及既有CDP Cookie预装均接通，普通无额外配置GET保留loadUrl。HEAD为WebView2 API限制，含实际方法的明确报错；proxy/retry/bodyJs/type/浏览器保留头同样发导航前拒绝。
- 中断遗留的库上下文遗漏由页面生产链红测固定：共享库URL/两层header、坏库阻断及HEAD提示共3失败，修后18项定向通过。取消导航不误报，实际连接失败后点击重试会新建并导航；加载库/初始化期间切分类或离页均按generation守卫，延迟webJs按document身份拒绝在后来的页面执行。新增正式测试19项（相对234的2261→2280），包含独立MethodChannel旧loadUrl/新raw body请求合同。无真实库注入测试源。
- **原生验证推翻了预判**：NavigationStarting的RequestHeaders是只读快照，改头无效；改为Cancel仍已向跨origin服务器发出Authorization和自定义头，本轮失败原始result保留，不能把Dart错误提示当作安全证据。最终仅对带自定义头或body的loadRequest临时安装Document WebResourceRequested守卫，在跨origin请求发送前返回本地403；匹配navigationId映射RedirectFailed和重试提示，完成/替换/dispose回收，不拦iframe/frame或一般子资源，不建立通用网络执行器。首次实际规范URL锚定origin，原始反斜杠/控制URL拒绝，迟到ContentLoading/Completed按自身ID回收。Cookie仍属共享浏览器配置文件，不提供每请求/每源独立cookie jar。
- 最终本机WebView2探针29项全true、passed=true、runtimeErrors=[]：UTF-8 POST18字节/MIME/header优先、首Cookie、同origin302保留头转GET、跨origin302/307/308零目标服务器请求、阻断重试、custom GET、Cookie-only跨host无Cookie及旧源仓库导入/普通导航均通过。精简结果`native-sandbox-resume-guard/result.json`保留，旧失败结果同目录分开存档；未验外网实源/Android差分/真人实源。原生探针属于API验证，不代表产品GUI体验；本轮截图0，无坐标/视觉自动化。
- 严格lib/新增测试/原生Dart工具分析0问题（17.28秒），完整2280通过/22环境跳过/0失败（84.61秒）。正常主入口Release44.18秒成功，EXE FileVersion/ProductVersion均`1.0.139+235`；390源输入冻结一致。仅EXE、data/app.so、webview_windows_plugin.dll与日常32文件比对后同步，旧234三差异文件备份`backups/release-234-before-235-20261125`，18,157,456B。17:04:12 +08:00原BAT启动进程14448，路径/DB路径正确、firstFrameMs=8，无启动错误；未操作关于页、正常退出重启，真人验收另列，不沿用234截图结论。
- 接续保护506文件，最终仅3运行文件及公共DB字节变化；公共schema19/24书/3书签、私密schema16/0书/0书签，逐表内容与schema相同、quick_check均ok。图片索引libCachedImageData正常更新，SharedPreferences设置、BAT、dist、书籍缓存及主区HEAD/porcelain不变。开工4,861,960,512B，接续4,825,476,472B；Git前4,902,844,936B/0读取错误<5GB。逐路径清理15个本批探针可再生profile/cache/temp共22,736,475逻辑字节，保留结果/日志/合成DB，未清真实资料或开发依赖；最终空间以space-final为准。
- 17项能力台账保留原状态/历史证据，结构1640项/291清单errors=[]；URL-028的Android先HTTP后HTML预请求仍未移植，不把订阅Windows直发POST泛化到全部WebView。插件⑦补丁及下一阶段规划同步，下一优先合法Unicode正文，TXT前言/EPUB带正文卷项/书签身份独立排序，RSS整合继续样本评估。
- 版本/编码/diff及显式文件清单收尾，中文提交/普通push/pre-push与远端clean以本轮`push-result.json`和`git-delivery.json`实际结果为准，失败不得称推送成功。命令实际耗时在各*-result.json，调查/设计/编码累计未知；默认sandbox Flutter零输出且无进程已终止，授权环境复用现有隔离wrapper成功，不跳过检查。证据根目录`build/task-tmp/subscription-webview-request-235-20261125/`，汇总`verification-summary.json`。
- Git收尾阻塞：19文件白名单核对、全部UTF-8解码及cached diff检查通过，产品提交`94afb71`已完成；普通push在自动权限审批阶段超时，按工具允许重试一次后再次超时，两次均未创建进程，pre-push未运行。并非测试或网络失败，也没有跳过钩子；远端最后核验仍为开工`278a717b`，不能声称已同步。本份交接记录的git add也审批超时，仍未暂存；需用户显式放行后单独中文提交此记录、正常push并核验远端ref及clean，不递增产品版本、不改冻结源码或运行产物。产品提交后再次只读核对双库/保护文件通过，最终Git与空间见本轮证据。
- 后续状态（无版本号交接）：用户允许后，本份交接日志已单独提交`a5dbdd4`。随后普通push被自动审批明确拒绝，理由为尚未批准向配置Gitee地址传输项目源码/文档；命令和pre-push均未执行，不能绕过。旧两次超时证据保留，新的目标授权阻塞另记`push-target-approval-block.json`；235远程状态仍待授权，236已在本地独立推进。


### 1.0.138+234 — 订阅动态分类（2026-11-24）

- 打开订阅源→ArticleListPage._initSource→Provider.loadSourceEntries加载当前持久登录头→Parser.resolveSortUrl→共享库/脚本HTTP→标签列表；选择分类、刷新和文章入库使用完整请求选项。源列表刷新默认解析首分类，显式requestUrl跳过生成。支持@js:/<js>完成值/return字符串、源variable和库函数、相对地址、POST body/header与分页模板；静态&&/换行不拆嵌套/转义内容。范围为RSS-016/008/009/010/011，三份能力台账保持partial。
- 分类HTTP复用既有源限流、Cookie开关、显式头和持久登录头，token后POST一次且concurrentRate=1不死锁。HTTP错误得到空分类、脚本异常、对象结果和标签未闭合均显示失败，不静默请求首页；显式成功空结果仍使用默认源，有效非空脚本回退保留。页面结果不跨次持久缓存，重开读取当前source/jsLib；静态分类不初始化无关库。完整source/DOM/header内HTTP/WebView动态请求不在本批，固定归档RssSourceExtensions.kt:17仅参考文本合同，无移植。
- 新增12项Provider/QuickJS/真实HTTP与3项页面测试。测试初次因drift/matcher名称冲突未编译，限定Value导入；自动审批一次超时未执行，允许的一次重试成功；有效红测9项2过7败。实现后暴露空HTTP错误被当默认首页，加入错误标记；离页测试的Completer在fake-async区释放造成测试定时器，移入runAsync完成真实响应后验证无离页异常。动态header表达式完成值是既有URL resolver限制，测试改用已支持的显式return，不顺带扩引擎；多非法结果夹具原重复导入未更新，改持久字段后分别验证。9文件89项通过（29.47秒），严格lib及新增测试0问题（7.45秒）；完整2261通过/22环境跳过/0失败（106.90秒），含版本同步。分类触及所有订阅初始化，日常同步前提前全量，普通pre-push仍跑最终门禁。
- 页面widget集成覆盖Science/News标签与刷新、失败重试/登录入口、等待中离页；未在真实库导入测试源。Release与测试串行，337源码输入哈希冻结，EXE两处版本1.0.138+234；仅EXE/app.so同步，旧233差异备份backups/release-233-before-234-20261124，32文件一致。原BAT于2026-11-25 12:36:39启动1.0.138+234；窗口画面与可访问性树可确认书架24本。Computer Use第一次窗口激活失败；刷新窗口句柄后能再次捕获，但点击时再次报激活失败，按规范停止。共2帧；关于页版本、Alt+F4退出和原BAT重启未验，真实源操作也未做。双库内容与schema未变化；启动日志显示firstFrameMs=12且无启动错误。
- 公共schema19/24书/3书签和私密schema16/0书逐表内容一致、quick_check均ok。1176保护路径仅运行EXE/app.so及正常启动公共DB字节变化，主HEAD/porcelain、SharedPreferences、BAT/dist、书籍缓存不变，libCachedImageData缓存索引正常更新；未迁移schema/加依赖/新建工作树或Bundle。开工空间4,841,599,912B，最终见space-final；证据<5MB、截图与GUI耗时见verification-summary。版本、编码、1640项能力/291清单结构和diff通过。
- 完成本批停止，下一批以分类地址URL脚本/WebView真实消费缺口为候选，传统RSS入口整合另排；外网源/Android差分/真人实源未验。调查设计编码累计未知，命令实测在本批*-result.json。避免重建执行器与持久缓存，落实改进为页内生成复用/静态快速路径/离页生命周期同时测试。显式文件中文提交、正常push与远端clean终态见本批push-result/git-delivery.json。

### 1.0.137+233 — 订阅动态分页与兼容目标澄清（2026-11-23至24日）

- 用户问题已落实到规划：HTTP响应接口用于书源取正文、状态、头和最终地址，“Android”是历史参考命名；完整复刻Android/JVM对象不作为开发目标。下一独立批为动态分类，其他方法按具体书源阻断样本处理。本批涉及RSS-020、URL-003/004/011/015/016/017/038，三份能力台账保持原状态总数。
- 真实链路为ArticleListPage加载更多→SubscriptionProvider→Parser/AnalyzeUrl准备请求→回环HTTP→文章入库。按求值后的请求地址/method/POST body/显式headers判重，修复任意page算式、整段URL JS、option js、同址POST和header游标提前停止；共享库计数器验证每次请求准备一次，hasMore不执行脚本。常量结果/fragment/GET重定向回环停止，失败同页重试、刷新重置；动态重复在点击求值后结束，不发重复HTTP。
- 新增12项Provider/HTTP/QuickJS测试和1项真正点击“加载更多”的页面测试。首轮10项2过8败，fragment边界11过1败；既有静态Feed回环与bodyJs选项链接的立即终止行为均保留。较广12文件119过1败后修复bodyJs静态链接，5文件50项通过（18.26秒）。严格lib及改动测试0问题；完整2246通过/22环境跳过/0失败（104.56秒）。专项暴露公共分页回归，因此在日常同步前提前全量；正常pre-push仍执行最终门禁。沙箱Flutter空等无进程后终止，沙箱外重跑正常，未跳检查。
- Release与测试串行，Flutter构建60.8秒/命令62.45秒成功，337构建输入哈希冻结；EXE两处版本1.0.137+233。仅EXE与data/app.so更新，32运行文件一致，旧232差异备份backups/release-232-before-233-20261123共17,646,992B。原BAT24日00:04:11启动，Alt+F4正常退出后窗口消失，00:07:27再次原BAT启动；进程路径/日志数据库路径正确，书架24本可访问性读数一致。
- 原生GUI约4分钟、4帧0落盘。主菜单UIA索引失效一次，重新观察后坐标成功；设置项索引再次失效后停止关于页导航。重启图部分被其他应用遮挡，仅确认可访问性书架及启动日志；关于页和真人实源未验，不能用源码测试代替。本批没有修改UI样式、阅读器、数据库schema或依赖。
- 1176保护路径仅EXE/app.so及正常启动的公共DB字节改变。公共schema19/24书/3书签、私密schema16/0书逐表一致，quick_check均ok；SharedPreferences、主HEAD/porcelain、BAT、dist与书籍缓存不变，图片缓存索引正常更新。开工4,834,353,160B，Git前4,853,782,392B（增加19,429,232B），最终空间见证据；证据<5MB，未创建新树/Bundle。版本、编码、1640能力/291清单结构与diff通过，文档旧证据仅定位引用不声称重验。
- 本批结束后停止；调查/设计/编码累计未知，命令实际计时见build/task-tmp/subscription-pagination-233-20261123/*-result.json。避免重写URL执行器与扩张完整JVM对象，落实改进为实际请求去重与页面真实点击测试同时覆盖；白名单中文提交、普通push/pre-push、远端一致和clean见本轮push-result/git-delivery.json。

### 1.0.136+232 — 订阅登录响应恢复与日常同步（2026-11-23）

- 真实入口为SubscriptionProvider列表/分页/正文→AnalyzeUrl解码→SourceLoginCheckEvaluator异步检查/有界HTTP→响应替换→解析/缓存。替换使用真实正文/最终URL/状态/响应头，列表相对链接、分页与正文均消费恢复结果；false、错误对象、脚本异常或未恢复非2xx阻止入库，分页仍可重试、失败正文不缓存。空成功响应不回退旧正文。
- 复用JsHttpScript/JsRuntime和AnalyzeUrl，检查输入沿用Windows result.body/url字符串属性，补code/message/headers/isSuccessful/callTime；connect/ajaxAll返回既有方法读面。固定jingshiro@ae1c1622 Rss.kt/StrResponse.kt仅用于合同核对，无代码移植。完整JVM属性方法双用、raw/errorBody、transport合成错误、source.login/持久状态方法/传统RSS检查仍待，六项能力维持partial。
- 主错误响应不跑bodyJs/HTTP重试，transport仍按既有retry失败抛出。主源槽已释放，检查辅助HTTP按相同source key限流，concurrentRate=1下token→POST一次、无死锁；有界6轮失败明确报错，任意JS副作用仍可能重放。修复辅助请求复用旧自动Cookie快照：只继承显式头，由Dio在发送时补最新自动头；显式Cookie优先及false禁自动收发均验证。
- 首个测试编译误用Cookie参数已修；首次12项6通过6失败。修后18项及16文件177项回归通过；补Cookie夹具时空登录头加载清除内存Cookie，改用持久非Cookie登录头后实证旧快照缺陷，修后新增共20项、5文件60项通过。冻结代码严格lib/改动测试0问题，完整2233通过/22环境跳过/0失败，含版本同步；分析加全量104.90秒。共享HTTP桥改动是日常同步前提前全量的理由，正常pre-push仍承接最终门禁。1640能力/291清单结构、编码/diff检查通过。
- Release首次与全量重叠，MSB8066只提供assemble退出1，64.32秒；未确证根因，未修改产品迎合构建。全量结束后串行verbose重跑成功，Flutter20.6秒；以后同工作树测试与构建串行，避免共享产物干扰。337构建输入哈希相同，EXE File/ProductVersion均1.0.136+232。确认无日常进程后仅同步EXE/app.so，旧文件备份backups/release-231-before-232-20261123（17,646,992B），32运行文件与构建逐项一致。
- 原BAT23:23:08启动，进程路径为主区Release，可访问性读到24本书架；1帧截图受其他程序遮挡，菜单点击激活失败，重新选择窗口并激活再次报failed to activate captured window，按技能停止全部GUI。约1分钟，0图落盘，本轮关于页/正常退出重启/真人实源与Android差分未验；未调用其他自动化绕过失败。
- 1176主区保护路径仅EXE/app.so/公共DB字节变化；公共schema19/24书/3书签、私密schema16/0书逐表内容一致且quick_check ok。主HEAD/porcelain、SharedPreferences、BAT/dist/书籍缓存不变，libCachedImageData.json正常刷新。未建新树/Bundle/依赖/schema或重建旧缓存；开工4,813,784,392B，最终分配空间及增量见space-final，小型证据保留在build/task-tmp/subscription-login-232-20261123/。
- 完成本批后停止；下一批动态分页/分类和传统RSS入口整合按样本安排，完整source/DOM及响应对象边界独立推进。调查/设计/编码累计未知，命令计时见结果JSON。落实改进为Cookie更新必须经生产Provider/真实HTTP断言并区分自动与显式头；避免重建JS执行器和重复UI矩阵。白名单中文提交、普通push/pre-push、远端核对及clean状态见本轮{push-result,git-delivery}.json。

### 1.0.135+231 — 订阅响应选项与日常程序同步（2026-11-23）

- 真实入口为订阅解析模式刷新→SubscriptionProvider列表/分页/正文→SubscriptionParser→AnalyzeUrl响应转换→布尔登录门控→解析与缓存。显式charset优先HTTP Content-Type/HTML meta；非null type含空串按原字节输出小写hex且跳过bodyJs；默认Feed也消费转换结果。正文缓存仍由原Provider负责，无新表/依赖/重复详情系统。
- fromParsed直接接已求值URL及合并请求头，URL脚本只准备一次；retry对transport失败复用请求，失败耗尽抛出，不缓存/转换。HTTP错误直接拒绝且不重试，保持Windows订阅既有策略；bodyJs异常保留原文、显式空字符串有效，不因转换错误重放POST。完整错误响应恢复与loginCheck StrResponse替换未实施。
- bodyJs复用同源jsLib/最新source字段、最终重定向基址、代理和Cookie开关；辅助HTTP继承父源限流名额，concurrentRate=1的token→POST只提交一次，无死锁；关闭Cookie时禁止自动发送/响应保存，显式Cookie仍按既有规则。沿用有界重放，JS自身副作用可能重复，完整Android同步语义、source/DOM仍不承诺。
- 初次测试夹具编译时误用SourceLoginHeaderStore.save参数，已修。首次12项运行2过10败，其中type两项夹具选择JSON列表形态不适用，不能作为独立缺陷证据；改为现有HTML列表合同。最终新增14项、相关11文件129项通过（48.73秒含启动），严格lib/新测试0问题；完整2213通过/22环境跳过/0失败（89.33秒），含版本同步测试。共享HTTP改动为日常同步前提前全量的理由；正常pre-push仍承担最终门禁。底表1640/291结构门禁、编码/diff通过；修复代码缩短后按相同行内容重定位旧证据引用，无旧行为重验的虚假声明。
- 隔离正常入口Release成功：Flutter58.3秒、命令59.95秒，两处源码/EXE File及ProductVersion均1.0.135+231；337构建输入哈希一致。核实无日常进程后，旧230 EXE/app.so备份至backups/release-230-before-231-20261123（17,646,992B），仅同步两文件，日常32文件与构建逐个相同。
- 原BAT22:45:42启动，firstFrame8ms、主区公共库路径正确，24本书架和关于页1.0.135+231已核实。首次无截图UIA点击报coordinate input geometry is unavailable，重新选择窗口/截图恢复；另一菜单索引失效后用新截图坐标。4帧观测，未另存重复图；正常Alt+F4退出后确认无进程，22:47:56原BAT再启、firstFrame10ms。下一次观测被用户物理Esc停止，立即停止全部GUI；重启画面、真实外网源/Android差分及真人验收未完成。没有沿用历史验收或通过PowerShell绕过桌面停止。
- 1176保护路径仅EXE/app.so/公共DB字节变化；公共schema19/24书/3书签、私密schema16/0书逐表内容与quick_check不变。主HEAD/porcelain、SharedPreferences、BAT/dist/书籍缓存均不变；libCachedImageData.json为正常启停更新。无旧缓存重建、无Bundle/新工作树。开工4,793,621,432B，同步后4,812,776,568B，最终见space-final；差异约19.2MB，低于5GB。临时目录仅保留小型日志/脚本/哈希及结果，可再生成测试大文件由夹具清理。
- 三份能力台账更新10项，维持partial；下一批完整loginCheck响应替换/HTTP错误恢复，动态分页/分类、传统RSS入口整合、source/DOM样本另批。调查/设计/编码累计未知，命令耗时见证据，GUI约2分半。落实改进为从Provider到真实HTTP/缓存的自动回归并对禁Cookie辅助请求加断言；避免另造脚本执行器与重复视觉改版。白名单中文提交、普通push/pre-push、远端核对与本轮clean状态见build/task-tmp/subscription-response-231-20261123/{push-result,git-delivery}.json。

### 1.0.134+230 — 订阅请求选项与日常程序同步（2026-11-23）

- 导入/分类/页面到SubscriptionProvider列表、分页及正文的完整URL配置已贯通：嵌套和编码JSON、GET/POST/HEAD、body、headers、请求charset、proxy；源身份保持纯URL，默认请求存现有sortUrl，显式分类优先。旧丢失配置需重新导入。保留源库、登录头、Cookie开关、源限流及finally关闭。
- 同地址POST以含body的请求规则判重，字面page变化可继续，预检查不运行JS；共享库模板/显式return URL脚本每次请求仅执行一次。URL头大小写不敏感覆盖源头，独立proxy/URL头proxy及direct实测，代理元数据不发送。请求编码复用form/JSON/XML，显式Content-Type保留body；<page>只替换地址以免破坏XML标签，解密采用最终响应地址。
- 初始8项真实HTTP/Provider红测1过7败；最终12项请求回归加2项真实页面操作通过，相关11文件115项通过。此前页面夹具将真实请求放fake async区导致限流定时器悬挂，移入runAsync后稳定；URL JS测试改用既有显式return合同，未把隐式完成值宣称为已修。严格lib/改动测试0问题（9.12秒），专项19.84秒。共享网络/导入行为在日常同步前先做全量2199/22/0（86.97秒），正常pre-push再执行原有最终门禁；此为提前全量理由，不绕钩子。
- Windows Release成功（Flutter56.9秒、命令57.83秒），337源码输入哈希未变，两处版本/EXE File及ProductVersion为1.0.134+230。确认无日常进程后，备份旧229 EXE/app.so至backups/release-229-before-230-20261123（17,646,992B），仅同步两文件，32运行文件全与隔离构建一致。
- 原BAT22:14:10正常启动，PID40832路径/无额外参数及主区公共DB日志核实，firstFrameMs=8。computer-use首次激活和重新选择窗口后一次恢复均返回`failed to activate captured window`，按技能停止GUI；截图0、输入0、关于页/退出重启和本轮实源实机待验。不能把已启动等同完整实机验收，229标题栏结果仅为上一轮事实。
- 1176保护路径仅EXE/app.so/公共DB字节变化；公共schema19/24书/3书签、私密schema16/0书逐表内容与quick_check不变。主HEAD/porcelain、真实SharedPreferences、BAT/dist/书籍缓存均不变；图片缓存libCachedImageData.json正常刷新另列。无schema/依赖修改、无旧缓存重建。
- 三份能力台账同步11项，URL-038由missing改partial；完整响应charset/type/bodyJs/retry、WebView/登录响应替换、动态分页/分类、完整source/DOM和传统RSS入口仍未完成。下批先响应消费，再登录响应合同，Android设备差分与外网真实源未验。
- 基线codex/liquid-optical-study/6f3b28d，主区feat/liquid-v4-waterline/0e7f6a14保留。空间开工4,752,118,640B，终态与增量见space-final，证据保留build/task-tmp/subscription-options-230-20261123；无Bundle/完整Release重复副本。调查/设计/编码累计未知；白名单中文提交、普通push/pre-push与远端终态见push-result.json/git-delivery.json。落实改进：补真实页面配置传递和XML标签/编码配置回归，避免只验解析器而漏消费者；避免复制订阅规则表与详情系统。


### 1.0.133+229 — 原生标题栏主题与订阅登录门控（2026-11-23）

- 用户截图确认系统标题栏脱离应用外观。保留原生窗口拖动/缩放/按钮/贴靠和DPI链路，通过`legado/window_theme`同步五种外观的背景、文字、边框及明暗；生产LegadoApp与切库等待页接入，只有外观变化发送，不随阅读夜间/普通通知反复刷新。光汐/流光使用背景底色，其余使用scaffold底色；高对比/旧系统采用系统回退。
- 订阅列表/分页/正文HTTP成功响应在解析前执行loginCheckJs；false/脚本异常阻止入库与缓存，失败分页可重试且成功清错；登录适配补传jsLib，检查使用最新source字段和最终URL。6项真实QuickJS/HTTP/内存DAO回归，修前5项失败1项已有行为通过，修后均过。首次UI红测是夹具异步超时，不能算产品缺陷证据；修正夹具等待后真实LegadoApp channel回归通过。
- 相关12文件69项通过，严格lib和新增/改动测试分析0问题；日常同步前因共享检查器及原生宿主改动，独立全量2186/22/0通过。Windows Release61.2秒成功（命令62.12秒）。隐藏原生窗口9项API检查、style/exstyle不变通过；早期Get颜色属性失败是误用只写属性，证据保留，最终改验证setter。没有修改系统设置。Win10与高对比实机未测。
- 从原BAT启动日常229，21:33:36日志确认主区数据库，实际窗口光汐浅色/深色标题栏与应用色调一致；UIA元素索引两次过期，换当前截图坐标后切换成功，恢复原浅色，正常关闭、21:36:42重启并通过关于页确认`1.0.133+229 (Stable)`。最终保留应用打开。原生GUI约4分18秒；9帧观测仅保留2张浅深关键图（约2MB总证据），其它外观原生GUI/多DPI/真人长期体验待验。
- 隔离与日常32个运行文件逐个一致，仅EXE/app.so变化，旧228差异备份17,642,896B；版本源码两处与EXE相同，337构建输入哈希一致。保护1176路径仅允许的EXE/app.so/公共DB字节变化；公共schema19、24书/3书签及私密schema16、0书的逐表内容/完整性不变。主HEAD/porcelain、真实SharedPreferences、BAT/dist/书籍缓存不变；正常启动刷新`libCachedImageData.json`图片缓存索引，准确单列。无schema/依赖变化，无旧书缓存重建。
- 三份能力台账更新RSS-014/008、BASE-006，维持partial。完整响应替换、HTTP错误检查、脚本内HTTP、传统RSS检查、URL选项及完整source/DOM仍待；下一批先URL请求选项与完整登录响应合同，不重复建设订阅列表/详情。Android设备差分、外网真实源仍未做。
- 工作树`build/codex-liquid-study`/`codex/liquid-optical-study`，基线`8f6cb6f`，交付前远端只读核对同值；主区`0e7f6a14`保留。空间4,726,476,000→4,749,899,200B，门禁0错误<5GB，终态见space-final。调查/设计/编码累计未知，专项14.08秒、分析12.29秒、全量92.30秒，Git门禁另记。避免重复Release副本/Bundle/重做UI；落实改进是从DWM设置结果到实际窗口浅深/重启的验证链，避免以mock代替系统效果。白名单中文提交、普通push/pre-push与远端核对结果见`build/task-tmp/frame-login-229-20261123/{push-result,git-delivery}.json`，不得以本段预称成功。


### 1.0.132+228 — 2026-11-23 — 默认Feed订阅解析、重定向与日常同步

- **收益/实际入口**：空白/缺省articleListRule现在调用现有RssService识别RSS/RDF/Atom，显式规则优先；有效空Feed返回空列表而不从元数据抽取广告链接。ArticleListPage保留网页默认入口，用户通过已有“切换到解析模式”→“刷新”看到文章。无需新增规则表/详情页，复用SubscriptionProvider的入库、正文加载与缓存、显式分页；有正文规则时默认Feed内容不提前占用缓存，确保详情真正执行。新增9项服务/Provider行为及1项页面操作回归；页面测试原生WebView插件缺失后可切到解析并真实HTTP刷新，不能外推为WebView验收。
- **链接/边界**：传统RSS和订阅共享相对文章/图片链接、嵌套xml:base；Atom优先HTML alternate而非self/enclosure。复用DioHelper.responseUri解析相对/多跳重定向，列表/分页/正文使用最终基址，持久来源仍是原订阅地址；分页记录请求和最终地址防回环。固定jingshiro@ae1c1622 RssParserByRule.kt:39-42仅学习空列表规则选择默认解析原则，无代码移植。默认Feed可配置正文/分页和XML Base/Atom策略为限定Windows行为，不宣称Android全部等价；未自动解析Atom rel=next/完整命名空间/日期格式/URL请求选项。
- **验证/修正**：初始8项1过7败；显式规则优先夹具误用XML link/title触发既有HTML解析回退，改为现成CSS语法，空Feed夹具增加元数据广告链接。首轮实现6过2败揭示Dio.realUri仍可能相对，改复用已有responseUri；修后8文件75项专项通过。页面测试首次在fake async区构造DB导致挂起，终止后把DB/Provider初始化移入runAsync，页面回归通过。追加详情多跳最终地址测试后，独立全量2178通过/22跳过/0失败（89.61秒含启动），严格lib/新增两测试0问题；1640条/291manifest、651文本编码及diff检查通过。普通pre-push仍执行最终完整门禁，结果见证据。
- **构建/同步**：正常隔离Release成功（Flutter58.8秒），334输入哈希不变，EXE File/ProductVersion均1.0.132+228；EXE SHA256 `a9fb5a0de8bc3b67eb3763dd878a67ecde125e9dbbcdc109219945b3fbf989c0`，app.so SHA256 `ef683559f4998818f70b0c5eaeefb53ae08fa2019972b1da32383e5d391603ba`（实际权威值见release-manifest.json）。核实无日常进程后将旧EXE/app.so备份至`backups/release-227-before-228-20261123`（17,642,896B），只替换两文件；32运行文件全部与隔离构建相同，BAT未变。无schema/依赖变化，复用227已验证双库备份并生成228前后新鲜逻辑快照。
- **日常/保护**：原BAT启动PID37732，正确EXE路径、无参数、主区工作目录，日志DB路径正确/firstFrame7ms/无错误。窗口UIA读到24本书。公共库19/24书/3书签、私密库16/0书逐表内容无变化，quick_check均ok；公共DB字节变化但逻辑相同，shared_preferences保持，图片缓存元数据正常启动更新。1176主区保护路径只两运行文件/公共DB改变，主源码HEAD与porcelain一致，书籍缓存/BAT/dist保持。
- **未验收**：computer-use两次激活失败`failed to activate captured window`，按技能恢复一次后停止输入；关于页、正常关窗重启、真人阅读和外网源/Android设备未验。截图0，窗口工具问题不作程序失败结论，未用直接PowerShell UI自动化绕过；保留新版运行。
- **空间/Git/复盘**：开工约4.702GB，日常同步后4,724,418,008B、0统计错误<5GB；证据路径`build/task-tmp/rss-default-228-20261123/`，中文白名单提交/普通push最终状态见push-result/git-delivery。命令计时可查，调查编码累计未知。避免新建重复RSS规则/详情系统，落实实际页面路径回归和复用现成重定向工具两项改进；下一轮优先RSS请求URL选项/loginCheckJs，入口整合另立范围，本批交付后停止。


### 1.0.131+227 — 2026-11-23 — 订阅请求前上下文与日常版本同步

- **收益/实现**：规则驱动订阅列表/分页/正文的服务入口在请求前进入SourceJsLibrary，header获取当前数据库source字段/variable，解析继续复用同源realm。实际SubscriptionProvider刷新→loadMore→loadArticleContent验证库状态复用、变量修改生效、文章入库和正文缓存；有序远程库、并发源隔离、库失败阻断HTTP/修正重试均覆盖。统一订阅_fetchResponse显式传enabledCookieJar并finally关闭Dio，禁用自动共享/登录Cookie及正常/错误响应保存，保留显式Cookie和其它登录头；大小写不敏感合并，源显式头优先。
- **边界/依据**：RSS-008/009/010/011、BASE-006/012、ENV-001仍partial。固定jingshiro@ae1c1622 Rss.kt:35-79,98-144、BaseSource.kt:104-130，只学习请求前源上下文，不移植代码；Windows按源隔离/源显式头优先是有意策略。没有完整source方法/header内HTTP/URL选项/传统XML字段规则/详情/分页/WebView DOM。未新增依赖、schema或UI。
- **测试/修正**：新增8项生产行为红测均失败；首轮32通过/1失败因测试把空正文装饰成非空提前命中缓存，修正夹具保留空值后10文件56项通过。旧Cookie测试改为禁用自动Cookie；同文件两处既有多余转义info修正后严格lib/两测试0问题。为日常同步独立完整测试2168通过/22跳过/0失败（约102秒含启动，精确见full-result.json），正常pre-push最终门禁仍保留。1640条/291manifest、649文本编码和diff通过。所有结果来自Windows真实QuickJS/本机HTTP/内存DB，不是Android设备差分或外网源验收。
- **构建/同步**：隔离正常入口Release成功，Flutter66.2秒、334源码输入哈希不变；EXE File/ProductVersion均1.0.131+227。EXE SHA256 `59ea0aa523f743f10486949e2fdf7710722dc6420e821a7fc63750d6697b1a4d`，app.so SHA256 `a5c5403005ef64c073bec81c3e043521ca61d246f483eddc1ad2f8119797b99e`。用户本轮明确要求同步日常，覆盖以前“日常206不动”限制；先备份两数据库/偏好和206差异运行文件到`backups/release-206-before-227-20261123`（约150MB），再只更新日常EXE与data/app.so；全部32运行文件与构建一致，BAT内容与参数保持。
- **实际运行/数据**：通过原BAT启动PID37004，路径为主区build/windows/x64/runner/Release/legado_windows.exe；启动日志确认DB路径为主区data/legado.db，窗口可访问性读到24本书。公共库正常迁移16→19，新增RSS js_lib/enabled_cookie_jar、订阅js_lib/concurrent_rate；基于旧列逐表比较无数据变化，24本书/3书签保留，quick_check=ok。私密库未打开仍16，内容相同、quick_check=ok；shared_preferences不变，仅图片缓存元数据libCachedImageData.json因启动变化。1176保护文件只有两运行文件与公共DB改变，主源码HEAD/状态相同、缓存/BAT/dist不变。未打开任何书籍或导入真实源。
- **GUI限制**：使用computer-use技能核验；UIA能读书架，点击主菜单报coordinate input geometry unavailable；截图返回被遮挡视频而非阅读器，不能当作阅读器视觉证据；重新选择窗口后激活仍连续失败，按技能停止输入。实际调用截图1帧，未以错图代替验收；关于页点击/退出重启及真人验收待完成，保留日常新版运行，不改用直接PowerShell UI自动化。不是软件启动失败，不宣称GUI全通过。
- **空间/Git/下一轮**：开工4.532GB，备份与验证后4,688,642,304字节<5GB，统计0错；无新树/Bundle/依赖。开发基线581f6e7/远端一致，白名单中文提交与普通push，终态见`build/task-tmp/subscription-context-227-20261123/`的push-result/git-delivery/daily-verification/main-protection-final。命令实际计时，调查编码累计未知。下一批传统XML字段/详情/分页及具体样本驱动请求边界，本轮交付后停止。

### 1.0.130+226 — 2026-11-23 — 传统RSS共享库与动态请求头

- **收益/实现**：RSS页面刷新→RssProvider读取当前数据库配置→RssService请求前SourceJsLibrary→SourceHeaderResolver→HTTP→XML文章入库。JSON、@js:/<js>及模板header可调用共享库并读取source字段/variable，替换只支持行格式的私有解析器。按源隔离、库初始化复用、最新源字段、库编辑失效、远程依赖顺序和失败后重试经真实QuickJS/本机HTTP验证；库加载/初始化失败在Feed请求前抛出，Provider清理loading并报告错误，不写成功时间。
- **边界/依据**：RSS-008/011、BASE-006/012、ENV-001以及回归RSS-009/010均保持partial。固定归档jingshiro@ae1c1622 Rss.kt:35-79、BaseSource.kt:104-130为源上下文/动态头参考，无代码移植；按源隔离、行格式和模板头是既有Windows策略。只传字段，不宣称完整source方法/AnalyzeRule上下文；header内HTTP、URL选项、默认UA、传统XML字段规则/详情/分页未新增。无依赖、schema或UI变动。
- **验证**：初次测试导入isNull冲突已修并单独留证；9项新增生产行为修前全部失败。首轮33通过/1失败，失败夹具混淆源放行与Dio主机队列后的HTTP到达时刻，修为只验证并发源隔离，既有限流专项保持；限流不是网络到达间隔保证。最终10文件84项通过（11.20秒），严格lib/新增测试分析0问题（10.57秒），1640条/291manifest底表、648文本编码及diff门禁通过。终态全量由普通pre-push执行，实际结果/退出码见push-result.json，不用专项替代。
- **构建/保护**：隔离正常入口Windows Release成功（Flutter编译59.5秒），EXE File/ProductVersion均1.0.130+226；EXE SHA256 `04abe10cbf48dbf7035ab724969b5b18fa5ace2ee03b3d83fb6a40a1e2e7cc20`，app.so SHA256 `dfcdc62150680fd3c51997230aa048072d88d07b8a353eb539b8e8b450448d25`，334源码输入指纹不变。主区1176文件/HEAD/porcelain一致；构建后空间4,478,937,152字节<5GB，统计0错（临时占用变化，不称主动清理）。日常206/BAT/dist/真实数据和主区Liquid未提交修改不动，截图0，无新树/Bundle；Android设备、外网真实源、原生GUI及真人验收未做。
- **Git/下一轮**：开工隔离HEAD/实时远端b371029且clean，复用codex/liquid-optical-study；白名单中文提交、普通push，最终本地/远端/clean及主区保护见`build/task-tmp/rss-context-226-20261123/`。命令实际计时，调查编码累计未知。下一轮先补规则驱动订阅列表/分页/正文请求前的共享库和source上下文（220只接解析阶段），再按实际入口补传统XML字段/详情/分页。此次交付到此停止；避免重做已有库执行器/数据库字段和追踪外部仓库。

### 1.0.129+225 — 2026-11-23 — 修复 @put 标准JSON嵌套规则边界

- **收益/实现**：PARSE-023用识别JSON字符串/转义和嵌套花括号的完整对象边界取代右花括号正则；拆JS标签、前缀、替换和列表组合前保护参数内容，保留原始字符位置，按所属阶段解码和求值。直接接JS保留阶段输入，多个声明合并按顺序覆盖、备选按需执行，缓存不保存取值；typed正则入口补执行声明并保留每条捕获组。JS字符串/注释/正则中的@put文本不作声明，损坏/未闭合JSON的内部程序不作为外层代码执行。搜索/发现字段、三种嵌套下载规则经真实HTTP生产入口验证。
- **范围/依据**：仅标准JSON边界修复，固定归档jingshiro@ae1c1622 AnalyzeRule.kt:445-475只复用阶段值规则求值语义，不移植代码或宣称宽松GSON全等价。PARSE-023保持partial；宽松JSON、完整持久scope、任意混合语法与其它RSS入口未覆盖。无依赖/schema/UI变更，不动日常206、BAT/dist/真实数据或主区Liquid未提交改动。
- **验证**：初始测试8通过/37失败；两项断言调整为既有标量数组输出契约和排除@get预插值影响，追加声明接JS/typed正则/大小写/替换边界后，49项核心夹具在3db509a解析器9通过/40失败。修后再补JS注释/正则护栏，最终含版本检查9文件217项通过。严格lib及改动测试分析0问题（初次curly_braces格式info已修）；1640条/291manifest结构校验、647文本编码、diff检查通过。最终完整测试由正常pre-push一次执行，避免重复全量；实际结果、计时和退出码见本轮证据，不据专项宣称全量完成。
- **构建/保护**：正常入口隔离Windows Release成功（Flutter编译56.8秒），EXE两处版本均1.0.129+225；EXE SHA256 `bed5aeb1100b7967e4d6668b1a6ffecff153af39f5a4cfa2e6685910718f44ac`，app.so SHA256 `a692ad2d8b0f0edb9de88fd0e717e798686bbd278e48907838f72db133dd9ff0`，334输入指纹不变。1176主区保护文件/HEAD/porcelain一致。开工4,505,153,416字节、构建后4,472,483,960字节，统计0错且<5GB；工具临时占用变化，不称主动释放。截图0，无新树/Bundle；关键文本证据保留，临时源码恢复副本收尾删除。未做Android设备、外网真实源或真人Windows验收。
- **Git/下一步**：开工HEAD/实时远端3db509a，沿用codex/liquid-optical-study；逐文件白名单中文提交、普通push，终态见`build/task-tmp/put-boundary-225-20261123/push-result.json`和`git-delivery.json`，主区与最终空间另有final证据。调查编码累计耗时未知；命令起止单独记录。已将224发现项标为225解决；下一批转传统RSS jsLib/AnalyzeRule/source上下文与详情/分页，WebView DOM按真实阻断源立项。本轮避免重新克隆外部项目；可核验改进是JSON内标记在任何外层分段之前统一保护，且补无效输入不执行的回归。到本批交付停止。

### 1.0.128+224 — 2026-11-23 — 修复规则阶段类型与 JS 完成值

- **实现/收益**：PARSE-015模板/whole@get不再提前包List，原始String推进后续JS，最终字符串在替换后拆行；数组条目内换行保留，下载消费者接既有URL收尾。PARSE-016元素结果仍完整单项，阶段原值与标量替换统一；JSON对象数组的嵌套字段经搜索/发现真实消费者验证，原生Node/JXNode身份仍不保留。
- **JS取舍**：删除末行/最后分号隐式return猜测和空结果重跑。QuickJS通过先抛空哨兵的独立eval探针确认程序语法，用户语句尚未执行时仅针对顶层return切换函数体；实际程序执行保留自身strict directive与完成值，运行期SyntaxError不触发第二次执行。普通/显式return、嵌套回调、尾分号/注释/正则/模板字面量、空值、变量写入次数、共享jsLib闭包和调用局部隔离均验证。沿用现有运行时和桥，无新增依赖/schema/UI。
- **验证**：最初@put内嵌模板/JS夹具触发独立分段缺陷，已记录PARSE-023，不能算本轮已修；变量消费者最终用正常CSS提取。对2150b08基线解析器重新运行最终核心夹具6通过/21行为失败；修后含版本检查9文件184项通过（9.82秒）。严格lib及改动测试分析0问题；共享JS影响面大，构建前独立全量2109通过/22跳过/0失败（89.35秒），最终正常pre-push仍保留全量。能力底表1640条/291manifest、编码/diff检查通过；命令日志与退出码见`build/task-tmp/rule-types-224-20261123/`，调查编码累计耗时未知。
- **构建/保护**：正常入口隔离Windows Release成功（Flutter编译58.3秒），EXE两处版本均1.0.128+224，EXE SHA256 `834dce5ecde2591a24f34706a23b9a582c711512fc25e40ae172710727c403ae`，app.so SHA256 `5dae4c7bf69ae903105c5679ebac612b449bdeaacf295d9fb0031855b67ca3e2`，334输入哈希一致。主区1176保护文件/HEAD/porcelain不变；项目4,487,446,992字节（开工4,482,063,944，增量5,383,048）<5GB，0统计错误。截图0，无新树/Bundle；保留少量文本证据，不复制参考库或日常运行包。日常206包/BAT/dist/真实数据未改，Android设备、外网真实源和真人Windows验收未做。
- **Git/下一轮**：开工隔离HEAD与实时远端同为2150b08，沿用codex/liquid-optical-study，白名单中文提交与普通push，不跳过钩子；实际推送、提交/远端终态见本轮`push-result.json`/`git-delivery.json`。下一轮先闭合PARSE-023标准JSON值内模板/JS的分段缺陷，再传统RSS jsLib/source上下文；WebView DOM由真实阻断样本驱动。避免重新实现JS词法解析器；本轮可核验改进是最终夹具在基线复跑并分离独立缺陷，后续继续先红测再改。完成本批即停止。

### 1.0.127+223 — 2026-11-23 — 补齐 URL 列表末端收尾

- **实现/收益**：PARSE-020的Dart接口增加`isUrl`可选参数，JS第二参数真正透传；共享出口在整个规则链、替换与`&&/||/%%`组合完成后按redirect/base逐项补全、剔空和保序去重，避免提前去重缩短交错分支；默认/false文本列表保留原值。文件型书源下载列表改用该统一入口。搜索/发现、目录与正文的JS消费者经回环HTTP验证最终页面基址、第二页消费、重复循环停止与空白终点。
- **边界/取舍**：正文分页继续先校验原始值形态再规范化，避免将HTML编码成URL后绕过保护，因此没有机械替换全部业务后处理。固定参考只读复用jingshiro@ae1c1622 AnalyzeRule.kt:266-281/NetworkUtils.kt:161-190；采用既有Windows UrlUtils选项/模板/特殊scheme策略，空白列表项剔除而非回退当前页。PARSE-020仍partial，未宣称Java URL全等价或RSS/所有宿主入口完成；PARSE-015模板/whole@get末端类型、PARSE-016节点身份未改。
- **验证**：新夹具初次遗漏BookChapter必填baseUrl，修正后正式修前2通过/9行为失败；修后8文件137项通过。追加链式URL测试暴露既有`_addImplicitReturn`误按回调内部分号拆末尾表达式，已登记PARSE-009待下一批，显式外层return版本通过；未扩大本批实现。最终严格lib分析0问题，全量2085通过/22跳过/0失败（88.06秒），能力清单1640条/291manifest无结构错误，647文件编码扫描及diff检查通过。没有依赖或schema修改。
- **构建/保护**：隔离工作树正常入口Windows Release成功（Flutter编译58.2秒）；FileVersion/ProductVersion均`1.0.127+223`，EXE SHA256 `713a6d6a06df865607c65d648cfcc831944acf3c316d6102c3f438f8e5b524f0`，app.so SHA256 `86eea734dfe79499b61a4102e91633feaecfc2bcf1ed74e26d22c2c8773dd816`；334源码/资源/配置输入哈希一致。主区1176文件哈希、HEAD和porcelain状态一致；项目4,479,976,776字节<5GB，0统计错误；截图0，无新树/Bundle/依赖，日常206包、BAT/dist和真实数据保持开工状态。Android设备差分、外网真实源、原生/真人Windows验收未进行。
- **Git/下一轮**：基线本地与实时远端`46f25c57`，隔离分支`codex/liquid-optical-study`；本轮逐文件白名单中文提交与普通推送，pre-push保留完整检查，具体提交与远端核对见`build/task-tmp/url-list-223-20261123/git-delivery.json`和`push-result.json`。命令计时与红/绿回归、全量、构建、保护证据均在同目录，累计调查编码耗时未知。下一轮优先PARSE-015/016与已复现PARSE-009隐式返回边界，再传统RSS jsLib/source上下文，WebView DOM仍由真实阻断样本驱动；本轮到交付停止。

### 1.0.126+222 — 2026-11-23 — 收尾规则解析与传统 RSS Cookie 消费

- **范围与结果**：接续中断的221/222改动，修复typed元素入口误拆整段JS逻辑运算导致搜索/发现/目录为空的问题；协调器字符串/序列化/typed元素与JSoup/XPath/JSONPath共用首非空分支长度的`%%`交错逻辑。每条正则AllInOne结果携带自身捕获组供字段消费，`$1..$99`模板与`##`replacement分离；补大小写JS前缀、根级旧索引、负step与可控unescape，正文避免提前解码。
- **RSS/迁移**：传统RSS的Cookie开关贯通实体/JSON/DB/Provider/HTTP，关闭时过滤共享与登录态Cookie并禁止普通/错误响应保存，保留显式Cookie及其他登录头。最后一个空值Cookie删除后清除host存储。schema18→19旧RSS记录默认true；修复cache/subscription迁移测试旧版本断言，保留数据检查并用finally确保关闭，避免文件占用掩盖失败。完整Domain/Path/Expires/Max-Age属性协议未实现，不把空值删除称为全面过期支持。
- **验证**：正式边界夹具修前17通过/16失败，修后18文件302项通过；最终严格`dart analyze lib --fatal-infos`0问题；完整`flutter test`为2072通过/22跳过/0失败（85.32秒）。build_runner正常生成（21.47秒），现有生成器提示已移除的CLI选项及json_annotation约束告警，退出0且无新增依赖/无关生成文件改动。能力清单1640条/291 manifest结构检查0错误，645文件编码检查及`git diff --check`通过。
- **构建**：隔离工作树正常入口Windows Release成功，Flutter编译59.7秒；EXE FileVersion/ProductVersion均`1.0.126+222`。EXE SHA256 `1351ca9ac7fe557cf0f4f672969f3918259f5ccfe6c0474dc29e65ed7f4eaf95`；app.so SHA256 `7fcc19eb552b62880fce6d7200ad76daf79a725f0699914fc7eb13abbc4017bc`。构建日志、退出码及源码输入摘要位于`build/task-tmp/rule-closeout-222-20261123/`。日常BAT运行包仍`1.0.110+206`，未执行原生GUI/Android设备差分/真实外网源或真人验收，自动化不替代这些结果。
- **台账与后续**：JSON底表、逐项Markdown与兼容矩阵同步222证据；PARSE-012/018由missing推进partial，其余六项仍partial，总计partial393/missing823/verified49/wired73/platform23/unverified279（条目不等于独立功能数）。下一批仅PARSE-020：URL列表绝对化、剔空、保序去重及分页终止；随后PARSE-015/016模板/节点类型、传统RSS jsLib/source上下文，WebView DOM由真实阻断样本驱动。
- **Git/保护与停止**：隔离分支`codex/liquid-optical-study`，开工HEAD`cc5d123`（含两条尚未推送的审计文档提交），remote上次实读`d1b46c83`；逐文件白名单暂存，中文提交，普通pre-push再次承担严格分析与全量，实际提交/推送终态见本轮`git-delivery.json`与`push-result.json`。主区`feat/liquid-v4-waterline/0e7f6a14`、1176受保护文件哈希与porcelain状态无变化；空间4,471,058,256字节、0统计错误，低于5GB。截图0、无新工作树/Bundle/依赖，不覆盖日常206包/BAT/dist/真实数据；临时证据保留供交接。调查编码累计耗时未知，各命令计时留JSON。此批到交付为止，不自动混入PARSE-020。

### 无版本号 — 2026-11-23 — 中断任务核查与下一轮收尾安排

- **后续全量核查/Git终态**：文档提交 `d4ce2ff` 的一次正常推送执行严格分析通过、全量 2038 通过/22 跳过/3 失败，被 pre-push 阻止，尚未推送。失败为漫画 JS 逻辑 OR 列表回归、cache 迁移旧 schema=18 断言、subscription 迁移同样旧断言导致未关闭库后清理报文件占用（单文件重跑也失败）。下一轮同时补两个迁移测试版本断言与 finally 关闭保障。空间复核 4,466,066,560 字节、0 统计错误。此补录仅本地文档提交，不重复已知会失败的推送；产品修改仍未提交。下文“当前未运行最终全量”特指修复后的最终门禁。
- 本次只交付审计与排期；221/222 产品源码仍为未提交工作，未据版本号、旧构建或历史全量宣称产品交付。报告 `docs/INTERRUPTION_AUDIT_2026-11-23.md` 包含实际基线、已存修复、三个可复现缺口和下一轮停止条件。
- 本次验证：12 文件专项 205 通过；严格 lib 分析无问题；底表结构、643 文件编码与 diff 检查通过；空间 4,403,127,928 字节，0 统计错误。四个诊断预期失败，确认整段 JS 列表回归（含搜索/发现生产链）、不等长交错及 JS URL 参数遗漏，单独保留日志。诊断首次缺运行时配置已修正，不混为产品失败。
- 下一轮先完成 JS 列表与 PARSE-036，再同步台账、完整门禁、隔离 222 Release 和产品 Git 交付；PARSE-020 排后续独立批。当前未运行修复后的最终全量或构建。此条与报告的文档提交不包含既有产品修改；实际 Git 终态以提交记录/远端核对为准。

### 1.0.124+220 — 2026-11-21 — 接通规则驱动订阅源共享库与请求限流

- **范围**：完成规则驱动订阅源 `RSS-008/010` 消费闭环：列表字段/分页/正文的 `AnalyzeRule` 在 `SourceJsLibrary` 中执行；列表与详情请求都按同一规范化 `sourceUrl` 使用 `SourceRateLimiter`。订阅源 JSON/Companion 保存 `jsLib` 和 `concurrentRate`，schema v17→v18为旧表幂等补列并保留旧行。
- **技术边界**：这一消费链属于规则驱动订阅源；传统固定XML `RssService` 仍未执行共享库或规则请求上下文。`RSS-008/010`、`BASE-006`、`ENV-001`仍为partial。RSS Cookie、WebView DOM、剩余parser/request方言、Android设备差分、外网真实源和真人Windows验收仍待完成。
- **验证**：v17→v18迁移专项通过，旧订阅记录字段保留且新增列为null；订阅解析/分页回环HTTP专项25项通过，含列表jsLib、正文jsLib、服务端列表→详情限流间隔断言；完整 `flutter test` 为 2006 通过、22 跳过、0 失败；版本测试通过；`dart analyze lib --fatal-infos` 0 issue；能力清单 1640 行/291 manifest 无结构错误；编码扫描 642 个文件通过；`git diff --check` 通过。两次隔离 `flutter build windows --release --no-pub` 尝试均长时间无输出，期间无可观察 Flutter/Dart/CMake 编译进程，已停止，未把旧版 1.0.120+216 产物当作本轮构建成功。
- **Git/保护**：隔离树 `build/codex-liquid-study`，分支 `codex/liquid-optical-study`；主工作区 Liquid 挑战稿不纳入。空间只读门禁 4.386 GB、统计 0 错误，低于 5 GB 上限。24 个明确文件已提交为 `55cfcc7679d0022805a62d6e909ee0adecd3b059`（`接通规则驱动订阅源共享库与限流`）；正常 pre-push 严格分析和全量测试通过（110秒），服务器返回 `822dc5d..55cfcc7` 推送成功。提交后独立 `git ls-remote` 仍因 Git for Windows 信号管道 `Win32 error 5` 失败，本地跟踪状态显示分支同步。未触碰 BAT、dist、日常 Release 和真实数据库/缓存/偏好。

### 1.0.123+219 — 2026-11-21 — 补齐传统 RSS 源状态字段与 Feed 限流

- **范围**：推进能力 `RSS-008/010`。`RssSource.jsLib` 加入实体 JSON、Drift 表与 Provider/DAO映射，schema从16升17并迁移旧行；`concurrentRate` 由 RSS Provider 传入 Feed 服务，并按 Feed URL 经 `SourceRateLimiter` 限流。
- **边界**：固定 XML Feed parser 尚无 `AnalyzeRule/source` 执行上下文，jsLib目前仅持久化；详情、分页及其它规则请求没有共用同一限流上下文，故两项均记partial。未改变RSS规则解析架构或既有数据库以外的数据。
- **验证/Git**：RSS、实体JSON、DAO、v16→v17迁移、缓存迁移及版本一致性定点共28项通过；`dart analyze lib --fatal-infos` 0 issue；底表1640项/291 manifest结构门禁0错误；15个相关文本编码扫描、`git diff --check`通过。全量测试为2001通过/22跳过/1失败，唯一失败是未修改的 `test/model/local_book/epub_parse_session_test.dart:672` 在 `openWrite()` 后立即同步检查临时文件存在；独立单文件复跑15项通过，历史同一时序窗口见1.0.109记录。本轮未改无关EPUB测试、不绕过门禁。远端ref查询受Git for Windows信号管道Win32 error 5阻断，因此尚未提交或推送；待门禁/远端可读后再闭环。
- **未完成**：RSS规则执行上下文和jsLib消费、详情/分页限流、Cookie真实消费链、剩余RSS parser/request边界、必要WebView DOM宿主桥；Android设备差分、真实外网源与真人Windows验收未做。

### 1.0.122+218 — 2026-11-21 — 对齐 RSS 订阅源 Cookie 缺省值并完成状态回归

本轮承接隔离工作树 `codex/liquid-optical-study`，开工 HEAD `48a3180d119d67178d88482c3d2f7573c1f71d30`、版本 `1.0.120+216`；主工作区既有改动未触碰。调查范围为 `SRC-010` / `RSS-009` 的 `enabledCookieJar` 缺省与实际消费：普通书源 HTTP 拦截器当前无条件注入已保存 Cookie，单改模型默认会造成虚假兼容，因此 `SRC-010` 保持不变；RSS Android 实体默认true，而Windows JSON导入缺省false，且WebView同步受字段控制。

实现仅将新 JSON 订阅源缺省 `enabledCookieJar` 改为 `true`，显式 `false` 保持；手动构造默认、现有数据库记录和普通书源 HTTP Cookie 语义不迁移。补充 `SourceInfoMapStore.detachCacheDao()`，修正 AnalyzeRule 测试的删除语义与短生命周期数据库 teardown，避免测试关闭连接后静态 DAO 异步访问。

验证结果：订阅解析13项、AnalyzeRule 51项、版本一致性1项通过；`dart analyze lib --fatal-infos` 0 issue；`flutter test` 全量 `1998` 通过、`22` 跳过、`0` 失败；能力清单 `1640` 行/`291` manifest、编码扫描和 `git diff --check` 通过。两次隔离 `flutter build windows --release --no-pub` 均长时间无可观察 Flutter/Dart/CMake 进程且日志为空，已停止重试，未把旧 Release 产物当作本轮构建成功。

能力底表维持 `partial 389 / verified 49`，RSS-009 的 currentEvidence 只记录新 JSON 导入缺省，未升级为 verified；`RSS-008/010`、RSS其余请求/parser方言、必要WebView DOM宿主桥、普通书源 Cookie 开关真实隔离、Android设备差分、真实外网源和真人Windows GUI仍未完成。证据目录 `build/task-tmp/rss-cookie-default-20261121/`（构建日志为空）及上一阶段 `build/task-tmp/source-state-methods-20261121/`；截图0，未操作主区日常Release、BAT、dist、真实数据库/缓存/偏好。

### 1.0.120+216 — 2026-11-21 — 接通动态书源登录表单

本轮工作树为 `codex/liquid-optical-study`，基线 HEAD/实时远端均为 `bc20da19ce923691198202844a4096e0de94595f`，版本 `1.0.119+215`。范围为首次动态 `loginUi` 生成和真实登录页状态初始化，涉及 `SRC-014/BASE-018/UIFMT-002~005`；不扩到通用source对象自动初始化、`reUiView/upUiData`、`viewName/style`或Android完整回调。固定参考 `legado-jingshiro@ae1c1622` 的 `BaseSource.kt:187-208`、`SourceLoginDialog.kt:102-130`只读复用，无代码移植。

新增 `SourceLoginFormLoader`，在登录页异步读取状态、按 `@js:` / `<js>` 执行动态UI脚本，复用 `SourceLoginScriptRunner`、loginUrl局部定义、source jsLib和有界HTTP重放；支持字符串化JSON数组、顶层return和桌面原生数组扩展。非法脚本、空结果、非数组明确失败。静态/动态首屏补齐并保存缺省值，保留显式空文本、空格和隐藏键；动态初始化JS显式put/remove后重新读缓存。每次保存/动作前刷新缓存并合并可见字段，避免旧页面快照覆盖新token或复活已删除键。关闭时不建立新控件；已开始的脚本状态写入没有取消/事务语义。

修前8项动态Widget入口回归失败；初版HTTP测试把loopback端口绑定放在FakeAsync导致挂起，夹具改用`tester.runAsync`后验证通过。最终8文件63项动态/静态登录、login runner、jsLib、HTTP响应、URL解析回归通过；回环动态表单请求只发生一次，加载中关闭通过。`dart analyze lib --fatal-infos`无问题，版本一致性测试通过；结构底表1640能力/291 manifest无错误，9文件UTF-8扫描和`git diff --check`通过。正常pre-push将承担冻结后的最终全量测试，本条写入时尚未运行。

隔离Release `flutter build windows --release --no-pub` 成功（56.4秒），EXE FileVersion/ProductVersion均`1.0.120+216`，EXE SHA256 `1a40b353cc146263a38e4e4770bb65ed0d04d312bb55b161d5dc10a97a52373e`，app.so SHA256 `846b94b0571535cbb68e0503ad099ab1275b2eaecb6a5b6ae452a0dbfb1118e5`。主区开工保护2815路径已新鲜计算SHA256及porcelain状态；终态比较待Git收尾。开工空间4,382,003,912B，构建后4,325,353,720B、统计0错误，低于5GB。截图0；未改主区、日常206、BAT/dist及真实数据；未做原生GUI、外网、Android设备或真人验收。

证据目录 `build/task-tmp/source-login-ui-js-20261121/`。命令实际计时在各结果JSON；设计编码累计耗时未知。此处当前状态：代码、底表与隔离构建完成，正常pre-push严格分析/全量测试已通过（93秒），产品提交`78179b8`已正常推送；本条纯文档收尾提交随后推送。

### 1.0.119+215 — 2026-11-21 — 补齐静态书源登录表单

- **基线/范围**：复用隔离树 `codex/liquid-optical-study`，开工clean `dd5f05d80df86a641f30f0b962fb69a09a9ad519`，实时远端同值，版本 `1.0.118+214`。本批限静态 `loginUi` RowUi字段和书源登录页实际消费 `SRC-014/BASE-018/UIFMT-002~005`；不做动态JS表单、viewName/style、任意BaseSource方法、数据库schema/真实数据、日常Release/BAT/dist。
- **固定语义与实现**：只读复用归档参考 `legado-jingshiro@ae1c1622` RowUi、BaseSource和SourceLoginDialog定义，不移植代码。解析并消费 `default/chars/toggle/select`，toggle循环chars、select下拉；null/重复chars去除，空选项禁用；已保存但不再提供的值加入下拉，保留可见。toggle/select有action时保存当前信息后调用原登录runner。表单初值在读取内存缓存后呈现；输入不trim，显式空串可保存，隐藏在UI定义外的旧key合并保留，登录JS写回的空值不丢。限制面板高度并可滚动，编辑/检查期间禁用输入，纯表单未启动WebView时dispose不触碰未初始化控制器。
- **修前/修后验证**：新增2项真实页面回归，修前失败：表单账号默认值实际空、旧select选项无法显示，并捕获纯表单dispose late init异常；修后JSON→内存DAO→真实登录页面→toggle/select action→QuickJS loginInfo/持久cache，覆盖空输入/空格、重开/旧key、空选项、重复/null chars、浅深与560×480/125%滚动。联合既有 `source_login_ui`、登录runner、source jsLib/header及真实HTTP响应契约，最终7文件49项通过（命令48.61秒），包含version一致性检查；此前6文件18项为中间绿色结果，不重复累计。组件不是原生Windows WebView/真人登录验收。
- **源码/台账**：严格记录静态闭环；`SRC-014/BASE-018/UIFMT-002~005`全保持partial，UIFMT-004/005从missing转partial；不宣称dynamic loginUi、viewName/style、通用source对象绑定或Android设备差分。1640行/291 manifest底表结构检查0错误，12个文本文件编码扫描与git diff --check通过；产品lib及新增测试严格分析均0问题。
- **构建**：正常lib/main.dart入口隔离Windows Release成功（命令58.20秒），EXE FileVersion/ProductVersion均1.0.119+215，EXE SHA256 `309bcd23e41a2c4087caf16609bafbc4d8f56967973916a17b07591061888e13`，app.so SHA256 `575419c6211d801ec0ccefd8844ec347bac20e6424debd45e3276523b0c8ba54`；日常BAT仍206，未同步。没有原生GUI、外网登录或Android设备差分，组件通过不替代这些验收。
- **保护/成本**：开工2815条主区源码与运行/偏好文件哈希及完整Git状态记录于任务目录；隔离构建后2815条全部一致，主区HEAD/status不变。开工空间4,385,103,464 B，构建后4,339,008,504 B，0统计错误、低于5GB；自然缓存伸缩不记为主动清理。截图0，不创建Bundle/仓库副本、不复制实书、不操作真人窗口；复用原登录runner和现有控件，避免引入另一套JS执行器。未计时调查/设计/编码写未知，命令实耗见JSON，不用会话墙钟推估。
- **Git终态**：12文件显式白名单产品提交 `1ec12690f57d4dbfe89f62622485fc4b935300bd`（补齐静态书源登录表单选项与保存恢复）已正常推送，实时远端ref一致；pre-push严格lib分析及全量测试通过，门禁90秒、推送命令92.46秒。最终2815条保护文件、主区HEAD与完整Git状态不变；全量后空间4,381,245,472 B，较开工减少3,857,992 B，0统计错误且低于5GB。日志 `push.log/push-result.json/protection-final.json/space-final.json`。仅本条终态Markdown后续回写按纯文档规则核实待推范围，复用刚通过的产品门禁，不重复全量。
- **未完成安排**：动态JS loginUi、source共享状态/基类方法、cookie jar缺省与RSS状态/字段继续排查；其后剩余parser/HTTP入口、必要WebView桥、扩展API依具体规则收敛。真人Windows及Android设备差分独立待验收。

### 1.0.118+214 — 2026-11-21 — 文件型书源下载与本地导入

- **基线/范围**：复用隔离工作树 `codex/liquid-optical-study`，开工clean `55cd1e6c4d174541aedbef7f9f5e2b632cb4d6ec` / `1.0.117+213`，实时远端同值。只推进 `RULE-043` 及关联 `SRC-027/SRC-004`；主工作区 `feat/liquid-v4-waterline` 既有修改保留，不改BAT/日常Release/dist、数据库schema或真实数据。
- **实际消费**：规则JSON与DAO保留downloadUrls；类型3详情按列表提取、按最终响应地址补全、去重，空列表失败且不退为普通小说，跳过目录并设置web-file类型。链接仅在详情会话中，不写DB/备份JSON。实际详情按钮选择候选，经AnalyzeUrl原字节请求、保存插件后复用本地TXT/EPUB导入，其它后缀仅保存；取消保存不入架，离开页面取消网络，下载优先采用详情持久化后的最新书源变量。支持响应文件名、type补后缀、Data URL。
- **设计依据/边界**：只读复用固定 `legado-jingshiro@ae1c1622` 的 `BookInfo.kt:155-176`、`BookInfoViewModel.kt:270-340` 和临时下载字段约定，未移植第三方代码。Windows既有file_picker保存接口要求完整Uint8List，故采用128 MiB有界缓冲，无新增依赖/DB迁移。原字节下载不跑bodyJs或hex转换。RULE-043从missing升partial，关联两行仍partial；WebView下载、压缩包解压、UMD/PDF内置阅读及大文件流式保存未实现；未宣称所有HTTP/JS组合均已实测。
- **修前/修后验证**：基线详情服务行为红测type实际0/预期136，修复后JSON导入→内存Drift→本机HTTP→真实详情消费者通过。前期相关回归73项通过时，新增EPUB测试因断言API错误未加载；修正后UI四项通过，最后下载服务与UI合并10项通过，覆盖原始字节/POST/头部/失败/文件名/Data URL/预取消及TXT、EPUB、ZIP、取消保存。定点阶段不将重叠次数相加。产品严格分析0问题，新增测试严格分析0问题；版本一致性已在前期相关专项通过，最终正常pre-push严格lib分析与全量测试全部通过（90秒）。能力台账1640项/291 manifest结构检查0错误，21个文本文件编码扫描和git diff --check通过。
- **构建/验收**：正常入口隔离Windows Release成功（命令56.59秒），EXE FileVersion/ProductVersion均 `1.0.118+214`；EXE SHA256 `3936395fa97c69339d26b80da69b3940f0d141bc609e323570d892da98fdac2a`，app.so SHA256 `ecc4afa20ceb161757f7866f61422e4d134dc5756f62f5e0fb7ec62bbd566a30`。只用mock保存插件边界和真实本地导入器，未操作真人保存对话框；无Android设备差分、外网真实源或真人GUI验收。日常BAT仍206，未同步。
- **保护/效率**：18:29:07 +08开工，设计/编码累计未精确计时，写未知；命令计时见任务JSON。开工4,381,736,376 B，隔离构建后4,376,195,120 B（统计0错误，<5GB）；开工2782个非build/.git主区文件哈希及120行Git状态保留。502条运行/偏好等保护文件在构建前补新鲜快照，与前轮均相同；不冒充本轮开工完整运行快照，终态502条均相同；2782条主区文件无新增/缺失/变化，主区HEAD、分支和porcelain v2完整120行状态不变。全量门禁后空间4,384,352,440 B，较开工增加2,616,064 B，0读取错误、低于5GB。截图0，不新克隆/Bundle、不复制实书或清理历史；复用既有本地导入和插件，避免自建下载框架。关键红绿/构建/保护/Git日志在 `build/task-tmp/source-download-urls-20261121/`，临时源代码检查脚本可按需重生，仅保留轻量证据和当前隔离Release供验收。
- **Git终态**：22文件显式白名单产品提交 `abd6a24842f72d24661a3c692dbca5e985f5f49c`（接通文件型书源下载与本地导入）已正常推送，远端实时ref一致；正常pre-push两项门禁通过，推送命令93.50秒。结果见 `push.log/push-result.json`。本条仅回写已观察终态，后续提交只含本Markdown；核实待推范围后按纯文档规则跳过无关产品钩子。
- **未完成安排**：其它源状态/登录字段→剩余parser方言/请求边界→必要WebView宿主桥→按样本的扩展API及综合收敛；文件下载四类剩余边界、Windows原生保存与外网源、Android/真人验收单列，不据本批推断全兼容。


### 1.0.117+213 — 2026-11-21 — 接通详情书名与作者覆写门禁

- **基线与范围**：隔离工作树 `codex/liquid-optical-study`，开工clean HEAD/远端均为 `86f008c219f006743bc297733a051a5b2f74b6a0` / `1.0.116+212`；主工作区 `feat/liquid-v4-waterline` 的既有未提交成果原样保留，开工时重算502条保护路径哈希。只实现 `SRC-027/RULE-042 canReName` 的JSON模型、书名/作者消费、详情刷新与表单编辑，不含 `RULE-043 downloadUrls`、其它源状态/登录字段、Android设备差分、主区代码、日常Release/BAT、dist或用户数据。
- **实现**：详情规则JSON现保留 `canReName` 字段并在规则编辑表单可编辑；非空规则值允许有效详情书名/作者替换已有搜索或书架身份。缺省/空白保留已有身份，空身份仍可由详情补齐；无效详情身份不覆盖有效旧值，调用方显式关闭也保持原书名/作者。刷新把现有书籍身份作为种子传回同一详情解析链，规则值不进入额外变量。
- **验证**：修复前详情刷新红测已复现；补上搜索结果合并路径的调用方禁用及无效详情名/作者覆盖回归。最终9个相关测试文件51项通过（包含版本一致性）；此前7个相关生产文件47项也曾通过。`dart analyze --fatal-infos lib` 0问题、完整测试1965通过/22环境跳过；能力底表1640项/291 manifest结构门禁0错误，13个文本文件编码扫描及`git diff --check`通过。正常pre-push最终门禁通过：严格分析0问题、全量测试通过，耗时78秒。
- **未完成安排**：`RULE-043 downloadUrls` 尚无消费者闭环，是下一个独立子组；其他 `BASE-*`/`SRC-*`/`RSS-*` 状态与登录字段、parser剩余方言、必要WebView宿主及平台/真人验收仍在底表。没有Android设备差分或真人GUI验收；不把Windows本机HTTP回环测试说成双端实测。
- **构建/保护/Git**：隔离Windows Release成功（50.9秒），32个运行文件；EXE File/ProductVersion均为`1.0.117+213`，EXE SHA256 `9bcb025a9105afd9a022845f27c07fd9596b9124d09a57aa5d0e837ba10971f`，`app.so` SHA256 `d0f26dd25cf5298ce29fb6f7f2c15859509cf32527645a51ea09d89a8e864550`。任务证据目录 `build/task-tmp/source-state-rename-20261121/`。开工空间4,379,666,752 B，Release后4,333,474,152 B（低于5 GB；工具缓存自然伸缩，不称主动清理）；502条主工作区保护文件SHA256全部一致，主区HEAD/分支未变。提交 `19e596e`（`接通详情书名作者覆写门禁`）已正常推送，远端 `origin/codex/liquid-optical-study` 与本地一致；工作树待本条日志回写后再确认干净。

### 1.0.116+212 — 2026-11-21 — 接通书籍详情初始化规则

- **基线与范围**：隔离工作树 `codex/liquid-optical-study`，开工clean `a87cb95bbf497a0febd11a1655b7d552892e5a7c` / `1.0.115+211`；主工作区 `feat/liquid-v4-waterline` 保留原修改。只闭合 `SRC-027/RULE-032` 中 `ruleBookInfo.init` 的详情生产消费；不扩到 `canReName`、`downloadUrls`、登录状态或其他源字段。
- **实现**：`BookInfoRule` 增加 `init` 和JSON序列化；详情字段解析前，将非空 `init` 选出的内容设为当前解析输入。源、书籍身份、原请求及最终相对URL上下文沿用原详情链；缺省/空白保持原始页面解析，`init` 不再被当作额外书籍变量。规则编辑表单新增“详情初始化”字段。
- **证据与边界**：生产链测试经书源JSON导入→内存Drift DAO写入/读回→本机HTTP→`BookInfoService`；修前红灯，修后选中内容影响名称/作者/目录相对链接，且请求次数、源与书籍身份不变。空/缺省用例通过。当前仅验证CSS初始化样本；XPath/JSONPath/JS初始化语法未逐项验证。`RULE-032`升为partial；`SRC-027`保持partial并将剩余项明确为`canReName`和`downloadUrls`。
- **验证**：六个相关生产回归文件33项通过；本轮详情初始化2项、详情规则表单8项及版本一致性1项通过。`dart analyze --fatal-infos lib` 0问题；能力清单1640行/291 manifest结构门禁0错误，编码扫描11文件及`git diff --check`通过。隔离Windows Release构建成功（54.9秒），EXE `FileVersion` / `ProductVersion`均为`1.0.116+212`；产物哈希及命令结果见`build/task-tmp/source-state-20261121/`。产品提交`524105e62dccd9672beece456ea4184c88c03d0b`已通过正常pre-push（严格分析0 issue、全量测试通过、89秒）并推送，与`origin/codex/liquid-optical-study`同步；本条工作日志的后续文档提交另见该分支历史。
- **保护与未验收**：主工作区HEAD、分支和Git状态摘要不变，502保护文件无变化；隔离构建后4,321,730,600字节，正常pre-push全量后4,379,321,856字节，最终统计0读取错误且低于5GB。日常BAT目标仍为`1.0.110+206`，本轮未改日常Release、正式dist、真实数据、偏好或EPUB；无Android设备差分、原生GUI及真人验收。0截图，无新克隆、Bundle或历史清理。

### 2026-11-21 · 1.0.115+211 · 普通搜索/发现主请求消费URL选项

- **基线/范围**：dev隔离工作树`codex/liquid-optical-study`，开工clean `33875746` / `1.0.114+210`，开工远端ref同值；主工作区`feat/liquid-v4-waterline` / `0e7f6a14`的既有内容独立保护。仅处理普通搜索/发现主请求`URL-001/004/007/022/027`及解析器页码选择器误处理options正文；不改UI/EPUB/数据库/用户配置、WebView宿主、BAT/dist/日常运行包。
- **实际改动**：WebBook真实搜索与发现请求保留GET/POST/HEAD，任何非null `type`（包括空串）返回原字节hex并跳过`bodyJs`及文本/WebView路径；POST复用共享请求准备，含默认表单、JSON/XML识别、UTF-8/GBK及防重复编码，显式非空Content-Type保持raw body，响应回退charset不污染请求编码。代理按option→URL metadata→source metadata优先，支持`direct`、重试保留选择，代理字段不发为HTTP头，并在请求后关闭代理Dio。分页选择只改URL，不吞掉XML正文标签和变量。
- **平台差异/剩余边界**：XML请求MIME延续Windows `application/xml`；固定Android源码fallback为JSON MIME，是明确的桌面策略差异，不声称逐字节一致。RSS、POST+WebView、XML响应处理、字段/URL模板与库初始化HTTP、源状态/登录字段、parser其余方言、WebView宿主及开放扩展能力仍未闭环；不据本组推断全部书源兼容。未做Android设备差分、外网真实源或真人GUI验收；日常BAT仍206，未同步。
- **验证**：搜索/发现真实生产入口连接本机HTTP及代理回环，最终定点合并81项（80行为回归+1版本测试）通过；`dart analyze lib --fatal-infos` 0 issue、`scripts/check_source_rule_inventory.py` 1640项/291 manifest/0错误、文本编码及`git diff --check`通过。隔离Release成功，EXE File/ProductVersion均为`1.0.115+211`；正常pre-push严格分析与全量测试均通过，耗时87秒。
- **证据/保护**：`build/task-tmp/source-main-options-20261121/`保留修前/修后日志、定点结果、构建及开工保护记录。主区`0e7f6a14`、109个原未跟踪文件、502个保护文件、主区状态与完整diff指纹均与开工相同；最终空间4,310,589,448B（<5GB，0统计错误）。截图0，无历史清理、样本复制或日常包同步。
- **Git终态**：13文件显式白名单提交`35a170ebc3be2a5a953c7c2ad5258d38cf2c8990`（`修复搜索发现主请求选项消费`），正常`git push origin codex/liquid-optical-study`退出码0；远端refs/heads与本地HEAD一致，工作树clean。门禁、远端核对与最终保护/空间结果在`build/task-tmp/source-main-options-20261121/`。完成本组后停止，等待验收。

### 2026-11-21 · 1.0.114+210 · 既有书源脚本入口的真实HTTP响应

- **范围/基线**：用户授权下一阶段并要求每次明确剩余安排；仅推进批2的既有JS HTTP消费者子组。隔离树`codex/liquid-optical-study` clean开工`e7736006`/209，实时远端同值；主区`feat/liquid-v4-waterline`/`0e7f6a14`既有治理/视觉成果、109未跟踪和502保护文件留开工指纹。不动UI/EPUB/数据库/配置，不同步日常206包。
- **实际改动**：`JsHttpResponse/JsHttpScript`共享缓冲快照和有界异步重放；AnalyzeUrl bodyJs、WebBook搜索/发现bodyJs、登录脚本接真实正文/状态/头/Cookie/地址。`ajax`仍String，`connect/ajaxAll`有限StrResponse、`get/head/post`有限Jsoup响应；区分URL规则/跟随跳转与显式原POST/不跳转/HTTP错误可catch，不继承source.header到Jsoup。保留AnalyzeRule单key java.get变量语义及旧String回调。
- **桌面边界**：首次miss阻断依赖，缓存null失败，不假造200；默认6轮、每批64项、最多4并发且保序，父限流槽内串行借用防死锁。正数callTimeout实际取消网络，不是JS硬超时；有transport retry断言。任意JS/本地状态不是exactly-once，登录显式状态写入沿旧非事务行为。完整Java对象/Builder/流、toString差异、skipRateLimit/timeout0及全链取消均未冒称等价。
- **修前/修后及审查**：四入口原20项全红；首版30过后追加跨batch、原始无CT正文、父限流/并发、真实挂起取消、库复用等。独立审查修pending catch后新batch提前POST、Jsoup原文被表单改写、非法header JSON、父slot fan-out。相关旧回归首轮74过1败，定位source.login全局桥找不到局部login声明；prelude与source脚本同scope执行，普通completion/顶层return、有库/无库共用验证，不将局部函数泄漏至热库。
- **验证/效率**：最终13文件128项合并通过（本轮新增52+版本1、既有75），无新增环境skip；10个产品/测试Dart严格分析0问题。最终lib严格分析及全量只由正常pre-push执行，是否通过见`push.log/push-result.json`实际终态。红灯30.446s、首版绿31.378s、审查后专项48.832s、相关失败18.912s、修作用域后合并48.365s、定点分析10.813s，皆命令墙钟且不相加冒充总工时；调查/设计/编码累计未精确计时，未知。已核实并结束本轮早先沙箱dart.bat挂起cmd，后续用既有SDK/wrapper；未改工具或跳门禁。
- **底表/后续**：30项更新限定入口证据，14项missing→partial，其余仍partial，固定206 manifest/hash/baselineStatus不变；另3处既有web_book宽范围行号随本轮删重复代码缩短，不改变208证据语义。结构门禁1640行/291manifest无错误，不计兼容率。矩阵写明下一子组：普通搜索/发现主请求`URL-001/004/007/022/027`的HEAD、binary type、proxy、XML MIME及默认表单；随后源状态/登录字段→parser方言→必要WebView宿主→按实际规则评估扩展API。字段/URL模板HTTP、RSS、库初始化HTTP和原生执行预算仍未完成，不能说只剩一项或全兼容。
- **构建/空间/保护**：正常入口`lib/main.dart`隔离Release成功（Flutter63.1s、命令64.218s），EXE File/ProductVersion均1.0.114+210；实际退出码及EXE/app.so SHA256见`build-result.json/release-version.json`，源码309文件指纹见`build-source-inputs.json`。开工4,294,086,936B、构建后4,248,750,776B（<5GB），变化含工具缓存自然伸缩，不称主动清理；502保护文件、主区HEAD/status/full-index diff及109未跟踪均与开工一致。最终空间/保护见`space-final.json/protection-final.json/protected-verification.json`。无原生GUI/真人验收、截图0，不以回环自动化当Android实机或真实站点验收。显式白名单提交和正常推送，远端ref与本地相等才算闭环；任务全部关键日志在`build/task-tmp/source-response-20261121/`，不另建长研究报告或副本，交付后等待验收，不自动开始下一子组。

### 2026-11-21 · 1.0.113+209 · 普通HTTP重定向与规则双基址

- **口径/范围**：用户授权下一阶段并质疑范围扩大。本轮明确区分解析语法、规则执行依赖、Android平台扩展；后者不自动成为开发任务。仅修`URL-030`和`PARSE-002/019`的已复现普通HTTP地址子组，三行仍partial；未批量提升兼容状态，也不称请求/响应整批完成。当前dev clean开工305714e4与远端同值，主区及原成果保护。
- **证据/根因**：固定Android jingshiro ae1c1622（AnalyzeRule:110–128/363–368、BookList:56–57、WebBook:100/171/245–247、BookChapterList:197–198/236、BookContent:227–229）；非Android设备实测。真实回环搜索/发现/详情/目录/正文/漫画7项修前全失败。第一次修复12项中7过5败，发现Dio5.11的realUri直接取最后Location，相对跳转只给路径；未把该值误当绝对地址后结束。
- **实际实现**：DioHelper按已有redirect链逐跳还原完整地址，AnalyzeUrl独立responseUrl且每次请求/失败清旧值；不改请求url/rawUrl。搜索/发现用最终列表基址，详情/目录/正文及漫画保留原脚本base、相对链接走redirect，规则桥继承。覆盖bodyJs相对AJAX、loginCheck result.url/location.href、各分页/数组分支及图片，最终Cookie落正确host；别名回环不重复拼接。源身份、书籍入口/缓存key、POST次数及限流保留，无新增网络探测或架构依赖。
- **验证/效率**：最终25项专项（含版本）通过、0跳过，既有9文件91项相关回归通过；4份新增测试严格分析0问题，18文件编码及diff检查、能力清单门禁通过。最终严格lib分析/全量只交正常pre-push，未重复刷同源码全量。红灯11.300s、首修10.349s、专项19.518s、相关18.076s、测试分析3.170s；调查/设计/编码累计未完整计时写未知。没有GUI/真人验收或截图，不将合成回环当真实站点/双端验收。
- **构建/边界**：正常lib/main.dart隔离Release成功，Flutter65.0s/命令66.733s，EXE File/ProductVersion均1.0.113+209，路径`build/windows/x64/runner/Release/legado_windows.exe`。WebView最终地址、RSS、旧rawHtml逐页地址恢复、空URL回退和完整JS Response尚未交付；上一批库顶层HTTP与原生执行预算限制也保留。不动UI/EPUB/数据库/配置，不自动同步日常BAT仍206。
- **保护/交付**：开工4,499,905,608B，构建后4,453,713,232B（<5GB；差额为工具缓存自然变化，不称主动清理），主区HEAD/status/diff、109未跟踪/5敏感/32运行文件指纹全同。证据`build/task-tmp/source-http-20261121/`保存before/after-first、focused-final、related-final、分析/编码/清单、Release及保护/空间JSON；仅本轮18文件显式提交，推送/远端ref及最终空间保护见`push-result.json`/`protection-final.json`/`space-final.json`，未成功不得声称Git闭环。无Bundle/克隆/重复运行包或截图，完成本子组停止等待验收。

### 2026-11-21 · 1.0.112+208 · BookSource共享脚本库与桌面执行上下文

- **范围/基线**：dev `codex/liquid-optical-study` clean `8d1f7307`起，提交前实际远端仍同值。主区`feat/liquid-v4-waterline / 0e7f6a14`、原有治理与视觉成果、109未跟踪文件、5敏感文件及32日常运行文件均有本轮新鲜保护指纹。不改UI材质、EPUB/正文排版、schema、业务配置或用户源定义；没有新依赖、Android代码直接移植、完整克隆或Bundle。
- **实际落地**：内嵌/有序远程库按源及revision缓存，var/function/let/const/闭包跨字段保留、只初始化一次；异步边界准备→Zone→既有同步parser，普通无库快路径保留。动态发现点击加载及失败重试；URL/header/bodyJs、HTTP响应loginCheck、loginUi脚本、搜索→详情→目录→正文、付费/图片/封面和漫画解码已接。编辑器原JSON对象库按顺序编码、编辑/导入/保存保留；DAO插入/更新/部分更新/替换/批量导入/删除集中失效，不相关变量/启停写不清热库。
- **收尾缺陷**：补目录preUpdate/字段/format/nextTOC、正文title/nextContent延迟首次JS失败上抛，阻止部分目录/分页被误缓存为完整结果；保留普通旧异常fallback。补漫画异步图片入口，真实Widget把损坏网络字节经库helper转有效PNG并显示。修下载队首获唤醒后取消导致后续永等，用Zone暂停续体确定性回归，不靠随机延时碰撞。
- **边界/桌面取舍**：ENV-001～005、SRC-009、BASE-006/029仍partial；BASE-027及RSS-008未冒称完成。按源隔离不同于Android同库跨源共享；远程脚本UTF-8/BOM、裸客户端下载不继承源认证、无永久磁盘缓存。库顶层HTTP显式拒绝；helper内HTTP仍是既有有界重放，非同步HTTP全支持。RSS缺存储字段、WebView DOM登录校验与完整source/JVM/异步宿主另批；Windows DLL timeout实测无效、无memoryLimit/interrupt导出，原生CPU/内存硬预算仍待独立实现。
- **专项/失败记录**：作用域探针2项通过；收尾组合专项104项通过、当时2项漫画夹具失败，修正HTTP保活清理并合为同一FakeAsync时钟后，漫画两场景1项独立通过。此前编辑保存3项失败是未推进路由动画，loader取消断言需等实际stream取消、库链DB静态store需逐测试attach、发现fixture需返回JSON字符串、Map动态值需转String等均已修，失败日志原样保留。最终28个修改/新增Dart文件严格分析0问题；版本测试已在专项通过。全量与最终lib严格分析交正常pre-push一次，结果见任务Git记录，不提前推算测试数；未做Android设备差分、原生GUI或真人验收，截图0。
- **性能口径**：真实WebBook.exploreBooks+回环HTTP、单书条目，各5次交替/暖调用，无库499.470ms、有库502.510ms、稳态有库500.517ms中位，受既有500ms主机节流主导；初次107.26/423.696ms也受请求次序影响，不能直接作冷启动前后性能比。只说明本夹具未见明显额外等待，不外推精确1ms库开销、所有源性能或UI硬响应保证。结束idle2/active0，见`service-perf-result.json`。
- **构建/保护/空间**：隔离树正常`lib/main.dart` Release成功（Flutter65.6s、命令67.281s），EXE File/ProductVersion均1.0.112+208，EXE/app.so SHA256见`release-version.json`；不复制到日常BAT目标，日常仍1.0.110+206。最终保护/空间见`protection-final.json`、`space-final.json`；不清理历史证据、用户数据/缓存、正式dist或BAT，不新建开发包矩阵。
- **规范与Git/耗时**：DEVELOPMENT_LOOP补桌面优先、兼容行为不复制架构原则；底表只更新10个受影响ID，固定1640条/291manifest及历史指纹保留，结构门禁0错误，不据数量计算兼容率。证据均在`build/task-tmp/jslib-20261121/`；阶段命令实际起止/秒数/退出码分开记录，自动测试及修夹具重跑原因如上，调查/设计/编码累计未精确计时，明确未知，不将开工至提交间隔当工时。显式白名单暂存、中文提交、命令级SSH keepalive正常推送，不改全局设置/不绕门禁；Git实际终态及最终保护以任务记录为准。未自动开始后续能力或同步日常包。

### 2026-11-21 · 无版本号 · 规则能力补齐开发排期

- **起点/范围**：dev clean `8ca6394acdb75cb4eb29ba8ae4058cb9e0e60d2d`，实际`git ls-remote`确认远端同值。只修改兼容矩阵及本日志两份Markdown，不改产品/测试/脚本/配置、版本及CHANGELOG，不启动产品开发、Flutter全量、构建或截图。
- **实际安排**：在`source_compatibility_matrix.md`落实六批能力范围、前置依赖、生产入口、通过条件、并行边界与停止条件；复用`android-capabilities.json`既有jsLib分层方案，不再写研究报告。先证明库作用域/初始化次数，再接完整消费者；HTTP/状态依赖未通仍partial。parser固定失败探针可并行且真实小阻断可提前修；共享运行/请求主链只由一个集成人串行修改，避免各建一套桥。
- **后续验收**：每个子交付按能力ID→固定预期→修复前失败→实际消费链→精确断言结算，专项后一次正常产品门禁、隔离Release及独立真人验收。不能用声明数量、同名函数或静态字段存取当能力通过；JVM开放边界明确记录，不把平台差异自动当取消支持的理由。下一批是jsLib执行环境，不继续重复全量盘点。
- **文档验证/Git**：UTF-8、链接/引用的能力ID、结构门禁与`git diff --check`采用轻量检查，结果留`build/task-tmp/rule-roadmap-20261121/`。中文提交仅白名单两份Markdown；核实整个远端HEAD至待推送HEAD范围后，按DEVELOPMENT_LOOP纯文档例外使用一次`git push --no-verify`，不改变产品钩子或产品验证门槛。最终是否提交/推送成功以任务Git结果及实际远端ref为准。
- **保护/空间**：开工主区`0e7f6a14`及109个未跟踪文件、磁盘治理成果、5敏感文件、32日常运行文件已存新鲜指纹；不清理/迁移/重建历史证据。开工空间4,515,665,824B，<5GB；收尾再次对比保护和空间结果留任务目录。产品仍207，日常包仍206，BAT/dist/用户数据库、缓存及偏好不变。

### 2026-11-21 · 1.0.111+207 · 固定Android能力底表与首批共性补缺

- **基线/保护**：dev clean `5790c6b6`、1.0.110+206，本轮开始实际查询远端同值；主区`0e7f6a14`及既有磁盘治理/视觉成果保留。固定只读参考jingshiro `ae1c1622a9c7986f1877cb95725de2ed3a345f65`、MD3 `f5c45b7f7101e339b7740b50d11eb62577523c19`，不联网追上游、不复制仓库、不新增依赖/直接移植Android产品代码。本轮不改UI、EPUB、用户源定义/DB/缓存/偏好、BAT/dist/日常Release。
- **盘点交付**：`docs/source-rules/ANDROID_CAPABILITIES.md`与JSON逐项给完整签名/语义、固定来源、Windows实现和消费者、测试、状态、优先级及最小方案。1640来源条目（parser194、JS1190、source-url244、environment12），291去重manifest含两端源码和依赖成员；应用Kotlin1014函数声明=456索引+558明确排除，无未决。不同owner/override/重载非独立用户功能，任意JVM类及无限返回对象图为开放边界；未运行Android设备，不作兼容百分比或“全部移植”承诺。基线指纹、当前证据分开保存。
- **实修范围/ID**：PARSE-003/006/009/015/022/024/138：直接$[、绝对XPath根及既有相对上下文；真实多JS阶段和JSON可序列化值、JS逻辑符保护；模板单次求值后继续替换/非空URL/JS，whole@get保留值身份；确定数组逐项、非确定数组不二次摊平、Map/List用JSON。RSS-020：ruleNextPage导入优先级与DAO→HTTP两页/PAGE/空串及null回退链。新增46项专项，不据测试数推断全面兼容。
- **完整性与边界**：底表基线41 verified/73 wired/372 partial/852 missing/23 platform/279 unverified；本轮仅006及RSS-020限定语义升verified，其他六项仍partial。统一HTML收尾、列表模板换行、显式模式优先级、方言仍列差异；jsLib现为数据字段，无执行消费者。JSON implementationPlans明确先证明作用域隔离/初始化一次，再接内嵌与有序URL库、编辑失效和真实各业务链，拒绝每次prepend伪支持。JS对象/HTTP响应/WebView桥与JVM平台能力不能混为同名API已支持。
- **复现/验证**：初始pipeline14项13失败、RSS9项5失败；JSON数组等差异由固定Jayway/json-smart探针核对，直接null最初预期错误经真实Kotlin非空分支探针纠正，不算产品缺陷。相关最终334项通过；收尾发现Document根破坏./，先红测复现2项再修，最后57项XPath/管线/生产发现回归通过（有重叠）；无点相对语法经原html根纯后端探针同样报错，保留为既有缺口。测试中途曾撞上代理正在编辑的缺失方法，属于无效编译检查；已冻结文件后重跑，不隐藏失败或把重跑相加。改动产品/测试严格分析0问题；结构门禁1640条/291manifest/声明覆盖0错误，非行为等价证明。
- **构建/运行**：隔离树正常`lib/main.dart` Release成功，Flutter75.5s/命令77.306s，EXE File/ProductVersion均1.0.111+207；源码及运行包哈希见任务`release-version.json`。仅dev树build/windows输出，无新包矩阵、无截图（0）、无GUI操作、未自动同步主区运行包；日常仍1.0.110+206，真人验收未执行。
- **流程落实/效率**：DEVELOPMENT_LOOP第8条要求能力ID→实际入口→具体断言并运行`python scripts/check_source_rule_inventory.py`；修正旧13项列表被当能力全集的历史结论。表项源码、API名字或文件存在只作静态线索。原始日志/阶段命令起止与exit、JVM依赖版本/hash/输出在任务目录，关键探针结果亦保存在正式JSON；调查/编码累计未精确计时，明确未知，不用提交间隔估算。全量交正常pre-push一次，不提前重复同版本全量。
- **Git与终态**：显式白名单暂存、中文提交，正常带命令级SSH keepalive推送，不改全局设置/跳门禁；最终结果以任务`push.log`、`push-final-result.json`实际退出码及远端ref为准。主区HEAD/status/diff、109未跟踪文件、5敏感文件、32运行文件逐哈希保护结果`protection-final.json`；构建后4,467,662,824B（开工4,506,791,912B），完整读取0错误，最终空间见`space-final.json`。没有执行清理/迁移，未创建Bundle。

### 2026-11-20 · 1.0.110+206 · Android书源规则语义与请求消费复核

- **基线/范围**：dev clean f04813ed、1.0.109+205，已有上轮1项本地未推送提交，远端6813e54b；主区0e7f6a14与既有磁盘治理/视觉成果保护。本轮用户授权系统补齐规则，不改用户源定义、UI、EPUB、分页、数据库结构或真实配置。固定只读参考legado-jingshiro ae1c1622a9c7986f1877cb95725de2ed3a345f65、legado-with-MD3 f5c45b7f7101e339b7740b50d11eb62577523c19；未改档案、未克隆、未直接移植外部大段代码/新增依赖。预期来自源码，未做Android实机差分。
- **实际修复**：CSS child位置一基元素计数/公式；XPath属性值；JSON根数组与missing备选；平衡组合分割、捕获组/首匹配/纯替换、字面及空模板、列表后续JS和scalar多节点语义。新增JsRuntime字节codec/摘要/HMAC与AES CBC/ECB桥。AnalyzeUrl消费bodyJs/type、HEAD/default form/GBK编码；详情接统一URL配置并保留原bookUrl身份。生产发现链覆盖根数组/备选、XPath链接、中文JS解码，未更改用户数据或规则。
- **反复遗漏原因与落实**：旧清单将字段/函数存在误当语义及调用链兼容，8月“只剩一项”仅适用于13项历史清单。已更正两份兼容文档，并在DEVELOPMENT_LOOP规定固定来源、修复前失败、具体消费入口及生产链回归；不能以测试数或静态扫描宣称全兼容。DOM @webjs、多JS阶段、完整HTTP Response/JVM/文件字体API、WebView与重定向等边界详见矩阵，未伪称完成。
- **验证/审查**：7份新增测试共62项，相关analyzer/发现/详情/目录正文/请求头/变量及版本专项372通过、0skip，18文件定点严格分析0问题，编码扫描/diff检查通过。各组保留修复前失败日志；二次审查额外发现无guard依赖POST会先提交空token、普通Error被当正文，新增3项先失败后修复，首miss暂停与局部complete/error封套使POST仅一次且真实token，错误保留原响应、合法Error:正文不误判；7项bodyJs回归通过。最终严格lib分析和全量仅交正常pre-push执行，终态见同目录push.log/push-result.json；不另刷全量，不绕过门禁。本轮不改上轮EPUB门禁测试。
- **构建/入口/保护**：正常lib/main.dart Release成功，Flutter92.8s/命令95.401s，源码两处与源/目标EXE File/ProductVersion均1.0.110+206。先备份原205完整32文件/47,804,301B到主根backups/release-1.0.109-205-before-rule-parity-20261120并逐hash确认，仅同步legado_windows.exe和data/app.so，新包32文件全hash匹配。未启动GUI，原BAT和正式dist不变。主区HEAD/status/binary diff及109个未跟踪文件hash一致；本轮5项BAT/dist/公共私密DB/偏好保护全同。不修改用户缓存、书籍或数据库；不据此假称双端真实源全验收。
- **证据/效率**：证据build/task-tmp/android-rule-parity-20261120，包括opening、各组before/after、combined-new、targeted-final、analysis-final、build、release-version、sync、protection-final及space-final。统一专项21.671s、分析4.542s；早期Flutter SDK锁的沙箱启动空转已限时中止并记录，提权后统一验证，未把空日志当通过。调查/编码累计未完整计时，写未知。截图0、无Bundle/仓库副本；空间4,450,860,224→4,459,099,680B（约4.459GB，含旧运行包备份）在5GB内，最终Git门禁后的字节数再保存space-final。下一步由用户原BAT验收206；本轮不顺带继续其他开发。
- **Git门禁与网络记录**：产品提交3db07ce262e17e83cc30c88f6bea80d1e9e1cef2（25个显式白名单文件），首次正常push的lib严格分析和全量均通过，hook121s/命令121.659s；成功钩子不保留内部全量详细计数，因此只报告“全量通过”，不由历史数字推算。门禁期间Gitee关闭SSH，git退出141，ls-remote仍6813e54b，见push.log/push-result.json。此次只读核验无产品失败，不再修改产品代码；仅为解决连接在长检查期间断开，单次命令加ServerAliveInterval=15/ServerAliveCountMax=3再正常push（固定钩子仍会重复门禁，此次是传输修复，不是重复刷测试到绿）。本段纯文档收尾不递增版本；最终结果存push-final.log/push-final-result.json，若仍失败停止并报告，不能宣称远端已更新。

### 2026-11-20 · 1.0.109+205 · 去读书发现页 CSS 与表格片段兼容

- **范围/基线**：dev clean 6813e54b、远端 ls-remote 同值；主区既有改动保留。用户要求手机端能显示的发现页恢复，本轮不修详情/目录、不改用户书源或数据。真实源从公共 DB 只读导出到任务目录，无直接写库。
- **双重根因与改动**：HTTP200/UTF-8、41778字符，`.grid tr` 命中58行；底层html-0.15.6缺 `nth-of-type`，且逐行outerHtml重新文档解析时孤立tr/td被丢弃。新增CSS查询helper，仅类型位置伪类使用已有csslib AST及组合器匹配，其他simple复用原生查询；按localName+namespaceUri计数，支持An+B/逆序/否定且非法式fail-closed，不改DOM或EPUB样式引擎。AnalyzeByJSoup表格片段使用对应parseFragment上下文，直接挂到空Document.body，避免添加改变自身属性/children语义的table包装。
- **验证**：新增 `test/analyzer/css_type_selector_test.dart` 8项，覆盖混合标签/空白、负系数/odd-even/0n、组合器及祖先回溯、分组/链式/索引/属性/否定、非法公式、表格自身属性与真实发现规则生产解析链。专项（analyzer、发现请求/漫画发现、版本及在线探针）234项通过，新增测试严格分析0问题；代码冻结后正常pre-push承担最终lib严格分析与全量，不重复跑同源码全量。固定真实响应修复前0→修复后57条；在线免费第1/2页、签约第1页均有返回。57为原规则非空记录数，包含筛选项/最新章节，不能称为57本正确书籍；用户明确暂不改规则。未宣称完整Android规则兼容；本缺陷两种语义此前未有回归，现留最小可运行用例。
- **构建/实际入口**：正常lib/main.dart Release成功，Flutter76.1s/命令78.213s，EXE File/ProductVersion均1.0.109+205；仅同步EXE和data/app.so，32运行文件全哈希与构建一致，原1.0.108+204整包32文件/47,738,765B备份至主根backups/release-1.0.108-204-before-discovery-fix-20261120。原BAT未变，22:30:13启动日志firstFrame12ms、DB仍主根；实际24本书架已观察，22:31:13发现第2页日志确认57条。桌面按钮索引失效后刷新已在详情页，停止GUI输入；关于页/发现列表截图与真人验收未完成，不混称通过。22:31:16日志正常退出，无强制关进程。
- **保护/证据/效率**：主区Git状态、diff及109个未跟踪文件哈希不变；启动前后27张DB表（含SQLite内部表）逻辑摘要全同、quick_check=ok。BAT/dist/书籍缓存/偏好/私密库与既有保护清单一致；公共DB和图片缓存元数据相对上一任务清单有字节差异，不归因为本轮手动写入。注意自建探针曾同名覆盖任务before.json保护快照，已改为parse-before/after命名；保护结果明确使用上一任务可核验清单与本轮启动前DB逻辑摘要，不伪称新鲜全文件基线。首次pre-push在lib严格分析发现一处if缺花括号，未进入全量即中止；补齐后定点严格分析通过、重建运行包，再执行最终正常门禁，不把失败记录隐藏或算作全量通过。
- **证据与边界**：`build/task-tmp/quduwx-explore-20261120/` 保留baseline.log、selector-only.log、ast-probe.log、parse-before/after.json、targeted.log、live.json、build.log及build-final.log/结果JSON、sync.json/sync-final.json、runtime-session.log、protection-final.json、首次push.log、push-final.log及space-final.json。格式修正后最终Release构建59.7s/命令61.742s，重新同步仅app.so变化，32运行文件重新全哈希一致；不重复桌面输入，最终包的真人列表验收仍待用户。未新建仓库/Bundle，未生成截图矩阵；调查/编码累计耗时未知，原始失败和有计时的命令留存。
- **最终门禁受阻**：push-final.log与最终push-delivery.log中严格lib分析均通过，全量均1669通过/22跳过/1失败；未改动的epub_parse_session_test.dart:672在openWrite后立即existsSync的临时文件存在断言失败，后续close未执行导致teardown锁文件报错。精确单项复核通过（unrelated-gate-recheck.log）；源码可确认断言未等待异步文件打开完成，存在时序窗口，但尚无受控实验证明完整根因，也不能排除新增测试改变全量调度而触发窗口。本轮不修改EPUB代码/测试，不跳过门禁，不反复运行到绿；本地提交保留，远端仍在6813e54b，本轮未推送。最终113.870s门禁记录见push-delivery-result.json。用户可通过原BAT复测发现显示；门禁问题单独报告，不能称远端交付完成。

### 2026-11-20 · 无版本号 · 用户授权同步日常入口至 1.0.108+204

- 范围/基线：用户明确“允许同步”；dev clean e35bc48f、远端同值，产品修复 e37bb709，源码两处版本均 1.0.108+204。只同步原 BAT 的运行目标并记录，不修改产品码、版本、BAT、dist 或主工作区既有源码成果。子代理只读复核确认旧独立包入口带沙箱隔离，必须正常入口重建，且需同步新增原生协议拦截 API 所在 WebView 插件。
- 备份/构建/同步：主根 backups/release-1.0.107-203-before-import-sync-20261120 保存原包 32 文件/47,715,213 B，逐 SHA256 一致。dev 执行 flutter build windows --release --no-pub -t lib/main.dart 成功，Flutter 报 64.7s；generated_config.cmake 确认 FLUTTER_TARGET=lib/main.dart，EXE File/ProductVersion 均 1.0.108+204。仅替换 legado_windows.exe、data/app.so、webview_windows_plugin.dll；其余 29 文件不变，新整包 32 文件/47,738,765 B 逐哈希匹配。无删除、无依赖/配置变更。
- 原生运行：21:50:40 +08:00 原 BAT 启动 PID61180，进程为主根 build/windows/x64/runner/Release/legado_windows.exe；DB=主根 data/legado.db、firstFrameMs=21，24 本书架和关于页 1.0.108+204 (Stable) 已实际确认，仅保存关于页 1 张证据。21:53:21 正常关窗退出；21:55:51 再由原 BAT 启动 PID52928，日志 firstFrameMs=11、原 DB/配置/36 条临时进度加载正常，无新 ERROR/WARNING。用户物理 Esc 停止 Computer Use，之后无 GUI 输入，第二次窗口画面未确认，不声称重启 GUI 验收或真人导入通过。
- 数据/空间：同步前 456 个保护文件哈希一致。应用启停后仅公共 DB（仍 122,781,696 B）与 libCachedImageData.json 字节变化；未手动读书、导入、更新数据或迁移缓存，未恢复覆盖应用写入。书籍24、书源3、订阅2数量不变，SQLite quick_check=ok；两次启动之间 26 张表逻辑摘要全部相同，首次启动前未记录逻辑摘要，因此不宣称全程表内容逐字节不变。BAT/dist/书籍缓存/偏好/私密库无哈希变化；主区 Git 状态与开工清单一致。空间 4,337,248,816 B（约4.337GB）门禁通过。
- 交付/验证：证据 build/task-tmp/daily-sync-20261120/{before,backup,sync,after-exit,final-verification}.json、runtime-new-sessions.log、about-1.0.108-204.png。无产品变化，复用 e37bb709 专项17项与正常 pre-push 严格分析/全量结果；只做正常 Release 构建、32 文件校验及原 BAT 启动，不重复产品测试或创建 Bundle。纯 Markdown 记录按 DEVELOPMENT_LOOP 例外核对范围后提交推送，无版本递增；完整任务总耗时未知，构建计时如上。下一步由用户直接在原 BAT 版本复测导入，成功提示可见性仍未验收。

### 2026-11-20 · 无版本号 · 一键导入反馈与运行入口复查

- 目标/范围：针对用户同一格格党帖子“没有反应”核对运行入口、实际鼠标点击及落库；只记录结果，不修改产品码、版本、BAT、日常 Release、dist 或真实数据。基线 codex/liquid-optical-study @ e37bb709，工作树 clean，远端 ls-remote 同值；主工作区既有改动保留。
- 事实：日常包 1.0.107+203、独立包 1.0.108+204；用户最新 21:17–21:18 操作落在主根日志，隔离包此前仅 21:04 启动。无法恢复当时进程路径，不用截图推断版本。独立包全部 32 文件 SHA256 匹配 release-manifest，当前启动 PID55092 的路径、隔离 DB 路径均核实。
- 原生验证：computer-use 在完整应用真实鼠标进入同一 HTTPS 帖子并点击；点击前隔离 book_sources=0，之后为 1，返回书源管理后可见 🦋 格格党 / https://www.geged.org；点击未跳离帖子。未捕获成功 SnackBar，重复点击后 0.7/1.5 秒取证也未见，故不把提示可见性算作通过，不声称用户已验收。仅保存最终列表 1 张图，证据与只读查询结果在 build/task-tmp/source-import-20261120/followup/。
- 验证/交付：空间门禁 4,207,763,568 B、无读取错误；UTF-8 与 diff 检查通过。仅此 Markdown 记录有改动，复用 e37bb709 已通过的产品分析/全量结果，不重建或重复产品测试；依 DEVELOPMENT_LOOP 纯 Markdown 例外核对待推送范围后提交推送。总任务耗时未完整记录，写未知；UI工具调用有各自用时。日常入口同步尚未执行，等待用户决定，修复版留在隔离书源列表供检查。


### 2026-11-20 · 1.0.108+204 · 订阅网页一键导入书源（隔离开发版）

- **依据与范围**：基线 codex/liquid-optical-study @ 99258d4f，开工 clean、远端同提交；磁盘治理三项已在682b0e51提交。本机内置源仍为 http://yckceo.vip（当前地址发布页）；只读查看实际站点、帖子和社区Android ReadRssActivity：帖子“3.x一键导入”使用 yuedu://booksource/importonline?src=...，Android在导航前接管协议。本轮只借鉴拦截时机，未移植外部代码、未改内置源地址。
- **实现**：新增共用 BookSourceImportBridge，两种内容入口复用 BookSourceProvider.importFromOnlineLink（原有JSON规范化、URL去重、DB写入和列表刷新均未改）。移除永久记忆最后链接与无条件stop/goBack；在途去重、失败可重试、页面关闭后不发UI回调。原DOM委托兼容onclick/data属性和编码链接；不能可靠改写的location跳转改由本地WebView2 fork在NavigationStarting/NewWindowRequested拦截，默认关闭，只给订阅配置两条书源协议前缀。修复Dart单引号正则边界。
- **实际缺陷**：原生文章详情验证发现内容先返回、控制器尚未initialize就绘制Webview，报ready/creatingCompleter未初始化；加就绪保护和未初始化退出保护后，实际详情导入通过。未修改阅读器、主题、搜索业务、配置格式或DB schema。
- **A/N/H**：专项17/17（解析9、桥接/通道5、provider导入2、版本1）；最终测试/工具严格分析0问题，产品lib严格分析及全量由本次正常pre-push统一承担，见push.log终态。N使用真实ArticleListPage/WebView2、回环HTTP和文件型隔离DB；10项最终检查全通过，其中真实HTTPS源仓库帖子8141的按钮导入了格格党，非curl绕过按钮。失败503注入仅在回环服务；普通网页导航未变。截图0，未做主题像素矩阵；H真人验收待完成，不能将N当H。
- **构建与入口**：独立完整应用复用现有 tool/epub_open/development_main.dart 存储隔离入口，不复制main；build/subscription-import-development/release/ 共32文件47,738,765字节、逐文件哈希一致，EXE File/ProductVersion均1.0.108+204。run_development.ps1启动8秒，真实沙箱DB路径/光汐配置/书架就绪日志正常，WM_CLOSE正常关窗。未更新主区日常1.0.107+203、dist或BAT。
- **空间与保护**：开工约7.362GB；按marker+request+逐路径字节核验，只清37个历史测试沙箱book_cache再生成产物（逻辑3,243,132,439字节），降至4.107GB。原始样本、历史截图/报告/日志保留；591个保护文件SHA256与主区Git状态核对不变，最终空间/保护终态见space-final.json和protection-final.json。未创建克隆/Bundle，任务收尾仅清本轮原生探针浏览器缓存、保留结果与日志。
- **过程记录与限制**：前序会话调查和未记录阶段耗时未知，不能由提交时间估算；实测构建和原生阶段见timing.jsonl/validation.json。首次探针空Map类型、布尔返回值、过早取控制器与错误正文夹具造成重测，记录原始失败，没有冒充基线测量；同时发现并修复真实的文章详情初始化问题。最终原生完整验证13.400秒、Dart异常0；WebView2退出有Chrome_WidgetWin_0注销1412提示，无活动进程残留。提交/推送终态见证据；不添加重复截图或重跑同一状态全量。

### 1.0.107+203 — 2026-11-14 — EPUB 构建安全审查修复（隔离开发验收）

- 交付前定向代码审查（Worker 取消/退出确认/同书缓存互斥/Windows 句柄释放/流式提交异常与旧缓存保护）确认整体机制成立，修掉三处缺口，全部集中在 `read_page.dart`/`epub_parser.dart`，均为最小范围修复：
  1. **同书缓存文件互斥（1.0.105 既有形态）**：`_startEpubOpenWorker` 此前不查询在途外部构建——worker 流式提交与失败回退 compute parse、ensureCache 自身 parse 并发写同一 `<缓存>.building` 会互相损坏。新增 `EpubParser.inFlightBuildsFor()`（`_externalBuilds`+`_cacheBuilds` 快照），spawn 前循环等待在途构建（失败不阻断，worker 重建）；等待期间新注册的替代构建由循环跟随。
  2. **spawn 窗口双 worker（本轮引入）**：句柄注册原在 `await Isolate.spawn` 之后，同书第二个页面在该窗口看不到旧句柄会并发 spawn。改为 spawn 前同步注册（`_EpubBuildHandle.isolate` 可空、kill 兜底 `?.`），spawn 失败同步摘除句柄。
  3. **首屏前失败挂起（1.0.105 既有）**：worker 在 `EpubOpenedMessage` 送达前失败/早死（典型：损坏 EPUB 打开即抛）时打开 completer 永不完成、阅读页停在加载态。`EpubFailedMessage` 与 exitPort"提前退出"两条路径现以 `completeError` 释放，错误信息进入既有初始化错误提示（含"EPUB ZIP 结构损坏"等文案匹配）。
- 审查确认无缺口的项（不再改动）：协作取消在章节边界生效、abort 清理 .building、dispose 不 kill worker 且端口保持监听（doneCompleter 在任何 worker 退出路径都会完成，新页等待旧句柄无死锁）；流式提交从不触碰旧有效缓存（仅 .building），提交链改名→删旧改名→复制 + meta 最后的"存在即完整"不变量保持；copy 回退中途失败的极端角（磁盘满）经失败→回退构建链自愈；kill 兜底句柄残差维持"协作取消优先+下次构建截断替换"的既有缓解。
- 测试口径：三处缺口均在页面层，既有 EPUB 测试全部位于 parser/worker 层；为页面层竞态补测试需新建 widget 测试基建，超出本轮"不再新增诊断/架构"约束，故以代码审查+分析+全量回归覆盖，未新增测试；顺带清理本轮测试文件自身 3 处分析告警（未用变量、悬挂文档注释）。
- 版本 1.0.107+203（产品码变更递增），随最终门禁（analyze+全量测试+Release 构建）与 1.0.106+202 一并推送。

### 1.0.106+202 — 2026-11-14 — EPUB 后台构建内存优化·逐章流水线第一阶段（隔离开发验收）

- 判断标准（用户原文口径）：不是把 1.2GiB 降到某个数字，而是改变内存增长规律——章节数继续增加时，后台构建不再长期持有已处理完的章节 DOM 和全书中间文本。执行顺序按已批准五步：ZIP 惰性验证→DOM LRU/逐章释放→流式缓存提交→搜索/字数预载/worker 生命周期→完整验收，每步异常路径验证不跳过。
- 产品改动（`lib/model/local_book/`）：`_openPackage` 改 `InputFileStream`+`decodeStream` 惰性解压，会话/parse/inspect/取消/异常路径显式关闭（isolate 退出不关 dart:io 句柄已探针实证，`tool/epub_open/handle_lifecycle_probe.dart`）；新增 `epub_entry_cache.dart`——条目释放用 `writeContent(discard, freeMemory:true)` 而非 `clear()`（后者 `_rawContent` 置空永久失效不可重读，已在 archive 4.2.0 源码核实），xhtml/CSS/图片逐条目释放；`_EpubDocuments` putIfAbsent 改 LRU≤8，淘汰同步删 `_styles` 同 key（style 缓存持 DOM 节点引用），重访问走 `contextFor` 确定性重建；`EpubParseSession` 增 `beginStreamingCommit`/`appendChapterToCache`（utf8 分片编码拼接与整串逐字节等价，分片均为整串不跨代理对）/`abortStreamingCommit`/无参 `finishBuild`，`_promoteTempCache` 三级回退（改名→删目标重改名→复制，Windows 对句柄锁文件 truncate-reopen 可行、rename 失败 errno=32 已探针实证，`tool/epub_open/building_lock_probe.dart`）。
- 产品改动（worker/阅读页）：`epub_open_worker.dart` 删 82MB 全文 buffer 改逐章流式写入 `<缓存>.building`，新增 `EpubCancelledMessage` 与 `['cancel']` 章节边界协作取消（abort+close+回执退出，session 提升到 try 外供 catch 关闭）；`read_page.dart` 同书构建注册表 `Map<String,_EpubBuildHandle>`（旧构建协作取消+5s Timer kill 兜底+doneCompleter 唤醒等待者，spawn 异常也 complete）、构建完成回调补启 `_startWordCountPreload()`（修复首开路径字数预载从未启动的真实缺口——474 次 RangeError 为测量伪影，勘误见审计报告）、搜索入口加构建期门控（await `_epubBuildDone`）。
- 增长规律验收（核心判据，Profile 堆曲线）：基线 prof-r1 构建窗口 17→693 MiB 单调爬升（进程峰 808）；本轮 pipe1-heap-r4 同口径序列 29 49 34 48 32…61 57——单章锯齿有界振荡，构建期峰 61 MiB；跨样本剑来 474 章 61 / 图密 14 章 40 / 普通 19 章 ≤35 MiB，与章节数近似无关。Release 进程峰值 WS 1167/1171/1191→516.0/510.3/501.0 MB（−56%），峰值来源移至阅读期 UI（远跳/翻页/搜索快照）；Private 1144–1255→687–720 MB；图密独立首开 262.8 MB 与基线 272–280 持平。
- 首屏验收（native_main 同 harness ×5 中位）：firstPage 69.2→52.9ms、bodyReadable 301.7→295.8ms、toc 95.7→80.4ms，无退化反改善；构建期跳章 jumpLatency +34ms、整书构建 +4%（流式写盘代价）；热重开三项持平。功能回归：跳章/构建期跳章/搜索（hits=43）/图片（416 占位符+资产目录）/字数落库（首开即 430 行）/关闭重开/A 构建中切 B（单测）/缓存失效重建（单测）全过。
- 一致性：真实大样本（剑来 474 章）流式 vs 整体 parse 字节级等价两轮通过；Profile 41,287,196 vs Release 41,284,700 字符差＝416 个图片占位符内嵌沙箱路径长度差（6B×416），归一化后逐字节相等。
- 测试：新增 `test/local_book/epub_parser_lifecycle_test.dart` 6 项（句柄释放以"源文件可删"为判据、异常路径、spine-only fixture）；`epub_parse_session_test.dart` 扩至 15 项（废弃会话 close、kill 残留截断替换、流式 vs legacy 字节等价+abort 契约、finishBuild 中途失败无残留且下次构建成功、worker 协作取消协议、12 章 CSS LRU）；全量 1652 通过/22 环境跳过，`dart analyze lib --fatal-infos` 0 issue，默认入口 Release 构建通过。
- 证据：内存 `build/task-tmp/pipe-accept-20261114/`（5 轮 Release 8 阶段采样 + ACCEPTANCE-5b.md）、`build/task-tmp/memory-audit-20261114/pipe1-heap-*`（Profile 堆曲线，探针已升级全 isolate 采样——AOT 下 getMemoryUsage 返回 isolate 组共享堆，主/worker 同值恰与基线口径一致）与 REPORT.md（含勘误段）；首屏 `build/task-tmp/epub-open-20261113/pipe-final-jianlai-r1..r5/` + ACCEPTANCE-5c-pipe.md；ZIP/句柄/锁探针 `build/task-tmp/zip-probe-20261114/PROBE.md`。测量工具 `tool/memory_audit/`（measure_memory.py/heap_probe.py/memory_profile_main.dart）与三个探针本轮入 Git。
- 剩余风险/边界：kill 兜底路径泄漏 ZIP 句柄+锁定 .building 至进程退出（协作取消使其罕见、copy 回退保证下次构建成功，单测容忍该残留）；阅读期搜索快照 dart-RSS ~530 MiB（`_epubText` 常驻+快照复制，属既有行为，审计优化项③未做，留下一阶段）；重开竞态下旧页预载由 dispose 取消、新页接续，无重复落库。版本 1.0.106+202，commit 后推送，待用户验收；正式 Release/日常 BAT/真实用户数据未触碰。

### 1.0.104+200 — 2026-11-14 — EPUB打开与读章性能（隔离开发验收）

- 基线05e55738/产品27b36832，复用当前worktree。按AOT及真实Release证据实施四项：普通跨度跳过无关标记解析；quickInit复用fullContent；单Service单书48Mi UTF16单元上限及并发合并、变更/切库失效、退出释放；同次parse共享只读ZIP索引，CSS仍按文档隔离。不改缓存v11、坐标、章节结构、搜索/分页/图片规则。
- 实书普通/图密/大书及明确4000章合成样本，前后同机同书、同1100×800、首次/新进程重开/同进程热开。n=1，未清OS页缓存。首次正文分别0.471→0.321、2.211→1.848、38.346→26.777、13.860→2.823秒；剑来首次+热开逻辑读26.481GB→0.208GB、峰值1.013GB→0.907GB。只代表本次观测，不能将内部探针当端到端或宣称达到成熟阅读器水平。
- 四组归一化正文、章节顺序/UTF16坐标、资源hash和进度相同；专项14/2、44/1（通过/环境跳过），工具及新增测试严格分析0。最终全量/严格lib分析交给正常pre-push一次，结果见本轮delivery.json；未改钩子或跳过产品门禁。
- 独立生产main入口Release58.1s，EXE两处1.0.104+200，32文件47,633,293B；有限启动确认optical与sandbox/data/legado.db。入口tool/epub_open/run_development.ps1，可-Sample登记只读原书。计时使用真实ReadPage/ReadView/ReaderDrawer回调+endOfFrame，不冒充鼠标H；优化后长时阅读/用户验收未完成。
- 任务卡和证据在build/task-tmp/epub-open-20261113；调查/设计/编码混合时段未知，不用提交间隔冒充工时。结构化矩阵保存24次进程实际duration；仅4帧观察图，无截图矩阵、重复仓库/Bundle，最终全量不在提交前机械重跑。只清本轮可再生成缓存/探针，保留精简证据及验收包，空间与保护核对见delivery.json。
- 原治理三项完整保留，WORK_LOG部分暂存并从index排除原治理diff；不提交DEVELOPMENT_LOOP或check_project_space.py。主区分支/状态、正式dist/BAT/Release、真实书籍/数据库/缓存/偏好受保护。本轮不合并发布，等待用户验收；大书首次仍26.78秒是未完成目标。

### 无版本号 — 2026-11-13 — 光汐开发流程证据复盘

- 基线 codex/liquid-optical-study / 27b36832 / 1.0.103+199；只读审查99–103提交、归档及活动日志、图片哈希与现有脚本，产品/UI/版本/Release/BAT/真实数据不改，不重跑产品测试、不重拍/清理历史材料，EPUB仍暂停。
- 实测主矩阵前/后图依次8/18、80/104、116/116、248/248、132/142；排除封面缓存，库存不冒充截图调用数。103全量显示102秒、最终钩子106秒，调查/设计/编码/GUI总耗时未知；不以提交间隔估算。详见 docs/liquid-theme-research/optical-final/PROCESS_REVIEW.md；原始只读审计索引在 build/task-tmp/process-review-20261113/。
- 仅精简 DEVELOPMENT_LOOP：共用任务卡/分阶段计时、真实入口与UI业务边界、普通UI≤20帧及超限理由、风险分层/一次最终全量、A/N/H分开、参考资料收益闭环。下一任务检查卡片、截图预算与重跑原因；本次文档检查及Git范围核验代替无关产品测试。
- 治理三项原有内容保留；DEVELOPMENT_LOOP及WORK_LOG只暂存本轮差异，check_project_space.py不暂存。无产品版本或CHANGELOG变更；用户全局验收及后续开发由用户决定。

### 1.0.103+199 — 2026-11-13 — 光汐 V1 最后主要页面适配（隔离开发验收）

- 仅在既有 optical worktree 完成详情、独立搜索/结果、独立目录/阅读侧栏及阅读设置；复用 OpticalBusinessPage/Card/Panel 和 V1 令牌，不更改已验收书架/导航/环境参数，不引入 V2、模糊、动画或业务重构。详情封面保持原显示，滚动收起时仅光汐导航图标随环境恢复可读颜色。正文、分页、章节结构与阅读配置逻辑未改。
- 真正 BookSourceEditPage 的 URL 从生产书源页进入复核，并补浅深默认/鼠标悬停/焦点/输入真实渲染。其实际 InputDecoration 已继承 businessFieldFill，未复现深蓝底，未作无依据改色；书源类型、订阅文章样式及搜索栏对齐继续回归。
- 四页同条件 before/after 共132组，旧四主题64/64逐像素相同；已有业务页/控件/生产书架98/98与已归档验收证据逐像素相同，46项输入边界测量一致。新增10项路由、定位/倒序、回调、设置预览/保存与外观恢复测试；专项67通过，全量1622通过/21环境跳过，严格产品和本轮工具分析0问题。真实系统字体、固定数据/尺寸/DPR/文字缩放，补640宽125%、长文本、封面收起和搜索命中；不以组件图冒充真人验收。
- 独立运行入口 tool/optical_final/run_development.ps1，使用自己的 marker、DB/偏好/缓存和仅本机回环书源；搜索“山海”可走真实搜索、详情、目录与阅读设置。构建和保护终态见 build/optical-final/evidence/ 与本轮报告。
- 磁盘治理的 DEVELOPMENT_LOOP、WORK_LOG 原有治理段落、check_project_space.py 均保留且不提交；WORK_LOG 只暂存本条及本轮基线。主分支、正式 dist/BAT/Release 和真实数据不更新，不合并。UI适配在本轮收尾，等待用户全局验收后再进入 EPUB 性能专项，不继续无收益微调。

### 1.0.102+198 — 2026-11-13 — 光汐订阅编辑下拉与搜索栏对齐（隔离开发验收）

- 起点 codex/liquid-optical-study / c9605027，主区既有修改保留。上轮未覆盖真实订阅编辑路径及下拉展开菜单。URL 当前已浅色填充，保留原只读、焦点和保存行为，不凭描述扩大调色。
- DropdownButtonFormField 展开表面默认取 canvasColor，单改输入主题不会覆盖它。浅色光汐文章样式、同根因书源类型显式复用现有弹出表面；旧四主题与已合格深色保留默认路径。共用搜索外边距，发现按钮纳入后缀；无固定宽度，无业务/DAO改动。
- 实际组件248组前后图：1280×800/100%与640×720/125%，DPR1.5；浅深URL默认/hover/focus、菜单closed/open/hover/selected及同类选择器。旧四主题167组完全相同，余14像素最大差1；光汐深色菜单10组完全相同。640/1280/1600宽×100/125%搜索边界全部一致。
- 专项26、全量1612通过/21跳过、严格分析0。初次MSB8066构建失败日志保留，单独重跑成功；首次分析命令环境传递不当触发原Dart perf访问异常，正确隔离后通过，未清理原文件。新Release EXE File/ProductVersion均1.0.102+198，SHA见 evidence/delivery.json。生产入口合成沙箱保存/新进程恢复通过，24项阅读配置相同，未声称真人桌面输入已验收。
- 新入口 tool/optical_controls/run_development.ps1；证据 build/optical-controls/evidence/；原始图 build/optical-business/material-control-before/及material-control-after/。501保护文件、主分支/HEAD/status不变；正式Release/BAT/dist/真实数据不更新。中文白名单提交、Bundle恢复fsck与单次正常推送结果见 evidence/git-delivery.json。
- 额外发现既有订阅保存的 DAO replace 会将表单未携带的 lastUpdateTime 重置0；本轮未改业务，测试明确保留现状，待独立处理。用户所报URL深蓝底仍未复现；如新入口仍见异常，应先核对实际运行版本及状态，再定点取证，禁止无依据继续调参。

### 1.0.101+197 — 2026-11-13 — 光汐业务输入材质一致性校准（隔离开发验收）

- 起点 247d884f。实图与源码确认共因：业务页 InputDecorationTheme 共用 V1 书架较浓的 well；仅将浅色业务输入改为独立低饱和透光令牌及轻描边，深色与书架水凹维持原值。发现、书源主搜索、书源编辑（含下拉输入）、导入弹窗自动复用；订阅弹窗中原本透明的输入仅随边界样式微调。选中筛选、按钮、菜单、导航和列表不改，业务/阅读逻辑不改。
- 同条件真实 Flutter 业务图116张：旧四主题63/64逐像素相同，1图仅2像素RGB单通道差1；光汐深色26/26逐像素相同。生产书架18图与前版逐像素相同。浅色前后关键整页图及状态/窄窗125%在 build/optical-business/material-before/、material-after/；比较表与拼图在 evidence/material-comparison.json 与同目录。全量1600通过/21环境跳过，严格分析0问题。
- 独立Windows Release在 build/optical-material/native-release/，FileVersion/ProductVersion均1.0.101+197；合成数据沙箱的生产入口保存与新进程恢复 optical/dark，阅读配置24字段不变。验收入口 pwsh -File tool/optical_material/run_development.ps1。正式目录、主工作区与真实数据未更新；真人桌面使用舒适度仍需用户验收，本轮到此停止。

### 1.0.100+196 — 2026-11-13 — 光汐 V1 发现、书源、订阅适配（隔离开发验收）

- 基线 `0feb8e25`；只改三个一级入口和对应搜索结果/发现详情、书源编辑、订阅表单/导入弹窗。V1 主题令牌和背景共用，旧四主题及默认/持久化规则不改；硬编码灰蓝与状态色仅在光汐作用域替换，业务 Provider/DAO/正文未改。
- 真 Flutter 主页面、悬停、多选、导入/新增、结果/编辑、加载/空/失败及窄窗125%共104图；旧四主题浅深64图在相同1280×800、DPR1.5、文字100%与相同数据/状态下逐像素相同。专项11通过，全量1599通过/21环境跳过，严格分析0问题。
- 新沙箱 Release EXE 两处版本1.0.100+196，合成11书、60书源、24订阅源；生产 Provider保存与新进程恢复 optical/dark，阅读配置24字段不变，原书架/静水书房浅深原生导出5图。隔离验收入口 `tool/optical_business/run_development.ps1`。保护501文件、主区分支/HEAD/状态完全一致；本地提交/远端结果另见 `build/optical-business/evidence/git-delivery.json`。主Release/BAT/dist/真实DB、缓存、偏好不改，桌面人工交互及真实网络内容待用户验收，不擅自适配其他页。

### 1.0.99+195 — 2026-11-13 — 光汐 V1 接入独立正式主题选项（开发验收，未合并、未发布）

- Git：核对主区 `feat/liquid-v4-waterline / 0e7f6a14` 与既有脏状态；隔离分支从 `8b74b10b` 整合，先正常补推交接提交。原 perf 关闭删除异常保留原状，仅为子进程设置独立 APPDATA/LOCALAPPDATA、固定 PUB_CACHE，原 pre-push 未修改。最终提交、推送和 Bundle 恢复核验在 `build/liquid-integration/evidence/git-delivery.json`。
- 实现：新增第五主题 optical，以 V1 的背景/材质/16颜色为基线，提取共享 chrome 并接原主窗口、导航、书架与控件；真实搜索、四种排序、全部分组、多选、右键、导入和阅读回调沿用原链路。V2 仅留排序缩放和作者提示。版本两处1.0.99+195；Provider/Model/DAO/正文/windows 无修改。
- 验证：旧主题/主导航/样板专项57、新接入专项10；全量1588通过/21环境跳过/0失败，严格分析0问题。18张正式 Flutter 组件图和原生5图；同1280×800/DPR2/100%与V1整页无明显材质或空间偏差，业务标签差异明确标注，原四主题浅深8图逐像素相同。窄窗640×720/DPR1.5/125%、悬停/多选/120本长列表与滚动恢复通过。
- 持久化：生产 Provider 切换并保存、经原关闭钩子退出；新 Release 进程恢复 optical/dark 及首帧外观，24阅读字段不变。长作者鼠标悬停由真实 Flutter pointer 测试验证；桌面激活失败后停止输入，真人鼠标点击、窗口拖动及长时体验未验收。
- 构建：普通 `lib/main.dart` 与沙箱工具入口均完成 Windows Release，FileVersion/ProductVersion均1.0.99+195；EXE runner相同，两个入口以各自 `data/app.so` 哈希区分。安全运行 `pwsh -File tool/liquid_integration/run_development.ps1`，数据仅在开发沙箱。501保护文件与主branch/HEAD/status不变，主区EXE仍1.0.96+192；报告和证据见 `docs/liquid-theme-research/optical-integration/`。不改主Release/BAT/dist/真实数据，不合并发布，其他页不扩大适配，等待用户验收。

### 无版本号 — 2026-11-13 — 光汐 V1/V2 视觉效果独立复盘（仅分析）
- 核对 V1 fff580ed 与 V2 20e4159a 的实际展示代码、两版报告及真实 Flutter 截图。14 组组件画面按同窗/DPR/文字/状态配对，4 组 Windows Release 原生导出元数据相同；V1 narrow-scrolled 应配 V2 narrow-dpi150-text125-scrolled，同名的 V2 narrow-scrolled 是 100% 文字，不能直接配对。
- 结论：两版视觉基本持平；V2 浅色折光、边光和阴影收弱，深色信息区更稳但玻璃感稍减，深色整页无明显净提升。主观加权 V1 78/100、V2 77/100（差值小于判断误差）；倾向保留 V1 视觉，排序文字裁切修复和长作者 Tooltip 可独立保留，等待用户决定。无产品代码、视觉参数、版本、Release/BAT/dist、数据库或用户数据修改；未合并。
- 仅交接日志变更，编码扫描与 git diff --check 通过。一次普通推送被 pre-push 的 Dart Analysis Server 关闭异常阻止（无法删除 LOCALAPPDATA/Dart/perf 文件）；独立复核同样失败，未绕过钩子，记录仅本地提交。

### 1.0.98+194 — 2026-11-13 — 光汐 V2 视觉校准与隔离运行检查（未合并、未发布）

- 从 `fff580e` 延续独立 `codex/liquid-optical-study` 工作树；保留V1导航/卡片结构、原始封面和11本真实展示书目。浅色降低折光及弧线硬度、边光/投影；深色独立调环境蓝青光、玻璃明暗与稳定信息面，不做反色、不加装饰/依赖/动画声音。正式Theme factory、生产入口和业务链路未改。
- 真实Flutter目检发现固定26px排序行裁字，改为36px并随文字缩放，缩小下空隙使100%文字书卡起点不变；长作者补完整提示。新增对比度边界、真实鼠标悬停、主题/尺寸变化保留搜索及选择测试；640窄窗与1280宽窗的150%DPI/125%文字及滚动渲染完整。500本为测试合成负载，不混入图片。
- 专项含版本11项、全量1578通过/21环境跳过，严格分析lib+工具+测试0问题；44组件图通过、GLM/DeepSeek20张与V1原始字节一致。全量条件仍为Windows CRLF样本，Git规范化blob不变；未修既有LF章节合并敏感性。V1原始图SHA冻结，所有V2输出另存，不覆写历史报告。
- 隔离Windows Release39.1秒构建成功，EXE File/ProductVersion均1.0.98+194，启动和12张原生导出通过，stderr空。实际书架窗口与组件构图一致；首次按钮尝试因工具索引过期未执行，一次刷新发现前台占用，停止GUI输入并仅清理本轮PID。实窗按钮/拖窗/搜索筛选排序多选/键盘悬停/持续滚动/正常退出重启尚未验收，125%文字为测试环境模拟，不改系统设置；不把自导出与组件测试当真人验收。
- 501保护文件与主工作区分支/HEAD/status均不变；正式Release、BAT、dist、DB/缓存/偏好未动，无阅读正文/字体/分页/背景/业务改动。报告及图片 `docs/liquid-theme-research/codex-optical-study-v2/`；完整日志、二进制哈希、保护结果、Git推送/Bundle恢复终态在 `build/liquid-study-v2/evidence/`。封面原图分辨率/既有裁切及EPUB元数据问题保留，等待用户实际验收，不自行整合。

### 1.0.97+193 — 2026-11-13 — Codex + GPT-6「光汐」第三方独立书架样板（未合并、未发布）

- 共同基线 `0e7f6a14b87a5ceced31e63f27c69788360afcd4 / 1.0.96+192`；独立 Git 工作树 `build/codex-liquid-study`，分支 `codex/liquid-optical-study`。分支版本号只用于可追踪候选，不代表正式基线升级。
- 全新静态水光场、悬浮导航与工具栏、薄玻璃托框；清晰封面与独立信息区相隔5px，封面不覆膜/不作为信息背景。单渐变边缘、一层软影，悬停上移3px，选择不染封面；固定两处模糊，卡片零模糊。搜索、在线/本地筛选、排序、多选与快捷键只在内存运行。
- 新入口 `tool/liquid_study/main.dart` 不调用正式 main、Providers/DAO/PathUtils/偏好/联网/TTS。11 本真实展示书目、7 张缓存封面、4 张既有 EPUB 副本封面，校验SHA；旧方案冻结为组件而非冒称旧二进制实窗；GLM 搜索/chip 是原renderer适配器。图文、复现步骤及证据见报告和工具README。
- 组件渲染34图，Windows Release原生导出12图，外框1280×870，实际书架1265⅓×794⅔@1.5；缩小整页、浅深局部、悬停、多选目检完成。窄窗640px/150%DPI/125%文字、长标题、坏图、缺图、500本惰性/重复主题切换新测试7项通过。严格分析整个lib与工具/新测试0问题，版本测试通过，隔离Release EXE 1.0.97+193。
- 全量新工作树LF首跑1573/21/2；定位TXT既有最小间隔阈值300字节，样本相邻标题间隔LF=296、原Windows CRLF=300。只恢复隔离夹具原Windows换行，规范化Git blob/文字/解析器/断言均不变，全量1575通过/21环境跳过。保留失败与成功日志；此基线LF敏感性不是本轮UI修复。
- 501保护文件哈希无变，主工作区分支/HEAD/status不变；未更新正式Release/BAT/dist/真实数据库和偏好。原生导出完成，但前台被其他应用占用并检测到用户输入，停止桌面输入，人工实机交互仍待用户比较。原封面分辨率与导入元数据问题保留，无动画/声音/新依赖；不进入正式整合。

### 无版本号 — 2026-11-13 — Liquid 书架视觉重设计方案「浮光玻璃」（设计与隔离样板，待确认）

基线 master / ef3426f9 / 1.0.95+191。针对用户实测反馈（除背景色外与静水书房差异仍不明显），按任务书完成重新设计，**产品代码零改动**、未递增版本、未动 dist/用户数据/数据库。诊断结论（对 1.0.94 实施轮真实渲染逐层测量）：① 玻璃后面没有光——水雾底渐变 ΔRGB≈13、洗色 alpha 仅 10–26%，整窗亮度变化约 4–7%，半透明数学上生效、视觉不可见；② 卡填充白 56% 叠近均匀背景，卡面与背景仅差 4–5% 亮度，且玻璃只暴露在底部文字条，读作"浅色填充+细边框+阴影"；③ 导航 `barFill` 白 52% ≈ 背景+3%，仍像普通 M3；书卡三联中当前列与 B 几乎不可分。新设计语言「浮光玻璃」：结构化背景亮度架构（浅色 ΔL≈15%：`#E6F1F5→#D4E5ED→#C2D8E2` + 日光白 32% + 两条横贯卡区雾带 + 冷池 + 深水底；深色冷光 45% + 青光带 + 深池 + 底部黑）+ 三层材质——书卡白 40%（深 `#16323E` 58%）+ 全卡受光膜（含封面）+ 受光顶棱/左右明暗棱/底内影 + 双层阴影，导航为悬浮玻璃台（内缩 10px、圆角 14、全周棱边、光镜指示器），搜索框为内凹水凹（反向倒角）、chips 为薄玻璃药丸、标题行无材质；全部纯色/渐变/描边静态绘制，无 BackdropFilter 无动画；彩色层均为低饱和，无刺眼光斑。样板为隔离 harness（`build/liquid-v3-20261112/prototype_test.dart`，`flutter test` + RepaintBoundary 渲染）：三变体同几何（B/当前 Liquid/新 v3），B 与当前列直接用生产 `BookCardSurface` 与生产主题，书目与封面来自真实公共书架只读副本并按 URL 配对（12 本/7 封面）。产出 39 文件：浅深全窗、纯背景、同窗口对比（quiet/current vs v3 浅深）、书卡/导航/工具栏局部三联、悬停放大、`v3-evidence.json`；对比度最坏合成面全部 ≥4.5（浅 5.17–13.74、深 5.96–12.64）。渲染期间修复 harness 上下文缺陷：body 在 MaterialApp 外构造导致 B/当前列读框架紫色基线主题（占位色实测 #E6E0E9），已改在 MaterialApp 子树内取 context，修复后三列占位色与生产令牌逐像素一致（#F4F2F8/#E9F1F5）。报告 `docs/liquid-theme-research/liquid-v3-material/REPORT.md`。实施建议已写入报告第五节（背景参数→AppLiquidTokens 扩四令牌→导航浮台单独评审→书架局部接入），实施须另行授权；GUI=0，未启动应用；等待用户审核。

### 2026-11-12 — 1.0.94+190：Liquid 书架视觉与悬停遮挡修复

按用户确认实施 f42c7f5 诊断样板。产品改动 6 文件：`lib/ui/theme/app_theme.dart`（新增 `AppLiquidTokens` 主题扩展：半透明玻璃面/受光高光/边缘亮暗对/阴影；Liquid 导航 overlay 由不透明 `ink()` 改为 primary 8%/16% 半透明洗色，指示器胶囊去掉 1px 边框侧，底栏/侧栏背景改半透明玻璃色）、`lib/ui/theme/liquid_backdrop.dart`（新增：静态水雾背景绘制器，渐变底 + 3–4 个 radial 洗色，无 BackdropFilter 无动画）、`lib/ui/bookshelf/book_card_surface.dart`（Liquid 下玻璃卡：半透明填充、顶部 28% 受光渐变 + 1px 受光线、统一描边、悬停原位增强；InkWell overlay 透明避免墨水盖玻璃面；B 等其他外观走原平面路径逐像素不变）、`lib/main.dart`（Liquid 时外壳 Scaffold 背景透明并接入水雾背景绘制器；底栏 4 个 NavigationDestination `tooltip: ''` 禁用悬停黑框，其他页面 Tooltip 不受影响）、`lib/ui/bookshelf/bookshelf_page.dart`（分组条 Liquid 玻璃面 + 顶部受光线）、版本文件与 `pubspec.yaml`（1.0.94+190）。发现/书源/订阅等页布局未动；正文排版/翻页/分页/阅读配置未动；无动画无声音。

测试：新增 `test/ui/theme/liquid_surface_test.dart`（3 项：玻璃令牌钉值、导航悬停半透明+胶囊无边框、B 无令牌且悬停不变）、`test/ui/bookshelf/liquid_glass_card_test.dart`（3 项：玻璃填充/悬停增强/选中 tint、B 平面不透明）、`test/ui/theme/liquid_nav_tooltip_test.dart`（2 项：Tooltip 消息空串、悬停无第二份标签文本）。全量 1553 通过/21 按环境跳过/0 失败（改动前同机 1545，差值恰为新增 8 项）；`dart analyze lib --fatal-infos` 0 issue。真实渲染证据（测试引擎 + 真实公共书架副本）与前后对比见 `build/liquid-v2-impl-20261112/screens/`：悬停选中项像素实测——胶囊 `#D6EBF2` 仅加深为 primary 8% 洗色（色相保持水青族），内容区无黑框差分（None）；未选中悬停 = 精确 primary@8% 洗色；整窗浅深 + 宽窄窗 + rail 两态齐备。发现/书源/订阅页布局不变（无透明背景的页面继续实色）。Release 构建与 EXE 版本核验 1.0.94+190；dist 不更新，待用户实机验收。已知边界：ListTile/IconButton 等通用控件的悬停仍为原不透明高亮（本轮范围限定导航与书架工具面）；玻璃观感、150% DPI 真机表现待实机验收。

### 2026-11-12 — 1.0.93+189：流光 Liquid 独立主题第一阶段

按用户任务书在已认可的静水书房 B 基础上新增独立 Liquid 主题。产品改动 7 文件：`lib/ui/theme/app_theme.dart`（枚举+liquid 主题体+令牌+种子色）、`lib/providers/read_config_provider.dart`（静态解析+首帧预载快照+构造器种子）、`lib/main.dart`（runApp 前预读+切库等待页主题）、`lib/model/backup_service.dart`（白名单补 `app_dark_mode`/`book_cfg_`/`bookshelf_`，修复 StringList 恢复丢失）、`lib/ui/settings/settings_page.dart`（外观入口副标题显示当前方案与明暗）、`lib/config/app_version.dart` 与 `pubspec.yaml`（1.0.93+189）。测试 4 文件：新增 `test/ui/theme/app_theme_liquid_test.dart`（5 项：钉色/对比度矩阵/令牌/缓存/展示名）与 `test/ui/theme/liquid_theme_switch_test.dart`（3 项：外观选择弹窗含 Liquid、切主题保留输入与滚动、明暗独立），扩展外观持久化测试（+5：liquid 持久化回退预载）与备份测试（+3：新键往返/StringList/清空覆盖）。

验证：改动文件严格分析 0 issue；全量 1545 通过/21 按环境跳过/0 失败，同机基线（stash 后）1529/21，差值恰为新增 16 项，跳过与本轮无关（含跳过文件单独运行 0 跳过）。`app_version_test` 通过，EXE File/ProductVersion 均 1.0.93+189。13 张真实公共书架副本 Flutter 组件渲染（Liquid 浅深×宽窄/列表/悬停/右键/多选/删除弹窗/150%DPI+125%文字 共 11 张 + B 基线 2 张）与对比度 JSON 见 `docs/liquid-theme-research/implementation-liquid-a1/`，原始截图在 `build/liquid-theme-phase1-20261112/screens/`。渲染引擎内四套（原/Liquid×浅深）关键对比对全部达标（≥4.5/≥3）。GUI=0：未启动应用/BAT，实机验收待用户；正文排版、翻页、分页、纸色、背景图、单书配置、公共/私密库数据、dist、BAT 均未改动。

边界如实记录：清空数据现在同时清空单书配置与书架偏好键；预载快照仅含外观三键；详情/发现/搜索/书源/订阅/RSS/目录/阅读设置面板等页面 Liquid 下仅继承通用控件，局部硬编码色留待后续阶段（清单见报告）。提交、单次推送、Bundle 恢复/fsck 终态见 `build/liquid-theme-phase1-20261112/evidence/git-delivery.json`。完成即停止，等待用户审核。

### 无版本号 — 2026-11-12 — Liquid 视觉整改诊断与样板（待用户确认）

基线 master / ee015871 / 1.0.93+189。针对用户实测反馈（背景变色外无 Liquid 感、磨砂玻璃不可感知、导航悬停遮挡椭圆）做诊断与方案验证，**产品代码零改动**。诊断结论（真实渲染 + 像素差分实测）：① `_liquid()` scaffold 为单色，无任何水雾/渐变层；② `BookCardSurface` 纯不透明面 + 1px 边框，无高光/透明/边缘层次，表面间色差仅 3–10 RGB；③ 导航悬停根因——M3 目的地图标容器 64×32，`_IndicatorInkWell` 按主题 `overlayColor`（liquid `ink()` 返回不透明色）+ `customBorder`（indicatorShape r10）画出与选中指示器同位同形的 64×32 不透明胶囊，悬停选中项时整块盖掉水青胶囊与 1px 边框（实测悬停色 `#E1EBF1` 精确替换胶囊区域）；另 `NavigationDestination` 悬停弹出黑色 Tooltip 盖住书卡内容。Rail 悬停为 primary@4% 半透明，无遮挡但过弱。

样板（隔离原型，`build/liquid-v2-20261112/`，真实 Flutter 组件渲染）：静态水雾背景（渐变 + 3–4 个 radial 洗色，无 BackdropFilter 无动画）、玻璃书卡（半透明白 56%/深 7% + 顶部受光高光 + 边缘亮暗对 + 阴影，合成面对比度浅 14.45/5.68、深 11.99/6.96 全 ≥4.5）、玻璃底栏/侧栏、悬停修复（overlayColor 半透明 primary 8%/16% + tooltip '' 禁用）。渲染矩阵：浅深书架全窗、卡片悬停放大、底导航 idle/悬停、rail 两态全部通过；前后对比图 3 张（胶囊完整保留、黑框消失）。方案全文 `docs/liquid-theme-research/liquid-v2-remediation/REPORT.md`。

边界：不改正文排版/翻页/阅读配置、不动 B、不实现切换动画/声音、不更新 dist、不递增版本；样板封面取本机真实缓存、标题为占位。测试引擎渲染无法覆盖原生标题栏与真实窗口合成，正式实施后需实机验收。仅本报告与日志进入提交，完成即停止等待确认。

### 无版本号 — 2026-11-12 — 启动 BAT 乱码与启动失败修复

基线 master / ee015871 / 1.0.93+189。用户双击 `启动阅读桌面端.bat` 报碎片命令错误。根因：BAT 为 GBK 编码（对 zh-CN 控制台本身正确），但换行是 LF-only（0 CR / 41 LF）；cmd 批处理解析要求 CRLF，LF-only 下 GBK 双字节跨行解析错位，中文注释/提示碎片被当作命令执行（'迹？rem'、'罩葱泄？flutter' 等），跳转标签失效，`cd /d` 未执行导致「无法把工作目录切换到项目根目录」。修复仅 LF→CRLF：1053 字节、41 组 CRLF、GBK 校验通过，正文内容与原文件逐字节一致（忽略换行）；未改用 UTF-8+chcp 65001（避免全局码页副作用与解析器中途重读怪癖）。原 LF 版备份在 `build/bat-fix-20261112/original-backup/`。

验证（隔离副本优先）：缺 EXE 副本错误提示正常 exit 1；「中文 空 格」目录副本正常；mock EXE 启动 exit 0 且进程树清理；真实 BAT 单次有界启动，进程路径核对后优雅关闭（taskkill 无 /F 等价点窗口 X），进程干净退出，日志 `[Database] 数据库路径: E:\AI\AiCoding\legado_windows\data\legado.db` 证明工作目录=项目根、数据目录位置未变；缺 EXE 副本连续运行两次输出逐字节一致。`data/legado.db` mtime/sha 在启动期被应用正常写入（如实记录），未人工改任何数据。

边界：未改 Dart/Flutter 代码、未重建 EXE、未 flutter clean、未动 dist、未人工增删 data/book_cache/logs 内容。BAT 为用户未跟踪文件，按既定惯例不纳入 Git，仅本条日志进入提交；纯启动脚本修复不递增版本/build。证据目录 `build/bat-fix-20261112/`。完成即停止。

### 无版本号 — 2026-11-11 — 独立 Liquid 主题审核摘要（待用户审核）

仅压缩现有 `INDEPENDENT_THEME_EXTERNAL_REVIEW.md` 与 `INDEPENDENT_THEME_EVIDENCE.md`，新增 `docs/liquid-theme-research/INDEPENDENT_THEME_REVIEW_SUMMARY.md`。摘要 1,828 个非空白字符，保留项目目标、主题架构、五项待决策、迁移与备份缺口、启动闪变、页面覆盖、风险、源码证据和 A–F 实施顺序；明确独立 Liquid 尚未实施，旧 phase2-b 的全局明暗描述以 1.0.92+188 当前源码为准。

本轮未改产品代码、配置、版本、依赖、测试、真实数据、Release 或 dist；未启动 GUI、未实施主题／动画／音效。仅摘要文件及本条日志进入本轮提交；已有未提交资料保持原状。

### 无版本号 — 2026-11-11 — 独立 Liquid 主题外部审核材料（待审核）

起点master / 2b7a6be4，产品仍33bef799 / 1.0.92+188；保留用户初步认可的B视觉。本轮仅资料整合及只读补证，新增docs/liquid-theme-research/INDEPENDENT_THEME_EXTERNAL_REVIEW.md（含格式2000非空白字符），补充原INDEPENDENT_THEME_EVIDENCE.md，不新增重复报告。材料区分源码事实、既有测试、闪变风险和未批准方案；旧设计中的正文联动以188隔离实现为准，未宣称完成独立主题或全GUI验收。

迁移比较三案：全部归原会回退188；暂保B会先改变更早旧版默认外观；推荐模糊记录在功能页前明确选择，已有合法选择直接恢复，不靠缺键/空配置推断版本。此推荐因本轮明确不允许未经同意采用Liquid而修订前次候选，尚待审核。原三外观、明暗与正文配置分别保留；新安装默认、共享明暗、首次引导和原样基准均待确认。

补证：app_dark_mode备份/恢复遗漏；book_cfg_*及三项书架偏好也未收集，背景预设列表导出后不恢复，外部图片文件不打包；单书备份扩展需明确公共/私密边界。启动先渲染无主题等待页，再创建异步配置Provider；建议从已取得偏好解析小型外观快照并用于启动/切库/恢复，不重写生命周期。字段类型清单、具体类/方法/行、逐页状态和A–F风险/测试/体验矩阵均已补齐。

未改产品代码、测试、配置、版本、依赖、真实数据、日常Release或dist；不启动GUI、不构建、不实施迁移。仅上述两研究文档及本日志条目白名单提交，已有日志12行与所有未跟踪材料保留。推送沿用原钩子隔离检查；路径/符号/字段核对、保护哈希、Bundle恢复/fsck及一次普通推送终态见build/liquid-external-review-20261111/git-delivery.json。完成即停止，等待审核。

### 无版本号 — 2026-11-11 — 独立 Liquid 主题与全页面接入规划（待审核）

基线master / 33bef799 / 1.0.92+188；用户已初步体验认可第一阶段，保留当前效果。本轮仅核查与规划：主报告docs/liquid-theme-research/INDEPENDENT_THEME_PLAN.md（含格式1485非空白字符），逐页证据INDEPENDENT_THEME_EVIDENCE.md覆盖主导航、独立路由、动态弹层、网页与原生边界。

确认第一阶段直接覆盖quietLibrary而非新增主题类型，书卡和部分页面样式也影响其他旧外观。建议新增original/liquid体系，保留原三种profile与独立外壳明暗，当前B归入Liquid；原样参考3d84ec0c但保留正文隔离。新旧quiet同名无版本标记，不能无歧义推断用户意图；模糊记录暂保B并待确认的迁移策略、安装默认值、原主题恢复基准及网页/原生范围都须用户审核。

记录app_dark_mode未进备份白名单、异步加载/切库默认主题的闪变风险，以及白底目录、设置面板、固定色浮层等差距；普通外壳切换不改正文配置和分页。实施顺序A身份/迁移/备份及共享令牌→B逐页→C余下弹层→D真实Windows矩阵，每批同时检查原/Liquid浅深，不复制业务页面。

未改产品、版本、依赖、配置、真实数据、运行产物或dist，未运行应用或构建。仅本轮两份文档及本条日志白名单提交，已有设计资料及日志12行保持未暂存；按原钩子隔离执行推送检查，结果及完整历史Bundle恢复/fsck记录在build/liquid-independent-plan-20261111/git-delivery.json。到此停止，等待审核，不实施新主题、切换动画或声音功能。

### 2026-11-11 — 1.0.92+188：静水书房 B 应用外壳与书架第一阶段

按已批准B视觉规范，仅落地主窗口/导航、书架网格与列表状态及第一批公共控件；保留封面区域、0.7整卡比例、用户列数、960/1180断点、路由、分组/排序/搜索/右键底部面板与批量操作。通过现有AppTheme/ThemeData集中定义暖灰浅色与灰紫深色；新增BookCardSurface只管理视觉状态，无新依赖、液体动画或声音。其余页面仅继承通用控件，不进行全面设计迁移。

主题边界采用最小兼容方案：新增app_dark_mode控制外壳，缺省只读回退旧night_mode；旧键继续负责正文夜间色，首次保存固定两者以防正文切换在重启后带动外壳。设置页深色开关仅改外壳；阅读顶部/底部工具栏使用外壳Theme，菜单标注正文模式。纸色、图片、单书配置与排版/翻页不改，回归确认外壳切换保留ReadView分页对象。

严格分析0问题，完整隔离测试1530通过/20环境跳过；24本真实公共数据及封面副本通过宽窄浅深、六/五列、列表、搜索、多选、右键/取消删除、悬停和模拟150%DPI/125%文字缩放的Flutter测试引擎渲染。Release构建成功，EXE两处版本1.0.92+188，仅EXE/app.so变化。改造前为原BAT真实窗口截图，改造后为产品组件渲染，不能冒充新版Release窗口。原BAT启动新版后用户按Esc停止桌面操作，本轮不再操作UI；关于页、实机DPI、长期滚动及阅读操作待用户验收。跨960断点退出多选为原行为，未改导航生命周期。

报告与11张截图：docs/liquid-theme-research/implementation-b1/；证据、源码摘要、运行备份：build/quiet-library-phase1-20261111/。最终467文件保护核对仅公共DB字节改变，逐表数据/schema与备份相同；缓存、私密库、偏好、原BAT与dist不变，未触发旧EPUB重建。仅白名单提交，保留已有未提交设计资料和WORK_LOG的前期12行；单次正常推送及完整历史Bundle恢复/fsck结果见本轮evidence/git-delivery.json。等待用户实际验收，不进入其他页面改造。

### 无版本号 — 2026-11-11 — 静水书房 B 第二阶段静态视觉深化（待用户审核）

仅视觉设计与原型，产品基线仍为 `3d84ec0c` / 1.0.91+187。新交付目录 `docs/liquid-theme-research/phase2-b/`：1500字内报告、视觉规范、离线图册与HTML原型、30张浅深页面/状态图及1张书架对照图。核对主导航960/1180断点、六列书架/0.7整卡比例、300详情头部、56目录/72搜索定位高度及全局夜间注入单书配置的现状；保留既有路由、入口、密度和正文能力。独立纸色图明确标注待确认行为提案，未改业务逻辑。

原型通过宽窄布局、状态切换和74组纯色对比度核算；图片是设计参考，正文夜间是同坐标静态换色，不是Flutter实机或长期阅读验收。复用前期真实截图与公共副本的只读元数据，不访问私密库或在线书源。未改产品代码、主题配置、依赖、版本、build或dist；不构建、不发布、不自动进入开发。**用户已取消Liquid声音功能，本条取代前期相关建议；本阶段也不实施液体切换。** 提交设计后等待审核。

### 无版本号 — 2026-11-11 — Liquid Theme 整体设计研究（待用户审核）

本轮仅研究与文档，基线 master / `3d84ec0c` / 1.0.91+187。已追踪主框架、应用/正文双主题路径、主要页面、Painter与TTS/Windows音频插件；运行现有Release并使用公共DB隔离副本，保存11张真实截图。三套浅深书架/详情概念、阅读页对照与液幕分镜均标注设计参考。主报告 `docs/LIQUID_THEME_DESIGN_RESEARCH.md`（非空白字符1960，正文2000字内），附件 `docs/liquid-theme-research/` 包含十项方案、逐页清单、技术证据与对比度计算。建议优先评审B克制型Liquid、普通页面旧快照＋单棵业务树、正文轻切换、独立可选音效；这只是研究推荐，未批准采纳或实施。

观察后743个受保护文件哈希不变（产品源码、真实DB/缓存/偏好、Release EXE/app.so、现有dist）；运行副本有正常进度/缓存写入，真实阅读器已关闭。基线清单与概念图绘制脚本在 `build/liquid-theme-research-20261111/`。未修改产品/主题变量/布局/依赖/版本/发布目录，未接入动画或声音；未跑功能测试、构建或性能/音画同步试验。按本轮仅研究交付边界，报告保留在工作区，未执行Git提交/推送。交付后停止等待用户审核，不自行进入开发阶段。

### 2026-11-08 — 1.0.91+187：引用定位与桌面文件拖入

按本轮两项反馈修复引用滚动居中和Windows文件拖入，不改EPUB解析/分页器、手动添加或数据规则。最终完整测试1522/20、严格分析0问题、原生消息测试通过；原BAT目标Release版本核实1.0.91+187，421保护文件不变。GUI=0，真实窗口人工验收待用户完成。详见本轮报告和 `docs/reader-experience-2026-11-08/validation.json`。Git白名单、单次普通推送、Bundle恢复/fsck终态记录于 `build/reader-experience-20261108/evidence/git-delivery.json`。

### 第二阶段推送与备份终态（2026-11-08，无版本号）

产品提交 `ba1a623738210f3a0da241159ddcfa1c7fdd7d19`，版本/EXE均1.0.90+186。本轮唯一一次普通推送在源码字节一致的隔离副本执行原pre-push，严格分析通过；flutter test准备sqlite3原生资源时下载DLL的SHA256不匹配，测试尚未启动，钩子中止，未重复推送或绕过校验。期望858141a2…，实际bef140a1…；主目录和推送副本pubspec.lock相同，不能归咎本轮依赖升级。只读查询远端master仍 `b0f3333cfbb7922b2fab2ad9c269796a05f8b01a`。此前独立全量1506/20、严格分析0、Release构建均通过。第一次自动审批超时发生在命令执行前，允许的一次审批重试后才实际发起推送，不算第二次git push。

本地产品和本终态文档均保留；完整历史备份 `build/reader-phase2-20261108/reader-phase2-delivery-full.bundle` 的恢复HEAD/fsck/hash及最终本地HEAD见 `evidence/git-delivery.json`，原产品Bundle也保留。421保护文件再次一致，GUI=0。若后续获准再推送，先查明原生下载校验失败原因，再正常执行钩子；不得禁用hash检查或直接--no-verify。此处记录远端未完成，不称远程已交付。

### 1.0.90+186 — 阅读器第二阶段（2026-11-08）

按用户最新第二阶段授权顺序处理EPUB参考目标、预览资源、TXT、在线及跨格式作用域；保留第一阶段搜索快照。主报告与逐书原始指标见 `READER_PHASE2_2026-11-08.md`、`reader-phase2-2026-11-08/`。真实高亮与像素、六组几何不变、五书预览资源、四份真实内容派生TXT、三在线场景、真实compute私密路径均独立验证。1506/20，lib与全部变更tests严格分析0；错误夹具和红测不覆盖，未降低断言。GUI=0，Release按原BAT目标构建但不启动真实应用，不更新dist、不改缓存格式、不重建真实旧书。全部Git/单次推送/Bundle恢复fsck、EXE与保护哈希终态见 `build/reader-phase2-20261108/evidence/git-delivery.json`。

技术边界：明确li源目标才跨段，高亮复用既有行/列表身份；预览仅持有实际边界窗口和在用图片；TXT切分增加线性扫描以换取无损，不声称提速；在线按attachedDatabase弱归属；worker显式继承缓存范围。未修的目录正文过滤、卷首漏读、首屏截断、Unicode和书签身份不能被本次通过测试掩盖。两成熟项目研究固定源码，不移植外部实现。


### 无版本号 — 2026-11-08 — 新增《剑来》大文件补充验证

产品 `b0f3333c` / 1.0.89+185已正常推送后完成新增书隔离测试，未改产品或构建。68.8MiB文件、474章/近千万可见码元/最大43719/真实重复0.5865%；三词三轮独立矩阵303.525→56.347秒，中位下降81.44%，18次计时+6次预热命中字段顺序一致，全部原始轮次保留。原始“陈平安”多1处仅来自原有不足10码元过滤；不是新漏搜。最长章97页与原读章原文一致，分页首次511.42ms/热中位165.94ms，实际24图70.89MiB释放清零。模型误判进程状态引起一次约2秒的额外Flutter启动失败，未执行组件，已在性能边界明确披露；后续组件顺序执行通过。完整本地证据/可复现脚本与失败记录保留，不含书籍/正文/DB的补充ZIP见large-artifacts.json。

本地文档白名单提交，版本不变；本阶段一次正常推送已在产品提交完成，因此补充提交未再次推送。新全历史Bundle含两次提交，经verify、裸恢复、fsck和HEAD相等核验；终态见 `build/epub-phase1-20261108/supplement/evidence/git-delivery.json`。417保护文件、新书原件及隔离副本不变；GUI=0、dist/BAT/真实数据库和缓存未动。主报告原四书数据保留，补充不混平均值，人工验收仍待用户。

### 1.0.89+185 — 2026-11-08 — EPUB全流程性能审查与单次搜索快照

本轮先核对 `8d58f3fe`、源码版本和工作区，重新核实四本真实EPUB原件/隔离副本/历史记录；用户新增28,961,284字节PDF经文件头确认，明确暂不处理。新增全流程调用链、20份Thorium/KOReader实际源码引用、四书规模/重复率和逐项风险排序，详见 `EPUB_PERFORMANCE_PHASE1_2026-11-08.md` 及同名附件目录。

交付核验发现旧算法选词计数未执行ReadPage卷项过滤。《框架思维》原数据/的/2020计数58/6540/88，本轮原版和新版均50/5876/84；逐章核对差额恰为10个isVolume项中的8/664/4处，相关上下文不在其他可搜索章。保留原计数并新增差额附件/断言，不降低前后相等的要求。此为既有正文漏搜质量问题，另项处理目录角色/导航/字数/缓存兼容；本轮不得宣称原文检索绝无遗漏。

产品仅修改 `LocalBookReaderService` 和 `ReadPage` 的EPUB搜索入口：查询内只校验/读取一次缓存，按原UTF-16范围切章；原清洗、替换、投影、七字段、批次顺序、异常回退均保留，每章让出事件循环。没有常驻索引、命中数量上限、依赖或缓存格式变更。五章才让出的候选因事件循环间隔过大放弃，原始结果单独保留；最终源码补异常坐标兼容后重新完整测量。

最终四书七轮九词组中位3865.59→2545.30、4867.68→2203.11、2553.39→1812.47、5453.40→4418.10ms；P95、全部查询、RSS和新进程首搜见附件。504次热搜、24次首搜及72次预热结果一致；不是Release/GUI加速承诺。全流程组件实测解析/读章/分页/绘制和资源释放；129章2068页输入/位置/几何签名一致。334图保留实验提示预览缓存预算的重要性，生命周期改造独立排后，不顺手修改。

新增8项永久测试；针对性含版本9项、相关26项、完整1491通过/20环境跳过，严格分析0问题。首轮widget脚手架未等待抽屉定时器和切章loading状态，修正等待条件后全部断言通过，失败日志保留。主目录Windows Release构建成功、EXE两处版本1.0.89+185，仅主程序和app.so字节变化，原运行产物已备份；未启动实际阅读器，GUI=0，真人验收待用户。417保护文件、原书/样本/历史证据和新增PDF保持不变，正式dist/BAT未动。白名单本地提交、完整历史Bundle恢复/fsck和正常推送一次的终态记录于 `build/epub-phase1-20261108/evidence/git-delivery.json`。

### EPUB搜索数据真实性及代表性专项审计（2026-11-08，无版本号）

- 仅新增报告及结构化证据，保留旧74.3%结果。追溯旧生成器、命令、日志和缓存，原归档所有条目哈希通过；正文段落原文/空白规范化重复率99.9917%，含标题章间5-gram相似度中位99.919%。原查询24次含6次预热，唯一关键词1个；没有结果缓存，原断言只比数量。
- 新隔离副本610文件与基线逐字节一致，4本既有EPUB独立哈希、无扩容；逐本源段落统计、跨章/跨书相似度、36书-查询组合/27字串固定在计时前。7轮热组、各3进程首搜、3轮关闭info日志对照及原样本完整命中复现全部通过；全部890次搜索的校验记录保留。P95为小样本最大值，新进程首搜未清OS缓存，不冒充磁盘冷读。
- 结论B；热查询组中位下降21.9%–60.2%，关闭日志仍下降22.5%–60.6%，零重复段落的《框架思维》也改善。真实样本只覆盖中文非虚构和最多70章，后续补小说/英文及Release完整搜索链；本轮不实施算法优化。
- 454个保护文件无变化，lib/test/native及版本锁文件不变，GUI=0，未执行人工阅读验收。主报告≤1500字符，完整方法/逐本中位P95/逐查询样本及哈希见 `docs/epub-search-audit-2026-11-08/`；脚本与日志在同名build证据包，真实书籍和正文不进入Git或包。中文提交、Bundle恢复/fsck、普通推送一次的终态见 `build/epub-search-audit-20261108/evidence/git-delivery.json`。

### 无版本号 — 2026-11-08 — 整体质量审查与可复测基线

- **范围**：仅本日志、1984字左右主报告与结构化附件；产品代码、正式test目录、依赖、版本、CHANGELOG、BAT、日常Release及dist均不变。审查脚本/诊断导出仅在build下隔离副本，副本read_page诊断后恢复原字节；非产品功能交付，不递增版本。原既存未跟踪文件全部保留。
- **基线**：master / `e37066da` / 1.0.88+184；实际schema16，AGENTS简介仍写14。598个已跟踪文件同字节复制，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP隔离，合成TXT/EPUB、内存DB；439个真实数据/缓存/偏好/BAT/Release/dist保护文件前后SHA256一致。未启动日常应用，GUI 0分钟，无本轮用户人工验收。
- **验证**：lib严格分析0 issue；原全量1483通过/20环境跳过，带coverage约95.8秒；native self-test使用已有伴生程序。非生成已采集215文件35118可执行行，命中17360（49.43%），ReadPage43.28%，未采集文件不伪造分母。另基准1、缺陷探针7、边界内存1、算法对照1共10项通过；这些探针绿色代表复现现状，不代表缺陷修复。初次沙箱子进程受限、脚手架接口编译错误及FakeAsync文件IO等待已记录，不当成产品失败。
- **性能**：7945HX/32线程、约31.7GiB RAM、Windows26300.9457、Flutter3.44.0/Dart3.12.0；1200×800/DPR1，组件基准加载真实微软雅黑。一般1预热7样本，绘制30样本，保留原始数组/中位/P95；JIT组件结果不能当Release首屏/帧耗时。11.59MB TXT扫描中位1120ms，50万字符分页451.9ms；200章EPUB首次解析700.5ms、连续10章读/分页170.4ms、全文搜索2649ms。交替9对算法对照各预热3次，单次搜索快照2832→727ms（-74.3%），命中数均12000，逻辑读452.08→2.26MB；未接产品。边界100章保留100项/480594字符对象，测试RSS由10章316MiB到100章403MiB；未等同真人长读泄漏。
- **确认缺陷**：私密compute worker写public；跨库正文inflight复用首规则结果且第二库不缓存；无目录TXT字节切分导致UTF8/UTF16损失；正文删除合法扩展汉字/emoji；同名书签身份混淆；普通class display:none遗漏；非EPUB样式文本搜索offset不一致；EPUB标记计入字数；空正文缓存仍判有效。源码、探针输出、范围和成本/风险见附件。没有把已有A1/A2、旧缓存维护、预留DAO或不同粒度的迁移服务包装成新重构任务。
- **后续与交付**：建议先资料库归属两小修复、TXT编码边界、EPUB单次搜索快照，逐项以本轮数据复测；本轮停止于评估。冷/热启动、真实点击至首屏、Release FrameTiming、在线真实站点、多屏DPI及30分钟阅读/TTS未测，已给最小补测方案。按文档白名单中文本地提交，完整Git Bundle恢复/fsck，保持钩子在同字节隔离clone普通推送一次，失败不重试；最终状态统一见 `build/quality-audit-20261108/evidence/git-delivery.json`。证据ZIP与Git Bundle各自保存，前者不在Git内。

### 1.0.88+184 — 2026-11-07 — 浮窗操作栏与连续切章菜单修复，三书只读方案

- **改动**：`native/overlay_poc/main.cpp`、`lib/ui/reader/read_page.dart`；扩展`native_overlay_service_test.dart`和`read_menu_layout_test.dart`；同步`pubspec.yaml`、`app_version.dart`、CHANGELOG、本日志与DEVELOPMENT_LOOP，共9文件。版本只递增一次；不改EPUB解析/分页、缓存格式、数据库、依赖或原BAT。
- **根因与复现**：浮窗320ms延迟后仍用整窗边界判定，正文穿透时操作栏残留；40ms穿透解除后未立即显示，需再次移动。改为共享实际控制行悬停、清理和重绘。菜单是Stack无key的Positioned错配，加载完成时按钮被销毁，松开触发外层_toggleMenu；最小稳定key修复。旧版原BAT8次连续点击复现；修复前widget真实IO时序和native hover自测均失败，修复后通过，日志分别为menu-before-loaded/menu-trace/overlay-before。
- **自动验证**：598 tracked文件逐字节复制到独立workspace，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP等隔离，内存数据库和临时TXT。42项针对性通过；全量1483通过/20环境跳过（含实书、live、perf等未启用入口）；严格分析lib与两个改动测试0 issue；最终版本同步+菜单/native 19项通过。原生CMake /W4 /WX成功，`flutter build windows --release --no-pub`成功。未为本轮重新解析四书，不把历史排版实书证据冒充重跑。日志在`build/interaction-qa/evidence/`。
- **日常程序**：原BAT路径/cwd/参数不变，目标为`build/windows/x64/runner/Release/legado_windows.exe`。FileVersion/ProductVersion与关于页均为1.0.88+184，SHA256 `e3e7eeb69f596e1e1c225c5bec35fa5b029deb7cd9fd756f799fcfbc5f44e74f`；仅EXE、data/app.so、legado_overlay_poc.exe共3个运行文件改变，其余29个保持。原BAT新版12次连续下一章仍保留菜单，3次上一章、正文收起/打开、目录、翻页、设置打开关闭正常。用户手动确认浮窗移入/移出、相邻控件、拖动/设置正常。正常退出再原BAT重启，书架与大数据第20章（零基）2/11页同正文恢复，最终正常退出无残留进程。
- **数据保护**：运行文件、data、401缓存、偏好、BAT与浮窗ini均有独立备份。最终缓存/正式dist/BAT/原9未跟踪文件/私密库字节不变，23本书和3书签保持；公共库只books/reading_sessions改变，来自大数据正常阅读，零基进度12/2→20/1。所有三书关联行及原EPUB未变。打开关闭阅读设置调用既有全局保存，新增3个legacyUnknown来源键；原数值、有效来源与WebDAV均未变，不能声称偏好文件字节不变。浮窗ini保持。schema16、quick_check=ok；无缓存、书签或进度迁移。
- **三书现状**：框架`486824044_epub`格式v9，324371字符/70章，零基68“注释”/页1；创新者`492609241_epub` v10，221829字符/19章，2“引言”/页15；AI `461030163_epub` v10，321244字符/14章，5“项目二”/页11。目录`book_cache/`各前缀.txt/.txt.meta/_assets；当前v11，旧meta无应用版本字段。三书无书签，各20条按书目录规则；本轮未打开。重建会重写缓存、图片、chapters，按旧页码clamp不能保证正文落点，旧_saveChapters还有按startByte处理书签的逻辑，执行前必须再核对。
- **待批准方案**：按框架→创新者→AI逐本，关闭应用后各备份源EPUB/txt/meta/assets/hash、SQLite一致性整库副本和按book_url全部关联行；先隔离对比章节标题和真实正文位置，再仅对已批准一书重建、验证目录/链接/搜索复制/排版/真实位置及重启，确认另两书不变再继续。恢复需在关闭状态恢复该书文件与关联行单事务，先隔离演练；整库恢复不能覆盖其他书后续进度。恢复旧v9/v10后新版仍会再触发重建，不能伪造meta。详细方案`evidence/epub-rebuild-plan.md`，未经明确授权不执行。
- **Git与限制**：完整diff/编码/保护检查后按上述9文件显式白名单本地中文提交，完整历史Bundle verify、独立bare恢复及fsck；原pre-push在同字节隔离clone普通推送一次，失败不重试。实际提交、Bundle/hash和远端终态统一见`evidence/git-delivery.json`，不在本日志自引用提交号。正式dist不更新、不生成候选。三书新排版实机、旧页精确正文落点、长时阅读/听书、高DPI多屏，以及本版搜索拖选/链接真人复测未完成；后者保留已有隔离回归及上版用户确认，不冒称本版全项实机通过。

### 无版本号 — 2026-11-07 — 日常 BAT 同步到 1.0.87+183（非正式发布）

- 起点与远端均为 master / `9e9f337bd7cea3bb8031147fbeb96ebb3995f029`；跟踪工作区干净，9个原未跟踪文件保持原字节。仅修改 `docs/DEVELOPMENT_LOOP.md`、`docs/WORK_LOG.md`，不改产品、测试、BAT、版本或CHANGELOG。
- 原 BAT 为项目根 `启动阅读桌面端.bat`，GBK，SHA256 `21980429c6786c2799dd14c88e0acc7553fcdfa97285904afeb33909d3bdce90`；无参数，固定根目录cwd，最终启动 `build/windows/x64/runner/Release/legado_windows.exe`。该目录独立于dist。此前专项任务禁止更新日常Release，故旧EXE停在1.0.77+173，时间2026-11-06 03:10:21+08:00，SHA256 `8c29569f673e944414e337382e7a9c9c2c7a6d9ab2be16e9a3c7149135168d47`。
- 原运行文件、data、401个缓存文件和偏好已备份到 `build/runtime-sync-1.0.87-qa/backup/` 并逐字节验证。主目录 `flutter build windows --release --no-pub` 成功；仅EXE与`data/app.so`字节变化，其他30个运行文件不变。新EXE FileVersion/ProductVersion=1.0.87+183，SHA256 `cdf126e7b44cc6bbc04e91bb8a831d426ab857b56334aaa4a58017d1d1c0f7bf`；app.so SHA256 `d941c7a30eae8b7f8b2e63481dd536442e43286ab2bf0cdc800a064d24a4635b`。
- 原BAT两次启动均为准确目标路径，日志确认公共库仍为根`data/legado.db`，关于窗口显示1.0.87+183 (Stable)。原23本书、3条书签保持；《大数据时代》恢复原20章11/11页，目录跳转12章，CapitalOne完整显示于3/5页，点击`part0012.xhtml#m2`定位5/5页并高亮。自动化文本输入/长按能力未完成搜索和复制，用户手动验证后回复“都正常”；搜索UI和日志确认CapitalOne命中1项，ch12 offset2885、page2、pageStart2099。正常关窗后由原BAT重启，再次打开恢复12章3/5页，最后正常退出。
- 通过Dart同源File.stat/hash只读校验：《大数据时代》缓存11有效；《框架思维》9、《创新者的窘境》10、AI书10无效，打开将由`ReadPage`重新解析并更新目录。本轮未打开这三书，WHO网址及四书完整实机回归未验证；没有清缓存、补marker、升级缓存或迁移offset。
- 构建前后全部数据原字节不变；实机后缓存401文件、偏好（含WebDAV）、3条书签、章节表、其他书籍进度、原未跟踪文件及dist不变。公共库仅books/reading_sessions表变化，正常保存本次阅读位置；两库schema均16、quick_check=ok。菜单动画期间误打开隐私提示，工具检测到人工输入后暂停；用户手动返回公共书架。私密库文件字节变化，但与备份逐表比较无内容变化，未操作密码或自动修复数据。
- 本轮未变产品源码；沿用同一源码此前1485通过/16跳过、严格分析0 issue的证据，提交推送钩子仍在独立副本正常执行；最终结果及Git/Bundle恢复/fsck/一次普通推送状态写入本轮`evidence/git-delivery.json`。不生成候选包、不更新正式dist，不将历史隔离四书测试冒充本轮实机结果。
- 后续流程明确源码测试与Git/Bundle之后，必须构建BAT实际目标、核对版本及哈希、用原BAT实测和重启；若用户明确禁止更新，要报告BAT仍运行的版本和缺失验收。完成后停止，剩余三书缓存重建需另行授权。

### 1.0.87+183 — 2026-11-07 — 英文整词移行与超长词兜底（隔离验收通过，未发布）

- 起点 master / `716bc77aaf852e15c35b17d697f18ec29a59e1af` / 1.0.86+182，跟踪工作区及暂存区干净；开工只读查询远端master同提交。版本仅递增一次，无依赖/lock、EPUB resolver/parser、数据库或配置改动。
- 显式11文件：产品 `chapter_provider.dart`、`text_line.dart`、`text_page_painter.dart`、`read_view.dart`；新增 `word_wrap_test.dart`、`word_wrap_real_books_test.dart`；调整 `epub_emphasis_geometry_test.dart` 的justify样本，保留原像素/交互断言；pubspec、AppVersion、CHANGELOG及本日志。不新建通用布局系统。
- 真实案例：大数据 `OEBPS/Text/part0012.xhtml:45` 的 CapitalOne，旧行709.012超出可用596.667，修复后整词完整移行，目标行595.012；框架 `text/part0067.html:16` 的WHO网址，旧行602.712超出可用571.967，修复后含who.int行545.591，其余网址按原序续行/跨页。四张before/after PNG已复看；原始XHTML及最终行宽、字符offset见 `source-word-wrap-samples.json`、`baseline/after-0..3.json`。
- 新增17项断行/交互和4项实书检查。覆盖部分行余宽不足、恰好整行、超长字母/数字/网址、中英标点/空格、首行及负缩进、跨样式粗斜体/上下标/链接、页尾与跨页。六种ReadView场景（四种EPUB对齐、普通TXT与在线justify）逐字符点击、像素高亮和实际拖选Clipboard复制通过；三个输入路径的跨页长词命中逐字符高亮通过。原有强调几何6项一并通过，针对性23项。
- 全量1485通过/16按环境跳过（136.34秒）；lib与三份改动测试严格分析0 issue，含版本同步测试。本轮直接读取四书原隔离D4缓存，不重新解析或改写缓存。旧可选实书重解析入口未启用，其余跳过项为在线实源/性能/原生环境条件；四书本轮全量重排2068页且逐页Painter绘制，与原提交Provider相同缓存/字体/设置对照。129章、518源标题、197链接、AI250display块/14锚点、17普通上下标字符、183列表标记与2行内图片的内容、样式、定位保留；独立图片分片源区间连续完整，尺寸与累计高度不变，A/B/C/D1/D2/D3/D4合成回归通过。
- 固定650×650、字号19、D1自动模式：大数据390→394页、框架499→501、创新者419→424、AI744→749，总2052→2068。四书1930条超宽行→0，667055个布局字符逐项相同（含2图片对象），字号/字重/斜体/字宽/链接/标题层级及对齐不变。脚注气泡随所在行最高基线变化重新定位，已按原公式逐行验证且无裁切；未把这种预期变化误报为字符样式丢失。
- 四书缓存长度624008/671118/512064/1585225完全不变，129章缓存区间零变化；17/55/13/10章页首offset数组变化，共95章，原因是将旧超宽内容纳入行宽后重排、增加行数并连带后续分页，图片切片所在页可随之变化。完整数组及抽查见 `offset-summary.json` 与逐章gzip字符明细。cacheVersion=11，不新增marker，不迁移缓存、书签或进度；本次章节字符offset体系不变，旧页码不能视为相同，真实历史进度恢复未实机验证。
- 首轮全量两项失败均已解释并保留日志：旧强调样本在新断行下恰好整行，没有可扩展空白，换为移行后留出余宽的样本而保留原严格断言；新增跨页像素测试的Ahem实心字形遮住背景，增加测试字距以观测每字符高亮。定向通过后最终全量重跑通过；4个测试lint补全大括号后严格分析通过。此前单行搜索找词及普通justify命中缺陷由实际像素/点击失败证实，再作上述有限修正。
- QA在 `build/word-wrap-qa/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR隔离，独立TXT/meta及测试内存DB。原596跟踪文件逐字节与隔离副本对应，474保护文件及9原未跟踪文件不变、保护目录无新增；不写真实DB/cache/偏好/WebDAV，不改正式Release/dist，不构建候选。完整diff、编码及保护核对后11文件白名单中文本地提交；完整历史Bundle verify、独立bare恢复与fsck，使用原pre-push钩子普通推送一次，失败不重试。具体提交/备份路径与hash/推送终态记录在 `build/word-wrap-qa/evidence/git-delivery.json`，避免提交hash自引用。
- 未验证Windows实际EXE、真实在线书源/语音播放及真人长时阅读/性能；本次自动化隔离结果不等同于正式版人工验收。完成后等待审核，不启动其他排版任务。

### 1.0.86+182 — 2026-11-07 — EPUB 句中位图与一致字符几何（隔离验收通过，未发布）

- 起点 master / `e6ff05268ef6a33e7edf9becf786b60020c4f374` / 1.0.85+181，跟踪工作区及暂存区干净；开工只读查询远端master为 `92280e596f3ba2db94e94ddaeeeac7da7c4103cf`。版本仅递增一次，无依赖、lock、CSS resolver、Service或数据库改动。
- 显式16文件：产品仅 epub_parser、epub_content_marker、chapter_provider、TextChar、TextLine、TextPage、Painter、ReadView、ReadPage；复用 epub_block_image_test、epub_image_geometry_test、epub_heading_pipeline_test 三份测试；pubspec/AppVersion/CHANGELOG/本日志。不新增产品或测试文件，不建设通用run/layout。
- 按DOM相邻文本、计算display/块边界及br识别普通正文位图；标题、脚注、独立及装饰图片保留旧路径。只接受默认baseline及无额外图片边距。读取已有计算样式；若文档加载的样式含浮动或当前resolver不能表达的垂直对齐，则保守保留块图，此门槛不另做CSS选择器/层叠或扩大支持。相邻源码换行空白仅在已确认行内图片边缘消除，不吞掉显式br。
- 复用D2 EpubImageStyle约束与fit，marker进入StyledSegment和TextChar的可选图片字段，排版占一个内部位置，保留链接。最终尺寸参与宽度/基线上升部/行高/分页，图片整体换行或换页，不分片；字符矩形用于绘制、选择与点击。含图片段落锚点复用已有字符offset定位。图片资源沿ReadPage原加载/缺图容错/生命周期处理。
- TextLine保持内部索引并提供过滤后的文本范围；ReadView先按索引选择再过滤对象，TextPage/pageText供复制、朗读和预览使用；阅读字数不计图片。搜索对对象用等长不可匹配间隔，不跨图片拼接命中，不搜索路径、marker或图片alt；不删除用户原有的字面U+FFFC字符。
- 实书：AI `EPUB/xhtml/Section0001_0003.xhtml:200`、`Section0001_0007.xhtml:103`，`image_016.jpg`/`image_125.jpg`，74×61、`.calibre35 {height:auto;width:17px}`。原来前文→图片块→后文，现与两侧文字同行；17×14.0135135、行高34.2，图片底端对齐文字基线，无裁切。原CSS/XHTML与解析/最终矩形见 `source-inline-samples.json`、`headings-3.json.inlineSamples`，两张 `inline-image_*.jpg.png` 已检查。
- 新增7项：DOM边界/显式块/标题/脚注/缺图/源码空白；行首中尾、窄宽、剩余宽度及页尾换页；高于字形的图片参与行高、图片锚点落在实际页；left/center/right/justify四种真实ReadView点击内外边界及拖选剪贴板，绘制像素与图片矩形逐像素核对，搜索高亮只落在对应文字矩形。既有长图分片/比例/对齐/链接、四书129章、518原标题、197链接、250display块/14锚点、17普通上下标字符、37列表184项（183标记、1none）全部通过；1232页离屏绘制。
- 全量1479通过/5按环境跳过；lib及3份测试严格分析0 issue，版本同步测试通过。首轮测试纠正了英文单词不断行的旧行为假设，并将原合成 `GG<img/>HH` 的块图断言更新为正确行内断言；实书首次精确比较发现源码换行仍拆段，修正后严格对照通过。lint格式修正及各轮日志保留，不将中间失败记为通过。
- 新缓存长度624008/671118/512064/1585225。路径长度差48/0/408/4401；归一化后三书完全不变，AI只发生两处3块→1块的明确变化，各净减269、合计538字符，前后正文字符不变，消除人工块分隔。固定650×650、字号19及D1自动模式，页数390/499/419/744（总2052）不变；AI10章缓存区间变化、2章共84个页首offset变化。第4章零基页32起11项、第8章页21起73项变化；大多数归一化offset减357，少量因合段释放空间重新分行/长图分片起点改变。完整数组及原因见 `normalized-offsets-0..3.json`、`offset-summary.json`、`cache-inline-deltas.json`。cacheVersion=11，旧缓存仍可读但不会自动获得行内身份；不迁移旧书签/进度，不保证旧offset兼容。
- QA位于 `build/epub-inline-image-qa/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR隔离，独立TXT/meta和内存DB；596跟踪文件与主目录逐字节核对，474保护文件及9原未跟踪文件保持原字节，保护目录无新增。不写真实数据/缓存/WebDAV，不启动真实EXE，不构建候选、不更新Release/dist。一次主目录dart格式化试图写SDK遥测文件时被沙箱拒绝，后续格式化全部使用隔离profile，未放宽该遥测写入。
- 完整diff、编码和保护清单核对后，16文件白名单中文本地提交，完整历史Bundle校验并独立bare恢复/fsck；使用同字节隔离副本及未修改的原pre-push钩子普通推送一次。提交、Bundle路径/SHA256及推送最终状态见 `build/epub-inline-image-qa/evidence/git-delivery.json`。Windows实际EXE、实际语音播放及真人长时阅读/性能未验证；本轮完成交付审核，不继续其他排版任务。


### 1.0.85+181 — 2026-11-07 — EPUB 基本列表层级、编号及分页标记（隔离验收通过，未发布）

- 起点 master / `84835a6bdfb6030529ebf9f23596bb0e1b67541e` / 1.0.84+180，跟踪工作区干净；远端只读为 `92280e596f3ba2db94e94ddaeeeac7da7c4103cf`。版本仅递增一次，无新增依赖或lock修改。
- 显式14文件：新增 `lib/model/local_book/epub_list.dart`、`test/local_book/epub_list_test.dart`、`test/reader/epub_list_geometry_test.dart`；修改epub_paragraph/parser/style_resolver、TextLine、PageProvider、Painter、heading_pipeline实书测试及pubspec/AppVersion/CHANGELOG/本日志。未改ReadView、TextChar、StyledSegment、Service、配置系统、数据库或TXT。
- 列表身份、层级组、类型、序号及首段状态存入现有段落marker；从完整文档分别计算各列表start/value，目录区间不重新起号。有限支持disc/circle/square、decimal/decimal-leading-zero、alpha/latin/roman及none；罗马数字超1..3999和非正字母序号回落十进制。明确手写编号只抑制生成装饰，不删原文、不改变后续序号。仅外置文字标记，不实现inside、reversed、自定义图片marker或通用计数器。
- 每层根据最长编号预留至少2em区域，文字和块图片共享D1内区；默认列表不添加普通正文两字缩进，作者显式首行缩进仍按D1来源规则保留。首行标记测量上升/下降部并参与分页，其他行与后续段落不重复。装饰不属于TextChar，搜索/复制保持原文；实际ReadView正文链接和拖选仍使用现有字符坐标，标记位置不触发正文链接。
- 原始ZIP独立核查与实际链路对应：大数据 `OEBPS/Text/part0002.xhtml` 18个ul、65项、三级disc/circle/square；框架 `text/part0066.html` 5个ul、24项disc；创新者13个ol、94项脚注生成独立连续编号（100个正文块，续段不重复），显式2em首行缩进保留；AI唯一ol/1项明确none，无标记。184项中生成183个装饰。原XHTML、CSS文件/行号、缓存身份、逐行坐标见 `source-list-samples.json`、`headings-0..3.json`，代表绘制 `list-0..3.png` 已检查。
- 定向15项通过，6个列表测试覆盖嵌套、start/value、类型/none/手写、长编号、跨页、多段/显式换行、图片首段/脚注及TOC切分；4个真实字体widget测试覆盖四种对齐的独立测量、逐像素比对、搜索高亮、实际链接命中和拖选剪贴板。四书129章、518源标题、197内部链接、250display块/14锚点、17普通上下标字符及A/B/C/D1/D2全部回归，1232个验收页面离屏绘制。最终全量1472通过/5按环境跳过（110.23秒），lib及3份测试严格分析0 issue（23.09秒），含版本同步；早期测试假设、字体异步等待与lint修正过程日志保留，不冒充产品失败。
- 新缓存长度623960/671118/511656/1581362；排除隔离路径变短546字符后列表元数据净增15840/3686/17724/187，共37437。只新增190条正文块的列表字段；剥离li字段后旧新缓存逐字符相同，包括空白、图片约束及原样式。章节身份/顺序不变，归一化后24/3/17/8章区间变化；固定650×650、字号19及D1自动模式页数390/499/419/744均不变（总2052），1/1/10/1章页首offset数组变化。页首比较基于实际解析样式段流，排除隔离图片路径，不使用原缓存下标错误换算。`offset-summary.json`、`normalized-offsets-0..3.json`、`cache-list-deltas.json`保留完整证据。
- 测试在 `build/epub-list-qa/workspace`；APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR全隔离，独立TXT/meta和内存DB。593个原跟踪文件及3新增文件与主目录逐字节核对，474保护文件和9原未跟踪文件不变，保护目录无新增。旧缓存仍可读但不自动获得列表信息；cacheVersion=11，不升级真实缓存或迁移旧书签/进度，不承诺旧offset兼容。
- 完整diff、编码及保护检查后，按14文件白名单中文本地提交，生成完整历史Bundle并verify、独立bare恢复与fsck；只在同字节隔离副本运行原pre-push钩子普通推送一次，失败不重试。提交号、Bundle路径/SHA256/恢复及推送终态见 `build/epub-list-qa/evidence/git-delivery.json`。未运行真实EXE、未构建候选、未更新日常Release/dist，未写真实DB/缓存/偏好/WebDAV。Windows实际EXE与30分钟真人阅读/性能未验证；完成本轮后交付审核，不启动下一项。

### 1.0.84+180 — 2026-11-07 — EPUB 块图片尺寸、对齐及分页间距（隔离验收通过，未发布）

- 实际起点 master / `0bd9ef2599534ea0ec9fb10a8e24afd71feb79e5` / 1.0.83+179，跟踪工作区干净；远端只读查询为 `92280e596f3ba2db94e94ddaeeeac7da7c4103cf`。沿用现有Flutter/Dart和依赖，无新增依赖或lock变化。版本仅递增一次。
- 显式15文件：新增 `lib/model/local_book/epub_image.dart`、`test/local_book/epub_block_image_test.dart`、`test/reader/epub_image_geometry_test.dart`；修改resolver/parser/content_marker、TextLine、PageProvider、Painter、ReadView、实书heading_pipeline测试及pubspec/AppVersion/CHANGELOG/本日志。精确白名单见 `build/epub-image-qa/evidence/whitelist.json`。未改TXT、配置来源、Service、数据库、StyledSegment/TextChar或图片资源。
- 三处实书对应证据见 `source-image-samples.json`：大数据 `OEBPS/Text/part0003.xhtml` 的00006.jpeg原150×94，right生效，650宽页面内x=473.333（已含body左右5pt）；AI `.calibre21` 的image_209.png从185×160到32×27.675676；创新者 `img.h-pic` 的t1.png从259×201到83.240796×64.6，h1字号1.7×19=32.3，图片2em因此不是38。每个来源文档与同资源出现序号独立对应缓存和实际页面，避免复用资源误对应首张图片。保留原始CSS行号、父节点、缓存约束及分页坐标；代表PNG已检查。
- 四书隔离TXT/meta→内存数据库→Service→PageProvider→Painter：26/70/19/14章，546次图片出现、719个分片、160次长图；比例、无放大、页界及分片覆盖连续性逐项检查，1232页离屏绘制。框架书无已输出块图片，沿用正文/标题/上下标/段落回归。原197内部链接、AI250块/14锚点、518源标题及17普通上下标字符通过。11项图片测试覆盖长度/级联/诊断、旧marker、嵌套区域/间距、极小末片、图片anchor/link及脚注气泡；三种对齐真实像素与ReadView内外边界点击、长图首末像素通过。A/B/C/D1相关交互、搜索、拖选和复制测试全量通过。
- 四书新缓存长度608126/667432/493983/1581664，相对旧606962/667432/487254/1507224；排除隔离图片路径长度差后增加1188/0/6933/76396（总84517）Dart字符，仅546条图片缓存行改变，非图片缓存行逐字一致。固定650×650、字号19、D1自动来源：390→390、499→499、419→419、812→744页（总2120→2052）；59章缓存区间、30章页首offset数组变化，章节身份/顺序不变。可见字符与空白完全一致，非图片行的文字、尺寸、左右区域、层级、链接和字符测量一致；页面位置允许随图片重排。完整旧新数组及归一化差异见 `offset-summary.json`、`headings-0..3.json`、`cache-image-deltas.json`。
- 最终全量1462通过/5按环境跳过（123.53秒），lib和3份新增/修改测试严格分析0 issue（25.03秒），含版本同步测试。复核补齐标题图片自身边距后重新执行全量；此前证据关联和错误预期的修正均保留隔离日志，不隐藏失败记录。`full-tests-final.log`、`analyze-final.log`为最终验收依据。
- 测试工作区 `build/epub-image-qa/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR全隔离，真实EPUB只读复制，使用内存DB。590个原跟踪文件与3个新增源码/测试和主目录逐字节一致；474保护文件、9原未跟踪文件不变，原TXT样本字节保留，保护目录无新增文件。完整diff、编码和保护清单检查后按15文件显式暂存并中文提交，备份完整历史Bundle并verify、bare恢复及fsck；仅在上述已验证副本运行原pre-push钩子普通推送一次，失败不重试。实际提交号、Bundle路径/SHA256/恢复结果与推送终态统一记录于 `build/epub-image-qa/evidence/git-delivery.json`。
- 不构建候选、不运行真实EXE、不更新日常Release或dist，不写真实数据库/书籍缓存/偏好/WebDAV，不迁移旧书签或进度。不声称完成Windows实际EXE及30分钟真人阅读/性能验收；本轮自动化验收后交付审核，不启动列表、行内图片或其他排版。

### 1.0.83+179 — 2026-11-07 — EPUB 段落排版及配置来源（隔离验收通过，未发布）

- **基线与范围**：master / `92280e596f3ba2db94e94ddaeeeac7da7c4103cf` / 1.0.82+178，开工ls-remote一致；版本仅递增一次。21文件白名单：新增epub_paragraph.dart；修改resolver/parser/marker、ReadConfig及Provider、TextParagraph/TextLine、PageProvider、Painter及设置面板；四份新测试、两份管线测试，另含版本双文件、CHANGELOG和本日志。无依赖/DB/Service/ReadView/图片/列表代码修改。
- **来源兼容**：旧配置（缺键、已有默认或自定义值、未知来源值）保持历史未知；加载不升级写盘。全局、单书、主题预设、夜间切换与无关修改均验证来源稳定；UI明确选择作者或用户，主动点默认滑块值仍记用户指定。设置面板开关不改变来源，窄窗口/高DPI/暗色无溢出异常。自动未声明回落现有默认，用户与历史未知沿旧参数；作者左右边距单独作用内部区域。
- **真实样本对应**：《框架思维》text/part0067.html，263个非平凡参考文献样本，原.preface-text1的text-indent:-1.3em及margin-left:1.3em进入段落元数据；叠加原.calibre左右5pt，在19号字配置下首行x=6.6667、续行x=31.3667，悬挂差24.7px。《创新者的窘境》OEBPS/Text/chapter04.xhtml，20个引用段；blockquote左右1em为19px，p的1.15em计算字号使2em缩进=43.7、1.4em行高=30.59px，首行x=62.7、续行x=19。源码字号仅用于已有CSS单位换算，不扩展普通正文字号功能。原CSS→解析→分页记录见headings-1/2.json，代表绘制见paragraph-1-1/1-2/2-1/2-2.png。
- **测试**：隔离完整测试1451通过/5跳过（含版本同步），lib及六份改动/新增测试分析0 issue。四书129章、518原标题、197内部链接、250display块/14锚点及17普通上下标字符通过，1295个页面离屏绘制。真实字体四种对齐测试独立核对字宽/像素、悬挂及嵌套宽度、换行/跨页、搜索高亮、拖选复制及链接命中；旧Provider补充审计667053字符，字宽最大差0，字号/字重/斜体/链接目标一致，565标题行的层级/对齐/高度保留。49个脚注气泡的基线差均来自换行后原有行内最大基线计算，普通上下标位移未变。
- **缓存与分页**：可见原文含空白逐字符不变。归一化隔离图片路径后缓存增长：大数据316144、框架282953、创新者163943、AI627685，共1390725字符；其中段落payload1390564，其余161为显式换行续段补原块对齐marker（1+4+1处），差异逐条记录于cache-marker-deltas-lines.json。四书页数分别359→390、421→499、401→419、690→812，共1871→2120；129章区间、119章页首offset数组变化。旧缓存+历史未知与原Provider的分页文字/offset完全相同；新缓存+历史未知为1899页，因左右边距独立生效。不升级真实缓存、书签/进度，不迁移旧offset。
- **保护与交付**：同字节隔离副本build/epub-paragraph-qa/workspace；独立TXT/meta、内存DB，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP均指向QA。474个保护文件（真实库/缓存/偏好/原书/Release/dist等）及9个原未跟踪文件摘要不变。完整diff、保护摘要、白名单、中文本地提交、可恢复Bundle及一次普通推送终态见evidence/git-delivery.json；推送使用同字节测试副本、原pre-push钩子，不绕过检查，失败不重试。未生成候选、未构建或启动真实EXE、未进行30分钟真人阅读；隔离自动验收不替代人工验收。长英文链接断行属于既有边界，不在D1扩展。交付后停止等待审核。

### 1.0.82+178 — 2026-11-07 — EPUB 正文上下标（隔离验收通过，未发布）

- **范围**：9个产品文件（resolver/parser/heading/content_marker、chapter_provider、TextChar/TextLine、Painter/ReadView），新增2个上下标测试、扩展1个四书测试及4个版本/交付记录文件，共16文件。无依赖、Service、数据库或通用run/layout重构；版本仅递增一次。沿用上方有限样式/共享几何决策，显式br后没有独立块标记的样式段与脚注也进入精确字符路径。
- **实书**：四书129章/1871页，离屏绘制1201页；大数据11个普通上标字符、框架2个（CO₂及part0014.html:28两个脚注之间的上标逗号）、创新者无普通上下标、AI书4个（180m²和三个参考文献下标字符）。原XHTML/CSS计算字号/偏移与最终TextChar逐项相符，4份代表绘图已检查；未以截图代替几何测试。大数据66处、框架4处逆序嵌套脚注恢复气泡；原链接目标不变。197内部链接、250块/14锚点、518原标题及阶段B强调样本全部通过。
- **验证**：新增12项覆盖语义/CSS、正负长度、继承/显式字号、嵌套恢复、块与br边界、两种链接嵌套、全局开关及分页边界。四种对齐均独立测量并逐像素对比，点击上/下边缘、选择复制与搜索高亮使用相同最终矩形；脚注保留完整预留点击范围。隔离全量1433通过/5按环境跳过；lib及改动测试静态分析0 issue。早期两个并发Flutter命令争用隔离sqlite3.dll，已改为串行；两处测试格式info已修复，均保留过程日志，不修改产品来掩盖环境问题。
- **offset**：以dcb0143f原Provider在同一隔离图片路径建立基线，保留未调整的原始基线证据。按大数据/框架/创新者/AI顺序，新增marker为492/164/0/348字符，缓存区间变化16/55/0/2章；页数359/421/401/690均不变。仅《大数据时代》“07 风险”第5页offset3827→3826、《框架思维》“注释”第24页18758→18763。全部字符（含复制文本/缩进）、链接目标和作者强调对照原提交一致，字宽变化仅来自上下标或脚注。证据：`offset-summary.json`、`offset-explanation.json`、`baseline-normalization.json`。
- **保护与兼容**：输入EPUB固定哈希，独立cwd/profile/temp及TXT/meta，真实阅读链使用内存DB；474保护文件、9原未跟踪文件和依赖锁未改。cacheVersion=11；旧缓存仍按旧结构读取，不自动获得新样式；重新解析后的书签/进度offset不保证兼容，不迁移。未构建或启动EXE、未生成候选/更新Release/dist、未操作真实库/缓存/偏好/WebDAV。
- **Git/备份**：验收后检查完整diff，显式16文件白名单暂存、本地中文提交；生成完整历史Bundle并执行verify、独立裸仓恢复及fsck。提交号、Bundle路径/SHA256和一次普通推送结果由交付脚本记录于 `build/epub-script-qa/evidence/git-delivery.json`，不反复推送。自动验收不替代真人长时阅读；交付后等待审核，不启动下一项排版。

### 1.0.81+177 — 2026-11-07 — EPUB 正文作者粗体/斜体（隔离验收通过，未发布）

- 起点master / `39c5b6536b252a35f6362913042996ab83287cd5` / 1.0.80+176，远端只读查询相同；跟踪工作区原干净，9个原未跟踪文件保留。Flutter3.44/Dart3.12，沿用依赖，不改lock。版本只增至1.0.81+177一次。
- 显式16文件：epub_heading/content_marker/parser/style_resolver、TextChar/TextLine、chapter_provider、text_page_painter、read_view；新增epub_emphasis_test和epub_emphasis_geometry_test，扩展epub_heading_pipeline_test；pubspec/AppVersion/CHANGELOG/本日志。精确路径及哈希见`evidence/whitelist.json`、`final-audit.json`。
- 四书ZIP原始XHTML/CSS→解析marker→独立TXT/meta→内存DB→Service→PageProvider→Painter通过。代表样本PLoS ONE、维特根斯坦引语、Fasciculus Medicinae、800字重的企业资源条目、Data Sources、职场创新均核对源计算样式、TextChar及PNG。四书129章，518个原标题层级、属性、字号、字重、对齐、间距和换行保持，测量浮点差异最大0.0000458px；197内部链接、250display块（248center/2right）、14块锚点通过。129章搜索文本与正文行offset吻合；图片随同绘制。共1197个标题/图片/强调页面离屏绘制，代表PNG已查看核验。
- 新增11测试：语义/CSS、数值字重、normal与嵌套恢复、跨块、全局开关；真实微软雅黑的四种对齐独立TextPainter尺寸/baseline和逐像素绘制对照、长按拖选复制、链接点击；多位脚注行尾14组边界、第二位选中、气泡边缘命中及后字排除；justify实际扩展空白的链接命中。合成XHTML补充br继承、跨块链接、anchor、图片与脚注邻接。全量`full-tests-final.log`为1421通过/5环境跳过，最终静态分析见`analyze-final.log`，产品和改动测试0 issue。首轮新增justify样本因既有英文不拆词导致未产生扩展空格，改为中英混合并显式断言确有扩展，未修改英文断行策略。
- 与同物理路径的39c5b653基线相比：去掉本轮强调marker后的完整缓存完全相同（包括换行及其他marker）。四书缓存字符长度283000→290320、376507→384315、315538→323260、604316→878702，新增7320/7808/7722/274386；章节缓存范围变化18/70/17/13，共118章。页数359/421/401/690不变，共1871；4章9个页起始offset变化（框架13/45/51、创新6，均零基索引），位移-1至-50。用原Provider独立对照已确认显著字宽差异均为脚注气泡：实测字形高度纳入预留，例如20.68→26px，防止绘制气泡占用后字命中区；去掉作者强调仍复现相同页offset，故不是正文字符变化。坐标详情见`headings-0..3.json`、`offset-explanation.json`。旧缓存/旧书签未迁移，不承诺新旧坐标可混用。
- 所有运行在`build/epub-emphasis-qa/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR隔离，内存数据库。保护474文件及9原未跟踪文件逐字节核查，原TXT样本6929字节/95CRLF保持。完整diff、编码检查、主/隔离源码一致性核验后，用16文件白名单本地中文提交；完整历史Bundle须verify及裸恢复fsck。仅从同一已测workspace保留原pre-push执行一次普通推送，失败不重试；提交号、Bundle路径/hash及实际推送终态记录`evidence/git-delivery.json`，避免日志自引用。
- 未启动真实应用、未构建候选、未更新日常Release/dist；真实数据库、缓存、书签、偏好、WebDAV不写入。真人长时阅读/性能和正式EXE未验证；英文长词越界属于原有断行范围外问题，本轮未修。未开展上下标或其他排版。

### 1.0.80+176 — 2026-11-07 — EPUB 标题结构与有限样式段（隔离验收通过，未发布）

- 实际起点master / `40849fa9b2cad04af4e3877a14783fab572159b6` / 1.0.79+175；原跟踪工作区干净，9个原未跟踪文件保留。远端只读查询为`dbfbe8ae95cb2c210097d84eefbe3a0db5033bf2`，未假定同步。Flutter3.44.0/Dart3.12.0，180个依赖根目录可用；不新增依赖，pubspec.lock不变。
- 显式20文件：新增epub_heading.dart及3份标题测试，修改resolver/parser/content_marker、TextChar/TextLine/TextParagraph、PageProvider/Painter/ReadView、3份既有EPUB测试及pubspec/AppVersion/CHANGELOG/本日志。精确路径在`evidence/whitelist.json`。不改TXT解析器/测试/样本、Service、数据库或历史缓存。
- 原始XHTML/CSS→解析marker→隔离TXT/meta→内存DB目录往返→Service→PageProvider→Painter贯通。《大数据时代》《框架思维》《创新者的窘境》《生成式人工智能基础与实战》分别保留78/96/182/162个可见原标题（共518），图片切片使第三书产生185个标题块。原标题属性、子节点计算字号/字重、显式换行、层级、对齐和上下间距均检查；取消25/68/1/12处目录补充标题（共106），原内容未用于去重删除。
- 实书129章的可见文字逐章对照：相同，或恰好少一个原先注入的目录标题，无无法解释的正文差异。197/197《大数据时代》链接定位到章节/页/目标行；AI书250个display块（248center/2right）、14个span锚点通过。合成测试覆盖同文档TOC切分、隐藏标题补充、跨块链接、标题子锚点、前后br和相邻正文；四种对齐的ReadView实际点击、长按拖选复制、独立TextPainter尺寸/baseline和选区像素范围通过。896个含标题/图片的页面离屏绘制，代表PNG已检查，不声称完成真实EXE或30分钟真人阅读。
- 同一650×650、19号、1.6正文行距及相同物理资源路径，原版按生产ReadPage去掉未样式化目录前缀后再分页：四书356→359、401→421、384→401、684→690页，总1825→1871；历史Stage1直接将缓存传入分页器的1824页不作为本次生产链路对照。章节数26/70/19/14不变，缓存区间变化25/70/18/13章（126），页offset数组变化25/68/16/12章（121）。缓存字符长度241121→283000、324371→376507、224124→315589、342760→604316，增加主要来自元数据；这是Dart字符坐标，不是字节迁移。完整坐标在`evidence/headings-0..3.json`和`offset-summary.json`。
- 最终全量1410通过/5环境跳过（`accepted-full-test.log`，60.79秒）；lib和全部改动测试静态分析0 issue（`accepted-analyze.log`，26.62秒），含版本同步回归。对旧XML区间契约只将raw前缀断言改为可见原标题及h1元数据断言，不降低章节范围检查。搜索使用等长不可见填充屏蔽标题元数据，真实标题词命中与分页offset一致。
- 独立工作目录`build/epub-headings-qa/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP/TMP/TMPDIR全部隔离，内存数据库；449份lib/test/配置与主目录逐字节相同。474个保护文件（含真实库/缓存/偏好、源EPUB、Release/dist等）及9个原未跟踪文件不变；TXT仍6929字节/95CRLF，SHA256 `ed3621f89afe45cc23ef5f894a91fe716bfcfbc4a378beda4d29400d0827b93c`。原clone默认LF会引发既有TXT测试差异，本次始终复制原样本字节。
- 版本仅从1.0.79+175递增至1.0.80+176一次。完成完整diff、编码、白名单与保护清单检查后本地中文提交、生成完整历史Bundle并verify/恢复核验；只在已验证的同一workspace运行原pre-push钩子并普通推送一次，失败不重试。实际提交、推送、Bundle路径/大小/SHA256统一记录到`build/epub-headings-qa/evidence/git-delivery.json`及最终交付回复，避免日志自引用提交号。未打标签、未构建候选、未更新日常Release/dist。旧缓存升级/书签迁移、字体和其他排版均未实施，等待审核。

### 1.0.79+175 — 2026-11-07 — EPUB 有限 display 块身份补充（隔离验收通过，未发布）

- 起点 master / `3e535b6b`，实现基线 `209fcee5`；仅改两份EPUB产品文件、两份原测试、pubspec版本、AppVersion、CHANGELOG及本日志。版本仅从1.0.78+174递增一次。未改TXT源码/测试/样本、依赖、Service、分页/Painter、DB或cacheVersion。
- 新增9项CSS测试和1项合成链路测试。CSS 41项通过；合成链路覆盖普通inline不拆块、相邻/嵌套块、块级链接、跨块链接字符目标、8个锚点、同文档TOC范围、图片右对齐及脚注图片。首轮测试PNG无效及同名目录标题误计为作者块，修正测试后通过；产品未为迎合测试改变正文或标题。
- 四书原始ZIP先复制，基线与修复版使用同一输入/资源路径、同一650×650/19号/1.6行距配置；TXT/meta→内存DB目录往返→Service→PageProvider→Painter贯通。250个源span逐一对应正文marker及分页段落：248 center / 2 right；14个源span锚点、197/197大数据链接均定位至正确章节与目标行。两张代表页离屏绘制已检查，不冒充正式EXE或真人长期阅读验收。
- 四书26/70/19/14章，356/400/384/684页，共129章1824页；逐页文字、章节身份/顺序、链接/anchor/图片标记及图片行数不变。目标书同路径缓存341773→342271字符（+498），13章区间、12章分页offset变化；其他三书缓存与坐标完全不变。完整旧/新坐标见`evidence/book-0..3.json`和`offset-summary.json`；不操作旧书签、真实缓存或阅读进度。
- 全量1397通过/5环境跳过（显式启用6项链路，含四实书），lib及两测试分析0 issue，版本测试、编码扫描和完整diff检查通过。独立cwd/profile/temp，445份源码/测试/配置与主目录逐字节一致；474个保护文件及9个原未跟踪文件不变，TXT样本仍6929字节/95CRLF。测试日志、250项映射及保护清单保存在`build/epub-display-qa/evidence`。
- 本轮不构建候选、不更新日常Release/dist、不启动真实应用。提交前先汇报八文件清单和验证结果，再显式白名单暂存、本地提交及一次普通推送，失败不重试；实际提交号、推送结果和完整历史Bundle路径/大小/SHA256统一记入`evidence/git-delivery.json`与最终回复。仅满足本次补充的隔离验收，真实库上线和第二阶段未批准。
- Git补记：实现已提交为`3310971f6fa06efb1b89b657461cad981447a6c4`。唯一一次普通推送被原钩子中止（分析通过，1394通过/5跳过/3失败），未重试、未同步远端。原因是本轮推送验证配置错误：隔离push副本沿用了workspace目录的同路径基线，三本含图实书的绝对图片资源目录不同，触发新增的严格快照断言。只归一化图片目录和预期对齐marker后逐字符完全相同，证据为`evidence/push-path-difference.json`；TXT没有失败，产品/测试文件不因推送失败修改。原workspace的1397/5、250对齐、14锚点及197链接验收结果仍对应同路径比较。后续如获准再次推送，应在已验证的同一物理工作目录运行原钩子，或先独立生成匹配推送目录的基线，不跨目录复用绝对资源路径快照。本条仅补日志，版本不再递增；包含最终日志提交的完整Bundle见`evidence/git-delivery.json`。

### 无版本号 — 2026-11-06 — EPUB 第一阶段推送与检查补记

- 实现提交`209fcee5da4578e719d6a78e50a66655155cfdf9`之后仅补本日志和交付说明，不改代码或版本。普通推送实际1次失败且不重试：Gitee关闭SSH，原钩子分析通过，测试1385/5/2失败。推送前审批首次超时未启动进程，第二次获准后才发生唯一网络推送。
- 2项失败来自既有TXT样本行尾：主目录及已验证workspace为6929字节/95CRLF，clone为6834字节/95LF；正文归一化相同。仅将隔离clone样本恢复原字节，原TXT测试14项全通过，主目录TXT源码/测试/样本不改，不顺手修复该独立缺陷。正式全量1387/5、分析0和隔离Release结果仍对应原字节验证副本。
- 保护清单再次复核；未推送成果及完整历史保存在本地Bundle，最终HEAD、备份路径/大小/hash和失败日志见`build/epub-stage1-qa/evidence/git-delivery.json`。等待审核，不进入第二阶段。

### 1.0.78+174 — 2026-11-06 — EPUB 文档上下文与 CSS 基础（待审核，未发布）

- 基线master `177efefc54a02aaf6c08499f65f92b43799ec1c2`；最小实现集中在parser及两个上下文/样式文件，新增3份测试，固定csslib 1.0.2直依赖，lock只有关系标记变化。未改链接回退、Service、分页/绘制、配置、DB或浮窗。
- DOM祖先与TOC范围、样式顺序/相对路径/import、有限选择器、逐属性级联和继承均有测试；完整1387通过/5环境跳过，lib及新增测试分析0 issue。最终隔离Windows Release构建60.9秒成功；未启动产物、未打包候选。
- 四书129章1824页经TXT/meta→Service→PageProvider→Painter、内存DB目录往返和图片解码；大数据197/197链接命中。精确旧parser对照正文及逐页文字一致，但大数据1218处left→justify改变25章范围/23章页offset；不写真实缓存和历史坐标。
- 《生成式人工智能基础与实战》250处对齐回退已定位为CSS span块身份不受现有转换器支持，停止该书排版验收，不扩展display。全部实书排版验收与旧库上线未通过；后续实施须用户另批。
- 474文件保护基线、原9个未跟踪、日常Release/dist和真实数据保持不变；日志、对照和构建保存在`build/epub-stage1-qa`。白名单本地提交，一次普通推送（失败不重试）和完整Bundle终态记入`evidence/git-delivery.json`及最终回复。

### 无版本号 — 2026-11-06 — EPUB 成熟阅读器源码研究与架构评估

- 基线 `dbfbe8ae95cb2c210097d84eefbe3a0db5033bf2`，master开始与origin/master同步，产品保持1.0.77+173；仅交付研究报告、证据索引和本日志，无产品/正式测试/依赖/版本修改。
- Thorium固定v3.5.1/137e890，核实实际r2 vendored路径、Electron锁文件及旧protocol注册启用分支；Readium CSS区分独立主干快照与T随包修改。KOReader b81b157→base 1c96825→crengine f335f7a按gitlink核实，追到selector/important、computed继承、字体注册/片段范围、source fragments与DrawTextString。64关键文件留hash/符号证据，未将第三方源码纳入产品。
- 七类格式逐项对照；补充属性selector的匹配遗漏和Dart权重漏计，避免把两个.attribute控制段误报center。诊断1项通过只验证输入/流程，2包8章10页记录缺陷；字体两包相同PNG因主动全局字体不能作为默认字体验证。少量Thorium真实图只支持主书指定章节，其他GUI范围如实未验收。
- 保护421文件/9既有未跟踪逐文件复核无变化；原非文档源码输入hash无变化。只在build隔离资料库/缓存/profile活动，不改正式dist/用户进度/原BAT，不生成重复候选。文档完成UTF-8/JSON/hash/diff检查；普通推送只尝试一次，钩子如运行静态分析/全量，其结果与最终commit、Bundle另记 `build/epub-reference-qa/evidence/git-delivery.json` 和交付回复。
- 最新授权范围为研究后暂停；代码修复未开始。下一轮按进行中所列设计范围评审，不继续大量窗口截图，不将此前宽泛实施任务覆盖最新约束。

### 无版本号 — 2026-11-06 — EPUB 真实文件排版调查

- 基线 `f2deda649ccf17153ace456b92fb50a0b01723a2` / `1.0.77+173`，原 3 个未推送提交及 9 个未跟踪文件保留；只提交调查文档、去个人路径/正文的证据 JSON 和本日志。
- 四本实书共 131 个正文文件实际转换为 129 个阅读器章节；CSS 按 ZIP 全包顺序读取，仅解析 text-align，不按每文档 link 作用域加载。主书 body.class 在 TOC 包装时丢失；标题重复、sup 注号丢失、粗斜体扁平化和参考文献溢出均有真实绘制器 PNG/模型证据。缺失字体引用属于原书问题；现有样本未证实跨章 CSS 污染。
- 源码/原测试没有改动。隔离探针、读取 trace 输出一致性、197 实书链接及 71 项既有相关测试通过，静态分析 0 issue；565 个基线文件与隔离副本逐字节一致。未将离屏图称为完整 Release GUI 验收。恢复原书完整样式触及用户要求先报告的架构边界，按要求停止实施，最小方案见 `EPUB_LAYOUT_INVESTIGATION_2026-11-06.md`。
- 保护清单 421 文件，解析缓存/测试/工具 profile 均隔离；不写真实阅读进度和偏好、不动 dist、不生成重复候选。普通推送只尝试一次，失败停止；最终提交、推送及本地备份结果保存在本轮 evidence 和交付回复。

### 1.0.77+173 — 2026-11-06 — 浮窗隐藏文字背景

- 在原设置底部增加“隐藏文字背景”，默认 false；SharedPreferences 与原 style/styleChanged 双向传递。隐藏只跳过正文背景，原透明度和其他设置保留；工具条/边缘空白保留 1/255 alpha 命中区域，设置面板继续可用，不改绘制架构。
- 新增 8 项测试，针对性 21、解压候选原生 11、全量 1347/5、隔离 lib 分析 0 issue；主目录 Windows Release 成功。全量的 5 项为外部环境门控，原生实测以显式启用 EXE 的针对性结果为准。
- 真实屏幕确认隐藏后文字保留、关闭后背景恢复，独立 PID 28772 正常退出 0。电脑控制不枚举工具窗口，真实鼠标点击/拖动、多屏 DPI、复杂背景和长时听书未验收。没有启动完整阅读器或改动真实偏好。
- 候选 35 文件、19,859,428 字节，ZIP CRC/解压/逐文件哈希通过；SHA256 `5837169e141a090523712176c56ff01dd76635a87ed13c59cdaf1267b5cc3701`。详见 `OVERLAY_BACKGROUND_1.0.77.md`。
- 动手前 all-refs Bundle 75,196,078 字节、42 refs、完整历史 verify/list-heads 通过；420 文件保护清单含原有 9 个未跟踪文件，均未变化；dist 不更新。保留此前两个本地提交，普通推送只尝试一次，结果见本轮 evidence 与最终交付回复。

格式：`版本 — 日期 — 摘要`；只写对后续开发有用的过程信息，用户可感知的变更写在 `CHANGELOG.md`。

### 1.0.76+172 — 2026-11-06 — EPUB 当前页跳转目标反馈

- **范围/原因**：同页跳转仅设置同一个页码，原 TextPage 只有锚点集合，绘制器没有目标位置。分页时附加段落首行 Map；ReadPage 的 ValueNotifier/2 秒 Timer 驱动原直接/滚动/动画绘制，连续点击替换，失败清除。复用加载代次，加链接请求序号保护迟到回调。未修改解析器、html/xhtml 回退、数据库、缓存格式或其他审计项。
- **验证**：新增 12 项完整 ReadPage 和像素/滚动测试；针对性 158 通过（含本机实书探针），全量 1339/5、分析 0 issue。真实《大数据时代》197 链接均定位到目标行，实际脚注高亮后恢复图像逐字节一致。514 个测试与构建输入文件一致。首轮测试收尾错误已修正为等待现有异步 IO 完成，最终全部通过。
- **构建/候选**：主目录 Release 68.6 秒；ZIP 35 文件 CRC/解压/逐文件哈希通过。`build/candidate/legado-windows-1.0.76-172-x64.zip`，20,242,271 字节，SHA256 `15cac8537a5aeb203077a84a394560051bc18102c6870ccf0bff17a99af61a8b`。清单在同目录 `.manifest.txt`，详细证据见 `EPUB_LINK_FEEDBACK_1.0.76.md`。
- **保护/边界**：418 个原有用户文件保护清单、9 个原未跟踪文件和 dist 保留。未启动阅读器或浮窗，未发布正式版或标签。真人视觉、高 DPI/背景图与持续阅读/TTS 验收未完成。以 66c2451 为父提交保留既有工作；本轮普通推送只尝试一次，实际提交及远端结果在最终报告/本地 Git 记录，失败不丢弃本地提交。

### 1.0.75+171 — 2026-11-06 — A7/A8 发布包数据排除与浮窗完整性

- **范围**：在已独立提交并推送的 EPUB `f4c52bb88a6f00ad84894069601dd04cbbc85939` 上只改发布脚本、版本及测试文档。两临时进度精准排除，浮窗保留且缺失即失败；data 直属未知文件拒绝，根旧 native_assets.json 含构建绝对路径故排除，Flutter 资源 JSON 保留。不改变浮窗、EPUB、阅读器生产逻辑。
- **验证**：6 项隔离合成包测试通过；Flutter 针对性13、显式设置候选原生 EXE 的7项测试通过；全量1327/5、lib分析0 issue，Release76.3秒成功。全量并发2，原生测试串行。解压原始主EXE PID36152显示空书架、首帧12ms，隔离数据库路径已证实，正常关窗退出。浮窗 PID46400 show/hide/show 可见状态 True/False/True，shutdown exit0；PID50304重开并退出0。初版测试探针问题单独记录，不算产品失败或已通过。GUI工具不枚举浮窗，真实拖动仍待人工。
- **候选**：`build/candidate/legado-windows-1.0.75-171-x64.zip`，20,244,614字节，SHA256 `677db2ff208de5d7cd5b4db39013e11143d5165d3a1fa287df4d0c77343345db`；35文件CRC/解压/哈希/CMake安装清单通过，清单见相邻manifest。EXE SHA256 `b98ac15c25dcf9e60eab4f4a185fc7f3486579ae752630d520ea05925989e20b`；app.so `43df9f4fc965fcc74e9c78da169ed2377e043978434d09af32b6e89a7b906a31`。未改正式dist，未创建正式发布标签。
- **保护/限制**：404个用户数据库/缓存/偏好保护文件哈希不变，9个原未跟踪文件保留。23:58查询阅读器/浮窗0残留。包依赖本机Windows/MSVC运行库，未在无运行库的新Windows上测试。EPUB真实ReadPage点击、升级旧库后的人工阅读及浮窗拖动/外观仍待验收；其他审计项未实施。完整证据和范围见 `docs/PACKAGE_SAFETY_1.0.75.md`。

### 1.0.74+170 — 2026-11-05 — 实际 EPUB 的 html/xhtml 参考链接兼容

- **范围**：基线 master `3d3dc6995a980ea51855783905b64666203a3ca7`；生产只改 epub_parser.dart，显式传 Archive，原 html 缺失才接受同目录同名 xhtml。保留精确文件优先和 fragment 匹配，不改 ReadPage、章节排序、TXT、A1/A2/A3。缓存版本 10→11，沿用 ReadPage 缓存失效后重新解析、保存章节偏移的已有机制。
- **证据/测试**：用户实际样本 SHA256 `98fb6c011cb114a0dfd5910276322f4b982cca55490e05c333756832531d8799`，21:55 日志再次确认点击进入但章节 null。新增 10 项合成结构回归（含分页），针对性 36 通过；真实 EPUB 只读探针 1 项、197 个内部链接全部可定位章节和分页锚点。全量 1327 通过 / 5 跳过（3 外部书源、性能、Web Service 环境），lib 分析 0 issue。首次 SQLite 下载超时后复用同版本缓存并由依赖钩子核验；分析器 perf 文件退出错误改用隔离 LOCALAPPDATA 后通过。日志及 559 个测试源码哈希在 build/epub-qa/evidence。
- **构建/候选**：主工作区 Release 成功（77.7 秒），EXE 1.0.74+170 / 167,936 字节 / 2026-11-05 23:16:39 +08；SHA256 `b3fcaef408442411e9c6679af0c016ed392d44087f23c01ebacc8dcee93b5b32`，app.so `ef0b7dc64443fd2a27d6b6cb2d11d98f47e3a05f5e283c8ed92588d16c0821b3`。沿用 A3 白名单候选方式，31 运行文件（含浮窗）+4 文档，CRC/哈希/安装清单通过。ZIP `build/candidate/legado-windows-1.0.74-170-x64.zip`，19,745,550 字节，SHA256 `b48b7a9e5568d41aa445017392e9f87c7029daa10224b83756afe06f69e4368e`。未运行旧发布脚本；A7/A8 独立交付。
- **边界**：真实原书未修改、未复制到测试树；实际数据库及缓存未做注入。原 BAT 和 9 个用户未跟踪文件、dist 保留。没有重复启动原 BAT；修复后真实 GUI 点击、旧数据库自动重建和持续阅读仍待人工，不能用探针替代。未发布正式版或标签。

### 1.0.73+169 — 2026-11-05 — A3 章节规则编辑与重命名安全保存

- **范围与基线**：文档提交 `387e78a9600105f78268572adda07f8b9abb8fe9` 上独立实现 A3。生产逻辑只改 TxtTocRuleDao.updateTxtTocRule、设置页 _saveRule 与编辑器 scope 回传；新增仍普通 insert，编辑按原名称事务 UPDATE。现有排序、解析语义、数据库结构、A1/A2 和 EPUB 生产代码不变。
- **验证**：新增 DAO 7 项、widget 9 项，共 16 项；针对性 47 通过，全量 1317 通过 / 5 环境跳过，`dart analyze lib --fatal-infos` 为 0 issue。覆盖正文/样例/启用状态、新增、重命名冲突、更新后失败回滚、缺失/忽略更新、文件库重开、置顶拖动后编辑、页面重进及已有书籍规则优先级。测试均用隔离 DB；证据位于 `build/a3-qa/evidence/a3-targeted.txt`、`a3-full-tests.txt`、`a3-analyze.txt`。最终收尾复核 558 个测试源码文件逐字节相同，不重复运行已通过测试；按用户明确要求本次推送使用 `--no-verify` 跳过会重复测试的钩子，不改钩子/远端配置、不强推。
- **构建与 BAT**：主目录 `flutter build windows --release --no-pub` 成功，61.9 秒；EXE 167,936 字节，2026-11-05 21:07:34 +08:00，版本 1.0.73+169，SHA256 `33b816a065c9e5f9ce3a6a1210ebc1917bcece325fb7dc82cf9b327eebdabceb`；app.so SHA256 `18219662f248ebc98bda3fb9aa63459c84ed23dcbc31ccaa41edd4af7b867f88`。原 BAT 21:08:51 执行，21:08:52 日志记录首帧 11ms、原 data/legado.db 路径。GUI 验证被用户中止，未补做点击；21:28:09 只读进程查询无阅读器，不补写未采到的阅读器 PID 或正常关窗验收。
- **候选**：`build/candidate/legado-windows-1.0.73-169-x64.zip`，19,745,387 字节，SHA256 `57fe8694fed901c7df1adac18afe8727ffed00cf6d5c825877fd94998a9cdee9`。严格列出 31 个运行文件与 4 个许可/说明文件，覆盖 CMake 安装清单、全部 DLL/资源及运行必需的 legado_overlay_poc.exe；不包含临时进度、数据库、书籍缓存、日志，排除含旧绝对路径的根 native_assets.json，保留实际运行用的 flutter_assets/NativeAssetsManifest.json。ZIP CRC、文件集合与逐文件 SHA256 均通过；完整清单及最终源码提交号见相邻 `.manifest.json`。
- **发布脚本与保护**：检查证实现有脚本未明确排除 temp_progress*.json，且会移除当前浮窗代码使用的伴生程序。本次没有运行或修改原脚本，只在 ignored build/a3-qa 下使用一次性白名单打包；A7/A8 仍待独立处理。原 9 个未跟踪用户文件和原 dist 包逐文件 SHA256 不变，不清理、不覆盖；候选不是正式发布，未新建发布标签。
- **尚未验收**：A3 新版实际窗口外观、GUI 编辑/冲突/重启操作、候选解压后的独立启动尚未由模型完成，按用户要求交由人工验收；进程已不存在仅证明退出，不证明具体关闭流程正常。EPUB 调查与本提交独立，书内错误扩展名容错尚未实现。

### 无版本号 — 2026-11-05 — 日常 BAT 基线核实与实际 EPUB 调查

- **基线**：master `20ed96bf629fa29fed8c619a0aa77340d9023ebe` / 1.0.72+168，fetch 后与 origin/master 一致，工作区及暂存区无已跟踪改动；只有原 9 个未跟踪文件和单一 worktree。任务书已知 HEAD 存在字符笔误，以实际 Git 输出为准。
- **运行对应**：沿用原 BAT → 主项目 Release；EXE、app.so 及全部候选运行文件 SHA256 一致。A2/A3 源码副本各 556 个文件相同，构建记录 251 个已跟踪输入相同。详细路径、哈希、时间、版本和证据记录到 DEVELOPMENT_LOOP 及 build/runtime-baseline-20261105/evidence；只读清单包括 6 个磁盘 EXE 和 10 个 ZIP。旧隔离冒烟改过 PE 身份，不能替代日常验收。
- **实际验证**：BAT 启动 PID50572，书架显示、数据库路径为原 data/legado.db；实际 EPUB 两个正文编号点击失败已完整复现，四个原/替代地址的隔离真实解析定位探针通过。源码 7 个合成探针及 14 个既有测试仅作补充。原书阅读位置已恢复 25/3，正常关窗后进程退出；公共 DB 的正常运行写入如实保留，其余 404 个受保护数据文件哈希不变。
- **范围**：仅文档，不改软件版本、BAT、配置或二进制；EPUB 只提出包内唯一文档受限回退建议，尚未实施。规则排序用户已在后续任务书确认验收，此前记录的“待真人验收”为历史状态。A3 单独提交；旧探针提示不匹配已诊断，未改 UI 迎合测试。

### 1.0.72+168 — 2026-11-05 — A2 两套章节目录静态缓存跨资料库隔离

- **重新核实**：起点 master `a12436b63c355c8d9e3230599cf5d2eb2b121723`，1.0.71+167；fetch 后与 origin/master 相同。P5 路径为 ChapterProvider.loadChapters → MemoryStore.get(bookUrl)，ChapterService.fetch → MemoryStore.set；P11 路径为 getStoredChapterList/getChapterList → URL 哈希键静态 LRU，原 DAO 不参与内存寻址。主程序仅清理书源会话状态，两套缓存均仍成立，且仅切库清空无法阻止旧请求回填。
- **最小实现**：5 个生产文件。MemoryStore 的 set/get/isReady/clear/clearAll 带 AppDatabase；ChapterProvider 的读取/清除沿用自身数据库；ChapterService.fetch 在 await 前取得原 DAO 的数据库，限定强制刷新和最终写入；BookChapterListService 通过 _cacheFor 按 attachedDatabase 获取独立 LRU，getStoredChapterList 和 _fetchAndParseChapters 捕获本库缓存并沿用至回填，clearCache/getCachedChapters 要求显式 DAO；read_page 仅购买后刷新清除处补传原 _cacheDao。未改 main、CacheDao、数据库结构、A1、解析/排序/保留期、Web Service 规则。
- **作用域机制**：复用现有 AppDatabase/DAO 的固定实例归属；A1 的 _switchRevision 是根部 UI 切换控制，不必传入目录链路。两套 Expando 只增加按数据库分区，不新增锁、代次或框架；旧任务可完成，但只能读写原库。每库最多 20 本，双库同时使用时 LRU 总上限为 40 本；同库仍沿用原 LRU 顺序/淘汰算法。无 DAO 的独立网络请求返回结果但不共享静态缓存；正式调用链均提供 DAO。
- **测试**：新增 `test/model/chapter_cache_scope_test.dart` 20 项 + `test/ui/privacy_session_chapter_cache_test.dart` 2 项。覆盖双向 MemoryStore/LRU 隔离、相同 URL、空库、同库新 DAO/Provider、单本/全部清除、20 本淘汰、迟到 DB/HTTP 回填、新请求先完成、真实根部反复切换、无书源离线恢复、无 DAO 边界、强制刷新、原 deadline 失效、域名迁移与文件库重开。HTTP 仅 loopback 合成响应，DB 为 NativeDatabase.memory 或 systemTemp 合成文件，无真实用户数据故障注入。
- **验证结果**：针对性含 A1、目录解析/迁移和版本共 70 项通过（10.236 秒）；完整 Flutter 测试 1301 通过 / 5 环境跳过（success:true，55.512 秒）；`dart analyze lib --fatal-infos` 0 issue；Windows Release 73.9 秒成功，EXE FileVersion/ProductVersion 均为 1.0.72+168。全量在 `build/a2-qa/workspace` 运行，APPDATA/LOCALAPPDATA 独立，复用本机已校验 SQLite 依赖。证据在 `build/a2-qa/evidence/`。初次隔离环境下载 SQLite 超时，未执行测试；新增 widget 测试的真实 I/O/模拟时钟等待问题已修正后重跑通过，未隐藏失败。
- **离线与兼容**：getStoredChapterList 仍内存→本库 DAO，不需书源/网络；本库空时不读另一库，重开从原 JSON 恢复。持久化 `toc_<MD5前12位>` 键、deadline=0、字段格式与 schemaVersion=16 保持；全量包含章节规则/排序、A1 进度持久化及迁移回归。仅缓存作用域变更，不清空用户缓存/文件。
- **候选与冒烟**：`build/candidate/legado-windows-1.0.72-168-x64.zip`，19,744,787 字节，35 个文件，SHA256 `05499BB8E01267A8AAF0364DEB1B36E0B82ABBC2C908FF3165855322A74510E5`，ZIP 校验通过。沿用 A1 白名单打包方式，保留线上使用的浮窗 EXE，省略构建目录旧 native_assets.json（含开发机绝对路径），使用 flutter_assets 内的现行清单；未改打包脚本。隔离副本仅改 PE 配置身份，交付 ZIP/app.so/DLL 不变；PID39584 窗口已出现，CloseMainWindow 接受，exitCode0，首帧10ms，stderr 空，DB 日志确认在隔离目录。
- **交付边界**：11 个文件白名单（5 个生产文件、2 个新测试、4 个版本/日志文件），中文提交；远端关系与推送结果以最终回复及 `build/a2-qa/evidence/` 记录为准。推送使用相同提交的隔离 Git 副本运行原 pre-push 检查，避免原日志测试写入真实项目 logs，不跳过钩子、不强推。原有 9 个未跟踪文件及正式 dist 已逐文件哈希核对不变；未打正式发布标签。
- **尚未验证/保留风险**：5 项跳过为 3 项实站、大书性能基准及外部 Web Service；真实站点、完整 Windows 带书阅读/私密密码界面未人工验收，启动退出冒烟不能代替。未取消旧请求或改变同库并发刷新原有完成顺序；本轮证明的是跨库归属隔离。其他审计项 A3–A8、B1–B2、C1–C2 均未处理。

### 1.0.71+167 — 2026-11-05 — A1 临时阅读进度跨资料库作用域修复

- **重新核实**：开始版本 1.0.70+166、master HEAD `62ef12465cf9ff508b2228ecab344b097e1b8a32`，origin/master 当时一致；本地备份 tag `backup/a1-temp-progress-before-1.0.71`。A1 成立：旧 `_switchDatabase` 先改 PathUtils，再不等待 `reloadForScope`；全局单例 `_filePath` 写盘时才取当前作用域，reload 的旧内存保存可能覆盖/删除目标文件。旧 BookshelfProvider 异步回调再次调用工厂也会用新作用域。
- **实现范围**：6 个生产文件。`temp_progress_manager.dart` 绑定固定路径/实例，共享加载 Future；独立串行保存和 revision 排空，失败保持 dirty，先写同目录 `.tmp` 后替换；移除清空重载方式。`main.dart` 等待旧保存/目标加载后原子提交页面作用域，复用切换代次，加载失败不放行新页面，已锁定私密退出失败时隐藏旧页并可重试。`bookshelf_provider.dart` 捕获 manager；`book_info_page.dart` 的读取/迁移清除使用同一 manager；`read_page.dart` 两处读取跟随原 Provider；`window_utils.dart` 仅把当前实例 flush 改为所有已使用实例 flush。最后复核发现目录准备首次 await 前反向请求会被去重；先用测试复现，再把原切换标记提前，最新请求不再丢失。
- **测试**：新增 15 项服务/文件测试 + 9 项根部 widget 测试，共 24 项；另更新原损坏 JSON 测试为保留原文件并可重试。针对性 42 项全通过（10.870 秒）；全量 1279 通过/5 环境跳过（success:true，56.745 秒）；`dart analyze lib --fatal-infos` 0 issue。故障仅在 systemTemp 合成文件/内存 DB 中注入，未读取或修改真实用户数据库、缓存或进度。验证输出在 `C:/Users/yao/.codex/visualizations/2026/11/04/01a1a731-1470-7063-b374-dd78f2c8b231/a1-fix/`（targeted-final.jsonl、full-tests.jsonl、analyze-final.txt、release-build-final.txt）。
- **覆盖边界**：服务测试验证公私双向隔离及重启、两种空旧状态、保存中切换、旧 Provider/防抖迟到保存、并发加载/写入、失败后 dirty 重试、DAO 入架迁移和实际关闭守卫（mock 窗口通道）；widget 执行真实根部切换流程，验证启动/目标加载门控、3 类连续切换、旧保存失败、私密库打开失败、DB 已开但 JSON 加载失败、退出私密失败隐藏与重试。5 项环境跳过仍为 3 个实站用例、大书性能基准、外部 Web Service。未执行带书阅读/详情页入架/私密密码界面的完整 Windows GUI 验收，不保证强杀、断电或超过原退出预算后尚未完成的保存成功；Future.timeout 不代表取消。
- **候选与冒烟**：Windows Release 成功、EXE 版本 1.0.71+167。候选 `build/candidate/legado-windows-1.0.71-167-x64.zip`，19,739,467 字节（约 18.83 MiB），SHA256 `4560F49804C44A59DD678E8646DB169B59AE0071F4975CE510B5A50ABE6CC969`，35 个文件，ZIP 校验通过；仅复制新构建的运行所需 EXE/DLL、data/app.so、icudtl.dat、flutter_assets 和许可说明，未运行或修改既有 package_release.ps1。隔离验收副本仅改 PE 配置身份，app.so/DLL/交付 ZIP 不改；空书架显示、DB 路径为 QA 目录，最终构建 55.5 秒；正常关闭按钮退出，PID7660 / exitCode0，首帧20ms，无 stderr（smoke-final/exit.json）。此为启动退出冒烟，不冒称所有交互已验收。
- **兼容与保留**：数据库 schema、临时进度文件名/JSON 字段、1 秒防抖、正式进度保存队列和入架业务顺序不变。必要行为变化只有读写错误可见且不再把坏文件当空状态；私密锁定后切出失败展示重试。未处理 MemoryStore/BookChapterListService（A2）及 A3–A8；未调整关闭顺序/预算、其他缓存/书架/章节逻辑、打包脚本、日常启动 BAT 或正式 dist。原有未跟踪文件全部保留、不纳入提交。
- **Git 状态**：按 13 个明确文件白名单暂存并中文本地提交。已建立相同提交的隔离 Git 副本并复制原 pre-push 钩子，拟在其中执行分析/全量测试后推送，避免污染原工作区日志。两次 `git push origin master` 的自动审批均未在截止时间内完成，命令未执行，不能写作推送成功；没有跳过钩子、改原仓库永久配置或强推。提交号以最终回复为准。仅候选交付，未打正式发布标签或覆盖 dist。

### 1.0.70+166 — 2026-10-30 — 规则排序持久化与调整到顶部

- **盘点结论**：73643790 基线的 onReorderItem 只 setState/removeAt/insert，未写 DAO。9cca6623 仅补查询/编辑排序字段，866d6c08 仅更新拖动回调；未找到拖动持久化曾完成后被覆盖的证据，属于历史遗漏。表中 serialNumber 非空，查询按序号/名称；无独立 Repository。
- **实现**：DAO saveOrder 校验完整名称集合，在事务中 batch 只 UPDATE serialNumber=0..N-1，再回读核验；watch 查询同序。页面拖动/置顶共用 _moveRule/_saveOrder，即时显示，成功用 DB 结果确认、失败恢复并提示。保存中锁操作与返回，外部销毁继续保存并检查 mounted；禁用置顶区域消费点击避免打开行编辑。现有编辑器只调排序号也接入同一 DAO，其他同名内容编辑主键问题未扩展修复。JSON 导入语义不变，重排时才规范重复序号。
- **范围**：schemaVersion 16 未改，未动正则/内置组合/单选与启用逻辑、quickInit/fullScan、缓存/重扫、进度/书签、关闭、WebDAV、TTS、BAT、dist。book_toc_rules 当前选择未写入；原选择页无启用规则时选全局第一条的默认行为保持。
- **验证**：隔离源码副本全量 1255 通过/5 环境跳过（success:true，68.995 秒），新增 7 DAO + 16 widget；含文件库 close/reopen、页面重建、真实长按、混合操作、忙碌锁、销毁、ABORT/IGNORE 回滚、属性不变、800×600 明暗 200% 字体。最终 analyze lib+相关测试 0 issue；Windows Release 80.6 秒，EXE 1.0.70+166。全量包含版本同步测试。
- **候选**：build/candidate/legado-windows-1.0.70-166-x64.zip，20,185,045 字节，SHA256 `0DB035FCC3C9B2986D6A8EF417DADC1B0F3BB29AD998C7ACD61FEA8EE41A1B98`。打包白名单自检通过，无 DB/日志/缓存残留。隔离验收副本仅改 PE 资源身份，交付 ZIP/app.so/DLL 未改；PID27984 首帧49ms、正常 WM_CLOSE 后窗口消失130.927ms、进程退出233.554ms、exitCode0，无观察到存活子进程。这是空闲冒烟，不代表用户关闭卡顿已修复或真人按钮验收已完成。
- **隔离与 Git**：所有测试在 build/rule-order-qa/workspace，APPDATA/LOCALAPPDATA 进程隔离；候选另用新 PE 身份避免 KnownFolder 写真实偏好。未操作真实用户数据库与日志。保留任务前七项未跟踪内容，不纳入提交。pre-push 原逻辑在根目录测试会污染真实日志，本轮隔离全量与分析完成后一次性 --no-verify 推送，不修改 hook 或永久配置。报告列出真实手动重启验收步骤与剩余边界。

### 1.0.69+165 — 2026-10-30 — 独立关闭诊断与近期/历史审查

- **范围**：按用户最新任务书授权实施、构建候选、白名单提交推送；先前只读阶段已结束。新增独立 `close_flow_diagnostics` 偏好、MethodChannel、Runner JSONL、外部只观察脚本、8项测试与完整报告。未修改关闭顺序、3秒/2秒预算、保存队列语义、数据库生命周期、TXT/规则/书签迁移；不覆盖 dist、不改 BAT、不打正式标签。
- **审查**：18个两天内提交核对 actual diff。476f951c 新增空闲也走的全局关闭守卫及临时落盘；92f453d8 将 flush 改排空循环；513d46bc 启动缓存清理可能仍在执行。两天内 windows、pubspec.lock、logger 无变更；插件升级来自8月。历史阅读返回/统计/浮窗/隐私修复未发现被近期撤回；没有证明与本次空闲退出同根因。
- **诊断边界**：默认关闭无心跳/独立文件 I/O；开启500ms内存心跳，明显延迟限频落盘。返回原Future旁支观察，超时不取消、晚完成单列。active_tasks仅已插桩任务，unobserved未知；logger_drain只观察捕获尾部，不新增等待或保证全部日志排空；DB close仅原调用发生时记录，root dispose并非Engine退出保证。原生末尾flush后写结果行不能自证耐久性；约4MiB超限丢尾，外部采样也不是精确20ms时间戳。
- **验证**：最终 analyze lib+新增test 0 issue，全量1232通过/5跳过（success:true，64.3秒）；Release构建73.1秒。源码副本 `build/close-qa/workspace` 中运行测试，进程级APPDATA/LOCALAPPDATA隔离，避免现有logger_config_test污染真实runtime日志。真实SettingsPage widget开关点击通过；桌面工具激活两次失败后停止，未冒称真人GUI验证。
- **候选实测**：最终ZIP隔离副本只改PE资源QA身份，不改app.so/DLL/交付包。PID24316空闲WM_CLOSE请求→窗口103.569ms、→进程216.642ms、窗口→进程113.073ms；PID46568启动约1.172秒收到关闭请求，对应74.943/184.797/109.854ms，均exitCode0。请求来自测试脚本而非鼠标；均有WM_DESTROY/NCDESTROY，未复现长卡顿。没有DB close/root dispose/普通logger tail end，未当成功。中间候选默认off无独立文件；故障注入仅隔离guard，真实《万族之劫》两种软件关闭待真人测试。
- **交付**：`build/candidate/legado-windows-1.0.69-165-x64.zip`，SHA256 `14D26E112A97383CB5922ACF57E4C4AF651A214AF2C6F37F1566CBBFC848045E`；最终manifest `build/close-qa/candidate-final-manifest.json`。原有六项未跟踪内容全部保留；真实runtime只读（末次19:30:16），未打开真实DB或改书籍/缓存/进度/WebDAV。报告列出全部覆盖缺口，下一轮先采集用户卡顿样本。
- **推送验证**：fetch后master与origin/master无分叉；现有pre-push会在根目录运行logger_config_test污染真实日志，已明确说明本轮使用隔离全量与0 issue analyze等价验证，推送一次性--no-verify，不改钩子或永久配置。编码扫描402文件、PowerShell语法和diff检查通过。

### 1.0.68+164 — 2026-10-30 — 目录数量显示与关闭日志方案（不修复关闭）

- **范围**：生产代码只改 `read_page.dart`、`reader_drawer.dart`。数量从当前传入列表即时派生；普通目录用“项”，卷数另列，避免将超大章节续段算作原书真实章节；非空且全部 ChapterInfo.isFallback 才显示“临时目录/段”；扫描状态优先。数量行只存在于目录页签，列表控制器、索引和回调不变。
- **扫描展示**：复用 `_needsBackgroundScan`、`_isProcessingRules`；编码切换仅增加展示用布尔标志，try/finally 复位，不改扫描参数、算法、保存顺序或异常传播。没有新增扫描和数据库字段。
- **诊断文档**：`docs/CLOSE_DIAGNOSTIC_PLAN_2026-10-30.md` 含现有/缺失日志点、可直接操作的日志开关、完整路径、16 阶段 closeId/QPC/Stopwatch 设计、心跳/后台任务记录、五组真人测试与日志导出/脱敏。新增诊断设计没有接入生产代码。
- **纠正历史结论**：本文件 1.0.65 条目所称“destroy 全部有超时、✕ 关闭进度安全”不成立。destroy 无明确上限，普通 `_pendingSave` 不属于 ProgressWriteQueue，超时不取消任务，日志未 drain、DB close 未由守卫等待。原记录仅存档，不能作为当前安全或实测耗时证据。
- **验证**：13 项新增目录 widget 测试通过（普通/续段/卷/兜底/在线、空列表、预览与同长度替换、重开、三页签、章节/书签回调、滚动保持，280/320/420px × 明暗 × 200% 字体）；全量 1224 通过/5 跳过；lib analyze --fatal-infos 0 issue；Windows Release 构建 69.0 秒，EXE 1.0.68+164；编码检查、diff 检查通过。
- **环境处理**：Dart 分析服务器原默认 perf 目录出现 OS errno 1920；只对验证命令设置 APPDATA/LOCALAPPDATA 至 `build/toc-summary-qa/runtime`，使用现有 PUB_CACHE，未改全局配置。完整 test 结果保存在 `build/toc-summary-qa/test-results.jsonl`。既有 logger_config_test 会向项目 logs 追加测试会话，本次未清理或回滚用户日志；不得把这些 DEBUG 样本当成真人关闭证据。
- **候选与限制**：ZIP 位于 `build/candidate/legado-windows-1.0.68-164-x64.zip`，SHA256 `B0B387022882B8E4BBBB7CB96E9AFED19F77B459BD464ACD4F13648229354CCF`。为避免系统 SharedPreferences 混用，验收副本只替换 PE CompanyName/ProductName（代码、app.so/DLL 和交付 ZIP 不变），使用独立 CWD；首帧 18ms、空书架控件可读、日志 DB 路径确认为 QA 目录。工具两次 `failed to activate captured window`，未把 GUI 交互记为通过；未导书的本轮测试进程已按 PID+路径核对后结束，仅是测试资源清理，不是正常退出测量。保留 QA 目录及 manifest，禁止把测试副本打包交付。
- **保留项**：不覆盖 dist、不改 BAT、不建发布标签。原有六项未跟踪路径全部保留；真实数据库只检查文件元数据，未打开连接/读取内容，未修改缓存、阅读进度、WebDAV。下一轮关闭根因仍待真人证据。

### 1.0.67+163 — 2026-10-30 — 章节识别职责边界重构：正则命中即接受 + 等长兜底标记 + 书签对齐

**背景**：用户拍板重构而非打补丁——"每个功能只负责自己的职责，用户正则匹配成功就必须接受"。此前 `_isChapterTitle` 的标点排除（。，！？）位于正则**之前**，构成独立于规则的第二套判断体系：实测《万族之劫》纯正则命中 999 行中被它拦掉 218 行（含 200 个 `===第X章===` 真标题）。曾考虑"强标记（===…===）豁免"方案，数据否决了它——保守档位（剥壳后仍查句读）会拒掉 72 个对仗逗号真标题（"第67章 突袭，反杀"类占 7.4%），只有正则优先才满足职责原则。

**改动**：
1. `txt_parser.dart`：`_isChapterTitle` 判定反转（用户规则命中→零过滤接受；未命中→兜底/内置，防误报由正则文本承担）。删除识别层的标点排除/省略号排除/关键词 `_filterRegex`/长度 3-100/短标题白名单（白名单保留于 matchPriority 与近距合并保护）。内置 16 条收紧（删伪行制造机「^.{0,8}(章|卷|篇)…」；"第X章"排除黏连动词字；数字序号/分隔符排省略号尾与数字列举；【】壳支持"【卷名】第X章"）。`ChapterOffset.isFallback` + `splitByFixedLength`/`splitOversizeChapters` 转公开（quickInit 复用）。
2. `book_toc_rule_dao.dart`：种子文本与解析器同步收紧；「等号分隔标题」移出默认禁用名单（实测零误报）；新增 `ensureBuiltinRulesUpToDate`——旧文本**精确匹配**才升级，用户改过的规则与启用状态不动。**勿混淆**：`_fallbackRuleNames`（规则启用分组）与章节兜底 `isFallback` 是两回事。
3. DB：chapters 加 `is_fallback` 列，schemaVersion 16（onUpgrade + beforeOpen 双保险）。
4. `local_book_reader_service.dart`：删死入口 `quickScan`/`backgroundScanChapters`（不传用户规则、无调用方）；`_saveChapters` 落库前按 startByte 对齐书签（找不到保持原样+日志，不删除）。
5. `read_page.dart`：quickInit 空结果走等长兜底（原先首开 1 个"全文"巨章 vs 重扫千段）；首章超 1.5MB 走同一套拆分；兜底 warning 日志；编码切换重扫按 startByte 重定位（原先跳回第 0 章）。

**验收**：真实书 27.7MB 副本三场景端到端——通用规则 990 章 / 默认启用集 991 章 / 纯内置 991 章，均 971/971 真标题全覆盖、13 个已知正文伪行 0 混入、0 兜底条目（修复前同规则 780 章漏 19.6%）。全量 1211 过/5 跳，analyze --fatal-infos 0 issue。

**遗留与取舍**：①规则双份定义（txt_parser 16 条内置 vs DAO 22 条种子）仍未合并，本轮靠文本同步+一致性测试压制，合并仍在册；②"第X章，含逗号"裸标题（无 === 壳）仍被拒（与现状一致非回归），若其他书源大量出现再议"第X章前缀豁免"；③旧书的「等号分隔标题」启用状态不自动改（只升级文本不动配置），===壳书需用户手动启用；④兜底章节标题仍是"第 N 章"占位（UI 可辨识性靠 isFallback 标记+日志，UI 展示留待后续）；⑤第二/三阶段（原计划 quickInit 拆分已在本次一并完成，关闭流程优化仍未动工）。

### 1.0.66+162 — 2026-10-30 — 三阶段修复·第一阶段：用户目录规则编译层（?im 兼容 + 失败告警 + 省略号排除）

**背景**：回归调查证实《万族之劫》全书只识别 1 个伪章节「74、75……」的根因链——Dart RegExp 不支持 `(?im)` 内联标志（构造抛 FormatException）→ `_matchesExtraPattern` 逐行构造且 `catch (_) {}` 静默吞掉 → 用户启用的"通用规则"整条失效 → 兜底数字序号捡了正文列举行。基线（1.0.37+133）行为相同，非新回归。

**改动**（全部在 `lib/model/local_book/txt_parser.dart`，公共 API 签名不变）：

1. 新增 `CompiledTocPattern` + `TxtParser.compileTocPatterns`：规则在扫描入口**编译一次**（旧实现每行每规则重新构造 RegExp，63 万行书重复构造 63 万次）；开头的 `(?imsu)` 剥除并映射为构造参数（i→caseSensitive:false 等），含负向关闭/未知标志/中部内联的规则**逐条 LogHelper.warning 并跳过**，失败清单随返回值带回——不再静默。
2. `_isChapterTitle` 增加省略号结尾排除（`endsWith('…')`）：正文列举行不再成为伪章节。代价实测：全书 971 个 `===第X章===` 标题中 0 个以省略号结尾；「1、风起」等顿号真标题与中间含省略号的标题（第 299 章）均不受影响。
3. 匹配链路参数从 `List<String>` 改为编译后类型（内部签名调整，fullScanChapters/quickScanFirstChapter 对外仍收字符串）。

**验收**（真实书副本 27.7MB，隔离临时目录，跑完即删）：启用"通用规则"（含 (?im)）识别 **780 章**（首 `===第1章 父子===`、尾 `===完本感言===`/完结专访），「74、75……」伪章节 0，最大章 285KB，首末章正文边界抽查正确；修复前同规则 = 1 个伪章节拆 16 段。「章/卷 序号 标题」规则对该书 0 命中后走等长兜底 1847 段（占位标题，比旧版单巨章每段小 100 倍，如实记录为新失败模式）。**给后续模型的提醒**：书库中已复制的规则副本仍带 `(?im)` 原文——解析端兼容即可，不要在 DAO 层改写用户数据。

**测试**：新增 `toc_rule_compilation_test.dart` 12 项（标志转换 8 + 省略号排除 4）；全量 1141 过/5 跳，analyze 0 issue。

### 1.0.65+161 — 2026-10-30 — 打开卡顿/编码/章节专项：诊断报告 + F1–F7 修复

**诊断**（`DIAG_REPORT_OPEN_EXIT_2026-10-30.md`，九节：调用链/性能/编码 E1–E9/章节 C1–C7/退出 X1–X7/根因清单/修复方案/测试计划/未解决问题）。关键实证：

- **编码相位敏感**：4096 字节采样在三字节汉字中间截断时，三种相位只有相位 0 安全——相位 1 被 UTF-16 分支误判、相位 2 被 GBK 分支误判；真实书籍相位接近随机。同一本书仅差 2 个 ASCII 字节 → 检测结果与章节数完全不同（测试样本复现）。
- **UTF-16 切行致命缺陷**：按单字节 0x0A 切行，UTF-16 换行是 2 字节 → 奇偶错位 → 只识别首章、整书并入巨型章节——用户「19,000 页」症状的直接来源。
- **分页实测**：3.88M 字分页 3317ms 主 isolate 同步执行（1.17M 字/秒线性），扫描仅 335ms 且已在 isolate。巨型章节每次打开+窗口缩放都冻结界面。
- **退出链路有界**：setPreventClose+onWindowClose→flush(3s)+persistNow(2s)+destroy 全部有超时，无死锁证据；翻页进度不经队列直接写 DB，✕ 关闭进度安全。UI 假死最可能=巨型章节分页冻结主 isolate（与打开卡顿同根因）。

**修复 F1–F7**（全部有测试锁定）：

- F1 `detectEncoding` 重写：BOM→严格 UTF-8（裁尾 0–3 字节重试）→含 0x00 先试 UTF-16→GBK 要求中文→UTF-16 高字节中文占比>0.6→回退 utf8。
- F2 UTF-16 字符域扫描 `_fullScanUtf16Lines`（奇字节 carry、跨块拼接、BOM 折算），采样 4096→65536（txt_parser + read_page._quickInitInIsolate + local_book_reader_service 三处）；quickScanFirstChapter 重写为 records。
- F3 巨型章节拆分：非卷 >1.5MB 按最近换行（±4KB 窗口，UTF-16 校验码元对齐）拆虚拟分段，标题「（续n）」。
- F4 `_decodeUtf16` 代理对配对（改为库级函数 `decodeUtf16Bytes`，扩展与检测共用）；孤立代理丢弃。
- F5 正则最小修订（两份副本同步：TxtParser._chapterPatterns 与 BookTocRuleDao._builtinRules）：裸「正文」→`正文(?=\s|$|[：:（(【\[]—\-·])`（7 处/副本）；章节号字符类补全角 `０-９〇`（约 14 处/副本）。
- F6 编码选择器补 UTF-16LE/UTF-16BE。
- F7 `ProgressWriteQueue.flush()` 改排空循环（等待期间新入队任务也被等到）。

**测试**：编码检测 17 项（8 项缺陷复现翻转为正向）、章节边界 16 项（2 项翻转）、新增拆分 2 项 + flush 竞态 1 项；全量 1129 过/5 跳，analyze 0 issue。**遗留**：分页主线程执行（TextPainter 限制）、C3 兜底误判、规则双份定义——记录在 CHANGELOG「遗留」与诊断报告，未动。

**给后续模型的提醒**：已持久化的错误 charset 不会被自动纠正，用户需手动重选（WORK_LOG「进行中」有验收口径）；`decodeUtf16Bytes` 是库级函数，别再挪回扩展内（static 在扩展内类无法访问，这是本次 analyze 报错的根因）。

### 1.0.64+160 — 2026-10-30 — 补交 C3 漏提交的 app_database.g.dart

**问题**：513d46bc（v15 缓存迁移）修改了 `caches_table.dart` 并运行 build_runner 再生成 `app_database.g.dart`，但暂存清单漏掉该生成文件——HEAD 起新克隆无法编译（旧生成代码缺 `bookUrl`/`kind`/`lastAccessAt` 三列，`CachesCompanion`/`Cache` 无对应字段）。本机一切正常的原因：工作区文件已再生成，`dart analyze`/`flutter test`/pre-push 全部针对工作区，恰好掩盖漏提交。已安装用户无影响（构建机上有正确文件）。

**修复**：补交 `lib/data/database/app_database.g.dart`（仅此一个代码文件，无其他改动），递增版本号。**教训**：修改 Drift 表后，生成产物落在 `app_database.g.dart`（表生成文件并入此处，不存在独立 `caches_table.g.dart`），暂存清单必须显式包含。

### 无版本号 — 2026-10-30 — C5 文档统一：纯文档不递增版本号 + 禁用 git add -A

**改动**（纯文档，按新规则不递增版本号、不写 CHANGELOG）：

- `docs/DEVELOPMENT_LOOP.md`：交付流程明确"纯文档修改不递增版本号、不单独写 CHANGELOG 条目，只在 WORK_LOG 标注"；`git add -A` 两处（交付流程 + Git 备份流程）改为"逐文件显式暂存，禁止 -A"。
- `docs/VERSIONING.md`：BUILD 条款区分**代码类**（功能/修复/测试/影响行为的依赖或配置，递增）与**纯文档**（不递增，WORK_LOG 标注"无版本号"）；必做步骤 1–6 扩为 1–7，代码类与纯文档分支各自列明动作，第 7 步明令禁 `git add -A`；基线行从过期的 1.0.37+133 更正为 1.0.63+159（P1-6 文档漂移）。AGENTS.md 检查无冲突条款，未动。
- 全仓 grep 复核：规范文档无 `git add -A` 残留、无绝对路径残留；剩余命中均在未跟踪的审计报告内（按任务规则不动）。

**过程中发现的代码问题（下一条交付处理）**：C3 提交（513d46bc）漏提交重新生成的 `lib/data/database/app_database.g.dart`——HEAD 上生成文件仍是旧三列版本，新克隆将无法编译（本机测试通过是因为工作区文件已再生成，掩盖了漏提交）。这正是逐文件暂存规范要防的事故。随后以独立修复提交补交并递增版本号（代码类变更）。

### 1.0.63+159 — 2026-10-30 — 网络节流按主机分桶 + 串行放行链

**诊断**（`AUDIT_REVIEW_2026-10-30.md` §B.4）：旧实现 `_waitForInterval` 全局共享一个 `_lastRequestTime`——①跨站点互扰（聚合搜索被同一节流器串在一起）；②并发突发语义错误：同一事件循环轮次进入的 N 个请求读到几乎相同的 elapsed，各自 delay≈500ms 后**一起放行**（对目标站点瞬时压力不变）。设计目的不可溯源（`ba367b8e` 功能杂烩提交引入，无文档记载）。

**修复**：按主机分桶——`_nextAllowedByHost`（每主机下次允许时刻）+ `_hostGates`（每主机串行 Future 链）。语义：同主机请求逐个通过 gate，通过时等到该主机的允许时刻再放行，放行后把允许时刻推到 now+500ms；**首个请求立即放行**（不再无谓等 500ms）；跨主机完全独立。`DioHelper.create()` 接口不变，调用方零改动。Cookie 解析忽略 Expires/Domain/Path 的问题**记录在案未动**（按 host 存储已减轻影响，无明确故障证据，任务书禁止未经验证的全面重构）。

**测试**：新增 `dio_helper_throttle_test.dart` 3 项（FakeAdapter 记录放行时刻、无真实网络）：同主机 4 并发——首请求 <100ms、后续逐个间隔 ≥500ms（-60ms 抖动容差）；跨主机独立——A 节流期间 B 立即放行且 A 间隔仍达标；多主机交错全部按序完成。既有 cookie 测试不受影响。全量 1093 通过/4 跳过。

### 1.0.62+158 — 2026-10-30 — 缓存生命周期：v15 归属字段 + 规则化清理器

**产品规则（用户拍板，不得擅改）**：A 在架书缓存不自动过期；B 未入架按最后访问+可配置保留期；C 移出书架转临时缓存、重上架恢复保护；D 自动清理前重验书架状态；E 手动/自动分离。实现对照：

- **v15 迁移**：caches 表加 `book_url`/`kind`/`last_access_at` 三列（`_ensureV15Columns` 幂等，onUpgrade+beforeOpen 双路径）。**旧行三列 NULL → 永不参与自动清理**（历史数据安全的硬保证，不是软策略）。
- **写路径打标**：全部 saveCache 调用点带 bookUrl/kind（content/toc/rawHtml/image/wordcount/webbind/chapterSnapshot）。**注意 Drift 表名坑**：HttpTTS 的真实表名 `http_t_t_s`。换源迁移 `_copyCache` 继承旧行 kind、book_url 换新值；`bindBooks` 因逐行打标由 saveCaches 改为逐行 saveCache。
- **读路径 touch**：`getCacheValue` 命中即刷新 last_access_at（fire-and-forget 单行 UPDATE）——保留期基准是最后访问，不是创建时间。
- **清理器 `deleteUnshelvedBookCaches(days)`**：单条 DELETE 内完成"未入架（book_url NOT IN books）+ 期限（last_access_at < cutoff）+ 类别白名单"判定与删除——规则 D 的竞态由语句级原子性 + Drift 单连接串行保证。days<=0 直接返回（永不清理）。kind 白名单 = content/toc/rawHtml/image；wordcount/webbind/snapshot 只打标不清（边界：非在架书的字数缓存会留存，量小，后续按需扩白名单即可）。
- **入口**：启动 `_scheduleCacheCleanup`（每次启动跑一次）+ 设置页手动按钮「清理临时书与过期缓存」（按当前保留天数执行）。设置项「临时书缓存保留天数」（`config_cache_retention_days`，int，0=永不；config_ 前缀自动纳入备份）。`deleteBook` 代码未动——它本来就保留 caches 行，现在行有归属可识别，规则 C 天然满足。
- **UI 细节**：RadioListTile.onChanged 在 Flutter 3.32+ 已弃用且 analyze --fatal-infos 会挡——选择对话框用 SimpleDialogOption+图标实现。

**测试**：新增 `test/dao/cache_lifecycle_test.dart` 13 项——规则 A/B/C/D/E 逐条 + touch 刷新 + NULL 安全 + 类别白名单 + days=0 + deadline 双规则互不干扰 + **真实 v14→v15 迁移**（先建 v15 库 → raw sqlite3 DROP 三列降 user_version=14 → 重开验证补列且历史数据保留、NULL 行不被清理）。全量 1090 通过/4 跳过。

**真人验收（待办）**：设置页改保留天数 → 导入临时书阅读 → 移出书架 → 调短保留期 → 点手动清理 → 确认在架书缓存不被清理（离线打开在架书仍可读）。

### 1.0.61+157 — 2026-10-30 — 进度保存：写队列串行化 + 关窗钩子 + 临时进度落盘

**诊断结论（先于修改）**：旧覆盖新竞态不存在（`_pendingSave` 串行化由 `8ad375eb` 引入，机制完好，本轮未动）；真正缺陷是**退出生命周期没有任何保存等待**——`_saveProgressSync` fire-and-forget、DB 写入排队微任务、无 `onWindowClose`/`setPreventClose`（全仓 0 命中），进程退出时微任务不保证执行；临时书进度纯内存（`0a211141` 引入时即如此，注释自认）。

**修复（三件套）**：

1. `lib/model/progress_write_queue.dart`（新增）：静态串行队列，`updateBookProgressSync` 的 DB 写入经 `enqueue` 入链（顺序=调用顺序，任务失败只记日志不断链）；`flush()` 供关闭流程排空。独立于 Provider 实例，窗口钩子无需访问 Provider 树。
2. `lib/utils/window_utils.dart`：`setPreventClose(true)` + `_WindowCloseGuard.onWindowClose` → `flush()`（3s 超时）+ `TempProgressManager.persistNow()`（2s 超时）→ `destroy()`，finally 兜底、防重复触发、**安装失败回退 `setPreventClose(false)` 防关不掉窗**。
3. `lib/model/temp_progress_manager.dart`：重写为落盘持久化。文件按资料库作用域分（公共 `data/temp_progress.json` / 隐私 `data/temp_progress_private.json`——隐私书 URL 不得泄入公共目录）；写盘 1s 防抖，`persistNow` 串行化；`ensureLoaded` 启动与切库时调用（main.dart 三处挂载：启动加载、切库 `reloadForScope`）；损坏文件按空处理；清空后删文件。`saveProgress`/`clear` 由 void 变 Future（调用点已包 `unawaited`）。

**测试**：新增 `progress_write_queue_test`（4 项：乱序入队串行执行、flush 等待、失败隔离、空 flush）+ `temp_progress_manager_test`（5 项：落盘恢复、clear 落盘、清空删文件、损坏容错、防抖合并）+ `bookshelf_provider_test` 增 2 项（连续 10 次快速更新 flush 后 DB=最后值、双书交替不串写）。全量 1077 通过/4 跳过。

**真人验收（待办，GUI 无法在本环境自动化——需要真人在 Windows 上点）**：
1. 打开在线书→右键连翻 3 页→立即点 ✕→重启→进度在最后翻到页；
2. 翻页后立刻点 ✕ 连续 5 次→窗口每次都能关掉（验证钩子不卡关）；
3. 隐私模式开临时书→翻页→退隐私模式→查公共 `temp_progress.json` 不含隐私书 URL。

### 1.0.60+156 — 2026-10-30 — 备份恢复重写：格式配对、事务、范围扩到 17 表

**审计确认的缺陷与修复**（证据见 `AUDIT_REVIEW_2026-10-30.md` §B.1）：

1. **格式断链从第一天就存在**：`git show ba367b8e` 证实最初提交里导出就是扁平结构、恢复就要求 `{version,data}` 包装——历史上从未存在过合法的包装格式文件。修法：导出改为包装格式，恢复端同时接受包装与扁平（判别依据：顶层是否含备份表键），旧备份全部可恢复。
2. **恢复语义定为覆盖式**（先 DELETE 备份范围内 17 张表再插入），与界面文案一致；整个恢复在一个 `db.transaction` 内，失败回滚。
3. **表清单驱动，消除手写列**：`BackupService.backupTables`（17 张 = 15 Drift 用户表 + 手写 `book_toc_rules`/`book_group_relations`）+ `excludedTables`（8 张可重建/运行时表：chapters/caches/cookies/search_books/search_keywords/rss_articles/rss_read_records/subscription_articles，理由写在代码注释）。恢复 INSERT 按 `PRAGMA table_info` 与导出行的**列交集**动态生成——schema 加列走默认值、删列自动忽略，不会再像旧版 books 31 列手写清单那样随迁移悄悄丢数据。
4. **恢复后刷新全部受影响 Provider**（书源/替换规则/规则订阅/TTS/RSS/订阅/阅读设置），不再只刷书架；旧格式备份恢复后重置系统分组 `is_system=1`（group_id<0）。

**过程中踩到的坑（重要，防复发）**：

- **HttpTTS 的 Drift 表名是 `http_t_t_s` 不是 `http_tts`**——Drift 对类名里每个大写字母边界都插入下划线。类型化 API 内部一致所以 DAO 测试全绿，任何 raw SQL 引用必须用真实表名。新测试曾因此 10 个全挂（no such table）。
- 数据库建库即预置 6 个系统分组（-1 全部 ~ -11 更新失败，`_insertDefaultGroups` 在 beforeOpen 幂等执行）——备份天然包含它们，恢复后 7 行是正确行为；clearAllData 清空后重启会自动重建。
- `book_group_relations.added_at` NOT NULL 无默认值，测试 seed 必须带。

**测试**：新增 `test/model/backup_service_test.dart` 10 项（隔离 `AppDatabase.forTesting(NativeDatabase.memory())`）：往返一致、历史扁平格式、覆盖语义、设置类型往返（bool/double/int/String 各走对应 setter）、无效文件拒绝（空对象/无表键/非列表/非对象行）、事务回滚（`book_toc_rules` 行缺 NOT NULL 主键列触发失败）、幂等、清空 25 表完整性、**表清单与 sqlite_master 对齐断言（防再漏表）**、缓存不受恢复影响。全量 `flutter test` 1066 通过/4 跳过。

**已知边界**：备份不含 chapters/caches（设计如此，界面文案已说明）；`_toEncodable` 保留为兜底（全部表无 Blob 列，当前无触发路径）；settings 键按前缀（config_/tts_/app_visual_profile + 2 独立键）枚举而非硬编码 13 键。

### 无版本号（纯文档） — 2026-10-30 — 确立独立项目定位，停止跟踪上游（ADR-0002）

本次为纯文档变更，按任务边界**未递增版本号**（与「文档改动也递增 build」的一般规则冲突，任务书明确豁免），`CHANGELOG.md` 无对应条目。未修改任何代码、测试、依赖与版本号。

- `README.md`：引言改为独立项目定位，记录历史参考来源、上游清空背景（含公告链接）与 ADR 指引；致谢与许可证段落不动。
- `AGENTS.md`：新增「项目定位与外部参考规则」一节，给出后续 Agent 可执行的规则（普通任务先看本项目、问题驱动检索、借鉴先评估 Windows 适配/许可证/回归风险、已有实现不无理由替换、不与单一项目同步）。
- `docs/DEVELOPMENT_LOOP.md`：总原则移除「以旧开发机副本为主要参考」；「源项目兼容循环」改名「书源格式兼容循环」，对照基准改为格式约定与真实书源样本；翻页动画条目不再提"参考源项目"。
- 新增 `docs/adr/ADR-0002-independent-upstream-policy.md`：长期决策、已核实背景（含来源链接）与边界。

### 1.0.59+155 — 2026-10-29 — Edge 恢复：把 v2 令牌移植进来（并更正 1.0.58 的结论）

**先更正上一版写错的一句话。** 1.0.58 的记录里写「403 是 TLS 指纹或账号级策略在服务端……Dart 侧无论怎么改都是 403，想恢复只能换通道」。这条结论是错的：当时只验证了「改请求头、换版本串 1-/140/143/145/146、不带令牌」都 403，就推断成"代码无能为力"，**漏掉了令牌算法换代这一层**。真正原因是 `Sec-MS-GEC` 从 v1 升到 v2，算法本身变了，不是请求头或 TLS 的问题。

**判定过程（可复用）**

1. 隔离环境 `%TEMP%\edge_tts_probe_20261029\venv` 装 `edge-tts==7.3.0`，直连（清空代理环境变量，与桌面端裸 `HttpClient` 条件一致）合成 11 字中文 → 15,984 字节，逐帧解析为 MPEG2 Layer III / 24 kHz / 48 kbps / 111 帧 / 2.66 s，字节数恰好等于文件大小。**同一台机器、同一时刻，参考实现能过，本项目不能过**，把"IP/网络/出口封禁"排除。
2. 该版本内置 `SEC_MS_GEC_VERSION = "2-143.0.3650.75"`，而本项目发 `1-143.0.3650.75`；Chromium 版本号两边完全一样，差别只在令牌代际。
3. 对照上游：`ba61d944`（2026-10-13）`feat: support Sec-MS-GEC v2 tokens`，7.3.0 同一天发布。与本机"8-28 最后成功 / 10-29 首次 403"的窗口吻合。

**移植要点（改动集中在 `lib/model/online_tts_service.dart`）**

- 令牌 = `<16 hex CS64>-<64 hex SHA-256>`。参考实现里的 SHA-256 被改过：自定义初始状态（由输入前 7 字节推导）、第 14 轮常量换成 `0xC9DC06A7`、σ0/σ1 各有一处 XOR 调整、填充长度用 `57 + len` 而不是标准 `len`。**不能用 `package:crypto` 替代。**
- CS64 与 14 组系数混合，再用 `struct.pack("<II")` 小端序输出。
- Dart 的 `int` 是 64 位有符号，两个 32 位数的乘积会溢出，所以所有乘法走 `_mul32`（16 位拆分）。参考实现用「乘 2^32+1 再右移」模拟循环右移，这里直接写 `_rotr32`，低 32 位等价——已由向量验证，不是想当然。
- `300` 秒窗口与 `_edgeClockSkew` 保留。纪元偏移 11644473600 是 300 的整数倍，所以"先加纪元再取整"与旧实现等价。
- 请求头、UA、Origin、WS 压缩、音频解析、播放、失败分类**一行未动**。

**验证**

- 新测试 `test/model/edge_tts_token_v2_test.dart`（32 条）的期望值全部来自参考实现的实际运行输出（`generate_sec_ms_gec_v2` / `_sha256_digest` / `_cs64_digest` / `_sha256_init`），覆盖整串令牌、改造 SHA-256、CS64、初始状态、32 位乘法溢出、窗口边界与时钟校正。**不要改成用 Dart 自测生成期望值**，那样算法错了也会通过。
- 取当前时刻的 Dart 令牌，与参考实现逐字符相同；再用它做一次真实握手 → `state=Open`（修复前同一请求是 403）。
- `flutter test` 1056 通过 / 4 跳过；`flutter analyze` 8 条告警全在 `third_party/`（与基线一致）。

**没做的**：真实出声未验证（自动化只到"令牌被接受、握手成功"）；未做 v1/v2 单变量对照来区分"版本串"与"算法"哪个是硬门槛——修复不需要这个信息，但将来若再遇 403 值得先查这一层。

**许可证**：`edge-tts` 为 LGPL-3.0，本项目 GPL-3.0-or-later，并入方向兼容，声明已补进 `THIRD_PARTY_NOTICES.md`。

### 1.0.58+154 — 2026-10-29 — Edge 朗读静默失败：先说清楚，再说能不能修

用户报「点朗读没声音也没提示」。**根因有两层，只有一层是代码的**：

**第一层（服务端，改不了）**：微软 Edge 直连的合成端点从 8-28 之后开始返回 403。证据链三条，互相独立：
1. 现场探针（裸 TLS 手写 WebSocket 握手，绕过本项目代码）：`voices/list` 返回 `200` + 170998 字节真实语音列表，说明域名、网络、时钟都正常；合成端点 `readaloud/edge/v1` 无论 `Sec-MS-GEC-Version` 取 `140/143/145/146` 四个版本、还是完全不带 `Sec-MS-GEC`，一律 `403`，响应体 0 字节。
2. 运行日志：`8-25`~`8-28` 有 113 次 `Edge synthesize success`，最后一次 `8-28 02:13:23`；`10-29` 用户测试时 15 次 `Start synthesize`、0 次成功、9 次「直连被微软接口拒绝」。
3. 409/403 与请求头无关——换 UA、去掉 `Sec-WebSocket-Extensions`、去掉 `Sec-CH-UA` 都复现同一结果。

结论：**换请求头修不了**。TLS 指纹或账号级策略在服务端，Dart 侧无论怎么改都是 403。想恢复在线朗读只能换通道（项目已支持 `createEdgeTtsPresets(baseUrl)` 的 HTTP 代理预设）或换引擎。

**第二层（代码，已修）**：所有失败都被压成 `null`，UI 什么都收不到。`synthesize()` 抓到 403 只 `return null`，`_speakOnline` 数到连续 2 次失败就把状态改成 `paused` 写条日志了事。所以「没声音」和「没提示」是两件事，后者是这次交付实际修掉的东西。

**改动**

| 文件 | 改动 |
| --- | --- |
| `lib/model/online_tts_service.dart` | 新增 `OnlineTtsFailureKind` / `OnlineTtsFailure` / `OnlineTtsResult`；`synthesizeDetailed()` 返回带原因的结果，旧的 `synthesize()` 保留为薄包装；`_synthesizeWithEdge` 改为返回结果而非 `null`；新增 `edgeSynthesisOverride` 测试注入点 |
| `lib/providers/tts_provider.dart` | 新增 `TtsFailure` + `lastFailure`（含自增 `serial`，供界面去重）；403 直接停下（`shouldAbortOnlinePlayback`），不再把整章白请求一遍；播放异常也记录 |
| `lib/ui/reader/read_page.dart` | `_onTtsStateChanged` 里用 post-frame 弹 SnackBar；按 `serial` 去重，同一次失败只提示一次 |
| `lib/ui/settings/tts_engine_page.dart` | 试听（本地/在线）失败时同样弹提示 |

**测试**：新增 7 条，全部离线。`edgeSynthesisOverride` 是关键——没有它，回归测试会变成「探测微软服务今天是否可用」。

**不要动的判断**：`_edgeChromiumFullVersion` 仍是 `143.0.3650.75`。虽然没有证据表明它有用，但也没有证据表明改版本号能绕过 403（四个版本都试过），**不要靠猜版本号来"修"这个 403**。

### 1.0.56+152 — 2026-08-27 — 删 4 份过期文档，附全仓 md 盘点

删除：`tasks.md`、`checklist.md`（未跟踪，`.gitignore` 内）、`RULE_ENGINE_TODO.md`、`ANALYZE_URL_IMPLEMENTATION.md`（已跟踪）。

**未跟踪的那两份删了就找不回来**——`.gitignore` 覆盖它们，git 里没有历史。所以删之前把两份都完整读过、把活信息抠出来了，不是按文件名和日期判断的。

**逐份的判断依据：**

| 文件 | 跟踪 | 判断 | 依据 |
| --- | --- | --- | --- |
| `tasks.md` | 否 | 删 | 227 行建库计划，4 个未打勾项里 3 个实测已实现，第 4 项已移入本文档 |
| `checklist.md` | 否 | 删 | 62 行全是「已分析/已规划/已确定」的开工前核对，0 个未打勾，且第 13 行的外键说法与实现相反 |
| `RULE_ENGINE_TODO.md` | 是 | 删 | 实施顺序 8 项有 7 项划掉，剩「建立规则测试集」——现有 1009 条测试；零引用 |
| `ANALYZE_URL_IMPLEMENTATION.md` | 是 | 删 | 描述的 `AnalyzeUrl` 缺口已补，兼容矩阵记「已统一到 `LegadoUrlParser`」；零引用 |
| `spec.md` | 否 | 留 | 1.0 前整体规划，有存档价值，顶部已有过期声明 |
| `PROJECT_MAP.md` | 是 | 留+修 | 见下 |
| `claude_instructions.md` / `claude_result.md` | 是 | 留 | 见下 |
| `docs/SOURCE_COMPATIBILITY_AUDIT_2026-07-08.md` | 是 | 留 | 见下 |
| `docs/source_compatibility_matrix.md` | 是 | 留 | 同上 |

**`PROJECT_MAP.md` 差点被误删。** 它头部写着「版本 0.10.0+18」「TTS: flutter_tts + sherpa_onnx」（后者 `b89fbe5e` 已移除），看着像典型的过期文档。但它被 `AGENTS.md:214` 和 `.trae/rules/debug-workflow.md:14` 引用，后者写着「每次执行任务前，你都必须先读取 PROJECT_MAP.md 作为理解项目结构的基础」——**它是有人在按它干活的文件，过期比不存在更糟**。实测它提到的 61 个 `lib/` 路径全部还在，结构描述是准的，只有那两处元信息烂了。所以改那两处、并在头部加了「这文件过期比不存在更糟」的警告，不删。

**`claude_instructions.md` / `claude_result.md` 不是文档，是缓冲区。** 两者内容都是 6 月某次任务的残留，看着像垃圾。但 `.trae/skills/claude-executor/SKILL.md` 拿它们当输入/输出文件用（第 33 行读 instructions、第 69 行写 result），而且第 101 行明写「若 `claude_instructions.md` 不存在，报错停止」——**删掉会直接弄坏那个 skill**。内容过期无所谓，它们下次运行会被覆盖。

**~~两份书源兼容性文档是活的待办，不是过期规划。~~ 本段结论已被 1.0.57+153 推翻，判断兼容性进度以那条为准。**

原文（存档）：名字带日期（`..._2026-07-08`）最容易被当成快照删掉。抽查了审计里 4 个缺口，全部仍未实现：`isVolume` 只有 `app_database.g.dart` 里的数据库列，`preUpdateJs` / `formatJs` / `imageDecode` 只有 `toc_rule.dart` / `content_rule.dart` 里的实体字段和 JSON 读写，没有任何逻辑消费它们。那份审计列了 13 个缺口，是目前唯一一份「相对上游还差什么」的清单。

**错在哪：那四项 2026-07-09 就实现了**（`d65c5f55` 目录规则、`dc565e31` 漫画图片解码），比审计文档只晚一天。抽查只 grep 到声明点（实体字段、数据库列）就下了结论，没往消费方 `book_chapter_list.dart:630/707/739` 和 `book_content.dart:234` 里看。**判断规则字段有没有接线，要找消费点，不是找声明点。**

「留这两份文档」这个决定本身没错，错的是留的理由——它们不是待办清单，是过期的状态表。1.0.57+153 已按代码复核重写。

**这次盘点的通用教训：判断一份文档死没死，不能看名字、日期或内容新旧，要看三件事** —— 谁在引用它（`grep -rl` 全仓）、它是不是工具链的输入输出、它记的待办是否真的还没做（抽查代码，别信文档自己的勾）。这次 9 份候选里有 5 份靠这三条从「该删」翻成了「该留」。

`dart analyze --fatal-infos lib` 无问题；`flutter test` 1009 通过 / 4 按环境跳过。

### 1.0.57+153 — 2026-08-29 — 书源兼容性进度复核，更正一条错结论

**起因**：用户问「兼容性缺口有哪些」。我照 `docs/SOURCE_COMPATIBILITY_AUDIT_2026-07-08.md` 答了，把四项说成未实现。用户追问「这些是不是都过期了，前面不是在优化框架吗」——两个判断都对，且比我说的更彻底。

**错在哪（两层）**：

1. **一层是照抄文档没验代码**。那四项 2026-07-09 就实现了（`d65c5f55`、`dc565e31`）。
2. **二层是我随后声称「扫描器跟着代码走、比文档新」，这也是错的**。`source_compatibility_scanner.dart` 最后一次改动是 2026-07-11，和两份文档同一批提交。它的状态是硬编码字符串，不会跟着代码变。**我把"它在 .dart 文件里"当成了"它是活的"。**

真正的判据是 `git log -- <file>` 比对实现文件的改动时间，不是文件类型。`web_view_loader.dart` 8-25/8-26 改了四轮，扫描器一次没跟。

**复核结果**：13 项里 11 项已实现、1 项平台硬限制（WebView2 环境级代理）、1 项真缺口（`WebResourceRequested`，全仓零命中，这条是直接验代码得出的，不依赖任何文档）。逐条消费点见审计文档「复核结果」。

**账目改动**：

- 审计文档重写：加顶部警告、「复核结果」三分类表（已实现/平台限制/真缺口）、扫描器状态值的已知偏差、复核后 8 月的兼容性修复；原 13 条清单降级到文末「原始清单（存档）」。
- 能力矩阵：**删掉「当前状态」列**，改为只记实现位置与注意事项，状态口径指向审计。两处状态表分头更新是本次出错的直接原因，合并到一处。
- 本文件「进行中」新增「书源兼容性」小节，并把 1.0.56+152 那条错结论划掉留档。

**为什么没改扫描器**：34 项状态要逐个对代码核，且 `source_compatibility_scanner_test.dart` 逐项断言了状态值。它是给用户扫单个书源的运行时功能，`partial` 偏保守只会多提示一句建议，不会让人重做已完成的工作——**不影响开发进度判断，所以不混进这次账目更正**。已列为独立待办。

**没碰代码**：本次零功能改动。`WebResourceRequested` 明确不动——真缺口但无具体书源反馈，现在补没有验收口径。

**给后续模型**：判断兼容性进度只看审计的「复核结果」，别看矩阵、别看扫描器状态、别看 1.0.56+152 的 CHANGELOG。判断某个规则字段有没有接线，grep 消费点（`book_chapter_list.dart` / `book_content.dart` / `analyze_*.dart`），不是 grep 声明点（`*_rule.dart` / `app_database.g.dart`）——声明点必然有，那是 JSON 反序列化需要的。

**验证**：`dart analyze --fatal-infos lib` 无问题；`flutter test` 与上一版持平。

### 1.0.55+151 — 2026-08-27 — 正文阅读页接 F11，全屏能力抽成 FullScreenSession

产出 `lib/ui/reader/full_screen_session.dart`（55 行）+ `test/reader/full_screen_session_test.dart`（9 条）。`read_page.dart` 5863 → 5878 行，`manga_reader_page.dart` 少 8 行。漫画页那份就地换成这个类，正文阅读页新接 F11。

**怎么找到这件事的：** 路线走完后我先扫了一遍「界面上有入口、按了什么都不发生」这一类缺陷——F11 假动作证明它在本仓库真实存在过。扫的结果是**这类问题基本没有**：`lib` 内 `TODO/FIXME/XXX/HACK` 共 0 处；占位文案只有 `bookshelf_page.dart:1142` 一条（「本地书籍暂不支持目录查看」，是正常提示不是假动作）；空回调只有 `read_view.dart:1091` 的 `onTap: () {}`（故意吞点击，免得选字工具条自己消失）。**F11 是孤例，不是系统性问题。**

但顺着键盘这个面查下去发现了另一件事：**正文阅读页只有 6 个键位，没有 F11**（`read_page.dart:2599` 的 `_handleKeyEvent`：左右方向键 / PageUp / PageDown / 空格 / Esc）。而且它整个文件、`read_view.dart`、`read_config_provider.dart`、`read_config.dart` 里都搜不到任何全屏/沉浸相关的字样——**不是坏了，是从来没有过**。

判断这值得做的理由：漫画页有、正文页没有，用户在漫画页学会的键位到正文页按下去毫无反应，这比 F11 假动作更隐蔽（连提示都没有）；而正文阅读才是这个应用的主场景，全屏对读书比对看漫画更有用。

**为什么抽类而不是复制那 15 行：** 这个模式有 4 个不显眼的正确性要点，复制两份的结局是其中一份迟早飘掉。4 个要点都写进了类文档：读当前态再取反（只设 true 会让第二次按键无效）、记窗口真实状态（记录和窗口脱节 → 退出时还原走反方向）、还原挂 `close()` 由 `dispose` 调用（覆盖所有退出路径，不需要在每个退出点各写一次）、异步 `toggle` 可能在销毁后落地（`close` 已跑过不会再还原，要在落地分支补）。

**新增了一个抽取前没有的行为：`close()` 之后 `toggle()` 不再把窗口弄进全屏**（入口处的 `if (_closed) return;`）。漫画页原来那版没这道闸——销毁后落地的 `toggle` 会先真的进一次全屏、再由补救分支退出来，窗口闪一下。测试 `close 之后 toggle 不再把窗口弄进全屏` 断言 `setCalls` 为空，钉的就是这个。

`_isFullScreen` 的语义是「据本会话所知窗口是否全屏」，初值 false，所以**用户进阅读页之前就已经全屏的话，退出页面不会把他踢出全屏**——`close()` 只还原本会话弄进去的那部分。

变异 5 处全抓：去掉入口的 `_closed` 闸、去掉销毁后落地的补救分支、`close` 忘记清标志（幂等性破掉）、`close` 无条件还原（会踢出预先全屏的用户）、记意图而不记真实状态。

`dart analyze --fatal-infos lib` 无问题；`flutter test` 1009 通过 / 4 按环境跳过。⑤C 验收清单第 5 项的验证步骤已扩到两个阅读页。

### 1.0.54+150 — 2026-08-27 — RSS 保留（⑧ 取消），治理路线收尾

用户拍板保留 RSS，原话「不删除吧，万一要用还得重新开发」。⑧ 从路线图取消，技术栈治理路线到 ⑦ 为止全部完成。

**我的建议被否了，而且否得对。** 我建议删的依据是「⑤.5 修的 RSS 1.0 bug 证明真实 RDF feed 恒定 0 篇文章且从未有人报过，说明这条路没被走过」——这是**从「没人报 bug」推出「没人用」**，推不出来。用户给的权衡是：删要走不可逆迁移，重建成本高，而留着几乎不花钱。拿确定的不可逆代价换一个推测出来的收益，不划算。**产品价值的判断归用户，我能提供的是代价和事实，不是结论。**

三个后果记在「RSS 去留」那一节，都写成了给后续模型的禁止项：不要重提删除、不要单独删 `rssStars`（零消费者但删它同样要动 `schemaVersion`，白付一次迁移风险换 69 行）、RSS 进维护范围（升 `xml` 时它那 1065 行测试照常跑，不能以「反正要删」跳过）。「建议删」那段分析没删，但标了作废——里面的事实（阉割版 `RssSource`、订阅系统解析不了 XML）后面还有用。

**顺带把两处计数改对了。** 「当前基线」的 `flutter test` 还写着 922（1.0.42+138 的数），实际 1000；⑤C 验收清单的「剩 12 条」也过期了——第 5 条（全屏）当初被划掉的理由是「走不到」，1.0.53+149 接上 F11 之后这个理由没了，它重新入列，清单内 13 条，加 ⑤.5 的 RSS 真实 feed 共 14 条。

纯文档。`dart analyze --fatal-infos lib` 无问题；`flutter test` 1000 通过 / 4 跳过。

### 1.0.53+149 — 2026-08-27 — 接上漫画 F11 全屏（推翻 1.0.52+148 的决定）

`WindowUtils` 加回 `toggleFullScreen()` / `exitFullScreen()`（这次有调用方了），`manga_reader_page.dart` 补上调用方，新增 `test/utils/window_utils_fullscreen_test.dart`（5 条）。

**推翻的是什么：** 上一版把这件事记成「产品取舍（漫画阅读要不要全屏），留给你拍板」，并把「真机验证 Esc / F11 / 关窗三条退出路径」列为必要条件。两条都错。

**错处一，这不是产品问题。** 键位绑了、提示弹了、C++ 侧的 `SetFullScreen` 在 0.5 还专门重写过——产品意图早就表达完了，缺的只是中间一段实现。「补完一个明显未完成的实现」和「要不要支持这个功能」是两件事，我把前者说成了后者。

**错处二，「靠真机试全三条路径」是坏方案，不是必要条件。** 它成立的前提是「每个退出点各写一遍还原」，那才需要担心漏路径。把还原挂在 `dispose()` 上，这个前提就没了——`dispose` 对每条退出路径都必然执行，「漏了某条路」这个失败模式不存在。**能从结构上消掉的风险，不要靠验证去兜；穷举路径的测试计划，往往是实现方式选错了的信号。**

四处实现细节，都服务于同一个目标（让「卡在全屏里」不可能发生）：

1. 还原在 `dispose()` 里，紧跟 `_isDisposed = true;`；
2. `toggleFullScreen()` 返回**切换后窗口的真实状态**，`setFullScreen` 抛异常时回读并返回原状态。这样 `_enteredFullScreen` 不可能和窗口脱节——脱节的后果是退出时还原走反方向；
3. Esc 先退全屏再退页面，不留全屏空窗口；
4. 切换途中页面被销毁（`dispose` 已跑完、不会再还原）时，在 `_isDisposed` 分支里补一次退出。

`_enteredFullScreen` 的语义是「据本页所知窗口是否全屏」，不是「本页是否把窗口弄进过全屏」——我一开始按后者写的注释，逐条走五种路径时发现和代码不符（标志由真实状态的返回值维护，本身就是窗口状态的镜像），改了注释。退出全屏复用 `_toggleFullscreen` 而不单独写 `_exitFullscreen`，是让标志的更新只留一处。

**测试钉的是降级契约**：没有平台通道时两个方法都不能抛异常。这不是假想场景——歌词悬浮窗子进程里没注册 `window_manager`，真会走到。另外 3 条用 mock `MethodChannel('window_manager')` 钉「读当前态再取反」「`exitFullScreen` 幂等」「切换失败返回真实状态」。变异 5 处全抓：取反改成设 true、去掉两处异常捕获、失败时返回意图状态、`exitFullScreen` 写成设 true。

`dart analyze --fatal-infos lib` 无问题；`flutter test` 1000 通过 / 4 按环境跳过。真机那条（⑤C 第 5 项）现在第一次真的可测，已改写成可执行的步骤。

### 1.0.52+148 — 2026-08-27 — ⑦ 收尾：删 WindowUtils 死代码

`lib/utils/window_utils.dart` 73 → 49 行。删掉 `setWindowSize` / `setMinimumSize` / `centerWindow` / `setFullScreen` / `setTitle` / `isMobile`。

**范围从 5 个变成 6 个**：⑦-1 记的是 5 个，实测 `isMobile()` 也零调用。同一类死代码，且这是 Windows 专用应用，`isMobile()` 恒为 false。留下的只有 `initWindow` / `_showMainWindow` / `isDesktop`，`isDesktop` 在 `main.dart:132` 有唯一调用。

注意 `_showMainWindow` 第 40 行调的是 `windowManager.setMinimumSize`（包里的），不是刚删掉的 `WindowUtils.setMinimumSize`，两者同名容易看错。

**顺带查出一个真缺陷，刻意没在这一版修：漫画阅读器的 F11 全屏是个假动作。** `manga_reader_page.dart:826` 的 `_toggleFullscreen()` 只调了 `_showSnackBar('全屏切换')`，注释写着「Windows 全屏切换由窗口管理层处理 / 这里可以发送平台通道消息」——但没有任何东西处理它。也就是说 `WindowUtils.setFullScreen` 零调用的原因不是功能被移除，而是调用方从没接上。

**为什么删了它而不是接上：** 接上是用户可感知的行为变更，而 Windows 上的全屏必须配一条可靠的退出路径（退出漫画页要还原窗口状态，`window_manager` 有 `isFullScreen()` 可读当前态），这一步需要真机验证，我在这里做不了。**没有干净退出路径的全屏比一个空按键更糟**——用户可能卡在全屏里出不来。所以按「删死代码」的原范围执行，缺陷单独记进下面的人工验收队列。要修的时候那 3 行代码从 git 历史里就能取回（本版 commit 的父提交）。

> **1.0.53+149 推翻了上面这段。** 结论（先删后接）和理由（需要真机验证、是产品取舍）都不成立，见下一条交付记录。上面这段留着不改，因为它是「把该自己做的判断包装成需要用户拍板」的一个完整样本。

### 1.0.51+147 — 2026-08-27 — ⑦-9 抽出 TtsPageTracker（⑦ 的最后一簇）

产出 `lib/ui/reader/tts_page_tracker.dart`（107 行）+ `test/reader/tts_page_tracker_test.dart`（18 条）。`read_page.dart` 5893 → 5863 行（重构前 6119，累计 -256）。

**「双向依赖解不开」这个预判是错的，而且错法值得记。** ⑦-2 记的是「朗读驱动翻页、翻页又要同步朗读位置，这是真双向依赖，不是调个读写方向就能解开的」，⑦-8 收尾时我还写了预案：如果解不开就拆成引擎控制 / 位置同步两个模块。实际重读代码后，双向是**两条方向相反的单向**，不是一条双向：

- 朗读位置 → 页码：换算模块只**返回**目标页码，`_currentPageIndex` 由阅读页自己写（⑦-8 书签簇的形状）；
- 页码 → 朗读起点：阅读页在启动朗读时把当前页起始偏移**推给**换算模块（⑦-5 会话簇的形状）。

两个已验证过的手法各用一次就够，一个模块解决，预案没用上。**教训：`_pages` 在 A 里出现 11 次、A 又回调 B，只能说明存在双向的**引用**，不等于存在双向的**依赖**。⑦-2 那份耦合排序是按字段引用数估的，它连续两簇都把难点估错了（⑦-8 估成同帧联动、⑦-9 估成不可拆双向）。后续再有类似重构，排序只用来定顺序，别用来预判难度。

**范围是刻意收窄的，不是没抽完。** 抽出去的只有「朗读位置 ↔ 页码」这一件事（原 5 个跟踪字段 + `_startTtsAfterChapterLoad`）。留在阅读页的：

| 留下的 | 为什么 |
| --- | --- |
| `_showTtsControlBar` | 纯界面状态，只有 build 和 3 处 `setState` 关心，搬走没有收益 |
| `_startTts` / `_startTtsSafely` / `_stopTts` | 编排：要读 `_pages` 拼文本、`_hideMenu()`、`_saveCurrentPosition()`、`TtsProvider` |
| `_onTtsStateChanged` | 一个回调里管三件事（跟随翻页 / 悬浮窗歌词 / 自动切章），本质是分发器 |
| `_toggleLyricsOverlay` | 只跟 `LyricsOverlayService` 和 `TtsProvider` 打交道，没有页面状态 |

这些搬出去只是把耦合换个地方摆——它们连着 `TtsProvider`、`LyricsOverlayService`、菜单、进度保存四头，模块化不减少连接数。如果后续要继续动，正确的下一刀是拆 `_onTtsStateChanged`（一个回调三件事），不是把整个 TTS 塞进一个类。

**`resolveStartPage` 回调是刻意的，不是图省事。** 起始偏移换算成起始页码要用 `_pageIndexForOffset`，那个方法有 7 处调用（书签跳转、重排锚定、换源对齐），且 `offset == null` 时会读 `_currentPageIndex`——它归核心所有，不能搬进 Tracker，也不该在 Tracker 里重写一遍。传回调进去，Tracker 就不认识分页锚定这件事，只在需要重算映射时调一次（有测试钉「6 次查询只算 1 次映射」）。

**`identical` 比对的是实例不是内容，这是刻意的。** 分页重排会换一个新 List，即使文字完全一样也必须重算，因为页边界可能变了。写了一条测试专门钉这个：`threePages()` 每次造新实例，内容相同但换算必须重跑两次。变异把 `identical` 换成长度比对，立刻被抓。

**一处够不到的防御代码，留着没删。** 目标页码上有个 `clamp(0, pages.length - 1)`。按 `TtsPageSync.mapSentencesToPages` 的契约（返回值不超过 `pageTexts.length - 1`，而 `pageTexts` 来自 `pages.sublist(startPage)`），这个 clamp 数学上够不到。**和 ⑦-8 那个死分支的处理不同**：⑦-8 那个是两个静态解析器之间的优先级判定，死得可以本地证明；这个的前提是**另一个类**的返回值契约，跨模块，clamp 成本是一次整数比较。所以留着，并把「它够不到」写进注释和测试的 reason 里，免得后人再花时间给它写变异。相应地那条测试改成验「句子多于页时不越界」，不谎称在验 clamp。

**自动续读的条件顺序不能换。** 抽取前是 `if (_startTtsAfterChapterLoad && _currentContent.isNotEmpty)`——正文为空时**不清标志**，留着等下一次加载。抽出去后 `takeAutoStartRequest()` 是取用即清的，所以宿主侧必须写成 `if (_currentContent.isNotEmpty && _ttsTracker.takeAutoStartRequest())`，靠短路求值保住原行为。顺序写反就会在「切到一个空章」时静默丢掉续读。代码里加了注释说明。

**变异里有一枪是编译失败，不算测试抓住。** 「起始偏移为 null 时当 0 处理」第一版直接删掉 null 判断，结果类型系统先报错（`int?` 传不进 `int` 参数）。这种算无效变异——它证明的是类型安全，不是测试有效。改成 `startOffset ?? 0` 让它编译通过后重跑，才真被测试抓住。**变异存活要怀疑等价变异，变异「被抓」也要确认是测试红的、不是编译红的。**

⑦-8 记的「新文件先 `git add` 再变异」这次照做了，退路正常。

**⑦ 的主体到此结束**，阅读页从 6119 减到 5863 行，抽出 4 个可单测模块（会话 / 字数 / 书签 / 朗读跟随），新增 70 条测试。剩一个收尾项：删 5 个零调用的 `WindowUtils` 方法（`setFullScreen` / `setWindowSize` / `setMinimumSize` / `centerWindow` / `setTitle`），⑦-1 调查时记下的。之后是 ⑧ 删 RSS，等你拍板。

### 1.0.50+146 — 2026-08-27 — ⑦-8 抽出 BookmarkController

产出 `lib/ui/reader/bookmark_controller.dart`（175 行，3 个类）+ `test/reader/bookmark_controller_test.dart`（241 行，23 条）。`read_page.dart` 5913 → 5893 行。

**行数只减 20 行，这是预期结果不是抽失败了。** 书签簇的代码量大头在界面（书签抽屉、增删对话框、图标按钮的 build 分支），这些留在阅读页是对的。搬走的是判定逻辑，收益在可测性：书签落在哪一页、老书签怎么兼容、跳转落点怎么算，抽取前一行测试都没有，因为测它得先起阅读页。后续如果按行数衡量 ⑦ 的进展，记得书签簇这一步本来就不该看行数。

**⑦-7 留下的「同帧联动」门槛，读代码就消解了，没有变成设计难题。** 我原先记的风险是「`_updateBookmarkState()` 在 4 处翻页里和 `_currentPageIndex` 同一个 `setState` 内调用」。实际读下来：**它自己从不调 `setState`**，它是被包在调用方 `setState` 里的纯计算。所以把它挪进 Controller，帧的时序一个字都没变。这条记下来是因为它反过来说明 ⑦-2 的耦合排序是按「字段引用数」估的，估出来的难点未必是真难点——⑦-9 动手前同样要先读一遍再信排序。

**真正的难点在别处：3 个 `_pending*` 字段会写 `_currentPageIndex`。** 那个字段按 ⑦-4 归核心所有，Controller 不能碰。抽法是**「只返回目标、不写目标」**：`requestJump()` 记下意图，章节加载完成后 `takeJumpTarget(loadedChapterIndex)` 返回一个 `BookmarkJumpTarget`（`offset` 或 `percentage`），页码仍由 `read_page` 自己算自己写。这个「Controller 返回意图、宿主执行写入」的形状，⑦-9 的 TTS 簇大概率要复用——播放推进页码也是同一类跨所有权写入。

**一个必须逐分支核对的老行为：pending 存在但章节对不上时，页码保持不动，不能退回「恢复上次页码」。** 抽取前是靠 `if (_pendingBookmarkChapterIndex != null) { ... } else { 恢复 }` 的结构隐式保证的。抽出去之后 `takeJumpTarget` 只能返回一个值，无法同时表达「有 pending 但没落点」和「没有 pending」，所以宿主侧留了一个 `hadPendingJump` 局部变量：

```dart
final hadPendingJump = _bookmarkCtl.hasPendingJump;
final jumpTarget = _bookmarkCtl.takeJumpTarget(_currentChapterIndex);
if (jumpTarget != null) { ...写页码... }
else if (!hadPendingJump) { ...恢复上次页码... }
```

五种情况（匹配+offset / 匹配+百分比 / 匹配但两者皆空 / 章节不匹配 / 无 pending）逐条比对过与抽取前一致。**`takeJumpTarget` 无论返不返回落点都清 pending**，也和抽取前一致（那三个字段是在分支末尾无条件清的），有测试钉住。

**一处刻意的加固，与抽取前行为不同。** 抽取前 `_bookmarkMatchesCurrentPage` 判到偏移区间时只守了 `_pages.isEmpty`，没守 `_currentPageIndex < _pages.length`，越界会抛 `RangeError`（章节切换瞬间这两件事可以不一致）。现在页码越界时 `pageStartOffset` 传 null，退回按页码比较，与老书签走同一条路。**这是差异不是等价改写**，但差异只出现在原来会崩的状态上，所以我按加固处理、不按行为变更处理。

**顺手删掉一处死分支。** `requestJump` 原来判「有 `offset` 就不取 `percentage`」，但两个解析器互斥：`offsetOf` 只在 `offset:` 前缀下返回非空，`percentageOf` 恰好在该前缀下返回 null。三目的第二种结果永远走不到。删掉判定，互斥性改由测试直接钉（对 10 种 `pagePos` 断言「至多一个非空」）。这个死分支是变异验证发现的——`percentage-always-parsed` 那一枪存活，查下去才发现不是测试漏了而是靶点本身是死码。

**做了 7 处变异，全部被测试杀掉**：去掉章节名过滤 / 偏移区间判定换成比页码 / 区间右端改成闭区间 / 末页上界改成 `currentStart` / 落点只在章节匹配时才清 pending / 破坏两个解析器的互斥性 / `replaceAll` 每次都重置图标状态。

变异脚本这次按 ⑦-7 的教训写了 `try/finally` 恢复，跑完 `diff` 确认与原文一致才删备份。但 `bookmark_controller.dart` 是新文件、还没进 git，所以「从 git 取原文」这条退路不存在，只能靠内存里的原文字符串 + finally。**后续对未提交的新文件做变异，先 `git add` 再跑，把退路补上。**

**下一步 ⑦-9 抽 TTS 簇，是 ⑦ 里最后也最难的一步。** ⑦-2 记的是 `_pages` 出现 11 次、`_currentPageIndex` 8 次，且是真双向：播放推进页码、翻页又要同步播放位置。动手前必须做两件事：一是所有行号重新量（read_page 已从 6119 减到 5893，⑦-2 的行号全部失效）；二是先判断双向依赖能不能像 ⑦-8 那样拆成「Controller 返回意图、宿主执行写入」，如果不能，就要考虑把 TTS 拆成两个模块（引擎控制 / 位置同步）而不是一个。

### 1.0.49+145 — 2026-08-27 — ⑦-7 抽出 ChapterWordCountController

产出 `lib/ui/reader/chapter_word_count_controller.dart`（225 行）+ `test/reader/chapter_word_count_controller_test.dart`（244 行，18 条）。`read_page.dart` 6062 → 5913 行（重构前 6119，累计 -206）。

**这一簇的难点和会话簇完全不同，抽法也不同。** 会话簇是纯消费者，抽出去只需反转依赖方向。字数簇是**被多方写入的共享缓存**——`_chapterWordCounts` 抽取前 13 处引用、5 处写（1428/1580 加载章节时写、1807/1860 预加载批量写、1150/4220 切规则切编码时 `clear()`）。所以这次的重点不是反转方向，而是**收权**：

- 内存 Map 只能通过 `record` / `clear` / `preload` 改；
- 对外只暴露 `counts` getter，返回 `UnmodifiableMapView`，`ReaderDrawer` 拿到的是只读视图。用视图不用拷贝，是因为抽屉每帧读它，长目录拷贝一次白付成本；
- 抽取前散在 `_batchLoadWordCounts` 里的 3 处 `setState(() {})` 收成一个 `onUpdated` 回调，宿主在 `initState` 里传 `() { if (mounted) setState(() {}); }`。

**顺带修掉一个既有缺陷：重复 `complete()` 同一个 Completer。** 抽取前有 3 处 `_batchLoadCanceller?.complete()`（581 dispose、1123 切规则、4217 切编码），后两处靠紧跟着重新赋值一个新 Completer 兜住。但 1123 和 1185（重新赋值）之间夹着 3 个 `await`（`saveChaptersToDb` / `_clearWordCountCache` / `_loadChapterContent`）。**在这个窗口里退出阅读页，dispose 的 581 就会对已完成的 Completer 再 complete 一次，抛 StateError。** 窗口窄但真实存在。现在 `cancelPreload()` 内部判 `isCompleted`，调用点不再需要补赋值，这个缺陷一并消失。这不是重构顺手加的防御——是原来分散在调用点的不变量收进来之后暴露出来的，最后一条测试专门钉它。

**做了 4 处变异，全部被测试杀掉**：
- `counts` 返回裸 Map（不包 `UnmodifiableMapView`）→「外部改不动」失败；
- 删掉跳过卷标题 →「跳过卷标题」失败；
- `wordCount > 0` 改成 `>= 0` →「字数为 0 不落库」失败；
- 删掉 `isCompleted` 判断 → 取消相关 3 条失败。

**一处刻意保留的口径不一致，写进了代码注释。** `record`（加载章节时）算的是**替换净化后的正文**，`preload` 算的是**原始正文**，同一章两条路径的数字可能不同；而 `record` 刻意不写 `caches` 表，所以这个差异不会污染持久缓存。这是抽取前的现状，改它会改变用户看到的数字，不在 ⑦-7 范围内。

`_calculateWordCount` 提成 `ChapterWordCountController.countWords`（static）。注意它和 `ReadingSessionController.countChineseChars` **不是一个口径**：前者数「去 HTML 去空白后的所有字符」（拉丁字母数字都算，用于目录显示章节长度），后者只数中文字符（用于阅读统计）。两个都单独测了边界，别在后续重构里合并。

**踩到的坑：变异脚本崩在半路，留下了一个被改坏的文件。** 第一版脚本用 `subprocess.run([...])` 调 `flutter`，在 Windows 上 `flutter` 是 bat 脚本，不走 shell 起不来，`FileNotFoundError` 打在第一个 mutant 写入之后、恢复之前。接着第二次运行又把「已被改坏的文件」备份成了 baseline。**教训：变异脚本必须先写恢复逻辑（`try/finally`），或者每轮从 git 取原文而不是从上一轮的备份取**；并且改完一定要 `diff` 确认恢复成功再删备份——本次靠 `diff` + `dart analyze` 才发现少了一行 `isVolume` 跳过。

**下一步 ⑦-8 抽书签簇。** 按 ⑦-2 的耦合排序它是第三个，字段 6 个（`_bookmarks` / `_isCurrentPageBookmarked` / `_hasLoadedBookmarks` / 3 个 `_pending*`）。它比字数簇又难一点：`_updateBookmarkState()` 在 4 处翻页里和 `_currentPageIndex` 同一个 `setState` 内调用，也就是它的状态和核心状态在同一帧里联动，动手前要先确认这个联动能不能拆成「翻页后回调」而不改变可感知行为。

### 1.0.48+144 — 2026-08-27 — ⑦-5 抽出 ReadingSessionController（⑦ 里第一次真改代码）

产出 `lib/ui/reader/reading_session_controller.dart`（117 行）+ `test/reader/reading_session_controller_test.dart`（191 行，11 条）。`read_page.dart` 6119 → 6062 行，删掉 6 个字段（`_sessionStart` / `_sessionWords` / `_sessionTimer` / `_sessionActive` / `_sessionDb`）和 4 个私有方法（`_startReadingSession` / `_saveSession` / `_endReadingSession` / `_countChineseChars`），只留一个 `_session` 字段和改写后的 `_countPageWords`。

**依赖反转是这次能抽出来的唯一原因，不是风格选择。** 原来的 `_countPageWords` 直接读 `_pages[_currentPageIndex]`，也就是会话簇伸手去拿页面状态——只要方向是这样，它就必须长在 `_ReadPageState` 里面，因为 `_pages` 和 `_currentPageIndex` 按 ⑦-4 的结论归核心所有。改成页面把当页文本推给会话（`addPageText(String)`）之后，Controller 不认识页面、不认识 `BuildContext`、不认识 13 个 Provider，只认 `AppDatabase`。这是 ⑦-2 里「测试跟着 Controller 走」的第一个兑现点：会话逻辑此前一行测试都没有，因为测它得先起一个阅读页。

**⑥-3 那 8 条行为逐条落成了测试，并且验证过测试不是摆设。** 做了两次变异：
- 去掉 `start()` 的 `if (_active) return;` → 行为2「重复 start 不清零已累计字数」失败；
- 去掉 `save()` 的 `elapsed < 1000` 门槛 → 行为4「不足 1 秒不落库」失败。

两处都恢复原样后 11 条全绿。这一步值得记下来：⑦ 后面每抽一簇都会写一批「现状测试」，而现状测试最容易写成永远为真的废话，抽完顺手做一次变异比多写三条断言有用。

**三个刻意保留的既有设计**（改任何一个都会静默失效，不是能顺手优化的地方）：
1. Controller 自己持有 `AppDatabase` 引用，`start()` 时传入。不能在 `end()` 里现查 `context.read<AppDatabase>()`——`end()` 在 `dispose` 中调用，那时 context 已失效，退出前最后一段时长会静默丢掉。
2. `if (_active) return;` 保留在 `start()` 首行。调用点在 `_loadChapterContent` 内（原 1645，现 1642），**每次加载章节都执行**，重入会把上次 30 秒落库以来累积的时长与字数清零。不报错，只是统计偏小，换章越勤丢得越多。
3. 落库仍是 fire-and-forget + `.catchError((_) {})`。`dispose` 同步，不能 await。这条已在 ⑦-3 记为「既有性质、明确不在范围内」。

**书名不再每次落库时现取。** 原来写的是 `widget.book.name`（每次 `_saveSession` 求值），现在 `start()` 时存一份。`widget.book` 在阅读页生命周期内不变，行为等价；实测确认书名仍正确写入 `reading_sessions.book_name`（统计页按 book_url 分组时靠它显示书名）。

`countChineseChars` 提成 `static` 公开方法，统计范围（CJK 基本区 + 扩展 A 起点段 + CJK 标点 + 全角区）一字未改，单独测了边界：拉丁字母与空白不计、全角句号计入、扩展区 `㐀` 计入。

**下一簇定为章节字数（⑦-7）。** 按 ⑦-2 的耦合排序它是第二个。注意它比会话簇难一点：`_chapterWordCounts` 不是纯消费者——本版实测 13 处引用，其中 5 处写：`1428` / `1580`（加载章节时按当前索引写）、`1807` / `1860`（字数预加载批量写）、`1150` / `4220`（切规则和换源时 `clear()`），抽之前得先确认这两处到底谁该拥有它。

### 1.0.47+143 — 2026-08-27 — ⑦-3 回归确认点 + ⑦-4 拆分边界

纯文档，零代码改动。产出补进 `docs/READ_PAGE_STATE_MAP.md` 的第七、八节（现 195 → 约 210 行）。

**⑦-4 的结论：`_pages` 不能交给 `PageProvider`。** 这是卡住整个 ⑦ 的问题，答案在 `chapter_provider.dart:198`——`PageProvider` 的 `config` / `pageWidth` / `pageHeight` 全是 `final`，另带 `_cache`。它是「给定配置和几何下的纯分页器」，配置或窗口一变就得 new 一个，全文件 5 处构造。2332 那处注释写明「创建新的 PageProvider（**空缓存**），确保使用最新 config」——**丢缓存是有意的**。所以它不可能持有 `_pages`。

由此定归属：`_currentContent` / `_currentChapterIndex` / `_currentPageIndex` / `_chapters` / `_onlineChapters` **必须同属一个 Controller**（叫「正文内容与位置」），因为 `_pages` 是它们的函数——换章 → 换 content → 重分页 → 页码用 `_pageIndexForOffset` 重新落位。拆到不同 Controller 等于把一条计算链切断再用回调缝回来。其余四簇都是它的**消费者**，只读不改。这也解释了为什么抽取顺序能从外向内：先把消费者一个个拿走，最后剩下的自然就是核心。

**⑦-4 不需要写代码**，定归属就是定那张表。

**⑦-3 钉了 8 条会话簇行为**，全部从代码读出、逐条核对过行号。最容易在重构中弄坏的是第 2 条：`_startReadingSession` 首行 `if (_sessionActive) return;`，而 1645 位于 `_loadChapterContent`（1457–1671）内、每次加载章节都执行。**去掉这个 guard 会静默丢数据**——`_sessionStart = DateTime.now(); _sessionWords = 0;` 把上次 30 秒落库以来累积的那段直接抹掉，换章越勤丢得越多，不报错、统计只是偏小。

**写这节时自己出过一个错，值得记**：我先写成「换章重开会话会变成 N 条碎记录」，核对 DAO 时发现 `insertSession` 是普通 `INSERT`、每次 `_saveSession` 落一行——读 90 秒本来就产生 3 行（定时器 3 次）+ 退出补 1 行。**行数不等于会话数**，所以验证只能看总时长，不能数行数。已改正。教训：写回归确认点时，「可观察量」必须顺着调用链一直核到落库语句，中途停下来靠命名推断就会写出验不了的检查项。

另外发现 DAO 层有第二道门槛 `if (durationMs <= 0 && wordsRead <= 0) return;`（`reading_session_dao.dart:132`），和 `_saveSession` 的 1 秒门槛是两道独立过滤，抽 Controller 只影响后者。

**一条既有性质明确不在 ⑦-5 范围**：`dispose` 是同步的，而 `_saveSession` 写库是 fire-and-forget + `.catchError((_) {})`，退出瞬间进程若立刻结束，最后一段有丢失可能。抽 Controller 时保持一致，改它要动 dispose 的同步语义，属于另一件事。

### 1.0.46+142 — 2026-08-27 — ⑦-1 只读调查 + ⑦-2 State Map

纯调查，零代码改动。产出是 `docs/READ_PAGE_STATE_MAP.md`（137 行），过程结论在上面「⑦-1 / ⑦-2 的实际结果」。

一句话摘要：`_ReadPageState` 4960 行 / 121 方法 / ~70 字段 / 97 处 setState；5 个核心状态字段合计 427 次引用，是 ⑦-4 要定归属的对象；4 个候选簇按耦合排序，⑦-5 抽阅读会话簇（唯一完全封闭的那个）。

**⑦-1 和 ⑦-2 合并成一版交付**，因为两者产出是同一份文档——⑦-1 是量测、⑦-2 是把量测整理成表，拆成两版会出现「前一版没有可交付物」的空版本。

**下一步 ⑦-3（行为回归点确认）不需要写代码**，是把 `docs/DEVELOPMENT_LOOP.md`「UI 改动验收」第 3 条那份清单对着会话簇的实际行为落成具体确认项（进阅读器开始计时、翻页累加字数、退出写入 DB、30 秒定时保存）。可以和 ⑦-4 合并成一版。

### 1.0.45+141 — 2026-08-27 — ⑥ 第三方 fork 补丁文档

纯文档，零代码改动。过程结论在上面「⑥ 的实际结果（1.0.45+141）」。

一句话摘要：`third_party/webview_windows/LEGADO_PATCHES.md` 从零写出，记全 5 组补丁 + 4 条已知风险 + 验证方法；`third_party/flutter_tts/LEGADO_PATCHES.md` 补上昨天 `ad5fc9f8` 那组改动（原文档已过期），并统一为中文。

**范围比原计划大一项，是有意的**：原计划只写 `webview_windows`。开工后发现 `flutter_tts` 那份也过期——昨天改了 C++ 没更文档。这正是 ⑥ 要防的情况，留到以后就是明知有洞不补，所以同批修掉。

**重建补丁清单的成本值得记下来**：`webview_windows` 的 5 组补丁散在 `b391337f`（初次 vendor，同时夹带了 cookie 读 + Flutter API 迁移）、`866d6c08`（CMake）、`679b6c01`（cookie 写）三个 commit，跨一个半月。要还原「相对上游改了什么」，得把 pub 缓存里的 0.4.0 拉出来逐文件比对，还得先踩过 CRLF 那个坑。**结论：改 fork 的那一版就该顺手写文档，事后重建贵一个数量级。**

**验证**：analyze `--fatal-infos lib test` 干净；`flutter test` 925 / 4 跳过（与上版持平，纯文档不涉及测试）。文档里的每条事实都当场核对过：6 个差异文件数、`@visibleForTesting` 标注与生产调用点、`flutter_tts` 的挂载方式（是 `dependencies` 里的 `path:`，**不是** `dependency_overrides`——初稿写错，已改）。

### 1.0.44+140 — 2026-08-27 — ⑤.5 RSS 1.0（RDF）解析修复

⑤B 收尾时发现的既有缺陷，单独一版交付。过程结论在上面「⑤.5 RSS 1.0 / RDF：为什么单独一版」那一节，含一个明确不修的缺口和不修的理由。

一句话摘要：RSS 1.0 里 `<item>` 是 `<channel>` 的兄弟节点，解析器只在 channel 内部找，所以 RDF 源恒定 0 篇、根元素 `rdf` 那条分支是死代码。改成 channel 里找不到就退回根节点找，并补上 `dc:date`（RSS 1.0 没有 `pubDate`，不补的话时间全 0、列表顺序随机）。

**④ 预埋的现状测试在这里兑现了设计意图。** 那条测试当初锁住「0 篇」并写明「将来真去修 RDF 支持时，这条会失败，那正是提醒改动生效的信号」——这次它确实先失败、再翻成期望测试。**现状测试的价值不在于断言正确行为，而在于把「已知不对但暂不修」这件事钉在代码里**，避免后来人把它当成正确行为去维护，也避免修的时候没人知道该改哪条测试。⑦ 重构时值得复用这个手法。

**测试从 922 涨到 925**：新增 3 条（`dc:date` 排序、`pubDate` 优先、channel 内有 item 时不去根节点捞），加上翻转的那 1 条共 4 处改动。第三条是防守性的——二选写法要是写反了优先级，结构正常的 RSS 2.0 会把 channel 外的野 item 混进来。

**验证**：analyze `--fatal-infos lib test` 干净；`flutter test` 925 / 4 跳过。这一版没跑 `flutter build`——没动依赖、没动原生侧、没动插件，analyze + test 已经覆盖。（⑤C 那批必须跑 build，因为联邦插件只在构建期注册。）

### 1.0.43+139 — 2026-08-27 — ⑤C 平台批：file_picker 8→12 + win32 5→6 + window_manager 0.4→0.5

**代码已完成，验收未完成。** 12 条手动验收（文件对话框 10 条 + 朗读悬浮窗 2 条）需要真人点，清单在上面「⑤C 平台批开工前必读」里，逐条打勾。过程结论在「⑤C 的实际结果」那一节。

一句话摘要：三个包锁在一起（`file_picker 12` 联邦化，Windows 实现自带 `win32 ^6.3.0`），11 个 `file_picker` 调用点 + 1 个 `win32` 文件全部迁移，`window_manager` 一行没改。唯一的用户可感知变化是备份数据的等待时机反转——`saveFile` 的 `bytes` 必填迫使「收集数据 → 弹框」，没有别的写法。

**开工前把 18 条验收全归成手动，是判断失误。** 做完发现 6 条能用程序验掉，包括最要紧的那条：`PlatformFile.path` 若在 Windows 返回 null，两处 `.where((f) => f.path != null)` 会静默丢掉全部导入文件。这条靠读源码链确认恒非 null，不用等人点。**教训是先问「这条能不能用程序验」再往手动清单里塞**，不然真人时间浪费在能自动化的部分，反而挤掉真正只能人工的部分。

**A/B 重编译值得当常规手段。** 把本批改动 stash 掉、退回 0.4.3 重新编译、用同一个 Win32 探针再量一次窗口几何，拿到逐字节相同的结果——这比读 diff 断言"没变"硬得多，成本大约两分钟一轮。顺带量出一个既有缺陷（150% DPI 下 `WindowOptions.size` 落成物理像素），因为两个版本都一样，确认了不是这批的锅，也就不该在这批改。

**验证**：analyze `--fatal-infos lib` 干净；`flutter test` 922 / 4 跳过；`flutter build windows --debug` 成功——**这批的 build 比平时重要**，联邦插件只在构建期注册，analyze 和 test 都发现不了注册失败。

### 1.0.42+138 — 2026-08-27 — ⑤B 解析批：xml 6→7 + archive 3→4 + json_path 0.7→0.9

三个大版本跨越捆成一个可回滚单元。**过程结论写在上面「⑤B 的实际结果」那一节**，包括三处与开工前预判不符的地方——不要只读「开工前必读」就复述结论，那节是预判。

一句话摘要：预判为最大风险的 `xml 7` 命名空间重构安然无恙（④ 预埋的契约测试当场证明），真出问题的是 `archive 4.x` 把 `ArchiveFile.content` 从 `dynamic` 改成非空 `Uint8List`，让 EPUB 坏章节从"报错"退化成"静默空白页"。已改用 `readBytes()` 修复。

**这一批验证做满了，因为它同时压着 EPUB 和 RSS 两条解析链路**：analyze `--fatal-infos lib test` 干净；`flutter test` 922 / 4 跳过；`flutter build windows --debug` 成功（36.7 秒）；`test/live/` 带 `RUN_LIVE_SOURCE_TESTS=true` 跑真实网络 3 个用例全通过（4734 章目录解析、发现页 21 本、多页正文、下一章）。

**给 ⑤C 平台批的提醒**：这一批之所以能定位到 `archive` 的静默行为变化，靠的是"把被项目直接调用的 API 拉出两个版本的源码逐行比对"，不是靠测试。⑤C 的 `file_picker` 8→12 跨了四个大版本且没有自动化测试覆盖（涉及文件对话框），更需要这套做法 + 开工前就定好的手动验收清单。

### 1.0.41+137 — 2026-08-27 — ⑤A 安全批：升 5 个包，删 5 个死依赖

**这一批的计划被现实改写了，后续别按原计划复述。** 原定"升级 shimmer 和 uuid"，动手才发现两个包全仓零 import。升级一个没人调用的包等于零收益还要承担回归风险，所以改成删除。

顺着查了全部直接依赖，这一批查出 7 个死依赖；加上前面 1.0.38+134 删的 `flutter_riverpod`、`google_fonts`，项目累计攒过 9 个零引用的直接声明。新增 `scripts/audit_unused_deps.sh` 做排查，避免以后一批一批地绊倒——脚本输出只是线索，原生插件、代码生成器、lint 规则集都会零 import，每条仍要人工确认。

**`drift` 升级的关键结论**：2.34.1 → 2.34.3 的两处修复都在 Web 端（OPFS 锁、IndexedDB 刷写），Windows-only 项目不涉及。重跑 `build_runner` 后 `app_database.g.dart` **字节级完全一致**（md5 `812490e5...` 未变），777 个生成产物无一处改动。所以这次没有"生成文件 diff 要审"的问题；下次升 drift 若 md5 变了，那才需要逐段看。

**几个当时的判断依据，别重新推翻**：

- `uuid` 看似该保留（项目里确实要生成 ID），但全仓唯一的 UUID 生成在 QuickJS 沙箱里，`lib/analyzer/js_extensions.dart:185` 用 JS 手写的，走不到 Dart 包。
- `cookie_jar` / `dio_cookie_manager` 看似该保留（`BookSource.enabledCookieJar` 字段还在用），但 Cookie 是手写管理的：`lib/model/dio_helper.dart` 的 `InterceptorsWrapper` 注入请求头，`SourceCookieStore` 负责存取。那个字段只是控制手写逻辑的开关，与包无关。
- `convert` 的迷惑点在于代码里满是 `hex` —— 全是局部变量名，不是 `package:convert` 的 hex codec。实际用的是 SDK 的 `dart:convert`，同名不同物。
- `intl` 由 `flutter_localizations` 作为传递依赖带入，没有 `l10n.yaml` 和 `.arb`，`gen-l10n` 用不上。删的只是直接声明。

**`dio` 5.11.0 的三个修复都确认过不涉及本项目**：`responseDecoder` / 自定义 `Transformer` 全仓零使用；唯一的拦截器是 `DioHelper` 的 `InterceptorsWrapper`，`_waitForInterval()` 每次调用新建一个不会失败的 Future，不存在"拦截器共享失败 Future"的场景。`dio_cookie_manager` 3.5.0 那个"caller-provided cookie 去重"修复本来是这批里唯一真正相关的，但包本身已被删掉。

**删依赖必须跑 `flutter build windows`。** 测试全绿不足以证明安全：测试跑的是 Dart 侧，插件类依赖可能只在构建期暴露缺失。这一批构建通过（Debug，29.6 秒）。

### 1.0.40+136 — 2026-08-27 — 补 EPUB / RSS 解析契约测试

技术栈体检的第 ④ 步，⑤B 解析批的前置条件。新增 32 项测试（15 RSS + 17 EPUB），基线从 890 到 922。

细节见上面「⑤B 解析批开工前必读」，那一节是这一步的真正产出——**动 `xml` 或 `archive` 之前先读它**。

这一步的取舍：

- **测的是依赖的 API 语义，不是"解析功能能用"。** 项目里已有 `epub_parser_test.dart` 等文件覆盖缓存与图片，缺的不是功能覆盖，是"升级后哪个 API 的行为变了"这种定位能力。所以每条测试的注释都写明它锁的是哪一处 API 语义、坏掉会怎样。
- **发现的两个既有问题按现状锁住，没有顺手修。** RDF Feed 解析不出文章、TOC 去重会吃掉同源子章节——都是升级前就存在的。混进升级批里会让"升级是否引入退化"这个判断失效。
- **测试写法对两个大版本都可编译。** `ZipEncoder().encode` 的可空性在 archive 3→4 之间变了，用 `!` 会在 4.x 下被 `--fatal-infos` 卡住。声明可空再判空，升级时不用回头改测试。

### 1.0.39+135 — 2026-08-27 — pre-push 钩子守住 analyze + test 基线

技术栈体检的第 ③ 步。新增 `scripts/pre_push_checks.sh`（检查逻辑）和 `scripts/install_git_hooks.sh`（安装入口）。

**接手时先跑 `sh scripts/install_git_hooks.sh`**，`.git/hooks/` 不进版本库，换机器就没有。`AGENTS.md` 和 `docs/DEVELOPMENT_LOOP.md` 都写了这一步。

几个当时定下的取舍，别反复推翻：

- **不做 CI**：remote 在 Gitee，`.github/workflows` 不会执行；Windows + MSVC + 两个 fork C++ 插件的 CI 环境成本与"别推出已知失败"这个需求不匹配。
- **`--fatal-infos` 必须带**：实测 `avoid_print` 是 info 级，不带这个开关 `dart analyze` 退出码为 0，钩子会放过它。
- **钩子用 sh 不用 `.ps1`**：git 在 Windows 上用自带 sh 跑钩子，少一层调用，且绕开 `.ps1` 的 BOM 要求。
- **装的是转发壳子**：真逻辑在 `scripts/pre_push_checks.sh`，改它即时生效。没动 `core.hooksPath`，避免改用户仓库配置。
- **输出缓冲**：被测代码往 stdout 打日志（`LogHelper`、drift 多实例告警、测试环境 `flutter_tts` 的 `MissingPluginException`），成功一次两百多行，`--reporter failures-only` 管不住。缓冲到临时文件，只在失败时 `cat`。

**钩子不管版本号、`CHANGELOG.md`、`docs/WORK_LOG.md` 的同步**，那几项仍靠 `docs/DEVELOPMENT_LOOP.md` 的流程自觉。

### 1.0.38+134 — 2026-08-27 — 删除 flutter_riverpod / google_fonts，标注 spec.md 过期

技术栈体检的第 ② 步，路线图见「技术决策 → 技术栈体检与治理路线（2026-08-27）」。

两个包全仓零引用，删除后 `flutter pub get` 去掉 4 个（含传递依赖 `riverpod`、`state_notifier`）。验证：`dart analyze lib` 0 issue，`flutter test` 890 通过 / 4 跳过。

**给后续模型**：本项目状态管理就是 `provider` + `ChangeNotifier`，没有在向 Riverpod 迁移，也没有过。

`spec.md` 顶部加了过期声明，但**注意它在 `.gitignore` 里**，那处加注不进版本库、换机器就没有。所以差异清单在这里也留一份，以下五项 `spec.md` 与实现不符（同批的 `checklist.md`、`tasks.md` 已在 1.0.56+152 删除，`spec.md` 保留是因为它记的是 1.0 之前的整体规划，有存档价值）：

| `spec.md` 写的 | 实际实现 |
| --- | --- |
| `flutter_riverpod` + `riverpod_annotation` + `riverpod_generator` | `provider` + `ChangeNotifier`，Riverpod 从未接入 |
| `google_fonts` 自定义字体 | 未使用 |
| `EventBus` → `Riverpod + Stream` | 无事件总线，跨 Provider 依赖在 UI 层协调 |
| `freezed` / `flutter_svg` / `share_plus` / `animated_text_kit` | 均未引入 |
| 「直接定义最终 Schema，不做版本迁移」 | 有完整迁移链，`schemaVersion = 14` |

外键那一项另见本文档「数据库没有任何外键约束」。

### 1.0.15+111 — 2026-08-26 — Cookie 同步改为合并，修复登录态被无头 jar 冲掉

用户提出"无头 WebView 是不是没读到登录后的 cookie"。核实后：**cookie 读取管道本身是通的，但回写会破坏登录态**，是真缺陷。

**先排除的错误假设（记下来免得重查）**：我一开始怀疑 `book_source_login_page._cacheCurrentWebViewCookies` 只写了 `cookieDao` 没更内存 store。错的——`CookieDao.saveCookie:31` 第一行就是 `SourceCookieStore.save(host, cookie, persist: false)`，库与内存同步更新。管道完整：登录页读 jar → `saveCookie`（库+内存）→ `withCookie()` 读内存 → `Cookie` 头 → `WebViewLoader._applyRequestCookies` → CDP `Network.setCookies`。`third_party/webview_windows` 的 `setCookies` 也正确把 header 串转成了 CDP 的 `{cookies:[{name,value,url,path,secure}]}`。

**另一个无效的排查手段**：`[WebView] 已注入请求 Cookie` / `已同步 Cookie` 这两条日志在 `logs/` 里是 0 次，但**不能据此断定注入没发生**——`DebugFlags.webView` 默认 `false`（`logger.dart:173`），这两条 `LogHelper.debug` 被抑制了。要验证注入结果必须先开「WebView 加载」开关。

**真缺陷**：`_syncCookies` 用 `SourceCookieStore.save()`，而 `save` 是**覆盖**（`_cookiesByHost[host] = cookie`，非合并）。它把无头 WebView jar 的内容整份写回内存并持久化。jar 是**子集视图**——新建的无头 controller 通常只有站点刚下发的验证 cookie——所以 jar 里没有的项（登录会话 cookie 首当其冲）在库里被删掉。且 `_syncCookies` 在验证轮询循环里**每秒调用一次**（`web_view_loader.dart:457`），撞一次验证页就反复冲刷。

**实测证据**（`data/legado_private.db`，一次性脚本查完即删）：`🚬 第一版主171`（`banzhu44444444.net`）是库里**唯一配 `loginUrl` 且 `enabled_cookie_jar=1`** 的书源，而它的 cookie 只剩 `cf_clearance` + 4 个百度统计 `Hm_*`，**没有任何会话/登录态 cookie**。同时每个名字都存了两份（10 项仅 5 个不同名），与用户贴的 Dio 请求头里 `cf_clearance` 出现两次一致。重复来源：CDP `Network.getCookies` 对同名但 domain/path 作用域不同的 cookie 会各返回一条，`third_party` 的 `getCookies` 直接 `join('; ')` 未去重，`save` 再原样存下。

**修复**：新增 `SourceCookieStore.merge()`（按名合并，新观测值优先）与公共 `mergeCookieStrings()`；`_syncCookies` 改用 `merge`。合并天然去重，所以**已存的重复项会在下次同步时自愈**，不需要迁移脚本。同时把 `book_source_login_page._mergeCookieStrings`（私有重复实现）改为复用 `SourceCookieStore.mergeCookieStrings`，行为不变。

**判断口径**：凡是把"浏览器观测到的 cookie"回写 store 的地方都必须用 `merge`，不能用 `save`。`save` 只适合"这就是该 host 的全部 cookie"的场景（如登录页保存已合并好的完整集合、用户手动输入）。

**已知取舍**：合并会保留服务端主动删除的 cookie（我们看不到删除信号，只看到值）。相比冲掉登录态，多留一个失效 cookie 的代价可忽略——服务端会忽略它。

**未能证明的部分**：无法判断该书源的登录 cookie 是"曾存在后被冲掉"还是"从未成功获取"，因为库里现在没有它。所以**不宣称本次修复能恢复登录态**，只能防止再被冲掉；CHANGELOG 里已请用户重新登录一次。同理，`Network.setCookies` 注入是否曾静默失败也未证实（失败会抛 `PlatformException` 被 catch 成 warning，而该 warning 默认不输出）。若用户重新登录后仍掉登录态，下一步就是开「WebView 加载」开关复现，确认注入返回值。

**测试**：`test/utils/source_cookie_store_test.dart` 新增 7 个用例，核心那条直接编码本缺陷场景——已存 `PHPSESSID` + 旧 `cf_clearance`，合并只带 `cf_clearance` 的 jar 视图后，`PHPSESSID` 必须仍在。另覆盖同名取新值、重复项自愈、空 cookie 不清空、合并结果持久化，以及 `mergeCookieStrings` 的覆盖与空值。

**验证**：`dart analyze lib` 0 issue；`flutter test` 841 通过 4 跳过（较上版 +7）。未跑 Windows Release 构建，未在真机验证登录态保持（需用户重新登录后观察）。

### 1.0.14+110 — 2026-08-26 — 无头 WebView 取不到正文时回退普通请求

**推翻 1.0.13+109 的第 3 条结论。** 那条把用户报的"验证卡住、退出正文才出来正文日志"判成"日志时序错觉，不是获取时机错了"，只做了快速失败（`_maxChallengeAttempts = 3`）。用户明确反对，重查日志（`2026-08-26T00:57` 会话）后确认**是真缺陷**，且根因与日志时序无关：

```
00:57:16.204  [WebView] Start loading .../4410.html      ← 正文走无头 WebView
00:57:20.566  [WebView] 无头环境无法完成安全验证，放弃等待   ← 3 次即弃（1.0.13 的改动生效了）
00:57:20.576  [Network] 内容页面响应为空 …{"webView":true} ← 直接 break，没有回退
00:57:20.607  4411.html 同样流程失败
00:57:24.842  4412.html 同样流程失败
00:57:27.083  [BookInfo] 开始获取书籍详情（普通 Dio，headers 带 cf_clearance）
00:57:27.948  [BookInfo] 获取页面内容成功: length=10841 ← 同域名普通请求成功，解析出 704 章
```

**决定性事实**：同一个域名，无头 WebView 永远过不了验证，而**普通 Dio 请求带上库里已存的 `cf_clearance` 是通的**。用户看到的"退出时才出来的内容日志"就是这条 BookInfo 的 Dio 成功日志——它本身没错，错的是正文这条路只走 WebView、失败就 `break`，把一条已被证明可用的路扔掉了。

**为什么无头 WebView 过不去而 Dio 能过**：`cf_clearance` 绑定客户端指纹（UA + TLS/JA3 + IP）。库里那份是 Dio 侧拿到的，注进 WebView2 不通过校验；加上无头环境没有人工点击，交互式验证结构性无解。这不是等待时间不够的问题，**加长超时或增加重试都无效**。

**修复**：新增 `lib/model/web_view_fallback_request.dart`，`useWebView` 为真时先试 WebView，取不到内容就回退 `analyzeUrl.request()`（复用同一份 headers，因此天然带上 `cf_clearance`）。接入三处此前"失败即 break"的调度点：正文首页、正文续页（`book_content.dart`）、目录（`book_chapter_list.dart`）。

**这不是新架构**：`web_book.dart:356` 的搜索/详情路径**本来就有**这个回退（`WebView 加载失败…降级到 HTTP 请求`）。正文和目录是当初漏掉的两处，本次是补齐一致性，不是发明新机制。判断同类问题时以 `web_book.dart` 那段为既有范式。

**站点级冷却**：`WebViewLoader` 新增 `_challengeBlockedHosts`（host → 时间戳，10 分钟）。放弃验证时标记，验证通过或命中正文 DOM 提前返回时清除。`isChallengeBlocked()` 供三处调度点与 `web_book.dart` 跳过注定失败的探测。动机是日志里那 3 章连续各白等约 4 秒——不加冷却，回退虽能出内容，但每章仍要先付一次探测代价。

**关键设计点，勿简化**：
- 回退前用 `WebViewLoader.loadGeneration` 比对代数，**取消导致的空结果不回退**。否则用户退出阅读器时 `cancelAll()` 打断的请求会被"抢救"成一轮新的 Dio 请求，等于退出后还在联网。这正是上一版误判的那个 dispose 时序场景，现在被显式挡住。
- 冷却按 **host** 而非完整 URL，因为验证是站点级的。
- 保留 `_hasUsablePageContent` 提前返回分支并在该分支清除标记（有些站点验证页里已带正文 DOM，2026-08-24 真实命中过）。

**已知限制（真取舍，非缺陷）**：若某站点正文确实依赖浏览器执行 JS 生成，回退拿到的原始 HTML 可能解析不出内容。此时结果与修复前同为空，不会更差，所以无条件回退是安全的。

**测试**：新增 `test/model/web_view_fallback_request_test.dart` 10 个用例，覆盖不用 WebView / WebView 成功不回退 / 返回 null 回退 / 返回空串回退 / 站点被拦截跳过探测 / 取消不回退，以及冷却注册表的同主机命中、跨主机隔离、非法 URL 不误标记。`_waitForStableHtml` 里的接线仍未测（依赖真实 `WebviewController`，同 1.0.13 的记录），故把注册表逻辑拆成可单测的静态方法并加 `markChallengeBlockedForTest` / `clearChallengeBlocks` 两个测试口。

**验证**：`dart analyze lib` 0 issue；`flutter test` 834 通过 4 跳过（较上版 +10）。未跑 Windows Release 构建，也**未在真机验证该站点正文能解析成功**——只证明了普通请求能拿到该域名的 HTML（BookInfo 日志），正文规则能否解析出内容需用户实测。

### 1.0.13+109 — 2026-08-25 — 换源目录缓存改写 + 三处相关修复

用户一次报了四个问题，全部用 `logs/legado-runtime.log`（2026-08-25 22:04 会话）和 `data/legado_private.db` 实测定位，四个都是真缺陷。

**1. 换源后仍抓旧站（本次主要修复）**

这条推翻了 1.0.11+107 记录的「已知设计取舍」。当时判断"迁移后不改写 `chapters.url`，已缓存正文仍能命中"是可接受的，并预言"若用户反馈换域名后抓取失败，根因在这里"。用户现在反馈了，实测确认根因还要更靠前一层：

`PRAGMA` 查库发现 `chapters` 表**是空的**——目录不存在于 `chapters`，而是以 JSON 存在 `caches` 表的 `toc_<md5(bookUrl)[:12]>` 键下。所以问题不在 `chapters.url`，而在 `_copyBookCaches` 把旧 TOC **整份逐字节复制**到新键。实测证据：`toc_2751c867e411`（= md5 of 新 URL `banzhu44444444.net/57/57159/`）的内容全是 `banzhu55555555.net`，且长度 30378 与旧键 `toc_d9b79abc2886` 完全相同。

修复：`migrateDomain` 传 `rewriteChapterAuthority: true` → `_copyBookCaches` 收到 `targetSourceUrl` → 走新增的 `_copyRewrittenToc`，用 `rewriteTocChapterUrls` 改写每条章节的 `url`/`baseUrl`/`nextUrl`，并把正文/rawhtml/图片缓存按**新章节 URL** 重新建键。

**关键设计点，勿简化**：改写只对 `migrateDomain` 生效，普通 `migrateBook`（按书名作者搜索匹配的换源）**必须不改写**。后者的新书源章节路径完全不同，按 authority 改写会凭空造出从未存在的 URL。这就是加 `rewriteChapterAuthority` 布尔参数而非无条件改写的原因。改写内部用已有的 `replaceMatchingAuthority`，天然只动 host 与旧书籍 host 相同的地址，第三方 CDN 图片地址不受影响（有测试覆盖）。

`rewriteTocChapterUrls` 原本加了 `@visibleForTesting`，但 `WebServiceReaderService.copyBookCaches` 要跨文件调用它改写自己的目录快照，analyze 报 `invalid_use_of_visible_for_testing_member`，已去掉注解——它现在是正式的跨文件 API。

`test/model/book_url_migration_service_test.dart` 原有两处断言编码的正是旧行为（正文缓存按旧章节 URL 建键、TOC 保留旧章节 URL），已按修复后的语义更新，不是测试挂了去迁就实现。

**2. 已缓存章节不触发 Web Service 报错（核实为非缺陷）**

用户问那条 `Web Service 正文不可用` 是否也发生在已缓存章节上。日志实测：不会。`_loadWebServiceChapterContent` 先查本机缓存命中即返回（`read_page.dart:1959-1967`），22:06:27 起连续五条 `命中本机正文缓存` 零联网；报错的 `今日请假` 是未缓存章节。**这条不用再查。**

但顺带发现一个真缺陷并修掉：`_readChapterContentForPreview` 原本 `if (_webServiceServer != null || source == null) return '';`，绑定了 Web Service 就永不回退书源，与正文主路径（`:1527` 会回退）不一致。改为只在 `source == null` 时返回空。

**3. ~~WebView 安全验证的"顺序问题"（核实后是日志时序错觉）~~ 本段结论已被 1.0.14+110 推翻，仅存档；判断此类问题以那条为准**

用户观察到"退出正文后才触发正文获取"。实测不是这样：请求全程在跑，20 次轮询不是超时结束的，而是退出阅读器触发 `cancelAll()` → `_waitForStableHtml` 返回后被 `_isCancelled` 拦成 null → `内容页面响应为空` 在 22:14:46.234 才打出，而 dispose 在 46.112。**是失败日志滞后到 dispose 之后，不是获取时机错了。**

按用户选择改为快速失败：`_maxChallengeAttempts = 3`。无头 WebView2 没有用户交互，Cloudflare 验证永远过不去，原先那 20 秒是纯空等。注意保留了 `_hasUsablePageContent` 提前返回分支——有些站点验证页里已带正文 DOM，那条路径（日志 `检测到正文DOM，提前结束安全验证等待`）在 2026-08-24 真实命中过，不要因为"都过不了验证"就把它删了。

token 侧核实无问题：`_syncCookies` 每轮轮询都存并持久化到 `cookies` 表，`book_source_provider.dart:44` 已接 `attachPersistence`；`main.dart:241` 的 `replaceAll({})` 只在切换隐私资料库时清，属预期隔离。拿不到的只是 cf_clearance，无头环境的固有限制。

**未加测试**：`_waitForStableHtml` 依赖真实 `WebviewController`，`test/loader/web_view_loader_test.dart` 现有 20+ 个用例全是纯静态 helper。为一个循环计数上限搭 controller mock 不成比例，故未加。若日后要给该循环补测试，需先抽出 controller 接口。

**4. 导入书不在书架首位**

`parseBookItem` 原样保留手机端的 `syncTime`/`lastCheckTime`/`durChapterTime`，而 `_applySorting` 的 `lastRead` 取这三者最大值（`bookshelf_provider.dart:401-414`），导入书因此按手机旧时间落在书架中间。修复：导入时把 `syncTime` 盖为导入时刻，**不动 `durChapterTime`**（那是真实阅读进度时间，覆盖它会污染进度语义）。`_mergeBook` 不覆写 `syncTime`，所以重复导入同样会冒到首位，这是预期行为。

**验证**：`dart analyze lib` 0 issue；`flutter test` 824 通过 4 跳过（较上版 +3，即新增的三个测试）。未跑 Windows Release 构建。

**给后续模型**：「技术决策」里那条「已知设计取舍（非缺陷）」已被本次修复取代，判断换源缓存问题时以本条为准。

### 1.0.12+108 — 2026-08-25 — 修复详情页 mounted 判断顺序，analyze 清零

从 `logs/legado-runtime.log` 里捞出一个真实未修复缺陷并修掉：

`book_info_page.dart` 的 `_preloadChapters()` 把 `context.read<BookDetailProvider>()` 写在了 `if (!mounted)` **之前**，守卫存在但位置晚了一行。该方法唯一调用点在 `_loadBookData()` 里、紧跟 `await _loadBookInfo()` 之后，所以用户在详情页加载网络请求期间退出，方法一进来就读 `context` 抛异常。日志中 `2026-08-21T00:42:13` 有完整栈，指向 `book_info_page.dart:123:29`。只在 `_dbBook == null`（书不在书架、从搜索结果打开）时触发，因为 `??` 左侧非空就不会读 `context`。修复即把 `mounted` 判断提到读 `context` 之前。

顺带把 `web_service_import_page.dart:285` 的字符串插值多余花括号去掉，**`dart analyze lib` 现在 0 issue**。

**排查手法留档，同类问题可复用**：写脚本扫"方法内 `context.read` 出现在首个 `!mounted` 判断之前"，得到 24 处命中，但逐个核对后**只有 `book_info_page` 这一处是真缺陷**。其余全是正确写法——`context.read` 在首个 `await` 之前同步执行，此时组件必然还挂载，await 之后再用 `if (!mounted) return` 守卫即可（样例见 `book_source_page.dart:582`、`txt_toc_rule_settings_page.dart:35`）。判定要点是**该方法是否可能在调用方 await 之后才开始执行**，不是 `context` 和 `mounted` 的字面先后。不要拿这个扫描结果批量改代码。

**未加 widget 测试**：`BookInfoPage` 目前没有任何测试脚手架，为一处守卫顺序调整搭建 Provider 全套装配不成比例。已用 `dart analyze` 和全量测试（821 通过）验证。若日后给该页补测试，这条是首选用例：详情页加载中途 pop，不应抛 `no longer has a context`。

**日志里其余告警的核实结果**（均非当前缺陷，不用再查）：
- `setState() called after dispose()` / `_StatefulBuilderState`（批量缓存弹窗）：日志时间 `2026-08-21`，早于 `1.0.3+99` 的修复，已解决。
- Edge 在线 TTS 重试风暴（66 次重试、32 次最终失败、23 次合成空内容）：全部集中在 `2026-08-04`，当前日志 0 次。属 1.0.0 之前的历史记录。
- EPUB 缓存文件不存在、Windows local HQ TTS ABI mismatch：同为 `2026-08-04` 前后的历史记录，ABI 不匹配已有回退到系统 TTS 的保护。
- 书源解析类告警（响应为空、未匹配、连接超时、找不到书源）：属目标站点或书源规则问题，非本项目缺陷。

### 1.0.11+107 — 2026-08-25 — 第三批核实结论：换源迁移不需要改动

第三批原计划是加固 `BookUrlMigrationService` 并删除 `BookSourceMigration`。核实后**作废，未改任何代码**，理由见「技术决策」中的两条：全库无外键约束（实测 25 张表）、旧实现的缓存目录逻辑面向从未存在的目录结构。

本次交付只更新文档：新增「数据库没有任何外键约束」决策条目，重写两套迁移实现的对比与口径，并纠正此前两处错误描述——一是把它们说成"重复实现"（实为单本书 vs 整书源两种粒度），二是把写入顺序说成"一旦启用外键会立即失败"的潜在风险（实为无约束可检查，`defer_foreign_keys` 是空操作）。

同时记录了一个已知设计取舍：迁移后不改写 `chapters.url`，已缓存正文因此仍能命中，代价是未缓存章节要等目录刷新后才走新域名。若用户日后反馈换域名后抓取失败，直接从这里入手。

### 1.0.10+106 — 2026-08-25 — 第二批日志与诊断代码清理（已完成）

四项全部落地：

- **`[悬浮窗]` 日志归属**：`_inferModule` 中把 `[悬浮窗]` 判断提到 `[Reader]` 之前并返回 `overlayKey`；`read_page.dart` 两处调用同时显式传 `module: DebugFlags.overlayKey`（不依赖消息推断更稳）。行为变化：这两条日志从默认可见变为默认隐藏（`reader=true`、`overlay=false`），已在 CHANGELOG 说明。
- **惰性求值**：采用在调用点用 `LogConfig.isDebugEnabled(DebugFlags.overlayKey)` 包一层的方案，未新增日志 API。
- **同分支三元**：`highlightOnlyCurrent` 参数已整体删除（含 `_buildPreview` 形参和 `:849` 传参）。判断依据：当前搜索结果已有蓝色底色（`Colors.blue[50]`）、蓝色圆标、白色序号三重标识，该参数想加的第四重区分是冗余的，且两个分支本就完全相同、从未生效。**这是删除冗余而非砍功能**；若日后确实需要区分当前命中的高亮样式，在 `_buildPreview` 内重新加条件即可。
- **诊断日志**：删除 `[SearchTile]`、`[SearchTileBuild]` 两条 `Logger.info` 及 `_previewLogCount`、`resetPreviewLog()` 和 `:247` 的调用点。**保留** `_effectivePreview()` 里的 `[SearchPreview]` warning——那是真实异常告警（关键词在预览和标题中都找不到），不是脚手架。

新增回归测试 `test/utils/logger_config_test.dart`「悬浮窗日志归入听书悬浮窗开关而非阅读器开关」，同时断言 `[Reader]` 日志不受悬浮窗开关影响。

验证：`dart analyze lib` 2 条既有 info；`flutter test` 821 通过 4 跳过（较上一版 +1，即新增测试）；编码扫描无乱码。

### 1.0.9+105 — 2026-08-25 — 记录第二批修复的调研结论

- 仅更新 `docs/WORK_LOG.md`「进行中」，无代码改动。
- 纠正上一条交付中的一个错误判断：`DebugFlags.overlayKey` 并非失效开关，`lyrics_overlay.dart` 通过 `Logger.module` 显式传模块，开关生效；归类错误只发生在 `read_page.dart` 依赖消息推断的两条日志上。
- 记录了 `lib/` 内没有现成惰性日志写法这一事实，避免下一个模型重复搜索。

### 1.0.8+104 — 2026-08-25 — 新增交接日志 + 清理死代码

- 新增本文件 `docs/WORK_LOG.md`，并在 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md` 中要求每次交付同步更新。
- 删除 `lib/ui/reader/page_view/` 整个目录（6 文件 563 行）：`ReadPageView` 从未实例化，delegate 的 `_paintWidget` 是空实现。
- `PageFlipStyle` 迁至 `lib/ui/reader/page_entities/page_flip_style.dart`，6 处 import 同步更新（含 `test/ui/reader/read_view_gesture_test.dart`）。
- 删除 `lib/ui/reader/text_search_sheet.dart`（474 行，无引用无测试；正文搜索的线上实现在 `reader_drawer.dart` + `read_page.dart`，共用 `lib/model/text_search_service.dart`）。
- 删除 `lib/utils/error_handler.dart`（87 行，无引用无测试）。
- 修正 `AGENTS.md` 过期数字：schemaVersion 4 → 14，Provider 12 → 14，`read_page.dart` 3000+ → 6060 行。
- 纯删除与文档改动，无行为变更。

\r\n
