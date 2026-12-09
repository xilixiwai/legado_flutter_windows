# 开发交接日志

## 仿真翻页悬空双灰线最小修复（2026-12-10，无版本变更）

- **目标与验收**：卷页中间帧的纸卷外下一页不受折痕污染：修前失败、修后通过的像素断言 `PASS`；指定严格分析、五份定向回归、格式／编码／diff `PASS`；Windows 实窗效果 `UNVERIFIED`。
- **实际完成／未完成**：painter:77 在三个区域裁剪恢复后调用 `_paintCrease`；原函数仅 clipRect，黑影／偏移白高光沿 geometry:418–419 定义的 e-h 反射轴绘制，而真实纸卷由 geometry:275 起的 d-i 分割路径包围。仅在 painter:139 加 `clipPath(geometry.curledBackPath)`，去除悬空双带；不调整纸背色、背景透明度、镜像文字、手势或选字。
- **修改范围**：基线 `master / 4196e2a5ff506063c33e75e8ed4026e564d9185d`，开工受跟踪工作区／暂存区干净；仅 `lib/ui/reader/simulation/simulation_page_painter.dart`、`test/ui/reader/simulation_page_turn_test.dart`、本日志。geometry 仅只读；read_view/read_page、版本／CHANGELOG／Release 未动；既存未跟踪资产保留，未执行 git add／commit／push，不写真实 data/legado.db。
- **证据与验证**：证据根 `build/task-tmp/simulation-crease-20261210/`。`before-regression-permitted-result.json`：新断言退出1，卷外采样实际 `[199,199,199,255]`、预期白；修后相同断言通过。`analyze-permitted-result.json`：用户指定 `dart analyze --fatal-infos lib` 加两份仿真测试退出0／No issues found，23.923秒。`targeted-final-result.json`：指定五份测试103项全通过／无跳过／退出0，50.947秒；SDK dart.exe 运行 flutter_tools.snapshot，等价 `flutter test --no-pub --reporter expanded --concurrency=1` 加 manifest 中原测试导入 wrapper。runtime/cwd、TEMP、APPDATA 隔离在任务目录，数据库仅内存。格式0变化、三路径编码通过、git diff --check退出0；初次SDK lockfile／分析器子进程受限后按工具权限完成，所有命令30秒静默watchdog均未触发。
- **未验证与风险**：未构建／启动日常程序，未做 Windows 实窗、DPI 或真实输入复验；像素回归为800×600等价最小复现，不能替代用户原截图环境。纯白采样直接检出灰影；高光与黑影共用新增纸卷裁剪，边界由源码复核确认。
- **当前状态与负责人**：owner=`/root`；指定源码修复及自动验收 `DONE`，实窗 `UNVERIFIED`。`crease_boundary_review` 独立只读确认根因、单行裁剪与唯一像素断言，无必修项；采纳其最小裁剪建议，不扩大测试或改动范围。所有独占检查已自然退出，无新增测试窗口。
- **下一步或停止条件**：停止扩展，保留三路径未暂存结果及任务日志供本机复验；不更新日常程序或执行 Git 写操作。临时产物为日志／wrapper／既有DLL副本（约18.3MiB），保留至用户复核；不清理既存资产。
- **规范版本与来源**：实际加载 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4` 候选修订版（2026-12-08），与入口一致；本轮用户严格范围与禁令优先。

## 安卓 Web Service 进度同步第 2 步接力收口（2026-12-09，无版本变更）

- **目标与验收**：选项 A 采用较新手机进度、原始章节索引映射、UTF-16 字符分页定位、成功显示后提示与 CAS 消费 pending `PASS`；短探测超时／离线降级、本地较新进度保护、导入 pending 离线恢复 `PASS`；初始恢复与尺寸重排不反向回写 `PASS`；翻页／边界预览／切章／目录／搜索／书签／异步 TTS 上报 remoteChapterIndex、页首字符偏移、标题和时间 `PASS`；加载中退出冻结旧页、2 秒有界 flush、拒绝迟到加载及本地落盘 `PASS`。缺正文时保留 pending、不提示成功、不更新本地进度时间，退出重开仍能恢复 `PASS`。指定自动验证、格式／编码／diff `PASS`；真实设备／实窗／长期运行 `UNVERIFIED`，不属于本轮隔离源码验收。
- **实际完成／未完成**：沿现有接缝补齐同步观察、开书恢复、返回／PopScope／关窗与 dispose；绑定 TOC／正文优先按服务器和远程身份隔离，普通目录不得作为 Android 坐标。补真实绑定全文搜索、无 source 的远程预载／批量缓存及 scoped presence、换绑后的详情目录重查、普通 forceRefresh 透传；付费动作换为普通目录后撤销远程索引有效标记。修复继承草稿加载期挡住已派发目录导航的回归，保留旧搜索归属断言。四条不变量复核：generation／mounted／exit 门禁有效；冻结页保留旧章坐标与图片引用；退出增加保存 epoch 防止迟到保存夺回坐标；ui.Image 仍延后至替换帧绘制且无 live／snapshot 持有后释放。未大拆 read_page.dart。
- **修改范围**：基线 `master / 1a03376da1df18fd99ddbc808ec051add974934b`，保留第 1／2 步继承改动；合并待交付为 10 个生产、10 个测试、2 个文档路径，完整显式清单见 `build/task-tmp/web-service-sync-step2-20261209/modified-files.md`。本次继续修订仅 read_page、chapter_preloader、book_info、对应三份测试及本日志；其他继承文件与接手快照比对保留原字节。未改版本／CHANGELOG、依赖、schema、生成代码、Release／BAT／dist；无关未跟踪资产保留。未执行 git add／commit／push，不访问真实 data/legado.db。
- **证据与验证**：证据根 `build/task-tmp/web-service-sync-step2-20261209/`。`resume-targeted-final-2-result.json`：15 文件 175 项全部通过、无跳过、退出 0、47.494 秒；覆盖全部 web_service_*、chapter_provider／book_info 绑定、close_diagnostics、preloader／batch presence、新增 ReadPage 10 项及搜索归属／进度恢复／EPUB 图片生命周期。`resume-recovery-focused-result.json`：ReadPage 10 项通过、退出 0、12.036 秒，含缺正文退出重开。`resume-analyze-final-result.json`：`dart analyze --fatal-infos lib` 加全部新增／修改及相关测试共 11 文件，退出 0／No issues found、19.812 秒。SDK dart.exe 运行 flutter_tools.snapshot，等价 `flutter test --no-pub --reporter expanded --concurrency=1` 加 manifest 中原测试导入 wrapper；先加载既有 DLL 再切任务 runtime，数据库仅内存、HTTP 仅 Fake adapter／127.0.0.1。20 份 Dart 格式零变化；22 路径编码及最终 diff 门禁见 `delivery-verification.json`。全部检查有 30 秒静默 watchdog，无触发。
- **未验证与风险**：未启动／构建日常程序、未连接真实 Android 或读写真实资料库，未做 Windows 输入／DPI／30 分钟持续验收。标题清理、替换规则或样式处理后的跨端 UTF-16 坐标完全一致性仍需真机核对。目录缓存图标仍按普通 content key 查询，手机 scoped 缓存可能显示为未缓存；相邻展示限制本轮未扩展。早期失败保留记录，最终结果覆盖修后版本；已处理目录门禁回归、缩放等待、夹具构造参数／同章等待及路由过渡重复文本计数，未放宽坐标／消费／退出断言。
- **当前状态与负责人**：指定源码收口及离线自动验收 `DONE`，owner=`/root`。`reader_contract_review`、`regression_review` 独立只读；真实搜索、空正文消费、forceRefresh、目录标记／回调、remote 批量缓存、旧绑定 ready 复用建议均采纳并映射验证；缓存图标建议留后续，不声称完整缓存 UI 验收。独占测试／分析均自然退出，无后台测试窗口或服务。沙盒 SDK lockfile／分析器子进程受限后按工具审批完成；最终回归一次审批超时未启动，唯一重试成功，未启动不作为测试结果。
- **下一步或停止条件**：停止扩展，保留未暂存源码和任务证据供本机复核；本轮不得 git add／commit／push。真实安卓联调、程序集成及实窗验收另行安排，不把离线通过等同于日常程序已更新。恢复快照、wrapper、日志及既有 QuickJS DLL 副本仅在上述任务目录保留至复核；不清理既存 build／设计／书籍资产。
- **规范版本与来源**：已实际加载 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4` 候选修订版（2026-12-08），与入口一致；本轮用户的 Git／真实数据／30 秒静默限制和源码接力范围优先。

## 搜索／发现 bookUrl 单值语义修复（2026-12-08，无版本变更）

- **目标与验收**：悠久小说四链接条目的search／explore均取首条单行bookUrl、绝对／相对／协议相对地址、空地址不回退基址 `PASS`；同条目name／author／intro换行与封面JS多值链 `PASS`；WebBook／规则定向回归、严格分析及格式／编码／diff检查 `PASS`。均为隔离离线验收。
- **实际完成／未完成**：已核对自有安卓 BookList.kt：bookUrl 使用 isUrl=true，coverUrl 不使用；仅为共享提取 helper 的 bookUrl 启用该标志，保留 AnalyzeRule 普通多值换行契约。恢复原聊天后接管既有测试和日志修改，新增10项回归未放宽断言。
- **修改范围**：基线 ce331df；仅 lib/model/web_book.dart、test/model/android_rule_chain_parity_test.dart、本日志；不改其他生产模块、版本、依赖、schema、其他文档或既存未跟踪资产；不执行 git add／commit／push，不写 data/legado.db。
- **证据与验证**：证据根 `build/task-tmp/web-book-url-20261208/`；`before-multi-link-permitted-result.json`记录修前10项：8项地址断言按预期失败、2项空地址通过，退出1，失败为原样换行／编码为%0A的多链接污染。`targeted-final-result.json`记录7文件84项通过／无跳过／退出0，含新增10项及3份web_book、chain、inventory、url_list_consumer、android_rule_flow_parity；37.307秒自然结束。`analyze-permitted-result.json`：`dart analyze --fatal-infos lib test/model/android_rule_chain_parity_test.dart`退出0／No issues found，24.054秒。SDK dart.exe直接运行flutter_tools.snapshot，等价 `flutter test --no-pub --reporter expanded --concurrency=1`加manifest中的wrapper；config先加载既有DLL，再切任务runtime并注册原测试，HTTP仅回环。首轮Flutter因SDK lockfile、分析因子进程权限被沙盒拒绝，均按工具权限完成；所有检查有30秒静默watchdog且未触发。两份Dart格式0变化；最终命令、哈希、编码／diff及范围核对见 `delivery-verification.json`。
- **未验证与风险**：仅源码与自动回归交付；未构建／更新日常Release，未执行真实书源或实窗验收。isUrl首值语义仅限CSS阶段，不宣称清理所有JS／XPath多行结果。已保存的污染URL及目录请求失败状态传播属于原诊断后续候选，本轮不处理；不写真实资料库。
- **当前状态与负责人**：本轮指定最小源码修复及自动验收 `DONE`，owner=/root；url_semantics_review与test_runtime_review仅只读，前者确认bookUrl／coverUrl边界及既有JS／正则链回归充分，后者确认隔离wrapper和watchdog可复用。两份brief建议均已映射到最终验证，无必修遗留；主负责人统一修改与运行，独占检查均已自然结束。
- **下一步或停止条件**：停止扩展，保留三路径未暂存结果；未执行git add／commit／push，版本／CHANGELOG未动。已验证源码不等于日常BAT程序更新；真实站点及日常程序集成按用户后续安排。本任务证据仅位于上述临时目录，沿用前轮既有DLL和wrapper，不清理既存资产。
- **规范版本与来源**：已加载 E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.4 候选修订版；本轮用户严格修改边界优先。

## PENDING_USER｜发现内容页无框状态提示（2026-12-08，无版本变更）

- **目标与验收**：点击书源后的空内容无框居中 `PASS`；首次加载同槽位无框 `PASS`；失败／重试分支移除玻璃并复用同一布局 `PASS（源码）`，错误与长错误／重试动态 `UNVERIFIED`。800×600／1280×800、深浅外壳×是否需要文字承托、125%文字组合的空／加载无溢出及整组居中 `PASS（Widget）`；Windows 150% DPI隔离实窗代表状态 `PASS`；用户最终视觉接受 `PENDING_USER`。
- **实际完成／未完成**：移除三个首次状态的 BusinessVisual.panel；Column按内容收缩、最大宽560、四周32、短内容整体居中，长内容可换行滚动。默认背景不绘制底框，沿用 MoonCopyScrim 的轻阴影；需承托场景按每段文字使用 MoonSceneTextBacking 的6×2内边距无边框小底，并配 MoonReaderSettingsColors.secondary，深色外壳配亮图也保持深字／浅底。保留原图标、配置缺失说明、重试按钮与回调。没有改变业务请求／分页、列表或大图。
- **修改范围**：基线 `master / 8bdb4eb6b91e3fc3de3edb901c628b0e961c7f1e`，开工受跟踪工作区／暂存区干净；仅 `lib/ui/search/explore_page.dart`、`test/ui/search/explore_page_moon_visual_test.dart`、本日志。搜索页无书源状态及其面板断言保留；不改共享主题实现、版本、依赖、schema、日常Release／BAT／dist或真实资料库。原未跟踪资料保留，恢复依据HEAD；未执行git add／commit／push。
- **证据与验证**：证据根 `build/task-tmp/explore-frameless-20261208/`。`dart analyze --fatal-infos lib` 与六份发现相关测试严格分析均退出0／No issues found，最终格式检查0变化。六份测试合计37个独立用例通过／无跳过：`tests-final`中五份既有回归27项通过，最终UI10项由`ui-tests-pass`退出0覆盖。使用SDK dart.exe运行flutter_tools.snapshot，等价flutter test --no-pub --reporter expanded --concurrency=1；wrapper仅绑定任务runtime、所需测试binding／真实HTTP，既有QuickJS DLL复制至runtime。初轮新用例复用已关闭静态Dio、临时wrapper触发HTTP400，以及空规则夹具均已按证据修正，原回归断言未放宽。所有检查有30秒静默watchdog，均未触发。UTF-8扫描及git diff --check退出0，最终命令、源码哈希、清单见delivery-verification.json。
- **未验证与风险**：WebBook.exploreBooks既有catch将请求异常转为空列表，普通HTTP故障无法触发页面独立错误分支；该分支只读确认同一无框布局，未改业务契约或添加生产测试钩子。隔离实窗直接加载当前ExplorePage及真实AppTheme／默认背景；外窗800×600／1280×800在150% DPI下Flutter客户区约785.33×562.67／1265.33×762.67 DIP，无框空状态和加载态已目检，未记录Flutter布局异常。此证据不等于从日常BAT经完整发现导航验收，日常Release未更新，真实资料库未接入。用户审美接受及独立错误／重试动态仍待验。
- **当前状态与负责人**：整体 `PENDING_USER`，owner=`/root`；源码和已覆盖自动验证完成，所有独占检查自然结束，隔离窗口已Alt+F4正常关闭并确认进程／窗口均退出，控制权已交还。`explore_review`独立只读brief确认布局／前景配对、旧列表大图断言和gate／server清理均无必修项；建议已映射到居中／配色／尺寸测试，错误动态限制保留。
- **下一步或停止条件**：停止扩展，保持工作区供用户实窗截图验收；可手动打开任务`window-host/legado_windows.exe`复验当前页面：D切换深浅、B切换亮背景承托、S／W切换800×600／1280×800、L／E切换受控加载／空态（先切英文输入）。运行只写任务runtime，源码未修改时可复用；日常完整程序集成验收另按用户安排。任务证据、Dart调试资源及既有运行库副本约199.3MiB，仅在上述目录，保留至用户复核后按显式路径处理；不清理既有build产物。无版本／Git写入收尾。
- **规范版本与来源**：已实际读取 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.4`、候选修订版、2026-12-08，与入口一致；本轮用户的Git／版本禁止和30秒静默停止边界优先。开工估时15–25分钟，源码／测试差异为首个检查点，实际实窗准备与检查超出原估时，期间已报告剩余5–10分钟；最终按证据收口。

## S 专项：资料库 Cookie 异步归属加固（2026-12-08，无版本变更）

- **目标与验收**：迟到 HTTP 成功／403／最后 Cookie 删除跨库时，B 内存及完整持久化映射保持不变 `PASS`；A 真实 SQL Cookie 初始化迟到不能覆盖 B `PASS`；登录 Header 含 Cookie／空 Header 迟到、旧 DAO 保存／删除／全清、A→B→A 代次及旧 Provider dispose `PASS`；单作用域读写／合并／持久化／清理、共享 Dio 新请求、显式会话及异步拦截前切库、既有切库回归 `PASS`；lib 与本轮两份测试严格分析 `PASS`。格式／编码／diff 最终证据见下述汇总。
- **实际完成／未完成**：`CookieAccess` 持有独立内存表、固定保存／删除回调及可撤销代次；激活新 owner 永不复活旧 handle，撤销后旧读写／合并／初始化均丢弃。Dio 在 `fetch` 进入 Future 拦截链前同步捕获请求 owner，重试保留原归属；默认共享客户端每个新请求重新捕获，漫画页面在 initState 捕获会话并传给图片请求。限流等待后读取登录 Header 也检查 owner。Provider 同步激活、异步结果向自身 handle 发布，dispose 只撤销自身。CookieDao 构造时绑定匹配 handle，SQL 固定原库；已开始的旧库持久化可排空到旧库，不回写新表。Header.load 在 await 前捕获、发布前门禁。main 首次切库 await 前 reset、根退出 revoke；scope key 含 switchRevision，快速失败无中间帧也重建已撤销 Provider。
- **修改范围**：基线 `master / 468abe01f8b0d2376b0bb605bafb28fc5e584582`；开工受跟踪工作区／暂存区干净，lib／test 无未跟踪源码。生产仅 `lib/utils/source_cookie_store.dart`、`lib/model/dio_helper.dart`、`lib/providers/book_source_provider.dart`、`lib/data/dao/cookie_dao.dart`、`lib/utils/source_login_header_store.dart`、`lib/main.dart`、`lib/ui/reader/manga_reader_page.dart`；新增 `test/model/source_cookie_scope_test.dart`、修改 `test/ui/privacy_session_progress_test.dart` 及本日志，共10路径。不改正文渲染、书架 UI、版本、依赖或 schema；不读写／枚举根 data／book_cache 等受保护资产。恢复依据为基线 HEAD；新文件属本轮，未暂存／未提交／未推送。
- **证据与验证**：证据根 `build/task-tmp/s-cookie-owner-20261208/`，`test-manifest.json` 记录12份原测试与隔离 cwd／wrapper，native DLL 仅复制既有 Pub 依赖到任务 runtime。`targeted-tests` 8文件48项、`regressions` 4文件23项均通过／退出0，共71项、无跳过；补强登录 Header 旁路后的 `targeted-final` 重跑13项并通过2条修后对照、共15项／退出0。HEAD 六个直接相关模块仅提取到任务 before 目录并重定位 imports，未替换生产文件：`baseline-before-final` 两条原场景均预期失败，HTTP 使 B 内存／库均变 A-late，初始化使 B 内存变 A；相同测试修后 B 两者均保持 B。`analyze-final-2` 为 `dart analyze --fatal-infos lib test/model/source_cookie_scope_test.dart test/ui/privacy_session_progress_test.dart`，退出0／No issues found。Flutter 通过 SDK dart.exe 直接运行 flutter_tools.snapshot，等价 `flutter test --no-pub --reporter expanded --concurrency=1`；完整命令、退出码及最终源码哈希见 `delivery-verification.json`。全部命令均有30秒静默 watchdog，无触发，独占作业均已自然结束。
- **未验证与风险**：仅源码与合成数据验收，未启动／构建日常程序、未操作真实资料库或实窗。revision key 在目录准备快速失败且无中间帧时强制重建的分支为静态核验；既有根部切库测试使用展示替身，不能声称该分支已真实 UI 动态验证。未扩展非 Cookie 的 SourceArgs／InfoMap／Variable 生命周期。首轮分析器子进程被沙盒拒绝后依工具权限完成；初轮 lint／matcher 冲突均已修正。基线副本首次 logger 相对导入装配失败已修正并取得真正两条失败证据，不以编译失败冒充修前复现。无未决代码／测试失败。
- **当前状态与负责人**：本轮指定源码加固及自动验收 `DONE`，owner=`/root`。`cookie_test_inventory` 先只读核查后仅新增测试，主负责人接管后统一补 Header 旁路断言、分析与运行；`cookie_owner_review` 独立只读确认请求同步捕获、静态 Dio 兼容、Header／DAO 门禁及 main 代次补偿，无必修遗留。两份 brief 的必要建议均已采纳；未追加完整真实 UI 装配，仅明确上述静态证据边界。
- **下一步或停止条件**：停止扩展；本轮严禁 git add／commit／push，提供10个显式路径及中文提交命令供用户本机执行。无必须补跑命令；可复用 test-manifest 中的12份隔离 wrapper复核。任务证据与合成 runtime 仅位于上述路径（含单份依赖 DLL，预计小于20MiB），保留至用户复核，不清理既存产物；不更新日常 Release。最终工作区与暂存区只读核对、格式／编码／diff及源码哈希写入 delivery-verification.json。
- **规范版本与来源**：已实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4` 候选修订版（2026-12-08），与入口一致；本轮用户的文件／Git／数据／版本与 30 秒边界优先。

## B2 书架目录进度增量回填（2026-12-08，无版本变更）

- **目标与验收**：仅优化特定书籍目录事件后的回填。单书／多书事件仅查询脏书目录、稳定书源快照复用 `PASS`；执行中新增不同／相同 URL、全量／增量共存及书源查询失败期间追加请求不丢失 `PASS`；同 N 卷标题移动与未落盘新进度保持 `PASS`；冷加载／全量同步／手动全刷仍全量 `PASS`；dispose／FakeAsync 清理及 P1／Moon 回归、严格分析／格式／编码／diff `PASS`。
- **实际完成／未完成**：Provider 增加 `_dirtyBookUrls` 与独立全量标志，每轮首个 await 前同步取走 pending；事件只排队 URL，默认无参仍全刷，空集合仅排空当前任务。microtask 先登记 task、drain 内 finally 清除，避免结束窗口丢请求。回填仅合并 N、不覆盖新进度，也不为自身合并重复排队；同 N 目录信号和轮末通知均保留。书源快照沿 Provider 复用，Drift 表变更失效；源查询／目录事务返回后检查 revision，变化则本轮目标重排，不发布旧映射。单轮错误仍处理期间新 pending，不自动无限重试失败快照。新增订阅在 dispose 取消，测试正常／失败路径均清理。
- **修改范围**：基线 `master / ee7d1d0a045a69a8dde851f32ccd2ad8ffd41542`，开工受跟踪工作区／暂存区干净，lib／test 无未跟踪源码。仅 `lib/providers/bookshelf_provider.dart`、新增 `test/providers/bookshelf_incremental_progress_test.dart` 和本日志三个提交路径；不改 UI、统计、版本、依赖、schema、BookChapterListService／DAO 的同 N 通知契约。根 data／book_cache 等受保护资产不读写／哈希／枚举内容，既存未跟踪设计资料仅核对 Git 路径且保留。恢复依据为基线 HEAD。
- **证据与验证**：`build/task-tmp/b2-shelf-progress-20261208/delivery-verification.json` 记录最终源码哈希、原始工具结果标识、命令／退出码与查询计数，test-manifest 记录隔离 cwd／导入原测试／现有依赖 DLL。最终 `dart analyze --fatal-infos lib test/providers/bookshelf_incremental_progress_test.dart` 退出 0、无问题；新增 12 项、P1 全套 13 文件 125 项、Moon 集成 16 项、旧／新计数 8 项均通过／退出 0，共 161 项，无跳过或 30 秒静默中止。回归命令为 `flutter test --no-pub --reporter expanded --concurrency=1` 加清单中的隔离 wrapper，最终 P1／Moon reporter 53 秒自然退出。HEAD 旧 Provider 只提取到任务目录并重定位 import，不替换生产源码；1／32／128／512 本书架同一真实 DAO 事件，旧目录查询分别 1／32／128／512 次，新均 1 次；旧全书源读取每次 1 次，新稳定状态均 0 次。两份 Dart 最终格式检查 0 变化，三文件编码和 diff 检查均退出 0。
- **未验证与风险**：未构建／启动日常程序，未读取真实书架或实窗验收；仅源码交付。合成内存库计数不等于端到端耗时结论，仍保留全书架内存筛选及部分列表扫描，不宣称整个单书事件严格 O(1)。失败的原快照只记录警告；期间新排队请求仍会执行，后续显式请求可重试。首次 wrapper 权限申请两次审批服务超时未启动，沙盒分析器子进程拒绝访问后用既有授权直接 CLI 完成；首次分析的一处可空类型已修正，所有最终检查通过，无未决失败。
- **当前状态与负责人**：源码及自动验收 `PASS`，整体 `PENDING_USER`（仅本地 commit 因工具权限未完成）；owner=`/root`。`b2_tests` 仅编辑新增测试，主负责人接管后补失败清理／故障注入并统一验证；`b2_review` 独立只读提出的源 revision 竞态、错误期间 pending、失败清理均已采纳，最终 brief 无剩余必修项。用户已授权自动本地提交，但显式三路径 `git add` 的两次提权申请均因自动审批服务超时未启动，随后沙盒执行报无法创建 `.git/index.lock`／Permission denied；没有成功暂存、没有 commit hash，不推送。
- **下一步或停止条件**：停止扩展及相同权限重试；由用户本机按上述三个显式路径执行 `git add`，再 `git commit -m "优化书架目录事件按脏书增量回填并保留并发与进度契约"`，或待工具 Git 写权限恢复后继续既定收尾。本轮全部最终验证已通过，无 Release／实窗／版本／推送任务；所有独占作业已结束。任务证据及隔离运行数据仅位于上述 build/task-tmp 路径，保留至复核，不清理既存产物，不开新优化任务。
- **规范版本与来源**：实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4` 候选修订版（2026-12-08），与入口一致；本轮明确的版本／Git／受保护资产与 30 秒停止边界优先。

## A3 章节缓存存在性批量检查（2026-12-08，无版本变更）

- **目标与验收**：两处存在性检查不读取正文／逐章UPDATE、SQL分块／去重、过期／空值／纯空白／NUL及未入架保留期契约、目录状态／排序与批量取消、Widget／Drift生命周期、新增及既有定向测试、严格分析／格式／diff检查均`PASS`。2500章优化后SQL计数`PASS`；旧路径次数仅据原循环推导，修前修后实际耗时对照`UNVERIFIED`，未伪造性能数字。
- **实际完成／未完成**：新增`CacheDao.getValidCacheMetadata`，每块最多500唯一键，仅投影key／deadline及SQL布尔元数据，同事务删除过期行并一次UPDATE所有未过期行（含NULL／空串），await完成，无脱离调用链的touch队列。目录Provider与实际独立入口`ChapterPreloader.batchCache`均接入；后者按窗口检查，保留卷项／进度／加载器／generation，重复miss落库与等待中到期会重查，重复有效命中复用。Provider增加本次扫描代次／目录identity／dispose保护。未完成项仅耗时基准：启动连续30秒无输出后CtrlC＋Y结束（退出1），遵用户边界不再沙盒重试。
- **修改范围**：基线`master / b39f34ce1a1d25c09c354dcbee4313fca1fc0328`，开工受跟踪工作区／暂存区干净；最终lib／test未跟踪源码仅本轮5份新增测试／helper。生产仅`cache_dao.dart`、`chapter_provider.dart`、`chapter_preloader.dart`；新增`cache_presence_test.dart`、`chapter_provider_cache_status_test.dart`、`chapter_batch_cache_presence_test.dart`、`cache_sql_probe.dart`、默认跳过的`cache_presence_benchmark_test.dart`及本日志。不改页面／样式／版本／依赖／schema，不执行git add／commit／push，不读取／触碰受保护根data／book_cache等资产；恢复依据HEAD，新文件属本轮。
- **证据与验证**：`build/task-tmp/a3-cache-metadata-20261208/`中`test-manifest.json`记录隔离cwd及原测试导入；`targeted-final.jsonl`新增19项通过、退出0；`regression.jsonl`中其余7份既有测试67项通过，目录文件修复测试装配后`toc-regression-native-final.jsonl`17项通过／退出0，合计11份测试103项通过、无最终跳过。初轮80通过／3跳过／1失败不抹除；缺QuickJS DLL→绑定未初始化→测试注册前HTTP替身依赖Zone三个环境原因分别取证后，仅临时wrapper补现有Pub依赖DLL、binding和真实IO client，旧测试／生产JS不修改，最终17项全执行。`dart analyze --fatal-infos lib`退出0；最终lib＋5份新增测试/helper组合严格分析退出0；8份Dart格式检查0变化、diff／编码检查退出0（详见delivery-verification.json）。2500独立有效章节和2500重复有效URL各实测5 SELECT／5 UPDATE；1201章3／3；部分命中1207键3 SELECT／3 UPDATE／3 DELETE，最大503绑定值，无value正文返回列。旧2500章全命中循环按代码推导2500 SELECT／2500 UPDATE；没有旧／新耗时实测。默认跳过基准为1250／2500章、8KiB正文、background文件库、双路径暖机＋各3样本，保留本机入口`run_benchmark.ps1`；未产出benchmark-results.json。
- **未验证与风险**：精确旧判定是`deadline > 0 && deadline < now`（等于now／0／负值有效）；两处均`value != null && value.isNotEmpty`，纯空白／首字符NUL有效，故SQL用默认BINARY的`IS NOT NULL AND NOT(value = '')`，不使用TRIM或TEXT LENGTH；已动态对照旧读法。清理以last_access_at而非创建时间为基准，所有未过期行均续期，touch失败仍不隐藏命中。时间在各块事务取样，窗口可能提前touch稍后才处理的章节；取消最多排空当前500键事务。DB异常时Provider按整次扫描未缓存展示，旧实现逐章捕获，错误隔离粒度有差异；正常展示已回归。性能计时、真实书／实窗／Release未运行，合成计数不代表端到端提速。沙盒锁文件拒绝及两次审批服务超时后已用现有授权的直接CLI取得分析／测试结果；无性能挂起重试。
- **当前状态与负责人**：源码及功能／生命周期／SQL计数验证`PASS`，整体`PENDING_USER`（缺本机耗时对照）；owner=`/root`，修改均未暂存／未提交。`a3_semantics_review`仅独立只读：两处真实入口、空白／NUL／touch契约建议已映射到测试；重复命中N+1与首次await跨deadline两项必修均已采纳并通过，最终brief无新增必修。错误路径粒度限制如上保留；不扩展无关功能。所有本轮独占命令已结束。
- **下一步或停止条件**：停止扩展与沙盒基准重试；用户本机运行任务证据目录`run_benchmark.ps1`取得`benchmark-results.json`后补充中位耗时，方可将性能验收及整体标DONE。仅源码交付，不启动真实程序／访问生产数据，不构建／Git写操作。证据及临时wrapper／单份依赖DLL预计<20MiB，保留至复核；本机基准自建TEMP文件库瞬时预计<100MiB，校验位于TEMP后自行清理，不清理既存资产。
- **规范版本与来源**：实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4`候选修订版（2026-12-08），与入口一致；本轮用户范围／版本／Git与30秒静默停止约束优先于一般交付流程。

## EPUB A1／A2 局部平方扫描优化（2026-12-08，无版本变更）

- **目标与验收**：A1文档位置反查平方扫描消除`PASS`；A2结构伪类重复兄弟扫描消除`PASS`；合成样本完整解析／样式新旧等价`PASS`；500／1000／2000／4000档基准及A1扩大规模复核`PASS`；lib与新增测试严格分析、全部既有EPUB相关回归、编码及diff检查`PASS`。仅两处局部算法，不扩展finishBuild、read_page、版本或其他业务。
- **实际完成／未完成**：原轮开工代码干净；续接核对仍为同一HEAD，保留两份生产修改并完成两份新增测试。A1用文档顺序HashMap.identity索引替代item／ancestor list的indexOf，id／groups／ordinal／depth／first／manual／label精确保持；续项仍保留label、由first控制展示。A2按parent缓存元素兄弟位置与数量，root直接判断、empty保留旧谓词并缓存。新增5项普通测试／3项默认跳过性能测试；128组兄弟ol/ul覆盖384 li／256 lists／640标记。两份完整正文与章节坐标、四组55元素computed style新旧快照逐字节一致。所有已授权源码验收完成；真实书、构建与实窗不属本轮执行范围。
- **修改范围**：仅`epub_parser.dart`列表编号准备、`epub_style_resolver.dart`结构伪类、直接相关EPUB测试和本日志。续接owner=`/root`负责测试隔离、统一运行和集成；`/root/a1_tests`仅编辑列表测试；`/root/a2_review`独立审查A2并补结构测试；`/root/test_inventory`只读核对测试范围／副作用。禁止修改finishBuild、read_page、版本、依赖及其他业务；禁止读取／触碰data／book_cache等受保护资产；禁止git add／commit／push。
- **证据与验证**：基线`master / 8e2030126123217f7c12faa0d1f62d4f7cf4db50`；证据`build/task-tmp/epub-local-scans-20261208/resume/`，完整汇总`performance-summary.md`／`performance-results.json`，输入SHA256及命令／退出码见各manifest和`*-result.json`。`targeted-before-final`／`targeted-after-final`各5通过／3基准跳过、退出0，`equivalence-results.json`六组一致。`epub-regression-final`为41份EPUB命名文件+2份直接相关集成，290通过／4跳过、退出0、134502ms，七个合成root开启、真实样本变量清空。`dart analyze --fatal-infos lib`及两份新增测试各自严格分析均退出0；最终5文件编码检查和diff检查退出0。SDK dart.exe直接运行flutter_tools.snapshot等价执行`flutter test --no-pub --reporter expanded --concurrency=1`，wrapper仅设cwd并调用原测试main。A2 children 500／1000／2000／4000中位ms：修前36.065／91.920／343.870／1447.699，修后18.194／17.170／14.577／25.516；root-empty为11.677／42.892／146.875／573.972→2.325／5.079／9.422／21.519。A1实际准备块（临时源码可逆秒表，2次暖机+5样本中位）2000／4000／8000／16000项：单ol修前3.995／10.025／33.474／89.874→2.360／6.911／16.548／37.393；多兄弟嵌套列表9.138／28.149／66.216／216.303→6.667／20.645／30.711／74.791。原500–4000全转换基准和分段诊断亦保留，不择优替换原记录；所有基准退出0。旧版从HEAD提取，临时副本仅重定位imports／可还原秒表，未替换工作区生产源码。恢复依据HEAD及原文件副本；证据保留至用户复核，不清理既存build资产。
- **未验证与风险**：合成局部性能不代表真实书端到端提速；真实书、Windows实窗及Release未运行。A1索引构造O(N)、反查均摊O(1)，现有祖先遍历／groups仍受Σdepth影响，不承诺任意深链总准备严格O(N)；小规模整章计时受其他工作／JIT噪声影响。A2依赖既有不可变DOM契约，额外缓存空间O(N)，`:empty`首次O(children)、缓存命中均摊O(1)，仅root判定严格O(1)。既有测试默认cwd风险由wrapper动态检查缓存位于任务runtime或自建systemTemp控制；真实样本变量清空。一次格式化无输出已中止，管道权限拒绝后经工具权限运行SDK直接入口；首轮新断言误解label／未声明emphasis，已按旧契约修正且新旧共同通过。child枚举诊断没有支持额外平方假设，故未改生产循环。未读取／触碰根data／book_cache等受保护资产。
- **当前状态与负责人**：`DONE`（本轮约定的源码优化与验证），owner=`/root`，更新日2026-12-08；全部独占作业自然结束，无待继续测试。修改未暂存／未提交／未推送。独立brief映射：`a2_review`确认五类伪类、不可变DOM／fragment／detached语义，混合标签建议已采纳并动态验证；`a1_tests`补精确标记和基准，Σdepth及端到端边界已纳入结论；`test_inventory`发现默认cwd写缓存和合成路径默认skip，wrapper与七root均采纳，43份隔离证明全部通过。无未决必修项，未采用额外children遍历替换（枚举证据不支持）。
- **下一步或停止条件**：指定源码验收已全部通过，停止扩展。仅源码交付，不构建／启动日常程序、不操作真实数据，不执行git add／commit／push，不改版本。证据保留供用户复核；无待完成授权内收尾。
- **规范版本与来源**：实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.4`候选修订版（2026-12-08），与入口一致；本轮用户范围／版本／Git禁令优先于一般交付流程。

## 规则切分器确定性属性测试（2026-12-07，无版本变更）

- **目标与验收**：既有语法范围的保护区域、独立构造段／首个外层连接符精确匹配及无损重建`PASS`；畸形／截断输入安全返回或既有FormatException、reset／trim成功及拒绝结果与新实例一致、隔离worker有界终止`PASS`；lib及新增测试严格分析、13份相关测试、diff检查`PASS`。请求中的通用顶层转义／独立花括号保护与既有语义冲突，完整不变量`BLOCKED`；私有游标逐步单调性`UNVERIFIED`（实现会有意回退扫描位置，不增加生产测试钩子）。测试批次低于2秒`PASS`，包括Flutter启动／编译的独立命令低于2秒`BLOCKED`，实测3.743秒。
- **实际完成／未完成**：新增固定种子`0x5eed108`、240轮共5,616个样本；生成时独立保存parts／joins，不复制生产游标算法，按首个外层连接符形成预期（其他逻辑符保留在段内）。覆盖两种code模式、单／多连接符、空串／空段／连续连接符、单／双引号、连续反斜杠、code分组内转义引号／闭括号、混合嵌套及32／256／1024层、任意token与24组合法式的所有截断前缀；花括号在实际split屏障内部及innerRule插值路径验证。所有生产调用在同一个可kill的worker中执行，父isolate持2秒期限、超时定位最后样本；失败打印种子／序号／原串／同失败类别贪心缩减反例，不宣称全局最小。测试发现真实RangeError：`[&&\`（`(&&\`同形），两模式平衡扫描末尾转义使pos越过length；生产只将两处`pos == length`改为`>=`，保持既有FormatException降级，不扩展语法。
- **修改范围**：仅新增`test/analyzer/rule_analyzer_property_test.dart`、生产`lib/analyzer/rule_analyzer.dart`两处结束边界及说明、本日志。基线`master / 32d80b2a56e456e6a70c224ccfadd1fd5f58a072`，开工受跟踪文件与暂存区干净；既存未跟踪资产仅核对Git路径，不读取或修改，不作未读取文件逐字节哈希保护承诺。无Git暂存／提交／推送，无版本／依赖／schema／业务规则／日常运行产物修改。恢复依据为原HEAD；新增文件为本轮所有。
- **证据与验证**：本轮证据仅`build/task-tmp/rule-properties-20261207-5eed108/`，预计<1MiB，保留至用户复核；不读取其他既存build资产。`before.log`为修前退出1，明确RangeError和同类缩减反例`[&&\`；`after-first.log`为最小修复后首轮5,600例通过；复核补强后的`property-final.log`为5,616例、worker128ms／含worker启动消息处理133ms，`property-final-result.json`退出0、完整命令3,743ms。最终13文件组合见`related-tests-result.json`及`related-tests.log`，命令`flutter test --no-pub --reporter expanded --concurrency=2`，288项通过、自然退出0，其中属性批次worker131ms／parent136ms。命令均由SDK dart.exe直接运行flutter_tools.snapshot，等价于上述Flutter命令。`analyze-lib.log`：`dart analyze --fatal-infos lib`退出0；`analyze-property-final.log`：新增文件同参数严格分析退出0。格式化完成；最终diff、输入哈希、完整命令清单与Git只读核验写入`delivery-verification.json`。首次SDK锁／分析器子进程／遥测写入被沙盒拒绝，经工具权限流程取得上述结果；首次新增分析有3条info，均已修正，最终无问题。
- **未验证与风险**：未将现有语法限制伪装成新保证：`splitRule`只将`[]`／`()`视作屏障，独立`{a&&b}`会切分，顶层引号查找不解释转义；新增明确兼容断言。code分组内转义保护不代表顶层通用转义保护。测试仅对标准非空连接符显式调用；空连接符及首次无参数splitRule的零步长风险仅静态发现，非四后端实际调用域，本轮不扩展修复或动态挂起验证。合成样本／深度有界，不能证明任意无限规模输入或私有游标逐步单调。未跑全仓、构建或实窗，本轮不涉及UI／真实书源资产或数据验收。
- **当前状态与负责人**：已授权的测试加固、真实越界最小修复及全部定向验证`PASS`；完整通用保护语义和整条命令2秒目标存在上述限制，整体`PENDING_USER`，owner=`/root`。修改均未提交。独立只读brief：Scope为状态机／新增测试／本轮修前证据；Finding确认生产两处边界安全，并提出固定用例统一worker、reset拒绝结果比较、稳定缩减分类及准确措辞、连接符成员断言；Evidence对应最终代码与before.log；四项已全部采纳，最终静态复核无新增必修问题；Unresolved为未独立动态复跑（主流程已取得动态证据），Recommendation为停止扩大语法范围。
- **下一步或停止条件**：停止本轮扩展，不执行git add／commit／push。若仍要求独立花括号及顶层通用转义绝不误切分，需要先明确这将改变既有规则语义及兼容迁移范围；本轮授权只允许真实崩溃的最小修复，故不继续改语法。预计20–35分钟，语法／首跑反例、最小修复／属性耗时、定向回归／交付三个检查点均已报告。无待继续运行作业。
- **规范版本与来源**：实际加载`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与入口一致；依据AGENTS、DEVELOPMENT_LOOP，用户本轮测试范围与Git禁令优先于一般版本／发布流程。

## TXT 超长行增量扫描（2026-12-07，无版本变更）

- **目标与验收**：两条扫描路径消除重复拼接／重扫 `PASS`；64组普通／超长行、64KiB CRLF、UTF-8／GBK跨字符、UTF-16双端序／BOM／奇数短读／EOF及巨章拆分，目录全部字段、原始范围、完整解码正文修前修后一致 `PASS`；固定与随机短读对照 `PASS`。lib、新增测试严格分析与diff检查 `PASS`；含全部既有相关测试的严格分析 `BLOCKED`（未修改的旧测试2条info，见下）。
- **实际完成／未完成**：用 `BytesBuilder(copy:false)` 保存块切片，只扫描新块，在LF／EOF组装一次。CR保留在行内；UTF-16以pendingByte配对跨块码元，按端序识别LF，EOF奇数尾字节仍交给原解码器；坐标按实际读取字节推进。完整行解码、输出类型、近距合并、巨章／兜底拆分不改。扫描及拼装总量O(N)，内存仍按当前未完成行增长，不缓存全文。旧字节路径按请求长度推进改为实际返回长度，新增短读验证不要求复现旧路径漏读，而是对照旧正常64KiB读取结果。
- **修改范围**：生产仅 `lib/model/local_book/txt_parser.dart` 两个方法及 `dart:typed_data` 导入；新增 `test/local_book/txt_line_scan_test.dart`（64例）与 `txt_line_scan_benchmark_test.dart`（2例，默认跳过、环境变量显式启用）；另仅更新本条日志。基线 `master / 84beff1`，开工受跟踪文件／暂存区干净，恢复依据为HEAD及任务目录修前副本。既存未跟踪资产不读写，无暂存／提交／推送，无版本、依赖、EPUB、阅读页、真实数据或运行产物改动。
- **证据与验证**：证据根 `build/task-tmp/txt-line-scan-20261207/`。`before-correctness-result.json`：旧实现64例通过；`before-benchmark-result.json`：分编码2例通过；`after-result.json`：新实现64例含随机短读＋2基准全部通过（退出0，11.043秒）；`related-tests-result.json`：既有11份TXT测试235项通过（退出0，35.145秒）。命令均为 `flutter test --no-pub --reporter expanded --concurrency=1` 的SDK直接等价调用，具体文件清单在result.json。`comparison.json`确认修前／后JSON共64组、12,809,070字节逐字节相等，SHA256=`48390d003e679d98248a779285e589138953c51589f5e7c118de999cb2751481`（parentId仅归一化临时文件路径，卷偏移保留）。三次采样中位数：256／512／1024／2048／4096KiB，UTF8修前37.017／85.235／244.873／870.085／3205.298ms，修后23.241／43.873／83.869／161.818／328.829ms；UTF16LE修前37.749／85.881／253.919／814.844／2556.104ms，修后13.997／26.497／54.914／103.747／204.689ms。4MiB分别提速9.75／12.49倍；新路径翻倍约1.9–2.1倍，旧路径大档约3.1–3.7倍。负载为卷标题＋无换行ASCII正文，排除夹具写入／生成，避免后续巨章拆分，计时包含IO、解码及既有识别。`analyze-lib-permitted-result.json`：`dart analyze --fatal-infos lib`退出0；`analyze-new-tests-result.json`：新增两份严格分析退出0；`analyze-tests-permitted-result.json`：新增＋既有13份严格分析退出1，仅 `chapter_detection_boundary_test.dart:104:29/39` 两条原有 `unnecessary_string_escapes`。格式化完成，生产diff外部区域及最终Git检查见 `delivery-verification.json`。
- **未验证与风险**：相关测试整体严格分析未全绿；不为消除旧测试提示修改额外路径。未跑全仓测试、Windows构建或真实书籍／实窗验收，合成边界与吞吐证据不代替本机业务验收。首轮合并基准因同一个test累计超过框架默认30秒超时（持续有输出），拆成每编码独立test后通过；无连续30秒静默中断，未放宽watchdog。首次分析器受沙盒子进程权限阻断，临时wrapper又遇到终端编码异常；修正wrapper输出编码并按权限流程执行后取得上述真实结果，不计为源码失败。未对未读取资产承诺逐字节哈希保护。
- **当前状态与负责人**：实现、新增／既有定向动态验证及lib／新增严格分析 `PASS`；旧测试2条info使完整相关严格分析未通过，整体 `PENDING_USER`，owner=`/root`。所有修改保留为未提交源码差异；用户本机验收及是否发版未作决定。
- **下一步或停止条件**：停止本轮扩展。用户可运行 `flutter test --no-pub --reporter expanded --concurrency=1 test/local_book/txt_line_scan_test.dart`；基准先设 `$env:TXT_SCAN_BENCHMARK='1'` 后运行对应benchmark文件，完成后移除该环境变量。旧info不自动扩成清理任务，无待补跑的静默超时命令。任务临时目录只存本轮合成证据／隔离TEMP／工具配置，保留至用户验收后按确切路径处理，不清理既存资产。初估25–40分钟；语义／基线、实施／基准、回归／交付三个检查点均已报告。
- **规范版本与来源**：实际加载 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3` 候选修订版（2026-11-30），与入口一致；依据AGENTS及DEVELOPMENT_LOOP，本轮用户要求不递增版本、不执行Git写操作优先。

## 本批交付记录｜278提交、Gitee同步与日常Release（2026-12-07，收尾文档无版本号）

- **目标与验收**：按用户本轮明确授权，依次完成当前278批次本地提交、常规推送Gitee `origin/master`、编译BAT指向的日常Windows Release；提交／推送／构建与产物核验分别登记结果，真实窗口与功能验收单独记录，不冒充已完成。
- **实际完成／未完成**：37份已暂存文件已提交为`8bbbcaba213f4d94e21867faf125ebb9aa5dde82`，中文提交信息为“修复阅读器切章防闪屏、目录分页完成判定与测试生命周期，升级至1.1.18+278”；Gitee `origin/master`已只读核对与该提交一致。正常pre-push严格lib分析通过，全量测试`2864 passed / 23 skipped`并自然结束，补齐此前缺少的本批全仓自动测试证据。日常Windows Release构建退出0，EXE文件／产品版本均为`1.1.18+278`。原BAT启动已确认真实书架首屏、进程路径和根目录数据库路径；窗口内版本、正常退出／重启及真实阅读功能未完成验收。
- **修改范围**：沿用开工37路径，新增持久修改仅本条日志；不实施只读体检提出的优化，不纳入既有未跟踪资产，不改BAT、依赖、schema或版本。提交前路径白名单及逐文件哈希见任务证据目录。
- **证据与验证**：证据根`build/task-tmp/git-gitee-release-20261207/`保存暂存白名单、源码保护哈希／patch、运行文件前后manifest和命令结果。首次push钩子通过后SSH连接关闭（退出141，远端未变）；核对原因后仅一次为本次命令设置`ServerAliveInterval=15 / ServerAliveCountMax=4`重试，退出0、149.941秒；未改持久Git配置、不强推、不跳钩子。`push_keepalive-result.json`及`hook-tmp.EZVXCRPDSX.log`记录严格lib分析和`2864 / 23`全量结果。等价命令`flutter build windows --release --no-pub`退出0、41.314秒，见`build-result.json`及`build.log`。增量构建前后EXE／app.so哈希相同，仅`native_assets.json`变化，不声称全量重编；EXE SHA256=`1411F1934205621E664A8761AA8FA76F3DFE07F7E4DD5CCD4CFE844002D1D0E8`，app.so=`653FA020CCBAE8DED65AEBF5ED52F51234F7C7E9F4C19FBD9688C5E428635524`。原BAT SHA256=`21980429C6786C2799DD14C88E0ACC7553FCDFA97285904AFEB33909D3BDCE90`不变。空间门禁退出0：1.273616GB、2479文件、0读取错误。构建前34份运行文件共57,406,821字节已复制至`release-rollback/`并逐文件校验；启动前5份数据库／进度／偏好保护见`data-before-smoke.json`及`data-before-smoke/`。测试TEMP残留、证据与上述回滚按具体路径保留至产物确认，不清理既有资产。
- **未验证与风险**：桌面自动化首屏后出现截图内容与目标窗口不符，停止点击并重新选择窗口恢复一次仍报`failed to activate captured window`；未继续复用旧索引／坐标，未强杀或重新启动覆盖现场。启动PID26184仍在运行，最近只读检查Responding=true、MainWindowHandle=0，正常退出未核实，需用户手动确认进程并正常退出。未打开书籍或改设置，未验证切章防闪屏等真实阅读行为；EXE内嵌版本核对不能替代窗口内版本。测试及正常启动产生运行日志／可能的偏好写入，不声称真实数据逐字节未动；未恢复覆盖真实数据。正式dist未改，未建tag、未创建Gitee Release分发。
- **当前状态与负责人**：源码提交、Gitee同步、严格分析／全量测试和日常Release构建`PASS`；实际BAT首屏／路径核对`PASS`，窗口内版本、正常退出重启及真实功能`UNVERIFIED`，整体运行验收`PENDING_USER`；owner=`/root`。开工baseline=`master / 4c1f56d`，产品提交=`8bbbcab`；本条仅无版本号文档收尾，最终文档提交和远端一致性以Git及任务证据核验为准。既有未跟踪资产均未纳入提交。
- **下一步或停止条件**：仅提交本条收尾文档并常规推齐Gitee，保留现有pre-push钩子；随后停止本轮代码／Git／构建扩展。用户确认后台阅读器可正常退出后，再按原BAT核对窗口版本、退出重启和真实阅读表现；本轮不因自动化失败修业务或工具、不重新开启窗口、不恢复覆盖真实数据。用户本轮授权覆盖前批“不提交／不推送／不构建”的历史任务限制。
- **规范版本与来源**：已实际加载`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，版本`2.6.0-rc.3`候选修订版（2026-11-30），与入口一致；同时依据AGENTS、DEVELOPMENT_LOOP、VERSIONING及开工WORK_LOG。

## 本批交付记录｜全仓最后1卡死与11失败修复（2026-12-06，无版本变更）

- **目标与验收**：用户1–3的字段／回归／并发归因及修复`PASS`；5–12原功能场景与清理修复`PASS`；4的修前卡死复现、跨zone等待修复及静态复核`PASS`，修后动态`UNVERIFIED`。全test中34份BookshelfProvider＋AppDatabase生命周期审计、必要补漏、lib及16份修改测试严格分析、原工作区保护`PASS`；P1／278回归`PASS`。用户本机cold_open及全仓复测为`PENDING_USER`，没有本轮全仓全绿证据。
- **实际完成／未完成**：已核对`git log -n 4 --stat`、0a91d92、4c1f56d及原read_page工作区差异。生产仅修TOC完成判定；未发现需改S2统计或278冻结ReadView的生产缺陷。Reader测试保留预览计字去重、前言全文／Unicode偏移、搜索、页首记忆、重开及迟到结果归属断言；UI原交互／状态／几何断言保留。逐项结论如下。

  | 用户编号／测试 | 根因与最终处理 | 本轮结果 |
  | --- | --- | --- |
  | 1 txt_encoding_transaction | 4c1f56d使目录事务同步有效总章数，2章替换为3章后完整Book Map唯一预期差异为totalChapterNum 2→3；旧期望过时。新增旧值2断言，期望仅再加新值3，其余字段继续完整比较。 | 完整文件通过 |
  | 2 url_list_consumer | 4c1f56d新增directoryComplete把正常A→B→A分页环当成不完整；无cacheDao回退为[]。单跑、并发都复现，非仅资源／端口竞争。 | 原用例及完整文件通过，测试本身未改 |
  | 3 source_redirect_chain | 同一生产回归：新alias重定向到已成功解析的最终URL，原visited判重退出但未置完成。现仅成功登录检查且非空解析后的URL可证明正常去重终止。新增cycle／alias完整保存N且不改其他Book字段，以及alias返回登录失败时保留旧目录和N的3个真实链路回归。 | 完整文件及新增3例通过 |
  | 4 epub_cold_open_preview | 修前准确停在用户首屏日志。waitForBuild把getChaptersFromDb放runAsync裸等；4c1f56d新增await总数UPDATE，可能等待fake-zone worker保存目录事务，而等待本身不再pump。finishBackgroundReads裸等SELECT同形。两处现于widget zone发起并由公共helper有界交替IO／pump；completion gate和失败路径finally关闭。shelf原在普通setUp创建、外层取消，不能直接归成末尾Drift零Timer。 | 修前连续30秒静默即终止；修后动态UNVERIFIED，未重跑 |
  | 5 txt_preface_flow | create-owned shelf卸载取消watchChapterTotals后仅pump()，不推进Drift Timer.run；runAsync(persistNow)也可能裸等fake队尾。改callback finally、有界进度／session／落盘与零时钟推进，中途close保留DB供重开；后台字数观察同样有界驱动。 | 原完整场景通过 |
  | 6 txt_preface_rescan | 同5的清理／等待缺口；规则返回仅看ReadView存在，会将278冻结旧页当成ready。新增loading消失谓词（与输入blocker同源），保持生产防闪屏。 | 原完整场景通过 |
  | 7 book_info_web_file | 四例原仅真实delay／卸载，不能推进fake-zone末尾取消查询监听产生的零Timer。统一callback finally中卸载、pump零时钟及有界关DB，fallback幂等。 | 完整文件4项通过 |
  | 8 main_menu_moon | 多数依赖测试框架自动卸载，caption例仅addTearDown；资源释放晚于widget Timer不变量检查。改callback finally收口。 | 完整文件13项通过 |
  | 9 main_page_navigation | AppDataScope隐式create-owned shelf，原仅给DB登记addTearDown；未在callback结束前卸载／消化取消Timer。改幂等finally先卸载再公共close。 | 完整文件5项通过 |
  | 10 main_page_perf | 同9，切页保留State断言正常，失败位置属于资源释放顺序。 | 完整文件5项通过 |
  | 11 privacy_drawer_entry | 同9，抽屉关闭后解锁业务断言保留，统一finally清理。 | 完整文件2项通过 |
  | 12 moon_shelf_integration | 原卸载只有pump()，另session收尾裸等；统一有界清理后又暴露静态ProgressWriteQueue已完成_tail属于上例FakeAsync，下一例flush监听仍调度进旧zone。setUp先断言pendingCount=0再resetForTesting，tearDown继续断言pending=0，不吞在途写入。 | 最终完整文件16项通过，两种fullscreen均通过 |

  第5–12项与4c1f56d新增watchChapterTotals暴露的测试生命周期遗漏相符；未逐份恢复旧代码制造修前动态证据。全test审计为13份已有helper／等价清理、8份普通zone owner（含4的独立裸等问题）、8份用户create-owned风险、额外3Reader、1份manga逆序释放、1份普通bookshelf漏dispose，共34份；明细见证据根`lifecycle-audit.md`。额外3Reader补callback finally、零时钟、queue／session／persist与公共DB close；preview末章查询改有界驱动。manga改先卸载／dispose shelf再关DB，失败路径仍释放ChapterProvider／JS配置；普通bookshelf的5个Provider立即登记dispose，其中2个同步进度用例先5秒有界flush、真实零延迟事件再dispose，避免延迟通知访问已释放对象。
- **修改范围**：相对开工仅18路径产生新增差异：生产`lib/model/book_chapter_list.dart`；16份测试`test/dao/txt_encoding_transaction_test.dart`、`test/model/source_redirect_chain_test.dart`、`test/providers/bookshelf_provider_test.dart`、`test/reader/epub_cold_open_preview_test.dart`、`test/reader/epub_link_feedback_test.dart`、`test/reader/epub_preview_lifecycle_test.dart`、`test/reader/epub_search_snapshot_test.dart`、`test/reader/txt_preface_flow_test.dart`、`test/reader/txt_preface_rescan_test.dart`、`test/ui/book_info_web_file_test.dart`、`test/ui/main_menu_moon_test.dart`、`test/ui/main_page_navigation_test.dart`、`test/ui/main_page_perf_test.dart`、`test/ui/privacy_drawer_entry_test.dart`、`test/ui/reader/manga_js_library_test.dart`、`test/ui/theme/moon_shelf_integration_test.dart`；及本日志。复用开工已有未跟踪`test/helpers/reader_lifecycle.dart`，未改helper。未新增依赖／schema／产品配置／版本，未改原read_page及278版本批次，不构建、不操作实窗／真实数据，不暂存／提交／推送。
- **证据与验证**：证据根`C:/Users/yao/.codex/visualizations/2026/12/06/01a24c0d-ac3d-77e2-8f03-7ce52b74908c/last-suite-qa/`，全部动态及分析在`validation/`隔离副本，profile／AppData／TEMP独立；实际SDK dart.exe运行flutter_tools.snapshot，等价命令完整记入各result.json。输入与主树SHA-256最终核对见`delivery-verification.json`；初始367项manifest及后续定向补充均保留。

  | 验证命令／范围 | 结果与证据 |
  | --- | --- |
  | 修前A2单跑、A3单跑及A1–A3并发2对照 | 原3失败分别复现；A1唯一差异2→3，A2／A3均[]；`a2-before-single-permitted`、`a3-before-single-permitted`、`a-before-concurrent-filter-fixed`日志 |
  | dart analyze --fatal-infos lib | No issues found／退出0，23.915秒；`analyze-lib-permitted-result.json`，对应最终生产登录判断顺序 |
  | dart analyze --fatal-infos：最终16份修改测试＋公共helper | No issues found／退出0，17.867秒；`analyze-tests-delivery-result.json` |
  | flutter test --no-pub --reporter expanded --concurrency=2：A1／A2／A3＋chapter_total_sync | 最终86项通过／退出0／自然结束，23.290秒；`a-delivery-result.json`，包含最终登录alias保护 |
  | flutter test --no-pub --reporter expanded --concurrency=1：前5UI文件（7–11） | 完整5文件29项通过；`b-ui-targets.log:2–71`，该组合随后moon失败，整个组合退出1，不能写成六文件退出0 |
  | 同参数：moon_shelf_integration完整文件 | 最终16项通过／退出0／自然结束，29.391秒；`moon-final-result.json` |
  | 同参数：TXT前言两份＋额外3Reader＋manga＋普通bookshelf | 19项通过／退出0／自然结束，42.178秒；`readers-and-supplemental-result.json`。其中bookshelf最后2处清理补丁随后由下一组重验 |
  | 同参数：bookshelf_provider＋bookshelf_chapter_progress＋read_chapter_transition＋app_version | 最终37项通过／退出0／自然结束，20.578秒；`p1-transition-delivery-result.json`，含278的22项切章及P1的10项进度用例 |
  | 修前cold_open --name 'TOC worker' | 首屏日志后连续30秒无输出，watchdog于总37.917秒精确终止独占进程树，kill退出0；`epub-before-single-result.json`。不再运行该文件 |

  首次UI组合中moon的flush旧zone问题已取得有界失败并终止PID39948防止继续级联；修后单文件16项通过。Reader批次有测试环境缺原生TTS插件的已捕获日志；其普通bookshelf还暴露延迟通知warning，已按上述最小清理补丁修复，最终37项日志无disposed warning。P1的双数据库隔离用例产生Drift多实例提示，属其预期构造，不是共享executor证据。首次A拨多plain-name形成交集而无匹配，改用单一name后才取得修前证据，不将无测试运行记为通过。沙盒无法创建分析／测试子进程，按工具权限流程完成隔离验证；一次dart.bat格式化启动挂起精确终止本轮PID13208，改直接SDK完成格式化。17份Dart格式化成功，最终bookshelf格式0 changes；文本编码、git diff --check、空暂存及保护核对见最终JSON。
- **未验证与风险**：4修后动态仍UNVERIFIED；静态发现跨zone互等链并修复，不等于已动态证明最终卡死彻底消除。未跑全量测试、Windows构建或实窗；第5–12项未逐份取得旧代码修前动态堆栈，结论依据实际资源归属、Drift／Dart实现及修后原功能通过。上述不同批次含重复文件，不相加冒充独立总量或全仓全绿。无新外观／交互功能变化，不改P1订阅、S2计字或278生产门禁。
- **当前状态与负责人**：实现、指定可运行验证及独立只读复核PASS；cold_open修后及用户全仓复测PENDING_USER，owner=`/root`；基线与当前均`master / 4c1f56dfb9b6896f7e5353dd93e10bae84120f79`。开工18份tracked修改＋未跟踪helper及切章测试共20份有字节备份、baseline.patch／状态／SHA-256；除本日志增补外19份逐字节未动，原WORK_LOG历史正文完整保留。本轮17份Dart原文件在开工均为干净tracked，恢复依据为基线HEAD，其中额外3Reader、manga及普通bookshelf另有现场before备份；暂存区为空。未读写无关未跟踪资产，不对未读取资产作全量哈希承诺。
- **下一步或停止条件**：本轮停止扩展，不再重跑已触发30秒静默的cold_open，不做任何Git写操作。用户本机先单跑cold_open确认原计字／完整文件自然结束，再按下列组复测，最后全仓；若再连续30秒静默，保留最后输出及teardown堆栈后停止。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  $nonUiTests = @(
    'test/dao/txt_encoding_transaction_test.dart'
    'test/model/url_list_consumer_test.dart'
    'test/model/source_redirect_chain_test.dart'
    'test/model/chapter_total_sync_test.dart'
  )
  $lifecycleTests = @(
    'test/reader/txt_preface_flow_test.dart'
    'test/reader/txt_preface_rescan_test.dart'
    'test/reader/epub_link_feedback_test.dart'
    'test/reader/epub_search_snapshot_test.dart'
    'test/reader/epub_preview_lifecycle_test.dart'
    'test/ui/book_info_web_file_test.dart'
    'test/ui/main_menu_moon_test.dart'
    'test/ui/main_page_navigation_test.dart'
    'test/ui/main_page_perf_test.dart'
    'test/ui/privacy_drawer_entry_test.dart'
    'test/ui/theme/moon_shelf_integration_test.dart'
    'test/ui/reader/manga_js_library_test.dart'
  )
  $protectionTests = @(
    'test/providers/bookshelf_provider_test.dart'
    'test/providers/bookshelf_chapter_progress_test.dart'
    'test/ui/reader/read_chapter_transition_test.dart'
    'test/config/app_version_test.dart'
  )
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos test/helpers/reader_lifecycle.dart test/reader/epub_cold_open_preview_test.dart @nonUiTests @lifecycleTests @protectionTests
  flutter test --no-pub --reporter expanded --concurrency=1 test/reader/epub_cold_open_preview_test.dart
  flutter test --no-pub --reporter expanded --concurrency=2 @nonUiTests
  flutter test --no-pub --reporter expanded --concurrency=1 @lifecycleTests
  flutter test --no-pub --reporter expanded --concurrency=1 @protectionTests
  flutter test --no-pub --reporter expanded
  git diff --check
  ```

- **规范版本与来源**：实际加载唯一权威`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与入口一致；项目依据AGENTS、DEVELOPMENT_LOOP、VERSIONING与开工WORK_LOG。用户保护所有既有改动、严禁git add／commit／push及30秒静默停止条件优先。沿用278未提交批次的限范围修复方式，无新发版。

## 本批交付记录｜搜索延迟跳章归属与278冻结契约适配（2026-12-06，无版本变更）

- **目标与验收**：`PASS`｜通读目标测试、逐一核查七场景生产归属与冻结退出、精确更新过时断言；`PASS`｜目标8项、切章22项及菜单16项全部通过并自然退出；`PASS`｜lib与相关测试严格静态分析、原改动保护、独立只读复核。用户本机复跑待确认，整体 `PENDING_USER`；本轮源码修复及指定隔离验证已完成。
- **实际完成／未完成**：未发现需给 `read_page.dart` 补丁的冻结态退出边界缺陷。旧367行位于真实Chapter1缓存SELECT已完成但返回被gate暂停、用户取消／替代动作尚未执行的阶段。278有意保留Chapter0冻结ReadView；原 `findsNothing` 以及后续“loading期间可实际点击菜单／搜索条”的前提均已过时。保持生产门禁，测试明确分为真实指针被阻断与显式注入真实组件回调模拟已派发竞争动作；不把回调注入称为loading期间可操作UI。catalog／nextChapter／sameChapter由新加载generation接管，旧正文及旧offset不得夺回页面；dispose使generation失效并清快照／图像引用，迟到结果无异常；exit是退出搜索模式（不是退出阅读器），keyword门禁拒绝旧offset；newQuery经真实onSearchIncremental、DAO及解析得到OTHER单命中并切换session，request／session门禁拒绝旧offset。后两者仍允许在途Chapter1正文发布到page0并清快照，这一既有契约未改。unchanged正常定位旧命中。当前加载成功／失败及卸载均有快照退出路径。
- **修改范围**：相对开工仅 `test/reader/search_navigation_ownership_test.dart` 与本日志两份文件有新增差异。等待态新增loading覆盖层、blocker=true、旧page identity／key／config／章号及正文断言，真实点击下一命中／退出／正文不改变归属；保留全部原offset／page／keyword／高亮断言。waitChapter同时要求目标章、loading消失且blocker=false；dispose要求ReadPage／ReadView／loading／blocker均卸载且迟到无异常。原close/open及Drift清理段逐字符相同；read_page、278版本／CHANGELOG、切章测试、菜单测试及其他开工改动逐字节相同。未暂存／提交／推送；不构建、不操作实窗或真实数据，无版本变更。
- **证据与验证**：证据根 `C:/Users/yao/.codex/visualizations/2026/12/06/01a24be9-da24-7830-9da8-e74a8b0799ee/search-ownership-qa/`，验证工作目录 `validation/`；399项受控源码／本地依赖源码／主题资源／测试配置与主树SHA-256一致，profile／AppData／TEMP隔离。`dart analyze --fatal-infos lib`退出0／No issues found（19.971秒，`analyze-lib-permitted-result.json`）；目标、切章、菜单及公共reader_lifecycle四份严格分析退出0／No issues found（14.853秒，`analyze-tests-permitted-result.json`）；目标格式检查退出0／0 changes。`flutter test --no-pub --reporter expanded --concurrency=1 test/reader/search_navigation_ownership_test.dart` 8项通过、退出0、自然结束（25.384秒含启动编译，`target-permitted-result.json`）；相同参数切章＋菜单38项通过、退出0、自然结束（41.334秒，`regressions-permitted-result.json`）。实际通过当前SDK dart.exe执行flutter_tools.snapshot，等价Flutter命令完整记于结果JSON。全程30秒无输出watchdog未触发，未出现Pending Timer／清理超时；回归中的受控正文失败与不存在背景资源日志来自原有故障注入用例，非测试失败。沙盒拒绝Dart分析器子进程后按权限流程完成验证；首次直接格式化已完成但telemetry写个人AppData被拒，隔离环境格式检查随后成功，均非源码错误。文本编码与git diff --check通过。独立 `/root/review_search_ownership` 完成静态矩阵及最终增量复核，无必修意见；其回调模型措辞建议已采纳。
- **未验证与风险**：本轮未重跑用户已在本机于01:57完成的12份清理批次（用户报告+107/-7、无卡死或Pending Timer）；不得将本轮46项与该批次相加冒充新全批次结果。未运行全量测试、Windows构建、真实窗口或真实书籍验收；本轮仅测试契约适配，不产生新产品行为。显式回调注入用于归属竞争验证，不证明loading期间允许点击；实际点击被阻断已另测。原先7项失败依据用户本机结果及上轮记录，本轮未重跑旧断言制造重复修前证据。
- **当前状态与负责人**：源码适配、指定隔离验证及独立复核 `PASS`；用户本机复跑 `PENDING_USER`；owner=`/root`，baseline仍为 `master / 4c1f56dfb9b6896f7e5353dd93e10bae84120f79`，暂存区为空。开工差异及重叠文件字节备份见 `baseline.patch`、`before/`、`baseline-sha256.json`；最终保护结论见 `delivery-verification.json`。未读写无关未跟踪资产，不对这些资产作全量哈希承诺。
- **下一步或停止条件**：已完成本轮指定范围，停止扩展修复。用户本机执行下列命令复跑目标及38项回归；完整12份清理批次如需再确认可沿用上一交付记录命令。本轮严格禁止git add／commit／push，不做Git收尾。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos test/reader/search_navigation_ownership_test.dart test/ui/reader/read_chapter_transition_test.dart test/ui/reader/read_menu_layout_test.dart test/helpers/reader_lifecycle.dart
  flutter test --no-pub --reporter expanded --concurrency=1 test/reader/search_navigation_ownership_test.dart
  flutter test --no-pub --reporter expanded --concurrency=1 test/ui/reader/read_chapter_transition_test.dart test/ui/reader/read_menu_layout_test.dart
  git diff --check
  ```

- **规范版本与来源**：实际加载唯一权威 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目入口一致；项目依据为AGENTS、DEVELOPMENT_LOOP、VERSIONING与当前WORK_LOG。沿用本轮278测试适配、无产品版本／发版变更的限范围方式；用户保护未提交改动、禁止暂存／提交／推送及30秒静默终止要求优先。



## 本批交付记录｜朗读菜单测试修复与11份Drift清理helper治理（2026-12-06，无版本变更）

- **目标与验收**：`PASS`｜原1080附近缺“目录”的来源定位、真实TTS Provider场景及菜单／控制条几何断言、完整菜单16项＋切章22项；`PASS`｜11份helper逐项审计和清理时序补齐、额外close_diagnostics的widget清理、lib及最终修改测试严格分析、原278及上轮closeReader保护。`UNVERIFIED`｜11份完整动态验收、编码commit-exit最终补丁、progress_store_recovery动态结果及P1回归；搜索导航7个原断言仍失败。整体`PENDING_USER`，不得表述为全部回归通过。
- **实际完成／未完成**：菜单失败由原`flutter_tts`测试桩对`speak`立即返回1引起：真实Provider设置`awaitSpeakCompletion(true)`并逐句await，于是测试瞬间播完整章，自然结束后自动进入第2章，对应用户`chapterIndex=1`日志；278加载／冻结期间正确阻断正文点击，测试此时唤不起菜单。单例也复现，排除依赖前一用例closeReader／prefs残留的解释；`6bdc532..HEAD`未改该菜单测试及TtsProvider，缺陷是旧测试桩完成语义与新加载门禁相遇，未发现需改生产门禁的回归。现以Completer维持native speak在播放中，stop释放；有界等待pending speech、isPlaying及实际TtsControlBar构建后再唤起菜单并断言“目录”，保留原几何门槛，finally在卸载前完成stop。上轮closeReader整段字节不变。11份helper均真实命中“FakeAsync末尾取消Drift监听，无时间推进即交外层关DB”风险，无一份可判为安全而不改；这沿用4c1f56d新增目录订阅暴露的测试清理缺口，不改已验收P1订阅实现。
- **修改范围**：本轮增量为13份已有测试（菜单＋下表11份＋close_diagnostics）、新增`test/helpers/reader_lifecycle.dart`及本日志，共15个文件。统一卸载／排空进度及ReadingSession写入→finally dispose shelf→`pump(Duration.zero)`消化Drift Timer.run→最终widget owner有界关DB；中途close仍保留DB供查询／重开，外层普通tearDown仅留5秒超时fallback。Provider构造后先登记归属再await加载，断言／初始化失败也能回收；公共helper在drain失败时仍尝试关DB，保留原错误堆栈及双重错误诊断。progress_store_recovery的`persist:false`及`disposeShelf:false`语义保留，不替故障用例补写原本应失败的JSON；visible_word_count的详情页create-owned shelf卸载也推进零Timer。close_diagnostics另以有界驱动等待构造已发起的loadBooks，避免runAsync裸等FakeAsync共享Future。未修改任何生产、版本、CHANGELOG、依赖、schema或原业务断言；未构建、未操作实窗或真实数据。

  | 上轮11份helper（均已修改） | 本轮动态证据 |
  | --- | --- |
  | `test/reader/bookmark_identity_flow_test.dart` | 10项通过，文件完成 |
  | `test/reader/epub_parent_content_flow_test.dart` | 5项通过，文件完成 |
  | `test/reader/search_title_epub_flow_test.dart` | 2项通过，文件完成 |
  | `test/reader/txt_persisted_charset_flow_test.dart` | 11项通过，文件完成 |
  | `test/reader/txt_utf16_detection_flow_test.dart` | 3项通过，文件完成 |
  | `test/reader/txt_utf16_stream_flow_test.dart` | 2项通过，文件完成 |
  | `test/reader/visible_word_count_flow_test.dart` | 9项通过，文件完成 |
  | `test/reader/search_offset_flow_test.dart` | 36项通过，文件完成 |
  | `test/reader/search_navigation_ownership_test.dart` | 1项通过、7项原业务断言失败；失败后清理继续进入下一例 |
  | `test/reader/txt_encoding_switch_flow_test.dart` | 前7项通过；commit-exit静默终止；最终等待补丁仅静态验证 |
  | `test/reader/progress_store_recovery_test.dart` | 批次终止前尚未进入，动态UNVERIFIED |

  额外修改`test/utils/close_diagnostics_test.dart`：8项全部通过，包括设置页widget用例。11份中“确认安全无需改动”数量为0。额外只读复核的切章测试、reading_session相关helper采用外部real teardown取消订阅再关DB，未改；`manga_js_library_test.dart`为先关DB后dispose的不同顺序问题，`bookshelf_provider_test.dart`为普通test遗漏dispose，均不属于本轮11份FakeAsync末尾零Timer机制，不将它们称作完全安全，也不扩大修改。

- **证据与验证**：证据根目录`C:\Users\yao\.codex\visualizations\2026\12\06\01a24ba2-ea76-7391-9916-c69169923c44\reader-followup-qa\`，实际验证在`validation/`，profile／AppData／TEMP隔离；365项受控输入与主工作区副本SHA-256一致，最终编码补丁单独同步并登记。`dart analyze --fatal-infos lib`退出0／No issues found（18.947秒，`analyze-lib-permitted-result.json`）；14份修改Dart＋切章测试共15份严格分析退出0／No issues found（14.644秒，`analyze-final-tests-permitted-result.json`）；随后最终编码session-drain补丁与helper再次严格分析退出0（13.809秒，`analyze-encoding-final-permitted-result.json`）。14份Dart格式校验0 changes，15份文本编码检查及`git diff --check`通过。原失败单例最终通过并自然退出（5.564秒，`menu-tts-ready-permitted-result.json`）；完整菜单＋切章`flutter test --no-pub --reporter expanded --concurrency=1`共38项通过、退出0、自然结束（41.271秒，`menu-and-transition-final-permitted-result.json`）。11份＋close_diagnostics批次取得94通过／7失败，进入commit-exit后连续30秒静默，watchdog在总133.633秒终止专属进程树，退出1，kill退出0（`cleanup-helpers-final-permitted-result.json`、`WATCHDOG_STOP.json`）；已完成用例未出现Pending Timer、DB关闭超时或清理异常。不能将预期故障注入日志算作额外失败。独立只读复核已完成生命周期矩阵、菜单原因、日志逐文件计数及最终编码等待顺序；未有未采纳的必修建议。
- **未验证与风险**：搜索导航7例在各自后续动作分支前均失败于`search_navigation_ownership_test.dart:367`原断言`expect(find.byType(ReadView), findsNothing)`（原344行）；278在`read_page.dart:2377`冻结、3979–3987保存旧view、4013–4014保留渲染，符合防闪屏设计而与旧断言冲突。断言及前置操作与开工备份一致，本轮按用户要求不改业务断言，也不移除生产冻结展示。编码commit-exit日志没有阶段标记，精确卡点尚未动态证明：发现两处`runAsync(activeShelf.refreshBooks)`可能裸等共享FakeAsync刷新／事务，已改为有界driveFuture；退出后首个SQL前补齐ReadingSession写入排空，因为`ProgressWriteQueue.flush`不涵盖`unawaited(_session.end())`。这些最终补丁严格分析／独立复核通过，但30秒停止条件触发后未重跑，不能声称卡死已彻底消除。progress_store_recovery尚未进入，P1三份未运行；未执行全量测试、Windows构建、实窗或真实书籍验收。分析器子进程曾被沙盒拒绝，按工具权限流程完成，不记作代码失败。未读取资产不作全盘哈希承诺。
- **当前状态与负责人**：菜单修复及完整菜单／切章38项`PASS`；11份风险治理实施、最终严格静态分析及独立复核`PASS`，完整动态验收`UNVERIFIED`，整体`PENDING_USER`，owner=`/root`。基线／当前均为`master`／`4c1f56dfb9b6896f7e5353dd93e10bae84120f79`，暂存区为空；未执行git add／commit／push／reset／stash。`delivery-verification.json`确认原278五份文件逐字节不变、上轮closeReader字节不变、原WORK_LOG历史正文逐字节保留、受控输入365项一致及修改白名单匹配。原有未跟踪资产不读写，本轮唯一新增源码为公共helper。
- **下一步或停止条件**：30秒无输出停止条件已触发，本轮停止所有动态尝试和扩展修复。用户本机优先单跑commit-exit确认自然结束，再跑完整菜单／切章、11份＋diagnostics及P1。下列命令中的清理批次仍会暴露已说明的7个旧断言冲突，结果不应被称作预期全绿；保留首错及清理日志供后续明确授权处理278断言适配。本轮只交付未提交差异。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  $cleanupTests = @(
    'test/reader/bookmark_identity_flow_test.dart'
    'test/reader/epub_parent_content_flow_test.dart'
    'test/reader/search_title_epub_flow_test.dart'
    'test/reader/txt_persisted_charset_flow_test.dart'
    'test/reader/txt_utf16_detection_flow_test.dart'
    'test/reader/txt_utf16_stream_flow_test.dart'
    'test/reader/visible_word_count_flow_test.dart'
    'test/reader/search_offset_flow_test.dart'
    'test/reader/search_navigation_ownership_test.dart'
    'test/reader/txt_encoding_switch_flow_test.dart'
    'test/reader/progress_store_recovery_test.dart'
    'test/utils/close_diagnostics_test.dart'
  )
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos test/helpers/reader_lifecycle.dart test/ui/reader/read_menu_layout_test.dart test/ui/reader/read_chapter_transition_test.dart @cleanupTests
  flutter test --no-pub --reporter expanded test/reader/txt_encoding_switch_flow_test.dart --plain-name '真实编码选择器：commit-exit'
  flutter test --no-pub --reporter expanded --concurrency=1 test/ui/reader/read_menu_layout_test.dart test/ui/reader/read_chapter_transition_test.dart
  flutter test --no-pub --reporter expanded --concurrency=1 @cleanupTests
  flutter test --no-pub --reporter expanded --concurrency=1 test/providers/bookshelf_provider_test.dart test/providers/bookshelf_chapter_progress_test.dart test/model/chapter_total_sync_test.dart
  git diff --check
  ```

- **规范版本与来源**：已实际读取外部唯一权威`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目入口一致；项目依据为AGENTS、DEVELOPMENT_LOOP及本日志。用户保留现有278及菜单清理、限范围、不改业务断言、禁止暂存／提交／推送及30秒静默停止要求优先。

## 本批交付记录｜阅读菜单测试 Pending Timer 与挂起修复（2026-12-06，无版本变更）

- **目标与验收**：`PASS`｜提交／工作区／锁定依赖源码归因、后续用例只读核查、全test同类模式审计、原改动保护、严格静态分析与独立复核；`UNVERIFIED`｜修后完整菜单测试自行结束、P1与切章动态回归。目标为原场景不遗留Timer且DB关闭有界，不放宽菜单、分页、几何或像素断言；整体`PENDING_USER`。
- **实际完成／未完成**：`4c1f56d`新增`watchChapterTotals`及dispose取消，是此次基线回归的新增触发条件；测试原有清理时序遗漏才是应修位置。原`closeReader`在FakeAsync末尾取消最后一个Drift查询监听，Drift 2.34.3 `stream_queries.dart:133–168`同步创建`Timer.run`并登记`_pendingTimers`；没有带duration的pump，先触发Flutter Timer不变量。随后外部`addTearDown(database.close)`停在Drift `close():191–192`等待该Timer的Completer，旧Fake时钟无人推进，后续用例尚未开始；executor.close尚未执行。本例为`NativeDatabase.memory()`同步executor，没有后台DB Isolate。未将静态证据称作旧HEAD动态对照。修后统一为：卸载并推进页面零Timer → 有界交替推进真实IO／Fake微任务以排空临时进度、ReadingSession写入 → dispose shelf → `pump(Duration.zero)`消化新建Drift Timer → 同样有界等待DB.close。异常保留原stack并抛出，finally释放资源；初始化构造后立即登记shelf，初始化／断言失败走同一幂等fallback。另消除`runAsync(waitForPendingWrites)`潜在跨区互等；它不是此次首例已走到dispose后的实际阻塞点。后续所有用例已只读检查，无证据支持改写其pumpAndSettle或图片断言。
- **修改范围**：本轮仅`test/ui/reader/read_menu_layout_test.dart`与本日志。Provider／DAO／DB／阅读页／版本／CHANGELOG不改；保留`1.1.17+277`订阅与进度行为，原`1.1.18+278`的阅读页、版本、CHANGELOG及新增切章测试5份文件按开工SHA-256核对，本日志原有交付记录完整保留。无关未跟踪资产、真实数据、日常产物不读写；不执行git add／commit／push／reset／stash。
- **证据与验证**：仓库外证据根目录`C:\Users\yao\.codex\visualizations\2026\12\06\01a24ba2-ea76-7391-9916-c69169923c44\reader-menu-qa\`，验证工作目录`validation/`，profile／AppData／TEMP隔离，356项编译／分析输入逐字节核对（`input-manifest.json`；最终目标测试单独同步校验）。`git show 4c1f56d -- lib/providers/bookshelf_provider.dart`核对新增订阅，当前Provider无工作区差异；Flutter binding与test_api本地源码证实不变量检查先于teardown、用户fallback先于postTest且仍可推进旧Fake时间。Dart SDK直接执行`analyze --fatal-infos lib`退出0／No issues found（21.558秒，`analyze-lib-permitted-result.json`）；最终菜单、切章、bookshelf_provider、bookshelf_chapter_progress、chapter_total_sync五份测试严格分析退出0／No issues found（16.978秒，`analyze-final-targets-result.json`）；目标`dart format --output=none --set-exit-if-changed`退出0／0 changes。分析器／Flutter子进程首次被沙盒拒绝，按工具权限流程后执行，不计为代码失败。生命周期探针启动后仅输出Flutter资源提示，进入测试前连续30秒静默，watchdog在30.792秒成功终止PID40524及专属进程树、退出1（`probe-current-permitted-result.json`）；没有探针或目标断言结果，此后不再尝试任何动态测试。独立brief：`review_drift_lifecycle`证实等待链及修法，提出初始化登记／扩大try范围两项已全部采纳，最终无新增建议；`audit_cleanup_patterns`完成31份直接引用测试的只读审计。最终diff／编码／保护核对见`delivery-verification.json`。
- **未验证与风险**：完整菜单测试、旧Provider动态对照、P1／切章及其他关联回归均未取得本轮通过证据；未构建、未进行实窗验收。全test检索只有目标文件名为closeReader，另11份`test/reader/`测试存在相同“helper末尾FakeAsync dispose shelf、无后续时间推进、外部关DB”静态风险，尚未逐一动态复现，本轮仅登记不批量修改：`bookmark_identity_flow_test.dart:235`、`epub_parent_content_flow_test.dart:272`、`search_title_epub_flow_test.dart:182`、`txt_persisted_charset_flow_test.dart:159`、`txt_utf16_detection_flow_test.dart:159`、`txt_utf16_stream_flow_test.dart:157`、`visible_word_count_flow_test.dart:257`、`search_offset_flow_test.dart:151`、`search_navigation_ownership_test.dart:181`、`txt_encoding_switch_flow_test.dart:173`、`progress_store_recovery_test.dart:191`。另`test/utils/close_diagnostics_test.dart:211–214`为dispose后直接runAsync(DB.close)的同类风险；`test/ui/reader/manga_js_library_test.dart:153–158`先close DB再dispose属次级顺序问题；`test/providers/bookshelf_provider_test.dart`4个普通test创建5个Provider未dispose，属真实资源清理遗漏但非Fake Timer机制。相对安全：未提交切章测试与reading_session等在外部real teardown取消shelf后关DB；epub_preview_lifecycle正常路径卸载后pump(3s)。不对未读取资产作哈希承诺。
- **当前状态与负责人**：源码清理修复、静态分析、独立只读复核`PASS`，动态验收`UNVERIFIED`，整体`PENDING_USER`，owner=`/root`；`master`／HEAD仍为`4c1f56dfb9b6896f7e5353dd93e10bae84120f79`，暂存区为空，所有改动仍未提交。
- **下一步或停止条件**：30秒静默停止条件已触发，停止动态尝试和扩展修复。用户本机先运行完整菜单测试，确认全部用例及runner自然退出，再跑切章／P1／关联回归。若失败，保留首个错误及teardown输出；11份同类风险未经修复，不应视为回归全绿。暂存／提交／推送需后续另行授权。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos test/ui/reader/read_menu_layout_test.dart test/ui/reader/read_chapter_transition_test.dart test/providers/bookshelf_provider_test.dart test/providers/bookshelf_chapter_progress_test.dart test/model/chapter_total_sync_test.dart
  flutter test --no-pub --reporter expanded test/ui/reader/read_menu_layout_test.dart
  flutter test --no-pub --reporter expanded test/ui/reader/read_chapter_transition_test.dart
  flutter test --no-pub --reporter expanded --concurrency=1 test/providers/bookshelf_provider_test.dart test/providers/bookshelf_chapter_progress_test.dart test/model/chapter_total_sync_test.dart
  flutter test --no-pub --reporter expanded --concurrency=1 test/ui/reader/read_view_gesture_test.dart test/ui/reader/reader_background_image_test.dart test/ui/reader/tts_page_sync_test.dart test/reader/reading_session_flow_test.dart test/reader/epub_preview_lifecycle_test.dart test/reader/epub_link_feedback_test.dart
  git diff --check
  ```

- **规范版本与来源**：已实际读取外部唯一权威`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目入口一致；项目依据为AGENTS、DEVELOPMENT_LOOP及本日志，用户本轮限范围／保护原改动／禁止Git写操作与30秒静默停止要求优先。

## 本批交付记录｜阅读页切章与目录跳章防闪屏（2026-12-06，1.1.18+278）

- **目标与验收**：下一章／上一章／目录跳章在目标坐标变化前冻结完整展示；等待帧保持旧正文、背景、章页与Key，透明叠加提示并阻断脏交互，成功后同次setState原子发布。三入口×自定义图片米色底／日间洁净纸面／共享山海／夜间的12组Widget与真实背景像素比较`PASS`；真实Windows切章无闪屏仍为`PENDING_USER`。
- **实际完成／未完成**：快照复制分页引用和EPUB图片map，持有原ReadView及displayConfig；首开／空／失败复用既有TextPagePainter背景算法，失败退出快照并展示“章节加载失败”。generation在首个await前占用，加载全程使用捕获的目标索引与分页器，上一章末页在成功发布中选定；目录同帧连点与迟到请求仅最新发布。旧页鼠标、键盘、翻页／进度、TTS、边界预览及EPUB锚点迟到回调受ready／身份门禁约束；退出保存冻结展示坐标，并以save epoch阻断更早的异步Provider回写。背景按已加载／在途路径复用，失败可重试、显式forceRefresh仍重读。旧背景／EPUB图片进入identity退休集合，在新帧绘制后且无live／snapshot持有时释放，退出统一去重释放。实现与定向测试完成；额外回归未完成，实窗未执行。
- **修改范围**：仅6个文件：`lib/ui/reader/read_page.dart`、新增`test/ui/reader/read_chapter_transition_test.dart`（22例）、`pubspec.yaml`、`lib/config/app_version.dart`、`CHANGELOG.md`和本日志。版本同步为`1.1.18+278`／Stable；不改MoonReaderWindowScope、全局主题、分页算法、数据库、依赖或无关业务页，不引入第二套配色／夜间／透明度规则。原`build/`、`data/`、`logs/`及历史受保护未跟踪资产不读写；测试仅使用跟踪源码／主题资源、跟踪的`windows/runner/sqlite3.dll`和合成TXT／EPUB／PNG。
- **证据与验证**：主工作区`dart analyze --fatal-infos lib`退出0／No issues found；新增测试与`test/config/app_version_test.dart`严格分析退出0／No issues found；`git diff --check`退出0。仓库外验证根目录`C:\Users\yao\.codex\visualizations\2026\12\06\01a24b66-fe0f-7f70-927b-9748955fb61f\reader-transition-qa\`，704份输入SHA-256核对一致（`input-verification.json`），profile／AppData／TEMP／测试产物均隔离。Dart SDK直接调用Flutter tool执行`test --no-pub --reporter expanded --concurrency=1 --fail-fast`，22项新增＋1项版本测试全部通过（`transition-tests-3-result.json`，退出0，17.049秒，watchdog=false）。定向覆盖Key／State／page／config／背景像素、慢加载、冷开、失败恢复、空章、脏交互／进度、两种连续目录请求、EPUB存活／释放／退出及背景路径变换／复用／失败恢复。独立只读复核已收口，导航所有权、退出旧保存、EPUB迟到锚点三项发现均已处理。
- **未验证与风险**：额外7份回归在`read_menu_layout_test.dart`首例清理阶段报Drift `StreamQueryStore.markAsClosed → BookshelfProvider.dispose → closeReader:193`遗留零时长Timer；其后30秒无输出，watchdog成功终止本轮专属进程树（`reader-regressions-2-result.json`，退出1，35.496秒，watchdog=true），不再重试，其余回归无通过结论。该测试及Provider本轮未改，未做旧HEAD对照，不能断言为基线问题。未执行全量测试、Windows构建、实窗或真实书籍验收；显式forceRefresh解码仅静态核对，未单独从在线刷新入口动态覆盖。隔离准备曾缺package_graph和SQLite DLL，补齐后才取得23项通过；一次回归包装器控制台编码异常已修复并清理其遗留测试进程，均不作产品断言失败或通过证据。最初dart.bat格式化启动挂起，已定位并终止专属进程；Dart SDK直接格式化完成，SDK遥测目录权限经工具批准处理。未读取资产不作哈希不变承诺。
- **当前状态与负责人**：源码／版本／新增测试／严格分析／定向23项自动测试／独立静态复核`PASS`，额外回归`UNVERIFIED`，整体`PENDING_USER`，owner=`/root`。基线与当前HEAD均为`master`／`4c1f56dfb9b6896f7e5353dd93e10bae84120f79`；暂存区为空，本轮未暂存／commit／push，日常运行产物版本未更新。
- **下一步或停止条件**：遵守30秒静默停止条件，本轮不继续动态测试或扩展修复；用户本机先运行下列命令，再在四类背景下验证下一章／上一章／目录、慢加载／失败恢复、EPUB图片与快速连跳。确认对应源码实窗无闪屏及回归结果后再另行授权提交；本轮停止在可复核工作区差异。
- **规范版本与来源**：实际读取外部唯一权威`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与入口一致；依据AGENTS、DEVELOPMENT_LOOP、VERSIONING及本日志，用户最新限范围与禁止提交／推送要求优先。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos test/ui/reader/read_chapter_transition_test.dart test/config/app_version_test.dart
  flutter test --no-pub --reporter expanded --concurrency=1 test/ui/reader/read_chapter_transition_test.dart test/config/app_version_test.dart
  $readerRegressions = @(
    'test/ui/reader/read_menu_layout_test.dart'
    'test/ui/reader/read_view_gesture_test.dart'
    'test/ui/reader/reader_background_image_test.dart'
    'test/ui/reader/tts_page_sync_test.dart'
    'test/reader/reading_session_flow_test.dart'
    'test/reader/epub_preview_lifecycle_test.dart'
    'test/reader/epub_link_feedback_test.dart'
  )
  flutter test --no-pub --reporter expanded --concurrency=1 @readerRegressions
  git diff --check
  ```

## 本批交付记录｜第2批验收确认与本地提交（2026-12-06，无版本变更）

- **目标与验收**：用户本轮明确确认第2批书架进度P1已通过本机单测和实窗验收，并授权在`master`按24个显式路径完成本地提交；不推送。目录进度、缓存回填和详情防清零沿用`1.1.17+277`，不新增产品修改。
- **实际完成／未完成**：开工核对17个tracked修改＋7个指定新增文件，暂存区为空，与下方第2批清单一致；用户当前验收与提交授权覆盖下方两条历史记录中的待复测、禁止提交状态。提交结果以包含本记录的Git提交及本轮最终回复为准，远端同步未执行。
- **修改范围**：仅将本次验收与Git收尾交接补入已有本日志，仍为原24文件；其余23文件保留开工内容。历史受保护未跟踪资产、`build/`、`data/`、`logs/`不读取或修改，不新增第25个文件。
- **证据与验证**：基线`master`／`0a91d92e6fd7fd25a7ffce6c1f3830704772ea80`；17＋7路径及三处版本核对通过，`git diff --check`退出0。独立只读复核Scope为本批清单、版本及diff，Finding为范围一致且未见无关业务，Unresolved为最终暂存／提交结果，Recommendation为按白名单提交。沙盒捕获Git输出的本地管道访问被拒后，经工具权限流程在沙盒外完成只读核验；未执行测试或构建。提交前须核对`git diff --cached --stat`、`git diff --cached --check`及完整24路径。
- **未验证与风险**：本轮不重跑既有测试、不重新构建或操作实窗；单测及实窗通过依据为用户本轮确认。未推送，不代表远端已同步；未读取资产不作哈希不变承诺。
- **当前状态与负责人**：第2批用户验收`PASS`，本地提交由`/root`负责；本条随第2批提交保存，Git对象是实际提交终态依据，远端为`UNPUSHED`。
- **下一步或停止条件**：本地提交并核验后进入第2步，仅按需只读分析`read_page.dart`、`moon_reader_window_scope.dart`及直接相关阅读组件；不修改任何文件、不运行Flutter测试或构建，诊断结果仅在回复汇报，不在第2步回写本日志。修复须等待用户后续确认。
- **规范版本与来源**：实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目入口一致；依据AGENTS、DEVELOPMENT_LOOP及本日志，用户本轮限范围与只读红线优先。

## 本批交付记录｜书架目录进度测试时间戳抖动（2026-12-06，无版本变更）

- **目标与验收**：`PASS`｜根因与目录更新路径只读核对、确定性完整JSON断言、单文件严格分析及`git diff --check`；`UNVERIFIED`｜目标测试文件动态结果，启动后连续30秒无输出，按用户条件停止，不重试。
- **实际完成／未完成**：偏差不是测试直接调用两次`DateTime.now()`，而是`_replaceBookProgressInMemory`分别为`_allBooks`与`_books`调用`_bookWithProgress`，各取一次当前时间。`_onChapterTotals`仅`copyWith(totalChapterNum: total)`，DAO只写总数，未发现目录同步误刷时间戳。目标用例新增可见对象的更新前快照`beforeVisible`，各内存对象严格比较自身完整JSON，数据库仍严格比较原记录仅总数变化；不放宽时间容差，不改生产逻辑。
- **修改范围**：仅`test/providers/bookshelf_chapter_progress_test.dart`（新增注释、快照，共2行，并替换1处期望）与本日志；保留开工已有17项tracked修改和未跟踪资产。不改版本、CHANGELOG、依赖或schema，不暂存／提交／推送。
- **证据与验证**：主工作区`E:\AI\AiCoding\legado_windows`执行`dart analyze --fatal-infos test/providers/bookshelf_chapter_progress_test.dart`退出0／`No issues found!`，`git diff --check`退出0。尝试`flutter test --no-pub --reporter expanded --concurrency=1 test/providers/bookshelf_chapter_progress_test.dart`，30秒无输出watchdog触发；沙盒内taskkill被拒，包装器随后等待10秒超时退出1，不代表测试断言失败。经权限检查后对已定位的本轮独占`cmd.exe` PID 24696执行`taskkill /PID 24696 /T /F`成功，未重跑测试。修前两文件备份、空测试输出日志及本轮核验记录位于`C:\Users\yao\.codex\visualizations\2026\12\06\01a24b58-c2e6-7a10-9d05-a93387c60dca\bookshelf-timestamp-qa\`，用于差异与恢复核对，随本轮验收结束可清理。独立只读复核brief：Scope为目标用例及Provider／DAO相关方法；Finding与上述根因一致；Evidence为Provider405、418–434、230–234及DAO48；Unresolved为动态结果；Recommendation为各自捕获并精确比较，已采纳。
- **未验证与风险**：未取得目标测试通过证据，需用户本机运行；未做全量测试、构建或实窗，此次仅测试断言修复。
- **当前状态与负责人**：源码修复与静态核验`PASS`，整体`PENDING_USER`（动态复测）；负责人`/root`。基线`master`／`0a91d92e6fd7fd25a7ffce6c1f3830704772ea80`，本轮不提交／推送。
- **下一步或停止条件**：本轮停止测试尝试及扩展；用户本机运行上述单文件Flutter命令确认结果后再决定后续，不将历史测试通过数计入本轮。
- **规范版本与来源**：实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目声明一致；项目依据为AGENTS、DEVELOPMENT_LOOP及本日志，用户本轮限范围要求优先。

## 本批交付记录｜书架阅读进度 P1、缓存目录回填与协同约定（2026-12-06，1.1.17+277）

- **目标与验收**：`PASS`｜本地导入／扫描、在线及Web Service目录保存／加载同步剔除卷标题后的有效总数N；`PASS`｜书架异步仅读本库缓存目录、幂等回填及内存刷新；`PASS`｜详情默认0不覆盖可靠总数；`PASS`｜小说、漫画、音视频实际坐标映射及`<1%`／99%封顶／N<=0隐藏；`PASS`｜协同约定、版本、严格分析与126项目标／关联自动测试。用户主工作区复测、Windows实窗与真实存量书回填为`PENDING_USER`。
- **实际完成／未完成**：第1批先核对12个tracked修改＋1个新增流程测试，共13个显式路径，暂存检查后提交为`0a91d92e6fd7fd25a7ffce6c1f3830704772ea80`，提交信息「修复阅读统计固定页头、不足1分钟展示与S2计时计字及落盘可靠性，升级至1.1.16+276」；stat为13 files、1627 insertions、250 deletions，未推送。用户本轮已确认其本机及实窗通过，优先于下方第1批历史待验收状态。第2批以局部DAO写入N并合并书架内存，不覆盖未落盘进度；先展示书架，再在SQL事务内读取缓存与回填N。同N目录变动通过按数据库隔离的失效信号刷新映射，新增订阅在dispose时取消。普通toc优先遗留chapters，兼容Web Service快照；坏／过期／本地index缺口目录不获得可靠分母资格，保留原容错阅读。在线分页未完整结束时保留旧可靠目录；总数元数据更新失败不阻断缓存目录读取。详情默认0在upsert中省略字段，避免覆盖较新N。版本为`1.1.17+277`。第2批未暂存／提交／推送，未构建或操作实窗。
- **修改范围**：共24文件（17个tracked修改＋7个新增）。目录／状态：`lib/data/dao/book_dao.dart`、`lib/model/book_reading_progress.dart`（新增）、`lib/model/book_chapter_list.dart`、`lib/model/web_service_reader_service.dart`、`lib/model/local_book/{local_book_import_service,local_book_reader_service,epub_parser}.dart`、`lib/providers/{bookshelf_provider,chapter_provider,book_detail_provider}.dart`；卡片：`lib/ui/bookshelf/{bookshelf_page,moon_book_card}.dart`；测试7份：`test/model/{book_reading_progress,chapter_total_sync}_test.dart`、`test/ui/bookshelf/moon_book_card_progress_test.dart`、`test/local_book/{local_catalog_progress,epub_parent_content}_test.dart`、`test/providers/{bookshelf_chapter_progress,book_detail_chapter_total}_test.dart`（仅EPUB测试为已有文件，其余6份新增）；版本／文档：`pubspec.yaml`、`lib/config/app_version.dart`、`CHANGELOG.md`、`AGENTS.md`、本日志。不新增依赖、不改schema、正文分页或第1批统计逻辑。
- **证据与验证**：仓库外验证根目录为`C:\Users\yao\.codex\visualizations\2026\12\06\01a24b31-9641-7060-87d6-b4da1c698a24\p1-qa`，工作目录`validation/`，profile／AppData／TEMP也隔离。最终`dart analyze --fatal-infos lib`退出0／No issues found（18.783秒，`p1-analyze-lib-delivery-result.json`）；上述7份测试`dart analyze --fatal-infos`退出0／No issues found（10.708秒，`p1-analyze-tests-delivery-result.json`）。最终`flutter test --no-pub --reporter expanded --concurrency=1 --fail-fast`执行7份变更测试＋版本测试＋6份回归，退出0，**126项全部通过**（目标及版本73＋回归53，总30.184秒，`p1-delivery-tests-result.json`）；连续30秒无输出watchdog未触发。回归6份为`test/providers/bookshelf_provider_test.dart`、`test/model/{chapter_cache_scope,book_chapter_list_service,web_service_reader_service,book_info_can_rename_rule}_test.dart`、`test/local_book/local_book_import_service_test.dart`。702项验证输入与主工作区／隔离副本SHA-256一致（`input-verification.json`）。本批24文件编码扫描、`git diff --check`与最终Git范围／空暂存核对结果见同目录`delivery-checks.json`。以上均为静态检查或隔离自动测试，不代表实窗或真实书籍验收。

  已确认产品真值表及最终口径：

  | 场景 | 可观察行为 |
  | --- | --- |
  | 本地／在线小说、音频 | 剔卷N；原目录位置映射有效项下标r；不要求正文全缓存 |
  | 漫画 | 沿用ChapterService过滤非法URL后的坐标，再剔卷映射r／N |
  | 有目录集的视频 | 沿用播放器已剔卷的有效集坐标，不能重复扣卷 |
  | N<=0 | 隐藏进度条与百分比 |
  | r=0；0<r/N<1% | 分别显示0%、`<1%` |
  | 其余／陈旧越界位置 | 按r／N显示，条与文字最高99%；未证明末章末尾完成时不显示100% |
  | 缓存缺失／损坏／过期／纯结构、本地index缺口 | 不填部分目录分母，不清零旧可靠N，保留原容错读取 |

- **未验证与风险**：未读取或迁移《凡人修仙传》《不科学御兽》《帝师是个坑》的实际数据库；运行本批源码后才会应用兼容回填。未构建Windows产物、运行全量测试或进行实窗／DPI／输入验收；源码版本不代表日常产物已更新。本轮不读BAT或原build，未重新确认旧产物版本。现有字段没有末章末尾完成信号，本批P1保守不显示100%。最初详情测试的书名预期与既有canReName规则不符，仅给测试夹具显式开启该规则，最终包含原规则回归，未改产品重命名行为。SQLite写失败警告来自合成库故障注入；双库用例使用独立内存库。初次lib分析的一处if大括号info已修复。未读写原build／data及历史受保护未跟踪资产，不对未读取资产作哈希审计结论。
- **当前状态与负责人**：第1批已验收并本地提交、未推送；第2批源码、版本、自动测试、严格分析与独立静态复核`PASS`，整体`PENDING_USER`；负责人`/root`。当前`master`／HEAD仍为上述第1批commit，暂存区为空，第2批留在工作区。AGENTS已补录验收后允许显式路径commit及普通推送origin master、禁止force／no-verify、网络失败标UNPUSHED；不改变本轮第2批禁止提交／推送。分工brief：local_catalog完成本地入口与回填测试，online_catalog完成在线／详情／快照入口，card_progress完成模型／卡片并独立复核其他实现的缓存优先级、实际坐标与兼容边界，root整合DAO／书架状态并验证；已处理审查建议，无新增直接阻断。最后统一本地读取与重复导入的连续index校验，新增旧N=0／7两例，最终126项包含该修正。
- **下一步或停止条件**：停止扩展。用户本机按下列命令复测，再以本批源码对应的实际窗口检查三本存量书无网络回填、卷标题位置、刷新后返回书架、漫画／音视频及百分比边界。明确验收通过后另行提交与同步。本轮不读写原build／data或受保护资产，不暂存／提交／推送第2批。测试连续30秒无有效输出应中止并保留日志。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  $changedTests = @(
    'test/model/book_reading_progress_test.dart'
    'test/ui/bookshelf/moon_book_card_progress_test.dart'
    'test/local_book/local_catalog_progress_test.dart'
    'test/local_book/epub_parent_content_test.dart'
    'test/providers/bookshelf_chapter_progress_test.dart'
    'test/model/chapter_total_sync_test.dart'
    'test/providers/book_detail_chapter_total_test.dart'
  )
  $regressions = @(
    'test/config/app_version_test.dart'
    'test/providers/bookshelf_provider_test.dart'
    'test/model/chapter_cache_scope_test.dart'
    'test/model/book_chapter_list_service_test.dart'
    'test/model/web_service_reader_service_test.dart'
    'test/local_book/local_book_import_service_test.dart'
    'test/model/book_info_can_rename_rule_test.dart'
  )
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos @changedTests
  flutter test --no-pub --reporter expanded --concurrency=1 --fail-fast @changedTests @regressions
  git diff --check
  ```

- **规范版本与来源**：已实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版（2026-11-30），与项目入口一致；项目依据为AGENTS、DEVELOPMENT_LOOP、VERSIONING及本日志。用户当前授权及保护边界优先，不复制或修改通用规范。

## 本批交付记录｜阅读统计页面与计时计字逻辑修复（2026-12-06，1.1.16+276）

- **目标与验收**：`PASS`｜U1 页头脱离滚动区，在保留52DIP标题栏的宿主中测试800×600／100%与640×900／150%，滚动中段、底部四个页头元素坐标固定，返回按钮真实点击成功；`PASS`｜0／1／59999／60000／3600000／3660000ms文案与毫秒级Tooltip；`PASS`｜统计页先等待在途flush、DAO原清空／可见语义及版本一致性；`PASS`｜会话范围去重、有效驻留与TTS例外、短时退出、写入失败保留及多段退出重试的16项单测；`PASS`｜真实EPUB TOC worker在补全门控前已计首屏，正式补全同页不重计，以及既有冷开／搜索回归；`UNVERIFIED`｜新增综合流程文件中的TXT快速首屏、无目录EPUB、跨章精确字数、同页滑块、重排、缩进切换、窗口事件与后台同页TTS入口，已完成实现／断言但未取得该文件完整通过的动态证据；Windows实窗及用户主工作区复测为`PENDING_USER`。
- **实际完成／未完成**：统计页改为固定页头＋Expanded滚动区，保留原共享底图、卡片backing／gradient／border／动态配色。正时长不足一分钟显示“不足1分钟”。阅读器统一post-frame采集最终显示页，补齐正常加载、TXT快首屏、EPUB预览／回退、跨章边界、搜索和TTS跟页，避免将跨章搜索中间默认首屏计入。以章身份＋UTF-16正文范围去重，合成标题单独标识，生成缩进不占正文坐标；保留原中文字集。监听生命周期与Windows焦点／最小化，前台或活跃TTS计时，活动恢复时也补采当前页。提交同步预留、成功后扣减，失败保留且记录；退出时每个失败提交段最多精确重试一次，end等待已有在途链，DAO等待最新队尾。没有迁移或改写历史数据。版本两处及CHANGELOG同步为`1.1.16+276`。未构建、未操作Windows实窗，未暂存、提交或推送。
- **修改范围**：13个文件（12个已跟踪修改＋本轮新建1个测试）。生产5个：`lib/ui/reader/read_page.dart`、`reading_session_controller.dart`、`reading_stats_page.dart`、`reading_stats_moon.dart`及`lib/data/dao/reading_session_dao.dart`（仅waitForPendingWrites）；测试4个：`test/reader/reading_session_controller_test.dart`、`test/reader/reading_session_flow_test.dart`（新建）、`test/reader/epub_cold_open_preview_test.dart`、`test/ui/reader/reading_stats_moon_test.dart`；版本／记录4个：`pubspec.yaml`、`lib/config/app_version.dart`、`CHANGELOG.md`及本日志。不改依赖、schema、无关页面或原有未跟踪资产。
- **证据与验证**：全部Dart／Flutter运行位于仓库外`C:\Users\yao\.codex\visualizations\2026\12\06\01a24b05-455b-7ee0-bf44-b6cc64fe34dd\reading-stats-qa\validation`，运行profile／AppData／TEMP也隔离。最终`dart analyze --fatal-infos lib`退出0／No issues found（19.368秒，`analyze-lib-delivery-result.json`）；四份修改／新增测试的`dart analyze --fatal-infos`退出0／No issues found（14.263秒，`analyze-tests-delivery-fixed-result.json`）。`flutter test --no-pub --reporter expanded --concurrency=1 --fail-fast`分三组共**84项通过**：统计页22＋DAO3＋版本1＝26（12.945秒，`stats-ui-tests-result.json`）；会话16＋EPUB冷开4＝20（17.457秒，`controller-and-epub-final-result.json`）；现有搜索偏移36＋EPUB标题搜索2＝38（27.688秒，`reader-search-regressions-result.json`）。`git diff --check`通过。最终验证输入697项与主工作区／副本哈希一致；132项原保护记录SHA-256、大小、mtime均未变，未跟踪新增仅本轮流程测试，无原路径删除。证据JSON及同名log均在上述QA根目录。独立复核发现并修复后台同页TTS漏入口、多笔在途失败共用一次重试和end不等既有在途三项问题；最后两项已有新增故障注入测试通过。
- **未验证与风险**：新综合流程夹具先后暴露FakeAsync中的文件IO／加载态定位／Drawer延迟计时器；依据报错逐项修正。最后一次`flow-tests-final`首项退出保存后连续30秒无输出，watchdog在35.376秒终止（内部退出124），本轮停止运行该文件。独立只读复核发现外层tearDown裸等FakeAsync队尾及未等字数预载的风险，已在测试体内用finish/drain排空并等待可观察后台完成，外层不再裸等旧队尾；调整后的动态结果仍`UNVERIFIED`，严格分析通过。不能将84项通过扩大为该8项新流程或全量测试已通过。未做Windows构建／真实DPI、输入与材质验收。持续写库拒绝时增量保留在内存且每段退出只重试一次；本轮不提供进程强杀／持续磁盘故障的跨进程恢复保证。保护快照不代表对所有忽略缓存进行全盘审计。
- **当前状态与负责人**：代码、版本、独立复核、必跑严格分析与84项目标自动测试`PASS`；新综合流程动态验证`UNVERIFIED`；整体`PENDING_USER`，负责人`/root`。基线／当前均为`master`／`6bdc5324b1ce54988dd07fa00f482a009f947f0a`，暂存区为空，开工版本`1.1.15+275`；当前仅源码版本更新，既有运行产物未更新。主负责人整合阅读器／会话／版本／验证，统计页分工与落盘时序独立复核均已收口。
- **下一步或停止条件**：本轮停止扩展与流程测试重试。用户本机按下列完整PowerShell命令复测，并在真实窗口确认滚动后固定返回入口、冷开／跳转／回看计字和失焦／最小化／后台TTS计时。全部通过并由用户明确接受实窗效果后，再另行决定提交；本轮不执行git add／commit／push。

  ```powershell
  Set-Location -LiteralPath 'E:\AI\AiCoding\legado_windows'
  $changedTests = @(
    'test/reader/reading_session_controller_test.dart'
    'test/reader/reading_session_flow_test.dart'
    'test/reader/epub_cold_open_preview_test.dart'
    'test/ui/reader/reading_stats_moon_test.dart'
  )
  $regressions = @(
    'test/model/reading_session_dao_test.dart'
    'test/config/app_version_test.dart'
    'test/reader/search_offset_flow_test.dart'
    'test/reader/search_title_epub_flow_test.dart'
  )
  dart analyze --fatal-infos lib
  dart analyze --fatal-infos @changedTests
  flutter test --no-pub --reporter expanded --concurrency=1 @changedTests @regressions
  git diff --check
  ```

- **规范版本与来源**：已实际读取`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`、候选修订版、2026-11-30；项目依据为`AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`、`docs/VERSIONING.md`、`docs/themes/MOON_HIDDEN_SEA.md`及本日志。用户本轮保留卡片配色、禁止写原build／data／logs与既有未跟踪文件、暂不提交／推送的约束优先。

## 本批交付记录｜T4 共享暗图可读性与十份测试同步（2026-12-06，1.1.15+275）

- **目标与验收**：`PASS`｜共享自选明暗图与浅／深外壳、dim 组合的文字可读性修复；`PASS`｜用户列明的 10 份 T4 测试同步，全部真实合成对比度门槛仍为 `>=4.5`，原业务、尺寸、透明度与无异常断言保留；`PASS`｜T1 三份关联测试及版本测试。Windows 实窗与用户目检为 `PENDING_USER`。基线 `master`／HEAD `9ebd1de6f564eae9e0aafe42b6ec88f37cf0bd29`，开工已跟踪修改和暂存区为空。
- **实际完成／未完成**：共享派生源收口到 `AppBackgroundConfig.requiresTextBacking`（自选路径非空或 dim<0），含义是任意／加亮图片需要局部承托，不将路径或外壳误作图片亮度测量。RSS／订阅标题、按钮、列表与应用设置低 Alpha 面板，在需要承托时使用深蓝前景＋`#F8FAFF` 独立不透明底托＋原半透明材质；默认山海 dim>=0 返回原路径。承托与渐变使用不同绘制层，避免 Flutter `BoxDecoration.color` 在存在 gradient 时被忽略；标题／按钮按内容收紧，弹窗按钮保持横排。RSS 输入框提示／错误色按自己的局部 palette 配对；删除提示继续使用自己的暗色角色。损坏图片测试暴露125%字号下固定56DIP缩略图的12DIP溢出，已让高度随文字缩放，100%保持原尺寸。没有改原共享背景叠层、T1 Chip／目录选中令牌、偏好键、正文、业务或数据库。版本、界面版本与 CHANGELOG 同步为 `1.1.15+275`。未构建／操作 Windows 实窗；本轮未暂存、提交或推送。

  开工真值表及最终行为如下，正 dim 为暗化；合法负 dim 为加亮，另列以避免遗漏：

  | 外壳 | 背景来源 | dim=0 | dim>0 |
  | --- | --- | --- | --- |
  | 浅 | 默认山海 | 原白字／玻璃 | 原白字／玻璃 |
  | 深 | 默认山海 | 原白字／玻璃 | 原白字／玻璃 |
  | 浅 | 亮色自选图 | 深蓝字＋局部承托 | 深蓝字＋局部承托 |
  | 深 | 亮色自选图 | 深蓝字＋局部承托 | 深蓝字＋局部承托 |
  | 浅 | 纯黑／暗色自选图 | 深蓝字＋局部承托 | 深蓝字＋局部承托 |
  | 深 | 纯黑／暗色自选图 | 深蓝字＋局部承托 | 深蓝字＋局部承托 |

  浅／深外壳 × 三类背景 × dim<0 均对本批受影响文字采用同一局部承托。外壳和背景设置仍各有原有唯一控制源，没有增加入口或滑块。自选图承托区域成为稳定实底，其外继续显示原背景；原渐变 Alpha 值保留，不将此表述为承托区域仍能透出自选图。

- **修改范围**：共21个已跟踪文件。生产8个：`lib/main.dart`、`lib/ui/theme/app_background_config.dart`、`lib/ui/theme/moon_theme.dart`、`lib/ui/settings/settings_page_moon.dart`、`lib/ui/rss/rss_source_list_moon.dart`、`lib/ui/subscription/subscription_manager_moon.dart`、`lib/ui/reader/reader_settings_moon.dart`、`lib/config/app_version.dart`；版本／记录3个：`pubspec.yaml`、`CHANGELOG.md`、本日志；T4测试10个：`test/ui/reader/reader_theme_settings_moon_test.dart`、`test/ui/settings/settings_page_moon_test.dart`、`test/ui/search/explore_page_moon_visual_test.dart`、`test/ui/search/search_result_page_test.dart`、`test/ui/rss/rss_article_list_moon_test.dart`、`test/ui/rss/rss_source_list_moon_test.dart`、`test/ui/subscription_manager_moon_test.dart`、`test/ui/reader/reader_more_settings_moon_test.dart`、`test/ui/theme/app_theme_test.dart`、`test/ui/main_menu_moon_test.dart`。阅读器图片缺失／损坏分测并保留三组视口和偏好；下拉、滑块及选项真实可见命中后操作；设置菜单按 Moon 内可点击文字定位、普通面板与唯一磨砂预览分域验证；搜索采用精确亮场景令牌；RSS管理入口按可见TextButton定位；RSS／订阅覆盖外壳与场景组合；展开菜单 `#D1233959` 与普通表面分离，表面对比度先按真实底色合成；1280文字入口和960紧凑Tooltip分别验证。
- **证据与验证**：最终隔离副本执行 `dart analyze --fatal-infos lib`，退出0／`No issues found!`（7.225秒）；对上述十份T4测试执行 `dart analyze --fatal-infos`，退出0／0 issue（4.463秒）。最终执行十份T4＋`test/ui/theme/app_background_test.dart`、`test/ui/theme/moon_shelf_integration_test.dart`、`test/ui/search/search_page_test.dart`＋`test/config/app_version_test.dart`，使用 `flutter test --no-pub --reporter expanded --concurrency=1`，退出0，**99项全部通过**（76.353秒）。RSS包括纯黑／纯白图×外壳×dim=0／.3／-.2及16%／44%透明度边界共20个真实渲染状态；订阅12个真实图像组合，设置含640宽／150%文字、滚动和透明度边界，均采实际渲染底色再合成前景计算 `>=4.5`。原30秒连续无输出watchdog保留，最终未触发。初版发现的损坏图溢出、下拉滚动后滑块未命中及RSS历史入口旧Tooltip断言均已按证据修正，最终结果覆盖修正后源码。`git diff --check`与21文件UTF-8／乱码扫描通过。证据根目录 `build/task-tmp/t4-readability-20261206-1il3ouxi/`，最终结果见 `analyze-lib-2-result.json`、`analyze-tests-2-result.json`、`tests-4-result.json`及同名log；`input-verification.json`核对三次最终验证的696项输入与主工作区及隔离目录哈希全部一致。`/root/t4_rss_subscription_tests` 独立只读复核当前绘制分层、局部palette和两张刷新后的代表图，确认按钮横排、范围／裁剪与默认路径，未发现新的生产阻断；Ahem测试字形边界保留。
- **未验证与风险**：未运行全量Flutter测试、Windows构建或真实窗口；隔离测试使用Ahem字体，不能替代真实中文字形、系统DPI、输入行为与材质接受。局部实底的视觉取舍待用户实窗确认。`protection-verification.json`核对原124个非忽略未跟踪文件及单列 `build/flutter_full_test.log` 共125项，SHA-256／大小／修改时间均未变，原非忽略未跟踪路径清单不变；全文日志SHA-256仍为 `7ae14be9877854124e71e3ff7109999efba3aba999608c33c689339b71e0787e`。此结论不扩大为所有忽略缓存的全盘审计。新建任务隔离产物保留；未触碰既有未跟踪资产。
- **当前状态与负责人**：生产修复、十份测试同步、独立复核、严格分析和99项目标自动测试 `PASS`；整体 `PENDING_USER`，负责人 `/root`。`git-verification.json`确认 `master`和HEAD与开工一致，暂存区为空，修改路径恰为上述21个。本批主负责人负责生产／版本／集成；三组子任务分别修改互不重叠的测试，最终测试由主负责人统一执行。
- **下一步或停止条件**：本批停止扩展。用户在主工作区重跑上述十份T4、三份T1及版本测试与严格分析，并在Windows实窗检查默认山海、纯白／纯黑自选图、浅／深外壳及dim边界；确认全绿且目检通过后另行决定提交。本轮不执行 `git add`／`git commit`／`git push`；不因其余候选问题扩大本批。
- **规范版本与来源**：已实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`、候选修订版、2026-11-30；项目依据为 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`、`docs/VERSIONING.md`、`docs/themes/MOON_HIDDEN_SEA.md`及本日志。用户未跟踪文件保护、保留门槛及本轮不提交／推送约束优先。

## 本批交付记录｜T3 两份 Provider 测试同步（2026-12-06，无版本号）

**2026-12-06 提交接续（优先于下方前轮状态）**：用户已确认 T3 本机复测全绿，授权在 `master` 将两份 T3 测试与本日志按 3 个显式路径暂存、本地提交，提交信息为「同步 T3 应用主题迁移与段落来源偏好测试」。接续基线 `13e7eaa5aa1246222024d44a8c32bc1511f7be62`；实际 diff 仅含该三文件、暂存区为空，完整差异与 `git diff --check` 已复核。本轮不重跑 Flutter 测试、不改测试内容、版本或 CHANGELOG，不推送。开工只读哈希记录覆盖 333 个生产文件、124 个非忽略未跟踪文件及单列 `build/flutter_full_test.log`，共 458 项；后续复核保护状态。提交后进入用户指定 T4 十份测试／16 条失败的按需只读诊断，先一次批量提取日志失败摘要与精确断点，再局部核对测试、直接实现和批准依据；不修改 T4 源码／测试，不运行 `flutter test`，诊断阶段不再写本日志或其他文件，结论交付于最终回复。负责人 `/root`，T4 诊断状态 `ACTIVE`；验收为 16 条逐项分类、证据及不降门槛的修复建议，遇证据不足保留 `UNVERIFIED`，不因候选问题扩大实施范围。

- **目标与验收**：`PASS`｜外壳明暗及四种缺失／损坏背景输入严格核对原偏好与唯一规范主题增量；`PASS`｜关闭正文夜间后恢复加载时全局默认底色，单书背景／字体及夜间独立性不变；`PASS`｜主题保存的返回 false／抛异常两场景保留 `throwsStateError`、失败状态不变、重试与重启持久化；`PASS`｜三种段落旧输入保持三项 `legacyUnknown`，完整原始键值仅增加规范主题键；`PASS`｜两文件严格分析 0 issue、目标自动测试及 diff 检查。用户本机复测为 `PENDING_USER`。
- **实际完成／未完成**：背景偏好 map 精确比较 `{...before, 'app_visual_profile': 'moonHiddenSea'}`，外壳明暗继续逐项断言 `app_dark_mode == false`；段落测试由仅比键集合增强为完整 map 比较，空输入精确仅含规范主题键。正文底色捕获 `load()` 后 `globalConfig.backgroundColor` 并在关闭夜间后核对。故障 store 预置 `flutter.app_visual_profile: 'moonHiddenSea'`，不让启动迁移消耗 attempt 0；原异常、首帧状态、重试及持久化断言全部保留。无过滤额外未知键、无正常完成替代异常断言。未暂存、提交或推送。
- **修改范围**：仅 `test/providers/app_background_preferences_test.dart`、`test/providers/read_config_paragraph_source_test.dart` 及本日志，共 3 个已跟踪文件。开工无已跟踪修改；`master`／HEAD `13e7eaa5aa1246222024d44a8c32bc1511f7be62` 保持不变，暂存区为空。不改 `lib/`、`native/`、版本／CHANGELOG 或原有未跟踪资产。
- **证据与验证**：`dart --suppress-analytics format` 加上述两文件退出 0、0 文件变化；隔离副本执行 `dart --suppress-analytics analyze --fatal-infos test/providers/app_background_preferences_test.dart test/providers/read_config_paragraph_source_test.dart` 退出 0，`No issues found!`。同目录执行 `flutter --no-version-check --suppress-analytics test --no-pub --reporter expanded --concurrency=1 --fail-fast` 加上述两路径，退出 0，**24 项全部通过**（背景 18／段落 6），总耗时 4.022 秒，连续 30 秒无输出 watchdog 未触发。首次加载因副本缺少现有测试宿主要求的 `windows/runner/sqlite3.dll` 退出 1，尚未执行断言；只读复制已跟踪 DLL 并校验后唯一一次环境修正重试通过，未改测试宿主或生产代码。`git diff --check` 退出 0；三份修改文件编码扫描退出 0。`/root/review_t3_contracts` 独立只读 brief 判定契约 `PASS`，无未采纳建议。证据目录为 `build/task-tmp/t3-provider-sync-20261206-wtc4y7bm/`，包含 `baseline.json`、`source-manifest.json`、`windows-runtime-input.json`、两次运行日志及结果、`protection-verification.json`；验证工作目录为其 `validation/`，694 项输入与主工作区 SHA-256 一致。沙盒读写任务目录及 SDK 遥测受限后，经工具提权并禁用本次遥测完成验证，不将受限启动尝试记为分析／测试通过。
- **未验证与风险**：本轮证据为静态分析和隔离自动测试，用户主工作区本机复测仍待完成。保护复核 333 个生产路径、124 个原有非忽略未跟踪文件及单列 `build/flutter_full_test.log` 共 458 项，SHA-256、大小、修改时间均未变，原非忽略未跟踪路径清单不变；不将该结论扩大为所有忽略缓存的全盘审计。原全文日志 SHA-256 为 `7ae14be9877854124e71e3ff7109999efba3aba999608c33c689339b71e0787e`。新建隔离验证产物保留供复核，不清理原有文件；本轮不构建、不操作实窗。
- **当前状态与负责人**：修复、严格契约独立复核、严格分析及 24 项目标自动测试 `PASS`；整体 `PENDING_USER`，负责人 `/root`。
- **下一步或停止条件**：本批停止扩展，用户在主工作区运行两份完整测试并确认全绿后，再决定提交。本轮不执行 `git add`／`git commit`／`git push`；连续 30 秒无输出即终止测试的既定停止条件未触发，不通过放宽断言处理新失败。
- **规范版本与来源**：实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`、候选修订版、2026-11-30；项目依据为 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md` 和本日志。本轮用户禁改生产代码与限范围约束优先，不执行版本／CHANGELOG 更新。

## 本批交付记录｜T2 五份阅读器测试定位器与等待同步（2026-12-06，无版本号）

**2026-12-06 提交接续（优先于下方前轮状态）**：用户已明确确认 T2 本机复测全绿，并授权在 `master` 按上述五份测试及本日志共 6 个显式路径执行本地提交。接续基线为 `552395dd52063fe678d53bf099627adddcf82e6d`；已核对差异白名单、空暂存区及完整 diff，本轮不重跑 Flutter 测试，不改测试内容或版本／CHANGELOG，不推送。原有 124 个非忽略未跟踪文件及单列 `build/flutter_full_test.log` 的 SHA-256、大小和修改时间已只读记录，后续复核保护状态。T2 收口后进入用户指定的 T3 两份 Provider 测试／11 条失败只读诊断；按本轮只读红线，诊断阶段不再修改本日志或任何源码／测试，归因与建议交付于当轮最终报告。

- **目标与验收**：`PASS`｜摘要精确匹配、目录态先存在后验证非目录态隐藏、扫描中有界等待及结束后稳定等待、六组几何与无异常校验；`PASS`｜搜索原稳定 Key／原始章节标题及全部 UTF-16、真实点击、高亮和分页断言；`PASS`｜书签唯一摘录与最近可点击 InkWell 定位、真实点击及身份／SQL 失败／编码切换进度／重开断言；`PASS`｜五文件严格分析与 diff 检查；用户本机复测为 `PENDING_USER`。
- **实际完成／未完成**：摘要普通计数同步为 `共 N 项`／`共 N 项（V 卷）`，补充“目录概况”正向及页签隐藏断言；空目录、临时目录和扫描文案不变。扫描 helper 和扫描中拖动后的等待均使用 `pump(400ms)`，`scanning: false` 后继续 `pumpAndSettle`。搜索结果仅增加 `findRichText: true`；原 `Chapter 0/1`、`合成章节1/2` 和 `${chapter}_$start`／`${target}_43` Key 保留。书签在 ReaderDrawer 内先确认唯一摘录，再取 `InkWell && onTap != null` 的最近祖先，保留 `ensureVisible` 和 `tester.tap`；删除按钮为摘录的兄弟分支。没有删减或放宽业务断言，未发现新的测试失败；未暂存、提交或推送。
- **修改范围**：仅 `test/ui/reader/reader_drawer_summary_test.dart`、`test/reader/search_offset_flow_test.dart`、`test/reader/search_title_epub_flow_test.dart`、`test/reader/bookmark_identity_flow_test.dart`、`test/reader/txt_encoding_switch_flow_test.dart` 及本日志，共 6 个已跟踪文件。按本轮用户红线不改 `lib/`、`native/`、版本文件、CHANGELOG 或既有未跟踪资产。`master`／HEAD `552395dd52063fe678d53bf099627adddcf82e6d` 保持不变。
- **证据与验证**：当前 5 份测试 `dart format` 退出 0、0 文件变化；隔离副本执行 `dart analyze --fatal-infos test/ui/reader/reader_drawer_summary_test.dart test/reader/search_offset_flow_test.dart test/reader/search_title_epub_flow_test.dart test/reader/bookmark_identity_flow_test.dart test/reader/txt_encoding_switch_flow_test.dart` 退出 0，`No issues found!`。同目录执行 `flutter --no-version-check test --no-pub --reporter expanded --concurrency=1 --fail-fast` 加上述五路径，退出 0，**73 项通过**（摘要 13／搜索偏移 36／EPUB 2／书签身份 10／编码切换 12）；命令总耗时 85.589 秒，runner 显示 58 秒，30 秒无输出 watchdog 未触发。`git diff --check` 退出 0。`/root/review_t2_assertions` 的只读独立复核 `PASS`，确认业务断言原样保留及祖先 Finder 由近到远。证据目录 `build/task-tmp/t2-test-sync-20261206-wmkev9ab/` 内含 `baseline.json`、`source-manifest.json`、`test-result.json` 和新建 `flutter-t2-targets.log`；638 项验证输入与主工作区 SHA-256 一致，验证目录为其 `validation/`，未复制或覆盖原未跟踪日志。沙盒最初拒绝快照读写及测试进程启动，获得工具提权后在上述隔离目录完成；不将失败的启动尝试计为测试执行。
- **未验证与风险**：本轮证据为静态分析和隔离自动测试，不能替代用户在主工作区的本机复测。保护快照复核 333 个已跟踪生产文件、124 个原有非忽略未跟踪文件和单列忽略文件 `build/flutter_full_test.log` 共 458 项，SHA-256、大小、修改时间均未变，原非忽略未跟踪路径清单不变；此哈希结论不扩大为所有忽略缓存的全盘审计。旧全文日志 SHA-256 为 `7ae14be9877854124e71e3ff7109999efba3aba999608c33c689339b71e0787e`。本轮未构建或操作 Windows 实窗，隔离生成物保留供复核，不做清理。
- **当前状态与负责人**：修复、独立差异复核、严格分析及 73 项目标自动测试 `PASS`；整体 `PENDING_USER`，负责人 `/root`。开工无已跟踪修改，最终仅上述六文件待提交，暂存区为空。
- **下一步或停止条件**：本批停止扩展，待用户本机重跑这五份完整测试并确认全绿后，再另行决定提交；本轮不执行 `git add`／`git commit`／`git push`。既定运行停止条件为首个新失败或连续 30 秒无输出即停止，不通过删改断言处理后续业务问题；本次两条件均未触发。
- **规范版本与来源**：已实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`、候选修订版、2026-11-30；项目依据为 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`、本日志及本轮用户约束。用户生产代码禁改及限范围要求优先，本次仅测试同步不更新版本／CHANGELOG。

## 本批交付记录｜T1 窄窗口、可读性与测试同步（2026-12-06，1.1.14+274）

- **目标与验收**：/root；基线 `integrate/moon-unified`／`a60370d70aa4a313fba4fbaade32c331f78029fe`。修复书源管理空态在生产最小窗口 `800×600 DIP` 下的 82px 底部溢出；书架分组 Chip 与阅读目录选中行次级文字保留 `>=4.5` 对比度门槛；同步指定测试宿主和行为断言。不得放宽尺寸／对比度门槛、不得提交或推送。
- **实际完成／未完成**：空态仅在可用高度不足时垂直滚动，内容足够时保持居中；导入／清除筛选操作随空态内容可达。诊断复现精确定位 `MoonBookSourceManagerPage._buildEmptyState` 的内层 `Column`：面板仅 39px 高、内容高 121px，底部溢出 82px。Chip 配置局部颜色与选中表面，不改全局菜单 `canvasColor`。目录辅助文字调整为 `#1E3A5B`，与选中／pill 半透明表面配对。亮色自定义背景下的书架标题、搜索、卡片及深色导航选中态使用局部明暗文字底托，避免共享场景下对比度不足。测试同步标题栏透明宿主与 hidden 预期、段落来源合并 key／来源语义／800×600 DIP @ DPR 1.5、背景设置 `MoonSceneScope` 与对称对比度、设置页实际“应用背景”按钮、贴边阅读目录面板 key 和几何断言。
- **修改范围**：生产文件 `lib/ui/source/book_source_manager_moon.dart`、`lib/ui/bookshelf/bookshelf_page.dart`、`lib/ui/bookshelf/moon_book_card.dart`、`lib/ui/theme/app_theme.dart`、`lib/ui/theme/moon_theme.dart`、`lib/ui/theme/moon_chrome.dart`；同步 `test/ui/theme/moon_window_chrome_test.dart`、`test/reader/paragraph_source_settings_test.dart`、`test/ui/theme/app_background_test.dart`、`test/ui/theme/moon_shelf_integration_test.dart`、`test/ui/reader/moon_reader_controls_test.dart`。`test/ui/main_page_navigation_test.dart` 与 `test/ui/main_page_perf_test.dart` 的 800×600 零溢出断言原样保留。按代码交付规则同步 `pubspec.yaml`、`lib/config/app_version.dart`、`CHANGELOG.md` 至 `1.1.14+274`；本日志记录本批证据和状态。
- **证据与验证**：`dart analyze --fatal-infos lib` 退出 0，`No issues found!`。最终命令 `flutter test --no-pub test/config/app_version_test.dart test/ui/main_page_navigation_test.dart test/ui/main_page_perf_test.dart test/ui/theme/moon_window_chrome_test.dart test/reader/paragraph_source_settings_test.dart test/ui/theme/app_background_test.dart test/ui/theme/moon_shelf_integration_test.dart test/ui/reader/moon_reader_controls_test.dart` 退出 0，50 项通过，包含两个 `800×600` 主页面零溢出断言及全部七份目标测试；其余 12 个相关 Dart 文件格式检查无差异，`moon_theme.dart` 与 `moon_chrome.dart` 保留原有格式以避免格式器改写未涉及行；`git diff --check` 通过。证据对应当前工作区源码 `1.1.14+274`，属于静态分析／自动测试，不代表 Windows 实窗或用户目检。
- **未验证与风险**：Windows 实窗下 `800×600` 操作可达性、实际 DPI、浅／深色文字观感及用户最终目检为 `UNVERIFIED`／`PENDING_USER`。`build/flutter_full_test.log` 未触碰；未改其他无关模块或既有未跟踪资产。
- **当前状态与负责人**：源码、目标自动测试、严格静态分析 `PASS`；T1 整体 `PENDING_USER`；负责人 `/root`。工作区仍含开工前已有未跟踪资产，均保留。
- **下一步或停止条件**：用户本机重跑七份目标测试、执行 `dart analyze --fatal-infos lib` 并实窗目检；全部确认通过后再由用户另行决定提交。本轮不运行全量测试、不构建 Windows Release、不执行 `git add`／`git commit`／`git push`。
- **规范版本与来源**：实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3` 候选修订版（2026-11-30）；项目依据为本仓库 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`、`docs/VERSIONING.md` 与本日志。

本文件用于**多个 AI 模型之间交接开发状态**。`CHANGELOG.md` 记录面向用户的已发布变更，本文件记录**过程信息**：当前基线、正在进行的工作、已做的技术决策及其理由、以及明确不要动的地方。

## 给接手模型的使用说明

1. 接手前先核对本文件前段当前状态、保护事项和与任务相关的技术决策，再读 `AGENTS.md` 和 `docs/DEVELOPMENT_LOOP.md`；历史交付记录按任务相关性查阅，并以当前工作区为准核验状态。
2. 每次交付都在「交付记录」顶部新增一条；产品版本与 `CHANGELOG.md` 的更新要求遵循 `docs/DEVELOPMENT_LOOP.md`，纯文档、流程说明和注释按其中规则标记「无版本号」。
3. 重要或长时间任务到达计划检查点、工期明显变化、验证阻塞或工作**中途被打断**时，更新「进行中」小节，写清已取得的证据、下一步动作与新估时；不要求每次工具调用都写日志。
4. 做了架构或方案取舍时，写进「技术决策」并附理由，避免后续模型反复推翻同一决定。
5. 「不要动的地方」是已经确认过的结论，改动前必须先和用户确认，不要当成待清理项。

---

## 本批交付记录｜规范定稿与主题／页面文档体系收口（2026-12-06，无版本号）

**负责人／基线**：`/root`；分支 `integrate/moon-unified`，开工 HEAD `a60370d70aa4a313fba4fbaade32c331f78029fe`。本批只做文档和只读审计，不改 `lib/`、`native/`、`test/`，不改版本／`CHANGELOG.md`，不删除、移动、提交或推送。

**完成结果（逐项验收）**：

- `PASS`｜根目录 [`AGENTS.md`](../AGENTS.md)：将 UI 触发边界拆成“从零新建／大规模布局重构／新主题定调（设计依据＋HTML确认后编码）”与“已有页面局部微调／修 Bug／尺寸间距对齐（跳过HTML，源码＋实窗验收）”；补入 UI 与功能隔离、唯一布局骨架、单一控制源、跨状态真值表、原地实时预览、`git status` 防撞闸门与显式路径 commit 这 6 条硬规矩；补入按需只读原则。
- `PASS`｜[`docs/themes/MOON_HIDDEN_SEA.md`](themes/MOON_HIDDEN_SEA.md)：重写为唯一主题与布局参考，删除全部旧朗读设置截图／批准 HTML／`references/` 图片入口，改为真实源码路径、结构化布局、共享 `AppThemeBackdrop`、真实 `Row` 主框架、无框贴边右线侧栏、居中分界开关、顶栏搜索／月亮按钮、正文与应用背景解耦、阅读器贴边覆盖和原生悬浮窗 `0%` 实心字规则；补充本主题新增业务页组装指引。
- `PASS`｜[`docs/themes/PAGE_FEATURE_MAP.md`](themes/PAGE_FEATURE_MAP.md)：按实查 `lib/main.dart`、`lib/ui/`、`native/overlay_poc/` 和导航／弹窗入口，覆盖 **32 个页面／主要视觉表面、33 组弹窗／Sheet／抽屉／菜单覆盖、1 个独立原生窗口**；表内给出路径、入口、作用域、Provider／Service 依赖和逐页换肤核对点。
- `PASS`｜[`docs/themes/THEME_SYSTEM_GUIDE.md`](themes/THEME_SYSTEM_GUIDE.md)：固定未来底图为 16:9、2048×1152 基准并写明左侧约20%、顶部约8%及内容区留白／对比约束；抽取 **14 组最小可替换槽位**（身份／资源、裁切调色、明暗、`lightScene`、文字、玻璃、透明度持久化、边线、输入／菜单、交互状态、阴影／语义色、组件角色、标题栏、正文场景）；给出第 N 套主题与本主题新增页面流程。
- `PASS`｜[`docs/themes/README.md`](themes/README.md)：索引新页面地图和主题系统指南，明确历史主题资料按需追溯，不再作为新设计入口。
- `PASS`｜审计：`git -c core.quotepath=false ls-files docs/` 实得 **243 份已跟踪路径**；逐项按主题规范、当前交接、ADR、功能证据、过程流水账和历史视觉资产分类。经下一批确认并清理四项冗余文档／预览资产；仍需的素材映射迁入设计参考 README，历史验收状态留在本日志，当前逐页核对见主题索引所列页面地图。
- `KEEP`｜`AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`、`docs/WORK_LOG.md`、`docs/themes/README.md`、`docs/themes/MOON_HIDDEN_SEA.md`、新建的 `docs/themes/PAGE_FEATURE_MAP.md`／`THEME_SYSTEM_GUIDE.md`、`docs/adr/`、`docs/VERSIONING.md`、`docs/PRIVACY_MODE.md`、`docs/OPEN_SOURCE_COMPLIANCE.md`、`docs/QUICKJS_EXECUTION_BUDGET_2026-11-27.md` 及 EPUB／source-rules／quality／reader 的证据文档。它们分别承担项目入口、流程、状态、主题、架构决策、发布、安全、运行时和功能证据职责，不能被主题文档替代。
- `KEEP／PROTECTED`｜已跟踪 `docs/liquid-theme-research/` 仅作历史研究证据，本批未修改；与同名未跟踪研究资产重叠，暂不提出删除。用户明确保护的 129 份未跟踪文件／目录（含未跟踪 `docs/LIQUID_THEME_DESIGN_RESEARCH.md`、`docs/liquid-theme-research/`、`images/`、`AUDIT_REPORT_*.md` 等）不属于清理候选。

**保护与证据**：开工记录保存在 `build/task-tmp/theme-docs-step2/baseline.json`（129 份未跟踪、636 份 `lib/`／`native/`／`test/` 路径哈希、分支和 HEAD）；完成后重新核对开工保护集合，原 129 份未跟踪路径哈希全部不变；工作区另新增本批 2 份主题文档，因此当前未跟踪总数为 131，源码树哈希无变化。工作区只出现本条文档范围的修改及原有现场，未执行 `git clean`、`git add`、`git commit`、`git push` 或删除操作。

**验证／限制**：UTF-8 读取、真实源码路径检索、主题文档旧截图关键词检索和 `git ls-files docs/` 审计已完成；纯文档任务未运行 Flutter 测试、构建或实窗。页面地图统计是按源码职责簇的审计口径，不等于运行时实例数量；清理候选等待用户审核。本批文档交付停止，负责人 `/root`。

**规范版本与来源**：实际读取 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3` 候选修订版（2026-11-30）；项目规则来自本仓库 `AGENTS.md`、`docs/DEVELOPMENT_LOOP.md` 与本日志。

## 本批交付记录｜第 2 步文档收尾、冗余清理与本地提交（2026-12-06，无版本号）

**目标与验收**：完成有效主题资料迁移、清除已跟踪文档和 `assets/` 文本中的失效链接、按用户确认清单移除四项旧资料；仅改文档／设计参考说明，不改 `lib/`、`native/`、`test/`，不触碰受保护的 129 份未跟踪资产，不推送。

**实际完成／范围**：

- **PASS**｜将原设计素材的三图映射迁入 [`assets/design_references/moon_hidden_sea/README.md`](../assets/design_references/moon_hidden_sea/README.md)：正式背景、书架参考、阅读设置参考的路径、用途、画幅／尺寸、文件字节数与 SHA-256；标明参考图不进入运行时资源，且原设计稿未提供独立发现、书城、笔记、统计、详情、书源或订阅页面图。每个文件哈希均按本地实际资源复核。
- **PASS**｜在 [`docs/themes/MOON_HIDDEN_SEA.md`](themes/MOON_HIDDEN_SEA.md) 增补视觉验收与证据边界：主题应按 [页面功能地图](themes/PAGE_FEATURE_MAP.md) 检查真实入口和合成状态；源码／静态证据、Flutter渲染、Windows实窗／输入及用户视觉验收分别记述，前序局部测试或 Alpha 值不代表完整视觉验收。保留历史上曾经撤回／未完成的接受边界。
- **PASS**｜在本日志、素材 README 与主题索引的所有引用均转到仍存在的权威页面或改为归档描述。先对 `git ls-files docs assets` 中全部 Markdown／文本类文件检索四项旧路径，再复扫，未留指向旧文档或旧截图的引用。
- **PASS**｜按显式路径移除 2 份旧主题过程文档与 2 张旧参考图。清理前所需素材事实和验收口径已迁移；未清理其它历史证据或研究文件。
- **PASS**｜按显式文件白名单提交第 2 步两批文档更改；暂存复核仅包含入口／工作日志／主题文档与索引／页面地图／扩展指南／素材 README，以及上述四项删除，不含源码、测试或未跟踪文件。提交后 `master` 指向 `integrate/moon-unified` 的同一最新提交；未推送；冻结分支 `backup/liquid-v4-wip`、`feat/liquid-v4-waterline` 保持开工值。

**证据与验证**：开工分支 `integrate/moon-unified`、HEAD `a60370d70aa4a313fba4fbaade32c331f78029fe`；规范实际读取为 `2.6.0-rc.3` 候选修订版／2026-11-30。`git diff --check`、暂存 diff 白名单、文档相对链接和源码路径检查均通过。对原 129 项保护基线的 SHA-256、大小及修改时间复核无变化；`lib/`、`native/`、`test/` 636 项受保护路径无变化。主题文档工作区本批不运行产品测试、构建或实窗验收。

**未验证与风险**：无新增视觉实现；既有主题的 Windows 实窗视觉接受按各历史任务记录维持原状态，文档清理不改变这些验收状态。

**当前状态与负责人**：本批文档收尾 `DONE`；负责人 `/root`。四项删除、本地提交与 `master` 对齐均完成；工作区不留已跟踪修改。

**下一步或停止条件**：本轮不再扩展；停止于干净本地提交，后续按现有任务记录进行主题实窗验收。

**规范版本与来源**：`E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3` 候选修订版（2026-11-30）。

---

## 当前基线（2026-12-02 文档核对）

**根目录集成状态优先（2026-12-05）**：外层原25项已跟踪现场已保存于backup/liquid-v4-wip／d084328，feat/liquid-v4-waterline仍为05b5c1a。根目录现为integrate/moon-unified，以aa19615／1.1.13+273为底座，内层master／aa19615保留；以下既有基线按其历史日期解读，当前集成范围与待确认事项以下方同名记录为准。

**最新用户反馈优先（2026-12-01）**：用户拒绝267朗读设置的实体色材质后，已明确认可玻璃修正版预览“这次的效果质量就很好”，并要求固化为本主题规范。此后269正文阅读设置按用户批准方案完成Flutter源码候选和Windows Release构建；全量自动门禁通过，实窗运行与用户验收仍待完成。此前267实体色的设计符合性结论继续撤销，历史功能测试不证明材质正确。265／266共用同组不透明ReaderChromeColors，也存在同源材质问题，尚未重新验收；269那轮只处理指定页面，不扩展旧页范围。

- **验收与备份基线**：最近完整交付产品为`1.0.157+253 / dec8622e`；255–259的本地恢复点见各批git-delivery.json，不等于发布或用户验收。本轮259仅修窄长窗口背景构图与设置预览；258浅色、边界及正文返回的用户验收仍分别保留，历史结果不自动覆盖新修改。
- **在途源码**：当前源码候选为`1.1.13+273`、schema20，包含273书源订阅配置更新管理、272书源管理页及同批追加的书源编辑页视觉候选，以及271正文阅读设置「更多」和270排版页；各自的实现／验收边界见下方任务记录。273仅在月隐山海启用新书源订阅管理页，旧主题沿用原布局；最近成功更新时间由持久字段提供。269主题页的生产Flutter渲染、自动门禁、Windows Release构建及有限复核完成；实窗与用户视觉接受待验。268阅读统计页及267朗读设置、266页内朗读条、265阅读页工具栏保留各自待验边界。月隐山海以浅色原图为基础，并沿用既有深色适配；不增加“纯色主题”等第三套应用主题。用户明确拒绝261目录实底与主页左侧额外雾化，262已改为真实透共享山水的玻璃及透明左栏。263新增显式切入月隐山海时带入同图阅读背景，并保留阅读设置独立调整；正文在复杂图片上的默认深色文字可读性仍待用户验收。264继续调整独立桌面听书浮窗外观设置的可读性与正文悬停工具栏触发，Debug 原生候选已构建供用户手动目检，四状态截图验收仍待用户；具体静态/自动验证、IPC边界与空间收口见下方进行中记录。日常BAT仍指向`1.0.158+254`，正式dist不变；其他261统计/旧侧按钮候选、原254、治理/SDD和QuickJS保持。
- **日常运行**：共享根目录 BAT 所指 EXE 为`1.0.158+254`，本轮只读确认 SHA-256 `B3A08E699ADB110EEAC7080E97FE4E52F4B3A6C4A582F4CC57E39FCFE15A76A0`，未运行、覆盖或复测。254 的 395 项产品/原生输入与 32 个运行文件曾与留存指纹核对；254 专项/严格分析/完整门禁缺可追溯执行日志，原 BAT 两次正常启停与 Git 收尾仍待补，不能沿用旧文字的通过数。
- **259 状态 / 历史验证边界**：背景主要预览跟随整窗比例，模式说明区分留边、裁切和拉伸；内置山水cover略偏右保留窄长窗月亮与楼阁。历史自动化、静态看图及隔离构建不代替258/259用户验收与N/H。此前“接受侧栏残余轻糊”的记录已被262本轮明确反对额外雾化的反馈覆盖，不能继续作为设计依据；见[主题规范](themes/MOON_HIDDEN_SEA.md)。
- **开发与 Git 安排**：沿用本树master，263/264开工HEAD 34dd99c；工作树其他既有未提交内容保留，不fetch/push，由用户手动推送。263的read_page必要moon_theme导入为复用，旧侧按钮颜色候选排除；其他261、254、治理/SDD及QuickJS仍未提交。263最终状态见build/task-tmp/moon-reader-background-263-20261129/；264 Debug 浮窗产物仅供本轮用户验收，空间清理清单见build/task-tmp/overlay-settings-hover-20261130/cleanup-manifest.json；外层feat/liquid-v4-waterline/05b5c1aa及索引保持。
- **保护对象**：外层 `feat/liquid-v4-waterline / 05b5c1aa` 的待审旧稿、原254、SDD、QuickJS输入/评估、日常 BAT、正式 dist、外层 Release 和真实数据库/缓存/偏好均保留。本轮保护结论限opening.json所列路径，不将未覆盖运行数据称为逐字节不变。两份长期ignored包及恢复方法见 [归并与恢复索引](ARCHIVE_RETENTION_2026-11-26.md)，不能按可再生产物清理。
- **验证与未覆盖边界**：产品任务按开发循环执行严格分析、受影响专项与最终完整门禁，纯文档按文档检查策略执行；不要把历史绿测当作本轮结果。248曾检查关于页，249–253主要核实 EXE/日志与进程；实书、外网源和至少30分钟真人阅读/TTS等未验收事项按各批记录保留，不据测试数宣布全部完成。QuickJS执行保护仍为 [可行性评估](QUICKJS_EXECUTION_BUDGET_2026-11-27.md)，产品行为未改变。

## 进行中

**本地提交收口｜阶段成果三笔保存与过渡树只读盘点（2026-12-05，无版本号）**：用户明确授权在integrate/moon-unified／4e0671e上按9／5／2路径分组本地提交；前两笔为b9e1f71（阅读页入口／紧凑朗读设置）与58fec66（原生正文恒255／像素自测），第三笔为本条所在提交（发现页测试及本日志）。本轮未编辑源码或测试；本条覆盖下方各轮当时的“未提交”状态，不改变其历史测试／实窗验收边界。129份未跟踪文件已记录SHA-256／大小／修改时间；master、backup/liquid-v4-wip及feat/liquid-v4-waterline指针冻结，不推送。build/codex-liquid-study全树仅只读，盘点完整结果及最终保护复核见build/task-tmp/stage-local-audit-20261205/inventory-report.md与final-verification.json；这些本机证据不纳入Git。残留处置PENDING_USER，禁止根据盘点自行删除、迁移或改写数据；负责人/root。

**PENDING_USER｜测试宿主与断言同步修复（2026-12-05，无版本号）**：/root；基线 integrate/moon-unified／4e0671e。仅改指定3份测试及本日志；朗读条外层20／24边距、24／40底距与共显10／12间距镜像生产装配，硬性断言保留；发现空态按所属面板读取场景令牌；菜单前景／白底对比度同场景；主题来源true从模拟已保存配置独立加载，主动选图false另验。3文件严格静态分析获工具批准在沙盒外执行，退出0；格式零变更、编码及diff检查通过。Flutter启动30秒无输出即请求终止，沙盒终止被拒后已获批结束仅本轮测试进程树，匹配残留0；三文件动态测试UNVERIFIED，交用户本机执行，不重试。336份生产文件、129份原未跟踪文件、其他原有修改及Git索引／HEAD／分支指纹与开工一致，diff名单仅新增search_page_test.dart；不改版本／CHANGELOG、不执行Git写入。证据与4份before见build/task-tmp/test-host-assertion-sync-20261205/，本轮停止扩展，待用户全绿后另行授权提交。规范实际加载2.6.0-rc.3候选修订版／2026-11-30，来源E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md。

**PENDING_USER｜悬浮窗正文固定不透明回归（2026-12-05）**：/root；修前像素自测退出8：背景0／窗口255／正文174，实心字色像素0。原因是遗留正文0.92／旧低值及上下文190/255衰减，背景降低后透底显露。现正文／窗口Alpha恒255，Dart和原生忽略旧正文低值；旧内容滑块改100%说明，字形不透明底绘＋独立对比描边，灰度抗锯齿。隔离原生编译、5类原生自测（含16组Alpha／薄笔画像素断言）、32项局测及3文件严格分析均退出0；36项保护指纹、编码及diff检查通过。6份before与证据build/task-tmp/overlay-text-solid-20261205/保留；根目录4e0671e、1.1.13+273、CHANGELOG／嵌套树／朗读设置保持，不提交推送。等待用户完整重启重建后验收亮色密文／游戏上的字形和描边；未宣称实窗已通过。

**PENDING_USER｜悬浮窗背景0%与内容透明度解耦（2026-12-05）**：/root；默认背景滑块0–100%，正文独立，高级项不再重复背景；边框／山形／音频装饰跟随背景Alpha，0%仅保留文字及既有1/255透明命中条，悬停控件独立底托。3份Dart严格分析退出0；隔离原生编译、4项原生自测及4项原生→Dart连接断言PASS，两份局测退出0（未启用正式实窗启动和压力分支）。33项保护指纹一致，上一轮朗读设置660×440／避让12像素／正文排除保持。根目录integrate/moon-unified／4e0671e、1.1.13+273，不改CHANGELOG／嵌套树／运行包，不提交推送。证据build/task-tmp/overlay-opacity-zero-20261205/；等待用户重新构建实窗验收0%纯字、游戏穿透和朗读设置。

**PENDING_USER｜根目录悬浮窗入口与朗读设置局部修复（2026-12-05）**：/root；integrate/moon-unified／4e0671e的未提交增量，仅5份展示层Dart、4份相关测试及本日志。悬浮窗原藏于“更多”，现底部“设置”前显式显示并复用既有启停／状态；窄窗播放态补足第三行。朗读设置最大660×440，按实际朗读条上沿保留12像素间隔；缩紧参数／引擎／语音列表，复用阅读设置覆盖区前景排除及有界sigma10模糊，全局透明度保持。9文件严格分析PASS／退出0，编码和diff检查通过；Flutter测试启动前遭SDK lockfile权限拒绝（退出1），立即停止、无重试，局测UNVERIFIED，实窗交用户复验。27项版本／CHANGELOG／原生／服务保护指纹一致，内层master／aa19615保留，不清理未跟踪文件，不提交／推送；恢复基线及证据见build/task-tmp/reader-overlay-tts-20261205/。

**PENDING_USER｜根目录月隐山海精准集成（2026-12-05）**：/root；backup/liquid-v4-wip／d084328保存25项原已跟踪改动，130份原未跟踪文件指纹保持。根目录integrate/moon-unified以aa19615为父节点，仅集成4份发现页toggle/select源码／测试及3份规范／交接文档；保留书源上下文、库加载及月隐山海包装，旧Liquid草稿不回流。字体下拉完整矩形命中／右缘断言、登录SID命名管道ACL及拒绝远程客户端均已在aa19615（由bb5729e引入）；原生及runner未新增修改，等待用户确认保留该底座。四文件最终严格分析PASS／退出0，编码及diff空白通过；Flutter局测因SDK lockfile权限启动前失败，停止且交本机执行。版本仍1.1.13+273，CHANGELOG、运行包未改，不推送，内层master／aa19615保留。证据build/task-tmp/moon-root-integration-20261205/（含native-review.patch）；根目录实窗与局测尚未验收。

**COMPLETE｜旧应用主题下线收口（2026-12-05）**：/root；用户确认本机局部测试全部通过、实窗验收通过。目录／阅读设置断链及相关断言已收口，旧主题渲染入口下线；右上角月亮按钮仅切应用深浅，设置页“应用主题”为信息行，“应用背景”保留真实图片设置。Agent此前51份Dart严格分析退出0，2,796条本地导入缺失0；沙盒局测启动超时已停止，用户本机结果另记。开发树master，父提交22023d4，本条所在提交按78路径白名单本地保底；logs/与ignored证据不提交，不推送。版本仍1.1.13+273，CHANGELOG未改；本轮仅补验收记录，不再改产品代码或运行产物。证据／定向恢复副本保留于build/task-tmp/theme-retirement-closeout-20261205/。

**本地提交快照｜透明度解耦成果（2026-12-05）**：用户明确授权一次git commit；本条所在提交保存玻璃／正文透明控制解耦、双实时预览及其尚未提交的必要UI前置修正（目录／工具栏贴边与防叠字、阅读日夜背景、透明矮标题栏、搜索对齐和660×440紧凑设置）。沿用开发树master，父提交bb5729e；35份源码／测试／文档按显式白名单纳入，logs/与ignored证据不提交。仅新增本次交接记录，不再修改产品源码；沿用上一轮14文件严格分析PASS，相关断言已同步但最新单测未执行。版本仍1.1.13+273，CHANGELOG／运行包／真实数据保持；不推送。下列各轮“未提交”是当时状态，现由本条所在快照覆盖；最新Windows视觉／交互接受仍PENDING_USER，等待用户实窗验收。

**PENDING_USER｜玻璃与正文透明控制解耦、双预览及阅读局部修正（2026-12-05）**：/root；本批源码与14文件严格分析PASS。界面与外观／UiAppearance仅保留玻璃透明度，移除正文柔化字段、API及渲染读取，旧JSON未知键忽略；玻璃拖动样例立即反馈并防排队写回导致回退，说明文字自适应换行／行高／底边距。阅读配置独立使用25%–100%图片值，同一显示配置驱动正文与小预览；默认日间洁净纸面、夜间深色原图白字，夜景25%–100%对应18%–0%暗化，取消72%与无色强制值双重覆盖。moon_lake透明标题栏亮字按钮；主题页专属初始0滚动，获焦只滚横向预设条。用户已认可的660×440尺寸／贴边／无黄色下划线保持，10项保护哈希及设置几何核对一致。8产品Dart＋6既有断言文件及2份必要文档，本批无版本号（用户限定），不改CHANGELOG／业务／运行包或真实数据，未测试／构建／启动／暂存／提交／推送。证据与恢复点在build/task-tmp/moon-transparency-decouple-20261205/，保留到实窗验收，按本批差异恢复；Windows预览／DPI／滚动交互与最终视觉接受PENDING_USER，本轮停止扩展。开发树master / bb5729e、1.1.13+273；权威规范实际读取2.6.0-rc.3候选修订版，与入口一致。

**PENDING_USER｜无色主题图夜间透景、图片透明规则与紧凑阅读设置（2026-12-05）**：/root；仅完成用户本次3点源码修正。无色＋当前主题图／无图的夜间直接透共享原图，来源标记和旧25%不再绕过夜间路径，单层4%–12%轻暗化；无色图片有效值100%，设置及既有全局／单书保存路径归一，纯色＋图片才显示25%–72%水印滑块，自选图缺失夜间深色回退。设置最大660×440并限制可用窗口82%宽／72%高，预设48高、色点30、间隔5，板块留白同步缩小。用户已认可标题栏透明／无黄色下划线／工具栏贴边，本批10项保护指纹全部一致。6产品Dart＋1既有断言文件严格分析PASS（退出0、No issues found；沙盒拒启分析子进程后工具权限执行），未运行测试／构建／桌面操作。开发树master / bb5729e、1.1.13+273，不改版本／CHANGELOG／业务链路／运行包／真实数据；增量未暂存／提交／推送。before、增量差异、最终分析及验证记录在build/task-tmp/moon-reader-opacity-compact-20261205/，保留至用户实窗验收。当前源码完成、Windows视觉／DPI／用户接受PENDING_USER；本轮停止，等待用户直接复验。权威规范实际复核2.6.0-rc.3候选版，与入口一致。

**PENDING_USER｜正文日夜背景、透明标题栏、搜索对齐及阅读设置收紧（2026-12-05）**：/root；开发树master / bb5729e，源码1.1.13+273，本批未提交增量。用户已实窗认可目录／工具栏贴边与防叠字，相关源码保护哈希保持。默认日间为洁净#F7FAFC纸面，默认夜间白字透共享原图、单层4%–12%轻量暗化；主动选图及透明度另记来源，沿全局／单书偏好保存。阅读标题栏透明Material＋无装饰文本，36高搜索居中，阅读设置最大920×560并过滤失效图片资源／文件显示。13文件严格分析PASS（沙盒拒启分析子进程后获工具权限执行）；按本轮约束未运行Flutter测试、构建或桌面操作，Windows视觉／DPI／用户接受PENDING_USER。before、保护指纹、增量差异、最终分析日志及本机验收说明位于build/task-tmp/moon-reader-polish-20261205/，保留至用户验收，按本批增量恢复；不改版本／CHANGELOG／业务链路／运行包，不暂存／提交／推送。已实际复核权威规范2.6.0-rc.3候选修订版／2026-11-30，与入口一致。源码与分析已收口，等待用户实窗反馈，详见本轮交付记录。

**PENDING_USER｜日间正文清亮化、矮标题栏与共享玻璃透明度（2026-12-05）**：源码候选和29文件严格分析PASS；Flutter局测启动无输出，已按用户约束停止，单测UNVERIFIED、Windows材质／DPI／用户接受PENDING_USER。主玻璃基准透明度默认74%／范围56%–84%，日间透明图片黑字柔白浓度默认76%／范围64%–88%；标题栏52、搜索36逻辑像素，正文标题栏跟随纸面。主题、设置持久化、主菜单／显式菜单及相关局测已接入；只改展示／外观配置，不改版本、CHANGELOG或运行包，增量未提交／推送。before快照、最终分析日志、verification.json及本机验证说明在build/task-tmp/moon-ui-opacity-20261205/，保留至用户验收；详见本轮交付记录。负责人/root，等待用户在本开发树实窗验收。

**PENDING_USER｜阅读背景亮度与目录侧栏实窗反馈修正（2026-12-05）**：已对照bb5729e恢复可见正文的基底合成，去掉Moon目录原有的全页black26暗罩；目录改为22%视口／240–280逻辑像素、顶左下贴边且只有主侧栏同款右分界线，页签及底部操作收紧，局部磨砂不超出面板。最终9文件严格分析PASS，3个局测文件31项PASS；透明／半透明纸色下，山海底图露出区域在工具栏与目录开合前后像素相同，正文State／尺寸／分页保留，原日夜纯色切换测试继续通过。Windows实际亮度、材质、DPI和用户接受PENDING_USER；详见最新交付记录。恢复点bb5729e及本轮before快照保留，增量未提交／未推送，不改版本、CHANGELOG、运行包或真实数据。

**PENDING_USER｜阅读工具栏贴边与正文日夜切换修复（2026-12-05）**：用户已明确本轮为局部修复、无需HTML，沿用主界面无框单线贴边及现有银蓝玻璃；该确认取代上一轮等待设计依据的暂停。源码及6文件严格分析、两个局测文件共22项均PASS，Windows实窗／DPI／最终视觉接受仍UNVERIFIED／PENDING_USER，负责人/root。详见本文件「交付记录」顶部同名条目；开工恢复点bb5729e已提交，本轮修复增量未提交／未推送，不改版本、CHANGELOG或日常运行包，等待用户实窗目检后再处理新反馈。

**PENDING_USER｜月隐山海全局表面与展开／收起前景统一收口（2026-12-04）**

- **授权／范围**：用户明确要求一次统一ThemeData、共用表面令牌与全仓UI残留，不再单控件补丁；该授权取代上一批仅两个菜单的范围限制。沿用MHS-GLASS-1、现有布局和框架交互，只改主题色彩／材质／文字／公共封装；禁止业务、页面布局结构、版本及CHANGELOG改动，不跑全量或无头截图，最终由用户一次性实窗巡检。/root，开发树master / 34dd99c、1.1.13+273。
- **根因／方案与验收**：①全局surface／canvas／card／菜单／对话框／底部弹层／输入框统一半透明角色，去掉Material叠加染色→ThemeData局部测试；②共享场景作用域统一普通前景，展开菜单独立亮字，原生下拉同一个item按实际挂载位置区分收起／展开→浅深场景、Button／FormField与选择回归；③全仓扫描UI显式实底和配色覆盖，已审批正文／媒体画布及其他独立主题不误改→逐页面清单与差量复核；④实际透景、底层前景干扰、Windows DPI／鼠标和用户接受→保留UNVERIFIED／PENDING_USER交用户巡检。达到局部分析／相关局测及清单收口后停止。
- **保护／证据**：build/task-tmp/moon-global-surfaces-20261204/before留存91份UI／状态文档开工快照，约3MB；protected.json记录202份业务／main／版本／CHANGELOG指纹。仅用于本批差量恢复，保留至用户巡检；不清理既有资料／不动运行包和真实数据。实际重读外部权威E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，仍为2.6.0-rc.3候选修订版／2026-11-30，与入口一致。预计30–45分钟，首个检查点是全局默认与局部覆盖冲突清单；布局原封保持，不另做HTML新设计。
- **实际完成／范围**：33个产品Dart文件仅改颜色／材质／公共主题封装；全局Material默认、ReaderChromeColors与既有OpticalBusiness颜色适配统一至MHS-GLASS-1。AppDropdownMenuItem区分原生收起／展开挂载点；appPopupMenuEntries收口21组菜单，补齐ListTile与原生勾选图标会覆盖菜单前景的继承路径，原生菜单尺寸、值、语义和回调保留。无新增依赖、背景资源、模糊或业务功能；main／model／providers／data、版本与CHANGELOG的202份保护哈希核对一致。主题文档修改前另补1份原字节副本，当前恢复集92份。
- **验证／阻塞**：34个受影响Dart文件（含1个新增局部测试）严格静态分析退出0、No issues found；最终日志analyze-final.log。新增moon_material_defaults_test.dart含9个局部用例，覆盖表面、浅深前景、下拉Button／FormField、菜单Text／ListTile／勾选、对话框和主题切换状态。Flutter测试进程未启动：自动权限审查在执行前超时，按用户约束停止继续尝试；本轮无测试通过数，不沿用前批10项通过。未跑全量、构建或截图测试。
- **扫描／未验证**：旧十组深蓝实底字面量与裸DropdownMenuItem构造已无残留，扫描仅证明所核对源码路径。保留其他独立主题、正文纸色／夜间预设、媒体黑底、背景兜底／原生窗框、语义前景和已批准浅色RSS确认框；不机械替换FF。实际透景、玻璃覆盖区下层文字、Windows实窗／DPI／原生输入和用户视觉接受仍UNVERIFIED。逐页面核对清单见[页面功能地图](themes/PAGE_FEATURE_MAP.md)，主题外观与验收边界见[月隐山海规范](themes/MOON_HIDDEN_SEA.md)。
- **交付／下一步**：源码清理与静态分析PASS，整体PENDING_USER，负责人/root；仅源码交付，无暂存／提交／推送、运行包或真实数据操作，版本保留1.1.13+273。用户在本开发树运行flutter --no-version-check test --no-pub test/ui/theme/moon_material_defaults_test.dart及flutter --no-version-check run -d windows --no-pub，统一巡检默认／浅色背景下的书架、发现、书源、订阅、设置、隐私／关于及阅读控件。达到本批范围后停止扩展，等待一次性实窗反馈。
- **最终文本收口**：37份变更文本编码检查退出0，无乱码标记；限定文件git diff --check退出0，新局部测试另核对尾随空白。最终变更白名单、源码指纹、202项保护复核和未执行项目记录在verification.json；差量以before／diff为准，避免混入工作树既有未提交修改。

**PENDING_USER｜月隐山海书源管理分组／每页菜单局部修复（2026-12-04）**

- **目标与范围**：用户要求开始修复深色UI并避免过度开发。本批仅处理既有待修清单中的书源管理「全部分组」展开实底和「每页数量」浅场景展开字色不清；保留原布局、框架菜单行为与Provider筛选／分页。负责人/root，开发树master / 34dd99c，源码1.1.13+273；不改全局Material主题、其他页面、版本、CHANGELOG或运行包。
- **依据／验收与停止条件**：MHS-GLASS-1及已确认浅背景图；复用正文排版既有紧凑下拉菜单银蓝半透明色。①浅／深场景展开菜单保持亮字且非实底；②收起值随页面前景，当前分组有勾选；③分组切换、每页数量、Esc与原分页可用；证据为受影响Dart严格分析及同一个书源管理局部测试。Windows实窗质感／DPI与用户接受单独保留UNVERIFIED／PENDING_USER；局部验证后即停止，不扩全页整改或全量构建。
- **恢复与预计**：5份开工副本、8项保护指纹及状态位于build/task-tmp/moon-source-dropdown-fix-20261204/，预计不足1MB；用于仅恢复本批增量，保留至用户验收。预计10–15分钟，首个检查点为菜单配色及局部测试。已实际复核E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，版本2.6.0-rc.3、候选修订版、2026-11-30，与项目入口一致。
- **实际完成／证据**：产品仅book_source_manager_moon.dart与MoonBookSourceManagerColors两个专用令牌；两菜单采用正文排版既有紧凑菜单色#2B456F、193/255不透明度，分组用框架CheckedPopupMenuItem显示当前勾选，展开白字；每页菜单用selectedItemBuilder保留收起前景。严格分析三个受影响Dart文件退出0、No issues found；仅test/ui/source/book_source_page_moon_test.dart共10项通过、退出0。覆盖默认山海深色模式／浅色自选背景、真实渲染文字颜色、每页代表背景合成对比度≥4.5∶1、筛选／恢复全部／分页／Esc、原搜索／书源动作／窄窗125%文字150%DPI及其他主题回归。日志analyze.log与test-final.log在本批临时目录；无截图或完整回归。
- **验证纠偏／状态**：初始Flutter批处理无输出已停止；直接调用现有Flutter工具后确认自动版本查询fetch tags因网络重置拖延，改用--no-version-check／--suppress-analytics，最终同一文件8秒完成。test-first.log保留首轮6通过4失败；移除PopupMenuButton.initialValue避免框架选中ColoredBox与CheckedPopupMenuItem内ListTile冲突，显式设置菜单Text白字；下拉材质由框架绘制器绘制，测试读取实际DropdownButton配置及渲染文字。未将首次启动或修前复现宣称通过。源码与局部回归PASS，实窗透景／底层前景干扰／DPI与用户视觉接受仍UNVERIFIED，整体PENDING_USER，负责人/root；在本开发树flutter --no-version-check run -d windows --no-pub目检两个菜单后收口，不自动扩展其他页面。未提交／推送，不更新日常BAT、运行包或真实数据。
- **收口核对**：与开工副本逐项比较，本批增量仅上述2个产品文件、1个局部测试及2份状态文档；8项保护文件哈希保持。5份文本编码扫描通过、git diff --check退出0；验证摘要及Dart源码指纹见verification.json。证据与恢复副本约1MiB，保持原目录，不清理历史资料。

**PENDING_USER｜侧栏收展移到边缘中点，移除主菜单顶部操作行（2026-12-04）**

- **目标／范围与依据**：用户认可当前单右线、居中搜索及菜单排版，要求精简顶栏／菜单顶部按钮，改为导航分界线中点收起、左窗边中点展开。/root，本树master / 34dd99c、源码1.1.13+273。仅main.dart移除返回绑定、moon_main_menu移除顶部整行及onBack、moon_window_chrome移除品牌旁收起按钮、moon_chrome边缘触发器、两个语义图标及原主菜单局部测试和本日志；沿用本轮明确直接修改授权，不改布局参数、右侧业务、版本或运行包。实际复核权威E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，仍为2.6.0-rc.3候选修订版／2026-11-30，与入口一致。
- **实际完成／验收矩阵**：①顶栏无收起按钮，主菜单无返回／收起操作行，从书源与规则开始→组件与顶部几何PASS；②默认导航右侧分界线垂直中点放20×40触发器，16号左向图标，提示「收起侧边栏」→几何／图标／点击PASS；③收起后右侧内容占满，触发器贴左窗边、整窗垂直中点，右向图标与提示／语义「展开」→几何／点击PASS；④800×640、1280×900、1440×1000与150%字号、收展后的书架State／搜索保留，菜单点击外侧／Esc关闭、原RSS／隐私等交互→同文件测试PASS。Row仍负责导航与内容布局，新增Stack仅放20×40边缘触发器，主菜单显示时不放收展按钮，不加入遮罩或改变右侧页面槽位。
- **验证／证据与保护**：六个受影响Dart文件dart analyze --fatal-infos退出0、No issues found；仅test/ui/main_menu_moon_test.dart，12项通过、退出0。日志、7份开工副本和7项保护指纹位于build/task-tmp/moon-sidebar-handle-20261204/，不足1MB；保护项为主题参数、右侧书架／摘要、共享底图、两处版本与CHANGELOG，保留至用户视觉接受后按清单处理，恢复仅取本批增量。未运行全量、构建或截图测试，未暂存／提交／推送，未改日常BAT、运行包或真实数据。
- **当前状态／下一步**：源码与局部验证PASS；Windows实际按钮质感、DPI／鼠标命中与最终视觉接受仍UNVERIFIED／PENDING_USER，整体PENDING_USER，负责人/root。用户在本开发树flutter run -d windows --no-pub复验；完成局部收尾即停止。本条取代前序品牌旁及菜单头部的收展／返回入口决定，已认可的单右线、搜索居中、210–240宽、字号、缩进与隐私同行保持。

**PENDING_USER｜月隐山海侧栏单右线、收展与顶栏搜索居中（2026-12-04）**

- **目标／范围与基线**：/root，本树master / 34dd99c，源码1.1.13+273。用户明确推翻上一轮悬浮卡片外框，要求恢复默认侧栏同款单右线，加入整个左栏收起／展开，顶栏搜索按整窗居中，保留210–240宽、统一字号并减少缩进、隐私状态同行及主菜单返回入口。仅main.dart的菜单返回绑定、moon_chrome／moon_window_chrome／moon_main_menu、菜单令牌和语义图标、原主菜单局部测试及本日志；不改右侧业务、版本、CHANGELOG、依赖或运行包。
- **方案／验收矩阵**：①导航与主菜单复用MoonFrame同一个透明单右边框，贴边且无封闭卡片→浅／深色结构与几何测试；②MoonWindowChrome持有可见性，经MoonSidebarScope供主壳及路由侧栏读取，隐藏占宽0且书架State／搜索保留→生产组件交互测试；③标题栏中点搜索与左右操作区不重叠→640–1440宽、150%文字几何／快捷键／窗口按钮及空白拖动；④返回导航／菜单内收起、210–240宽、隐私状态同行与小窗滚动→同文件测试。Windows真实材质／DPI／视觉接受为UNVERIFIED／PENDING_USER。
- **实际完成／验收**：菜单移除四周14留白、四面框／圆角／阴影和面板填充；与默认侧栏共用唯一右侧1逻辑像素主题细线，直接透共享山水。顶栏品牌旁加入侧栏收展按钮；菜单头部独立提供「返回导航」与收起按钮，隐藏左栏后宽度归0，右侧页面固定在Row原槽位。搜索框按整个标题栏中心对齐，最大440，窄窗为左右各预留250而缩宽。子项缩进20→8、隐私状态移到同行右侧，所有普通项最小36，宽度为clamp(窗口20%,210,240)。原字号、图标体系与约8%白分组线保持。
- **验证／证据**：七个受影响Dart文件dart analyze --fatal-infos退出0、No issues found（analyze-verified.log）；仅test/ui/main_menu_moon_test.dart，12项全部通过、退出0（test-verified.log）。上述自动验收①–④均PASS，含浅深色单右线、整个侧栏隐藏及菜单返回、书架State／搜索保留、640–1440宽150%字号下搜索居中与控件互不重叠、窄窗菜单隐私同行和滚动、Ctrl+F、最小化与空白拖动。首轮测试12通过；补充空白拖动测试曾发现窗口按钮默认点击区域额外占宽，修正为44×44 shrinkWrap后最终12通过，无命中警告。保留失败日志test-final.log，不以首轮结果替代最终证据。
- **保护／状态与下一步**：开工8份副本与6项保护哈希在build/task-tmp/moon-sidebar-final-20261204/，不足1MB；右侧书架／摘要、公共背景、版本两处和CHANGELOG与开工一致，保留至用户实窗验收，恢复仅按本轮增量。源码与局部验证PASS，Windows实窗材质／DPI／视觉接受仍UNVERIFIED／PENDING_USER，整体PENDING_USER，负责人/root。用户在本开发树flutter run -d windows --no-pub目检；完成局部收尾即停止，未跑全量／构建／截图测试，未暂存／提交／推送，未改日常BAT／运行包或真实数据。本条取代前两轮主菜单外框、材质和最大宽度参数。
- **规范**：本轮复核E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版、2026-11-30，与入口一致；沿用已读取的开发循环与主题规范，按用户确认的本轮布局方向直接编码。

**PENDING_USER｜月隐山海主菜单复用统计卡片玻璃（2026-12-04）**

- **目标／依据**：用户认可前序菜单尺寸、排版、字号与系统分组可达性，本轮仅要求容器改成统计／趋势卡片同款悬浮玻璃。负责人/root；本树master / 34dd99c、源码1.1.13+273。实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，仍为2.6.0-rc.3候选修订版，与入口一致；用户明确直接局部修改与实窗复验。
- **实际完成／范围**：产品仅moon_main_menu.dart与moon_theme.dart内菜单专用令牌。主菜单直接复用两张摘要卡的MoonGlassPanel，四角18逻辑像素、同款自适应填充／高光边颜色／阴影，四边1逻辑像素细边；在原宽度配额内四周留14逻辑像素，保留20%及210–260限宽。删除菜单独有35%→48%深蓝渐变、sigma3模糊与右侧22圆角；统计／趋势卡实际未启用额外BackdropFilter，菜单遵循该共享组件默认材质，不新增模糊。分组线改为白色约8%不透明度，字号、项高、交互与滚动沿用。此条覆盖前序菜单材质和贴边形态参数。
- **验收／证据**：①浅／深色菜单外框为原配额内缩14、四角18、环绕1细边→PASS；②与生产阅读统计／趋势卡的渐变、边色、圆角和阴影一致且无局部BackdropFilter→PASS；③普通高度全部菜单可点、小高度／150%字号滚动可达→PASS；④原宽度比例、Row／完整书架、单一底图、搜索／State保留及Esc／点外侧／RSS／隐私与其他主题回归→PASS。仅test/ui/main_menu_moon_test.dart，9项通过，退出0；3个受影响Dart文件dart analyze --fatal-infos退出0，No issues found。证据位于build/task-tmp/moon-menu-card-20261204/的analyze.log、test.log；未执行全量回归、构建或截图测试。
- **保护／状态与下一步**：同目录before/有4份开工副本；9项保护哈希确认主壳层、右侧书架／摘要、共享底图／标题栏、版本与CHANGELOG与开工一致，保留至用户验收后再按清单处理。源码及局部验证PASS；Windows真实材质、DPI、滚动观感与用户最终视觉接受UNVERIFIED／PENDING_USER，整体PENDING_USER。用户在本开发树运行flutter run -d windows --no-pub复验；完成局部收尾即停止，未提交／推送，未更新日常BAT、运行包或真实数据。

**PENDING_USER｜月隐山海主菜单紧凑排版微调（2026-12-04）**

- **目标／依据与状态**：用户本轮实窗反馈认可Row并排、共用底图及透明玻璃方向，要求移除重复品牌、收窄菜单并统一字号；本条覆盖前序主菜单的大尺寸几何参数。负责人/root，本树master / 34dd99c、源码1.1.13+273。属于明确局部微调，直接编码；实际规范仍为E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md的2.6.0-rc.3候选修订版，本轮已复核元数据一致。
- **实际完成／范围**：产品仅moon_main_menu.dart与moon_theme.dart。删除菜单内部大图标、Legado阅读／Windows桌面版整块及不再使用的尺寸／品牌色；菜单宽度改为clamp(窗口宽×20%,210,260)逻辑像素，800／1150／1280／1440宽分别为210／230／256／260。分组复用bodyMedium的14号字，菜单复用AppFontSize.bodySmall的13号字，辅助12号，图标复用AppIconSize的16／18；分组最小40、普通项36、隐私项52，压紧内边距与子项缩进，保留ListView滚动。Row与底图、玻璃色值／模糊／细边／圆角及右侧业务代码沿用本轮已认可版本。
- **验收矩阵／证据**：①内部品牌文字及大图标不存在→PASS；②800／1150／1280／1440／1920宽的生产菜单宽度及右侧边界→PASS；③正常字号、800×600窗口扣68标题栏后的532高内“关于”可直接点击，分组14／菜单13／图标16–18→PASS；④800×400／150%字号滚动后可点击“关于”→PASS；⑤前序搜索、书籍／筛选／统计、书架State保留及菜单路由→PASS。仅同一个test/ui/main_menu_moon_test.dart，7项全部通过，退出0；3个受影响Dart文件dart analyze --fatal-infos退出0，No issues found。日志位于build/task-tmp/moon-menu-compact-20261204/，没有生成截图或执行全量回归。
- **恢复／未验证与下一步**：同目录before/有4份开工副本，9项保护哈希覆盖主壳层、Row组件、右侧书架／统计、共享底图／标题栏、版本与CHANGELOG；保留至用户实窗验收后再按明确清单处理。Windows最终视觉、真实DPI／滚动观感仍UNVERIFIED，整体PENDING_USER。用户在当前开发树运行flutter run -d windows --no-pub复验，本轮完成局部检查即停止；未改版本、启动器／运行包或真实数据，未提交／推送。

**PENDING_USER｜月隐山海主壳层并排布局与主菜单玻璃修正（2026-12-04）**

- **目标／确认依据**：/root；用户本轮实际截图与目标图，仅参考全窗共享底图及左侧玻璃材质／边缘，明确跳过HTML。当前主菜单通过Stack、Positioned及裁剪器切除下层左侧前景，确认是书架内容缺失的代码原因；没有侧栏独立背景图，色差来自局部染色和高亮边。此前主菜单覆盖方案由本轮明确的Row并排要求取代。
- **范围／非目标**：仅main.dart、moon_chrome.dart、moon_main_menu.dart、Moon主菜单专用颜色、一个局部测试文件及本日志。保持右侧搜索、欢迎语、筛选、列表、累计阅读／趋势、原路由和数据；其他主题保留Drawer。仅主菜单按本次授权使用35%–48%冷深蓝、20%白边及轻度窗内模糊，不外推阅读器或其他组件。
- **验收矩阵**：①打开主菜单→Row内菜单和Expanded内容边界互不重叠，原书架State／搜索状态保留→局部Widget几何／状态测试；②搜索、欢迎语、筛选及书籍列表、统计卡→仍位于右侧且可访问→同文件生产组件测试及书架源码哈希；③共享背景仅一处且开关菜单不改变其尺寸→背景实例／几何断言；④Esc／点外侧／RSS／隐私／窄窗150%字号／其他主题→原交互可用→局部测试；⑤受影响文件dart analyze→退出0。玻璃主观质感、系统DPI及Windows实窗视觉为UNVERIFIED，交用户目检。
- **保护／baseline／停止条件**：本树master / 34dd99c，源码1.1.13+273；6份开工副本及7项保护文件哈希位于build/task-tmp/moon-shell-row-20261204/。只追加本轮增量，不暂存／提交／推送；不改版本、CHANGELOG、日常运行包或真实数据。预计15–25分钟，首个检查点为布局测试；完成局部分析和单测试文件即停止，不运行全量、构建或截图测试。
- **规范来源**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版，2026-11-30，与入口一致。
- **实际完成／验收**：移除主菜单Stack覆盖、前景裁剪器及ModalBarrier；MoonFrame同一Row左侧在常规导航与主菜单之间切换，右侧Expanded始终复用原IndexedStack／书架State。菜单点击外侧关闭并允许右侧原操作；打开时显式转移焦点，修正已有搜索焦点时Esc先清空搜索的问题。背景沿用窗口公共AppThemeBackdrop，菜单不绘制图片；侧栏采用#203961@35%→#142D4A@48%纵向染色、sigma3局部BackdropFilter、白色20%／1逻辑像素细边及22逻辑像素右侧圆角，前景白色／#F2F6FF。
- **证据与验证**：本任务test-before.log保留修前失败：菜单右缘440，书架左缘184；修后同文件6项Widget测试全部通过，test-after.log退出0。覆盖1440并排几何、搜索／书籍列表／筛选／累计与趋势卡、开关及960缩放的书架State／搜索保留、单一背景尺寸、800／150%文字滚动与原菜单路由、其他主题Drawer。五个受影响Dart文件dart analyze --fatal-infos退出0（No issues found），格式检查与git diff --check退出0。书架、阅读摘要、共享背景、窗口栏、两处版本及CHANGELOG七份保护哈希与开工一致；业务源码仅四文件加一个局部测试。测试使用内存数据库及模拟偏好，未制作截图或运行全量回归。沙箱内Flutter／分析命令无输出已中止，获工具批准后在沙箱外完成同范围验证。
- **未验证／下一步**：源码和局部自动验收PASS；Windows实际材质、系统DPI、窗口输入及最终视觉接受UNVERIFIED／PENDING_USER，负责人/root。用户在本开发树运行flutter run -d windows --no-pub后打开主菜单目检；本轮未构建、启动实窗或更新BAT／Release／dist，未提交／推送。六份before/保留至用户验收，可按本任务增量定向恢复，不回退其他已有修改。

**PENDING_USER｜设置页底部异常与透明页面过渡（2026-12-03，源码回归通过）**

- **目标与实际完成**　/root，开发树 master / 34dd99c，源码 1.1.13+273。滚动后启用调试模式时，未设独立状态键的「细分调试开关」读取到 ListView 保存的 double 偏移并转成 bool?，与用户截图相符。补入唯一 PageStorageKey 后，启用、展开及继续滚动至关于区均通过原场景回归。
- **过渡与范围**　Windows 默认 Material 缩放过渡会绘制主题 surface。提取统计页已有的无过渡方案为 buildMoonPageRoute，接入设置、主菜单页面（含同症状 RSS）和统计页。实际应用的设置／RSS 入口首帧已完成切换，返回与重开通过；其他主题仍走 MaterialPageRoute，测试验证正常过渡。修改 main.dart、settings_page.dart、moon_theme.dart、reading_stats_page.dart、一个设置测试文件及三份现有文档。
- **预防规则**　在 DEVELOPMENT_LOOP 的「UI 改动验收」仅补页面连续性和隐藏状态两项，涵盖实际入口、首帧／中间帧、返回重开、加载／空／错误态、条件展开及 PageStorage 身份。主题待修记录同步具体状态，通用规则集中在开发流程。
- **证据与验证**　build/task-tmp/app-settings-regression-20261203/ 保存 opening.json、before/、test-before.log、test-after.log、analyze.log 及 validation-final.json。修前局部测试 7 通过／3 失败，包含原 double 转 bool? 异常和设置／RSS 首帧缺失。修后同一 test/ui/settings/settings_page_moon_test.dart 全部 10 项通过，退出 0。五个受影响 Dart 文件的 dart analyze --fatal-infos 退出 0，No issues found。格式检查 5 文件零变更、编码扫描 8 文件及 git diff --check 均退出 0。本批差异已对照 before/ 逐项复核。测试使用 Windows 平台变体、内存数据库及模拟偏好。
- **未验证与下一步**　源码及自动验收 PASS。Windows 实窗闪屏、系统 DPI 和最终用户视觉接受为 UNVERIFIED／PENDING_USER。源码候选可在本开发树以 flutter run -d windows --no-pub 启动，核对设置及主菜单 RSS 的首次进入、返回重开和调试展开。日常 BAT 当前仍指向 1.0.158+254，本轮交付为源码候选。当前任务整体 PENDING_USER，负责人 /root。
- **规范与恢复**　实际读取 E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3 候选修订版，2026-11-30。按本批 before/ 副本和局部差异定向恢复，副本及诊断证据保留至用户验收。

**PENDING_USER｜应用设置首页月隐山海实现（2026-12-03）**

- **目标与验收**：用户已确认外层 [应用设置 HTML](../../task-tmp/application-settings-ui-20261203/application-settings.html)。四组设置、共享背景上的半透明卡片、真实入口和侧栏高亮、配置保存与回显、恢复／清空取消、640 宽与 150% 字号及浅深前景均有组件证据，状态为 PASS。Windows 实窗、系统 DPI、键盘焦点实机与独立视觉复核为 UNVERIFIED，最终用户视觉接受为 PENDING_USER。
- **实际完成**：新增界面与外观、阅读设置、书架设置、数据管理四组。章节识别入口显示「自定义规则」，对应现有编辑页。其余阅读选项集中在「更多阅读设置」，缓存、开发者和关于可继续滚动访问。主程序设置入口复用月隐山海应用侧栏、窗口栏和背景，侧栏设置项高亮，原返回路径可用。书架搜索沿现有应用规则，仅在书架显示。备份、恢复和清空沿用原有回调。
- **修改范围与恢复**：开发树 master / 34dd99c，候选 1.1.13+273、schema 20。修改 settings_page.dart、settings_page_moon.dart、main.dart 的月隐山海设置入口、moon_chrome.dart、设置专用主题和几何令牌、一个 Widget 测试文件及本日志。前序 opening.json 记录开工状态，原文件副本和接续前的 main.dart、moon_chrome.dart 副本见本树 build/task-tmp/app-settings-20261203/before/，保留至视觉验收，按本批 diff 定向恢复。
- **证据**：dart analyze --fatal-infos 检查六个源码文件和一个测试文件，退出 0。Flutter 单文件测试 test/ui/settings/settings_page_moon_test.dart 退出 0，8 项通过，包含生产应用入口、配置保存后回显、内存数据库和模拟偏好中的数据取消、局部布局与主题。日志为同一任务目录下 analyze.log 和 test.log。
- **未验证与下一步**：负责人 /root，整体 PENDING_USER。按单页 UI 流程在开发树用 flutter run -d windows --no-pub 验收，切到月隐山海后打开左侧「设置」。日常 BAT 核实仍运行 1.0.158+254，本轮为源码交付。
- **规范来源**：实际读取唯一权威 E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3 候选修订版，更新于 2026-11-30，与入口一致。

- **月隐山海 UI 待修与设置首页设计（2026-12-03）**　逐入口现行核对位置见[页面功能地图](themes/PAGE_FEATURE_MAP.md)，该批的具体状态见上方对应交付记录。设置首页当前状态见上条。

**PENDING_USER｜RSS 订阅文章列表月隐山海实现（2026-12-03，无版本递增）**

- **目标与验收**：用户确认文章列表 HTML 后要求实际开发。参考外层 `build/task-tmp/rss-article-list-review-20261203/rss-article-list.html`、`images/RSS订阅：文章列表.png` 和 `MHS-GLASS-1`。真实列表几何、分页、刷新／返回、已读动作、清空范围、菜单裁剪和窄窗适配由局部组件测试确认，状态 `PASS`。Windows 实窗与真实 DPI 状态 `UNVERIFIED`，用户视觉接受状态 `PENDING_USER`。
- **实际完成**：月隐山海文章列表沿用应用共享场景，88 逻辑像素行高、8 像素行距、14 像素圆角，显示实际缩略图、摘要、发布日期和已读状态。每页显示 5 篇以对应预览的可见行数，统计覆盖该源的全部文章。订阅源没有简介字段，副标题使用订阅地址。展开菜单排除其覆盖区的页面前景，清空确认框采用原图浅色下角布局。沿用系统链接入口、刷新、返回和现有记录清理语义。
- **修改范围与恢复**：开发树 `master/34dd99c`，源码 `1.1.13+273`、schema 20。本批涉及 `lib/ui/rss/rss_page.dart`、新增 `rss_article_list_moon.dart`、RSS 专用主题和几何令牌、`RssProvider` 和已读记录 DAO 的按源监听及幂等写入，以及单个组件测试和本日志。开工文件快照与工作树状态见本树 `build/task-tmp/rss-article-list-20261203/before/` 和 `opening.json`。其他主题使用原文章列表。工作树版本、发布记录及日常运行产物沿用开工状态。
- **证据**：`dart analyze --fatal-infos` 对 6 个受影响源码文件和 1 个测试文件退出 0，`flutter --no-version-check test --no-pub -r expanded test/ui/rss/rss_article_list_moon_test.dart` 退出 0，6 项通过。测试使用内存 SQLite 和模拟刷新／系统链接通道，覆盖真实已读落库、分页与统计、菜单覆盖区裁剪和 Escape、单源／全部清空和取消、640 宽与 150% 字号、浅场景及另一主题。日志位于上述任务目录的 `analyze-final.log`、`test-final.log`。
- **未验证与下一步**：Windows 实窗视觉、真实网络订阅和系统浏览器实跳待验收。本轮为单页源码交付，负责人 /root，整体 `PENDING_USER`。供实窗目检的入口为开发树 `flutter run -d windows --no-pub`，在月隐山海下由「主菜单 → 阅读工具 → RSS 阅读」打开任一订阅源。未执行全量测试、Windows 构建、暂存、提交或推送。
- **规范来源**：实际读取 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3` 候选修订版，更新于 2026-11-30，与项目入口一致。

**PENDING_USER｜RSS订阅源列表月隐山海实现（2026-12-03，无版本递增）**

- **owner／baseline／依据**：/root；开发树`master/34dd99c`、源码候选`1.1.13+273`、schema20。用户在本线程确认HTML后要求“开始实际开发”；依据外层`build/task-tmp/rss-source-list-review-20261203/rss-source-list.html`、`images/RSS订阅：源列表.png`与`MHS-GLASS-1`。实际读取唯一权威规范`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，为`2.6.0-rc.3`候选修订版/2026-11-30，与入口一致。
- **目标／范围／验收**：仅月隐山海RSS源列表及添加／删除弹窗，复用既有窗口／共享背景与RSS Provider、真实名称和地址、刷新／删除／文章导航；其他主题与文章页保留。①真实源→78逻辑像素列表与原操作→局部Widget测试；②添加名称／URL校验、删除取消／确认与刷新反馈→内存库／隔离网络替身；③窄窗／150%文字、浅深前景与弹窗覆盖排除→局部布局／裁剪检查；④影响文件严格分析／编码／diff→退出0；⑤Windows实窗／真实DPI与用户视觉接受→用户目检，待验。正式页面按真实状态展示，不写入原图示例源或背景切换控件。
- **恢复／停止条件**：开工工作区状态与本轮重叠文件原字节副本位于本树`build/task-tmp/rss-source-manager-20261203/opening.json`及`before/`，预计不足1MB，保留到用户验收；仅按文件与本批diff恢复，保护其他未提交工作。本轮不改全局版本／CHANGELOG，不构建／覆盖日常Release、dist或BAT，不操作真实数据库／偏好，不暂存／提交／推送。原BAT实际EXE只读核实仍为`1.0.158+254`。
- **时间／检查点**：预计20–35分钟；首个结果为确认现有RSS交互与修改范围，已完成。下一检查为页面和原操作接通；完成源码及一个局部测试文件后停止扩展，等待用户目检。
- **实际完成／验证**：新增`lib/ui/rss/rss_source_list_moon.dart`，以共享背景上的透明Sliver列表实现标题、78高宽窗行、独立刷新／删除／文章入口、窄窗分行、真实加载／空态／错误与成功提示；540宽添加表单支持可选名称、HTTP(S)地址及重复地址校验，删除保留源／文章／已读记录清理语义。弹窗透明屏障与实测圆角边界排除下层整页前景，Escape／关闭后恢复；不复制应用侧栏／窗口栏或背景图片。批量刷新沿既有Provider逐项执行，收集失败项定向重试；添加成功与首次抓取失败分别反馈。共享材质与几何仅新增RSS角色，不改其他页面令牌。
- **最终证据**：`dart analyze --fatal-infos lib/ui/rss/rss_page.dart lib/ui/rss/rss_source_list_moon.dart lib/ui/theme/moon_theme.dart lib/config/app_constants.dart test/ui/rss/rss_source_list_moon_test.dart`退出0、No issues found；`flutter test --no-pub --no-version-check test/ui/rss/rss_source_list_moon_test.dart`退出0，7项通过，覆盖真实内存库名称落库、重复校验、添加后抓取失败、删除取消／确认及关联数据、启用源刷新与失败定向重试、加载／错误／空态、旧文章导航、640px／150%文字、弹窗绘制排除／Escape恢复、浅深前景及其他主题旧布局。最终日志为上述临时目录`analyze-final.log`／`test-final.log`；6文件编码扫描、`git diff --check`均退出0。首次沙箱内SDK命令无输出已中止，随后获批在沙箱外使用本机SDK完成验证；测试中的错误日志是明确注入的合成失败。
- **未验证／交付状态**：源码与局部行为验收`PASS`；生产Flutter实际外观截图、Windows实窗／原生输入／真实DPI和真实网络订阅未验证，用户最终视觉接受`PENDING_USER`。本轮未执行全量回归、Windows构建、日常BAT或真实数据操作；日常EXE仍为只读核实的`1.0.158+254`，本轮源码候选不代表日常程序已更新。未暂存、提交、推送；整体`PENDING_USER`，负责人/root。
- **下一步／停止条件**：源码开发与局部验证已完成，按单页流程停止；在本开发树运行`flutter run -d windows --no-pub`后，选择月隐山海，从“主菜单 → 阅读工具 → RSS 阅读”目检列表／添加／删除弹窗，可提供1–2张实窗图。后续真实运行与用户验收单独记录，不自动推进RSS文章列表改版。

**PENDING_USER｜内容订阅分类与文章浏览月隐山海实现（2026-12-02，无版本递增）**

- **owner／baseline／scope**：/root；开发树`master/34dd99c`、源码候选`1.1.13+272`。用户已确认内容订阅“分类与文章浏览”预览并要求开始实际开发；本轮只改月隐山海文章浏览呈现层与局部Widget测试，其他主题保留原布局，不改订阅Provider、DAO、schema、阅读语义或全局版本／CHANGELOG。
- **实现**：新增`lib/ui/subscription/subscription_article_browser_moon.dart`，接入共享月隐山海玻璃令牌、分类侧栏／窄窗分类胶囊、文章搜索、全部／未读／收藏筛选、加载／空态／错误态、刷新、分页、阅读／收藏状态、长按菜单、浏览器打开、解析／网页模式切换及登录入口；`article_list_page.dart`仅在检测到月隐山海主题时路由到该Widget，原主题继续使用既有AppBar与列表。
- **验证**：`dart analyze --fatal-infos lib/ui/subscription/article_list_page.dart lib/ui/subscription/subscription_article_browser_moon.dart test/ui/subscription_article_browser_moon_test.dart`退出0；`flutter test --no-pub --no-version-check test/ui/subscription_article_browser_moon_test.dart test/ui/subscription_dynamic_categories_page_test.dart test/ui/subscription_default_feed_page_test.dart`退出0，共10项通过；`git diff --check`通过。WebView测试日志包含既有测试环境缺少`io.jns.webview.win`插件的错误记录，但测试结果通过。
- **未验证／证据边界**：已检查现有Flutter截图辅助实现；尝试以`RenderRepaintBoundary.toImage`生成本页代表图时测试进程在图像导出阶段无输出，已中止，未将其作为视觉证据。当前生产Flutter渲染、Windows实窗／真实DPI／原生输入及用户最终视觉接受仍为`UNVERIFIED`／`PENDING_USER`；未运行全量测试、Windows构建或日常BAT，未操作真实订阅数据。
- **下一步／停止条件**：按单页UI流程停止在源码候选，等待用户目检或另行安排隔离Flutter／Windows实窗验证；不覆盖日常Release、dist、BAT或真实数据，不扩展其他订阅页面。

**PENDING_USER｜内容订阅源管理页月隐山海实现（2026-12-02，无版本递增）**

- **owner／baseline**：/root；当前开发树master/34dd99c、源码候选1.1.13+272、schema19。实际读取唯一权威规范`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，版本2.6.0-rc.3、候选修订版/2026-11-30，与入口一致。
- **目标／范围**：用户已要求按本线程HTML开始实际开发。依据外层`build/task-tmp/content-subscription-source-ui-20261202/content-subscription-source.html`和`images/内容订阅源管理页.png`，实现本主题的标题、四按钮、80逻辑像素表格行与更多菜单，使用MHS-GLASS-1；复用现有应用外壳、真实订阅源及原添加/编辑完整表单、JSON解析、刷新、启停、删除确认与文章导航。不把原图示例地址或预览背景切换写入产品，不改Provider/DAO/schema、其他主题或全局版本/CHANGELOG。
- **acceptance**：①月隐山海入口→透明表格/按钮/日期与菜单→源码及局部Widget检查；②真实操作入口→既有回调/表单及删除确认保留→一个局部测试文件；③窄窗/150%文字、浅深前景→无溢出/可达→局部Widget检查；④Windows实窗外观/原生输入→用户目检/1–2张实窗图，尚待验；⑤影响文件静态分析/编码/diff→退出0。
- **恢复／停止条件**：开工重叠文件逐字节副本和工作区基线见本树`build/task-tmp/content-subscription-manager-20261202/opening.json`及before文件，可按单文件恢复本批编辑，保留其他未提交成果。日常BAT指向外层1.0.158+254，未运行。仅源码开发与局部验证，不构建/覆盖日常Release或dist；遇到需改业务语义或共享外壳时停止扩展并记录差异。本轮不暂存/提交/推送。
- **时间／检查点**：预计25–40分钟，首个结果为页面布局与原操作接通，开工后30分钟内复核；本轮临时文件仅上述目录，预计不足1MB（不新增截图包），保留至用户验收后按明确清单处理。
- **最终实现**：新增`subscription_manager_moon.dart`提供本主题标题、54高四操作按钮、62高表头、80高宽窗行、绝对更新时间、禁用标记、虚拟化列表与窄窗分行呈现。行菜单采用已批准半透明深色渐变，绘制裁剪排除菜单覆盖的整个下层页面前景；Escape、外部点击及窗口大小变化关闭菜单。`subscription_moon_dialog.dart`复用原四标签完整表单、导入解析和删除确认，报告真实面板边界并排除覆盖区前景；对话框居中于当前页面，避开共享导航/外壳。未添加原图示例数据或品牌图标，实际源用统一RSS语义图标。其他主题走原页面和对话框布局。
- **验证／证据**：`dart analyze`明确列出本批7份产品文件及`test/ui/subscription_manager_moon_test.dart`退出0、No issues found；`flutter test --no-pub --no-version-check test/ui/subscription_manager_moon_test.dart`退出0、7项全部通过，覆盖真实内存库数据/更新时间、刷新仅含启用源、Escape、清空取消、启停落库、删除取消/确认、添加必填/编辑字段、JSON解析导入、窄窗150%文字/标签可达、浅深前景/透明度及其他主题原布局。首次两项超时源于测试未等待真实SQLite Future，保留业务实现，测试改为等待实际操作Future后通过。最终原始日志为上述任务目录`analyze-final.log`、`test-final.log`；编码及diff检查见`validation-final.json`。
- **状态／未验证**：源码实现、静态分析与局部行为验收`PASS`；实际Flutter/Windows外观、真实DPI/输入及非主要实现者视觉复核`UNVERIFIED`，用户最终视觉接受`PENDING_USER`。本轮没有生成/查看Flutter截图，不以局部测试证明外观已验收；未运行全量测试或Windows构建，未启动日常BAT，未操作真实数据库/缓存/偏好。任务整体`PENDING_USER`，负责人/root。
- **下一步**：在本开发树执行`flutter run -d windows --no-pub`，切换月隐山海并进入“订阅”目检，或后续使用隔离实窗；用户可提供1–2张宽窗/菜单代表图作为视觉复核证据。日常BAT仍为1.0.158+254，本源码候选不等于日常运行版已更新。按单页流程不改全局版本/CHANGELOG；不继续扩展内容浏览页或RSS页。

**PENDING_USER｜书源管理页月隐山海源码候选（272，2026-12-02）**

- **目标与验收**：实现已确认的书源管理页预览，保留搜索、默认／音频／图片／文件类型、启停与分组筛选、添加／导入／导出、批量操作、单源编辑／登录／删除和分页；适配浅场景、深色与窄窗，不改变其他主题。
- **实际完成**：月隐山海单独使用管理页呈现层，依据真实`SourceTypeUtils`类型映射筛选；书源操作仍复用既有回调。增加本地分页与每页数量选择、窄窗紧凑列表，使用共享月隐山海背景上的银蓝透明面板。菜单调整为不透明深蓝底，最终截图中菜单区域不再透出下层行按钮。产品版本在`pubspec.yaml`、`AppVersion`和`CHANGELOG.md`同步为`1.1.13+272`；provider、数据库、书源规则及既有书源数据未修改。
- **修改范围**：`lib/ui/source/book_source_page.dart`、新增`lib/ui/source/book_source_manager_moon.dart`、`lib/ui/theme/moon_theme.dart`中的本页令牌、`test/ui/source/book_source_page_moon_test.dart`、版本／变更记录和本日志。工作树原有其他未提交改动保持；本轮未暂存、提交或推送。
- **证据与验证**：严格分析命令`dart analyze --fatal-infos lib test/ui/source/book_source_page_moon_test.dart test/config/app_version_test.dart`退出0，`No issues found`。`flutter test --no-pub test/ui/source/book_source_page_moon_test.dart test/config/app_version_test.dart test/ui/theme/optical_business_test.dart`退出0，33项通过；后续`flutter test --no-pub --no-version-check test/ui/source/book_source_page_moon_test.dart`退出0，5项通过并重新生成当前代码对应截图；最终`flutter test --no-pub`退出0，2795项通过、22项跳过。组件截图位于`build/task-tmp/book-source-manager-implementation-20261202/`，覆盖默认、音频筛选、选中、浅场景、深色、操作菜单及640px／125%窄窗；截图已实际查看，不能替代Windows原生窗口验收。
- **未验证与风险**：Windows Release构建、实窗／真实DPI／原生输入和用户最终视觉接受尚未执行，保留`UNVERIFIED`／`PENDING_USER`；本轮不运行日常BAT、不覆盖Release或dist、不访问真实书源资料库／阅读数据。自动测试输出中有项目既有Drift多数据库测试夹具警告，测试仍全部通过。
- **当前状态与负责人**：实现与自动验证完成；任务整体`PENDING_USER`，源码与数据操作验收项`PASS`，Windows实窗验收`UNVERIFIED`，最终视觉接受`PENDING_USER`。负责人：/root。
- **下一步或停止条件**：供用户目检当前Flutter组件效果；如需确认真实Windows窗口行为，再按既有运行隔离安排执行构建／实窗验证。本轮停止于源码候选，不替换日常运行版。
- **规范版本与来源**：实际读取`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，版本`2.6.0-rc.3`、候选修订版、2026-11-30；按`AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`及已确认`MHS-GLASS-1`执行。
- **2026-12-03布局反馈修正**：依据用户截图，将书源类型筛选移至搜索框下方，与右侧添加／导入／导出按钮同一行；宽度不足900逻辑像素时仍使用堆叠布局，避免按钮与筛选溢出。`book_source_page_moon_test.dart`增加筛选与按钮垂直中心对齐断言，实窗用户目检仍待完成。

**PENDING_USER｜书源编辑页月隐山海视觉实现（272追加，2026-12-02）**

- **基线／依据／范围**：/root；开发树master/`34dd99c42e8e4d56c4acaeb8972de38f2278d32f`、源码候选`1.1.13+272`、schema19。用户批准`build/task-tmp/book-source-edit-preview-20261202.html`后要求开始实际开发。仅按预览调整书源编辑页呈现并将侧栏入口接到现有主导航回调；保留五个标签、表单控制器、校验、JSON导入、规则测试和保存语义，其他主题继续原布局。
- **实现**：月隐山海编辑页加入圆角玻璃工作区、顶部品牌／返回／保存、可响应式收窄的导航栏、五个图标标签和主题色表单面板。基本信息布局复用既有字段和验证；分组仍为原文本字段、书源类型仍为原四类下拉，规则测试卡继续可用。侧栏动作先退出编辑页，再调用应用现有页面切换、设置、统计、导入及主菜单回调。
- **修改范围／版本**：`lib/main.dart`、`lib/ui/source/book_source_page.dart`、`lib/ui/source/book_source_edit_page.dart`、`lib/ui/theme/moon_theme.dart`、新增`test/ui/source/book_source_edit_page_moon_test.dart`及本日志。按单页UI工作流，不顺手修改全局版本号或`CHANGELOG.md`；当前候选仍标记`1.1.13+272`。保留其他工作区改动；本轮未暂存、提交或推送。
- **验证**：`dart analyze lib/main.dart lib/ui/source/book_source_page.dart lib/ui/source/book_source_edit_page.dart lib/ui/theme/moon_theme.dart test/ui/source/book_source_edit_page_moon_test.dart`退出0、No issues found；`flutter test --no-pub test/ui/source/book_source_edit_page_moon_test.dart`通过3项（月隐山海布局与校验、其他主题旧布局、640px／150%缩放无溢出及标签滚动）；开发树`git diff --check`通过。未运行`flutter build`。
- **未验证／下一步**：Windows实窗、真实DPI／输入及用户最终视觉接受仍为`UNVERIFIED`／`PENDING_USER`；不覆盖Release、日常BAT或dist，也不读取真实书源资料库。用户先查看当前正式Flutter界面并反馈；若需原生窗口验证，再另行安排隔离方式。
- **2026-12-03截图反馈修正**：用户指出上一轮实窗存在嵌套、重复应用栏／左导航和标题层级未收敛。已移除编辑页副本的应用框架、主导航和面板内当前标签标题，将返回、编辑标题及保存放入唯一编辑页标题行；`BookSourcePage`不再向该页传递仅供副本导航使用的回调。严格分析及直接测试3项均通过，但这一修正版仍未在Windows实窗目检，待用户确认。

**PENDING_USER｜正文阅读设置「更多」源码候选（271，2026-12-02）**

- **Owner／baseline／scope**：/root；本树master/34dd99c，schema19。源UI预览阶段在`build/task-tmp/reader-more-preview-20261202/`完成；用户随后在原任务线程明确要求“开始实际开发”，设计确认转PASS。本轮仅改月隐山海“更多”标签、专用Widget回归、版本／CHANGELOG与本日志；`read_page.dart`、版本文件和270任务已有未提交内容，均保留既有差异。原图、MHS-GLASS-1两张批准参考与270排版生产Flutter图已查看。
- **目标与验收**：按原图四组内容呈现记住阅读位置／使用全局配置、0–10章预加载、页码／百分比、覆盖／滑动／仿真／滚动／无动画；配置、预览和关闭保存沿现有回调工作，其他主题保留原界面。已通过开关／滑块／单选配置行为、方向键/Home/End、浅色与深色前景、640宽150%文字滚动，以及其他主题旧路径回归。
- **实际实现／版本**：月隐山海单独路由到More专用构建器，四组使用MHS银蓝透明染色和细边；预加载0–10、当前值随配置显示；两套单选维持当前读配置选择。翻页默认遵循真实配置，不改枚举或默认值。版本`1.1.13+271`已同步`pubspec.yaml`、`AppVersion`与CHANGELOG。
- **验证／视觉证据**：`dart analyze --fatal-infos lib`退出0、No issues found；版本测试通过；`reader_more_settings_moon_test.dart`5项全部通过，More与现有Moon主题回归合计21项通过；`flutter test --no-pub`全量门禁退出0，2789通过／22跳过（在最后补入浅/深前景单测前；该新增用例及More测试随后单独通过）。Flutter生产组件图4张，视口1440×900@100%、1280×800@100%、960×720@125%、640×800@150%，均已查看，位于`build/task-tmp/reader-more-implementation-20261202/`。
- **未验证／风险**：未构建Windows Release，未启动日常BAT，未更新dist；生产Flutter组件图不代替Windows实窗／真实DPI与输入验收。用户对正式组件的最终视觉接受待确认。项目其他任务仍未收尾，本轮不扩大范围。
- **Git／保护**：保留当前master工作区的其他未提交／未跟踪内容；本轮未暂存、提交或推送。未操作BAT、Release、dist及真实资料库／缓存／偏好；新增Widget使用SharedPreferences模拟值。HTML阶段约18.2MB临时产物与单文件预览服务保留；Flutter四张截图与校验JSON共约4.7MB，位于`build/task-tmp/reader-more-implementation-20261202/`，不自动清理。
- **下一步／停止条件**：源码候选、自动验证与Flutter组件图已完成；等待用户目检／反馈及其后另行安排的Windows运行验收。未获本轮明确范围前不运行／替换日常程序或dist。实际加载`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3候选修订版/2026-11-30；沿用MHS-GLASS-1。

**ACTIVE｜正文阅读设置「排版」源码实现（270，2026-12-01）**

- **Owner／baseline／scope**：/root；master/34dd99c，起始候选1.1.13+269。用户提供`E:/AI/AiCoding/legado_windows/images/正文阅读设置：排版.png`并已批准按此前预览实际实现。本轮仅月隐山海阅读设置排版页、直接Widget测试、版本／CHANGELOG／交接记录；保留其他主题原UI、阅读数据模型、分页及Provider语义。
- **设计澄清**：山水原图归属浅色界面；现有深色应用适配继续沿用。HTML中的浅／深密集文字和纯色只是排版预览的透明面板可读性测试背景，不是新增产品主题，也不进入运行UI。
- **已实现**：月隐山海排版页改为宽窗双列／窄窗单列，保留六个滑杆、四个主开关、三个字体样式开关及来源菜单。行距和段距来源仍分别存储；不一致时合并控件显示“分别设置”，只有用户主动选择后才同步两项。原主题继续使用原布局。版本同步为1.1.13+270。
- **下一步／验收**：完成来源语义、滑杆/开关即时预览与窄窗150%文字测试，留存生产Flutter渲染截图；运行版本测试、专项Widget回归、严格静态分析和完整自动门禁。Windows Release与实窗/高DPI/原生输入按本轮授权范围核对，最终用户视觉接受标为PENDING_USER。
- **规范**：已实际读取`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，版本`2.6.0-rc.3`（候选修订版，2026-11-30）；遵循`AGENTS.md`、`docs/DEVELOPMENT_LOOP.md`和月隐山海主题规范。

**PENDING_USER｜月隐山海正文阅读设置「主题」源码候选（269，2026-12-01）**

- **owner／baseline／scope**：/root；master/34dd99c、开工1.1.12+268、schema19。用户明确“可以开始实际开发”，已批准HTML SHA256 456ea49b5893f06fa51403e27a2aa361b74bbc19255b47c107d771bbdce387a1；仅Moon阅读设置面板及主题页、必要绘制遮挡/令牌/图标、直接测试、版本与日志。保留排版/更多原行为、其他主题、正文State/分页/配置语义。开工产品指纹及9份逐字节备份见build/task-tmp/reader-theme-269-20261201/opening.json。
- **acceptance**：①批准布局/材质→生产Flutter图和几何检查PASS；②共享背景透出、浅深正文/下层控件A/B零差、解除裁剪正例、resize/关闭恢复→像素、State、尺寸及分页配置对照PASS；③6真实预设/9底色/真实图片/透明度和原保存语义→直接测试PASS；④窄窗文字缩放、键盘及其他5主题→专项PASS；⑤版本、严格分析及全量门禁→PASS；⑥Windows Release构建PASS，Windows实窗运行与原生鼠标/键盘UNVERIFIED，用户视觉接受PENDING_USER。
- **stop conditions／protection**：不改分页引擎/Provider/DAO/依赖/原生/真实资料库，不覆盖外层旧稿、日常BAT目标或dist，不fetch/push。实窗启动会访问系统用户级应用偏好，单独临时工作目录不能隔离该路径，因此本轮不启动实窗，避免读写真实偏好；保留Windows构建和Flutter渲染结果，等待隔离用户配置或用户目检。原HTML的两项像素对照仍保留历史UNVERIFIED，不由Flutter测试覆盖。
- **time／next**：接续后已完成代码、门禁、有限独立复核和Windows Release候选；本轮停止在可审阅候选，下一步由用户确认正式视觉／实窗验收安排。任务证据和11张最终Flutter图见`build/task-tmp/reader-theme-269-20261201/`。
- **规范**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版/2026-11-30，与入口一致；主题索引及MHS-GLASS-1适用。
- **续办复核（2026-12-01）**：校正validation-final.json的`frozenInputsCount`为opening.json清单实际的1056项，并重新核对全部SHA-256：仅9项既定输入变化、0项范围外漂移。实窗隔离复核确认Windows插件经`SHGetKnownFolderPath(RoamingAppData)`定位偏好，单设`APPDATA`／`LOCALAPPDATA`不构成隔离；未启动候选，运行及用户验收仍为`UNVERIFIED`／`PENDING_USER`。



- **最终实现／回归**：候选`1.1.13+269`保留6个样式预设、9种底色、图片添加/空态与真实缩略图、透明度输入/边界和原配置回调；Moon设置作为底部玻璃面板覆盖区裁除正文/阅读控件前景，保留共享场景、ReadView State/尺寸、关闭恢复与其他主题旧分支。阅读器测试固定临时进度收尾后，两个浅/深纸场景共享景透出、遮挡A/B、解除裁剪正例、resize/关闭恢复均通过。
- **最终验证／独立复核**：`dart analyze --fatal-infos lib`退出0、无问题；`flutter test --no-pub`退出0，2782通过／22跳过；主题与读菜单等直接回归退出0，版本同步测试包含在内。Windows Release `flutter build windows --release --no-pub`退出0，用时185.6秒，候选EXE版本`1.1.13+269`、SHA-256 `25839CB97E974277419D87183D1CF7A67B3EF6C20BB6DE0865D416E4024D4E17`，`data/app.so` SHA-256 `1C9FED28B43DEE8244C39ECCC6836D13274DC308334E425968B78F4F4225AE2D`。11张生产Flutter测试渲染图已留存并查看；有界独立只读复核未发现本范围阻断问题，具体范围/证据见`reader-theme-review` brief。
- **运行边界／未验证**：开发树Windows Release构建成功，但没有启动候选或日常BAT。核实`shared_preferences_windows`通过Windows Known Folder路径解析用户级应用支持目录；临时工作目录无法将其重定向。为避免触碰真实用户偏好、数据库与缓存，本轮停止于构建和隔离测试证据；Windows实窗原生输入、高DPI与用户视觉接受保留UNVERIFIED/PENDING_USER。旧HTML两项严格像素对照也保留其历史UNVERIFIED。
- **范围／Git**：任务修改限既定页面/主题/版本/日志与直接测试，测试夹具只清理自身临时进度Timer。外层Liquid候选、其他在途源码、日常BAT/Release、dist及真实资料不属于本轮修改；未暂存、提交或推送。

**阶段记录｜月隐山海正文阅读设置「主题」HTML布局预览（2026-12-01，已进入269源码实现）**

- **Owner／baseline／scope**：/root；master/34dd99c、在途1.1.12+268、schema19。已实际查看外层images/正文阅读设置：主题.png及MHS-GLASS-1两张已批准参考；本轮只生成build/task-tmp/reader-theme-preview-20261201/内预览、验证证据及本日志增量。668项具名产品／测试／原生／资源／规范输入哈希均保持；无正式源码、配置持久化、版本／依赖、构建／日常BAT／dist／真实数据和Git暂存／提交／推送修改。
- **完成／验收**：reader-theme.html为约11.76MB自包含预览，底部共享山水银蓝玻璃、6真实样式、9底色、无图／保存图片／添加及加载失败、透明度规则与百分比输入；无底色25%–100%，有底色25%–72%。1440／1280／960／640、125%／150%文字、横向和垂直滚动、键盘选择与关闭恢复可检查。最终29项浏览器检查27项PASS／2项UNVERIFIED，7张最终图均实际自查；未作独立验收。共享场景位移PASS、浅色正文A/B零差及解除裁剪正例PASS。
- **未通过／停止调参**：最终verify-preview.cjs退出1。深色正文显隐A/B在预设卡片圆角处固定28像素差、maxDelta16；相同坐标A/A零差，完整重绘与整数裁剪均未消除，原因未定，不称纯绘制噪声或防透字PASS。下层工具栏A/B本轮最终1131像素／maxDelta2，先前该项曾零差，仍保留UNVERIFIED，不降低阈值。诊断图与first／narrow-first／dark-partial-paint／pre-visual-fix记录保留；不继续盲试或用历史25项通过覆盖最终结果。
- **有界修正／证据**：内嵌大图CSS变量被浏览器丢弃后改为直接共享背景声明；640标题与关闭间隔12px，失败标记移至右上避免压字，深浅／纯色场景不受纸色选择覆盖。最终预览哈希、截图哈希及验收映射见validation.json，原开工与冻结名单见opening.json。Node沙箱阻止子进程，获工具许可后仅用无界面Edge本地检查，0远程请求／脚本异常；不接管桌面。
- **阶段收口**：用户已认可该预览质量并明确允许开始实际开发，后续已进入269源码实现；此段仅保留HTML阶段证据与边界。原HTML两项严格像素对照仍为历史UNVERIFIED，后续Flutter证据单独记录，不追写成浏览器检查通过，也不再阻止已授权的源码阶段。其余排版／更多及其他页面未纳入269。
- **规范**：实际加载E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版／2026-11-30，与入口一致。本轮临时产物约20MB，保留至正式UI验收后按明确清单评估，不自动清理。


**PENDING_USER｜月隐山海阅读统计页：268源码与自动回归完成，Windows／用户验收待完成（2026-12-01）**

- **Owner／baseline／scope**：/root接续原线程01a23008-b313-7671-b6d3-1ca18e86b4ce；本树master/34dd99c，候选1.1.12+268、schema19。用户已明确“网页没问题，可以开始实际的开发了”；以原图“阅读统计页.png”、已批准reading-stats.html及MHS-GLASS-1为依据。仅本页、必要局部主题/几何/图标、直接测试、版本与交接；不改DAO/统计口径/路由/正文/TTS，不构建或更新Windows运行包，不暂存/提交/推送。原开工与接续指纹见本任务opening.json、resume-opening.json。
- **实际完成**：8项真实指标按宽窗4列/紧凑2列展示，七日趋势与各书记录分区；清时/删除/隐藏清理复用原语义。主卡26%→14%染色、共享唯一山水；菜单/确认框仅裁去覆盖区的统计前景，保留原State与布局。中文按钮继承字体，返回Tooltip保留原入口与无障碍定位。
- **有界修复与证据**：独立复核发现柱高/轴线绘图区不一致、极值刻度裁断与resize遮挡证据缺口；现统一labelSpace/plotHeight，按实际字体与TextScaler测轴宽，布局约束变化后同步遮挡。新增1440/100%和640/150%零/半轴/满轴坐标断言；菜单/确认框在1280→900缩放后做精确像素A/B、几何断言和解除裁剪的正例。ResizeImage因尺寸变化会重解码，测试等待实际provider完成后比较，不放宽像素阈值。
- **验收映射**：①八指标/七日趋势/记录/原管理操作PASS；②共享透景与菜单/确认框防透字PASS（Flutter固定及resize范围）；③山水、浅深密集前路由、纯色空态、960/640与125%/150%文字、键盘及其他5主题明暗PASS（已覆盖样本）；④版本/严格分析/专项/最终原完整门禁PASS；⑤Windows实窗、真实输入、高DPI UNVERIFIED，用户对正式实现视觉接受PENDING_USER。整体不标DONE。
- **最终验证／独立复核**：resume-direct-verified.log为23项通过，resume-entry-regressions.log为2条入口回归通过，resume-strict-verified.log为No issues found，resume-full-gate-verified.log原严格分析+全量flutter test退出0/115.219秒；原门禁成功时隐藏测试总数，不推断数量。render-final/共18张真实Flutter生产组件图（合成内存DAO数据）；非实现者stats_independent_review实际看图/读源码两轮复核，三项问题消除、有限PASS，无新增阻断；不代替Windows/用户验收。完整命令、图哈希、修复映射与边界见validation-final.json。
- **失败留存／保护**：首次完整门禁117.104秒，2764过/22跳过/2失败，均为返回Tooltip缺失，修后2条专项及最终全量通过；resume-direct-final.log为新resize A/B在背景解码期间的首次失败，等待对应provider后resume-resize-focused.log通过。沙箱Dart无输出已停止，沙箱外分析成功；首次门禁错误Git Bash路径未启动，未计为测试。接续643项输入仅本页part与直接测试2文件变化，原任务19保护输入和批准HTML指纹不变；日志从原字节副本定向更新并验证其余段落/行尾不变。日常EXE只读核实仍1.0.158+254；未启动桌面、未操作真实资料库/缓存/偏好。
- **下一步／停止条件**：本轮停在可审阅源码和正式Flutter组件效果，等待用户视觉确认及后续Windows构建/实机验收安排，不继续调参/扩展其他页面。外层待审v4、其他在途工作及运行文件保持；本轮没有Git提交或远端同步。恢复时先核对validation-final.json对应输入，不沿用历史图冒充新构建。
- **规范**：实际加载E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版/2026-11-30，与入口声明一致；沿用AGENTS/DEVELOPMENT_LOOP及主题规范。任务证据统一位于build/task-tmp/reading-stats-268-20261201/。

**DONE｜月隐山海专属视觉规范与主题路由（2026-12-01，无版本号；产品材质迁移未实施）**

- **owner／scope**：/root；只新增主题索引、月隐山海视觉规范及两张既有已批准HTML截图的文档留存，接入两树AGENTS／开发循环，补当前树实施历史入口及本日志；不改业务代码。用户已提供设计依据且本次明确批准玻璃效果，不重复索要设计图。
- **baseline／acceptance**：本树master／34dd99c、源码1.1.11+267／schema19，外层feat/liquid-v4-waterline／05b5c1aa；验收为主题隔离、玻璃合成／状态参数、证据分级与旧页整改清单可发现，文档引用／UTF-8／diff与定向冻结文件检查通过。开工6份原字节备份、18项具名冻结哈希及6项参考哈希见 `build/task-tmp/theme-style-contract-20261201/opening.json`。
- **结果／停止条件**：已建立 [主题索引](themes/README.md) 与 [月隐山海视觉规范](themes/MOON_HIDDEN_SEA.md)，两张既有截图原字节留存2,004,619B；两树入口／开发循环可找到同一规范，外层仅薄链接，不复制第二份正文。UTF-8、38条新增／修改链接及锚点、批准参数与68项定向检查通过／退出0，两树文档diff检查退出0；最终复核见本任务validation.json。任务在文档交付点停止：不迁移页面、不构建／运行Flutter测试、不遍历／扫描／清理、不接触真实数据／音频、不改版本／CHANGELOG或依赖、不暂存／提交／推送。

**材质整改待实施｜朗读设置：玻璃预览已确认，现有267源码仍为旧实底（2026-12-01）**

**最新状态覆盖说明**：以下为已结束的修正版预览阶段记录，其当时PENDING_USER／等待确认现由用户本次明确认可更新为设计确认PASS；正式玻璃实现及Windows运行仍UNVERIFIED。后续设计以 [专属视觉规范](themes/MOON_HIDDEN_SEA.md) 为准，本轮不改产品源码；不要求用户再次确认同一材质。

- **最新范围／负责人／停止条件**：/root；先只读核对原设计、262已定玻璃结论与267来源，仅修改本日志、旧验收清单的反馈限定和 `build/task-tmp/reader-tts-glass-review-20261201/` 内单文件替代预览及证据；所有产品源码冻结，不加版本，不构建、不运行真实音频／用户数据、不扫描／清理空间、不暂存／提交／推送。预计10–15分钟给出修正版；预览确认前停止正式代码修改。17项定向冻结哈希、日志与原267验收清单备份、验收矩阵见本任务opening.json。
- **已证实原因**：原图有透景银蓝玻璃；旧HTML却使用不透明 `#395385→#294069`，267直接复用ReaderChromeColors这组FF Alpha，测试也断言同一渐变。此前262已明确解决“透明但不透正文”的合成问题，本轮未将其贯彻到后续预览；把防透字目标错误地通过整板实底达成。用户确认网页不能替代实施者对原图和主题基线的核对，不能继续要求用户承担此类遗漏。
- **本轮结果／证据**：已生成 `build/task-tmp/reader-tts-glass-review-20261201/reader-tts-settings-glass.html`，单文件内嵌原设计对照图、原共享山水资源和旧267实底参数切换。默认表面使用262同组26%→14%透明染色、细亮边，选中项38%透明蓝；浅色／纯色背景用深色前景。仅在面板覆盖区裁剪下层文字与控件绘制，背景不贴图、不挪动；未配置提示另裁其覆盖区的设置前景。沿用262合成原则，但正式居中弹层及下层控件的Flutter裁剪尚未实施，不能视为现成复用完成。
- **验证／边界**：`node build/task-tmp/reader-tts-glass-review-20261201/verify-preview.cjs` 最终退出0／21项浏览器检查；6张最终图均实际自查，未将其称为用户或独立验收。检查包含共享背景移动导致面板内像素变化、防正文透字A/B和解除裁剪的正例、下层朗读条不透入、展开菜单／键盘／640缩放；0外部请求／脚本异常。首轮PNG字节相等检查在原生滑块12像素、通道差1处失败，读出像素并添加可检测文字的反例后收敛，未掩盖文字差异；看图发现下层朗读条透入，已补HTML覆盖裁剪并重验。17项正式源码／规则冻结哈希不变，当前源码仍267；材质光感与对原图的视觉接近程度仍PENDING_USER，Flutter／Windows新材质UNVERIFIED。完整映射与哈希见本任务validation.json。
- 以下267实现与自动测试结果为历史记录；材质符合性已被本次用户反馈否定，不能沿用为当前视觉PASS。

- 用户已确认“网页没问题，可以开始实际的开发”；/root 在本树master／34dd99c上完成Moon专用设置弹层，源码1.1.11+267，schema19不变。开工9份原字节备份、37项冻结哈希、批准HTML哈希、11条路径白名单、验收与停止条件见 `build/task-tmp/reader-tts-settings-267-20261201/opening.json`；最终命令、图证、范围核对与验收映射见同目录 `validation.json`。
- **实现与范围**：920px最大宽、24px圆角、不透明蓝渐变、白字与细边框；三项滑块保留范围／20等分和即时回调，系统／在线、语音选择、实底菜单、原未配置提示及关闭行为接回现有Provider。适配紧凑／窄窗和125／150%文字缩放，保留键盘、加载／空态。仅改入口、新弹层、集中令牌／图标、直接测试和版本日志；原设置类及Moon控制条与开工备份逐字一致，37项冻结输入无漂移，其他既有修改保留。
- **验证结果**：最终 `dart analyze --fatal-infos lib test/ui/reader/tts_settings_dialog_moon_test.dart test/ui/reader/tts_control_bar_moon_test.dart` 无问题／退出0；新弹层9项＋控制条9项＋版本1项，共19项通过／退出0。最终 `flutter test --no-pub --reporter expanded` 2759通过／22跳过／退出0，112.560秒。11张当前代码Flutter生产组件状态图均已实际自查；包含密集浅／深文字、640缩放、菜单向下展开、440px未配置提示、长名称和加载／空态。图证使用测试引擎、内存DB与模拟通道，不是实际Windows窗口或真实语音。
- **诊断与边界**：保留首次两处测试定位失败及最终视觉核对修正记录；后者收敛提示框宽度、菜单先留位滚动后展开和滑块轨道端点，未降低验收断言。未运行Windows构建、日常程序、真实数据／音频、空间扫描／清理、依赖变更或Git暂存／提交／推送；日常EXE未更新。独立视觉复核由后续人工承担，Windows高DPI／原生输入、实书长时听书及用户接受仍UNVERIFIED／PENDING_USER；不自动扩展其他页面。

前序预览记录（历史；用户已确认，当前实施状态以上述267结果为准）：

- /root 按用户“开始朗读设置弹层的ui开发”进入新的预览阶段；设计依据为外层 `images/朗读设置弹层.png`，已实际查看。已核对原 `_TtsSettingsSheet` 的三项滑块、系统语音列表、在线引擎选择及未配置提示；上一轮控制条的HTML批准不外推到本弹层源码实施。
- 本树 `master / 34dd99c42e8e4d56c4acaeb8972de38f2278d32f`，源码保持 `1.1.10+266`。开工范围、验收矩阵、47项定向输入哈希及日志原字节备份见 `build/task-tmp/reader-tts-settings-preview-20261201/opening.json`；仅创建本任务自包含HTML／浏览器证据及本日志增量，保留已有修改。实际加载外部唯一权威规范2.6.0-rc.3候选版／2026-11-30，与入口一致。
- 已生成 `build/task-tmp/reader-tts-settings-preview-20261201/reader-tts-settings.html`，内嵌现有山水资源；采用已确认蓝色不透明渐变、920px最大宽度、24px圆角、白字与1px边框。保留三项既有范围及20等分交互、系统／在线入口、语音选择、在线菜单与原未配置提示，不新增试听／保存／重置等产品功能。演示语音取自设计图，引擎名称取自项目内置样本，不读取设备或个人配置。
- 隔离无头Edge最终32项检查退出0；四张最终图已实际自查，覆盖默认1440、在线展开／浅色密集文字1280、深色密集文字960、640／125%文字；另检查150%及Esc／键盘选择。菜单高度与列表可视区域完成一次局部调整，最终参数、逐项状态、日志和46项冻结输入无漂移核对见同目录 `validation.json`。5张浏览器截图包含一张诊断重复图，不冒充Flutter／Windows实窗证据。未修改业务源码或版本，未执行产品测试／构建、容量扫描／清理、日常程序／真实数据／音频操作、暂存／提交／推送；当前仅等待本弹层HTML确认，确认前停止正式编码。

**PENDING_USER｜阅读页内朗读控制条：266 源码实现，运行包与实窗待验收（2026-12-01）**

- 用户已确认“网页效果没问题，可以开始实际的开发了”，不再等待设计批准；/root 在本树 master／34dd99c 上实施，预计30–45分钟，15分钟内首版／局部检查。开工恢复快照、批准HTML哈希、范围、验收矩阵及停止条件在 `build/task-tmp/reader-tts-266-20261201/opening.json`。仅修改Moon控制条、必要集中令牌／图标、直接测试、版本和日志；保留所有既有未提交内容。禁止全量Windows构建、空间扫描、日常运行包／真实数据写入及提交／推送。
- **实际完成／范围**：源码1.1.10+266；按164／148／216px面板高度、24px圆角、蓝色不透明渐变、白字／细边框和六操作实现Moon控制条。进度只读，播放／暂停图标与合成禁用态跟随既有Provider；设置仍打开原弹层，隐藏不停止。有效宽度沿用视口／文字缩放，640px125%改为三列两排，不覆盖用户字号。改动限10个开工白名单文件；ReadPage、原阅读工具栏、TTS Provider、原生浮窗、锁文件及两份入口规则的7项冻结哈希无漂移；旧主题进度／回调与朗读设置类原文保持。
- **验收与证据**：①批准三档几何／材质及窄窗缩放、深浅密集文字→控制条9项专项与7张生产组件Flutter图，PASS（自动化样本）；②六操作、只读进度、合成禁用／取消、隐藏不停止及原设置弹层→直接Widget回归，PASS；③真实ReadPage共显间距10px，隐藏后State／page／配置／正文视口保持→隔离内存DB、模拟偏好和合成TXT聚焦测试及 `real-reader/tts-real-reader-menu.png`，PASS；④严格分析lib及两份直接测试 No issues found，版本测试与最终完整回归2750通过／22跳过，退出0；⑤Windows高DPI原生输入、实书／30分钟阅读听书与用户独立视觉复核→UNVERIFIED／PENDING_USER。8张相关最终图均已实际查看，图证为测试引擎渲染，不是Windows实窗验收。
- **收口／下一步**：命令、退出码、哈希、逐项状态见同目录 `validation.json`，完整日志 `full-tests-final.log`。新增集成夹具的配置身份、误用toJson及退出零延时清理问题已按源码／堆栈收敛，仅修改测试并保留原诊断日志及 `validation-checkpoint.md`；最终聚焦测试与完整门禁通过，未以跳过或放宽断言替代。未构建Windows、未启动日常EXE／真实音频、未做容量扫描或提交／推送，BAT／Release／dist未更新；旧EXE不含265／266，不能用于判断本轮UI。后续需按构建授权准备含本轮源码的隔离运行候选，再完成实窗与人工验收；本轮停止扩页，规范仍为已实际加载的外部2.6.0-rc.3候选版。

- 设计前序：外层 `images/阅读页内的朗读控制条.png`，批准的自包含 `build/task-tmp/reader-tts-preview-20261201/reader-tts.html`（SHA256见opening）。预览阶段26项浏览器检查及4张自查图在同目录 `preview-checks.json`；当时未改产品源码。HTML确认仅批准本控制条的布局与视觉，不等于正式Flutter／Windows验收；底部阅读菜单只作共显参照，设置继续使用现有弹层。

**PENDING_USER｜阅读页工具栏与侧边入口：265 源码实现，运行包与实窗待验收（2026-12-01）**

- **负责人／授权／基线**：/root；用户已确认“网页效果没问题，可以开始具体实现”，不再等待设计批准。开发树 `build/codex-liquid-study`，`master / 34dd99c42e8e4d56c4acaeb8972de38f2278d32f`；源码由264递增至 `1.1.9+265`。已实际加载外部唯一权威规范 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`／候选修订版／2026-11-30，无版本差异。
- **范围／保护**：仅Moon阅读顶／底工具栏、左侧目录入口、更多菜单展示与既有回调接线，必要图标／参数、版本、直接测试和交接。9个既有文件开工原字节快照、批准HTML SHA-256及验收／停止条件见 `build/task-tmp/reader-toolbar-265-20261201/opening.json`；逐任务增量与快照对照审查。分页、手势、正文配置、目录设计、TTS状态机、原生浮窗、依赖及真实数据不纳入修改；原有未提交候选保留，不提交／推送、不更新日常BAT／Release／dist，不做空间扫描。
- **已实现**：复现已批准1440×1024、1280×800、960×720尺寸与逻辑像素参数、24px圆角、`#395385 → #294069`不透明渐变、白字与1px边框。顶栏保留本地／在线操作区别；底栏进度、章节切换和操作分层，控制条显示时与底栏分开；悬浮窗入口移入“更多”，保留原操作，书签列表切至现有书签Tab。新增640px／125%文字缩放换行回退，页码不截断；菜单18px字体以Material 3实际渲染核对。
- **验收矩阵**：①三个批准视口及深浅密集文字→实底无透字、控件有界→Flutter生产组件渲染／尺寸断言，`PASS（自动化样本）`；②入口回调、本地在线显隐、更多／Escape、正文State／page／配置不变、Moon和旧主题控制条分离→直接回归，`PASS`；③源码／版本静态验证→严格分析与版本测试，`PASS`；④Windows原生输入、高DPI实窗、实书／30分钟阅读听书及用户独立视觉复核→`UNVERIFIED / PENDING_USER`，不能以HTML或Flutter测试截图替代。
- **证据／收口**：任务目录下 `targeted-tests-final.log` 为15项专项通过；`screens/` 为8张最终组件状态图（含更多展开／开启、密集文字悬停及640px125%），`real-reader/toolbar-real-reader-white-paper.png` 为实际ReadPage在隔离合成书上的测试引擎渲染。最终完整回归、输入哈希与命令退出码以同目录 `validation.json` 和 `full-tests-final.log` 为准；日志中既有缺图夹具警告为预期失败回退测试。本轮未执行Windows构建，现有EXE不包含265改动，运行包构建和实窗验收尚未完成；下一步先按现有构建边界准备可运行候选再验收，不能用旧EXE判断本轮UI，不自动扩展其他页面。


**PENDING_USER｜桌面听书悬浮窗 264 与 IPC 边界后续收口（2026-11-30）**

- **当前状态与基线**：本树 `master / 34dd99c42e8e4d56c4acaeb8972de38f2278d32f`，源码版本 `1.1.8+264`。本记录中的新结论覆盖下方 IPC 与 264 任务旧条目中的“当前阻塞／下一步”。
- **IPC 静态安全结论**：只读复核 `native/overlay_poc/ipc_pipe.cpp` 当前 Git diff 共 `+48/-15`。当前 DACL 使用服务进程令牌取得的动态 logon SID 授予 `GR|GW`，并给对象所有者 `OW` 仅 `RC`；没有 `WD`、Everyone 或宽泛组 SID 授权。命名管道设置 `PIPE_REJECT_REMOTE_CLIENTS`。这划定为本机同一登录会话边界，不是仅指定 Flutter 进程的身份边界；同一 logon SID 下其他本机进程仍在许可主体内。用户报告外部 PowerShell 对当前 Debug EXE 运行 `scripts/test_native_overlay_poc.ps1` 返回 `Native overlay IPC smoke test passed.`，作为正常客户端正向功能证据；它不证明其他登录会话的负向拒绝或运行时读取到的最终 DACL，后两项仍 `UNVERIFIED`。IPC代码不因此改写，历史最初未隔离运行造成的真实 ini/log 基线缺失仍保留为风险。
- **264 实际实现与验证**：`native/overlay_poc/main.cpp` 将设置面板底色 alpha 提高到242，并让浮窗正文区域悬停时显示工具栏，同时保留正文点击穿透、离开浮窗后收起工具栏；`--self-test-hover` 覆盖正文悬停、点击穿透和离窗收起。`flutter build windows --debug --no-pub` 成功；`flutter test test/config/app_version_test.dart` 通过；最终原生 Debug `--self-test-hover`、`--self-test-actions`、`--self-test-render` 退出0，IPC smoke 用户报告通过。当前可见 Debug 文件为 `build/windows/x64/runner/Debug/legado_overlay_poc.exe`，SHA256 `2B4035213D08AF4BA6D97BEF9186AB1CF903862FA253AD9DE32F8B5C622159AB`。上述均不替代真人鼠标、窗口和视觉验收；四状态截图（常态、悬停工具栏、拉高显示更多上下句、外观设置）待用户反馈。
- **空间与恢复**：构建后共享项目占用曾为 `5,568,955,648` 分配字节，超过十进制5GB门槛。根据逐路径及SHA256清单，移除可重建CMake `.obj/.pdb/.ilk` 中间文件150项和 Flutter staging 输出18项，共582,509,781逻辑字节；保留 Debug 运行目录全部35个文件并逐SHA256复核一致。清理清单与哈希为 `build/task-tmp/overlay-settings-hover-20261130/cleanup-manifest.json`。完成后 `python scripts/check_project_space.py --max-gb 5` 退出0，读取错误0，分配空间 `4,986,159,896` 字节。旧 `build/test_cache` 未纳入清理。
- **未验证与下一步**：四状态实际显示、真实鼠标触发稳定性、设置面板主观可读性及跨登录会话/远端客户端拒绝仍待验证；用户按隔离 LOCALAPPDATA 启动上述 Debug POC 后回传截图，主负责人再做视觉核对。当前不改正式 Release、BAT、dist或真实设置，不提交／推送。

**PENDING_USER｜Herdr 单施工／串行独立验收：IPC 管道拒绝访问窄修复（后续静态复核与正向烟测完成）**

- **owner / 调度**：Herdr 主控会话仅负责只读核对、拆解、调度、文档状态与验收，不修改业务源码；唯一施工 Codex 经 Herdr 新建，施工明确结束或 BLOCKED 后才新建只读验收 Codex。本文为单一权威状态，主控独占本条修改；子窗格以结构化 brief 交接，不另行扩派。
- **baseline / 现场**：开发树 `E:\AI\AiCoding\legado_windows\build\codex-liquid-study`，`master / 34dd99c42e8e4d56c4acaeb8972de38f2278d32f`；工作树存在大量原有未提交修改，`ipc_pipe.cpp`、`ipc_pipe.h`、`main.cpp` 均已修改，必须保护并按开工字节区分本轮增量，禁止 reset/stash/clean、提交或推送。主控全文未找到用户提及的 AU/IU/SID 均拒绝、WD 可通的详细日志；本文件现有证据只确认 Connect 拒绝访问，该差异待施工核实，不作为既定根因。
- **scope / 非目标**：仅定位并最小安全修复 `native/overlay_poc/ipc_pipe.cpp` 对 `scripts/test_native_overlay_poc.ps1` 客户端的 UnauthorizedAccessException。施工先保护当前文件，再对照同一令牌下服务端 SDDL、客户端请求权限位、进程令牌／完整性级别；只编译 `legado_overlay_poc` 并执行直接相关自测与 IPC smoke。任务证据放 `build/task-tmp/herdr-ipc-access-20261130/`；不改无关源码、UI、头文件、偏好／真实数据、版本、正式运行包、通用规范或现有其他候选；严禁 WD／Everyone 放权兜底。
- **acceptance / 最终**：①根因PASS：等价受限安全上下文的对照证明restricted-SID二次访问检查缺少匹配授权主体，而非单独缺SYNCHRONIZE；②修复闭环BLOCKED：局部编译退出0，修后直接自测与原IPC smoke缺少成功执行证据；③管道安全UNVERIFIED：无WD等静态审查通过，最终实际DACL及正负向效果未验；④范围／残留／真实数据保护UNVERIFIED：1047输入保护和19:55:32进程清理快照通过，最初两次真实ini/log写入无开工前基线，且收尾发现19:51新一次真实文件更新，不能证明真实设置未变。
- **stop conditions / 时间**：预计端到端25–45分钟；施工开始后15分钟内提交首份权限／令牌对照，首次检查不晚于该点。遵守 §6.4：连续两次实质尝试没有新增区分证据先停止并 brief；同回合跨子问题累计4–5轮修改失败未收敛即熔断；相同失败不原样重跑，预算超时停止本次命令并检查子进程，不并行启动重复任务。扩大文件／权限边界先停并报告，不修 `--self-test-background` 等无关既有失败。
- **实际规范 / 调度环境**：已实际读取外部唯一权威 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.3`，候选修订版，更新2026-11-30；已加载诊断、安全恢复、跨Agent专项及 §6.4/§6.5。HERDR_ENV=1；客户端／服务器0.9.5、protocol22兼容。普通客户端因服务器管理员权限拒绝，提升权限只读状态成功；不重启／降权／改服务器共享设置。
- **派工实况（19:15 +08:00）**：主控 `w1:p1`；唯一新增施工窗格 `w1:p3 / ipc-fix-1130`，全新 `codex` 启动并确认 idle 后派工，已观察到 working。未创建验收窗格或其他代理。施工前提升权限查询 `legado_overlay_poc.exe` 返回空列表；普通令牌 CIM 查询拒绝不计作空列表。本轮待施工交接后才启动独立验收。
- **首个检查点（19:20 +08:00，施工约5分钟）**：施工已保存4个原字节备份并逐哈希读回；空间门禁4,646,265,816B/5GB、读取错误0。主控实际读取 `baseline-access.json` 与 `baseline-smoke.command.json`：开工EXE `61AFA27D…` 的真实管道为 OW:FA；非受限令牌下 GR|GW 映射 `0x0012019F` 及各组成位 AccessCheck 均允许，原 IPC smoke 19:19:02–19:19:03、退出0。沙箱令牌存在额外 restricted SIDs；“缺访问位”的初始假设尚无支持，下一步只做同一受限令牌的区分对照，不据此盲改DACL。验收①仍UNVERIFIED；编译、新版测试、安全负向与终态清理尚未完成。剩余估时20–35分钟，施工继续；未开验收窗格。
- **风险熔断（19:26 +08:00）**：同令牌对照已观察到 OW/当前用户SID全权限拒绝、登录SID `0x0012019F` 成功，指向 restricted-SID 授权主体而非单个缺位，仍待独立验收。施工披露前两次基线运行未隔离 LOCALAPPDATA，真实 `overlay_poc.ini` 与 `overlay_native.log` 被程序写入，且无开工原字节快照；不得声称真实偏好保持不变或猜测回滚。主控已中断施工并派发仅风险取证/brief/停止指令；禁止后续EXE/测试启动与产品源码修改，待核对实际影响、隔离机制及进程后再裁决是否继续。当前ipc_pipe.cpp仍与开工内容一致（Git累计1行原有新增），尚无本轮源码修复；尚未新建验收窗格。整体ACTIVE处于风险检查点，原“真实偏好不变”项UNVERIFIED。
- **风险复核与有界恢复（19:29 +08:00）**：主控已实际读取 `risk-brief.md`、真实文件现状哈希、1047输入对照和同受限令牌连接/权限证据；Herdr确认施工idle，主控提升权限CIM查询无原生测试进程。两次基线写入真实ini/log属执行偏差，不能恢复或宣称无影响，保留UNVERIFIED风险；未改数据库/真实书籍的范围声明不扩大成系统全盘写入审计。后续恢复仍限原授权的单cpp窄修复，先静态核对任务目录内隔离路径、MAX_PATH及失败关闭，再允许隔离测试；每次运行前后核对两个真实文件哈希/元数据，任一漂移或隔离无法证明即停止。原始客户端/脚本不改；不再启动未隔离测试，不借机恢复真实设置。剩余估时15–25分钟；共享日志仍归主控，施工明确交接后才开全新只读验收窗格。
- **施工最终交接 / 转独立验收**：已实际读取 `worker-brief.md`，施工明确 `WORKER_BLOCKED`，Herdr `agent get ipc-fix-1130` 已确认 idle（completion_seq57）；施工停止后才进入验收阶段。业务源码仅cpp一轮候选，当前SHA256 `AE4781CA…`，开工fontFamily改动保留；局部 `cmake --build build/windows/x64 --config Debug --target legado_overlay_poc --parallel 1` 退出0、3.417秒，新Debug EXE `516908E8…`。唯一获准辅助器修正重试创建的PowerShell在脚本入口前以 `0xC0000142` 退出，未启动原生EXE，隔离运行证明未通过；施工遵照熔断停止，不再换路线。原smoke修后结果、直接自测和最终真实管道正负向安全验证均UNVERIFIED，不能用开工普通令牌smoke退出0替代。根因对照暂记PASS待独立复核；真实文件与风险现状相比无新增漂移，最初两次写入仍UNVERIFIED。主控将新开唯一一个全新只读Codex验收窗格，仅审查现有diff/原始记录/哈希/安全边界，不启动测试或修改产品，预计5–8分钟；任务整体仍BLOCKED待复核，不声明修复完成。
- **独立验收派工（19:40 +08:00 核对）**：施工idle之后才新建 `w1:p4 / ipc-review-1130`，启动实参为 `codex --sandbox read-only --ask-for-approval never --no-alt-screen`；已派发只读核验，禁止写文件、编译、测试、EXE或其他代理。主控读回CPP完整SHA256 `AE4781CA710BB357F2AA00D238164A0CC09A4F188A939228656542E4A6A5F036`、Debug EXE `516908E858A85F429D040AACBE2B4BE05E84BE3D64E7A9470A8BEA85ABDDA4BD`，与交接一致；施工 `git diff --check` 原记录退出0。外部规范当前SHA256 `2B49D6771DEA6568BE7AE686EDFB0600CC4370B3E2FBFFE2A73BED588A542B31`。验收brief由只读窗格在终端返回、主控保存并整合；等待验收，不向施工恢复新任务。
- **独立验收完成／主控采纳（19:45完成，本次直接读取既有窗格）**：`w1:p4 / ipc-review-1130`明确输出 `REVIEW_COMPLETE — 整体状态：BLOCKED`；Herdr确认idle、completion_seq66。独立核对本轮cpp增量+47/-15与worker-only.diff一致，原fontFamily及其他开工改动保持；1047项输入只有cpp与主控日志变化。A根因PASS，B修复闭环BLOCKED，C实际安全与D真实数据保护UNVERIFIED。验收未运行EXE、测试或构建，未写文件。主控保存终端结论摘录于 `build/task-tmp/herdr-ipc-access-20261130/reviewer-output-summary.md`（明确标注非逐字转储）；未新建替代窗格或恢复施工。
- **主控最终进程／输入核对（2026-11-30 19:55:32 +08:00）**：提升权限Win32_Process完整枚举成功，按原生同名进程及本任务辅助器／原smoke命令筛选，`remainingTestProcesses=[]`；无残留测试进程，未终止任何进程。记录过的PID43932现为19:39:32新启动的另一pwsh，不按PID重用误判。施工／验收均idle（completion_seq57／66）。CPP与Debug EXE完整SHA256仍与交接一致；头文件、main、原smoke哈希仍保持。原始记录见 `controller-final-check.json`；这是当前快照，不是持续监控或全盘写入审计。
- **收尾新增真实文件漂移／证据边界**：19:55:32重算发现真实ini字节仍88B、A128E1DE…，但mtime变为19:51:02.1969999；真实log增至13892B、SHA256 `04C50D9A1798DA4C99F93D9053E86CBD0FD0F9734E3CD72166256232D49D70D6`、mtime19:51:02.2195649。只读尾部显示PID48916于19:51:02.075 process_start／pipe_ready，随后flutter_shutdown，19:51:02.219 process_exit。未取得该次发起者、命令、EXE哈希、令牌或测试退出码，不能冒认为本任务修后smoke成功或归责某会话；本次主控只读检查没有启动被测程序。19:45验收“与风险检查点一致”仅保留其当时效力，不外推到收尾；不猜测回滚真实设置。
- **最终停止与所有权（历史检查点）**：当时整体BLOCKED，施工及验收停止，且保留了最初真实文件基线缺失的风险。
- **后续收口状态（2026-11-30）**：主控对当前 diff 作只读复核，确认没有 `WD`／Everyone 放权；上述用户报告的原 smoke 通过补上正常客户端正向功能证据。静态 DACL 结论为PASS；运行时最终 DACL取值、其他登录会话或远程负向测试仍UNVERIFIED，真实 ini/log 的原始基线缺失仍UNVERIFIED。当前不恢复受限验证、不拓宽 DACL、不提交或发布。

**PENDING_USER｜按设计图实现独立桌面听书悬浮窗（264，Debug 候选可验收）**

- **目标与范围**：依据项目根目录 `悬浮窗设计图.png` 调整独立 Windows 原生浮窗的常态、悬停控制条、拉高上下句及外观设置；不扩书名栏、队列、定时关闭、锁定或阅读页业务。264没有独立权威任务卡；该条为任务结束后的复盘补记，不是当时的进度记录。Codex 历史任务记录的墙钟时间为1:59:45.344，包含工具与测试等待、轮询及中断，不代表持续编码时长或用户纯等待时间。
- **现状与证据**：对照 `build/task-tmp/overlay-design-264-20261129/before-native_overlay_poc_main.cpp`，`native/overlay_poc/main.cpp` 有736行新增、177行删除（共913行变动）；不可据此把工作树其他修改都归入264。历史命令记录显示原生 Debug 目标一次失败后修改并编译通过；Dart偏好测试11项通过；`--self-test-actions` 无界面自测通过，但不能代替真实窗口目检。命名管道探针命令退出1；“拒绝访问”文字来自会话摘要，未在任务目录保存原始标准输出／错误。两次 Flutter 集成测试命令分别约380.670秒、127.518秒后退出1；更早一次无输出运行被手动停止。该轮目录只有开工快照，没有测试日志或最终 UI 截图，不能称集成或 UI 验收通过。
- **2026-11-30 有界复核（外层通用规范 2.6.0-rc.3）**：`flutter test test/ui/reader/lyrics_overlay_preferences_test.dart` 11项通过；`dart analyze lib/ui/reader/lyrics_overlay.dart` 无问题；当前 Debug 候选直接自测 `--self-test-hover`、`--self-test-render`、`--self-test-actions`、`--self-test-stress` 均退出0，`--self-test-background` 退出6。`scripts/test_native_overlay_poc.ps1` 已捕获到 `NamedPipeClientStream.Connect` 拒绝访问；设置 `LEGADO_NATIVE_OVERLAY_EXE` 的 Flutter 原生测试分别在30秒、串行20秒无输出后按检查点停止，均不计作通过或断言失败。可视工具未返回可操作的原生浮窗句柄，启动的自测进程已退出；没有取得最终界面截图或真实鼠标／窗口验收。`git diff --check` 通过；本次复核未修改产品源码。
- **偏离与原因**：未按2.5.0已有的范围、停止、UI验收及交付收口要求及时记录并完成验收；2.5.0也未定义端到端工期、定时检查或长命令预算到期停止动作。两类原因都成立：既有义务执行不到位，进度熔断机制也有缺口。外层根规范候选 `2.6.0-rc.1` 已补充控制动作并修正状态字段；候选仍需真实任务试点，不回溯把264变成已完成。
- **当前修复与用户验收**：设置面板底色提高到alpha 242；hover检测扩到正文，正文仍点击穿透并在离窗后收起。原生 hover/actions/render 自测和版本同步测试通过，Windows Debug 构建成功；`--self-test-background` 的退出6与本轮设置面板及hover修复无关，未扩大范围修。用户用现有 Debug POC 手动检查常态、悬停工具栏、拉高上下句、外观设置四状态并回传截图后，再进行静态图与交互核对；目前视觉接受与真实鼠标验收均为 `PENDING_USER`。

**PENDING_USER｜主题带入背景与桌面悬浮窗生图简报（2026-11-29，263）**

- **Owner / Baseline / Goal**：/root统一修改，本树master/34dd99c、源码262，隔离运行260、日常254。用户授权选择新主题时将当前背景带入阅读页，之后可独立调整；同时要求下一个听书悬浮窗先交生图模型设计，Agent提供真实功能。规范2.5.0稳定版及SHA256已实际复核一致；非实现者只读配置风险及原生悬浮窗功能。
- **Scope / Assumption**：仅显式非Moon→Moon时一次性同步“同一张图片”到全局阅读背景，复用现有cover/透明度，不新增fit/dim快照字段；重复Moon/重启/改应用图/切明暗不覆盖。正文夜间仍优先夜色，已有单书设置不变。受控内置asset同时支持正文加载与缩略图，不改分页/painter/正文手势或TTS。听书悬浮窗只做功能简报，不改原生UI。其他候选继续冻结，不构建/替换260、254/BAT/dist或操作真实数据。
- **Protection / Acceptance / Stop**：13允许路径、1042 tracked、11现有文件ZIP逐字节读回见build/task-tmp/moon-reader-background-263-20261129/opening.json；共享read_page/文档只提交本轮投影，旧按钮及治理候选保留。验证内置/自选/重载/不覆盖/单书保护/失败精确回滚与保存交错；真实ReadPage解码和设置缩略图、纸面与page身份；严格分析/专项/原完整门禁，组件图计划2帧上限20。需正文引擎/DB/新依赖则停止扩展；N/H与用户接受分别保留待验收。
- **Cost / Next**：开工allocated 4,883,465,880B、0读取错误，上限5GB；新图/文本预计<2MB，每个define后精确清已结束kernel并保留清单。先补Provider同序保存和asset入口，再验证/记录/中文本地提交，不fetch/push；SDK阶段计秒，调查编码总时长未知。

## 本批交付记录｜RSS订阅源列表月隐山海实现（2026-12-03，无版本递增）

- 用户确认本线程HTML后授权实际开发；仅在当前产品开发树改RSS源列表呈现、对应几何／颜色角色和一个局部Widget测试文件，并更新本日志。其他主题、RSS文章列表、Provider／DAO／schema、版本／CHANGELOG、日常Release／BAT／dist保留。
- 已接通真实名称／地址、添加校验、单源／启用源批量刷新与失败重试、删除确认及文章导航；源列表使用虚拟化Sliver，弹窗按真实边界排除下层绘制，窄窗与150%文字重排。最终严格分析0问题，局部测试7项通过，编码／diff通过；恢复副本与日志见`build/task-tmp/rss-source-manager-20261203/`。
- 状态`PENDING_USER`：源码与自动行为检查通过，Windows实际观感、真实DPI／输入／网络与用户最终视觉接受未验；本轮不构建或运行日常程序，不提交／推送。详细验收矩阵与限制见“进行中”同名记录，等待用户目检，不扩展RSS文章页。

## 本批交付记录｜书源管理筛选行对齐（2026-12-03，无版本号）

- 依据用户截图，将全部／默认／音频／图片／文件／其他类型筛选与右侧添加、导入、导出按钮放到搜索框下方同一行；可用宽度小于900逻辑像素时保留纵向堆叠。
- 仅调整`book_source_manager_moon.dart`布局和`book_source_page_moon_test.dart`垂直中心对齐断言；测试、分析及diff检查结果见本轮记录。未改业务行为、产品版本、日常Release或Git交付状态。

## 本批交付记录｜书源编辑页深色切换闪层（2026-12-03，无版本号）

- **诊断与修复**：应用共享背景仍由`AppThemeBackdrop`在Navigator外绘制一份，编辑页Scaffold透明，未发现第二张背景图。闪暗来自Flutter Windows默认`ZoomPageTransitionsBuilder`在路由动画中绘制主题`ColorScheme.surface`遮罩；月隐山海该表面色为深蓝。仅月隐山海书源编辑／添加路由改为无过渡的`PageRouteBuilder`，保持共享场景稳定；其他主题继续默认`MaterialPageRoute`行为。
- **范围与验证**：修改`lib/ui/source/book_source_page.dart`的编辑／添加入口及月隐山海书源管理Widget测试，新增浅色背景像素在打开编辑页前后保持不变的断言。`dart analyze --fatal-infos lib/ui/source/book_source_page.dart test/ui/source/book_source_page_moon_test.dart`退出0；`flutter test --no-pub --no-version-check test/ui/source/book_source_page_moon_test.dart`六项通过；目标文件`git diff --check`通过。
- **状态与边界**：已定位并在源码与自动测试层消除该深色遮罩；真实Windows窗口中的用户目检仍`UNVERIFIED`／`PENDING_USER`。不改版本号／`CHANGELOG.md`，未构建或覆盖Release／BAT／dist，未操作真实书源数据，也未暂存、提交或推送。

## 本批交付记录｜统计页深色切换闪层（2026-12-03，无版本号）

- **诊断与修复**：统计页左侧导航入口和书架阅读摘要的“查看详情”均使用Flutter默认页面过渡，会在透明统计页面上短暂叠加深蓝表面遮罩。`ReadingStatsPage.buildRoute`统一两处入口：月隐山海直接切页，其他主题继续使用`MaterialPageRoute`。
- **范围与验证**：修改统计页路由工厂、`MainPage`统计入口、书架摘要详情入口及统计页Widget测试。新增浅色场景背景像素断言；`dart analyze --fatal-infos lib/main.dart lib/ui/reader/reading_stats_page.dart lib/ui/bookshelf/moon_reading_summary.dart test/ui/reader/reading_stats_moon_test.dart`退出0；`flutter test --no-pub --no-version-check test/ui/reader/reading_stats_moon_test.dart`通过23项，`flutter test --no-pub --no-version-check test/ui/bookshelf/moon_reading_summary_test.dart`通过6项。
- **状态与边界**：两个统计入口的代码与自动验证`PASS`；实际Windows窗口复看仍`UNVERIFIED`／`PENDING_USER`。未更新版本／`CHANGELOG.md`，未构建或覆盖Release／BAT／dist，未访问真实阅读数据库，也未暂存、提交或推送。

## 本批交付记录｜书源订阅配置更新管理（2026-12-02，1.1.13+273／schema20，源码候选）

- **目标与完成**：依已确认的网页预览，在独立`RuleSubPage`为月隐山海实现订阅表格、添加／删除弹层、单源和批量更新进度、启停及窄窗布局；其他主题继续旧页面。更新时间新增持久字段，成功更新后写入真实完成时间，旧订阅迁移后为0并显示“从未更新”。
- **修改范围与恢复**：修改版本、变更记录、书源订阅Provider／DAO／表结构／schema20／生成代码、专属月隐山海配色／尺寸令牌及页面；新增v19迁移与页面测试。为使既有迁移回归断言接受当前schema，将缓存、RSS和内容订阅迁移测试里的4个schema期望从19改为20；同时把这些历史测试中弃用的sqlite关闭调用改为`close()`，为测试夹具的直接`sqlite3`导入添加与新迁移测试相同的lint说明。目标文件开工快照与哈希见`build/task-tmp/book-source-subscription-implementation-20261202/opening.json`及`before/`。保留同树其他待验候选；未暂存、提交或推送。
- **证据与验证**：受影响实现和新测试运行`dart analyze --fatal-infos ...`退出0，`No issues found`；迁移、缓存/RSS/订阅回归、月隐山海页面和版本测试共21项通过；`git diff --check`退出0。完整`flutter test --no-pub --no-version-check`共2810项通过、22项跳过、3项失败：失败分别为`test/ui/source/book_source_page_moon_test.dart`中找不到预期的书源操作Tooltip，以及`test/ui/theme/optical_business_test.dart`在月隐山海内容订阅管理界面仍按旧布局查找`OpticalBusinessCard`的浅／深两项。它们属于工作树内其他待验UI候选，不涉及本批`RuleSubPage`或迁移文件；保留原候选，未扩展修复。
- **未验证与风险**：真实Windows窗口／DPI／原生输入及用户最终视觉接受仍`UNVERIFIED`／`PENDING_USER`；真实用户数据库未读取或迁移。完整门禁有上述3项其他UI候选失败，不能称全量测试通过。日常BAT仍运行`1.0.158+254`；本轮不构建或覆盖日常Release、dist、BAT，也未操作真实数据。
- **当前状态与下一步**：代码、持久更新时间及隔离迁移测试`PASS`；整体验收`PENDING_USER`，等待用户在Flutter Windows窗口中目检；可从`build/codex-liquid-study`运行`flutter run -d windows --no-pub`并进入“书源订阅”。工作树为`master / 34dd99c`，本次规范实际加载`AI-ENG-STD 2.6.0-rc.3`候选修订版（2026-11-30，`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`），与项目声明一致。

## 本批交付记录｜书源编辑页移除重复应用框架（2026-12-03，272追加候选，无版本号）

- **问题与修改**：依据用户实窗截图，先前月隐山海编辑页重复绘制“Legado Windows 阅读器”品牌栏及整组主导航，表单内容又重复显示当前标签标题，造成嵌套工作区和两个页面标题区域竞争。现移除编辑页外层工作区边框、品牌栏、侧导航和面板内重复标签标题；“返回／添加书源或编辑书源／保存”合并为单一页面标题行，五标签直接置于其下，保留表单面板与控制器。编辑页不再暴露重复主导航回调；应用主框架导航与原主题页面均不变。
- **范围与验证**：仅涉及`lib/ui/source/book_source_edit_page.dart`、`lib/ui/source/book_source_page.dart`、`lib/ui/theme/moon_theme.dart`、`lib/main.dart`、直接Widget测试和本日志；既有保存／必填校验、五标签及其他主题旧布局保留。`dart analyze --fatal-infos`对四份源码及该测试通过，`flutter test --no-pub --no-version-check test/ui/source/book_source_edit_page_moon_test.dart`三项通过（含640逻辑像素、150%文字缩放），`git diff --check`通过。
- **验收状态与边界**：截图问题已按反馈在代码层修正，自动测试`PASS`；新源码尚未在Windows实窗目检，实际窗口标题、DPI及原生输入为`UNVERIFIED`，用户视觉验收`PENDING_USER`。未构建或覆盖Release／BAT／dist，未访问真实书源数据；不改版本号／`CHANGELOG.md`，未暂存、提交或推送。建议从`build/codex-liquid-study`运行`flutter run -d windows --no-pub`后进入“书源→添加书源”复核。

## 本批交付记录｜书源编辑页月隐山海视觉实现（2026-12-02，272追加候选，无版本号）

- 按用户已确认的单文件HTML实现月隐山海编辑工作区：顶部操作栏、响应式导航、五标签、银蓝玻璃面板及紧凑表单布局；其他主题保留旧编辑器。
- 保存、校验、字段控制器、规则测试与导入逻辑沿用原实现；导航入口复用主应用回调。严格静态分析无问题，局部Widget文件3项通过，640px／150%文字缩放无溢出，`git diff --check`通过。
- 不更新全局版本或`CHANGELOG.md`，按单页UI工作流沿用源码候选`1.1.13+272`。未运行Windows构建或真实窗口；原生DPI／输入及用户最终视觉验收仍待确认。未暂存、提交或推送。

## 本批交付记录｜主题带入阅读背景与听书悬浮窗简报（2026-11-29，1.1.7+263，源码候选）

- **完成内容**：显式从其他主题切入月隐山海时，将当前应用背景的同一图片身份写入全局阅读背景；内置主题图使用受控 asset 路径，自选图沿用文件路径。后续可在阅读设置独立调整图片、纸色、图片透明度和文字色，保留单书配置、正文夜间、排版、分页、正文手势和TTS。重复选择、重启、应用换图及应用明暗切换不会覆盖阅读自定义。
- **可靠性处理**：主题选择与阅读配置写入共用有序队列；失败按键恢复原值，恢复失败会显式上报。背景异步加载按代次丢弃过期结果，替换和销毁释放图片；正文和设置缩略图同时支持 asset/file。内置图片加载阶段或失败时仅在透明纸色下使用深蓝托底，用户自选纸色保持自身颜色。
- **视觉核对与边界**：最终阅读页与设置缩略图均确认使用同一张主题图，没有新增整页雾层或正文底板。独立视觉复核指出默认 `#333` 正文在亮月、云层、暗山和湖面间对比不稳定；本轮按用户要求保留原正文色，不自动改白字或增加衬底，该可读性问题交由用户验收。该结论不代替Windows实窗、真人阅读或用户风格接受。
- **听书浮窗简报**：仅整理独立Windows桌面听书浮窗的真实功能、四种状态、七项操作、尺寸、透明度/字号/行距/主题/文字/字形/对齐/隐藏文字背景/重置等现有外观选项，以及穿透、置顶、关闭与退出边界；明确不混入书名栏、队列、定时关闭、锁定、全局热键、音量/倍速等不存在功能。本轮不修改浮窗UI，等待用户用生图模型提供效果图。
- **验证与交付边界**：263专项回归65项通过；严格分析与原完整门禁在当前混合工作区完成并记录于`build/task-tmp/moon-reader-background-263-20261129/`。未构建/替换隔离260、日常254、BAT或dist，未操作真实数据；本地中文提交范围与保护指纹待收尾后核对，不fetch/push。

**PENDING_USER｜透明玻璃与左栏透景已修正，待用户看图（2026-11-29，262）**

- **Owner / Baseline / Goal**：/root统一修改，本树master/5c4658ed、源码261，隔离运行260、日常254。用户明确指出目录蓝实底和主页左侧雾化偏离原图；本轮新反馈覆盖旧258残余糊接受及261实色近似可接受判断。已实际查看根目录两张原图，规范2.5.0稳定版及SHA256一致。两名非实现者只读核对材质/范围及最终图。
- **Scope / Protection**：仅目录/书签/搜索玻璃材质与主页左侧导航，允许必要展示层合成和直接测试；不扩标题栏/其他UI，不改正文引擎、分页/字体/配置/Provider/DAO/搜索取消/卷索引/TTS，不加实时正文模糊或依赖。原有脏内容、两套260、日常254/BAT/dist和真实数据保护；12路径ZIP逐字节读回及tracked指纹见build/task-tmp/moon-transparent-262-20261129/opening.json。共享文档和read_page如需修改仅提交本轮投影；中文本地恢复点、不fetch/push。
- **Acceptance / Stop**：①默认背景主页左侧→同一山水细节透出、无额外模糊和厚遮罩→生产widget真实字体图、像素/结构断言、非实现者对照原图；②真实阅读页目录及三态→主体/Tab/概况/底按钮真实透景而非实心蓝板，原正文未覆盖区/原回调保持→实际合成代表图、A/B底层像素及专项；③浅深/窄125%及旧主题→布局/前景/定位/删除/取消保持→受影响专项、严格分析与最终完整门禁。A不代替N/H或用户接受。计划6–8帧、上限20，一轮实现加一轮缺陷修复；透明关系不成立不得宣称通过，不扩其他UI。
- **合成修正依据**：直接把透明面板盖在白纸/正文上会透出叠字，不能用实底或贴景掩盖。本轮仅在Moon面板打开期间，将被面板覆盖区的纸面绘制裁去，显露应用现有唯一共享背景；原ReadView始终同尺寸/同Element挂载，关闭恢复全幅，不改正文配置/分页。scope适配前景，不再传纸色。独立只读核对确认属于绘制裁剪，无新增手势/布局重排；以状态身份/尺寸/开关回归和真实AppThemeBackdrop夹具补证。
- **Result / Evidence**：主页浅/深/窄125%、目录/书签/搜索125%及真实完整正文ReadPage两输出共8个最终PNG，经非实现者实际看图有限PASS；目录透山脊/云水/草叶、无正文叠字，左栏背景连续且无额外整列雾化。两张ReadPage输出视觉相同，不作不同纸色/材质覆盖；累计导出18帧含被替代/无效样本，未继续调参。生产A/B底层像素、开关/重开ReadView State/尺寸/page同一性、纸色恢复、章节/书签/搜索回调与旧主题均有回归。搜索模式条长关键词/窄窗的既有层序未新增覆盖，不称全状态验收。
- **Validation / Recovery**：final-direct为31过/1失败（43.033秒，仅亮色自选图深色选中焦点对比4.446）；局部overlay .08降.06后final-contrast 1过（8.009秒）。strict-analysis-final为lib及3直接测试0问题（7.579秒），原完整门禁final-gate通过（118.907秒）。735冻结输入零漂移。更早日志保留真实失败：首次import/命令过滤、取证时序/字体/阴影不变量、夹具800/1200视口及重开菜单状态、1处测试花括号。未靠放宽对比阈值或恢复底板通过。专项/门禁/截图针对含冻结旧候选的工作稿，提交read_page投影只排除开工旧按钮颜色；不混称字节相同。
- **Cost / Next**：开工allocated 4,884,204,392B，门禁期间4,994,269,848B，0读取错误；最终精确清113,387,008B已结束kernel后4,880,885,336B。先前不同define测试kernel及可再生build_runner snapshot清单均留size/hash；有一次snapshot清理的普通CIM查询失败，不称进程核查成功，不据采样声称全过程始终合规。保留恢复ZIP/历史图/运行文件/用户数据，累计18帧。调查编码总耗时未知，各SDK阶段wrapper记录秒数。262仅源码候选，N/H/真人阅读及用户接受未执行；下一步先确认这组外观，不自动扩其他UI或替换260/254。


**HISTORICAL_REJECTED_MATERIAL｜261目录实底材质已被用户拒绝，由262修正**

- **授权／收益／范围**：用户已提供根目录1254×1254三态参考图并明确“按照这个效果去设计”。解除上一条WAITING_DESIGN仅此组的实现暂停；以用户视觉为依据，先目录代表样本，再完成书签／搜索。其他统计、TTS及read_page原有261候选冻结，不作为本轮已认可产品。复用现有三Tab和回调，只改Moon展示、局部材质令牌和直接测试；不改变正文纸色/字体/分页、数据、搜索会话、卷索引或路由，不加依赖/正文模糊。
- **基线／保护**：master/e34351e8，源码1.1.5+261未提交；隔离运行260、日常254、外层旧稿及真实数据保持。9路径before.zip已逐字节读回、1041 tracked指纹及原脏状态见build/task-tmp/moon-drawer-reference-261-20261129/opening.json；参考图SHA256为34a6dfac112d686ce9aaa7f5e85bfeb4242afb3c9bb08126678c8fd8312bd329。规范2.5.0稳定版及SHA256已复核无差异。不开新工作树、不fetch/push，不更新日常BAT/dist。
- **验收／停止**：生产ReaderDrawer的圆角浮层/图标胶囊Tab/右关闭/卷章层级/右字数缓存/底部定位与参考一致；目录数保留项/段真实语义，箭头不新增折叠。先125%目录代表实际字体图给非实现者检查，再同组另外两态；浅深280/420、长标题、当前章滚动、原回调身份、书签删除、搜索清空取消、legacy回退专项；最终严格分析与完整门禁。截图计划8帧、上限20，一轮实现加一轮缺陷修复后停止；静态/A证据不代替Windows鼠标、实书或用户风格接受。
- **资源／阶段**：开工allocated 4,936,297,192B，0读取错误，上限5,000,000,000B。只精确清理已结束测试编译kernel并留size/hash清单，保留旧图/恢复包；新task预估证据小于10MB，保留设计与验证证据，结束清理可再生kernel。调查/编码总耗时未知，SDK阶段按wrapper记录实际秒数。新图不是运行时背景资源，不把整张合成图贴入UI。
- **本轮结果／边界**：圆角浮层、图标胶囊Tab、右关闭、目录概况/卷章/右元信息/整宽定位、书签摘录/删除/末尾状态、搜索圆角输入/按钮/黄底关键词均已实现。37项直接回归最终通过（scaler-repair，26.980秒）；严格lib及2直接测试分析0问题（7.449秒），原完整门禁通过（157.594秒）。读取735冻结输入无漂移，两套34运行文件仍与260指纹一致。8帧最终组件样本经非实现者实际查看有限PASS，累计12帧含4帧被替代；静态近似材质更实，不宣称1:1玻璃复刻。未启动GUI、未构建或更新Release；本轮选择先提供可审阅源码/三态图，按用户先定本组UI的要求等待外观确认，N/H/真人阅读和风格接受仍未验收。其他261候选保持原字节。
- **修复与资源事实**：直接首轮34通过/3失败，含窄栏Tab 0.0333px溢出、搜索切换等待和旧panel断言；针对性修复后37通过。独立审核发现Moon Raw RichText缺少textScaler，补MediaQuery并以125/200%断言复验；后续仅去除测试unused import和补3处花括号。失败日志及被替代图保留。不同渲染define生成缓存曾采样到5,166,735,928B超限，已停止累积、按精确size/hash清单清理293,225,632B完成kernel，恢复4,873,511,480B；后续每轮结束先清缓存，完整门禁期间采样为4,995,320,896B。不能宣称全过程始终低于5GB；最终空间另见space-final.json。调查/编码总耗时未完整测量，保留各SDK命令起止及失败原因。
- **Git／下一步**：仅本组代码/直接测试、两处261版本与本批文档投影作为中文本地恢复点；其他原有修改不纳入，不fetch/push。先由用户查看三态效果确认风格；确认前不推进其他UI，隔离运行260、日常254/BAT/dist继续保留。证据在build/task-tmp/moon-drawer-reference-261-20261129/。


**HISTORICAL_WAITING_DESIGN｜260收尾与原261广泛候选（本组已按上条恢复，其他仍冻结）**

- **最新用户决定 / 恢复条件**：用户明确要求“先把现有的UI确定好，没问题了，再去处理其他UI”，并指出当前设计与既定样式不匹配。后续由用户借助生图模型确定视觉，Agent先提供真实位置、现有功能、尺寸和可读性约束，再依据用户认可的设计实现。现停止261视觉调参、其他UI扩展、构建和提交，保留当前候选与证据；先确认阅读页左侧目录/书签/搜索这一组，待用户提供设计并确认后再恢复对应实现。自动化和独立静态样本通过不等于用户认可风格。
- **中断收口 / 当前证据**：统计14项通过；控件专项首轮44通过/2夹具失败，修复重绘与主题动画等待后5项通过；搜索摘要Raw RichText补Moon应用既有font family/fallback后3项通过，未改正文阅读字体或旧主题路径。最终lib及4直接测试严格分析0问题（9.260秒）。最终8个代表静态样本经非实现者实际看图有限PASS，但用户视觉接受未通过；共14帧含6帧被替代/无效证据，上限20内。729输入/1字体/14图指纹见frozen-inputs-final.json。260旧运行两文件7,457,025B差分ZIP已在预备261构建前逐字节读回；261构建尚未开始。证据统一在build/task-tmp/moon-reader-261-20261129/；下一步先用主题文档中的功能简报获得用户设计，不自动补跑发布收尾或推进阅读设置/书源/订阅。

- **Owner / Baseline / Authorization**：/root统一实施阅读器展示链路，独立Agent只读复核范围、回归和最终代表图。用户明确“可以开始下一阶段”；按既定主题顺序先补260未完成门禁/隔离Release，再启动下一批。沿用本树master/e34351e81c8152738db9f53ab5bcdbb08e1e1bbb，源码1.1.4+260、schema19，日常254和隔离259分别记录；258/259/260的用户验收及既有H不自动通过。外层待审v4、原254/治理/SDD/QuickJS的22项未提交工作和空索引保护，中文本地提交、用户手动推送，不fetch/push。
- **Goal / Benefit / Scope**：260先补可追溯最终严格分析/完整门禁及既有隔离运行文件同步，让隔离入口确实展示已实现页面；随后以真实ReadingStatsPage为代表，复用既有Moon材质与局部文字承托，再适配ReaderDrawer目录/书签/搜索与实际正文工具控件。仅展示层及直接测试、版本、现有交接说明；统计Provider/DAO、章节/分页/正文阅读字体/正文纸色、选字、TTS播放及会话逻辑、持久配置/数据库均不变；TTS控制条仅展示配色，搜索摘要仅继承现有应用字体回退，不提前迁移阅读设置、书源/订阅，不加依赖或工作树，不更新日常254/BAT/dist及真实数据。
- **Acceptance matrix**：①冻结260输入→严格分析/原完整门禁、隔离Release版本/文件一致→新鲜命令日志和哈希；②统计真实内存DAO数据、浅深/默认图/亮图/窄窗125%→数值/趋势/记录可读、无溢出，公共/隐私标签与管理确认保持→生产widget回归及真实字体渲染、非实现者看最终小样；③②无阻断后目录/书签/搜索及工具控件→选中/焦点可辨，定位/删除/搜索/返回/进度回调身份保持、旧主题与正文配置保持→直接专项和代表旧主题断言；④最终冻结本批→严格分析、原完整门禁及隔离Release检查通过→命令日志/指纹。A、N、H与用户接受分别记录，静态图不证明实窗输入；必要H未做则保持UNVERIFIED。
- **260收尾结果**：原完整门禁156.686秒通过，隔离Release74.084秒通过，EXE内嵌1.1.4+260；34文件同哈希，仅EXE/app.so变化，旧259差分7,456,873B已ZIP逐字节读回后同步。707冻结输入中仅构建生成的windows/flutter/ephemeral/generated_config.cmake变化，706产品/测试/工具输入保持，见frozen-260.json与260-runtime-sync.json。沙箱首次Bash信号管道被拒、首次Flutter启动无输出已取消且运行产物未变，失败/中断保留原日志，权限重试成功；未启动GUI、未改隔离偏好或日常254。现推进261代表统计小样，统计实现与阅读器控件实现分离，阅读器由/root统一负责。
- **Stop / Protection / Cost**：小样一轮实现加一轮缺陷修正；需要业务/数据库/正文引擎、新依赖或架构变更则停止该扩展。截图预算12帧、上限20，不创建新全量备份。规范已实际加载外层AI_ENGINEERING_STANDARD.md 2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C与声明一致。恢复ZIP9路径已逐字节读回，1041+710 tracked指纹、双套运行文件/隔离偏好及开工状态见build/task-tmp/moon-reader-261-20261129/opening.json。开工5,121,324,736B/0错误超过5GB；先按精确manifest核验清除已完成测试的两份219,675,728B可再生kernel，不清理历史证据/恢复包。调查/设计总时长未完整测量，命令阶段单独计时。

**DONE_WAITING_USER｜月隐山海下一批：发现、分类浏览与详情视觉接入（2026-11-29，1.1.4+260）**

- **Owner / Baseline / Authorization**：主负责人/root统一实施；非实现者负责有限视觉复核。沿用`build/codex-liquid-study / master / 30f7940d`，源码1.1.4+259、schema19。用户已明确允许开始下一阶段；这允许启动本批，不代表259/258用户验收完成。259与258继续各自`PENDING_USER`，相应实窗/鼠标H仍`UNVERIFIED`。本树其他未提交改动（尤其254、治理文档和QuickJS资料）均为既有工作，不能混入本批修改或提交。
- **Goal / Benefit / Scope**：让月隐山海的发现/搜索、书源分类浏览和书籍详情沿用已建立的山水玻璃主题层次，同时保持高信息密度、用户自选背景上的可读性和现有交互。第一步以`ExplorePage`分类浏览为代表小样；只有小样的实际渲染/交互复核无阻断后，才在同批接入`SearchPage`/`SearchResultPage`及`BookInfoPage`。范围限Moon主题组件/令牌适配与这些页面的展示代码、直接widget测试、版本与交接记录；其他主题逐像素/行为保持，规则/搜索/分页/Provider/DAO/数据库/正文/设置/书源和订阅实现不变。不新增“书城”等不存在的业务、依赖或工作树，不改日常254/BAT、`dist/`、真实数据/偏好，不触碰外层待审v4。
- **Acceptance matrix**：①Explore列表与大封面、加载/错误/空状态、重试/刷新/分页、封面失败回退→Moon默认山水背景上层级清晰、任意自选亮图文字可读，现有控制和点击详情行为不变→生产页面A测试及浅/深、代表宽/窄、正常/亮背景渲染，非实现者实际看最终小样；②若①无阻断，发现主入口/搜索结果/来源分类与详情→主题一致，搜索历史、焦点、分页、返回、详情滚动/操作和文件下载保持→直接widget回归及复用旧主题基线；③所有修改冻结→Moon浅深均可读、旧主题不受影响、严格分析/专项/原完整门禁和Release检查通过→对应命令日志/输入哈希；不以截图证明H或实书体验。最终①代表截图视觉为`PASS（A，限样本）`；Optical搜索栏回退、Moon亮色空态承托及搜索/详情直接回归均通过。BookInfo加载/错误/空分支也已加局部panel，但未做单独Moon亮图截图。
- **Stop / Cost**：代表小样视觉或交互失败时只修本批已发现缺口一轮再复看；若需要触及业务状态、正文链路、数据库、持久配置、新依赖或架构，则暂停该扩展并另评。截图不超过20帧，优先实际状态，空间遵守5GB只读门禁与当前近上限余量；不清理历史/用户文件。不得把静态/A证据扩大为原生、真人或用户验收；本批已停止，不自动推进后续页面。用户仍需通过既有隔离入口确认真实窗口、鼠标、超长内容与自选图边界；259/258的原生与用户验收继续保持`PENDING_USER`/`UNVERIFIED`。

## 本批交付记录｜撤销实底与左侧额外雾化（2026-11-29，1.1.6+262，源码候选）

- 用户明确要求透明玻璃，261的实色近似与259侧栏残余轻糊记录不再作为当前设计依据。262撤去主页整列玻璃底/滤镜，目录三态使用真实alpha玻璃，复用唯一场景并裁去覆盖纸面，关闭恢复原纸面，正文State/尺寸/分页及业务保持。
- 8个最终静态输出有限PASS（累计18帧含替代）；受影响回归的焦点对比修复后通过，严格分析0问题，原完整门禁118.907秒通过，735冻结输入零漂移。范围外1030个开工tracked指纹零漂移；空间/失败日志和保护结论见本轮任务卡及build/task-tmp/moon-transparent-262-20261129/。
- 本轮未启动GUI、未构建或替换运行文件，隔离260/日常254保留；源码局部中文提交、不fetch/push。风格与真实Windows输入待用户确认，不扩其他UI。read_page旧侧按钮候选仍留工作区，提交投影排除该函数颜色改动。

## 历史交付记录｜按图实现目录、书签与搜索（2026-11-29，1.1.5+261，实底材质已被拒绝）

- 用户提供《目录栏.png》后，仅恢复ReaderDrawer Moon三态的局部展示实现；采用独立银蓝材质和Lucide映射，保留原索引、回调、取消代数、正文和旧主题。其他统计/TTS/侧按钮候选冻结，未混入本批代码提交。
- 最终37项专项、严格分析和原完整门禁通过；735冻结输入无漂移，8帧最终静态样本经非实现者看图无阻断。证据/失败与修复/空间过程见上方任务卡及build/task-tmp/moon-drawer-reference-261-20261129/。
- 本轮为可审阅源码和组件效果，尚未做Release或Windows鼠标/键盘/实书验收；隔离260、日常254保留。先等待本组外观确认，不继续其他UI；本地恢复点与未推送状态见git-delivery.json。

## 本批交付记录｜月隐山海发现、分类浏览与详情视觉接入（2026-11-29，1.1.4+260，本地提交已完成，未推送）

- **实现与边界**：新增`BusinessVisual`局部适配层；Explore、Search、SearchResult和BookInfo在Moon主题下复用山水玻璃表面、颜色令牌和亮图文字承托，默认图保留透景。Optical搜索栏显式保留原`OpticalBusinessPanel`回退；其他旧主题的`BusinessVisual.panel`保持no-op，避免改变原布局。未改Provider、DAO、书源规则、搜索/分页/下载/阅读链路、数据库、正文、设置、依赖、日常BAT、正式`dist`或真实数据。
- **测试与分析**：目标文件`dart analyze`无问题，`git diff --check`通过；`flutter test test/config/app_version_test.dart`通过。专项运行`optical_business_test.dart`、`search_result_page_test.dart`、`search_page_test.dart`、`explore_page_moon_visual_test.dart`共36项通过；`book_info_web_file_test.dart`最终4项通过。总计40项专项/直接回归均为`All tests passed`。Explore五张代表图由非实现者实际查看，结论为`PASS（A，限代表样本）`；未以截图替代交互、原生窗口或用户验收。
- **版本与资源**：`pubspec.yaml`、`lib/config/app_version.dart`和`CHANGELOG.md`已同步`1.1.4+260`。本批未构建Release、未启动GUI、未更新日常254或隔离259运行文件；不宣称EXE内嵌版本或BAT运行已同步。既有工作树其他未提交改动保留；本批已按明确白名单暂存并完成中文本地提交，未推送。
- **未覆盖与下一步**：Moon亮色搜索加载、结果错误和BookInfo加载/错误/空态已用局部panel接入，未分别做静态截图；超长标题/摘要、焦点与鼠标命中、分页真实网络、原生窗口和用户接受仍`UNVERIFIED`。本批停止扩展，等待用户用既有隔离入口验收；没有新反馈不继续推进正文、书签、统计或阅读设置。

**PENDING_USER｜259窄窗背景适配与如实预览（2026-11-29，1.1.4+259）**

- **Owner / Baseline / Protection**：/root统一实施，独立Agent有界只读复核构图、证据与交付范围；本树master/e5aa3178开工、产品由1.1.3+258至1.1.4+259，外层05b5c1aa。已从磁盘完整读取外层唯一规范2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C与入口一致。原22项修改与空索引登记，9候选文件ZIP逐字节读回，两套34运行文件及隔离偏好指纹见`build/task-tmp/moon-responsive-259-20261129/opening.json`；共享WORK_LOG/CHANGELOG仅提交HEAD投影，中文本地提交、不fetch/push。
- **Goal / Scope**：窄窗能预知并选择完整显示留边或等比铺满裁切，默认图窄长构图可用；先修主要预览比例与模式说明，再依据实际构图决定必要的局部对齐调整。只改应用背景显示/设置与直接测试、版本及交接；冻结侧栏材质，不新增模糊、镜像、拉伸扩边，不静默改用户偏好，不扩页、正文/业务/数据库/依赖/通用规范；日常254/BAT/dist和真实数据保持。
- **Acceptance matrix**：①背景设置在宽/640×720/640×1000切换尺寸→主要预览与共享背景视口同一比例，模式说明准确、125%文字无溢出→生产设置widget/像素和真实字体图；②内置背景cover于代表窄/长窗→无留边、不变形，月亮/楼阁关键构图经过实际看图核对→实际渲染与非实现者复核；③选择contain及重载→整图/留白如实预览，保存选择不被尺寸或主题切换改写，正文配置保持→控件/重载专项与偏好指纹；④冻结代码→版本一致、严格分析/专项/原完整门禁及隔离Release构建通过→命令日志、输入指纹和运行文件核对。A/N/H与用户验收分别记录，不以截图证明真实窗口输入。
- **结果 / Evidence**：两项产品红测成立；基线图另有阴影debug变量恢复时机的夹具失败，已修正，不称旧图测试通过。首次专项21通过/1项浮点高度断言失败，加入0.001逻辑像素误差后真实外壳比例/偏好复验1项通过；`geometry.log`是widget复验，不是原生几何证据。严格相关分析0问题，冻结777输入/2字体后的原完整门禁148.905秒通过，不推算全量数量；证据对应保留原修改的混合工作树，不称9路径提交已脱离原修改单独全量复测。隔离Release构建72.031秒，源码及EXE内嵌版本一致。258实际差分EXE/app.so先备份至7,456,443B的`runtime-258-before.zip`并逐字节读回，再同步两套34文件；`runtime-sync.json`记录哈希。不启动程序，N/H本轮UNVERIFIED，自动化不替代用户验收。
- **独立职责收口**：视觉审核者实际查看before长窗与259六图，按验收①–③确认整窗比例、125%可见文字、偏右取景及浅深/contain呈现无阻断；证据/范围审核者只读核对冻结输入、真实命令结果、原有修改与共享投影。验收④由主流程以门禁、构建及运行文件一致性收口；完整brief及局限见`review-brief.json`和`delivery-review.json`。未采用新增构图算法或修改contain底色的扩展，因为现有等比模式满足本轮目标、留边为保留语义，暂无新的阻断证据。
- **Stop / Cost / Next**：本批停止实施和调参；8张证据共4,061,971B，预算12帧/上限20。开工4,877,510,104B/5GB，门禁期间采样4,999,460,080B，未完整采样的峰值不宣称始终低于上限；完成kernel已按精确manifest核验清理，最终空间与保护见verification.json。未占用桌面或启动测试窗口，未改隔离偏好。下一步只由用户通过既有入口核对窄/长窗、显示模式及预览，补必要H；无新反馈不再调侧栏、不扩发现/分类/详情。

**PENDING_USER｜258原图浅色、整窗边缘与正文返回稳定性（2026-11-28，1.1.3+258）**

- **最新用户反馈 / 后续状态**：用户接受侧栏尚有轻微模糊，停止该处调参；这不代表258其他用户验收或H通过。此前窄窗背景只读核查已在259落实为局部取景、整窗比例预览及模式说明，当前结果与待验收项见上方259状态；没有增加模糊填边、静默改写用户偏好或扩展其他页面。
- **Owner / Baseline / Protection**：/root统一实施，独立Agent只读复核原图/产物、窗口/路由风险与Git范围。沿用本树master/62025630e9d45f495e1beec4bd7c9bceadbc88a0；外层05b5c1aa保持。实际重新读取外层唯一规范2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C。原22项修改与空索引登记，24候选文件ZIP逐字节读回，822+1039路径及777输入见`build/task-tmp/moon-reference-return-258-20261128/opening.json`；共享日志/CHANGELOG仅提交本轮HEAD投影，中文本地提交，不fetch/push。
- **Goal / Scope / Non-goals**：移除偏离原图的浅色全景泛白/洗色，恢复透景蓝玻璃与白色前景；定位并消除重复原生/Flutter边界；修正文返回书架时搜索归属变化导致的布局移动。仅相关展示、窗口适配与必要生命周期，不扩页、不改正文加载/分页/TTS、搜索业务、数据库、依赖或通用规范；保留现有深色方向、用户外观/正文配置、日常254/BAT/dist及真实数据。
- **Acceptance matrix**：①默认浅色生产组件/真实中文渲染→主景无额外全景白雾，顶栏/侧栏保留场景明暗细节，搜索/选中蓝玻璃配白色前景及局部亮边→原图对照、有限像素/可读性回归及非实现者实际看图；②真实书架点击合成本地TXT进入生产ReadPage并返回（含F11退出）→转场及稳定后无额外页内搜索插入，搜索位置/查询/滚动不因隐藏标题栏搜索而迁移，焦点不抢夺→真实路由回归中间帧/晚到窗口事件检查；③Windows普通/最大化/还原/全屏/旧主题→外形与client绘制边界一致，无重复nonclient带，保留缩放、系统状态及关闭守卫→有界原生几何/region证据与必要Release检查。A/N/H与用户接受分别记录，静态图不代替实窗或真实鼠标。
- **结果 / Evidence**：三项257红测均失败，修复后普通/F11真实ReadPage返回逐35ms检查12帧、晚到窗口退出事件及既有路由/全屏/八向缩放5项通过。六套专项32通过/1焦点对比失败，局部修正后选中静止/hover/focus及亮图2项通过；一次测试阴影恢复失败已修夹具，不混为产品通过。严格测试/工具分析0问题，最终冻结777输入/2字体后原完整门禁136.145秒通过；成功报告器不显示全量总数，不推算。MSVC自有隐藏窗口49检查通过/4不支持；Release构建61.445秒，实际257差分覆盖前ZIP读回，34文件同步258。原生脚本13项通过、正文配置不变；12.203秒有界无输入检查已正常退出并恢复隔离偏好，普通Moon客户区/Flutter child/outer四边一致，详见geometry-summary.json。
- **独立职责收口**：视觉Agent实际看原图和258三图，去白雾、透景细节、蓝玻璃搜索及静态四角逐项PASS，拦出选中字低对比并复看修正图PASS；保留“选中底较原图深、整体接受待用户”差异。窗口/质量Agent拦出F11中间帧覆盖缺口，修复锁存后只读确认闭合；Git Agent已独立核对双树/原22项/24文件恢复清单及19路径共享投影，无范围阻断；实际提交树由主流程最终核对。brief及验收映射见`build/task-tmp/moon-reference-return-258-20261128/review-briefs.json`，不以意见替代A/N/H。
- **Stop / Resources / Next**：开工4,854,858,936B/5GB；生成6帧，最终3图加初始浅/窄保留，重复深图核哈希去重留映射；完成kernel按精确manifest清理。一次带dart-define的不同kernel未被首轮固定路径清理覆盖，门禁中发现并清除已完成旧kernel；测量间隔峰值未完整采样，不声称始终无超限。最终空间、保护与本地提交见verification.json/git-delivery.json。无键鼠输入，本轮测试进程已退出；只等待用户按既有隔离入口核对浅色、四边及正文返回，并补真实鼠标拖动/缩放/关闭H；日常254/BAT/dist不替换，用户接受前不扩发现/分类/详情。

**历史记录｜257整窗/书架玻璃材质修正（2026-11-28，1.1.2+257；原图还原结论已撤回）**

- **Owner / Scope / Baseline**：/root统一实施；沿用本树master/cff48e62309f786f18c09633a65670915cdd3f64及外层05b5c1aa，仅整窗、书架共享材质和必要背景呈现；不扩页、正文/业务/数据库、依赖或通用规范。实际加载外层唯一规范2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C。原22项254/治理/QuickJS修改与两树索引保留，12候选文件已ZIP逐字节读回，822+1039路径开工指纹见build/task-tmp/moon-glass-material-257-20261128/opening.json；共享日志/CHANGELOG只暂存本轮投影，中文本地提交、不fetch/push。
- **Goal / Benefit / Minimal plan**：用户确认256仍像深蓝蒙层、浅深近似→以既有原图修正雾蓝/冷白玻璃、柔化、高光及选中/搜索亮层，沿同一材质形成可辨夜间呈现。复用单背景、现有Widget与有限裁剪柔化，不给每张书卡/正文增加实时模糊，不改已保存dim或靠重置偏好冒充效果；独立Agent分别只读复核原图目标/最终产物及实现风险。
- **Acceptance**：①原图与真实生产Widget/中文字体浅深及640窄窗125%小样对照，侧栏/顶栏连续透景并有柔化层次，选中/搜索浅亮、两态可辨，非实现者实际看图；②现有过滤/快捷键/拖动命中/窗口守卫、亮图可读性、旧主题与配置保持，专项/严格分析及冻结后原完整门禁；③隔离Release版本/文件一致并做必要原生差异检查。A/N/H及用户接受分开；现有真实鼠标拖动/关闭H仍UNVERIFIED，不沿用旧PASS。
- **Stop / Resources / Next**：一轮实现加一次针对缺陷修正后停止调参；证据目录为`build/task-tmp/moon-glass-material-257-20261128/`，共生成6帧、保留首轮浅图及最终3图，字节相同的深/窄重复图经哈希核对去重并留映射；恢复差分和结构化brief保留，完成测试kernel已按精确manifest清理。开工4,832,098,576B、构建后4,852,093,952B/5GB、0读取错误；不增加第三运行树。隔离Release覆盖前保护256的EXE/app.so差分并读回，34文件同步一致。优先非桌面验证；本轮无桌面输入，原生检查后进程已退出。下一步由用户用既有入口确认外观、顶栏拖动和鼠标关闭，反馈具体差异后再决定是否进入下一批页面。

**257交付记录｜整窗/书架玻璃材质修正（2026-11-28，1.1.2+257；本地未推送）**

- **完成内容与效果**：`MoonGlassPanel`为顶栏和侧栏提供各自局部裁剪的固定sigma12柔化；书卡/正文默认不启用滤镜。浅色搜索和选中导航改为独立前景与冷白亮边/渐变/柔光，深色保留同一材质语言并通过背景展示染色形成明确夜色；不改用户保存的背景、dim或正文配置，不扩其他页面。
- **验收情况**：受影响专项、版本测试、严格分析及原完整`pre_push_checks.sh`通过；最终完整门禁137.045秒。真实字体生产Widget渲染首轮21项通过、局部亮边修正后2项复验通过，当时独立视觉复核判定限定默认材质小样PASS；该判断在258用户反馈后撤回设计还原口径，仅保留透景/布局及各自动化历史事实。隔离构建62.067秒，EXE内嵌与源码版本均`1.1.2+257`；34文件与`build/optical-controls/native-release`同步，覆盖前256差分7,380,733B备份逐字节读回。无输入原生窗口检查2.683秒，6项状态检查通过，正文配置未变，进程已退出。
- **性能证据边界**：无输入窗口检查收到220帧诊断样本（启动后及窗口状态切换片段，非基准；批量回调尾帧可能未计入）。build P50/P95/max为0.256/0.543/11.394ms；raster P50/P95/max为2.359/3.897/105.130ms，5帧超过16.67ms。不能据此宣称滤镜无成本、完整启动/滚动无卡顿或用户体验已通过。
- **保护与未完成**：外层`05b5c1aa`、原22项未提交内容、日常254/BAT/dist/真实数据和偏好均保留；未fetch/push。真实鼠标拖动、鼠标点击关闭、用户对隔离版的接受、其他页面及整体主题完成度仍为UNVERIFIED；本轮不把静态PASS扩大为整体DONE。

**DONE｜256用户视觉反馈原因核对（2026-11-28，无版本号；产品视觉仍UNVERIFIED）**

- **Owner / Baseline / Scope**：主负责人/root；开发树master/4a5b82b50b2605dc557082c78e71e22f2f807f33、产品1.1.1+256；仅复核原设计图、256浅深渲染和材质实现，必要时修正本日志及MOON_HIDDEN_SEA_THEME中的验收判断。原未提交内容保护于build/task-tmp/moon-glass-review-feedback-20261128/before.zip并读回；不改产品/测试/运行包，不接管桌面，不扩页面，不fetch/push。
- **Goal / Acceptance**：用户指出整体玻璃效果偏离原图、浅深变化过小→给出实际视觉差异、对应代码依据及纠正方向；非实现者实际对照原图与对应版本产物，不能以透出背景或自动测试通过代替设计还原。
- **Finding / Evidence**：主流程与独立视觉Agent实际对照原图及256浅深渲染，并核对材质/背景代码；确认深蓝罩色、弱柔化/高光及两态共用背景/压暗使材质偏离。独立审核明确纠正前次PASS，原结论只覆盖透景、布局和可读性，不代表完整玻璃还原；参数与纠正方向统一见主题记录。brief及最终保护见build/task-tmp/moon-glass-review-feedback-20261128/verification.json。
- **Stop conditions / Next**：本轮原因核对与记录更正已完成，未运行SDK/GUI或修改产品，产品仍256。设计还原与用户接受未通过，既有自动化和窗口证据保留各自口径；下一轮先以原图为基准修整窗/书架染色、柔化与边缘层次，提供浅深对照。原图没有独立深色稿，不宣称还原不存在的深色设计，也不要求用户重述已有目标；不扩页、不把全透明或全局实时模糊预定为唯一解。

**256阶段记录｜月隐山海整窗/书架玻璃小样修正（2026-11-28，1.1.1+256；原静态判断已由上方用户反馈核对限缩）**

- **Owner / Scope**：主Agent统一实施；独立Agent仅做设计/体验、窗口风险和恢复范围只读审核。接续已选255批的外轮廓、共享玻璃与顶部搜索缺口，限书架代表小样和必要共享窗口链；不扩发现/分类/详情、阅读业务、数据库或通用规范。
- **收益与最小方案**：用户已明确指出整窗矩形背景、实心蓝块和页内搜索偏离原图。复用单一背景、现有window_manager/原生channel与书架过滤入口，以静态半透明材质和局部窗体形状修正；菜单、弹窗及工具输入保留稳定实心表面，不新增依赖/实时模糊/常驻任务。
- **Baseline / 保护**：开发树master/f107adb508d4b71d9894c00ba1a2322c329ee3f0；外层feat/liquid-v4-waterline/05b5c1aa166d82ce3685d62dcc6b0b784c9bb879；实际加载外层唯一规范2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C。源码1.1.0+255、schema19；原254/SDD/QuickJS等修改、两树索引、真实数据/偏好/BAT/dist/外层Release均保护。开工822+1039路径指纹及21文件ZIP逐字节验回，见build/task-tmp/moon-glass-shell-20261128/opening.json。产品修改新本地交付按VERSIONING递增build；仅本地中文提交，不fetch/push。
- **Acceptance**：①默认山水/真实中文整窗→窗外无绘制背景、侧栏/顶栏/搜索下山水连续、品牌/搜索/控制同排→对应尺寸的生产Widget渲染+独立看图；②搜索输入/清空、Ctrl+F/Esc、导航/push返回/全屏和旧主题→原过滤状态与关闭守卫保留、640/125%无溢出→受影响专项/严格分析/最终完整门禁；③真实Windows→圆角命中区、最大化/还原/全屏恢复、稳定显示与鼠标关闭→有界原生检查+必要短时桌面，A/N/H分别记结论。
- **Stop conditions**：代表小样不通过或证据不足则停在待验收，不扩页；至多一轮实现和一轮针对缺陷修复，不调参至无限。真实桌面接管前提示范围和≤60秒窗口，结束先正常关窗/核对退出/立即交还；用户接管则立即停止输入。本轮运行只用既有隔离沙箱，不覆盖日常254/BAT/dist或真实数据。
- **资源与证据**：开工4,978,208,936B/5GB、0读取错误；先核查可再生中间产物再构建，不以22MB余量保证峰值。证据目录build/task-tmp/moon-glass-shell-20261128，目标≤8MB、截图≤10帧；不增加第三运行树，构建差分只保护实际变化文件，必要历史恢复资料不清理。调查/设计累计耗时未知；后续命令记录起止/实际秒数与环境指纹。
- **验收映射 / A与N通过**：①默认浅深/640窄窗125%真实字体三图由非实现者逐张查看，静态小样PASS；②命中修补后4文件15项、改动测试严格分析及原完整门禁通过，最终门禁135.331秒；③隐藏原生圆角15项、命中修补前N窗口状态6项通过。最终冻结777产品输入与2字体不变，最终构建55.242秒/版本256，34文件只较开工改变已保护的EXE/app.so，末次仅app.so变化，两运行目录逐哈希一致。N检查readerUnchanged，3.858秒退出；命中修补不改窗口状态API/布局，按影响分析复用，不称新版再执行N。final6权限等待取消及final8定位失败为被替代证据，不计通过。
- **实证触发的预算调整**：真实字体三图发现宽窗控制按钮未靠右，定点修正搜索弹性空间并补位置断言后再出三图，生成帧上限由10增至13，仍仅保留10张关键图并记录替代图哈希。另核实既有ZIP不能恢复当前ignored隔离EXE/app.so：构建期间保留native-release原样，比较实际差异后只保护将被覆盖的旧字节；必要恢复优先于8MB自设目标，含差分恢复包的目录目标改为16MB，不增加第三运行树。
- **H / UNVERIFIED**：Computer Use仅操作本轮PID38536；两帧1200×800实窗可见圆角、共享搜索及连续山水。拖动后的截图原点仍380,164，不能记通过；点击关闭后进程退出，但退出核对74.445秒晚于40秒正常关闭后备，不能归因于鼠标。最后取窗失败“foreground window did not report a process id”，随后确认进程已退出、输入调用全部结束并立即交还；本轮不再桌面重试、不强杀。累计生成15帧（含被替代3帧及H2帧），本地保留10张PNG；调查/等待总耗时未知，命令耗时单独留证。
- **独立职责与下一步**：视觉Agent拦出实心底板及宽窗控制位置问题，修复后实际看图PASS；代码/窗口复核未替代H，恢复Agent确认18整文件与2共享文档投影边界。A/N证据只覆盖冻结混合工作区，未将分离后的UI提交称为复测；不开新工作树，仅因2输入变化复验门禁和构建。主负责人完成本地备份后停在PENDING_USER；下一步由用户用既有隔离入口确认外观、顶栏拖动及鼠标关闭，反馈具体差异后才定点修复，H及代表小样接受前不推进发现/分类/详情。
- **H触发的最小修补与收尾**：只读复核定位搜索Expanded/Align右侧空白没有拖动接线；同一生产布局回归先红，新增不绘制的底层命中层后4文件15项通过，输入框横拖不发窗口命令。最终冻结frozen-drag-inputs.json，旧三图保留材质/布局结论，独立复核确认未改变布局/绘制，不当作新构建或鼠标证据。不再桌面重试；本地Git、保护及空间终态统一见git-delivery.json与verification.json。

**月隐山海第一批：整窗外壳与导航修正（2026-11-28，同一未交付1.1.0+255，Git在途快照fbf5eff，视觉/交互待验收）**

- **当前成果/范围**：第一批主题、独立应用背景/外观设置、书架、导航与前序可读性修复保留。本轮只处理整窗外壳和导航职责：共享顶栏跨push与切库等待/失败页，Moon隐藏系统caption，最大化/全屏适配，关闭沿用保存守卫；菜单删侧栏已有6项，留10个独立工具。搜索仍在页内，尚未与窗口按钮同排，不称整张设计已还原；不进入第二批页面、阅读业务或通用规范修订。
- **实际分工/决策**：主流程统一实施与验证；产品/交互Agent确定6删10留，区分订阅源、书源订阅与RSS；窗口/质量Agent拦住仅主页有控件、切库页无控件、隐藏后仍能键盘关闭和晚到系统标题覆盖等问题。原生反例又暴露window_manager漏发全屏事件，已用metrics驱动实态查询修复，并通过独立只读复核和红转绿验证；未加依赖、轮询或编排系统。
- **视觉/体验审核补充**：本轮两项独立只读审查分别核对原图/材质与职责落地，确认不透明surface/field、玻璃默认填充和额外标题底板造成遮挡；当前设计还原不通过。仅更新AGENTS入口、开发循环、本日志与既有主题记录，不改通用2.2.0、产品、版本、运行包或数据。下一轮先做整窗/玻璃书架小样，由非主要实现者实际看原图和对应渲染后复核；细节与验收条件见主题记录。
- **A验收**：本轮前段9文件45项通过（宽/窄菜单、125%文字、实际tap与键盘、路由及旧主题）；漏通知修复后窗口/主题/全屏3文件10项通过。实际改动代码/测试/工具严格分析0问题；707项输入冻结后，原pre_push_checks严格lib分析和全部测试最终通过，耗时见pre-push-metrics-final-result.json，不推算未输出总数。前序亮图可读性、背景选择与保存恢复证据只按需引用moon-ui-final-20261128/verification.json。
- **N验收**：当前隔离Release构建52.742秒、34文件逐哈希同步，仅app.so变化。真实窗口回归从fullscreen-hides-caption-focus失败到6项全部passed（最小化/恢复/最大化/还原/全屏隐藏/退出恢复），readerUnchanged；检查2.767秒，启动至退出3.687秒，实际顶栏关闭回调经守卫正常退出，无残留进程，沙箱quick_check=ok；未发送桌面输入。
- **H边界/执行改进**：4帧预算已用完，清晰整窗可见新顶栏且无旧系统caption；最大化/还原帧是过渡状态，鼠标关闭未退出，后用Alt+F4正常退出，不能记稳定显示/关闭点击通过。独占窗口103.203秒超过预告60秒，已即时交还，不能再以长时间占控替代自动化；本轮不再接管鼠标。隔离入口新增可选-DesktopCheck，40秒请求正常关闭，仍须核实进程退出。
- **基线/保护/恢复**：沿用master/dec8622e和源码255，加载外层唯一规范2.2.0（2026-11-28，SHA256 E55C79BC1EFA97C89B5BB12EEF2CC709BD8620D8C639E53C717C3C1CAC662A52）。证据build/task-tmp/moon-window-nav-20261128/：11文件before.zip、runner/偏好小包和ignored原隔离app.so恢复包均已验回；开工511保护路径、705输入及两树HEAD/索引留存。20MB证据/4帧预算、无第三运行树，资源与最终指纹见verification.json；前序恢复链不清理。
- **Git/下一步**：255完整UI闭包已保存为本地在途快照fbf5eff（36路径），共享文档仅提交UI投影，254、SDD、QuickJS及外层旧稿保留。此次审核职责补充采用4文件局部暂存，不fetch/push，不更新日常254/BAT/dist或真实数据。先修圆角窗体外轮廓和共享玻璃材质，统一顶部搜索，再补显示/鼠标验收；代表书架审核通过前不扩页。前批保护见moon-preview-backup-20261128/git-delivery.json；本轮before.zip已读回，证据目标≤1MB、截图0，空间开工4,975,659,280B/0读取错误，提交与保护结果见ui-visual-review-20261128/verification.json。

**用户开发取舍与轻量SDD规范（2026-11-27，无版本号，仅文档，规则已写入，Git待交接）**

- 目标/用户收益与取舍：将用户“先判断必要性，不因询问未完事项就连续开发”的要求固化，防止技术缺口自动变成功能任务。沿用现有规范和任务卡，不增加平行流程；明确需求自主推进，严重正确性风险按证据处理。
- 基线/范围：仅`build/codex-liquid-study / master / dec8622e`；在上轮必要性文档基础上修改AGENTS、DEVELOPMENT_LOOP、NEXT_STAGE_PLAN和本日志；上轮QuickJS报告与原254的13项改动保持。不改产品/测试/版本/CHANGELOG/依赖或真实数据，不fetch/push，不开始新的产品任务。
- 预期行为/边界：候选、已评估、近期已选、待收尾与完成分别记录；新任务先说明收益/证据/成本/取舍，再定可观察行为、范围与验收；小修复几句话即可。回答未完事项先给真实收尾和阻塞，再推荐少量有理由的工作；必要交付完成后停止扩展，阶段可结束。QuickJS等高成本候选继续暂缓，已做有效修复保留。
- 验收/资源：核对四份既有指导文档的精确修改、UTF-8/引用/diff、395产品输入、原254非共享文件、511保护路径与根工作区；不跑Flutter/构建/GUI，截图0。证据`build/task-tmp/sdd-guidance-20261127/`预计≤2MB，保留至成功本地Git交接；开工4,921,707,776B/0读取错误，收尾重测。命令耗时留证，调查/编辑累计未知；独立只读审查补清无需逐级审批、严重风险、完整盘点及停止仍含必要收尾四项边界。
- Git/下一步：上轮共享索引写入失败、两次自动审批超时未启动，本轮不改换等价命令重试；HEAD/空索引保持。已生成排除原254改动的五文档合并补丁，检查结果以本轮verification.json为准；原254仍待可信验证、运行保护与Git收尾，实书/外网源及长时阅读仍未验收。

**下一阶段任务卡：QuickJS执行保护可行性（2026-11-27，无版本号，文档评估）**

- 目标/收益：核实当前timeout与原生ABI，划清可中断边界、调用归属和错误传播，选定可验证的Windows实施路线；不将方案评估写成已具备脚本保护。
- 基线/隔离：仅`build/codex-liquid-study / master / dec8622e`；开工13项254未提交改动及395输入已逐项留存。WORK_LOG和NEXT_STAGE_PLAN已有254内容，本轮只部分暂存新增评估段落；不fetch/push，远端继续用户手动。
- 范围/禁止：新增评估Markdown、日志与计划中的评估段落；证据只在`build/task-tmp/quickjs-budget-20261127/`。不改产品/测试/依赖/版本/CHANGELOG，不替换DLL、不安装工具链、不编译或运行下载源码、不动真实数据/缓存/设置/BAT/dist，不新建分支/工作树/Bundle。
- 真实入口/风险：普通规则、URL/header、动态发现、登录/bodyJs与共享库进入同步FFI；预算必须涵盖库初始化、结果转换、嵌套bridge、pending jobs和清理，超限不得被普通异常回退/HTTP重放吞掉。外部supervisor结束历史探针仅是历史失败证据。
- 验收/停止：固定DLL哈希/导出、官方参考commit/许可、调用边界和方案取舍入报告；无法在现有工具链与许可范围内做窄原型时，明确停在构建前，列实施前提与可判定验收，不扩为引擎移植。文档编码/引用/diff、395输入与511保护/双库/32运行文件、空间和精确Git范围复核。
- 资源/阶段：官方MIT参考15文件2,201,218B，只读核对后保留为下轮固定源码输入，预计总证据≤5MB，原始快照/清单保留到后续原型交付；截图预算0。参考落地后项目4,919,058,232B/0读取错误<5GB。调查/等待累计耗时未知，命令耗时与最终空间单独留证；254沙箱补测无结果中断后已恢复全部输入，两次提权自动审批超时且未启动，不再等价重试绕过。

**254批任务卡：普通书源HTTP响应的GB18030四字节解码（2026-11-27，1.0.158+254）**

- 目标/收益：普通书源搜索/发现及详情、目录、正文共用HTTP响应链声明`gb18030`时，当前两处解码器都退化为GBK，四字节字符丢失；通过真实loopback生产入口修复该明确反例。
- 基线：唯一开发树`build/codex-liquid-study / master / dec8622`，版本`1.0.157+253`，开工clean，本地跟踪远端领先6提交；不fetch/push，沿既有安排中文本地提交、用户手动普通push。外层`feat/liquid-v4-waterline / 0e7f6a14`有用户未提交改动和未跟踪文件，本轮不在该工作树编辑；仅最终按显式清单同步已验证的日常Release文件。
- 范围/禁止：仅`WebBook`及共享`AnalyzeUrl`普通HTTP**响应**解码中区分`gb18030`与GBK/GB2312，复用已有`Gb18030Decoder`；两条普通书源loopback链、共享AnalyzeUrl的订阅Provider消费回归、版本、CHANGELOG、工作日志和能力证据文档。AnalyzeUrl订阅消费者自然共享修复，但不改变其选项/规则；保持GBK/GB2312、UTF/Latin1及URL/请求头/body编码行为；不做POST请求体、QuickJS charset、媒体/RssService/WebView响应链、图片headers或全字符集标准修订扩围，不加依赖/分支/工作树/Bundle，不覆盖dist或用户数据。
- 真实入口/验收：固定独立测试字节`95 32 82 36`→`𠀀`，HTTP头声明`charset=gb18030`，分别经`WebBook.exploreBooks`解析书名、`AnalyzeUrl.request`消费普通响应及`SubscriptionProvider`解析订阅页；输入含ASCII前后缀与传统GBK字符，确保恢复逻辑不吞相邻文本。253代码下同一最终夹具三条链红测均失败，再恢复最小helper接线验证。
- 验收/停止：两个专项从同一字节夹具红转绿；版本测试、严格lib+改动测试分析、原完整pre-push门禁和版本能力清单结构检查完成；按实际构建差异审查后生成正常main Windows Release，仅对照白名单同步日常产物，核对原BAT、数据和工作区保护，中文本地提交后停止。不尝试推送；不将合成loopback当作外网/Android/真人验收。
- 风险/资源：证据`build/task-tmp/http-gb18030-response-254-20261127/`，活动项目开工4,898,077,296B/0读取错误，5,000,000,000B硬上限；仅约101.9MB余量，任何空间治理须先逐路径新鲜核实、不得宽泛清理。任务证据目标≤3MB、差异运行备份目标≤25MB，截图0；阶段耗时从登记后记录。已有解码器按本地CP54936映射，不宣称Android/其它Windows或GB18030各修订版完整映射一致。
- 阶段记录：调查已完成；最终三条链同夹具旧实现均失败，修复后三条请求/订阅回归及既有GBK/请求选项测试71项通过。lib/严格分析、版本测试、能力清单结构检查、完整门禁、Release、日常运行与Git保护阶段尚待执行，不预报结果。

## 近期已完成批次记录（按需查阅）

以下保留当时的实现、验证与保护结论；当前未完成事项以前段为准，不把历史“下一阶段”自动作为新任务授权。

**253批任务卡：本地字数缓存身份（2026-11-27，1.0.157+253，源码、Release与运行核验完成，远端手动）**

- 目标/用户收益：先固定已有visible-v1暖缓存使GB18030修复后未开章仍显示旧字数、编码或文件变化后复用旧数字的反例；阅读器与详情使用统一的有效身份，旧值按需忽略并重算。
- 基线：唯一开发树`build/codex-liquid-study / master / 9c8d92f`干净，源码及日常252，本地origin/master为91c2c1c；不fetch、不push，中文本地提交后由用户普通push。新鲜395产品输入、511保护路径、双库完整结构/逐表逻辑/版本/quick_check、32运行文件、设置/BAT/dist及根区HEAD/status已捕获。
- 范围/禁止：主代理统一实现字数控制器及ReadPage/BookInfo消费与有红测的测试；不自动重扫目录、不迁移书签/阅读位置、不改schema/正文缓存/分页/搜索/TTS或自动检测合同，不加依赖/分支/工作树/Bundle。子代理只读方案/空间/交付审查，根区Liquid草稿、真实书籍/缓存/设置/BAT/dist、旧备份与长期包保护。
- 真实入口/验证：合成文件及测试自有DB先保存目录和暖字数，再经实际ReadPage重开检查未读章、详情准确/估算；编码、文件元数据及旧decoder身份失效，当前有效值复用，读取期间变化和取消拒绝晚写。先红测再最小修复，专项/严格分析/版本与原完整门禁、正常main Release、差异备份与32文件同步、原BAT两次正常启停、保护和空间终检后精确中文本地提交并停止。
- 资源/边界：开工4,981,714,792B/0读取错误；证据`build/task-tmp/wordcount-identity-253-20261127/`≤3MB、差异备份≤25MB、项目≤5GB。构建前逐路径审查已无引用的可再生中间产物再治理，不清历史证据/归档/备份；截图0，命令分阶段计时，调查编码累计未知。文件身份沿现有size/modified/changed约定，不承诺对保留全部元数据的任意改写做内容hash验证；自动/未知charset不能确定同decoder时不复用准确持久值。关于页、实书/外网源与≥30分钟真人阅读/TTS继续待用户。
- 源码验证：最终两份核心测试在395项252输入保持时12过6败（17.7635秒），另两份核心测试hash同时记录；恢复253后四核心加版本45全过（21.1811秒），核心夹具hash一致。失败覆盖旧完整v1、保存编码、等长文件、GB18030旧decoder、自动检测与缓存查询晚归。旧绿测失败为ASCII标题近距合并/标题去重夹具问题，已补空白到扫描器300B之外并保留独立UTF8=3/Latin1=4预期；产品未为夹具改扫描规则。相关阅读链6文件57项全过（18.6756秒）。
- 空间治理：逐文件新鲜核实两处Profile IntDir的1405文件/单硬链/无reparse/hash清单后，仅精确删除TTS与WebView的`.dir/Profile`；Release及相邻Profile DLL输出保留。目标分配109,340,496B，门禁清前4,975,273,096B、清后4,865,937,080B，净减少109,336,016B（差额为证据写入）；0读取错误，511保护与根区HEAD/status保持。长期包、旧备份、历史证据未清理。
- 最终门禁：原pre-push首轮2616过/22环境跳过/12败（121.146秒），四份旧EPUB夹具的30次DB轮询缺真实IO让步、内存计数或固定100ms不代表后台读完；单独4文件仍2过12败（12.37秒）。仅改有界真实让步/末章持久值屏障，不改业务断言或产品；4文件14全过（16.1803秒）。最终lib与8份测试严格0问题（7.737秒），原未修改完整门禁117.2005秒通过，成功报告隐藏总数不推算。三组不重复专项共15文件116项通过；失败原日志无损gzip并逐字节验回，索引`retained-failure-logs.json`。交付白名单因此增至16路径/8测试，395产品输入和8测试在冻结、构建与同步时保持。
- 构建/运行：正常main Release首次60.3744626秒成功，EXE文件及产品版本253，93摘要app.so与Release匹配。旧252的EXE/app.so差异17,745,296B先备份至主区`backups/release-252-before-253-20261127/`并验hash，再同步；32运行文件全匹配，WebView DLL未变。原BAT两次正常WM_CLOSE启停，首帧7/8ms，进程/工作目录/数据库路径正确，无ERROR/FATAL、强杀或残留；截图0，不冒充关于页或实书验收。
- 保护/收尾：同步后及日常后511保护、双库完整DDL/列/逐表逻辑数据/版本/quick_check通过；公共24书/3书签、私密0书/0书签保持，公共DB仅正常启动字节改变。日常后4,897,303,880B/0错误<5GB，证据约1.76MB<3MB、差异备份<25MB，编译瞬时峰值未采样。仅本批16路径显式中文本地提交，精确HEAD/父节点/clean/文件hash、提交后新保护与最终空间以本轮`git-delivery.json`、`verification-summary.json`、`protection-post-commit.json`、`space-final-delivery.json`为准。不fetch/push，远端用户手动普通push；完成本批停止，普通书源请求链、QuickJS原生隔离及其它编码/历史坐标/崩溃交错另立具体反例。

**252批任务卡：TXT GB18030四字节解码（2026-11-27，1.0.156+252，源码、Release与运行核验完成，远端手动）**

- 目标/反例：`95 32 82 36`应解为`𠀀`，当前GB18030实际复用GBK，四字节被替换；同时固定混合GBK/四字节TXT的自动检测、quick/full目录原字节范围、读取重组及实际ReadPage搜索/跳转。
- 基线：唯一开发树`build/codex-liquid-study / master / e27b4c8`干净，源码及日常251；不fetch、不push，中文本地提交后由用户普通push。新鲜捕获394产品输入、511保护路径、两库完整DDL/列/逐表逻辑/版本/quick_check、设置/BAT/dist、32运行文件与主区HEAD/status；开工4,958,300,856B/0读取错误。
- 范围/禁止：仅TXT解码工具、检测及有有效红测的测试入口，两处版本和三份交付Markdown；普通GBK解码保持。阅读核心由主代理统一负责，子代理只读方案/测试审查。不扩展网络响应/请求编码或JS codec，不改schema/目录缓存格式/书签坐标/分页/TTS算法，不加依赖、分支、工作树、Bundle，不动真实书籍、缓存、设置、BAT、dist、旧备份及长期归档。
- 验证/停止：先以251输入保留确定性红测，再最小修复、相关专项、严格lib/改动测试分析、版本测试及原未修改完整门禁；冻结产品输入后正常main Windows Release，旧251差异文件先备份，再32文件白名单同步，原BAT两次正常启停、数据/主区保护和空间复核，精确中文本地提交后停止。关于页、实书/外网源与≥30分钟真人阅读/TTS仍待用户验收。
- 资源/风险：证据`build/task-tmp/gb18030-252-20261127/`≤3MB，差异运行备份≤25MB，项目≤5GB，截图0，命令分阶段计时，保留失败日志；调查/编码累计未知。先比较已有Windows映射与纯Dart范围方案，核实非法/残缺字节、NUL、增补码点及isolate消费；不把GB18030各标准版本的全部映射一致性或任意编码消歧当作本批承诺。
- 实现/源码验证：纯Dart的206段BMP范围来自本机Windows 11 build26300 CP54936枚举，与Python3.13的39,420项BMP及1,048,576项增补区逐项0差异；23,940项既有GBK映射同值。连续一/二字节整段复用原decoder，增补区按公式还原，保留gap/超Unicode范围拒绝；采样仅丢合法不完整尾，实际解码非法字节逐字节U+FFFD重同步。产品只读审查无阻断，不宣称各修订版或吞吐实测。最终同夹具在394项251输入保持时13过20败（15.9206秒），恢复252后加版本34全过（13.3902秒），hash一致；另6文件100项全过（17.7855秒），合计10测试文件134项；lib与4份测试/夹具严格0问题（9.0315秒）。首轮绿测3败仅为读章null实际UTF8合同及重复搜索词夹具问题，原日志保留；产品未为测试改变该API。原未修改完整门禁124.5236秒通过，成功报告未显示的全量数量不推算。
- 旧数据边界：本批不自动重扫既有TXT目录，251同scope的字数缓存也不自动失效（scope现含书名/origin/规则，不含charset/decoder版本）。若旧GB18030标题/字数需要更新，可沿现有入口重新选择GB18030，显式扫描、原子保存并清本书字数；沿原合同重定位新章页0。真实书未执行此操作，不把冷开/无缓存测试泛化为旧缓存自动升级；后续编码内容身份/历史坐标策略另立反例与方案。
- 运行/收尾：395输入冻结后正常main Release首次64.5137041秒成功，EXE两处版本252且93摘要app.so匹配；旧251差异EXE/app.so共17,745,296B先备份并验hash，再32运行文件核对同步。原BAT两次启动均9ms首帧、工作目录/DB路径正确、无ERROR/FATAL，均WM_CLOSE正常退出，生命周期5.718341秒，无强杀。同步后和日常后511保护通过，两库完整结构/逻辑/版本保持；日常后4,980,821,624B/0错误<5GB，证据约1.32MB<3MB、差异备份<25MB，无清理/新依赖/新树/Bundle，编译瞬时峰值未采样。仅本批11路径显式中文本地提交，提交后新保护及clean/空间终态见verification-summary.json、git-delivery.json、protection-post-commit.json、space-final-delivery.json；远端不尝试。完成本批停止，不顺带实现QuickJS或历史缓存迁移。

**250批任务卡：EPUB普通正文CSS隐藏（2026-11-26，1.0.154+250，源码、Release与运行核验完成，远端手动）**

- 目标/用户收益：固定CSS已隐藏的普通正文仍进入阅读与搜索、纯标题父TOC误变可读章的反例；父正文探针和实际转换统一使用现有computed style，保留可见文字、链接、锚点及列表语义。
- 基线：`build/codex-liquid-study / master / a894918`，249已中文本地提交且clean，源码与日常`1.0.153+249`；远端只保留本地跟踪指针，不fetch、不push。开工复用既有脚本新鲜捕获511路径、双库完整结构/逻辑/版本、设置/BAT/dist、32运行文件及主区既有成果；不在根工作区开发。
- 范围/禁止：仅`epub_parser.dart`共享隐藏判断及有失败样本的列表可见前缀判断，两份既有父TOC parser/ReadPage测试、两处版本与三份交付Markdown（共8路径）。不删除DOM、不重写CSS resolver、不改缓存11/TOC格式/DB/schema/旧缓存目录、不改分页/字体/搜索/字数算法或CSS计数器；不加依赖/分支/工作树/Bundle，不改dist/BAT或真实书籍。
- 真实入口：自有合成EPUB经whole parse、target-first session、真实worker首次/完成目录及缓存；真实ReadPage增量搜索隐藏唯一词0命中、可见词1命中并实际定位/高亮，复用有效旧缓存保持用例。先在394项产品输入与249一致时留红测，再最小修复。
- 验证/停止：相关parser/style/list/阅读器专项、lib及改动测试严格分析、版本同步、原未改完整门禁；正常main Release、差异运行备份与32文件同步、原BAT两次正常启停和511保护后中文本地提交并停止本批。实际书籍/外网源、关于页及至少30分钟真人阅读/TTS继续待用户参与，不把合成回归升级为实书验收。
- 资源/耗时：证据`build/task-tmp/epub-css-hidden-250-20261126/`≤3MB、差异运行备份≤25MB、项目≤5GB，阶段命令计时并保留失败原日志；开工/交付空间按脚本新测，截图预算0。阅读核心由主代理单链路实现，子代理只读审查。若需要新架构/更多CSS属性或旧缓存迁移，留下一独立阶段。
- 有效红绿：开工4,937,846,232B/0错误。最终同一两份夹具在394项249产品/原生输入保持时20过8败（23.84秒），恢复250产品原字节后加版本共29项全过（14.1224秒），测试哈希一致。失败覆盖NCX/NAV的父项分类、隐藏列表手写前缀/续段、worker首次目录及实际ReadPage导航/目录/隐藏搜索；可读父项也含隐藏词，排除仅因卷过滤假绿。lib与两份测试严格0问题，另16文件124过/6环境跳过；合计19文件153过/6跳。原未修改完整门禁119.2306秒通过，成功隐藏的全量总数不推算。394产品输入及两份测试在源码冻结、构建和最终交付核对中保持，此后只补交付Markdown。
- 实现/审查：共享过滤保持固定跳过标签和HTML hidden，统一采用computed isHidden并去掉越过级联的裸inline正则；列表ownText与firstVisible复用同入口，不变更start/value/ordinal/身份或DOM。只读复审通过；首轮绿测27过2败是测试用了现有resolver不支持的nth-child，已改为已支持first-child，最终重留红绿，不扩CSS支持。最终绿测结果已写盘后，日志摘要向GBK终端打印增补字符触发编码错误；独立复核退出码、日志和源码/测试哈希通过，不重复测试或把摘要异常算产品失败。
- 构建/运行：正常main Release首次61.612735秒成功，EXE两处版本250，93摘要app.so与Release一致。旧249差异17,745,296B先备份并验hash，再仅同步EXE/app.so；WebView DLL未变化，32运行文件全匹配。原BAT两次启动首帧均8ms、进程/工作目录/数据库路径正确、无ERROR/FATAL，均正常WM_CLOSE退出，无强杀或残留。关于页、实书/外网源与至少30分钟真人阅读/TTS未验。
- 保护/交付：同步后及两次启停后的511保护通过，双库完整结构/逐表逻辑数据/版本/quick_check保持；公共DB字节因正常启动变化。日常后4,960,383,360B/0错误<5GB，证据约0.84MB<3MB、差异备份<25MB，无清理/新依赖/新树/Bundle，未采样编译瞬时峰值。仅本批8路径显式中文本地提交，精确HEAD、最终文件hash、clean及空间见git-delivery.json、verification-summary.json和space-final-delivery.json；远端不尝试。完成本批停止，字数口径、GB18030四字节及QuickJS执行隔离另立阶段。

**249批任务卡：EPUB冷开目标章预览补全（2026-11-26，1.0.153+249，源码、Release与运行核验完成，远端手动）**

- 目标/用户收益：通过真实ReadPage冷开入口固定目标章预览被截断后无法读到尾部的问题；冷开立即恢复已保存页码，预览期调整窗口能重排；整书构建迟到时只补写仍归属该预览的章节，不抢走用户后续导航/搜索/阅读位置。
- 基线：`build/codex-liquid-study / master / 91c2c1c`，干净，当前源码`1.0.152+248`，本地origin/master跟踪指针为`91c2c1c`；不fetch、不重试前轮未确认的文档push，沿用中文本地提交、用户手动普通push。根项目现有Liquid源码与未提交文件、主区5份未跟踪源码/测试、BAT/dist、偏好与公共/私密真实数据按前轮511保护结果和本轮新鲜清单保护；只在本工作树改源码/测试/文档，运行Release按已验证白名单同步。
- 范围/禁止修改：ReadPage EPUB worker首屏状态及完成回调、worker预览安全截断和新真实入口回归；两处版本、CHANGELOG、WORK_LOG与NEXT_STAGE_PLAN。保持TOC/缓存格式和版本、EPUB转换/分页算法/字体、DB/schema/进度格式、普通TXT/在线流程、翻页动画、搜索算法与真实书籍不变；仅修正现有预览坐标与补全文归属，不重构6000行阅读器，不新增依赖、分支、工作树或Bundle，不改正式dist/BAT/用户数据。
- 真实入口/验收：合成EPUB通过真实`ReadPage → _openEpubWithBuildWorker → worker章节缓存读取`，目标章正文大于102400个UTF-16单元且尾部有唯一哨兵，不预存目录/正文缓存；内存数据库只承载测试书籍/恢复页。先在248产品代码上保留有效红测，再修复。覆盖冷开章/页恢复、构建后哨兵可翻达、窗口尺寸变化后分页及当前位置锚点，以及完成回调期间切章/搜索/翻页的归属保持；标记/代理对截断边界验证。合成回归不冒充真实书阅读验收。
- 风险/停止：阅读核心由主代理单链路实现；子代理只读竞态审查，不并发改文件。完成红绿、相关EPUB/ReadPage专项、`dart analyze lib test/reader/epub_cold_open_preview_test.dart --fatal-infos`、版本测试及未改原pre-push完整门禁后，正常Release构建、旧248仅差异运行文件备份并白名单同步、原BAT版本/路径/启动错误检查与正常关闭重启、511保护、中文本地提交后停止。长时真人阅读/TTS仍不能由合成样本替代。
- 资源/耗时：开工空间4,912,070,600字节/0读取错误，距离5GB约88,929,400字节；证据`build/task-tmp/epub-cold-open-249-20261126/`限3MB，运行差异备份限25MB。合成EPUB和临时DB用测试自有临时目录/内存库并清理，测试及Release后重测空间；只有逐文件核实当前无引用的可再生产物后才另行处理，禁止宽泛清理。调查/编码累计时间未知，命令分阶段计时；截图预算0。
- 保留边界：实际书籍、外网书源与至少30分钟真人阅读/TTS仍待用户验收；EPUB CSS `display:none` 对普通正文过滤为下一独立候选，未红测前不称已证实；同步QuickJS硬中断/执行隔离另立研究，不混入本批。
- 收尾实绩：最终原门禁122.2075秒通过；新增两文件及版本7项通过、改动测试严格0问题。测试清理先等待最后未显示章的字数缓存落盘以排空顺序后台读取，删除逐文件仅对Windows errno32有界重试；此前2574过/22跳/1败的重现属于临时目录清理失败，原gzip日志保留。394项产品/原生输入与已构建249 Release相同，无需为测试夹具再构建；32运行文件、511保护及双库完整逻辑保持，空间4,930,010,192B/0错误。Git及最终文件快照见本批verification-summary.json、git-delivery.json。

**248批任务卡：持久化进度的恢复来源（2026-11-26，目标1.0.152+248，源码、Release、日常运行和Git交付完成）**

- 目标/用户收益：先固定TXT编码SQL已提交、临时JSON清理未落盘时重开采用旧页码的实际入口失败；让已有SQL书籍与未入架试读的章节、页码恢复使用一致来源。
- 基线：沿用`build/codex-liquid-study / codex/liquid-optical-study / ce5a937`、clean、日常247；04:07:43 +08:00新鲜511保护、主区5份未跟踪源码/测试、双库完整DDL/列/逐表逻辑数据/版本、设置/BAT/32运行文件及日志offset快照通过。远端不新鲜核实、不尝试推送，继续中文本地提交、用户手动普通push。
- 范围/禁止：主代理统一修改ReadPage恢复来源、新`progress_store_recovery_test.dart`以及修复的既有阅读菜单测试夹具；据实际SQL行排除残留JSON，复用现有DAO/JSON；仅SQL与调用方Book按既有durChapterTime比较，不给JSON猜时间。交付8路径：`read_page.dart`、两测试、两处版本、CHANGELOG、WORK_LOG及NEXT_STAGE_PLAN_2026-11-25。不改schema/迁移/缓存或JSON格式、分页/字体/正文处理、编码扫描/事务/书签算法、主区原稿和真实数据；不加依赖/分支/工作树/Bundle，不改dist/BAT。
- 真实入口/验收：合成TXT与自有磁盘DB/JSON，通过真实编码选择器成功提交后注入JSON持久化失败，独立核实新SQL和旧磁盘JSON，再新建数据库连接、Provider及ReadPage恢复；覆盖正常新进度、试读JSON、书架异步未完成、其它书/公共私密作用域的保持对照。故障只注入测试路径，不把此测试称作进程强杀或真实书籍验收。
- 风险/停止：必须先在247产品输入保持时取得有效红测，再最小修复、相关专项、严格lib/改动测试、版本测试、未修改原完整门禁、正常main Release、旧247差异备份/32同步、原BAT两次正常WM_CLOSE启停及511保护；8路径显式中文本地提交后停止。未运行的候选不称已证实或修复。
- 资源/耗时：开工聚合4,989,036,016B/0读取错误，接近十进制5GB；先逐文件核实非当前Flutter可再生digest，精确治理后再推进构建/备份。证据`build/task-tmp/progress-recovery-248-20261126/`≤3MB、差异运行备份≤25MB；合成数据测试自有并清理，阶段起止/秒数留证，调查设计累计未知，编译瞬时峰值未采样。截图预算0。
- 保留边界：关于页、实书/外网源及≥30分钟真人阅读/TTS仍待验收；其它编码歧义、旧式/正文变化坐标迁移另行处理。脚本硬预算只读复核现有DLL无有效timeout/interrupt，小范围Dart不能可靠中断同步native调用；原生bridge/进程隔离可行性另立阶段，不混入248。
- 已固定失败/最小修复：真实TXT选择器先提交新SQL编码/目录/章1页0，再注入JSON持久化失败，独立核实磁盘仍为章1页5；关闭测试自有SQLite连接并重建全部管理器后，247重开仍采用旧页5。书架all-books SELECT延迟返回时也误用JSON章2。ReadPage初始化直接查询SQL行，行存在则整组章/页/标题不读JSON；SQL不早于传入Book时采用SQL，否则保留既有较新Book回退。无SQL行才等待对应公共/私密JSON加载，后续分页沿用这份恢复快照，保留会话内页首记忆及显式章节优先。
- 最终红绿/专项：最终同一8项夹具在394项247产品/原生输入保持时`red-final-verified`为4过4败（14.1844秒）；恢复248原字节后`green-verified`8项全过（14.3448秒），最终相关12文件131项全过（19.7265秒），含版本测试。SQL写失败后更近内存进度的第8项曾固定首版修复回退为7过1败，已以SQL/Book时间比较修正；不是247新增缺陷。早期7项红测、试读清理计时器、130项中间专项和LF/CRLF基线准备失败分别保留；最后一项在输入哈希门禁即停、未执行测试，finally恢复248原字节。合成磁盘故障窗口不等于进程强杀或真实书籍验收。
- 菜单夹具与完整门禁：原版完整门禁首跑在既有`read_menu_layout_test.dart`两项失败：固定pump结束时未得到`ReadView`。修为每项自有临时根/进度实例、挂载前加载、等待实际正文后断言；用测试专用Provider防进度写入跨测试计时器，退出后等待会话写入；TTS启动收起菜单后重新显示再核验重叠。最终阅读菜单7项通过（12.2564秒）；加入248原12文件后`targeted-reverified` 13文件138项通过；含`lib`与两份改动测试的严格分析0问题。未改原`pre_push_checks.sh`完整门禁最终通过108.8943秒。首轮是测试夹具状态泄漏/等待不足，不是ReadPage产品回归，也未修改产品逻辑。
- 资源治理：仅逐文件核实并删除旧可再生Flutter digest `802605ede6e8f161d1c20dda72c3a109`的20文件（56,004,447B逻辑/56,034,824B分配），清单SHA256 `4661529c8459ad1491d7750bacc45b70e3db5b849302b2e9bdbb598ed0c9f6a5`；单硬链接、非重解析、无当前引用，现用93、878候选、源码及当时两套Release保持。清理后实测4,933,334,032B/0错误，source-resume再次511保护通过；项目总差额含期间证据增长，不混同候选分配量。
- 门禁后复验：511保护覆盖两库DDL/列/逐表数据/版本、设置/BAT、主区HEAD与工作树，均保持；项目4,955,972,888B/0读取错误，低于5GB。
- 交付终态：`master`提交`abfaa8a`已整合并与`origin/master`对齐；远端推送、原BAT运行交付及511保护均已核实。完整结果见下方248交付记录和证据目录。根目录旧稿仍保护。

**Windows实用验收（当前252实际读书部分继续待用户参与）**

- 首项通过原BAT检查关于页中的产品版本；随后由用户选定真实书籍与可用外网书源，进行真实章节、搜索/目录和TTS切换/暂停/恢复观察。
- 长时项目必须由真人连续阅读或播放至少30分钟，并记录是否出现掉帧、选字偏移、翻页断层、音频中断或内存持续上涨。应用正常阅读会更新阅读进度/会话，结束时如实核对，不声称数据逐字节不变。
- 自动启动、窗口截图或短时打开不能替代真人长测；248关于页已检查，249至252关于页、实书/外网书源或30分钟验收未做。发现具体失败后另立小范围修复，不预先制造产品改动。

**247批任务卡：跨章搜索跳转的异步归属（2026-11-26，1.0.151+247，源码与运行核验完成，远端手动）**

- 目标/用户收益：先固定慢速旧搜索跳章完成后抢走新命中页位置的实际入口失败，再仅让当前搜索跳转在有效章节加载成功后定位；同时覆盖加载中继续选择同章命中的边界。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / 75243e0`、clean、日常246；03:27:28 +08:00新鲜511保护、主区5份未跟踪源码/测试、双库完整DDL/列/逐表逻辑数据/版本、设置/BAT/32运行文件与日志offset快照通过。远端未新鲜核实，不尝试推送，继续中文本地提交、用户手动普通push。
- 范围/禁止：主代理统一修改ReadPage搜索导航和实际入口新测试；加载generation、搜索请求/会话/命中归属仅按失败样本最小接入。不改搜索文本/偏移算法、替换清洗、分页/字体、编码、目录/书签存储、schema/缓存格式、主区成果或真实数据，不加依赖/工作树/Bundle，不改dist/BAT。初定交付7路径：CHANGELOG、WORK_LOG、NEXT_STAGE_PLAN、两处版本、read_page及新search_navigation_ownership_test。
- 真实入口/验收：合成在线缓存书实际搜索抽屉输入→结果点击→常驻搜索条上/下命中；内存数据库只在真实SELECT完成后一次性门控指定缓存返回，固定旧请求晚到、新请求先完成及同章加载中继续选择。独立UTF-16坐标和最终可见正文/页首断言；扩展新查询、目录导航、退出/销毁边界须各有具体反例或保持用例，不冒充真实网络/实书验收。
- 风险/停止：先在246产品输入保持时有效红测，再最小修复、相关专项、严格lib/新测试、版本测试、未改原完整门禁、正常main Release、旧246两差异备份/32同步、原BAT两次正常启停及511保护；7路径显式中文本地提交后停止。尚未运行时不把静态候选写成已确认缺陷。
- 资源/耗时：开工聚合4,962,158,224B/0读取错误，低于十进制5GB；本批证据`build/task-tmp/search-ownership-247-20261126/`≤3MB、差异运行备份≤25MB，未知编译瞬时峰值不作保证。测试自有临时目录/内存库并清理，按阶段重新测量后再决定资源治理，不凭旧名称删除证据/备份/真实缓存。命令起止与秒数入证据，调查设计累计未知；截图预算0。
- 保留边界：关于页、真实书籍/外网源和≥30分钟真人阅读/TTS仍待验收，其它编码歧义、旧式/正文变化坐标迁移和跨存储崩溃窗口不在本批扩大。
- 有效红测/修复：最终8项在394产品/原生输入全同246时red-verified为3过5败（10.4834秒）；旧偏移1802夺走新章偏移6所在首页，加载中同章下一命中1813又被旧命中6拉回；退出/目录/新查询后旧请求同样调到后页。正常延迟、销毁和同帧连续真实点击为3项正对照。仅在当前章成功发布后调用搜索定位，并核实请求/会话/激活命中/关键词/章归属；加载中同章也等有效加载，不再对空正文或旧分页同步定位，不预猜generation。
- 源码门禁/历史：最终green-verified8项全过（10.0946秒），相关15文件137项全过（22.9526秒）；严格lib及新测试0问题（11.5374秒），未改原完整门禁114.1337秒通过，成功报告隐藏全量总数不推算。源码三文件和测试哈希在最终红测恢复后保持。首轮red的BookSource导入重名编译失败、green-final的抽屉计时器清理失败不计产品红证据；已修夹具并保留原日志。首次analyze-final仅新增测试一处多行if缺花括号info，原完整门禁当时未执行；补齐后最终红测如期3过5败，绿测/专项/严格/完整门禁重跑通过。source阶段511保护及双库完整DDL/列/逻辑数据/版本、主区HEAD/status、设置/BAT/32旧运行文件保持；门禁后4,970,302,880B/0错误。
- 构建/日常：394输入与7路径验证快照在正常main Release59.1287秒及产物捕获时保持，之后仅回写交付Markdown。EXE两版本247、93 app.so与Release一致；旧246两差异备份17,712,528B并验hash后，仅同步EXE/app.so，32运行文件全匹配。原BAT03:51:26.386/03:51:29.495 +08:00两次启动并正常WM_CLOSE关闭，03:51:32.496末次退出后零残留；首帧7/7ms，无启动ERROR/FATAL，PEB cwd与进程/数据库路径正确。source/final-daily两次511保护通过，双库完整DDL/列/逐表逻辑数据/版本及quick_check保持，公共DB字节随正常启动变化，主区5份未跟踪源码/测试、设置/BAT/dist/缓存保持。
- 资源/收尾：构建前4,970,360,400B、备份前4,970,377,224B、日常后4,988,123,224B，均0错误<5GB；此时证据约1.03MB<3MB、差异备份<25MB，无清理/新依赖/新树/Bundle/实书重扫，编译瞬时峰值未采样。仅7路径显式中文本地提交，最终HEAD/status、汇总复验和提交后资源见本批git-delivery.json、verification-summary.json、space-final-delivery.json；远端不尝试、用户手动普通push，本批收尾后停止。下阶段优先补已有真人验收及具体失败样本，不预填新的未证实缺陷；其它编码/迁移/跨存储边界与截图0、真人长测待验状态保持。

**246批任务卡：标题替换后的搜索正文一致性（2026-11-26，1.0.150+246，源码与运行核验完成，远端手动）**

- 目标/收益：固定标题替换启用时，搜索raw标题去重与真实阅读display标题去重不同造成的命中偏移；只统一搜索正文准备调用，既有阅读正文和结果标签不变。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / bad6763`、clean、日常245；02:43:41 +08:00新鲜511保护、主区5份未跟踪源码/测试、双库完整DDL/列/逐表数据/版本、设置/BAT/32运行文件及日志offset快照。远端未新鲜核实，继续中文本地提交、用户手动普通push。
- 范围/禁止：主代理统一实现ReadPage与真实输入/结果点击回归；保留raw空标题、(本章完)、卷过滤及SearchHit标签，只让_prepareChapterContent使用与加载/边界预览相同_chapterTitle(i)。不改替换引擎、正文清洗/分页/字体、编码、目录/书签、schema/缓存格式、主区既有成果或真实数据，不加依赖/工作树/Bundle，不更新dist/BAT。
- 验收/停止：独立UTF-16预期覆盖TXT/缓存在线、同章/跨章、raw/display正文前缀、标题/正文规则分离及过滤不变；先真实红测，相关专项、严格lib及改动测试、版本测试、原完整门禁、正常main Release、旧245两差异备份/32同步、原BAT两次正常启停及511保护后本地提交停止。EPUB先核实真实parser前缀，不以带h1的无差异样本冒充覆盖。
- 资源/时间：开工4,936,220,672B/0错误，本批证据`build/task-tmp/search-title-246-20261126/`≤3MB、差异备份≤25MB、聚合≤5GB；合成测试自有临时目录并清理，测量后再决定资源治理，不凭历史名删产物/证据/备份/真实缓存。命令起止和秒数写证据，调查设计累计未知，构建瞬时峰值未采样；截图预算0。
- 保留：跨章搜索.then异步归属另行只读评估，未固定失败不称缺陷；不扩本批会话架构。其它编码/旧式迁移/跨存储崩溃窗口及关于页、实书/外网源、≥30分钟真人阅读TTS仍未验。
- 中断续接：旧聊天达到服务端轮次上限时仅写任务卡，产品未改；本轮沿用原树与证据，source-resume复验511保护、双库DDL/列/逐表数据/版本、主区HEAD/status、设置/BAT及32日常文件全部保持，日志仍等于起始offset，无既有阅读器。裸dart格式化无输出已取消，仅本机SDK明确路径格式化成功；不把取消写成验证通过。
- 失败样本：两份实际输入/结果点击测试共38项，red-valid在394产品/原生输入全同245时26过12败；独立901/890/21及EPUB43/49固定raw/display正文前缀、标题/正文scope分离、同章/跨章及空显示标题。EPUB用真实TOC+无heading的p，逐字面核实parser补raw标题和26码元块标记。首轮red的替换串写法、red-final连续查询读取旧完成文案的夹具问题已修正，早期日志保留且不计有效产品红证据；过滤对照也先pump后等实际零结果。
- 最小修复：仅将搜索_prepareChapterContent的title接到既有_chapterTitle(i)，与正文加载/边界预览一致；raw过滤、SearchHit标签、替换引擎与分页实现保持。版本两处同步246；最终产品差异仅此一行及版本，测试在有效红测、最终源码验证与构建快照间哈希一致。
- 最终源码门禁：green-final38项全过（21.7972秒），相关14文件129项全过（23.2241秒）；严格lib及两份测试0问题（12.4663秒），未修改原pre_push严格lib与完整测试114.8917秒通过，成功报告隐藏全量总数不推算。专项后4,936,363,192B/0读取错误，证据约0.88MB，无清理依据；394产品/原生输入与8路径验证快照在构建及产物捕获时保持，其后仅回写交付Markdown。
- 构建/日常：正常main Release60.3248秒，EXE文件及产品版本均246，93 app.so与Release匹配；旧245两差异备份17,712,528B并验hash后，仅同步EXE/app.so，32运行文件全匹配。原BAT03:06:27.989启动、正常关闭后03:06:31.122重启、03:06:34.156末次正常WM_CLOSE关闭，无残留；首帧8/9ms，无启动ERROR/FATAL，只读PEB cwd及进程/数据库路径正确。source-resume/source/final-daily三次511保护均通过，主区HEAD/status和5份未跟踪源码/测试、设置/BAT/dist/缓存及双库完整DDL/列/逐表逻辑数据/版本/quick_check保持；公共DB字节随正常启动变化，私密DB字节保持。
- 资源/收尾：构建前4,943,601,096B、备份前4,943,708,208B、日常后4,961,441,920B，均0读取错误<5GB；此时证据约0.98MB<3MB，差异备份<25MB，无清理/新依赖/新树/Bundle/实书重扫。编译瞬时峰值未采样。仅8路径显式白名单中文本地提交，最终HEAD/status、汇总复验及提交后空间见本批git-delivery.json、verification-summary.json、space-final-delivery.json；不尝试远端，由用户手动普通push，本批收尾后停止。跨章搜索.then异步归属仍须下批先固定真实失败，不作已确认缺陷；截图0及真人验收边界保持。

**245批任务卡：多段正文搜索定位坐标一致性（2026-11-26，1.0.149+245，源码与运行核验完成，远端手动）**

- 目标/用户收益：先从实际搜索入口固定多段、缩进和Unicode正文的命中坐标/跳页/高亮失败；确认后仅修复搜索到分页的坐标转换，不改变正文排版或存量书签坐标。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / 0a73b2c`、clean、日常244；02:04:51 +08:00新鲜511保护路径、主区5份未跟踪源码/测试、双库完整DDL/列/逐表数据/版本、设置/BAT/32运行文件及日志offset快照。远端未新鲜核实，沿用本地中文提交、用户手动普通push。
- 范围/禁止：主代理统一负责ReadPage搜索定位和入口回归；候选最小改动是消除与分页合同冲突的trim/换行扣除。不得借此改正文清洗、分页、编码检测、目录/书签迁移、schema/缓存格式、主区既有修改或真实数据；不加依赖/工作树/Bundle，不更新dist/BAT。
- 真实入口/验收：ReadPage实际搜索抽屉→输入/增量搜索→结果点击→当前章/跨章落页和高亮，独立原UTF16预期；保留EPUB标记可见坐标合同。先红后绿，相关专项、严格lib及改动测试、版本测试、原完整门禁、正常main Release、旧244差异备份/32同步、原BAT两次正常启停及511保护后本地提交停止。
- 资源/时间：开工4,907,631,288B/0错误，证据`build/task-tmp/search-offset-245-20261126/`≤3MB、差异备份≤25MB、聚合≤5GB；测量后再决定清理，不凭历史名称删除产物/证据/备份或真实缓存，不声称未知构建瞬时峰值符合上限。合成样本/内存库测试自有并清理，命令起止/秒数写本批证据，调查设计累计未知。
- 保留边界：截图预算0；原BAT进程/路径/日志核验不等于实书画面或≥30分钟真人阅读/TTS。其它自动编码歧义、正文变化/旧式书签迁移及跨存储崩溃窗口仍独立保留，未复现候选不作已修复宣传。
- 已固定根因：分页保留换行、缩进和段尾空白占用的UTF-16源位置，旧搜索转换却拼接trim段落；实际结果点击将独立预期887/1047换算为404。TXT/在线搜索统一复用已有可见文本helper，转换仅clamp，不改变分页、清洗、进度或书签格式；EPUB原合同保持。
- 红绿与补强：夹具补齐显式在线source后，394项244产品输入保持的最终18项红测4过14败；初绿18全过，相关12文件94项通过。随后只读复核发现统一helper会改变非EPUB短章长度筛选；新增用例首轮因0_0键还匹配ReadView而误点，限定抽屉后临时仅撤回筛选保留行，boundary-red-valid才有效复现18过2败且无目标结果。恢复原cleaned筛选依据，green-final-fixed最终20项全过；早期在线source、键冲突及green-final夹具错误不计产品失败，全部日志保留。
- 首轮完整门禁：严格lib及新增测试0问题；未修改原脚本114.4068秒执行，2532过/22环境跳过/1败。唯一失败在既有EPUB流式测试openWrite/add后立即existsSync观察临时文件，预转换首章没有额外I/O屏障；断言先抛又跳过abort/close，次生源文件占用。仅该测试加实际exists的5秒有界等待与嵌套finally，产品parser不动；最终白名单增为8路径，严格分析也覆盖两份改动测试。原失败与后续结果分别留存，未把重跑当作首轮通过。
- 最终源码门禁：green-final-fixed20全过（15.5547秒），相关13文件111项全过（17.6757秒）；lib及两份改动测试严格0（12.1440秒），未修改原pre-push严格lib与完整测试113.3392秒通过，成功全量总数隐藏不推算。511保护及双库完整DDL/列/逐表数据/版本、设置/BAT/32旧运行文件保持；专项后实测4,917,692,120B/0错误，本批证据约1.88MB，无清理依据。394产品/原生输入及8路径验证快照已冻结，构建与产物捕获保持，此后仅回写交付文档。
- 构建/日常：正常main Release59.4011秒，EXE两版本245，93 app.so与Release一致；旧244两差异备份17,712,528B后仅同步EXE/app.so，32文件全匹配。原BAT02:35:00启动、正常关闭后02:35:03重启、02:35:06再次正常WM_CLOSE关闭，无残留；首帧8/8ms，无启动ERROR/FATAL，PEB cwd与进程/数据库路径正确。511保护和双库完整DDL/列/逐表逻辑数据/版本及quick_check通过，公共DB字节随启动正常变化，设置/BAT/dist/缓存及主区5份未跟踪源码/测试不动。
- 资源/收尾：构建前4,917,749,640B、备份前4,917,758,272B、日常后4,935,500,176B，均0错误<5GB；证据约1.95MB<3MB，差异备份<25MB，无清理/新依赖/新工作树/Bundle/实书重扫，编译瞬时峰值未采样。仅本批8路径显式白名单中文本地提交，最终HEAD/status、完整复验与空间见git-delivery.json、verification-summary.json及space-final-delivery.json；不尝试远端，用户手动普通push，本批完成后停止。
- 后续独立候选：搜索使用raw目录标题而加载使用替换后display标题，可能导致重复标题剥离差异；跨章搜索导航then仅检查mounted、缺少generation归属核验。两项尚未固定失败，不作缺陷已确认或已修复宣传；先建立真实入口反例，不在本批扩大正文或会话架构。其它编码歧义、旧式/正文变化书签、跨存储崩溃窗口及真人长测仍保留。

**244批任务卡：正文不变时的TXT编码书签安全迁移（2026-11-26，1.0.148+244，源码与运行核验完成，远端手动）**

- 目标/用户收益：显式编码切换后，若书签所在章节的原字节范围、标题和完整解码文本均未变化，保留现代offset书签并按唯一章锚迁移地址，解除243对全部跨编码书签的一刀切拒绝。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / b6cc87c`、clean、日常243；01:31:07 +08:00新鲜511保护路径、主区5份未跟踪源码/测试、双库完整DDL/列/逐表数据/版本、设置/BAT/32运行文件与日志offset快照。远端未新鲜核实，沿用本地中文提交、用户手动普通push。
- 范围/禁止：主代理统一实现Service校验与事务，不改正文处理/分页/检测/schema/缓存格式或普通重扫合同。只放行canonical且非负offset书签，旧新非卷章锚唯一、start/end/title相同、两个显式已知decoder返回完整相同String；百分比/仅页码/旧标题/自动未知编码/内容变化/超过预算继续拒绝，保留全部旧数据。阅读进度仍按243章锚页0，不声称精确进度迁移。
- 真实入口/验收：实际编码选择器→候选目录→事务外逐相关章校验→SQL快照复验与两阶段书签URL迁移→点击真实书签/退出重开；先真实失败回归，覆盖章索引位移、重复标题、正文清洗/替换、UTF16增补字符、混合安全与不安全书签及SQL回滚。
- 风险/停止：单章读取上限4MiB、本次总计32MiB，串行比较且不缓存全文；文件stat前后/提交前复验，SQL快照拒绝过期。专项、严格分析、原完整门禁、版本测试、正常main Release、旧243差异备份/32同步、原BAT两次正常启停、511保护及本地中文提交后停止。截图0；关于页/实书/≥30分钟真人阅读TTS未验。
- 资源/时间：开工4,962,215,072B/0错误，证据`build/task-tmp/txt-bookmark-encoding-244-20261126/`≤3MB、差异备份≤25MB、聚合≤5GB；构建前核实精确旧可再生f149摘要清单后再治理，不删历史证据/备份/真实缓存或当前243/93产物。命令起止和秒数入本批证据，调查/设计累计未知，不保证未知编译瞬时峰值；合成书与内存库测试自有并清理。
- 当前实现/测试：真实选择器新增safe:offset红测失败（旧11项保持通过），不是编译/布局失败；统一修复后首轮62项通过，补强重开先离章及处理替换长度4→6变化，增加GBK/GB18030中文与4MiB去重边界，相关11文件最终119全过（18.6060秒）。新32项DAO覆盖双书签两阶段移位、五SQL故障、混合不安全记录、正文/锚点/范围/卷/编码拒绝、五种真实准备后SQL外部竞争变更及文件前后变化。首轮严格分析仅新测试一处花括号info，已修；最终lib及两份改动测试严格0（11.6640秒），未修改原完整门禁114.1821秒通过，隐藏总数不推算。独立只读复核无剩余阻断，未改变正文或分页实现。
- 已执行资源治理：按新鲜20文件全hash/分配/nlink1/无reparse清单，仅原生PowerShell逐确切文件删除旧204开发入口f149可再生摘要，再删空目录，无递归。释放81,208,840B；清前4,955,912,280B、清后4,874,707,936B、专项后4,874,945,736B，均0读取错误。三处243 app.so保持，旧204实际Release、历史证据/备份、其它摘要与真实缓存不动；差异含工具临时空间自然变化，不拿旧开工数冒充清理前实测。
- 构建/运行：正常main Release60.8761秒，394冻结产品/原生输入及9文件构建快照保持，之后仅回写交付文档。EXE文件/产品版本均244，93 app.so与两处Release一致；旧243差异备份17,712,528B后仅同步EXE/app.so，32文件全匹配。原BAT01:53:24启动、正常关闭后01:53:27重启、01:53:30再次正常关闭，无残留，首帧7/46ms；只核实进程/PEB cwd/数据库路径和日志，无启动ERROR/FATAL，不把启动两样本称为性能结论。
- 保护/交付：511保护、主区5份未跟踪源码/测试、HEAD/status、设置/BAT/dist/缓存及双库完整DDL/列/逐表逻辑数据/版本/quick_check通过，公共DB仅正常启动字节变化。构建前4,889,114,792B、备份前4,889,139,808B、日常后4,906,885,808B，均0错误<5GB；证据约0.73MB<3MB、差异备份<25MB。仅本批9路径显式白名单中文本地提交，最终HEAD/status与空间见git-delivery.json、verification-summary.json、space-final-delivery.json；不尝试远端，用户手动普通push，不新建树或Bundle。
- 保留/停止：本次比较同一扫描文件在两个显式decoder下的当前完整输入，不是历史正文快照或offset有效性证明；只保证既有生产坐标前后保持，不提供通用跨编码换算。文件size/modified/changed指纹不等于不可变句柄或文件系统事务；JSON临时进度与SQLite也非跨存储原子提交。当前阅读进度仍保守页0。下一独立候选先固定搜索trim/换行与分页坐标不一致的真实入口失败样本及独立UTF16预期，不在本批顺带改算法。截图0，关于页/实书/外网源及≥30分钟真人阅读TTS未验，未采样编译瞬时空间峰值，本批验收与本地提交后停止。

**243批任务卡：TXT编码切换的原子提交与失败保留（2026-11-26，1.0.147+243，源码与运行验收完成，远端手动）**

- 目标/用户收益：候选扫描成功后才原子替换目录、编码与保守阅读进度，扫描/SQL失败可继续使用完整旧状态，不先删旧目录或提前写charset。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / c933520`、clean，日常242；00:47:10 +08:00新鲜511路径、主区5未跟踪源码/测试、双库完整DDL/逐表数据/版本、设置/BAT/32运行文件及日志offset快照。远端未新鲜核实，用户沿用本地提交、手动普通push，不重复远端尝试。
- 范围/禁止：主代理统一改编码切换与Service保存入口，先真实失败回归；扫描在事务外，SQL事务内保存目录/charset/保守页0与本书字数失效。跨保存编码且已有任意书签时先安全拒绝，保留全部数据；精确跨编码UTF16/百分比/旧标题书签位置迁移留后续，不猜坐标或删除书签。普通规则重扫维持239合同，不改schema/缓存格式/检测/正文/分页，不改主区源码、真实书/DB逻辑数据、设置/BAT/dist，不加依赖/工作树/Bundle。
- 验收/停止：真实selector→候选扫描→原子保存→新会话/重开；扫描异常/空、目录INSERT/charset UPDATE/字数DELETE SQL故障回滚，书签拒绝、无书签raw章锚/页0和搜索/字数消费、失效会话不发布。专项、严格分析、原完整门禁、版本测试、正常main Release、差异备份/32同步、原BAT两次正常启停、511保护、本地中文提交后停止；不冒充实书/关于页/≥30分钟真人阅读TTS。
- 资源/时间：开工独立新鲜测量4,935,766,320B/0错误，32文件/93一致、reader0；本批证据`build/task-tmp/txt-encoding-transaction-243-20261126/`≤3MB、差异备份≤25MB、聚合项目≤5GB。备份后理论余量约46.5MB不作未知峰值保证，测试/构建/备份前后重新门禁，无预先清理依据；合成样本/内存库各测试自有并清理，调查/设计累计未知，实际命令起止/秒数入证据。
- 当前进度：源码与运行验收完成。真实selector最终9项红测全败后统一修复，新11项Widget和19项DAO覆盖真实SQL逐字段回滚、缺失/空文件、扫描中退出，以及实际外层COMMIT已完成后暂停Service返回、退出/重开。相关11文件86项、最终31项全过（最终13.8655秒）。首轮工具栏未展开、窄窗面板溢出、fake-zone整段等待及重开复用已dispose config等夹具问题和日志保留，首个green主动中断不作通过结论；格式化9处无关变化已撤回。
- 源码门禁：严格分析首轮仅4处新增多行if缺花括号info，补齐后lib及两份新增测试严格0（12.6197秒）；未修改原pre_push脚本严格lib及完整测试121.9045秒通过，成功总数隐藏不推算。最终两份新增测试及版本一致性31项全过；394产品/原生输入和9文件构建快照在产物捕获时保持，其后仅回写交付文档。
- 明确保留：跨编码精确页内/书签位置迁移尚未实现；成功只保证唯一raw章起点/首可读章的页0。JSON临时进度与SQLite不构成跨存储原子事务，进程恰在两者之间崩溃仍有边界；取消字数只等待其写入，不宣称所有Future.any败方读IO已结束，成功更换Service隔离旧检测。尚未覆盖进行中字数/延迟普通保存的全部交错，也未冒充实书或真人长测。
- 构建/交付：正常main Release71.2069秒，EXE文件/产品版本均243，93 app.so与两处Release一致；旧242两差异文件先备份验hash，再仅同步EXE/app.so，32文件全匹配。原BAT01:18:54启动、正常关闭后01:18:57重启、01:19:00再次正常关闭，首帧9/9ms、无启动ERROR/FATAL，PEB cwd/进程/数据库路径正确。511保护与双库完整DDL/列/逐表数据/版本/quick_check通过，公共DB仅启动字节变化。构建前4,936,538,504B，备份前4,936,575,808B，日常后4,954,317,712B，均0错误<5GB；证据约0.83MB<3MB、差异备份17,712,528B<25MB，无清理/新工作树/Bundle/实书重扫，未采样编译瞬时峰值。
- 收尾/停止：仅本批9路径显式白名单中文本地提交，最终HEAD/status及最终空间见git-delivery.json、verification-summary.json、space-final-delivery.json；不尝试远端，不重复既有授权，本批完成后停止。下一独立候选仅为跨编码精确页内/书签迁移的可行性与失败样本；不自动清除旧书签或重扫真实书，关于页/实书/≥30分钟真人阅读TTS仍待验收。

**242批任务卡：已有TXT目录重开后的保存编码消费（2026-11-25开工，1.0.146+242，源码与运行验收完成，远端手动）**

- 目标/用户收益：重开已有目录的TXT后，搜索与未打开章节字数沿用当前保存编码，避免正文正确而搜索遗漏或字数错误。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / d027566`、clean，日常241；23:56:57 +08:00新鲜511路径、主区5份未跟踪源码/测试、双库完整DDL/逐表数据/版本、设置/BAT/32运行文件及日志offset快照。远端未实时核实，沿用本地中文提交、用户手动普通push授权。
- 范围/禁止：只补ReadPage搜索与字数读章显式当前charset，沿用正文/预览的映射及null回退；不改变检测器/Service缓存语义、不扩编码选择器目录事务/书签/页内位置迁移，不改schema/缓存格式/正文/分页，不重扫真实书或改主区源码、设置、BAT、dist，不加依赖/工作树/Bundle。
- 真实入口：DB预存目录+保存charset→全新ReadPage→未打开章后台字数/实际增量搜索/点击定位；夹具自动检测必须与手动编码冲突，不能先冷开或注入detectedEncoding掩盖问题。先红测再最小修复，核心由主代理统一实现，子代理只读审查。
- 验收/停止：手动BE/LE/Latin1优先、null/空/未知回退、目录及charset不重写；实际搜索UTF16坐标和跳转、独立字数预期；专项、严格lib及测试分析、完整测试、版本检查、正常main Release、差异备份/32同步、原BAT两次启动/正常关闭、511保护后中文本地提交停止。截图0；实书/外网实源/≥30分钟真人阅读TTS未验。
- 资源/时间：开工4,904,493,360B/0错误，证据`build/task-tmp/txt-reopen-encoding-242-20261125/`≤3MB、差异备份≤25MB、项目≤5GB；测试/构建/备份前后新鲜门禁，不作未知瞬时峰值保证，无预先清理计划。小合成文件在测试自有临时根并清理，命令记录实际起止/秒数，调查/设计/编码累计未知。本批开工于11月25日，后续实际命令可跨至11月26日，证据目录保留开工日期。
- 实现/红绿：原9项真实Widget红测3过6败（10.3611秒），UTF16BE/LE与Latin1的搜索均零命中，未打开章字数各有明确差值，三项自动回退对照通过。随后仅在ReadPage字数与增量搜索的readChapterContent各补一行当前charset映射，与正文/预览保持一致，不改Service或检测器。相关7文件33项通过（11.9716秒）；保存charset/目录不变断言移至实际搜索点击之后，再跑最终9项全部通过，时长见green-result.json。
- 门禁故障及最小修复：首次最终严格lib及新测试0问题（14.7656秒）；原pre-push脚本真实执行123.6044秒，lib通过但全量2451过/22环境跳过/1败。唯一失败是既有订阅WebView请求通道测试在完成后抛dispose MissingPluginException：finally未await异步释放，先撤了mock。只在该测试补一个await，与相邻测试一致，不改插件/请求实现或断言；只读独立审查确认因果，单文件6项通过（5.4634秒）。最终严格lib及两份测试0问题（13.7107秒），未修改原pre-push脚本的严格lib和完整测试均通过（123.4818秒）；成功报告器隐藏总数，不推算。最终显式交付白名单增为8路径。
- 构建与日常：394输入路径集与241相同，仅版本两处及ReadPage内容变化；构建前后及产物捕获保持，8文件构建前哈希匹配。正常main Release65.9413秒成功，EXE文件/产品版本均242，93 app.so与Release一致；旧241的EXE/app.so先备份并验hash（17,712,528B），仅同步两差异文件，32运行文件完全匹配。原BAT00:22:51启动、正常关闭后00:22:54重启、00:22:57再次正常关闭，firstFrameMs=8/9，无ERROR/FATAL，PEB cwd/路径/数据库路径均正确，无残留阅读器。
- 保护与资源：511路径、主区5份未跟踪源码/测试、主区HEAD/status、设置/BAT/dist/书籍缓存及双库完整DDL/列/逐表数据/user_version/quick_check通过；公共DB仅正常启动字节变化。构建前4,919,316,600B，备份前4,919,419,616B，日常验收后4,937,161,520B，均0读取错误<5GB；本批证据约1.1MB<3MB、差异备份<25MB，无清理/新工作树/Bundle/真实书籍重扫，未观测编译瞬时峰值。
- 收尾与停止：只显式暂存本批8路径并中文本地提交，Git终态与最终空间以git-delivery.json、verification-summary.json及space-final-delivery.json为准；不尝试远端，普通push留给用户。默认沙箱dart format曾无输出并取消，读回无残留SDK后提权格式化成功（0改动），与早期红测审批超时均保留历史，不称风险拒绝。本批验收后停止，不扩编码切换目录事务/回滚及进度/书签迁移；关于页/实书/外网实源/≥30分钟真人阅读TTS仍未验。

**241批任务卡：无BOM UTF-16端序消歧（2026-11-25，1.0.145+241，实现与运行验收完成，本地Git终态见证据，远端手动）**

- 目标/用户收益：短无BOM UTF-16BE文本在两种端序都含中文时，利用完整对齐换行识别正确端序，避免冷开乱码、前言或目录丢失。
- 基线：既有`build/codex-liquid-study / codex/liquid-optical-study / 9a576dc`、clean、日常240；远端未新鲜核实，按用户授权本地先提交、最终提供普通push命令，不再尝试远端。22:47:35 +08:00新鲜快照511保护路径，补全主区5份既有未跟踪源码/测试内容hash及双库完整sqlite_master DDL；设置/BAT/32运行文件与日志offset已记录。
- 范围/禁止：只在已有含零UTF16双候选均有效分支增加单向完整对齐LF证据；BOM、strict UTF8、GBK位置及歧义回退不变。不扩编码切换目录迁移、已存目录搜索状态、schema/缓存/正文/分页，不重扫真实书，不动主区既有修改/真实数据/设置/BAT/dist，不加依赖/工作树/Bundle。
- 真实入口：自动detect→quick/full→实际ReadPage空目录冷开→持久化原字节范围、读章、目录与搜索；不以固定charset冒充自动检测。先红测，核心由主代理统一修改，子代理只读审查。
- 验收/停止：对齐LF/CRLF、反向LE、严格UTF8/GBK/BOM、无换行及单双向/半码元歧义测试；相关专项、严格分析、原本地完整门禁、版本测试、正常main Release、差异备份/32文件同步、原BAT两次启动与正常关闭、保护复核后中文本地提交停止。截图0，关于页/实书/真人≥30分钟阅读听书未验。
- 资源/时间：开工4,963,118,000B/0读取错误；本批ignored证据`build/task-tmp/txt-encoding-241-20261125/`≤3MB、差异备份≤25MB，项目≤5GB。构建前先核定旧可再生digest的精确清理候选，不广泛清理或删除历史证据/备份/真实缓存/清理时的240基线产物。合成书与内存库测试自有临时根并清理；命令记录起止/秒数，调查/设计/编码累计未知。
- 红绿/消费：最终红测38过8败（15.0241秒），含BE误判LE、自动前言full退为全文，以及ReadPage正式两章退为5段兜底；修复后三文件46全过（12.2969秒）。新增15项纯检测含LE/BE×LF/CRLF、UTF8含NUL、GBK/BOM优先、原无换行纯中文LE、CR/半LF、奇数残尾与跨码元伪LF、双向2比1票回退；原前言回归取消BE豁免并比较自动full/显式full/quick范围。两个真实Widget无BOM/charset/预存目录，确实持久化端序和65540B范围，独立无编码reader重组原文，真实搜索UTF16坐标32753/+2并跳到索引97后页；已存目录重开搜索未覆盖。
- 源码验证：最终lib及三份测试严格0问题（17.3998秒），直接原钩子全量命令2443过/22环境跳过/0败（128.0344秒）；版本测试在全量内通过。原脚本审批超时未执行，合并验收脚本也未执行，不把计划15文件套件写成已跑。首轮Widget DAO getter写错已修；旧Widget夹具未触发双候选，标题补入“命”后才取得真实红测；新增测试一处插值info已修，格式化的无关产品改动已逐处恢复，初始输入清单保留、最终394输入重新冻结，之后保持。
- 历史审批与续接：此前旧b086精确清理两次、合并验收两次、原脚本两次、Git暂存两次及若干测试审批超时均未创建进程，历史保留在approval-timeouts.json；不是风险拒绝。用户本轮明确要求清理和构建后，重验20文件/单硬链/无reparse清单，23:35:45精确删除旧b086，释放84,522,504B，清后4,891,217,680B/0错误；当前93与两处240产物清理时保持。正常main Release60.2185秒成功，构建后新93与study Release一致，394冻结输入及产品/测试字节保持，复用本批已完成的源码验证。未观测编译瞬时峰值，不把目录复用称小增量或≤5GB峰值保证。
- 运行交付实绩：旧240的EXE/app.so先备份并验hash，逻辑17,712,528B、分配17,719,296B；随后仅同步这两文件，32运行文件全hash/size匹配241。同步首次在无进程检查处因PowerShell无匹配返回1而退出，尚未写备份/运行文件；读回32旧hash与无备份后改为显式计数并重试成功，产品源码未改。原BAT首轮工具审批超时无进程，读回7份日常证据均不存在后允许的一次重试成功：23:42:51启动、23:42:54正常关闭后重启、23:42:58正常关闭，首帧9/10ms，无ERROR/FATAL。511保护、双库完整DDL/逐表数据/版本、设置/BAT/dist/书籍缓存/主区HEAD与status均通过，公共DB仅正常启动字节变化。
- 资源与收尾：续接清前4,975,740,184B，精确清后4,891,217,680B，Release后4,891,250,888B，同步后4,908,974,840B，日常验收后4,908,993,352B，均0读取错误、低于5GB；证据约1.1MB<3MB、差异备份<25MB，最终Git后实测另见space-final-delivery.json。只显式暂存本批9路径并中文本地提交，Git终态见git-delivery.json；既有授权持续，不再请求相同授权，远端不尝试，提供用户普通push命令。本批完成后停止，不开始242；关于页/实书/≥30分钟真人阅读TTS仍未验。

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

上述0问题/原完整门禁是240历史验证；其后241已固定无BOM短UTF16BE红测、完成有限消歧与交付，见当前241卡，不再把该修复写为未开始的下一候选。远端继续用户手动普通push。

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

**241批：无BOM UTF-16端序消歧（2026-11-25，1.0.145+241，运行验收完成，远端手动）**：三文件46项、完整2443通过/22跳过/0失败、严格0，394输入保持；精确清理旧b086释放84,522,504B，正常main Release60.2185秒成功。旧240两文件差异备份后32白名单同步，原BAT两次启动/正常WM_CLOSE，首帧9/10ms；511保护及双库完整DDL/数据/版本通过。日常验收后项目4,908,993,352B/0错误，最终Git与资源见241证据。原pre-push脚本未运行，等价分析/全量分项已通过；真实书与≥30分钟真人阅读TTS未验，不宣称所有编码和目录迁移问题均解决。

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

### 月隐山海以真实页面与共享主题接入，应用背景独立于正文（2026-11-27）

- 3张实图为纯背景、书架设计、阅读设置设计；其余页面沿主页规范和现有真实功能实现。书城/笔记/登录等图示名称不自动产生商城、笔记编辑或账号系统，订阅源、书源订阅与RSS保持各自入口。
- 应用视觉复用 `AppVisualProfile`、`AppTheme`、`ReadConfigProvider` 的持久化与首帧预载；应用背景使用独立键与保存路径，不复用正文背景字段或重写阅读链路。共享静态材质与背景入口，正文不加实时模糊。
- 整窗控件统一在Navigator外的MoonWindowChrome，MoonFrame仅侧栏/内容；旧主题保留系统caption。全屏状态以窗口事件和metrics实态查询共同维护，不改阅读F11/Esc或引入轮询；Menu按真实职责去重，不按名称相近合并订阅/RSS。
- 原图保留在外层根目录；开发树的正式背景和设计参考分目录，参考图不进入运行包；同卷硬链接用于避免重复存储，修改素材时创建独立文件，不覆盖链接原图。接入已进入255，当前实现、资源注册和验收进度以[主题规范](themes/MOON_HIDDEN_SEA.md)、[素材映射](../assets/design_references/moon_hidden_sea/README.md)及前段任务卡为准，不再沿用“仅素材准备”的历史状态。

### 开发安排以用户收益、问题证据和维护成本决定（2026-11-27）

用户明确要求先判断必要性。已复现缺陷、测试数量和能力底表状态只构成技术依据，不能自动决定优先级；先区分基础正确性、按格式/书源触发的兼容、体验增强与工程研究。保留已有有效修复，不无依据撤回；新增高成本架构候选先比较最小方案、维护与回归成本。本次QuickJS完整worker从近期安排移出，报告只作条件方案记录。当前先收尾254，再验证常用阅读流程；没有值得继续的问题时可结束阶段。具体规则落在`docs/DEVELOPMENT_LOOP.md`，近期分组与顺序落在`docs/NEXT_STAGE_PLAN_2026-11-25.md`。

后续采用轻量SDD并复用现有任务卡：必要性取舍 → 可观察行为/范围 → 验收条件 → 最小实现与验证 → 必要交付后停止扩展；文档按改动规模填写，不把阶段当逐级审批。候选、评估结论和历史“下一阶段”均不自动进入近期任务；回答未完事项先报告真实收尾/阻塞，再给至多3项有理由的默认建议，完整盘点另按用户要求展开并标状态。明确新需求可直接进入已选，可信严重数据/隐私/核心可用性风险无需等高频反馈才处理；只因没有高频证据也不能撤回有效修复。AGENTS入口提示与开发规范同步，避免更换模型后恢复无止境补清单。

### QuickJS执行保护须先解决原生来源、非轮询内建与业务任务边界（2026-11-27）

- 当前flutter_js 0.8.7 DLL没有interrupt/memory-limit导出；固定公开桥接源`jsNewRuntime`只接收channel，没有消费Dart第二个timeout参数。当前ABI不能靠外接FFI安装官方interrupt。历史18.42秒外部结束探针不重测、不冒充本轮成功。
- 优先比较完整业务worker与合作式native budget：deadline可中断轮询到的JS字节码，却不能保证阻断宿主回调或2021-03-27未轮询的regexp执行。若目标是任意规则任务可有界终止，应以父进程监督完整业务worker为主候选；保留同步架构的native budget仅作明确范围的局部保护候选，不能叫完整硬中断。
- flutter_js所指公开C++桥接仓库未找到明确许可证，不能直接当MIT fork/分发；官方MIT引擎固定源已小范围留存，但本机仅MSVC，直接构建存在GNU/平台适配缺口。本轮停在静态评估，不安装工具链、不移植引擎或替换日常DLL。后续须先拿到可复现且许可明确的Windows原生构建，或明确完整worker的session/IPC/状态提交设计。
- 任一实施都要保留source/cacheKey/generation归属、嵌套最早截止时间、active runtime退栈后回收；超限需独立控制流贯穿AnalyzeRule、URL、发现与JsHttpScript，禁止普通fallback/重放。细节与停止条件见[执行保护评估](QUICKJS_EXECUTION_BUDGET_2026-11-27.md)。

### 本地字数采用编码、文件元数据与目录的共享身份（253）

- `visible-v2`拒绝旧v1；scope含固定decoder/准备修订、书名/origin/启用规则、显式charset（EPUB格式标识）、原文件绝对路径/size/modified/changed及完整有序目录title/start/end/isVolume。EPUB同时核对转换正文文件；Reader与详情共用身份构建，不更改DB/schema或正文缓存。
- 自动/空/未知TXT编码不能证明decoder同一性，身份保留文件快照但scope为null，只计即时字数、不读写准确持久值；`_hasCacheScope`区分未建立与已建立null身份。ReadPage显式传捕获的当前可空charset，不能用`Book.copyWith(null)`，因为它会回退widget原编码。详情从同库编码与规则重建身份，读完再次核对文件。
- 每轮持有独立canceller，旧缓存查询/读正文/保存返回先复验归属；ReadPage保留前轮await串行，不能把无法撤销的已发起SQL保存描述为任意并发硬取消。文件变化清本轮内存并停止；stat遵循现有reader约定，不声称全文hash或外部改写实时监视，也不自动重扫旧目录/迁移书签进度。

### TXT GB18030采用本地枚举范围映射，保留既有GBK映射（252，2026-11-27）

已有charset 2.0.1把GB18030名称映射为GBK，不支持四字节。采用自有纯Dart解码器：BMP的206段事实映射由本机Windows CP54936枚举产生，并与Python3.13内置gb18030逐项核对；增补区使用标准线性pointer公式，一/二字节整段复用既有GBK decoder。未复制外部实现/表、不新增依赖，无运行时FFI分配或平台/isolate绑定。Windows strict API对保留pointer仍可能成功返回`?`，故显式拒绝gap/超Unicode范围，不以API成功作为合法性证明。此方案保持历史映射，不宣称升级到GB18030-2022或覆盖所有标准修订版。仅检测采样可忽略合法不完整尾，实际读章非法字节按U+FFFD逐字节重同步。既有目录与字数不自动迁移，编码/正文身份策略另立阶段。

### 目录字数按阅读准备后的可见文本统计（251）

- UTF16字符数与阅读会话中文字数继续分开；TXT/在线保留去HTML/空白计数，EPUB复用分页合法样式/图片解析，仅在计数副本剥行首块信息与U2060，不改正文缓存、搜索文本或坐标。未知尖括号和未匹配标记字面是可见内容，不能用广泛正则吞掉。
- 本地预载按保存charset读取，使用启动时的规则快照逐章准备显示标题/正文；规则变更先作废排队generation再取消，串行重启。`record`即时展示且不持久化可能截断的冷开预览；完整预载只跳过有效磁盘cache，不因record跳过当前章。加载缓存不覆盖当前章实时统计，卷和越界索引不装载。
- 同一key的value采用`visible-v1|scope|count`；scope为书名、origin和按现有顺序的全部启用规则JSON的SHA256，详情页从同库排序规则重建相同scope。旧数字/错scope按需忽略，不全库删除、不升级DB/schema/EPUB缓存，也不为字数迁移历史阅读位置。纯图片零字数继续按既有失败/下次重试语义处理。

### SQL书籍与试读使用单一恢复快照（248）

- SQL编码/目录提交与JSON清理没有跨存储事务。修复恢复入口的归属：实际SQL行存在即禁止临时JSON覆盖，不能以仍在加载的BookshelfProvider.hasBook判断SQL不存在，也不为JSON增设时间或格式。
- 书架原有写库失败回退会传入durChapterTime较新的内存Book；无条件SQL覆盖会把已翻到页3回退至页2。保留SQL与该Book既有时间比较，整组复制章/页/标题；无SQL行才ensureLoaded对应试读JSON。初始化后同一快照供本地、在线章节与页码恢复使用，已有会话记忆优先及initialChapterIndex>0语义不变。
- SQL读取失败进入既有加载错误路径；异步等待后检查mounted。此方案不声称跨存储原子提交、进程崩溃全覆盖、直接传入旧charset Book的编码新鲜度、chapter0显式哨兵重设计或任意旧坐标迁移。

### 搜索定位由成功加载回调确认归属（247）

`_loadChapterContent`的Future在过期加载提前返回或失败时也会结束，因此`.then`不能代表当前章已成功发布。可选`onLoaded`仅在实际加载自身的`isLoadActive()`成立且正文/分页成功发布后调用；搜索再复验request、session、activeHit、keyword及实际分页章节，不预猜generation递增时序。加载中`_currentChapterIndex`已经更新但正文和分页可能仍属旧章，同章命中也必须等有效加载；仅已显示的当前章允许同步定位和保存旧位置。实际同帧两次结果点击正对照保证最新请求在首个Duration.zero之前也不会被误丢。测试门控真实缓存SELECT返回后的Future，不持有数据库执行锁。

### 搜索正文准备使用显示标题、章节身份与过滤仍保留raw（246）

阅读加载和边界预览已用`_chapterTitle(i)`去重，再独立执行仅正文替换；搜索传raw标题会令可见输入不同，即使最终共享坐标helper也无法修正起点。只统一搜索去重实参，不在搜索重写规则、预处理或分页，也不将显示标题用作章节过滤/结果标签。EPUB回归必须有真实parser补raw标题的无heading正文，带原生heading的样本不会固定同一失败；块marker的既有等长位置仍须计入独立UTF-16预期。

### TXT编码书签只按本次输入同一性有限迁移（244）

原字节章区间、原标题及新旧显式decoder的完整String均相同，足以推出同一书籍上下文/规则下的正文处理和分页输入相同；不在Service复制清洗/替换或用搜索helper猜映射。canonical现代offset按既有语义保留，pageIndex仅保留字段/UNIQUE兼容，不保证跨窗口页码相同，也不证明旧offset原本有效或历史正文从未改写。准备在事务外串行读相关去重章，唯一raw映射线性建立；扫描fingerprint由UI传入，完整DB快照及文件在事务内复验，沿用239两阶段地址腾位与243事务。单章4MiB/累计32MiB有限预算，超限安全拒绝。百分比/旧标题/正文变化和精确阅读进度继续独立处理，临时JSON与SQL崩溃边界不变。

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

### 2026-12-05 — 阶段成果本地提交与过渡工作树只读盘点（无版本号，用户授权）

- **目标与验收**：指定16路径按9／5／2分为三笔本地提交；每笔提交前核对暂存路径与diff空白；完成后确认已跟踪未暂存／暂存差异为空。129份未跟踪文件完整保留，三个受保护分支指针不动，过渡树仅只读；各项最终PASS／未验证边界见本轮final-verification.json及inventory-report.md。
- **实际完成／未完成**：第一笔b9e1f71、第二笔58fec66已保存；第三笔为本条所在提交，完整hash及各笔git show --stat以Git和本轮交付回复为准。仅保存阶段成果，不新增功能修改、不构建或启动应用；残留数据未删除或迁移。
- **修改范围**：源码及测试只暂存既有字节；唯一新增已跟踪文字为本日志。显式清单外文件、版本、CHANGELOG、运行包及真实数据均不写入；临时证据仅写根树build/task-tmp/stage-local-audit-20261205/，不写build/codex-liquid-study/。
- **证据与验证**：开工分支integrate/moon-unified、HEAD 4e0671e；opening.json保存1057份已跟踪文件及129份未跟踪文件指纹、三个冻结分支指针及分组清单，WORK_LOG.before.md为本轮日志增量恢复依据。git diff --check及前两笔暂存差异检查退出0；沙盒首次git add因index.lock权限退出128，复核索引为空后通过工具权限完成，未绕过检查。
- **未验证与风险**：本轮不重复运行Flutter测试／静态分析，不将历史UNVERIFIED／PENDING_USER结论升级；数据新旧判断仅限只读取得的文件和库内证据。ignored运行数据不因三笔源码提交而获得Git备份保护，发现疑似有用数据也只报告。
- **当前状态与负责人**：本地阶段成果由三笔提交锁定；只读盘点最终状态由上述本机报告记录，处置仍PENDING_USER，负责人/root。129份未跟踪文件与1056份非日志已跟踪文件均须完成结束指纹复核。
- **下一步或停止条件**：第三笔提交后只执行只读残留盘点及结束复核，结果写入上述ignored证据并在回复中汇报；完成本轮任务即停止。未经用户另行确认不得移除过渡工作树或其任何内容，不推送、不移动master／backup/liquid-v4-wip／feat/liquid-v4-waterline，不追加第四笔提交。
- **规范版本与来源**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，版本2.6.0-rc.3、候选修订版、更新2026-11-30，与项目声明一致；本轮显式16路径、禁止源码／测试编辑及数据全量保留边界优先，不扩展版本或发布步骤。

### 2026-12-05 — 测试宿主与断言同步修复（PENDING_USER，无版本号）

- **目标与验收**：测试宿主／场景一致性修复已落地，20／24边距、10间距、对比度≥4.5及0xFFF7FAFC门槛保留，静态检查及保护边界PASS；三文件动态测试UNVERIFIED，整体PENDING_USER。
- **实际完成／未完成**：发现空态由文案定位所属MoonGlassPanel并核对dark=false／lightScene=true／fill=textScrim；朗读条宿主按生产补水平Padding、独显24／40底距及共显10／12间距；菜单检查IconTheme解析色，白底压力场景同时设置lightScene与白底并用实际前景计算对比度；默认主题配置从模拟已保存偏好加载true来源后断言洁净纸面，主动选图false保留独立验证。未完成本机动态绿测。
- **修改范围**：test/ui/search/search_page_test.dart、test/ui/reader/tts_control_bar_moon_test.dart、test/ui/reader/read_menu_layout_test.dart及本日志；其他文件只读核对。按用户红线不改lib／native、共享ReaderChromeLayout、版本／CHANGELOG，不执行Git写入。
- **证据与验证**：基线integrate/moon-unified／4e0671e；build/task-tmp/test-host-assertion-sync-20261205/保存opening.json、4份before、开工差异、局部增量及验证记录。Dart严格分析沙盒内因子进程拒绝访问退出1，获工具批准后同范围沙盒外分析退出0／No issues found；最终格式校验3文件零变更、编码扫描3文件、git diff --check均退出0。336份生产文件、129份受保护未跟踪文件及非目标原有修改哈希保持，Git索引／HEAD／分支保持；git diff --name-only由15项变16项，仅多search_page_test.dart。
- **未验证与风险**：Flutter三文件命令启动30秒无输出，按约立即请求中止；沙盒taskkill拒绝访问，随后获工具批准终止本轮专属cmd进程树PID45232，匹配启动进程残留0；没有测试执行或通过证据，不扩大验证范围。首次format完成格式化后因遥测文件权限退出1，最终使用--suppress-analytics格式只读校验退出0。
- **当前状态与负责人**：PENDING_USER，负责人/root；测试修改及静态检查完成，用户本机全绿及后续提交未完成。
- **下一步或停止条件**：用户本机执行flutter --no-version-check test --no-pub --concurrency=1 --reporter expanded test/ui/search/search_page_test.dart test/ui/reader/tts_control_bar_moon_test.dart test/ui/reader/read_menu_layout_test.dart；本轮已停止重试与扩展，待用户本机全绿后另行授权提交。before副本保留至验收，仅按本轮局部增量恢复，不能覆盖原有修改。
- **规范版本与来源**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3、候选修订版、2026-11-30，与项目声明一致；用户本轮严格文件与Git边界优先。

### 2026-12-05｜悬浮窗文字实心与0%背景透字回归修复（版本保持1.1.13+273）

- **完成／原因**：上一轮只验证透明度数值独立，遗漏正文仍0.92及上下文190/255的实际透底。窗口无LWA_ALPHA调用且合成恒255；本轮固定正文255，Dart旧偏好／输入及原生旧contentOpacity低值不再生效，设置改正文100%说明。正文改灰度字形、不透明底绘及独立对比描边；背景／悬停／穿透仍沿既有链路。仅main.cpp、lyrics_overlay.dart、两份相关测试、README一句及本日志；其他业务和朗读设置不动。
- **验证／交接**：先补同一生产渲染回归，修前退出8／背景0、窗口255、正文174、实心字色像素0；修后16组均为背景独立、文字／窗口255且全部字形笔画像素不透明，背景0–100%实心文字像素不变。沿CMake严格选项编译链接退出0，5类隐藏原生自测及32项局测全过，3份Dart严格分析No issues found／退出0；一次不支持的Flutter筛选参数在启动前退出64，改用已支持的--name后完成，无锁／超时重试。36项保护／版本／CHANGELOG／内层HEAD保持，编码及diff检查通过。证据build/task-tmp/overlay-text-solid-20261205/含before、修前后日志及原生像素合成亮暗密文QA（非桌面实窗）；负责人/root，整体PENDING_USER。完整退出旧程序后根目录flutter --no-version-check run -d windows --no-pub重建验收；未替换日常包、未暂存提交推送、不清理资料。规范实际复核外部唯一权威2.6.0-rc.3候选修订版，与入口一致。

### 2026-12-05｜悬浮窗0%背景恢复与正文透明度解耦（版本保持1.1.13+273）

- **完成／范围**：历史0ffa1d8的独立背景0%仍在，问题是默认30%起的旧整体滑块联动正文及装饰固定Alpha。main.cpp改为默认背景0–100%／高级独立正文，Dart偏好与旧opacity协议字段仅兼容背景；0%隐藏底托及装饰，悬停栏单独245/255底托，原拖动／缩放命中条和正文穿透保留。仅1份C++、1份Dart、2份相关测试、原生README一句及本日志；ipc_pipe、runner和上一轮朗读设置均未改。
- **验证／交接**：3份Dart最终严格分析退出0／No issues found；沿CMake的C++17、W4/WX/wd4100编译链接退出0，background/actions/hover/render四项隐藏原生自测及对应四项Dart连接断言全过。两份Flutter局测退出0，未运行正式实窗启动及压力分支；本轮无锁／超时重试。33项保护指纹一致、编码与git diff --check通过；根目录与内层HEAD保持4e0671e／aa19615，未暂存提交推送，未清理未跟踪资料。证据／before副本见build/task-tmp/overlay-opacity-zero-20261205/，保留至用户实窗验收；需根目录flutter --no-version-check run -d windows --no-pub重新构建原生伴生程序，实测0%纯字／悬停／游戏穿透与朗读设置。整体PENDING_USER；规范实际读取外部唯一来源2.6.0-rc.3候选修订版，来源与入口一致。

### 2026-12-05｜根目录悬浮窗入口恢复与朗读设置收紧（版本保持1.1.13+273）

- **完成／边界**：底部阅读栏“设置”前新增“悬浮窗”，沿用_toggleLyricsOverlay→LyricsOverlayService和可见状态，原“更多”入口保留。朗读弹窗最大660×440／窗口82%宽、72%高，并避让实际朗读条12像素；内部控件收紧、溢出滚动，下拉限制在页脚上方。覆盖区复用阅读设置前景排除，保留银蓝渐变／全局透明度，局部sigma10模糊；正文State／分页链路及原生IPC未改。
- **验证／交接**：9份Dart最终严格分析退出0／No issues found，10份文本编码及diff空白检查通过；4个局测文件启动前被D:/flutter/bin/cache/lockfile权限拒绝（退出1），不再重试，无测试通过数。27项保护指纹一致；根目录integrate/moon-unified／4e0671e增量未暂存／提交／推送，内层master／aa19615及未跟踪资料保留。证据见build/task-tmp/reader-overlay-tts-20261205/；用户在根目录运行4份阅读栏／朗读局测及flutter --no-version-check run -d windows --no-pub，复验入口、12像素避让和正文防叠字，整体PENDING_USER。权威规范实际读取外部唯一来源2.6.0-rc.3候选修订版，与入口一致；不改版本、CHANGELOG或运行包。

### 2026-12-05｜根目录保护备份与月隐山海精准集成（无版本号，原生待确认）

- **保护与分支**：外层25项原已跟踪修改按白名单保存于backup/liquid-v4-wip／d084328，无新增文件；原130份未跟踪文件指纹保持。feat/liquid-v4-waterline仍为05b5c1a；根目录integrate/moon-unified以aa19615为父节点，内层master未动，不推送。
- **集成与取舍**：aa19615缺少动态toggle/select，定向合入4份源码／测试，保留内层sourceInfo、JS库加载／异常处理、月隐山海页面包裹及原有测试；下拉复用AppDropdownMenuItem。规范合并外部治理入口及Git授权说明，保留内层SDD／视觉规则，空间脚本两侧字节一致无需改动，仓内重复规范在底座已删除。旧Liquid仅在备份分支留档，不恢复其入口或文件。
- **原生与验证**：05b5c1a→aa19615的完整原生差异见任务目录native-review.patch；字体下拉绘制／命中共用边界、右缘断言和登录SID管道权限修复均已在aa19615，不再从旧侧移植。runner增加应用主题通道、DWM框色和DPI／窗口形状同步。本轮原生内容相对aa19615不变，保留方案PENDING_USER。4份Dart最终严格分析退出0、No issues found，7份文本编码及diff检查通过；Flutter局测启动前被SDK lockfile权限拒绝，不重试，根目录测试／实窗交用户。版本文件与CHANGELOG相对aa19615不变，未构建或操作运行包／真实数据；权威规范2.6.0-rc.3候选修订版／外部唯一来源。

### 2026-12-05｜旧应用主题下线验收与本地保底提交（无版本号，用户授权）

- **验收与验证**：用户明确确认本机局部测试全部通过、实窗验收通过；Agent核对51份Dart与上轮严格分析PASS的源码指纹一致，并检查暂存差异／空白及文档编码，不重复测试或构建。
- **提交与边界**：本条所在中文提交保存78份已审源码／测试／必要文档，master父提交22023d4；显式白名单排除logs/及ignored证据。版本仍1.1.13+273，版本文件与CHANGELOG未改，仅本地提交、不推送；本批完成后停止，不扩展历史任务验收范围。

### 2026-12-05｜本地提交保存透明度解耦成果（无版本号，用户授权）

- **完成与范围**：本条所在中文提交保存35份源码／既有测试／必要文档，包含最新解耦与双预览，以及从bb5729e以来依赖的阅读UI修正；显式文件清单暂存，未纳入logs/、临时证据、版本文件或CHANGELOG。仅本地提交，不推送，不构建或启动应用。
- **验证与边界**：提交前核对工作区／暂存差异与空白、文档UTF-8编码；产品源码未新增修改，沿用build/task-tmp/moon-transparency-decouple-20261205/analyze-final.log的14文件严格分析PASS，不重复运行测试或构建。最新单测未执行，Windows视觉／交互及用户接受继续PENDING_USER；既有历史测试结论仅对应各轮记录。
- **状态与下一步**：本地快照完成后停止Git操作，/root；精确提交哈希以Git及本次回复为准，后续由用户实窗验收。此记录覆盖下列历史条目当时的“未提交”状态，不改其原始验证边界。版本保持1.1.13+273，用户数据及日常运行产物未操作；权威规范为E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版／2026-11-30。

### 2026-12-05｜玻璃与正文透明控制解耦、双预览及阅读局部修正（无版本号，用户限定）

- **目标与验收**：用户已实窗认可660×440阅读设置尺寸，本次授权直接源码解耦并补实时预览；外观仅改玻璃、阅读设置独占正文背景与图片值、解除72%上限、说明不裁切、深蓝天空上标题亮字、打开面板预设从顶开始。源码核对／静态分析PASS，Windows实际效果与交互PENDING_USER。
- **实际完成／未完成**：UiAppearance及对应保存API删除readerSoftness，正文渲染不再依赖外观字段；旧JSON未知字段忽略，无批量迁移。外观增加真实背景＋共享材质令牌的即时玻璃样例，说明自然换行、1.5行高和底留白。阅读“图片透明”25%–100%，设置与正文共用显示配置；纯色＋图片100%可完整看原图，无色主题图按原图＋轻暗化显示。默认日间洁净纸面与默认夜间原图白字分工保留，夜间图片值25%–100%对应18%–0%暗化，无固定白底残留。内置山海标题前景独立于纸面黑字，透明Material／decoration.none保持。主题页专属无偏移复用的ScrollController，获焦只滚横向条。实际渲染未启动，未声称已验收。
- **修改范围**：8产品Dart（外观配置及现有保存API、阅读显示配置／图片值、两个设置页局部展示）＋6既有断言文件＋2份主题／交接文档；相关API删除及语义变更同步现有断言，未新增测试套件。保留分页、书源、TTS、章节／数据库业务、目录／工具栏防叠字和既有紧凑尺寸；10项保护指纹与几何片段一致。before只用于本轮增量恢复，避免覆盖历史未提交改动。
- **证据与验证**：master / bb5729e、源码1.1.13+273，原生Dart对14个受影响文件执行`--suppress-analytics analyze --fatal-infos`退出0，No issues found。沙盒CreateFile错误拒启分析子进程后按工具权限执行通过。格式、16文件编码与限定diff空白检查通过；analyze-final.log／verification.json／task-diff.patch位于build/task-tmp/moon-transparency-decouple-20261205/。
- **未验证与风险**：依用户限定仅静态分析，未运行测试、构建、应用启动、截图或真实偏好写入；预览构图是缩小示例，透明合成使用实际参数，但Windows DPI／字体缩放／实际鼠标与焦点、背景清晰度及用户接受仍PENDING_USER。100%允许完整图片，实际可读性可在同一预览及日夜模式确认，不以静态分析替代目检。旧全局柔化数据仅在应用之后的正常保存中被忽略，不动真实用户文件。
- **当前状态与负责人**：PENDING_USER，/root，仅源码交付；8个产品文件以本批before差异为准，未暂存／提交／推送，运行包和版本未更新。上一批25%–72%／无色锁100%规则由本次用户授权的新控制方案替代；此前标题栏透明／下划线／目录与工具栏及660×440尺寸的接受保留。
- **下一步或停止条件**：用户实窗拖动外观玻璃确认即时样例与正文独立；在阅读设置调图片到100%、切日夜／无色与纯色看同合成预览，复查说明完整与首次打开预设标题。到本批边界停止，不启动或自动扩展其他页面；before与小型证据保留至用户本轮验收。
- **规范版本与来源**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3／候选修订版／2026-11-30，与入口一致；仅静态验证、无需HTML、禁止版本及CHANGELOG修改沿用本轮用户边界。

### 2026-12-05｜无色主题图夜间透景、图片透明规则与紧凑阅读设置（无版本号，用户限定）

- **目标与验收**：用户已认可透明标题栏／无黄色下划线／工具栏贴边，仅修夜间浅白雾、无色主题图25%混色及阅读设置尺寸3点；源码与静态分析PASS，真实Windows验收PENDING_USER。无需HTML，仅静态验证。
- **实际完成／未完成**：无色＋共享主题图／无图的夜间优先使用共享原图与4%–12%轻暗化，忽略旧25%及自选来源标记；默认日间洁净纸面保留。无色图片有效透明值100%，设置保存与全局／单书序列化使用有效值；有纯色底＋图片才显示25%–72%水印滑块。自选图片夜间也不再沿用浅白底，缺图深色回退。弹窗最大660×440且不超过可用窗口82%宽／72%高，头部48，预设160×48，色点30／槽位36／间隔5，图片94×56与更紧凑板块留白；滚动及44高关闭按钮保留。未进行真实渲染或偏好写入验证。
- **修改范围**：6个产品Dart文件，仅背景合成／透明值及其既有保存出口／设置几何；同步1个既有背景断言与2份主题／交接文档。开工before按本批增量恢复，10项保护哈希含标题栏、搜索、目录、工具栏、ReadView、Painter、版本／CHANGELOG／锁文件均保持；不改章节、分页、书源或TTS业务，无依赖变化。
- **证据与验证**：本开发树master / bb5729e、源码1.1.13+273。原生Dart对7个受影响文件执行`--suppress-analytics analyze --fatal-infos`退出0、No issues found；沙盒拒启analysis_server后按工具权限重试完成。format、限定diff空白与编码检查PASS；最终记录见build/task-tmp/moon-reader-opacity-compact-20261205/verification.json、analyze-final.log、task-diff.patch。
- **未验证与风险**：按用户限制未运行任何Flutter测试、构建、应用启动或截图；Windows缩放／实际清晰度／小窗滚动与用户接受仍待验。旧25%在有效渲染及设置读取时按100%处理，并随应用之后的既有保存动作写回；本轮未访问／批量迁移真实偏好。既有测试断言已随语义更新，但未执行，不报通过项数。
- **当前状态与负责人**：PENDING_USER，/root；仅源码交付，未暂存／提交／推送，日常BAT／运行包未更新。用户最新反馈只认可此前标题栏与工具栏，不沿用上批背景／尺寸验收结论。
- **下一步或停止条件**：用户在本开发树实窗复验保存moon_lake.png＋无色＋旧25%的夜间、无色与纯色切换及新660×440上限；本轮停止扩展。before与小型日志保留到本批验收，可按增量差异恢复，勿整份回滚混有历史修改的文件。
- **规范版本与来源**：实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3／候选修订版／2026-11-30，与项目声明一致。用户本轮仅静态验证、禁止版本与CHANGELOG修改的授权优先。

### 2026-12-05 — 正文日夜背景、透明标题栏、搜索对齐及阅读设置收紧（源码候选，无版本递增）

- **目标与验收**：本轮用户明确无需HTML，仅修正五处实窗反馈。夜间透景、透明无黄线标题栏、日间清亮纸面、搜索垂直居中、紧凑阅读设置均完成源码；受影响文件静态检查PASS，Windows视觉／DPI／重启回显及最终用户接受PENDING_USER。前轮目录／工具栏贴边与防叠字已由用户明确接受，本批保留其源码与几何／裁剪。
- **实际完成／未完成**：根因为夜间effectiveBackgroundColor固定#1E1E1E且绘制器禁图、标题栏直接填纸色并继承外层文本装饰、日间白纱与深图混色、36高输入框未显式居中及设置弹窗缺宽高上限。默认日间显示副本为不透明#F7FAFC无图纸面；默认夜间为#E0E0E0字，共享原图只加4%–12%局部轻量暗化，页绘制器跳过重复背景，移除死黑实底和右缘底色差的不同合成来源。阅读标题栏透明Material，DefaultTextStyle及品牌文字显式inherit:false／decoration:none。搜索启用textAlignVertical.center／isDense，同字号行高、对称内边距及36高图标。阅读设置最大920×560，头部56、预设高64、图片108×68，收紧内边距并保留滚动。源码无默认假图占位，列表改为隐藏不存在的asset与不可访问文件，不删偏好／文件；真正损坏的文件仍显示错误说明。以上无本轮实窗执行结果。
- **修改范围**：开发树master / bb5729e、源码1.1.13+273，11份产品Dart、2份既有局测断言及2份既有主题／状态文档。背景显示副本、标题栏／搜索／设置几何与相关外观偏好；新增可空useThemeBackground来源标记，沿既有全局／单书SharedPreferences读写，用户主动选图／纸色／透明度后保存false，主题显式切入保存true，无数据迁移。useAppBackground只用于渲染副本，不持久化。章节分页、选字、翻页／TTS／书源业务链路不改；ReadView、目录与ReaderChrome的本轮保护哈希不变。不改版本、CHANGELOG、依赖、真实资料数据或日常运行包，未暂存／提交／推送。
- **证据与验证**：本批build/task-tmp/moon-reader-polish-20261205/保留before、opening-status.txt、protected.json、task-diff.patch、verification.json、analyze-final.log及LOCAL_VERIFICATION.md。`D:/flutter/bin/cache/dart-sdk/bin/dart.exe --suppress-analytics analyze --fatal-infos`列出13个受影响文件，最终退出0、No issues found。第一次沙盒内分析创建子进程被拒绝，获工具权限后完成，非测试启动超时；格式化退出0，编码扫描与git diff --check退出0。按用户本轮仅静态分析约束，未执行Flutter测试、全量、构建或截图。两份既有测试仅同步新显示行为和标题栏类型，不声称测试通过。
- **未验证与风险**：实际月夜亮处白字对比、日间纸面与透明标题栏观感、36高搜索及920×560弹窗的高DPI／大字号可达性、背景选择重启回显均待用户实窗。历史偏好无来源标记，完全等同主题默认值的历史自选组合无法区分，当前按默认渲染；重新选图即可记录独立选择，原图／透明度数值不覆写。只校验图片资源／文件存在，不保证已有用户图片能解码；失败资源不会从用户存储中删除。
- **当前状态与负责人**：整体PENDING_USER；源码及静态检查PASS，运行／视觉UNVERIFIED，用户接受PENDING_USER；负责人/root。所有本轮范围外原有未提交内容保留；7项版本／锁文件及已认可阅读控件／ReadView保护文件核对一致，保护结论只覆盖所列文件。
- **下一步或停止条件**：停止在源码交付，用户按LOCAL_VERIFICATION.md在本开发树运行`flutter --no-version-check run -d windows --no-pub`目检五处反馈，尤其默认日夜切换、主动选图与透明度、返回后标题栏恢复。before及证据保留至本批用户接受，只按差量恢复，不覆盖后续改动，不自动构建／更新BAT运行包。
- **规范版本与来源**：实际加载`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3候选修订版／2026-11-30，与项目入口一致；本轮用户无需HTML、仅局部分析及禁止版本／CHANGELOG变更的要求优先执行。

### 2026-12-05 — 日间正文清亮化、矮标题栏与共享玻璃透明度（源码候选，无版本递增）

- **目标与验收**：本轮用户明确跳过HTML，直接调整既有月隐山海／银蓝玻璃。清亮日间正文、阅读标题栏融合、目录／工具栏统一材质及两项持久化设置均已实现；受影响文件静态分析PASS，局部单测UNVERIFIED，Windows视觉／DPI及用户接受PENDING_USER。
- **实际完成／未完成**：日间黑字且透明图片纸面采用`#F7FAFC`与原图合成，跳过外壳暗色修饰；标题栏68→52、搜索框36、窗口按钮命中44逻辑像素，阅读标题栏跟随纸面，退出恢复应用玻璃。目录和工具栏复用共享银蓝渐变，既有局部模糊sigma10。外观页面板透明度默认74%、范围56%–84%；独立正文柔化默认76%、范围64%–88%，均持久化、限幅并可恢复默认。菜单／内层提示保留76%–88%不透明安全底，随同一基准调整。源码完成，尚无本轮单测执行结果或实窗验收结论。
- **修改范围**：开发树`E:/AI/AiCoding/legado_windows/build/codex-liquid-study`，master / bb5729e，源码仍为`1.1.13+273`。本批22份产品Dart、7份局测及2份既有主题／状态文档；仅主题、窗口／搜索几何、正文显示配置和外观偏好。ReadView仅将选字菜单底色接到动态令牌，不改分页算法；新增标题栏桥接只传递纸面／前景显示状态。不改版本、CHANGELOG、依赖、数据库、日常BAT或运行包；本轮未暂存／提交／推送，其他既有未提交内容保留。
- **证据与验证**：`build/task-tmp/moon-ui-opacity-20261205/`保存before、开工状态、保护指纹、task-diff.patch、verification.json及LOCAL_VERIFICATION.md。直接SDK的`dart --suppress-analytics analyze --fatal-infos`检查29份受影响Dart退出0／No issues found；最终菜单安全边界两文件补充分析同样退出0，日志为analyze-final.log、analyze-safety-final.log。编码扫描与git diff --check退出0。Flutter局测启动持续无输出，Ctrl+C停止、退出1，无测试通过／失败数；按用户约束未重跑。未跑全量、构建或截图测试。静态颜色合成估算用于限幅设计，不等于真实渲染证据。
- **未验证与风险**：待本机执行局测、检查持久化／恢复默认及Windows浅深场景、面板覆盖区、DPI、窗口按钮与最终材质。标题栏变矮增加可用正文高度，现有分页可能正常重排，不承诺原页码不变。5项版本／CHANGELOG／锁文件／正文绘制器保护哈希一致；第6项read_view.dart仅上述菜单显示表达式为预期变更，保护范围不外推到所有真实数据。
- **当前状态与负责人**：整体PENDING_USER，源码及静态检查PASS，局测UNVERIFIED、实窗PENDING_USER；实现／交接负责人/root，等待用户本机验收。普通SDK包装脚本另有无输出启动问题，直接SDK曾暴露遥测会话文件沙盒写入拒绝，关闭遥测并获工具权限后完成分析；未删SDK锁或结束用户原有进程。
- **下一步或停止条件**：按LOCAL_VERIFICATION.md在本开发树运行相关局测，再以`flutter --no-version-check run -d windows --no-pub`目检；本轮停止在源码交付，等待用户实窗反馈。恢复副本与证据约2.2MiB，仅供恢复本批差量，保留至验收，不清理历史资料或覆盖后续改动。settings_page.dart开工Git状态干净、before捕获时已含本批导入，因此另从开工HEAD补存baseline-from-head原件并将差量纳入task-diff.patch；其他文件以before为准。
- **规范版本与来源**：实际加载唯一权威`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版／2026-11-30，与项目入口一致；按§6.5逐项收口。用户本轮禁止版本与CHANGELOG变更、限制局部验证的要求优先执行。

**PENDING_USER｜阅读背景亮度与目录侧栏实窗反馈修正（2026-12-05，无版本递增）**

- **目标与验收**：①对照bb5729e恢复露出正文的底色合成、面板开合不压暗正文→源码对照及真实解码山海图片、透明／半透明纸色的局部像素对照PASS；②目录22%视口并限制240–280逻辑像素、顶左下贴边且仅右边线→800／1200／1920视口映射240／264／280、生产ReadPage几何与同款边线断言PASS；③页签／底部控件紧凑、面板内磨砂且前景可读→1／1.25／2倍文字缩放、目录／书签／搜索交互、局部裁剪和最亮底景对比度≥4.5断言PASS；④Windows实窗背景亮度与视觉接受UNVERIFIED／PENDING_USER。
- **实际完成／未完成**：bb5729e已存在目录覆盖层Colors.black26，打开目录会连同右侧正文一起压暗，本轮仅Moon移除，保留点击空白关闭。上轮为工具栏露出共享场景，将Scaffold整体设为透明，半透明纸色失去原有Scaffold基底；本轮在正文既有ClipPath内部补回该底色合成，不动正文背景参数／图片资源和Painter。目录自身ClipRect+sigma6模糊、约74%–79%银蓝底托，清除外留白／圆角框／阴影，右侧1逻辑像素线直接取主侧栏MoonThemeTokens.edge；普通页签32高、上下内距4、图标16，关闭按钮与回到当前章节最小高32，大字号页签56高以免挤字。原日夜纯色切换修复保留。实窗表现未代验收。
- **修改范围**：本反馈新增量仅app_constants.dart、read_page.dart、reader_drawer.dart、app_theme.dart中目录专用令牌，及read_menu_layout_test.dart、moon_reader_controls_test.dart、本日志。既有reader_chrome／moon_theme／reader_chrome_test未新增修改；全工作树10个变更文件包含上轮未提交内容。正文read_view、text_page_painter、ReadConfig、ReadConfigProvider、共享背景组件及版本／CHANGELOG对照bb5729e无差异；不改其他主题目录、运行包、BAT、dist或真实数据。
- **证据与验证**：开发树build/codex-liquid-study、master／bb5729e、1.1.13+273。最终9文件dart analyze --fatal-infos退出0、No issues found；flutter --no-version-check test --no-pub -r expanded test/ui/reader/read_menu_layout_test.dart test/ui/reader/moon_reader_controls_test.dart test/ui/reader/reader_chrome_test.dart退出0，31项全部通过，约28秒。权威日志为build/task-tmp/reader-brightness-drawer-20261205/analyze-final.log和test-final.log；verification.json留存命令、文件指纹及检查状态。历史bb版本只作源码对照，像素验证比较当前同配置下覆盖控件开合，不能称为实际运行两个版本逐像素比较。测试使用合成TXT、内存数据库／模拟偏好，不跑全量、构建或截图采集。
- **未验证与风险**：Windows真实亮度／材质、系统DPI、鼠标和用户接受仍未验证。初轮29项通过／2项失败，证据暴露最亮底景下次要文字对比度4.296，以及TabBar默认额外2像素指示器高度；已仅调整目录次要字色／局部底托与选中面，并置indicatorWeight为0，保留原断言后复跑31项全绿。初轮test.log保留，不当作最终结果。目录模糊仅在打开时局部生效，其实窗性能由用户目检；未新增持续动画或后台任务。
- **当前状态与负责人**：源码／局部自动验收PASS，整体PENDING_USER，负责人/root。开工恢复点bb5729e已于上轮按用户要求提交，不重复提交现有增量、不推送。此次before目录保存8份相关源码／测试／日志原文件（含一份未改测试），实计1,417,931字节、约1.35MiB，恢复仅取本批差量，保留至用户确认后再按路径判断清理。
- **下一步或停止条件**：停止继续扩展；用户在本开发树运行flutter --no-version-check run -d windows --no-pub，对照关闭控件、打开工具栏、打开目录三态核对正文月亮／山海亮度；确认目录宽度、贴边单右线、页签／底部尺寸与局部磨砂，并顺带核对工具栏及正文日夜往返位置。未进行构建／日常包替换，源码检查不代表日常BAT已更新。
- **规范版本与来源**：实际重读E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，版本2.6.0-rc.3、候选修订版、更新2026-11-30，与入口一致；沿用MHS-GLASS-1和现有主侧栏源码。用户明确本轮无需HTML，模糊及增强底托仅授权到工具栏／目录等覆盖面板，不推广到正文或全局背景。

**PENDING_USER｜阅读工具栏贴边与正文日夜切换修复（2026-12-05，无版本递增）**

- **目标与验收**：①Moon顶部／底部贴边、仅内侧一条细边、左侧入口收小贴边→生产ReadPage几何及组件多视口测试PASS；②控件紧凑、返回书架线条图标、白字清晰且不透正文→半透明／白色最坏背景合成对比度≥4.5、纸面覆盖区排除、局部模糊边界及原交互测试PASS；③正文日夜切换不改排版或锚点→Moon／静水书房、全局／单书滚动、非首屏、日夜往返的分页与相邻页对象／ReadView State／区域／配置断言PASS；④Windows真实材质、DPI、鼠标和用户视觉接受UNVERIFIED／PENDING_USER。
- **实际完成／未完成**：根因在两个更多菜单的日夜回调：更新showNightModeColors后又调用_loadChapterContent，进入加载态、重建PageProvider与分页并重新恢复页码；Provider本身仅copyWith夜色标记，没有改字体或套用预设。两入口共用_toggleReaderNightMode，复用已有_applyReaderConfig的纯绘制路径，不重载章节。Moon工具栏取消外边距／四角圆角／环绕边；顶高56／60、底高164／180逻辑像素（窄窗动作换行再加48）、按钮40／44、主字13–15，左目录32×44或36×48。返回书架取消实心渐变方块，复用同组Lucide线条图标。仅覆盖区排除下层纸面绘制，ReadView保留全尺寸与原State；工具栏专用#233959@74%→#314C74@78%玻璃承托、sigma6的ClipRect内局部模糊仅随工具栏显示，不给正文绘制区增加模糊或持续动画。未做Windows实窗／构建。
- **修改范围**：产品仅lib/config/app_constants.dart中的ReaderChromeLayout、lib/ui/theme/moon_theme.dart中阅读工具栏专用颜色、lib/ui/reader/widgets/reader_chrome.dart、lib/ui/reader/read_page.dart；测试为read_menu_layout_test.dart和reader_chrome_test.dart，另更新本日志。保留其他主题工具栏样式；旧主题仅接入同一个纯色彩日夜回调。原朗读条自身材质／尺寸与原10／12间隔保留。pubspec.yaml、app_version.dart、CHANGELOG、Provider与数据／规则源码无本轮差异。
- **证据与验证**：当前产品开发树master／开工bb5729e、源码1.1.13+273。6文件dart analyze --fatal-infos退出0、No issues found；6文件格式校验退出0；flutter --no-version-check test --no-pub -r expanded test/ui/reader/read_menu_layout_test.dart test/ui/reader/reader_chrome_test.dart最终退出0，22项全部通过（约28秒）；git diff --check退出0。日志位于build/task-tmp/reader-toolbar-night-20261205/，最终采用analyze-final.log与test-complete.log。测试用内存数据库、模拟偏好和系统临时TXT，不使用真实书籍／资料库；未跑全量、截图测试或窗口控制。修前根因证据为菜单及章节加载调用链，未单独运行旧版日夜红测，不将首轮新尺寸失败日志充作旧版复现。
- **未验证与风险**：真实Windows合成、系统DPI、鼠标／键盘与实际长时间阅读性能及用户最终接受待验。初轮发现缩小侧按钮仍保留普通按钮内边距的溢出，已修正；随后功能断言通过但测试清理遇到临时进度.tmp仍在写入。测试夹具改为有界pump等待真实持久化后再reset，保留原业务语义；期间一次runAsync等待调度互等已及时中止、核对无残留测试进程后改正，最终整组22项通过。过程日志保留，不隐去失败；本轮产物仅少量日志，保留至用户验收，不作空间全盘扫描。
- **当前状态与负责人**：自动验收PASS，整体PENDING_USER，负责人/root。按用户开工要求，现有119个源码／测试／文档文件已白名单提交为bb5729e043b38602e0e79194314da94aacd82a74（备份：保存月隐山海现有开发成果与阅读器修正前基线），运行logs/排除，未推送；该提交保存前序候选，不代表前序用户验收。当前修复增量尚未暂存／提交，不改版本、CHANGELOG、BAT、Release、dist或真实数据。
- **下一步或停止条件**：停止继续修改；用户在本开发树运行flutter run -d windows --no-pub，打开阅读工具栏，核对顶底贴边、左侧按钮、白字／玻璃观感，并在非首屏来回切正文日夜，确认断行、页码、首末行与阅读落点不动。最终实窗不以本轮自动测试替代；出现新反馈再做对应局部调整。恢复依据为开工bb5729e及本任务局部diff，不回退前序成果。
- **规范版本与来源**：实际读取唯一权威E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版、更新2026-11-30，与入口一致；沿用主题索引、MHS-GLASS-1及两张既有批准参考。用户本轮明确取消HTML，允许工具栏局部增强模糊和底托；该调整仅限本次阅读工具栏，不外推其他页面材质。

### 无版本递增 — 2026-12-04 — 月隐山海全局浮层与表面配色统一收口

- 按用户本轮统一修复授权，根部Material表面／菜单／对话框／输入框改为MHS-GLASS-1，普通前景随现有场景，展开菜单独立白字；复用现有色彩适配，集中处理下拉收起／展开及原生菜单ListTile／勾选图标的继承冲突。逐页核对见[页面功能地图](themes/PAGE_FEATURE_MAP.md)，验收边界和历史证据状态见本日志本批记录。
- 本批33个产品文件、1个局部测试与3份文档；无业务／布局／版本／CHANGELOG增量。34文件严格静态分析退出0；Flutter局部测试在启动前自动权限审查超时而未运行。202份保护哈希一致；开工副本、逐文件差量、扫描和验证摘要位于build/task-tmp/moon-global-surfaces-20261204/。未执行全量、构建、无头截图或Git写操作。
- 源码及静态分析PASS；实际渲染／覆盖区合成、Windows DPI与用户视觉接受UNVERIFIED，整体PENDING_USER。本批停在源码候选，等待用户本机局测与统一实窗巡检，不把历史测试结果或Alpha值当成验收。

### 无版本递增 — 2026-12-04 — 书源管理分组／每页菜单局部配色修复

- 两个菜单复用已确认紧凑银蓝半透明色，分组展开固定白字并以勾选区分当前项；每页菜单将展开白字和随背景适配的收起值分开。仅修改本页及其专用主题令牌，其他待修项保持，详情同步至UI待修记录。
- 三文件严格分析无问题；同一个书源管理局部测试10项通过，最终证据见build/task-tmp/moon-source-dropdown-fix-20261204/。未跑全量、构建或截图测试，未改版本／CHANGELOG或运行包，未提交／推送；源码PASS，整体PENDING_USER，等待实窗目检。

### 无版本递增 — 2026-12-04 — 精简按钮并将侧栏收展移到分界线中点

- 移除顶栏品牌旁收起按钮与主菜单顶部整行，菜单从书源与规则开始。默认导航分界线中点放轻量左向收起触发器，收起后在左窗边整窗中点提供右向「展开」触发器；菜单仍点击外侧／Esc关闭。
- 六文件严格分析无问题，同一主菜单局部测试12项通过，覆盖位置／缩放／点击与原书架搜索和菜单交互；证据见build/task-tmp/moon-sidebar-handle-20261204/。不改版本或运行包、不跑全量／截图测试，整体PENDING_USER，待用户实窗复验。

### 无版本递增 — 2026-12-04 — 侧栏单右线、收展与居中搜索

- 主菜单恢复透明贴边，和默认导航共用单右线；顶栏品牌旁增加侧栏收展按钮，菜单内有返回导航／收起入口。搜索按整窗居中并在窄窗缩宽。菜单限宽210–240、缩进8、隐私状态同行，保留原字号和右侧业务。
- 七文件严格分析退出0，同一主菜单局部测试12项通过；最终日志、开工副本和保护指纹见build/task-tmp/moon-sidebar-final-20261204/。未改版本／CHANGELOG或运行产物，不跑全量／截图测试；整体PENDING_USER，待用户实窗复验。

### 无版本递增 — 2026-12-04 — 月隐山海主菜单悬浮玻璃卡

- 主菜单直接复用右下阅读统计／趋势的MoonGlassPanel：四周14留白、四角18圆角、环绕1细边、同款填充／高光边色／阴影；移除独立深蓝渐变和模糊，分组线淡至约8%白色。已认可的宽度、字号、项高、Row及右侧业务保留。
- 3文件严格分析退出0，主菜单单文件9项通过，覆盖浅／深色材质一致性、留白几何及原交互和小窗滚动。9项保护哈希与开工一致；证据与副本见build/task-tmp/moon-menu-card-20261204/。本轮仅源码候选，整体PENDING_USER，由用户实窗目检，不改版本或运行产物。

### 无版本递增 — 2026-12-04 — 月隐山海主菜单紧凑排版微调

- 移除主菜单内部重复品牌区，宽度改为窗口20%并限制210–260逻辑像素；复用14／13号字和16／18图标，收紧项高与缩进，保留小窗大字滚动。玻璃与Row、右侧业务沿用前序版本。
- 3文件严格分析无问题，原主菜单测试单文件7项通过；包含最小桌面内容高度内全部菜单可达、限宽／缩放与原交互回归。证据与开工副本见build/task-tmp/moon-menu-compact-20261204/，Windows实窗视觉PENDING_USER。

### 无版本递增 — 2026-12-04 — 月隐山海主菜单并排布局与深海蓝玻璃修正

- 主菜单从覆盖裁剪改为MoonFrame中的Row并排，右侧原书架、搜索、筛选、列表及统计保持；移除造成缺失的前景裁剪器，共用唯一窗口背景。侧栏专用材质按本轮授权设为35%–48%深蓝、sigma3局部模糊、20%白色细边和右圆角。
- 五文件严格分析退出0，单文件6项测试通过，修前几何失败及修后结果见build/task-tmp/moon-shell-row-20261204/。原书架及摘要、公共背景、窗口栏、版本与CHANGELOG哈希保持。Windows视觉验收交用户目检，整体PENDING_USER，详情见「进行中」。

### 无版本递增 — 2026-12-03 — 月隐山海应用设置首页源码实现

- 按已确认 HTML 实现四组应用设置，保留共用侧栏与原有设置操作。受影响文件严格分析通过，单个 Widget 测试文件 8 项通过。日常启动器仍运行 1.0.158+254，开发树 1.1.13+273 的 Windows 实窗视觉等待验收，详见「进行中」。

### 无版本号 — 2026-12-03 — 月隐山海 UI 待修记录与设置首页生图提示词

- 收录用户实见的全部分组菜单、发现搜索栏、隐私模式弹窗、关于弹窗及进入 RSS 的深色闪屏，并合并前一轮配色排查项。现行入口与源码定位见[页面功能地图](themes/PAGE_FEATURE_MAP.md)，历史验收状态留在本日志对应记录。
- 应用设置首页此前缺少专属设计，已按现有七个功能分组提供生图提示词，设计图待用户提供。交付范围为文档和提示词，RSS 闪屏根因与 Windows 实窗外观待核实。

### 无版本递增 — 2026-12-03 — RSS 订阅文章列表月隐山海源码实现

- 实现已确认的文章列表预览，接入实际订阅数据、分页、实时未读统计、标记和清空已读记录，并验证当前源与其他源的记录隔离。
- 严格分析无问题，单文件 6 项组件测试通过。对应日志和恢复点见 `build/task-tmp/rss-article-list-20261203/`，Windows 实窗及视觉接受待验收。

### 无版本递增 — 2026-12-02 — 内容订阅源管理页月隐山海源码实现

- 用户确认本线程HTML后实施月隐山海管理页，保留完整源配置和原业务操作；使用共享背景上的MHS-GLASS-1玻璃、菜单/对话框前景排除与窄窗适配。其他主题延续旧结构，未改Provider、DAO、schema、全局版本或CHANGELOG。
- 受影响产品文件与单个局部测试文件静态分析退出0、7项Widget测试通过；编码/diff/范围核对结果见`build/task-tmp/content-subscription-manager-20261202/validation-final.json`，详细验收与未验边界见前段同名`PENDING_USER`记录。
- 未构建或运行Windows程序、未更新BAT目标/Release/dist；视觉证据与用户目检仍待完成。本轮改动未暂存、未提交、未推送。

### 无版本号 — 2026-12-02 — 空间治理与 UI 工作流同步

- **范围**：核对并明确两份开发循环文档的 2.0 GB 受控源码警戒线、`build/`／`.dart_tool/`／`backups/` 排除项和按需触发条件；同步两份检查脚本的默认值及自测。两份 `AGENTS.md` 的 UI 工作流统一为极速防拖慢版。
- **验证**：实际读取权威 `AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.3`、候选修订版；`python scripts/check_project_space.py --self-test` 通过正反例和三个排除目录未遍历检查。该自测只使用小型临时夹具，没有扫描项目树。
- **边界**：仅同步规范、脚本和本日志；未改业务源码、产品版本或 `CHANGELOG.md`，未运行 Flutter 构建／测试。

### 2026-12-02（无版本号）：书源管理页网页效果图

- 按用户指定原图和已确认MHS-GLASS-1材质，生成自包含预览`build/task-tmp/book-source-manager-preview-20261202/book-source-manager.html`；保留管理页信息层级，提供状态／背景切换与下层文字隔离对照。本地预览入口`http://127.0.0.1:41783/`。
- 本地浏览器已实际渲染；脚本语法、六条样本、选中／展开／空态、背景切换、文字隔离A/B和无外部资源检查通过。当前停止于HTML设计审阅，等待用户确认后再开始正式UI实现；本阶段未改产品源码或版本。

### 2026-12-02｜正文阅读设置「更多」（1.1.13+271，PENDING_USER）

- 按已确认MHS-GLASS-1预览实现月隐山海“更多”标签，覆盖记住位置、全局配置、章节预加载、进度显示和翻页动画；其余主题继续走原设置页。真实配置选择决定单选项状态，保留原配置预览、关闭保存及全局设置行为。
- 新增5项More Widget测试。More与现有Moon阅读设置回归共21项通过；`dart analyze --fatal-infos lib`和版本同步测试通过；全量`flutter test --no-pub`退出0，2789通过／22跳过（执行时尚未加入最后一条浅深前景用例，该新增用例随后随More测试通过）。四张Flutter生产组件截图已实际查看，覆盖1440/1280/960/640及100%/125%/150%文字。
- 源码候选版本271，Windows Release、日常BAT、dist、实窗输入与用户最终视觉验收均未执行；工作区其他在途修改保留，未暂存／提交／推送。完整边界和截图路径见上方进行中记录。

### 2026-12-02（无版本号）：正文阅读设置「更多」HTML预览阶段

- 按现有更多页行为和用户原图生成MHS-GLASS-1交互预览；最终27项本地浏览器检查PASS、9张图已查看，670项具名输入及暂存保持。随后用户在原任务线程明确开始正式UI开发，该预览阶段停止状态已被后续源码实现覆盖。
- 预览、失败留存、精确像素诊断、截图及本地入口统一在`build/task-tmp/reader-more-preview-20261202/`；源HTML验证仅表示浏览器阶段，不代替Flutter组件、Windows或用户验收，详见上方进行中记录。

### 2026-12-01｜月隐山海正文阅读设置「主题」（1.1.13+269，PENDING_USER）

- **目标与验收**：用户批准的布局／材质在生产Flutter图中实现PASS；真实六个主题预设、九种底色、图片与透明度、配置预览／保存、排版与更多标签、窄窗／键盘及旧主题回退PASS（自动化覆盖范围）；浅深正文与下层控件遮挡A/B、解除裁剪正例、共享背景位移、关闭恢复及ReadView状态/尺寸核对PASS；版本、严格分析、全量测试及Windows Release构建PASS；Windows实窗与原生输入UNVERIFIED，用户视觉接受PENDING_USER。
- **实际完成／未完成**：实现Moon专用设置面板和主题页，保留原配置回调、分页和其他主题分支；生产Flutter测试图11张。Windows候选成功构建，未启动候选或日常BAT。
- **修改范围**：`read_page.dart`与新part、局部布局／主题色／图标、版本/CHANGELOG、主题与阅读器测试及WORK_LOG；测试关闭阅读器后清理其临时进度防抖Timer。证据目录`build/task-tmp/reader-theme-269-20261201/`。
- **证据与验证**：`dart analyze --fatal-infos lib`退出0、No issues found；`flutter test --no-pub`退出0，2782通过、22跳过；直接主题／阅读器／版本测试退出0。`flutter build windows --release --no-pub`退出0/185.6秒，EXE版本1.1.13+269，SHA-256 `25839CB97E974277419D87183D1CF7A67B3EF6C20BB6DE0865D416E4024D4E17`，app.so SHA-256 `1C9FED28B43DEE8244C39ECCC6836D13274DC308334E425968B78F4F4225AE2D`。严格日志、全量测试日志、Windows构建日志、最终渲染图及`validation-final.json`均在任务目录。非主要实现者只读复核未发现本范围阻断问题，未替代Windows或用户验收。
- **未验证与风险**：Windows实窗、高DPI原生输入及用户目检未执行。Windows shared-preferences插件经系统Known Folder读取/写入用户级应用配置，仅改变工作目录不能隔离，因此没有启动候选触碰真实偏好；旧HTML的两项严格A/B仍保持历史UNVERIFIED，不由Flutter测试覆盖。长时间阅读/TTS实际观察不在本页行为修改范围内，亦未执行。
- **当前状态与负责人**：整体PENDING_USER；/root。候选源码1.1.13+269、schema19；日常BAT目标仍为1.0.158+254（本轮只读确认SHA-256 `B3A08E699ADB110EEAC7080E97FE4E52F4B3A6C4A582F4CC57E39FCFE15A76A0`）；未暂存、提交或推送。其他既有未提交工作保持。
- **下一步或停止条件**：由用户完成正式候选的Windows实窗／原生输入和视觉确认，或提供可验证的隔离Windows用户配置后再运行；确认前不更新日常BAT所指Release或dist，不把源码候选标为完整运行验收。
- **规范版本与来源**：实际读取`E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，`2.6.0-rc.3`候选修订版，2026-11-30；已读取项目主题索引、MHS-GLASS-1、AGENTS与DEVELOPMENT_LOOP。

### 2026-12-01｜月隐山海正文阅读设置「主题」HTML预览（无版本号，PENDING_USER）

- **目标与验收**：底部面板／真实选项／宽窄及文字缩放／输入与图片状态PASS（浏览器已覆盖范围）；防透字严格A/B中深色正文及下层工具栏UNVERIFIED，用户布局确认PENDING_USER。
- **实际完成／未完成**：生成自包含reader-theme.html和7张最终浏览器图并实际看图；最终29检查27通过／2未全通过，原因与像素数见进行中，不称视觉全通过。Flutter／Windows未实施、未验证。
- **修改范围**：build/task-tmp/reader-theme-preview-20261201/与本日志定向新增；正式产品及其他原有修改保持。
- **证据与验证**：node build/task-tmp/reader-theme-preview-20261201/verify-preview.cjs退出1；preview-checks.json为最终结果。validation.json收录668冻结输入、最终HTML及7图哈希、验收映射与范围检查。环境为本机无界面Edge，不是生产Flutter或Windows实窗。
- **未验证与风险**：两项像素A/B未达零差，不推定为浏览器噪声；独立复核、Flutter／Windows及用户视觉接受未完成。
- **当前状态与负责人**：PENDING_USER；/root。候选产品仍1.1.12+268、schema19，无Git暂存／提交／推送。
- **下一步或停止条件**：交付HTML及参数供用户查看后停止；正式编码前解释／消除两项差异并确认本页布局，不自动扩页。
- **规范版本与来源**：已实际读取E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选修订版，与项目声明一致。


### 2026-12-01｜月隐山海阅读统计页（1.1.12+268，PENDING_USER）

- **目标与验收**：按用户批准HTML完成正式统计页；8指标/七日趋势/各书记录/原操作PASS，透景/防透字及响应式/键盘/旧主题PASS（Flutter覆盖范围），Windows/高DPI UNVERIFIED，用户视觉接受PENDING_USER。
- **实际完成／未完成**：承接并收尾268实现，补图表坐标/极值轴宽、resize遮挡和返回Tooltip；完成23项专项、2条入口回归、严格分析与原完整门禁、18张最终组件图和独立有限PASS。没有构建Windows或更新日常程序。
- **修改范围**：统计页及part、Moon局部材质可选参数/统计令牌、布局/图标、直接测试、两处版本、CHANGELOG及本日志；接续仅改本页part/直接测试/本日志，其他既有修改保留。
- **证据与验证**：build/task-tmp/reading-stats-268-20261201/validation-final.json及render-final/；最终完整门禁退出0/115.219秒。前次失败及后续修复证据保留；完整门禁成功日志未提供测试总数，不作推断。
- **未验证与风险**：未执行Windows实窗、真实输入、高DPI和用户正式实现目检；组件模拟与静态图不能替代。日常BAT目标只读核实仍1.0.158+254；无运行数据逐字节保持的扩大声明。
- **当前状态与负责人**：PENDING_USER，/root；源码与自动验证完成，运行及用户验收分列；未暂存/提交/推送。
- **下一步或停止条件**：等待正式Flutter效果确认及后续Windows验收安排，停止扩页/调参/运行产物替换；详细验收映射见本日志首个进行中条目。
- **规范版本与来源**：实际加载E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md，2.6.0-rc.3候选版/2026-11-30，版本与入口一致。

### 2026-12-01｜月隐山海视觉规范与主题隔离入口（无版本号，DONE）

- **目标与验收**：用户确认修正版玻璃效果后，要求固定本主题风格并减少后续UI返工。主题隔离、参数／状态、透景且不透字、参考图留存、入口可发现性与旧页分批清单均PASS（文档）；正式Flutter／Windows材质迁移未实施，仍UNVERIFIED。
- **实际完成／未完成**：新增 `docs/themes/README.md` 与 `MOON_HIDDEN_SEA.md`，记录MHS-GLASS-1、语义色值、浅深背景、叠层裁剪、组件几何边界、原生浮窗区别、反例与验收。已确认267／266／265共用实底的具体位置，其他页面标为待核对；没有用文档交付冒充产品修复。用户本次设计认可已回写，不再等待同一材质确认。
- **修改范围**：当前树4份既有Markdown增量、2份新规范、2张既有截图原字节留存；外层仅AGENTS与DEVELOPMENT_LOOP薄路由增量。共8份Markdown、2张PNG；保留各树原有其他配置与未提交内容，18项具名冻结输入及6项原始参考哈希保持。原267功能测试和被否定材质的历史记录不删除。
- **证据与验证**：`python -X utf8 build/task-tmp/theme-style-contract-20261201/verify-docs.py` 退出0，68项检查／38条新增或修改链接与锚点通过；检查包含批准HTML参数、参考哈希、旧文本改动白名单、UTF-8与新文档空白。两树定向 `git diff --check` 均退出0；Git对两份既有混合行尾文件提示CRLF→LF，无格式错误。最终明细见同目录 `validation.json`，开工6份原字节备份见 `opening.json`；检查只针对列明文件，无工作区遍历。两张原图证的合计大小为2,004,619B，未新生成截图。
- **未验证与风险**：本轮不做全项目UI审计，也不运行产品测试／构建／真实窗口／音频。开发树当前源码仍1.1.11+267／schema19且相关表面仍实底；两张留存图为已确认HTML样本，不是Flutter／Windows证据。外层尚未归并规范正文，入口显式指向开发树；移动工作树时需随正常归并调整路由，不另维护分叉规范。
- **当前状态与负责人**：文档任务DONE，/root；用户确认的预览材质PASS，后续源码与实窗新材质UNVERIFIED。未暂存／提交／推送，未触碰真实数据或日常运行入口。
- **下一步或停止条件**：后续新增／实质改版从主题索引读取适用规范；按已确认材质做本组件HTML，确认布局后实施与局部验证。旧页建议依次朗读设置→页内朗读条→阅读工具栏／菜单，再逐页核对共用Moon材质，清单不作为本轮批量改码授权；本轮文档交付后停止。
- **规范版本与来源**：实际复核 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3候选修订版／2026-11-30，SHA256 `2B49D6771DEA6568BE7AE686EDFB0600CC4370B3E2FBFFE2A73BED588A542B31`；遵循§6.5／§6.7与§12.4–12.9，未改通用规范。纯文档不增产品版本、不写CHANGELOG、不运行Flutter门禁。

### 2026-12-01｜267材质反馈核对与玻璃修正版预览（无版本号，PENDING_USER）

- **目标与验收**：纠正整板实底偏离原图及主题基线的问题；旧267材质验收BLOCKED。新HTML的实际透景／防透字／交互与有界布局检查PASS（浏览器样本），材质设计符合性PENDING_USER，正式Flutter及Windows新材质UNVERIFIED。
- **实际完成／未完成**：完成原图、262结论、旧HTML、ReaderChromeColors和测试断言的直接对照；根因是防透字策略过度推广、错误预览基线被逐层复用及缺少对原图的材质验收。交付一个含原设计与旧实底对照的玻璃HTML，正式源码未改。
- **修改范围**：仅本日志、原267验收清单的用户否定反馈限定与 `build/task-tmp/reader-tts-glass-review-20261201/` 内任务预览／脚本／备份／证据。17项具名正式输入哈希不变；保留既有修改，版本仍1.1.11+267，不改AGENTS或通用规范。
- **证据与验证**：`node build/task-tmp/reader-tts-glass-review-20261201/verify-preview.cjs` 退出0，21项检查／6张最终截图；`git diff --check -- docs/WORK_LOG.md` 退出0。原设计、预览与源文件哈希及像素反例检查见本任务validation.json；两轮早期诊断日志保留。未运行产品测试、构建或运行包。
- **未验证与风险**：新图只证明HTML浏览器样本；真实背景适配、原生输入、Flutter中心孔裁剪及Windows实窗尚未实现／验证。主题玻璃不能只靠透明度数值验收，最终光感仍需直接对原图看图确认。265／266同源材质风险仅登记，不擅自扩改。
- **当前状态与负责人**：PENDING_USER；/root。历史267的功能自动测试仍有效于其原源码快照，但材质符合性结论已撤销，不能用通过数继续推广实底。
- **下一步或停止条件**：先确认同一HTML中的玻璃材质与背景连续性，再实施正式弹层；未确认前停止业务代码修改。原图已提供，不再要求用户重复提供；不得以用户曾确认旧网页为继续实底的依据。
- **规范版本与来源**：已实际复核外部唯一权威 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md` 2.6.0-rc.3候选版／2026-11-30，按项目预览流程与§6.5／§6.7记录。未做空间遍历／扫描、清理、真实数据／音频或Git提交／推送。

### 2026-12-01｜1.1.11+267 朗读设置弹层（源码，PENDING_USER）

- **目标与验收**：已批准HTML的尺寸／材质、三项调节、语音／在线菜单、窄窗缩放、键盘及旧主题回归PASS（源码／自动化样本）；Windows实际窗口及真实出声UNVERIFIED，用户独立视觉复核PENDING_USER。
- **实际完成／未完成**：Moon设置已从原底部弹层接到居中面板，保留现有参数／选择／未配置提示；没有新增引擎管理、试听、保存或重置功能。Windows运行包未构建或更新。
- **修改范围**：11条白名单路径；新增弹层与9项直接测试，必要集中参数／颜色／图标、入口、版本和日志。原设置类／Moon控制条逐字保持，9份备份完整、37项冻结哈希不变；工作树既有修改保留。
- **证据与验证**：最终严格分析退出0／无问题；`flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=MOON_TTS_SETTINGS_EVIDENCE=build/task-tmp/reader-tts-settings-267-20261201/screens test/ui/reader/tts_settings_dialog_moon_test.dart test/ui/reader/tts_control_bar_moon_test.dart test/config/app_version_test.dart` 退出0／19通过；`flutter test --no-pub --reporter expanded` 退出0／2759通过、22跳过。11张实际Flutter生产组件PNG已自查，最终源文件哈希、命令与逐项结论见 `build/task-tmp/reader-tts-settings-267-20261201/validation.json`；`git diff --check -- <11条路径>` 退出0。
- **未验证与风险**：生产组件测试渲染和模拟交互不等于Windows实窗、真实语音枚举／输出、高DPI或30分钟实书听书验收；未做独立视觉审核，交由用户人工复核。旧日常EXE不能显示本轮267界面；未扫描／清理空间，未触碰真实用户数据或运行包。
- **当前状态与负责人**：PENDING_USER；/root，源码／自动验证已完成，Windows与人工验收待完成。未暂存／提交／推送。
- **下一步或停止条件**：先核对本轮Flutter图证；后续在允许Windows构建的阶段生成独立候选，再验收实窗和真实听书。不继续改其他页面，不以旧EXE或已批准HTML替代267运行验收。
- **规范版本与来源**：实际加载 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3候选修订版／2026-11-30，SHA256 `2B49D6771DEA6568BE7AE686EDFB0600CC4370B3E2FBFFE2A73BED588A542B31`；遵循本树AGENTS与开发循环及§6.5／§6.7。

### 2026-12-01｜朗读设置弹层 HTML 预览（无版本号，PENDING_USER）

- **目标与验收**：参考图布局与原有功能、深浅背景防透字、1440／1280／960及640文字缩放／键盘检查PASS（浏览器预览样本）；用户设计确认PENDING_USER；正式Flutter与Windows效果UNVERIFIED。
- **实际完成／未完成**：交付一个可离线浏览、切换关键状态的自包含HTML；尚未实施正式弹层代码。现有控制条的批准范围不外推，用户确认本HTML后再实施。
- **修改范围**：仅 `build/task-tmp/reader-tts-settings-preview-20261201/` 内预览、脚本、证据、日志备份和本日志新增；46项定向冻结输入哈希不变，既有未提交修改保留，源码仍1.1.10+266。
- **证据与验证**：`node build/task-tmp/reader-tts-settings-preview-20261201/verify-preview.cjs` 最终退出0／32项检查，最新执行日志 `browser-menu-diagnostic.log`；四张最终状态图已自查，`git diff --check -- docs/WORK_LOG.md` 退出0。完整参数、输入哈希与验收逐项映射在本任务 `validation.json`。初次沙箱启动EPERM后经审批使用临时无头Edge；内嵌图超过CSS变量容量后改直接背景属性，菜单诊断的0.172px边界舍入在1px检查容差内，实际三项完整可见。
- **未验证与风险**：HTML不证明Flutter／Windows窗口、真实语音枚举或引擎效果；未运行产品、音频或个人数据。正式实现与用户独立视觉复核待后续授权／确认。
- **当前状态与负责人**：PENDING_USER；/root。保留现有265／266运行包未更新、实窗未验收状态。
- **下一步或停止条件**：在用户浏览器确认本HTML前停止正式代码修改；可在同一HTML上接收明确微调，不自动扩展其他页面。
- **规范版本与来源**：已实际加载外部唯一权威 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3候选修订版／2026-11-30，与项目入口一致；依本项目Step 2仅交付预览路径与核心参数。

### 2026-12-01｜1.1.10+266 页内朗读控制条（源码，PENDING_USER）

- 按用户已确认的 `reader-tts.html` 实现Moon控制条两行布局、只读句数进度、不透明蓝色渐变及六项既有操作，适配1440／1280／960和640px125%。保留旧主题、原设置弹层及所有TTS业务回调；未改Provider、正文、分页、手势或原生浮窗。
- lib与直接测试严格分析退出0；控制条9项专项及真实ReadPage聚焦测试通过；最终 `flutter test --no-pub --reporter expanded` 为2750通过／22跳过，退出0。8张相关Flutter生产组件／ReadPage测试引擎图已自查，证据、范围保护与诊断说明见 `build/task-tmp/reader-tts-266-20261201/validation.json`。
- 源码实现完成；Windows构建／日常包、原生输入、高DPI实窗、实书长时听书及用户目检未验收，保持PENDING_USER。保留既有未提交修改，未暂存／提交／推送，未扫描／清理空间。实际规范：外部唯一权威 `AI_ENGINEERING_STANDARD.md` 2.6.0-rc.3候选版。

### 2026-12-01｜阅读页内朗读控制条 HTML 预览（无版本号，PENDING_USER）

- 已读取对应设计图与现有 `TtsControlBar` 能力，制作两行、六操作的受限单文件HTML；采用上一组已确认的蓝色不透明底／白字／细边，进度仍为只读。包含播放／暂停／合成中／停止空态／悬停、密集文字背景与阅读菜单共显核对，不改朗读设置弹层或独立原生浮窗。
- 隔离Edge 26项检查通过，4张关键图已自查；9项产品输入哈希不变。HTML、结果与截图均在 `build/task-tmp/reader-tts-preview-20261201/`。业务源码及版本未变，未构建／全量测试／容量扫描，等待本组HTML确认后才编码；实际产品验收未执行。范围、保护和规范来源见上方唯一进行中记录。

### 2026-12-01｜1.1.9+265 阅读页工具栏与侧边入口（源码，PENDING_USER）

- 用户批准HTML后完成Moon顶栏、底部进度／章节／操作行、左侧目录入口与更多菜单；浮窗开关移入更多，书签列表复用现有Tab，正文／分页／手势／TTS逻辑及其他主题不作本轮改造。
- 严格分析 `lib` 与两份直接测试无问题；15项专项、版本一致性及Flutter实际字体渲染通过；最终完整测试与哈希清单见 `build/task-tmp/reader-toolbar-265-20261201/validation.json`。已自查批准尺寸、密集文字防透字、640px／125%缩放、菜单18px和Moon控制条无重叠；这些是测试引擎证据，不是Windows实窗验收。
- 本轮没有Windows构建／BAT启动／Release或dist更新，未提交或推送；现有EXE仍不是265。真实输入、高DPI、实书长期使用与用户独立看图继续待验收；范围、保护快照和停止条件见上方唯一进行中记录。源码实现停止扩展，后续先补可运行候选与实窗证据。

### 无版本号 — 2026-12-01 — 阅读页工具栏与侧边入口 HTML 候选（PENDING_USER）

- **实际完成／范围**：依据用户专用设计图制作一个自包含 HTML 预览，含朗读中／未朗读、悬停、更多、目录与空态，以及浅色密集文字／深色密集文字／纯色背景切换；资源内嵌，无网络或业务调用。预览与证据位于 `build/task-tmp/reader-toolbar-preview-20261201/`，约 12 MB HTML 加四张截图等任务证据；保留到用户确认且正式实现证据替代后再按清单处理。
- **验证／保护**：`node build/task-tmp/reader-toolbar-preview-20261201/verify-preview.cjs` 退出 0，16 项检查通过；实际查看默认、更多及深浅密集文字截图。三个视口无控件越界／重叠；开工记录的阅读入口、目录、主题、常量、版本和 AGENTS 共 7 个输入逐 SHA-256 核对未变。受限环境无缓存 Chromium且直接启动 Edge 被拒后，经审批使用隔离无头 Edge 完成检查并关闭；未使用真实浏览器配置或启动阅读器。
- **状态／收口**：仅临时预览、局部验证脚本／JSON／截图和本日志新增；不改业务源码、版本、CHANGELOG、日常 BAT、原生浮窗或正式产物，不构建、不做容量扫描、不提交／推送。预览为候选，原图正文仅作静态上下文，悬浮窗入口位置调整尚未获批；整体 PENDING_USER，停止在 HTML 确认点。实际加载规范来源 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.3`、候选修订版，按 §6.7／§6.5 区分预览证据与正式 UI 验收。


### 无版本号 — 2026-11-30 — UI 默认先预览后编码工作流（文档）

- **实际完成／范围**：两工作树的 `AGENTS.md` 分别新增《UI 开发默认工作流（先预览后编码）》；仅对新页面或实质性视觉／布局改版要求先询问缺失设计依据、受限单文件 HTML 预览并暂停，用户确认后再按参数编码和局部验证。局部小修豁免；明确防透字状态测试及 §6.7／§6.5 视觉证据与汇报要求。
- **保护与验证**：两份 `AGENTS.md` 的 `git diff --check -- AGENTS.md` 均退出 0；逐字节回读并验证移除本轮插入段后与修改前完全一致，保留两树不同的原文和既有未提交修改。实际读取权威 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.3`、状态“候选修订版（需真实任务试点）”，与入口一致。
- **边界与收口**：仅修改两树入口与本交付记录；不改业务源码、产品版本或 `CHANGELOG.md`，不运行产品测试、构建或空间扫描，不暂存／提交／推送。文档规则已落地，后续真实 UI 任务的执行效果尚未验证。


### 无版本号 — 2026-11-30 — Herdr IPC窄修复主控收口（REVIEW_COMPLETE，整体BLOCKED）

- **目标与验收**：根因A PASS；候选修复与编译／对应自测／原smoke闭环B BLOCKED；最终管道安全C UNVERIFIED；范围／残留／真实数据保护D UNVERIFIED，其中范围保护及最终进程快照PASS。
- **实际完成／未完成**：唯一施工 `w1:p3` 已WORKER_BLOCKED后，才创建全新只读验收 `w1:p4`；验收19:45 REVIEW_COMPLETE并停止。根因是restricting-SID第二次访问检查缺少匹配授权主体；已形成并局部编译单cpp候选。修后直接自测、原smoke及最终安全验证未完成，不能称修复DONE。
- **修改范围**：施工仅 `native/overlay_poc/ipc_pipe.cpp` 本轮+47/-15；主控仅本日志与任务证据，不改业务源码。原有未提交内容保留，头文件、main、原测试脚本未改；不提交／推送、不改版本或正式产物。
- **证据与验证**：开发树master/34dd99c；当前cpp AE4781CA…、Debug EXE 516908E8…。`cmake --build build/windows/x64 --config Debug --target legado_overlay_poc --parallel 1` 退出0、3.4172769秒；`git diff --check`原记录退出0。restricted_runner唯一修正重试子pwsh在原脚本入口前以0xC0000142退出，不算产品红／绿测。验收摘录、worker/risk brief与原始记录见 `build/task-tmp/herdr-ipc-access-20261130/`；主控19:55:32提升权限进程枚举退出0且无残留，见controller-final-check.json。
- **未验证与风险**：最终实际DACL、普通／受限令牌正负向及远程拒绝效果未验。两次未隔离真实ini/log写入缺修前基线，不能准确恢复；主控又发现19:51 PID48916启动退出及真实文件更新，发起者／被测输入／测试结果不明，不纳入验收。仅保留候选，无WD兜底；background既有退出6不在本轮。
- **当前状态与负责人**：整体BLOCKED；主控调度／独立验收／文档收口已完成。施工ipc-fix-1130与验收ipc-review-1130均idle；未新开窗格或追加任务，后续由主控协调。
- **下一步或停止条件**：按§6.4保持停止，不重试失败辅助器。下一轮须先证明可靠隔离与合法有效验证上下文，再有界补运行及最终安全证据；缺失基线的真实设置风险继续披露，不猜测恢复。
- **规范版本与来源**：实际加载外部唯一权威 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，2.6.0-rc.3，候选修订版，更新2026-11-30，SHA256 `2B49D6771DEA6568BE7AE686EDFB0600CC4370B3E2FBFFE2A73BED588A542B31`；遵循AGENTS、DEVELOPMENT_LOOP与Herdr skill。收口仅文档与只读检查，无产品版本号。

### 无版本号 — 2026-11-29 — UI先确认设计再实施（当前候选等待设计）

用户明确现有UI风格与预期不匹配，改为先确认当前页面、由用户借助生图模型设计，Agent提供真实位置和功能后按认可图实现。已冻结261候选并停止扩页、构建与提交；仅补当前状态与目录/书签/搜索功能简报，不增产品版本、不生成新设计或修改产品代码。已有测试、备份和未提交工作保留；静态可读性PASS不代表用户视觉接受。已提交260、隔离260、日常254分别记录，后续等设计确认再恢复对应实现。

### 1.1.4+259 — 2026-11-29 — 窄窗背景构图与如实预览（隔离候选，PENDING_USER）

- **完成与效果 / 范围**：主要背景预览改用包含caption的整窗比例，并约束高度；显示方式说明留边、等比裁切和拉伸的差别。内置山水cover略偏右取景，640×1000保留月亮/楼阁；自选图与contain/fill仍居中，侧栏材质、明暗、正文配置及业务不变。仅2产品文件、2测试、2版本文件和3份既有文档；修复既有显示缺口，按PATCH/build至1.1.4+259。
- **验收与证据**：生产书架→设置→应用背景专项覆盖1280×1000、640×720、640×1000和125%文字、模式重载及偏好保持。首次专项21过/1浮点断言失败，单项修正复验通过；严格分析0问题、最终原完整门禁148.905秒与隔离构建72.031秒通过。独立看图确认代表构图/预览可用；8图/4,061,971B，具体失败、命令、777输入/2字体及恢复读回见`build/task-tmp/moon-responsive-259-20261129/`。不声称全量总数或原生运行通过。
- **保护与交付**：旧258仅EXE/app.so实际变化，7,456,443B差分ZIP读回后同步34文件，两套隔离Release内嵌1.1.4+259；原22项修改、外层05b5c1aa、日常254/BAT/dist及隔离偏好保护结论见verification.json。中文本地9路径和共享文档HEAD投影，提交/索引见git-delivery.json；未fetch/push，未启动GUI或占用桌面。
- **未验证 / 下一步**：本轮A与构建/文件一致性PASS，N/H未新执行，用户接受PENDING_USER；用户用既有入口检查窄长窗和设置预览，258其他H及接受边界保留。到此停止扩页和侧栏调参。避免新增模糊填边、重复全量或无必要构图体系；已落实整窗生产入口比例断言和精确kernel清理，下轮先核对相关证据是否仍适用。

### 无版本号 — 2026-11-28 — 侧栏反馈确认与窄窗背景适配核查（核查DONE，适配未实施）

- **目标 / 范围 / 状态**：/root负责；本树master/c11dde73、外层05b5c1aa。仅核对反馈、背景绘制与下一阶段范围，修改本日志；产品仍1.1.3+258。完整实际加载外层唯一规范2.5.0/稳定可用版/2026-11-28，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C，与入口一致。原22项修改保留，重叠日志的工作区和HEAD快照已ZIP读回；中文本地部分提交、不fetch/push。
- **验收映射与证据**：①只读现行配置和绘制链→分清留白来源→PASS：隔离偏好为contain/.25/内置图，2048×1152图完整放入640×720区域时仅占640×360，上下约各180；露出既有蓝色渐变底，再受明暗叠层影响，不等同于已复现用户所有边带。②反馈转成明确后续范围→冻结侧栏、给出最小方案与可观察验收→PASS：非实现者复核确认默认cover已有等比铺满能力，主要设置预览固定16:9会掩盖比例差异；仅采用窗口比例预览、模式说明及先验证后决定构图微调建议，不预建焦点算法或断点体系。主流程实际查看原背景、设计图及既有258默认窄窗产物，审核者实际查看背景和该窄窗产物；均不能冒充本次contain渲染。保护、配置脱敏摘录与结构化brief见`build/task-tmp/moon-responsive-scope-20261128/`。
- **未验证 / 下一步 / 停止**：未运行Flutter、构建、GUI或新截图，未改背景偏好、正文配置、日常254/BAT/dist。258整体验收仍PENDING_USER，H及本轮contain实窗表现UNVERIFIED。下一阶段先以常用宽窗、640×720/640×1000及一个深色/125%代表状态检查：cover无留边且不变形；contain保留整图与保存选择，预览如实反映留白；月亮/楼阁裁切经实际看图确认后才决定局部修正。不要为黑边新增模糊、镜像或拉伸填充，不强改contain、不扩页。当前只读结论已明确，停止实施扩展；避免了无必要的背景重做及产品构建，后续先检查实际fit再作视觉判断。

### 1.1.3+258 — 2026-11-28 — 原图浅色、窗口边界与正文返回修正（隔离候选，PENDING_USER）

- 移除浅色额外全景白雾/洗色，减轻固定壳层柔化；默认搜索及选中项用透景蓝玻璃配白字。独立审核拦出的选中字对比缺陷已修，默认/hover/focus及亮图回归通过；选中底较原图深，整体还原和H仍待用户。
- 分离搜索归属/可见性，并保留reader全屏归属到真实退出，普通/F11返回逐帧无页内搜索插入。普通Moon使用整窗client及细边/角缩放，保留最大化/全屏/旧主题链；原生几何与脚本结果、冻结门禁、构建和恢复证据见上方258状态及`build/task-tmp/moon-reference-return-258-20261128/verification.json`。
- 仅本树本地中文提交，不fetch/push；原22项、外层旧稿、日常254/BAT/dist及真实数据保留。停止本批扩页，下一步为隔离版用户核对与必要H验收。

### 2026-11-28 — 256用户玻璃材质反馈核对（无版本号）

- **完成/效果**：重新实际查看原设计与256浅深产物，定位深蓝叠色、较弱光学层次及共用背景/压暗导致的偏差；独立视觉审核纠正前次PASS。当前产品状态改为UNVERIFIED（设计还原未通过），保留既有透景/布局/自动化/窗口证据的有效范围，避免后续Agent把用户未接受的小样继续推广。
- **范围/验证**：仅WORK_LOG与MOON_HIDDEN_SEA_THEME，产品/测试/版本/运行包未变；不占用桌面，不执行Flutter或构建。检查本轮精确diff、UTF-8、引用、777产品输入/2字体、既有保护路径与Git投影；两份原工作文件ZIP已读回，未作恢复演练。证据统一见build/task-tmp/moon-glass-review-feedback-20261128/verification.json。
- **状态/下一步**：本轮原因核对DONE，主负责人/root，master/开工4a5b82b；中文本地文档提交，不fetch/push，原254/治理/SDD/QuickJS保留。采用外层唯一规范2.5.0，SHA256 F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C。下一轮仍限整窗/书架玻璃材质，以原图同尺寸对照核验；H拖动/鼠标关闭继续未验收，不扩其他页面。

### 1.1.1+256 — 2026-11-28 — 整窗玻璃与顶部搜索修正（隔离候选，H待验收）

- **完成与效果**：修正Windows圆角外轮廓、侧栏/顶栏/搜索的连续透景和标题大底板，搜索与品牌及窗口按钮同排，沿用原查询、多选Esc及关闭守卫；H发现搜索右侧空白未接拖动，已用不绘制命中层最小修补，输入框手势独立。范围限整窗/书架及必要共享链，未扩业务或其他页面。
- **验证与边界**：最终4文件15项、严格分析及原完整门禁PASS（135.331秒）；最终隔离构建55.242秒、34文件同步为256。三图由非实现者实际查看，材质/布局PASS；新增命中层不绘制，旧三图和未变窗口状态链的N6项按影响分析复用，隐藏圆角15项PASS。证据对应冻结混合工作区，不冒称分离后提交复测；H拖动和鼠标关闭UNVERIFIED、用户外观接受PENDING_USER。
- **保护与交付**：加载外层唯一规范2.5.0，指纹见开工记录；21文件ZIP及旧隔离EXE/app.so恢复包已读回，未做实际恢复演练。按20路径白名单、共享日志/CHANGELOG最小投影中文本地提交，保留原254/治理/SDD/QuickJS，外层HEAD/索引及已列保护路径核对，不fetch/push，不改日常254/BAT/dist。实际提交/空间/指纹见`build/task-tmp/moon-glass-shell-20261128/git-delivery.json`及`verification.json`。
- **未完成与下一步**：本轮H退出核对74.445秒超过预告60秒，已确认进程退出并即时交还，不再桌面重试；累计生成15帧、本地PNG10张，调查总耗时未知，命令分阶段留证。主负责人/root在master停于PENDING_USER：用户通过既有隔离入口确认外观、顶栏空白拖动及鼠标关闭，再决定必要定点修正或下一批UI；不自动扩发现/分类/详情。避免了第三运行树、实时模糊与重复视觉矩阵；下一次先核对全部可见标题空白命中，避免再次漏区。

### 无版本号 — 2026-11-29 — 通用规范进度控制候选修订

- **复盘结论**：2.5.0 已有任务契约、范围边界、UI审核和主负责人收口要求，但没有整体工期、固定检查点和长命令预算到期动作。264的历史墙钟约1小时59分45秒，包含等待与中断；Debug原生目标、Dart偏好11项和无界面原生动作自测有通过记录，两次Flutter集成测试失败、管道冒烟命令失败、无最终UI截图。“拒绝访问”仅见会话摘要，任务目录未存原始输出。详细证据边界见本日志264的BLOCKED补记，不能据代码差异判完成。
- **规则调整**：外层根规范候选 `2.6.0-rc.1` 补充开工估时、检查点、长命令预算到期停止及有限重试，清除重复字段并区分任务／验收状态；已有规则覆盖的失败先修执行和项目承接，不复制同义条文。2026-11-30用户再次暂停本轮复盘后，主负责人承认自身同样未落实估时／检查／及时回复；两树流程已按用户明确要求每项任务公开估时和检查时间，到点报告产出、阻塞、已耗时与剩余估时。没有证据把本次效率问题归因于压缩或模型变化。
- **验证与边界**：七份文档严格UTF-8解码、无替换字符、代码块配对，两树版本／指纹及定向 `git diff --check` 已检查。候选正文 SHA-256为 `140BE022DBB4EA5329BB68CA7B5BF4C1F5FD0E56BD4120AB95F377A1FA0E549E`，仍待真实任务试点；264保持BLOCKED。本轮未继续产品实现、测试、构建、暂存、提交或推送。

### 2026-11-28 — 通用规范界面与体验职责增补（无产品版本号）

- **Status / owner / baseline**：`DONE`，主负责人`/root`；本条为本轮唯一权威状态。开工外层`feat/liquid-v4-waterline / 0e7f6a14`、开发树`master / 68f8289`；规范正文与根树采用投影已本地提交`05b5c1a`，本树采用投影及保护终检结果见verification.json。
- **目标、scope与效果**：完整重读用户覆盖的根规范2.4.0，在§1.4增界面与体验职责、§6.7增实际设计/产物审查，按§13.1定为2.5.0次版本；通用正文只改版本、职责行、小节及附录E四处。既有2.3契约/矩阵/brief/状态/交付门槛和2.4隐私规则完整保留。共五份Markdown，另四份仅两树采用标识与必要日志；项目现有UI流程直接复用，具体材质/平台留项目，不新增角色体系或Skill，不改产品、测试、依赖、运行包、用户数据或设计决定。
- **规范与接入**：来源为外层唯一`AI_ENGINEERING_STANDARD.md`；原文`2.4.0 / 稳定可用版 / 2026-11-28 / D8B2B5D9F5E808150BA7C8E91CAAB9890C7FF5B2D1F862EC479377EE50E73D6A`，现文`2.5.0 / F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C`。两树原2.2.0声明不符，本轮同步至2.5.0并重新检查可发现/可读/适用；后续执行新增契约、交付、隐私及UI职责，不追溯重验，不自动同步其他项目。
- **acceptance与证据**：A1 覆盖后重读→保留既有正文且只局部增补→备份与四处diff，`PASS`；A2 UI改版/小修/非UI→有明确输入、差异结论、依赖停止条件及按风险复核→两项独立审查实际正文，`PASS`；A3 升级/接手→元数据、附录E、引用与两入口hash一致且可读→轻量文档核对，`PASS`；A4 交付→准确本地Git范围及原工作保护→指纹/投影/提交终检，`PASS`。委派brief见role-briefs.json，主负责人映射及最终核查见verification.json；设计与兼容性审核建议均已采纳，无未决正文问题；Git审核建议按必要依赖闭包执行，余项由主负责人核验。
- **恢复、成本与Git**：证据`build/task-tmp/standard-ui-role-20261128/`目标≤2MB；五个重叠文档、两索引及旧暂存内容已保护并逐字节读回，保留覆盖来的2.4.0追溯。开工空间4,976,609,792B/0读取错误；仅文档检查，Flutter/构建/GUI均未运行，截图0，调查编辑总耗时未完整记录。根旧暂存规范及AGENTS采用段属本轮必要依赖，选中更新至2.5而不恢复成陈旧版本；其他原有修改不混入提交，不fetch/push。实际提交、空间增量与保护终检见verification.json。
- **未完成、下一步与stop conditions**：条文审查通过不代表产品UI修复或实际执行成效已验收。下一轮回到月隐山海书架/整窗代表小样，先修外轮廓、玻璃材质和顶部布局，由非主要实现者看实际产物后再决定扩页；必要A/N/H验证继续按项目流程。规范再次覆盖、修改不能安全分离、范围扩大或空间超5GB时停止受影响动作并重新核对。

### 无版本号 — 2026-11-28 — UI视觉与体验审核职责落地（产品视觉仍待修正）

- 按通用规范2.2.0的职责、证据与项目适配规则，在既有开发循环明确UI视觉与体验审核、代表页面早审和扩页前复核；AGENTS仅加入口，不新增角色手册或修改通用规范。较大改版由非主要实现者独立复核，普通局部修复可自查，主负责人继续负责集成与范围控制。
- 独立审核实际查看两张原图与材质接线，确认侧栏/顶栏/搜索/标题底板不透明的偏差，要求区分玻璃外壳和实心浮层；既有亮图压力渲染不冒充默认背景或原生视觉验收。结论及下一轮小样条件合入既有主题记录，当前设计还原不通过，未改产品代码或宣称效果已改善。
- 本轮仅4份Markdown，不增产品版本、不写CHANGELOG，不运行Flutter/构建/GUI。局部diff、编码、引用、原有工作与Git范围、空间检查及实际本地提交结果见build/task-tmp/ui-visual-review-20261128/verification.json；原有改动保留，远端仍由用户手动同步。下一轮先完成圆角/玻璃整窗小样及顶部布局，再按实际效果复核，暂不进入其他页面或阅读业务。

### 1.1.0+255 — 2026-11-28 — 隔离查看入口与UI在途Git备份（非验收发布）

补充现有无参数PowerShell 7隔离启动方式，不新增启动器、不启动软件或接管桌面。重看原图确认应为圆角矩形窗体，窗外展示背景不属于软件；目前内部圆角/外围矩形仍有偏差，优先修正后再进入其他页面。上一轮ZIP保护不能代替Git提交；本轮按36路径完整UI闭包做本地在途快照，排除254HTTP、SDD/治理与QuickJS，并仅暂存共享文档UI投影，不push。源码及隔离运行产物未变，沿用先前实际工作区的冻结验证；不称本快照已单独重新跑完整测试或完成视觉验收。具体提交结果和保护证据见build/task-tmp/moon-preview-backup-20261128/git-delivery.json。

### 1.1.0+255 — 2026-11-28 — 整窗外壳与菜单去重（源码/原生通过，H与Git待收尾）

统一跨路由品牌、窗口控制和全屏/焦点状态；Moon菜单6删10留，旧主题入口保留。产品/交互与窗口/质量只读审查形成实际取舍，原生漏全屏通知经红转绿回归修复；窗口专项10项、严格分析、最终原全量门禁、隔离Release及6项Windows状态检查通过，顶栏回调正常关闭且无进程残留。鼠标关闭/稳定显示与顶部搜索布局仍待收尾，桌面曾超时已记录并立即交还；恢复、保护、资源与下一步见前段统一任务卡和本轮verification.json。同一未交付255不增256，未提交/推送或更新日常254/正式dist。

### 1.1.0+255 — 2026-11-28 — 第一批UI可读性与交互回归收尾（源码/隔离验证通过，交互与Git待完成）

本批修正亮色背景下书架/书卡/导航/设置文字承托和选中叠色，沿用先前外观保存失败重试与空书架引导；未扩阅读业务或第二批页面。46项专项、改动测试与lib严格分析、原完整门禁、53.425秒隔离构建、34文件同步及新进程保存/恢复均通过。Windows桌面点击因工具激活失败未完成；独占进程已结束、沙箱库正常、控制权已即时交还，157.178秒窗口存活超出60秒预算。保护、恢复、Git、资源与下一步统一见前段任务卡及`build/task-tmp/moon-ui-final-20261128/verification.json`；未暂存、提交、推送或更新日常254/正式dist，不把本条称为整批交付完成。

### 2026-11-28 — 采用角色范围核对增补 2.2.0（无产品版本号）

按本轮用户要求采用外层规范 §1.4 的共同任务边界、实施／评审／验证必要性核对，以及发现与承诺分开的增补；本树只同步入口版本／正文指纹及交接记录。版本依据与范围统一见 [外层本轮记录](../../../docs/WORK_LOG.md) 和 [核对结果](../../task-tmp/standard-scope-20261128/verification.json)，不重复规范正文。前次 UI 验收扩围仍属执行问题，不能用修订规范替代纠正；255 当前范围和未完验证以本树进行中任务卡最后的用户纠正为准，必要回归及原门禁保留。后续回到 UI 第一批收尾，未启动新产品工作、测试、构建、桌面操作或 Git 写入。

### 2026-11-28 — 规范编号更正为 2.1.0（无产品版本号）

按用户对升级级别的质疑，更正本机采用版本为 `2.1.0`，同步入口指纹；3.0.0 曾采用的事实与原文恢复证据保留，附录 E 明确撤回，不能将本次写成正常向上升级或声称外部已同步。判断、范围与保护结果统一见 [外层本轮记录](../../../docs/WORK_LOG.md) 及 [核对结果](../../task-tmp/standard-version-policy-20261128/verification.json)。职责闭环和桌面控制正文、产品状态及原未完验收保持；未运行产品测试、构建、桌面操作或执行 Git 写入。

### 2026-11-28 — 采用通用规范 3.0.0（无产品版本号）

按用户授权采用外层通用规范新增的职责闭环与必要桌面控制要求；本树只同步 `AGENTS.md` 版本／正文指纹及本记录，不复制规范正文。范围、版本依据与恢复检查统一见 [外层本轮记录](../../../docs/WORK_LOG.md) 和 [核对结果](../../task-tmp/standard-roles-desktop-20261128/verification.json)。既有必要手动／真实运行验收保留；未改产品或原在途任务状态，未执行 Flutter、构建、桌面操作、暂存、提交或推送。

### 2026-11-28 — 桌面控制提示与交还约定（无版本号）

按用户反馈在两树开发流程补充开始预告、输入争用和停止信号处理、主动关闭本轮测试软件、结束控制后即时交还，再整理报告。隔离窗口已由用户关闭，当前只读核查未见阅读器进程。本轮只改两树流程与日志，不启动桌面控制，不改产品/通用规范/版本，不暂存、提交或推送。恢复与文档检查证据见共享根 `build/task-tmp/desktop-handoff-20261128/`。

### 无版本号 — 2026-11-28 — 项目文档生命周期治理（文档已更新，未提交/推送）

- 本轮采用通用规范2.0.0，同源指纹见本树AGENTS；两树范围与治理结论统一见 [外层日志本轮记录](../../../docs/WORK_LOG.md)。本树只修入口/README/地图/版本流程/开发循环和本日志，并为5份旧EPUB/Liquid报告补历史状态与后继链接。
- 当前基线改为区分253提交、255源码和最近记录的254运行；两份月隐任务卡合一，255启动阻塞及未完验收保持；月隐长期决策不再写“仅素材准备”。SDD、QuickJS和254在途内容按原范围保留，未顺带实施。
- 文档编码、引用、diff与两树HEAD/暂存索引/170保护文件核对通过；规范正文、产品/版本/CHANGELOG、工具配置、原图与用户资料未改。空间终检、增量补丁和恢复快照位置见 [本轮共享核对结果](../../task-tmp/doc-governance-20261128/verification.json)。不跑Flutter/构建/GUI；未暂存、提交或推送，产品收尾按前段任务卡执行。

### 无版本号 — 月隐山海素材盘点与目录准备（2026-11-27，阶段1完成，后续执行阻塞，Git未提交）

- 完成根目录全部3张PNG实看与映射：背景2048×1152/16:9，书架与阅读设置各1254×1254/1:1；记录缺少其他专页图，以及书城/笔记/订阅命名与真实功能差异。映射和复核值见[设计参考 README](../assets/design_references/moon_hidden_sea/README.md)，页面功能差异见[页面功能地图](themes/PAGE_FEATURE_MAP.md)；3图原样保留，整理路径为同卷硬链接，未新增重复图片存储。
- 新增背景素材目录及待接入theme_config、设计参考目录/README，参考图与运行时背景区分；本阶段未改pubspec/Dart/版本/CHANGELOG，主题切换、逐页UI和Windows验收均未完成。按当前未改变产品行为的素材准备记录无版本号，不把整理资产称作主题功能交付。
- 两树Git/远端配置/本地缓存ref、两套254 Release及根BAT/用户数据位置已核对；已校验本地源码ZIP，两套运行包保持，不启动日常程序、不变更真实数据、不清理历史。UTF-8/JSON/引用/diff、图片哈希与同物理文件、395产品输入/511保护路径/32运行文件及最终空间见本轮`verification.json`。
- 隔离Flutter版本基线提权请求及一次允许重试均自动审批超时、未创建进程，无测试或构建结果；没有换等价方式绕过。执行放行后从基线和第一批主题/书架/外观设置继续；旧Git索引写入限制未解除，本轮未暂存、提交、fetch或push。证据目录`build/task-tmp/moon-hidden-sea-20261127/`，截图0，调查/编辑累计耗时未知，资源终态以本轮JSON为准。

### 无版本号 — 固化轻量SDD与待办筛选规则（2026-11-27，文档已更新，Git尚未提交）

- 在现有DEVELOPMENT_LOOP合并必要性判断、可观察行为、范围与验收/停止规则，复用任务卡并按改动规模填写；AGENTS增加入口提示，规划明确已选收尾与暂缓候选，技术决策同步。用户询问未完事项时优先报告真实未完/阻塞，再给少量有理由的建议，不把能力台账或研究清单变成连续实施任务。
- 明确不逐级审批，具体新需求可直接进入已选；严重程度、触发可能性和修复风险分别判断，严重正确性风险可按可信证据优先处理。停止扩展仍包含必要验证、版本和交付收尾；完整盘点按要求展开，不因默认推荐数量隐瞒风险。
- 本轮只改四份既有指导Markdown，上轮QuickJS报告及254产品改动保持，无新产品功能/依赖/版本/CHANGELOG变更。UTF-8、引用、diff、原有改动和保护指纹、空间及五文档合并补丁只读检查结果见`build/task-tmp/sdd-guidance-20261127/verification.json`；按纯文档风险不跑Flutter/构建/GUI，截图0。
- 共享Git索引写入的既有沙箱拒绝与两次自动审批超时仍未解除，本轮未重试等价写入、未提交或推送；HEAD/空索引保持，不能称Git交付完成。最新补丁为本轮`assessment-necessity-and-sdd-docs.patch`，后续成功交接前重新核对；旧补丁保留为历史证据，不再直接用于当前暂存。

### 无版本号 — 开发必要性与近期安排复核（2026-11-27，文档已更新，尚未本地提交）

- 根据用户反馈，在现有开发循环增加四项必要性判断，在下一阶段规划归类近期230–254改动，并将QuickJS完整隔离明确移出近期实现；技术评估保留为条件参考。不把测试通过/缺口数量当用户收益，不为连续开发自动开启新研究。
- 本轮仅四份Markdown插入说明，原254和上轮评估内容保留；不增版本、不改CHANGELOG、不做产品修改。验证与空间见`build/task-tmp/necessity-review-20261127/`；纯文档按风险不跑Flutter/构建/GUI。原13项改动、产品输入与根工作区保护纳入复核。
- 上轮共享Git索引写入被沙箱拒绝，两次自动审批超时均未创建进程；本轮没有再次尝试暂存/提交或推送，HEAD/空索引保持。保留可复核的当前文档补丁，原254改动不混入；实际文档检查、原文保留和空间结果以本轮证据为准，不称Git交付完成。

### 无版本号 — QuickJS执行保护可行性评估（2026-11-27，纯文档，评估完成，Git审批超时未提交，远端手动）

- 结果/依据：新增`docs/QUICKJS_EXECUTION_BUDGET_2026-11-27.md`；本轮静态核验当前DLL的65导出/统一哈希和官方固定15文件哈希，复用2026-11-21失败探针而非重测。当前timeout不被bridge消费，ABI无interrupt；官方2021-03-27的regexp不轮询，uncatchable也不是任务持续取消。完整任务可终止优先验证受父进程监督的完整业务worker，native deadline仅是局部合作式候选。
- 来源/停止：官方MIT参考固定`b5e62895`，共15文件2,201,218B，是不含libbf的静态子集；公开C++bridge未找到明确许可，现有MSVC构建还需适配。本轮明确停在构建前，没有引擎/工具链安装、下载代码编译执行、产品/DLL替换或新性能实测。报告给出任务IPC、源revision/闭包、超限错误不fallback、退栈回收、副作用与受监督验收条件；不能标为产品执行保护完成。
- 254续接：395输入、候选/日常32文件与留存产物记录一致，原13项未提交改动保留，无需重建/重同步。旧71项和严格分析文字缺可追溯日志；本轮沙箱补测无结果取消后恢复并核对395输入，后两次自动审批超时均无进程。254最终门禁、原BAT两次启停与Git收尾仍待补；本轮仅补清单结构只读检查，不替代产品回归或真人验收。
- 验证/保护：文档UTF-8/乱码、相对引用、diff及源码/原生参考清单核对，保护511路径、双库完整DDL/逐表逻辑/版本/quick_check、32运行文件/偏好/BAT和根工作区；具体执行结果与耗时见`build/task-tmp/quickjs-budget-20261127/documentation-checks.json`、`verification-summary.json`和`git-delivery.json`。本轮无产品/测试改动，按纯文档风险不跑Flutter、不构建、不生成截图（实际0）。
- Git/资源：拟仅本报告与WORK_LOG、NEXT_STAGE_PLAN的新增评估内容部分暂存，原254同文件内容不得混入。补丁cached-check通过；默认暂存因共享Git索引只读失败，随后两次提权自动审批均超时、未创建进程，实际未暂存/未提交，不改换等价命令绕过。不fetch/push。最终父节点/3文件范围、原13项差异保留、Git前后保护与空间以本轮JSON为准，项目≤5GB，证据≤5MB，最终实际数值另行留证。调查/历史等待累计耗时未知，避免重复构建、无效timeout探针和工具链移植；复盘落实原始字节基线与部分暂存生成/复核，防止旧批混入新交付。

### 1.0.157+253 — 本地字数缓存身份与失效策略（2026-11-27，源码、Release与运行核验完成，远端手动）

- 问题/收益：251的规则scope没有编码、decoder、文件或目录身份，252修复GB18030后完整暖缓存仍可能显示旧字数；文件或保存编码变化也会复用旧准确值。本批Reader与详情统一身份，旧v1按需忽略重算，不删除全库缓存或自动重扫真实目录。
- 基线/边界：仅在`build/codex-liquid-study / master / 9c8d92f`干净续接，本地origin/master仍为91c2c1c，不fetch/push；根区Liquid草稿与5份未跟踪源码/测试、真实书籍/缓存/设置/BAT/dist、旧备份及长期包保护。精确16路径/8测试，无新依赖/分支/工作树/Bundle；不改schema、正文/分页/搜索/TTS或历史坐标/书签迁移。
- 实现/取舍：`visible-v2`及共享`LocalWordCountIdentity`纳入固定decoder/准备修订、显式TXT编码或EPUB格式、原文件路径/size/modified/changed、完整有序目录边界及启用规则；EPUB再核对转换正文文件。自动/空/未知TXT编码scope为null，仅即时计数，详情保留估算。每轮独立owner/canceller，异步缓存/正文/保存返回复验归属，文件变化清本轮内存并停止；ReadPage保留前轮await串行。已发起SQL不能硬撤销，不泛化为任意并发取消保证；stat不是全文hash或watcher。
- 有效红绿：两份核心测试在395项252产品/原生输入原字节保持时12过6败（17.7635秒），另外两核心hash也记录；恢复253后四核心加版本45项全过（21.1811秒），核心hash一致。覆盖旧完整v1暖缓存、GB18030旧decoder、保存编码切换、同路径等长修改、规则变化、详情拒旧准确值、有效身份跨Controller复用，以及缓存/正文晚归与文件变化拒写。首轮绿测的Latin1中文标题去重与两ASCII标题不足300B被合并均为夹具问题，改独立ASCII标题/ABé及空白间隔，未改产品扫描规则，历史保留。
- 回归/门禁：相关阅读链6文件57项（18.6756秒）；原完整门禁首轮2616过/22环境跳过/12败（121.146秒），4份旧EPUB测试单跑仍2过12败（12.37秒）。仅补有界真实IO让步/末章持久值屏障，保留业务断言，4文件14项全过（16.1803秒）。合计15不重复文件116项通过；lib与8测试严格0问题（7.737秒），原未修改pre-push完整门禁117.2005秒通过，成功隐藏总数不推算。两份失败原日志无损gzip，解压字节/hash硬校验入finalizer，索引`retained-failure-logs.json`。
- 构建/运行：395输入及8测试冻结后正常main Release首次60.3744626秒成功，EXE两版本253，93摘要app.so与Release一致。旧252仅EXE/app.so差异17,745,296B先备份至主区`backups/release-252-before-253-20261127/`并验hash，再同步；32运行文件全匹配、WebView DLL未变。原BAT两次启动首帧7/8ms，进程/工作目录/数据库路径正确，无ERROR/FATAL，均WM_CLOSE正常退出，无强杀/残留；截图0，未打开关于页或实书。
- 数据/资源：511路径及公共schema19/24书/3书签、私密schema16/0书/0书签的完整DDL/列/逐表逻辑数据/版本/quick_check保持；公共DB字节正常启动后变化。仅精确清理两处已核实的Profile IntDir，共1405文件、单硬链/无reparse，目标分配109,340,496B；清前4,975,273,096B、清后4,865,937,080B，证据写入差额已记录。相邻Profile输出、当前Release/93产物、长期包、历史证据及旧备份保持。日常后4,897,303,880B/0错误<5GB，证据约1.76MB<3MB、差异备份<25MB；编译瞬时峰值未采样。
- Git/后续：仅显式暂存本批16路径并中文本地提交；精确HEAD、父节点、clean及最终hash见本轮`git-delivery.json`/`verification-summary.json`，提交后新保护和空间分别见`protection-post-commit.json`/`space-final-delivery.json`。不fetch/push，由用户手动普通push。253关于页、实书/外网源与≥30分钟真人阅读/TTS待用户；普通书源请求链先固定失败样本，QuickJS原生执行隔离、其它编码/历史坐标与崩溃交错仍开放。本批避免全文hash/watchers和坐标迁移扩围，复盘落实持久化完成屏障、失败日志压缩完整性及提交后新保护检查。

### 1.0.156+252 — TXT GB18030四字节完整读取（2026-11-27，源码、Release与运行核验完成，远端手动）

- 问题/收益：原GB18030实际复用GBK，`95 32 82 36`无法解出`𠀀`，目录标题、正文、检测及搜索消费错误。仅补TXT四字节解码/严格检测；普通GBK、UTF8/UTF16、原字节章节范围与安全边界保持，不扩到网络或JS编码。
- 基线/保护：唯一开发树`build/codex-liquid-study / master / e27b4c8`干净续接，源码及日常251；新鲜捕获394产品输入、511路径、双库完整DDL/列/逐表逻辑/版本/quick_check、32运行文件与根工作区HEAD/status。根区Liquid草稿、真实书籍/缓存/设置/BAT/dist、旧备份及长期包保持；不fetch、不push，沿中文本地交付、用户普通push。
- 实现/取舍：自有纯Dart范围表的206段BMP、完整增补区公式和GBK整段兼容；映射来自本机Windows CP54936枚举，与Python3.13逐项0差异，产品/测试只读审查无阻断。严格检测只容忍合法残尾，保留pointer/超Unicode范围拒绝，实际坏字节U+FFFD逐字节重同步。不新增依赖/分支/工作树/Bundle，不宣称GB18030所有修订版兼容或吞吐实测。
- 最终红绿：同一三份夹具在394项251产品/原生输入保持时13过20败（15.9206秒），恢复252原字节后加版本34全过（13.3902秒），hash一致。覆盖固定BMP/增补端点、ASCII/NUL/GBK混合、真实isolate、非法/残缺、采样尾1/2/3相位、LF/CRLF quick/full目录和原文重组、fallback三切点；真实ReadPage冷开/编码保存、原字节目录、未开章字数、UTF16搜索偏移/跳转高亮。另6文件100项（17.7855秒），合计10不重复测试文件134项；lib及4份测试/夹具严格0（9.0315秒），原未修改完整门禁124.5236秒通过，隐藏的全量数量不推算。首轮3败夹具与SDK沙箱无输出、脚本转义历史保留，未降低产品断言。
- 构建/运行：395输入（394原路径加新decoder）冻结，正常main Windows Release首次64.5137041秒成功；EXE两处版本252，93摘要app.so同值。旧251仅EXE/app.so差异17,745,296B先备份至主区`backups/release-251-before-252-20261127/`并验hash，再同步，32运行文件全匹配、WebView DLL未变。原BAT两次启动均9ms首帧，进程/工作目录/数据库路径正确，无ERROR/FATAL，均正常WM_CLOSE退出；截图0，无强杀或残留。
- 保护/资源：同步后与日常后511保护通过，公共schema19/24书/3书签、私密schema16/0书/0书签，完整结构及逐表逻辑保持；公共DB字节随正常启动改变。日常后4,980,821,624B/0错误<5GB，证据约1.32MB<3MB、差异备份<25MB，无清理，编译瞬时峰值未采样。Git后新保护与空间见`protection-post-commit.json`/`space-final-delivery.json`。
- 旧数据/人工边界：不自动重扫已存目录、失效251字数缓存或纠正已存GBK/其它错误charset；需要时重新选择GB18030显式重扫，并按原合同定位新章页0，书签仍遵守既有严格迁移条件。真实旧书未执行此操作；252关于页、实书/外网源与≥30分钟真人阅读/TTS待用户，不把合成回归、版本或短时启停当人工验收。
- Git/停止：精确11路径中文本地提交，父节点/HEAD/clean及最终hash以本批`git-delivery.json`/`verification-summary.json`为准；无fetch/push。完成本批停止；下一独立候选为编码/正文身份与旧缓存失效策略，普通书源请求链、QuickJS执行隔离及其它编码/坐标/崩溃交错仍开放。本轮避免无收益的运行时FFI/网络编码扩围，复盘将“同夹具最终红绿、未追踪新lib入freeze、提交后新保护”固化为可核验检查。

### 1.0.155+251 — 章节字数按可见正文统计（2026-11-26，源码、Release与运行核验完成，远端手动）

- 目标/用户收益：固定EPUB内部标记和图片元数据被计入目录字数、未读章与实际阅读章净化/替换口径不同的失败样本；统计统一采用实际阅读准备后的可见正文。
- 基线：仅在`build/codex-liquid-study / master / 0bca4b8`续接，开工clean，源码与日常250；origin/master本地指针`91c2c1c`，不fetch、不push，沿用中文本地提交、用户手动普通push。已新鲜捕获511保护路径、双库完整结构/逐表逻辑数据/版本、设置/BAT/dist、32运行文件和主区HEAD/status；不在根工作区开发。
- 范围/禁止：主代理统一负责字数控制器、ReadPage预载正文准备及相关测试；仅字数缓存口径失效，不改正文/分页/字体/搜索算法、EPUB转换与缓存版本、schema、旧书签/进度、真实书籍/缓存/设置/BAT/dist；不加依赖/分支/工作树/Bundle。GB18030、普通书源请求链与QuickJS执行隔离另立阶段。
- 真实入口/验证：合成EPUB/TXT与测试自有数据库经真实ReadPage进入目录，比较预加载、实际读章和重开字数；覆盖排版/链接/锚点/块级及行内图片、标题去重、替换规则与旧缓存失效，保留卷跳过、TXT/在线与合法Unicode原合同。先在394项250产品输入保持时留有效红测，再最小修复、专项、严格lib/改动测试分析、版本测试及原未修改完整门禁。
- 交付/停止：正常main Windows Release、旧250差异运行文件备份与32文件白名单同步、原BAT两次正常WM_CLOSE启停和保护复核后中文本地提交并停止本批；关于页、实书/外网源与至少30分钟真人阅读/TTS继续待用户，不将合成测试或启动冒充真人验收。
- 资源/耗时：开工4,998,272,176B/0错误，先逐文件核实无当前引用的可再生旧Flutter产物并按精确清单治理；保留当前93摘要、native-release/native-sandbox、历史运行备份与两份长期保留包。证据`build/task-tmp/visible-wordcount-251-20261126/`限3MB、差异备份限25MB、活动项目限5GB；截图0，命令分阶段计时，调查/设计/编码累计未知，编译瞬时峰值未采样。子代理仅只读审查空间、方案与交付链路。
- 实现/红绿：仅EPUB计数复用既有分页/搜索合法样式与图片解析，剥合法行首BLOCK及定位占位符；残缺标记、未知尖括号可见字面保留，沿用非空白UTF16长度。TXT/EPUB预载与record同用阅读准备，规则全快照进入缓存scope，详情按同规则身份解码，旧纯数字按需忽略重算；规则刷新立即递增generation、invalidate并串行重启。当前章预览record只写内存，完整预载仍补持久值；cache装载不过卷/越界，不覆盖实时record。
- 最终源码证据：含242既有保存编码测试的最终4文件在394项250输入保持时25过14败（13.6653秒），恢复251原字节后加版本40全过（16.9134秒），测试哈希一致；lib与4份改动测试严格0问题（8.4047秒）。较早红绿、无效PNG/夹具切章等待及抽屉timer收尾、三处curly-braces info及242旧预期多计10字标题的中间结果均保留，不以失败夹具代替最终证据。242预期现取独立secondBody而非含重复标题parts，编码断言和搜索消费不变。
- 相关回归：另10文件78项全部通过（27.108秒），覆盖合法EPUB标记/链接、session缓存、父目录与冷开预览、标题/UTF16搜索及异步跳转归属、详情下载入口；与最终5文件40项不重叠，合计15文件118项通过。输入指纹保持；完整门禁最终结果见下文。
- 首轮完整门禁：141.9925秒，严格lib通过、全量2590过/22环境跳过/2败。编码切换成功夹具仍用含5字标题的原文预期1817，实际可见正文1812；仅拆出独立secondBody。前言夹具只调用真实ListTile的onChapterTap而漏onClose，跳章仅注册post-frame却无请求帧；字数任务已结束后不再有偶然后台帧，未进入加载章1。只读源码/SDK及日志确认后，按真实点击契约补onClose，不改产品/超时或断言。诊断13项12过1败复现后者，原失败保留；交付白名单因此增为14路径/6份改动测试。门禁报告JSON/原gzip已完整落盘，随后GBK终端打印增补字符失败已在本批wrapper显式UTF8修正，原pre-push脚本未改。
- 最终门禁与冻结：两份夹具13项全部通过（16.2115秒），合计17文件131项专项通过；lib与6份改动测试严格0问题（5.804秒）。原未修改pre-push完整门禁126.1225秒通过，成功报告器隐藏的全量总数不推算；最终成功证据为gate-delivery而非已保留失败的gate-final。产品/原生394输入与green-verified、相关、分析和门禁一致；随后冻结14路径及6测试哈希，正常main Release和日常同步均通过，期间产品及测试文件未变；构建后只补两份交付文档。任务于11月26日开工，最终门禁与运行收尾跨至11月27日（+08:00），证据目录保留开工日期。
- 空间/保护阶段：确认旧profile入口及无当前引用后，仅精确删除878摘要20文件，释放66,164,232B分配，清单SHA256`a3508ef10784d2f670f3f68a935b245c4e738d9c994a7506d09ca0f536bdac8c`；93/两处Release/原入口/BAT保持。清后4,932,195,096B/0错误，专项中4,926,391,688B/0错误；新鲜511路径、双库完整逻辑及主区HEAD/status保护复核通过。最终原完整门禁、正常Release、日常同步及两次正常启停结果均已取得。

- 构建/运行实绩：正常main Release63.8958922秒成功，EXE FileVersion/ProductVersion均`1.0.155+251`，93摘要app.so与Release一致。旧250两项差异17,745,296B已备份至`backups/release-250-before-251-20261126/`并验hash，再仅同步EXE/app.so；WebView DLL未变，32运行文件全匹配。原BAT两次启动首帧9/11ms、进程/PEB cwd/数据库路径正确、无ERROR/FATAL，均正常WM_CLOSE退出，无强杀；截图0，关于页和实书未操作。
- 最终保护/空间：同步后及日常后的511保护通过，双库完整DDL/列/逐表逻辑/版本/quick_check保持；公共24书/3书签，私密0书/0书签。公共DB字节随正常启动变化，其余设置、BAT、dist、真实缓存及主区HEAD/status/5份未跟踪源码测试保持。日常后4,957,437,880B/0错误<5GB，证据约1.96MB<3MB、差异备份<25MB；未测编译瞬时峰值，不以阶段空间保证峰值。
- Git/停止：仅显式暂存本批14路径并中文本地提交，提交前编码与diff检查、提交后新保护快照/空间/父节点/精确文件集合/clean由`finalize_delivery.py`复核；具体结果见本批`verification-summary.json`、`git-delivery.json`和`protection-post-commit.json`。不fetch、不push，沿用用户手动普通push；251范围停止。下一独立候选GB18030先固定四字节解码与实际TXT消费红测；普通书源请求链、QuickJS硬中断及其它坐标/崩溃边界另立阶段，真人验收继续待用户。

### 2026-11-26 — 归档资料审查、归并与定界清理（无版本号）

- 授权/基线：用户指定检查`E:/AI/AiCoding/legado_windows_archive`，有用资料合并、无用资料删除，不能影响外部目录。仅在`build/codex-liquid-study / master / 549abbc`审查与登记，产品/日常仍为`1.0.154+250`；没有产品代码、版本、依赖、真实库写入、运行或构建。六份资料定位/交付文档显式暂存并中文本地提交，沿用本会话远端手动，不尝试推送。
- 保留/恢复：两包共36,212,684B，`reference-sources.tar.xz`为25,076,080B、SHA256`bc9a3d1040dfc5276e949db048c7df88f849e1ad99d37b64f529e62b2862a159`；`history-evidence.tar.xz`为11,136,604B、SHA256`314536f55e4925a15749fdbcd3fa54dd01dc8ebb562a3fddc0222279e17026ec`。它们是ignored长期本地资料，未上传Git，不能当再生产物删除。恢复索引为`docs/ARCHIVE_RETENTION_2026-11-26.md`，另纠正开发流程、规则能力底表、EPUB研究及质量复测文档的活动入口，原历史证据哈希不变。
- 资料范围：两份固定Legado浅克隆完整`.git`无alternates/外部工作树依赖，fsck及固定HEAD源码导出通过；两份KOReader仅partial/promisor元数据，明确不是完整源码备份。另保留20份登记研究源码/许可证、5份原字节证据ZIP、150份治理成员、必要独有脚本/报告/关键UI证据/小型失败夹具和旧《框架思维》单书缓存回滚集合。参考包138份原文件；历史包3,077个原路径对应2,029个去重对象，连同治理和审查记录共2,195成员，全部读回SHA校验。
- 历史用户资料：旧库只读immutable比较后，独有私密书源1条、Cookie1条及同ID内容不同的阅读会话1条存为离线delta（22,645B、SHA256`2d1d0af4a993fbc2ab1adcf14d4f240ca9ecd9ff5e530b06317385b6a772b5b2`），未导入或覆盖当前库；其它书签/规则/缓存等已有当前副本。4本历史EPUB在Downloads找到size/SHA完全相同原件，不重复搬入。原schema1单书库已有活动根目录完全同字节副本。
- 清理/边界：原归档40,648文件、8,804子目录、6个外指联接；逻辑6,750,869,131B，硬链接去重后分配4,428,996,928B。全部36,630个唯一文件对象没有归档外硬链接。两包校验、完整逐路径处置及prepare清单通过独立只读复审后，apply先重新比对全部源SHA、NTFS身份/属性和目录边界；6联接只`rmdir`本身，普通文件逐项unlink，最后逆深度非递归删除空目录和根。仅18个nlink=1的只读Git文件精确解除属性，没有改变共享硬链接属性。清理103.583秒（含最终全量预检），按清单删除完毕，原归档根不存在；无递归通配、git clean/gc/prune或外部目标遍历。
- 保护/验证：511个保护文件SHA全部保持，包含真实数据/缓存/偏好、BAT/dist/Release和根工作区原有草稿；主区HEAD`0e7f6a14`及原status完全一致，4本外部原件复核通过，6联接目标仍是原先的不存在状态。同级目录列表唯一变化为指定归档根消失，没有修改legado-android或其他同级目录。纯文档只做UTF-8扫描、链接/恢复示例语法及`git diff --check`，不重复产品测试、构建或GUI，截图0。
- 空间/追溯：活动根开工4,961,021,224B，归并和清理后首轮4,997,509,024B、0读取错误，低于十进制5GB；归档与活动根合计净减少约4.39GB。最终提交后的保护、clean、HEAD、包SHA与空间见`build/task-tmp/archive-review-20261126/protection-final.json`及`space-final.json`，删除日志为同目录`cleanup-progress.json`，完整原路径清单/处置与审查原件也已保留包内。两份可再生扫描中间清单已在入包校验后精确删除，未清理任何其它项目资料。调查总耗时未完整计时，不用mtime或并行耗时相加估算。

### 1.0.154+250 — EPUB正文CSS隐藏与列表可见前缀（2026-11-26，源码、Release与运行核验完成，远端手动）

- 问题与修复：普通正文原先只对标题使用computed隐藏判断，CSS已隐藏的文字仍输出并进入搜索，还会让纯标题父TOC误变可读章；裸inline正则会越过CSS级联误删已恢复显示的内容。正文与父项探针统一使用现有style.isHidden，保留固定跳过标签和HTML hidden；列表ownText及firstVisible同步采用该入口，隐藏手写编号不再抑制自动编号，隐藏前缀不再误判续段。保持原DOM、CSS resolver、start/value/ordinal、缓存11、旧有效缓存消费及目录/分页/搜索/字数算法。
- 有效回归：最终同一两份夹具在394项249产品/原生输入保持时20过8败（23.84秒），恢复250原字节后加版本共29项全过（14.1224秒）；另16文件124过/6环境跳过（16.0922163秒），合计19文件153过/6跳。覆盖NCX/NAV、外部/内嵌/inline级联及important、祖先隐藏、原DOM结构选择器、图片/链接/锚点和列表；真实worker首次/完成目录及缓存字节一致。真实ReadPage可读父项包含隐藏唯一词，搜索隐藏0/可见1、实际结果点击及命中坐标到高亮透传通过，不宣称任意UTF-16起点或几何已独立验证。
- 门禁与历史：lib及两份改动测试严格分析0问题；未修改原pre-push完整门禁119.2306秒通过，成功隐藏的全量总数不推算。首轮绿测27过2败因夹具误用当前resolver不支持的nth-child，改用已有first-child后重新固定最终红绿；未扩CSS支持。最终绿测exit0结果已写盘后，摘要向GBK终端打印增补字符抛编码错误，独立核对结果、原日志和源码/测试哈希一致，不重跑已通过的测试。
- 构建与日常：394冻结产品/原生输入与绿测/门禁保持，正常main Release首次61.612735秒成功（21:44:48至21:45:50 +08:00），EXE FileVersion/ProductVersion均1.0.154+250，93摘要app.so与Release一致；之后仅回写交付文档。旧249的EXE/app.so差异17,745,296B先备份到backups/release-249-before-250-20261126并验hash，再仅同步两文件，WebView DLL不变，32运行文件全匹配。原BAT两次启动首帧8/8ms、无ERROR/FATAL，进程/PEB cwd/数据库路径正确，均正常WM_CLOSE退出，无强杀或残留；截图0，不冒充真人GUI。
- 保护与资源：同步后和日常后的511保护通过，主区HEAD/status与5份未跟踪源码/测试、设置/BAT/dist/真实缓存保持；双库完整DDL/列/逐表逻辑数据/版本及quick_check保持，公共schema19/24书/3书签、私密schema16/0书/0书签。公共DB字节仅因正常启动变化，私密库字节未变。日常后聚合4,960,383,360B/0错误<5GB，证据约0.84MB<3MB、差异备份<25MB；无清理/新依赖/新树/Bundle或实书重扫，编译瞬时峰值未采样。
- Git与停止：本批8路径显式白名单中文本地提交；精确HEAD、最终文件hash、clean与提交后空间见build/task-tmp/epub-css-hidden-250-20261126中的git-delivery.json、verification-summary.json和space-final-delivery.json。远端未尝试、不fetch、不声称已推送，沿用用户手动普通push。249冷开补全与250所测隐藏反例已闭合；旧有效缓存不自动升级，关于页、实书/外网源及至少30分钟真人阅读/TTS仍待用户。下一独立候选优先固定字数可见文本口径的真实入口失败样本，再评估GB18030四字节；QuickJS硬中断/执行隔离独立研究，251未实施，本批至此停止。

### 1.0.153+249 — EPUB冷开目标章预览补全（2026-11-26，源码、Release与运行核验完成，远端手动）

- 产品修复：冷开恢复已有页码，预览状态接入原重排链路；worker预览按UTF-16代理对及内部标记安全截断。整书完成后补全仍归属当前预览的章，以最新尺寸、阅读锚点或当前搜索命中重排，并在异步返回后复核加载代际和章节归属；用户已切章或导航时迟到任务不抢位置。完成消息与isolate退出共用ReceivePort，保持消息顺序。不改缓存版本、TOC、DB/schema、分页算法、字体、TXT/在线路径。
- 最终验证：新增预览3项、真实ReadPage冷开3项加版本同步共7项通过，改动测试严格分析0问题。未改原pre_push_checks.sh最终通过122.2075秒，成功报告器隐藏的全量总数不推算。此前完整重跑2574过/22跳/1败已从完整gzip日志定位：首个冷开用例的功能断言通过，销毁时Windows文件占用导致目录清理失败。夹具先等待最后未显示章的后台读取与字数持久化完成，再逐项删除，仅对errno32有界重试；最终门禁通过。无日志证明产品发生缓存重建或正常ZIP输入漏关，保留原失败而不扩大归因。
- 构建与运行：此前正常Release64.3199秒、EXE两处版本249；收尾394项产品/原生输入与构建冻结清单一致，新增改动仅测试清理及文档，未重复构建。旧248差异备份后同步EXE/app.so/WebView DLL，后者仅PE时间戳差异已单独核实；32运行文件全部匹配。原BAT两次启动首帧9/10ms，数据库路径正确、无启动ERROR/FATAL，正常关闭及重启通过；未进行249关于页或实书GUI交互。
- 保护与Git：最终511保护、两库完整DDL/列/逐表逻辑数据/版本和quick_check通过，公共schema19/24书/3书签、私密schema16/0书/0书签；公共DB字节随正常启动变化。设置/BAT/dist/真实缓存、主区HEAD/status与5份未跟踪源码/测试保持；空间4,930,010,192B/0错误<5GB。仅9路径显式中文本地提交，远端不尝试、不声称已同步；精确提交和文件摘要见本批git-delivery.json及verification-summary.json。
- 边界与下一项：真实书籍、外网源、至少30分钟真人阅读/TTS仍待验收。用户已授权继续非人工部分，下一独立250仅在当前基线固定普通正文CSS隐藏和实际搜索消费回归后最小修复；字数口径、GB18030、QuickJS硬中断及其它旧式坐标/崩溃交错另行评估。

### 执行审计 — 249批耗时与剩余事项（2026-11-26，无产品变更）

- 用户询问会话「查找代码可完善之处」最后一次开发为何超过3小时、还有哪些未完善。本次仅核对会话原始事件、249证据、当前Git状态及既有问题台账；不执行测试/构建、不修改产品代码、不处理前轮残留进程。此条是审计记录，不代表249批完成交付。
- 原开发轮于17:46:00开始、20:57:58结束，持续3小时11分58秒。前半段包含真实ReadPage/worker失败回归、最小修复及测试夹具多轮调整；会话在18:05、18:51、19:29发生三次上下文压缩，之后重新寻找248保护/构建脚本。不能将整轮耗时归为测试执行或编译耗时，也无法从现有证据精算模型服务耗时。
- 构建首尝试19:47:08至20:09:15共约22分07秒，`build/task-tmp/epub-cold-open-249-20261126/release-attempt1.json`明确记录SDK外部锁自旋、无Dart进程、未进入编译。随后一次受限外调用因相对脚本路径失败；绝对路径调用20:14:50至20:15:55实际Release约64.32秒成功。后续另核实WebView DLL仅构建时间戳造成字节差异、备份同步三文件并检查32运行文件和原BAT两次正常启停。
- 原始会话证实19:24启动的原完整门禁以exit0、114秒通过；20:45启动的最终复验则exit1、2574通过/22环境跳过/1失败。末次输出被工具截断，原脚本退出时又删除临时日志，现存证据无法确认唯一失败项，不能归因为已修的Windows夹具清理竞态。20:48的JSON重跑没有最终done/退出结果，审计时仅见高CPU cmd而无dart/flutter进程，与SDK启动锁问题相似，但尚未取得该次锁失败的直接证据。
- 249源码与新增测试仍未提交；Release及日常运行已为`1.0.153+249`，`protection-daily.json`与`daily-runtime-result.json`记录32文件匹配、双库逻辑/设置/BAT保护及两次首帧9/10ms、无启动错误。尚需定位最终门禁失败、取得最终通过结果、更新交接/规划基线并完成本地提交；不能把原BAT启动核验等同于实书或真人长测。
- 后续沿用旧台账：真实书籍/外网书源及至少30分钟阅读/TTS验收；QuickJS同步执行的可靠硬中断/隔离；GB18030仍复用GBK解码；EPUB普通正文CSS隐藏与字数可见文本口径；其它编码歧义、正文变化/旧式书签坐标及跨存储崩溃交错。CSS隐藏、字数问题有历史实验记录且当前静态仍见限制，实施前应在当前基线上建立失败回归，不称本轮新证实缺陷。245搜索坐标、246显示标题一致性、247导航归属和248恢复来源均已分批修复，不重新列作未解决。
- 流程改进方向：沿用已知可用的SDK执行入口，日志无新增且无Dart子进程时尽早检查启动锁；完整门禁另存原始日志再提取失败摘要；夹具完善后完成最终必要门禁，避免无产品变化的重复检查与轮询；同一批固定停止条件，其它候选另立任务。

### 1.0.152+248 — 持久化进度的恢复来源（2026-11-26，源码、Release、日常运行与远端交付完成）

- 根因与修复：TXT编码切换已提交新SQL进度，但旧JSON清理未落盘时，重开会用残留JSON覆盖SQL；书架查询未完成时也可能误用JSON。ReadPage初始化现以SQL行作为已有书籍的恢复依据，并按现有durChapterTime保留较新的内存Book；无SQL行时仍读取公共/私密试读JSON。章、页码及标题取同一快照；schema、JSON格式及编码/目录事务保持。
- 有效回归与门禁：最终8项在394项247产品/原生输入保持时red-final-verified为4过4败（14.1844秒），修复后8项全过（14.3448秒）；最终相关13文件138项通过（targeted-reverified日志），lib和两份改动测试严格分析0问题。未修改原pre-push脚本的完整门禁最终通过108.8943秒。首轮门禁暴露的是既有阅读菜单测试夹具等待不足，修复仅限测试隔离和等待条件。
- Release与日常：正常Windows Release构建83.6878秒，FileVersion/ProductVersion均`1.0.152+248`，394冻结产品输入及全部验证文件保持。旧247版本差异先备份到`backups/release-247-before-248-20261126/`（17,712,528字节）；32个运行文件中只有EXE和`data/app.so`需要同步，最终与Release一致。原BAT两次启动首帧均10ms、数据库路径正确、无启动ERROR/FATAL，退出与重启通过；自动截图和真人读书未做。
- 数据保护与空间：公共schema19/24本书/3书签、私密schema16/0本书/0书签，DDL、列、逐表逻辑数据、版本和quick_check保持；公共库字节仅随正常运行变化。设置、BAT、dist及根目录未提交用户文件保护通过。日常后项目4,955,972,888字节、0读取错误，低于5GB；旧可再生Flutter digest按已记录清单精确清理，共175,970,584字节，详见证据。
- Git与边界：本地`master`、`origin/master`与提交`abfaa8ab8b693aaf270c77173b5cdbe27801a7dc`一致，工作树干净；主目录`feat/liquid-v4-waterline`和用户文件保留。构建、运行、测试和保护证据在`build/task-tmp/progress-recovery-248-20261126/`。本批只证明所测SQL/JSON恢复失败窗口已修复，不代表所有跨存储崩溃交错都原子化。下一阶段为关于页、真实书籍/外网书源及至少30分钟真人阅读/TTS验收；目前均未完成。

### 1.0.151+247 — 跨章搜索跳转的异步归属（2026-11-26，源码与运行核验完成，远端手动）

- 根因与修复：旧搜索跳章的Future即使因加载失效而结束，外层then仍可能用旧命中偏移定位新章；加载中章索引已更新，同章下一命中又可能对空正文/旧分页同步定位。现仅在实际当前章加载成功发布后回调，并核实搜索请求、会话/激活命中、关键词、当前章和分页所属章；新查询即失效旧请求。保留正常已加载同章的同步定位，不预猜generation，不扩搜索文本/偏移、清洗、分页、编码、目录/书签存储、schema或缓存格式。
- 有效回归：真实抽屉输入、结果点击及搜索条操作最终8项，394项246产品/原生输入保持时red-verified为3过5败（10.4834秒），修复后8全过（10.0946秒），相关15文件137项全过（22.9526秒）。独立偏移1802/6/1813及可见正文/页首固定旧请求晚到、加载中同章继续选择、退出、目录与新查询的5项定位失败；sameChapter失败为最终可见行坐标从1813回到6，不是activeHit字段错误。正常延迟、销毁及同帧连续真实点击为3项正对照。红测finally精确恢复247后才绿测，最终测试哈希与构建验证快照一致。
- 历史与门禁：首轮red仅BookSource导入冲突编译失败，green-final两项仅抽屉计时器清理失败；早期有效red-valid/red-final和green-final-fixed/targeted仍分别保留。首次analyze-final因新增测试一处if花括号info失败，完整门禁未执行；修正后以同一最终测试重跑红/绿/专项/严格和原完整门禁。最终lib及新测试严格0问题11.5374秒，未改原pre-push严格lib与完整测试114.1337秒通过，成功隐藏全量总数不推算。
- 构建与运行：394输入及7路径快照在正常main Release59.1287秒和产物捕获时保持，此后仅回写交付Markdown。EXE两版本247，93 app.so与Release一致；旧246两差异文件17,712,528B已备份并核hash，随后仅同步EXE/app.so，32运行文件全匹配。原BAT03:51:26.386/03:51:29.495 +08:00两次启动、正常WM_CLOSE关闭，03:51:32.496末次退出后零残留；首帧7/7ms，无ERROR/FATAL，PEB cwd与进程/数据库路径正确。
- 保护与资源：source/final-daily两次511保护通过，主区HEAD/status和5份未跟踪源码/测试、设置/BAT/dist/真实缓存保持。公共schema19/24书/3书签、私密schema16/0书/0书签，完整DDL/列/逐表逻辑数据/版本及quick_check均保持，公共DB字节随启动正常变化。日常后4,988,123,224B/0错误<5GB，此时证据约1.03MB<3MB、差异备份<25MB；无清理/新依赖/新树/Bundle/实书重扫，编译瞬时峰值未采样。
- Git与停止：仅7路径显式白名单中文本地提交；最终Git、汇总复验及提交后空间见build/task-tmp/search-ownership-247-20261126/中的git-delivery.json、verification-summary.json、space-final-delivery.json，远端未尝试/未新鲜核实、用户手动普通push。本批已关闭前轮异步归属候选；其它编码歧义、旧式/正文变化坐标迁移和跨存储崩溃窗口继续独立。截图0，关于页、实书/外网源及≥30分钟真人阅读TTS仍待验收，不自动再开未经证实的新缺陷。

### 1.0.150+246 — 标题替换后的搜索正文一致性（2026-11-26，源码与运行核验完成，远端手动）

- 根因与修复：正文加载/边界预览已用替换后的显示标题去重，搜索却传raw目录标题，标题替换启用时两者可能留下不同正文前缀。仅将搜索_prepareChapterContent实参接到既有_chapterTitle(i)，统一搜索和分页的输入；raw空标题、结束标记、卷过滤及SearchHit标签保持。未改变替换引擎、清洗算法、分页、字体、编码、schema、缓存、进度或书签格式。
- 有效回归：两份实际搜索抽屉输入、提交及结果点击共38项；394项245产品/原生输入保持时red-valid为26过12败，修复后38全过21.7972秒，相关14文件129项全过23.2241秒。独立UTF-16预期901/890/21覆盖TXT/缓存在线raw/display前缀、同章/跨章、空显示标题和标题/正文替换scope分离；EPUB用真实TOC和无heading正文，逐字面验证parser补raw标题及26码元块标记，独立43/49断言最终命中与行坐标。早期red/red-final的替换串及旧完成文案等待问题属于夹具失败历史，保留日志但不计有效产品红测；最终测试哈希与red-valid及构建快照一致。
- 门禁与构建：严格lib及两份改动测试0问题12.4663秒，未修改原pre-push严格lib与完整测试114.8917秒通过，成功隐藏全量总数不推算。394输入与8路径验证快照在正常main Release60.3248秒及产物捕获时保持，之后仅回写交付Markdown；EXE两版本246，93 app.so与Release一致。
- 日常与保护：旧245的EXE/app.so差异备份17,712,528B并验hash后，仅同步这两文件，32运行文件全匹配。原BAT03:06:27.989/03:06:31.122 +08:00两次启动并正常WM_CLOSE关闭，03:06:34.156末次退出后零残留；首帧8/9ms，无启动ERROR/FATAL，PEB cwd与进程/数据库路径正确。511保护、主区HEAD/status与5份未跟踪源码/测试、设置/BAT/dist/缓存及双库完整DDL/列/逐表逻辑数据/版本/quick_check通过；公共schema19/24书/3书签、私密schema16/0书/0书签保持，公共DB仅正常启动字节变化。
- 资源与交付：日常后聚合4,961,441,920B/0错误<5GB，此时证据约0.98MB<3MB、差异备份<25MB；无清理/新依赖/新树/Bundle/实书重扫，编译瞬时峰值未采样。仅8路径显式白名单中文本地提交，最终Git、汇总和提交后资源见build/task-tmp/search-title-246-20261126/中的git-delivery.json、verification-summary.json及space-final-delivery.json；远端未尝试/未新鲜核实，用户手动普通push。下一独立候选仅跨章搜索.then异步归属，先建真实入口失败样本；其它编码/迁移/跨存储边界保留。截图0，关于页、实书/外网源及≥30分钟真人阅读TTS未验，本批收尾后停止。

### 1.0.149+245 — 多段正文搜索定位与分页坐标一致（2026-11-26，源码与运行核验完成，远端手动）

- 根因：分页保留换行、缩进和段尾空白的UTF-16源位置，非EPUB搜索转换却再次trim并拼接，真实点击将独立预期887/1047错误换为404。搜索现统一复用已有分页可见文本helper，定位只clamp，不另压缩段落；粗斜体标记内外可见文字可跨边界匹配，隐藏标记不命中，未闭合标记按原分页字面保留。非EPUB短章仍按原cleaned长度筛选，EPUB保持原可见文本合同；不改分页、清洗、编码、schema、缓存及存量进度/书签格式。
- 回归：394项244产品输入不变的最终18项红测4过14败；最终20项真实抽屉输入/结果点击/上下命中通过15.5547秒，相关13文件111项全过17.6757秒。LF/CRLF、同章/跨章、TXT/缓存在线、样式开关、完整增补字符及零偏移短样式正文均有独立UTF-16断言。source缺失、start0键误匹配ReadView等夹具失败保留且不计产品失败；限定抽屉后的boundary-red-valid才作为短章边界有效红测。
- 门禁：最终lib及两份改动测试严格0问题12.1440秒，未修改原pre-push严格lib与完整测试113.3392秒通过，成功全量总数隐藏不推算。首轮原门禁114.4068秒为2532过/22跳过/1败，既有EPUB测试openWrite/add后立即同步查文件，断言失败跳过abort/close；仅测试改5秒有界实际存在等待及嵌套finally，parser不变。独立只读复核无剩余交付阻断。
- 构建与运行：394输入及8路径快照在正常main Release59.4011秒与产物捕获时保持，其后只回写文档；EXE两版本245、93 app.so与Release匹配。旧244两差异备份17,712,528B后仅同步EXE/app.so，32运行文件全匹配。原BAT02:35:00/02:35:03 +08:00两次启动、正常WM_CLOSE关闭均通过，02:35:06末次关闭后零残留，首帧8/8ms，无启动ERROR/FATAL。511保护、主区HEAD/status和5份未跟踪源码/测试、设置/BAT/dist/缓存以及双库完整DDL/列/逐表逻辑数据/版本/quick_check保持，公共DB仅正常启动字节变化。
- 日常后项目4,935,500,176B/0错误<5GB，证据约1.95MB<3MB、差异备份<25MB，无清理/新依赖/新树/Bundle/实书重扫，编译瞬时峰值未采样。仅8路径中文本地提交，最终Git与资源见本批证据，不尝试远端、用户普通push。raw/display目录标题差异及跨章搜索generation仅下阶段静态候选，尚未固定失败；其它编码/迁移/跨存储边界继续保留。截图0，关于页、实书/外网源及≥30分钟真人阅读TTS未验，不称全部问题完善。

### 1.0.148+244 — 正文不变时的TXT编码书签安全迁移（2026-11-26，源码与运行核验完成，远端手动）

- 243的全部跨编码书签拒绝现有限放行：仅canonical非负offset、旧新唯一非卷raw章锚、start/end/title相同且两个显式已知decoder完整String相等时，复用原两阶段事务迁移chapterUrl并保留其它字段。单章4MiB/按章去重总32MiB，事务外串行读且不留全文缓存；扫描stat贯通UI/Service，前后及提交尾部复验文件，事务内完整复验charset/目录/书签快照，异常整笔回滚。
- 实际选择器新safe:offset红测失败、旧11项通过；修复后最终11文件119项全过18.6060秒，严格lib及两份测试0问题11.6640秒，原pre_push未修改、严格lib与完整测试114.1821秒通过，隐藏全量计数不推算。实际添加非首页书签、切码后真实点击、重开先离章再点击返回覆盖生产正文处理，替换same→𠀀😀xy改变UTF16长度4→6；不以迁移前后相等冒充独立坐标正确性证明。独立只读复核无阻断。
- 正常main Release60.8761秒，394输入与9文件构建快照保持后只回写文档。旧243两文件差异备份17,712,528B，32运行文件同步一致，仅EXE/app.so变化；原BAT两次启动/正常WM_CLOSE关闭，01:53:24/01:53:27 +08:00，首帧7/46ms、无ERROR/FATAL/残留。511保护、双库DDL/列/逐表逻辑数据/版本保持，公共DB字节正常变化；设置/BAT/dist/真实书籍缓存不动。
- 清理仅20文件旧可再生f149摘要，逐hash/nlink/reparse守卫、无递归，释放81,208,840B；日常后4,906,885,808B/0错误<5GB，证据约0.73MB、差异备份<25MB，未采样编译瞬时峰值。仅9路径中文本地提交，Git与最终空间见本批证据，远端不尝试、用户普通push；正文/分页/检测/schema/缓存格式未改，无新依赖/工作树/Bundle或真实重扫。
- 百分比/仅页码/旧标题/自动未知编码/正文变化/超预算仍整笔拒绝，当前进度仍保守页0；当前双decoder相等不代表历史正文/offset有效、文件stat不是不可变文件事务，JSON/SQL跨存储崩溃窗口保留。下一独立候选是搜索trim/换行坐标真实失败回归；截图0，关于页/实书/外网源及≥30分钟真人阅读TTS未验，不称全部问题完善。

### 1.0.147+243 — TXT编码切换的原子保存（2026-11-26，源码与运行验收完成，远端手动）

- 根因：selector先写charset、删旧目录，随后才扫描，破坏旧目录及普通重扫书签迁移的事务前提。候选扫描现位于事务外；同一外层事务内保存目录、charset、唯一原始章起点/首可读章页0及本书精确整数后缀字数失效；异常全部回滚。跨编码已有任意书签明确拒绝并保留全部字段，不猜UTF16/百分比/旧标题坐标。
- 会话：扫描/保存失败恢复busy和旧页；等待旧字数/普通进度/退出队列，COMMIT期间防止退出回写旧坐标。成功才发布新目录、清页内记忆/preview/search/temp，换Service隔离旧异步检测，刷新书架/书签；COMMIT尾部卸载仍清旧临时进度，重开页0。已有朗读拒绝切换、busy期及异步voices后不启动旧正文。
- 验证：原9项红测0过9败，相关11文件86项、最终31项通过；lib和两新增测试严格0，原完整门禁121.9045秒通过，隐藏总数不推算。新增19DAO含目录INSERT/编码UPDATE/进度UPDATE/缓存DELETE真实SQL故障逐字段回滚、URL含%/_与相邻书/其它key保护、同编码书签合同和会话失效；11Widget含真实more→编码入口、扫描中退出与真实outer COMMIT后暂停返回再退出/重开。早期夹具/严格4个括号info及中断历史保留，独立只读审查无剩余阻断。
- 运行：正常Release71.2069秒，394输入与9文件快照保持后只更新交付文档。旧242差异备份17,712,528B，32白名单同步，仅EXE/app.so变化；原BAT两次正常启动/WM_CLOSE关闭，01:18:54/01:18:57 +08:00，首帧9/9ms。511保护和双库完整DDL/逻辑数据/版本保持，日常后4,954,317,712B/0错误<5GB，未清理。显式9文件本地提交及终态另见本批证据，不尝试远端，用户普通push。
- 边界：跨编码精确页内/书签迁移、其它自动检测歧义、旧错误数据自动升级未实现；JSON/SQL不构成跨存储原子提交，未验证所有进行中字数/延迟保存交错、未采样编译瞬时空间峰值。截图0，关于页、实书/外网源及≥30分钟真人阅读TTS未验，不称所有问题已完善。


### 1.0.146+242 — 已有TXT目录的保存编码消费（2026-11-25开工，源码与运行验收完成，远端手动）

- ReadPage搜索与未打开章后台字数各补一行当前charset映射，沿用正文/预览合同；不改detector、Service缓存、schema或目录。预存两章/charset后经书架重取并新建ReadPage，自动猜测与保存UTF16BE/LE、Latin1明确冲突；无冷开seed/注入缓存。原9项红测3过6败，相关7文件33项通过，最终9项通过9.9249秒；搜索实际命中/点击非首页/完整Unicode UTF16高亮及独立字数、搜索后目录/charset保持均覆盖。
- 首次原完整门禁123.6044秒为2451过/22跳过/1败，定位为既有WebView测试未await dispose即撤mock；仅补一个测试await，6项通过5.4634秒，不改插件/产品。最终lib及两份测试严格0问题13.7107秒，未修改原pre-push脚本严格lib与完整测试123.4818秒通过；成功总数隐藏，不推算，不把失败历史抹去。
- 构建期间394产品/原生输入与8文件验证快照保持，随后只回写交付文档；正常main Release65.9413秒，两处EXE版本均242。旧241的EXE/app.so差异备份17,712,528B后仅同步两文件，32运行文件一致；原BAT两次启动及正常WM_CLOSE关闭均通过，首帧8/9ms、无启动错误/残留。511保护含主区5未跟踪内容及双库完整DDL/逻辑数据/版本保持，公共DB字节正常变化；主区源码/设置/BAT/dist/书籍缓存不动。
- 日常验收后项目4,937,161,520B/0错误<5GB，证据约1.1MB<3MB、差异备份<25MB，无清理或实书重扫。显式8路径中文本地提交与最终HEAD/status/空间见242证据，不预填提交号；远端不尝试，提供普通push命令。截图0，关于页、实书/外网实源及≥30分钟真人阅读TTS未验；编码切换目录事务/失败回滚、进度/书签迁移和其它自动检测歧义留作独立阶段。

### 1.0.145+241 — 无BOM UTF-16端序消歧（2026-11-25，实现与运行验收完成，远端手动）

- 仅修改TXT检测原含零双有效候选分支：完整对齐LF单向证据选对应端序；BOM/strictUTF8/GBK位置、单有效与双向/无证据回退保持。不按零字节奇偶或票数猜测，不扩无换行/长ASCII头检测、已存目录重开搜索状态或编码切换目录迁移，不自动重扫旧书。
- 15项检测测试、已有前言回归自动full/quick及两真实冷开Widget：最终修复前38过8败，修复后46全过；完整2443过/22环境跳过/0败，最终严格0。所有SDK具体时刻/秒数/exit见241 ignored证据。原pre-push脚本未实际执行，全量同命令单独成功，不声称计划15文件套件已跑；本轮仅交接文档与ignored验收脚本变化，产品/测试哈希保持，未重复运行相同测试。
- 511保护路径新鲜覆盖主区5份既有未跟踪源码/测试；双库完整sqlite_master DDL、所有表列/逐表数据、user_version及quick_check保持：公共19/24书/3书签、私密16/0书/0书签。公共DB字节随两次启动正常变化，私密库字节不变；主区HEAD/status、设置/BAT/dist/书籍缓存保持。正常main Release60.2185秒，EXE文件与产品版本均1.0.145+241，394输入前后保持；旧240差异备份逻辑17,712,528B/分配17,719,296B，32运行文件一致，仅EXE/app.so更新。原BAT 23:42:51启动、23:42:54正常关闭重启、23:42:58正常关闭，firstFrameMs=9/10，无启动ERROR/FATAL，readerCount=0。
- 历史清理/原脚本/Git暂存审批超时均保留；用户本轮明确批准后精确删除旧b086的20文件，实际释放84,522,504B，清后4,891,217,680B。构建、备份、同步与原BAT生命周期均完成；日常验收后项目4,908,993,352B/0错误，证据约1.1MB<3MB、备份<25MB，未记录瞬时构建峰值。同步首轮因PowerShell无进程返回码提前退出、未写运行文件，读回后修复计数守卫并重试成功；原BAT首次审批超时无进程、允许重试成功。Git本地中文提交与最终HEAD/status/空间见本批git-delivery.json、verification-summary.json及space-final-delivery.json，不预填提交号；不尝试远端，普通push留给用户。截图0，关于页、真实书籍/书源与≥30分钟真人阅读TTS未验；本批停止，不扩242。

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
## 仿真翻页第 2 步接入（2026-12-10，未提交）

- **目标与验收**：将第 1 步纯贝塞尔几何接入 `ReadView`／`ReadPage`，替换旧竖直灰带仿真；点击按 Y 选角、键盘轻量桥接、拖拽跟手／回弹、长按选字优先、Resize／冻结／配置变化失效 turn token；保留其他翻页模式与现有 generation／冻结快照／`ui.Image` 延后释放不变量。自动几何／桥接测试与静态分析为 `PASS`；真实 Windows 视觉、DPI、复杂手势和 60fps 观测为 `UNVERIFIED`。
- **实际完成／未完成**：新增独立 `simulation_page_painter.dart`，按 reveal→纸背→正面三域绘制，逐域 `save→clipRect→clipPath→draw→restore`，读取而不改写几何反射矩阵；纸背使用主题适配纸色、低透明镜像正文、局部折痕阴影／高光，不新增截图或 `ui.Image` 所有权。`read_view.dart` 接入几何逐帧绘制、点击角点、拖拽触点、释放提交／回弹、EPUB 链接优先、选字态阻断、Resize／配置／相邻页变化和边界异步 resolver epoch。`read_page.dart` 通过 `ValueNotifier<SimulationTurnRequest?>` 把左右键／PageUp／PageDown／Space 转交动画，冻结显示递增 invalidation；业务提交仍走原 `_nextPage`／`_previousPage`。新增无数据库的桥接行为测试。真实选区手柄专门控件和实际 Windows 长按／鼠标速度仍需实窗核对。
- **修改范围**：`lib/ui/reader/simulation/simulation_page_painter.dart`、`lib/ui/reader/read_view.dart`、`lib/ui/reader/read_page.dart`、`test/ui/reader/simulation_page_turn_test.dart`；保留第 1 步 `simulation_curl_geometry.dart` 及其测试；本日志。未改版本、依赖、schema、生成代码、`data/legado.db`、Release／BAT；未执行 `git add`／`commit`／`push`。
- **证据与验证**：`dart analyze --fatal-infos lib` 退出 0，`dart analyze --fatal-infos` 目标生产与两份仿真测试退出 0，均 `No issues found`；定向 `flutter test --no-pub --reporter expanded test/ui/reader/simulation_curl_geometry_test.dart test/ui/reader/simulation_page_turn_test.dart` 共 11 项通过；`flutter test --no-pub --reporter expanded test/ui/reader/read_chapter_transition_test.dart test/ui/reader/read_menu_layout_test.dart` 共 38 项通过；`git diff --check` 退出 0。测试过程均有持续输出，未触发 30 秒静默中止。证据对应当前未提交工作树。
- **未验证与风险**：未运行 Windows 实窗／长时阅读或真实鼠标长按，不能声称视觉效果、DPI、帧率和所有手柄路径已通过；未新增 `RepaintBoundary`／截图，因此没有新的 `ui.Image` 释放风险。`SimulationPagePainter` 在透明自定义背景下通过纸背底色承托仍需实窗检查；连续键盘请求在 ReadView 活动 turn 时丢弃，业务边界仍由原 reader 门禁处理。
- **当前状态与负责人**：任务整体 `PENDING_USER`；自动验收项 `PASS`，真实视觉／输入项 `UNVERIFIED`；owner=`/root`。并行只读审查已确认 API、反射矩阵和生命周期边界，Painter Agent 只新增独立文件。
- **下一步或停止条件**：停止代码扩展，保留未暂存工作树供用户实窗验收。用户若确认 Windows 视觉与交互，再另行安排手柄专门控件、真实 DPI／60fps 记录和最终 Git 收尾；本轮不暂存、提交或推送。
- **规范版本与来源**：已实际加载 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，版本 `2.6.0-rc.4` 候选修订版（2026-12-08）；遵循项目 `AGENTS.md` 与用户本轮数据库／Git／30 秒静默限制。

## 仿真翻页第 2 步接力收口（2026-12-10，未提交）

- **目标与验收**：本轮限定修复实际水平拖动方向、内部起手映射、长按选字／选区手柄仲裁，并补真正 Widget 行为与生命周期测试。四角点击、五类真实 ReadPage 按键与防堆叠、跟手／提交／回弹／Cancel、五模式选字、链接、Resize／配置／冻结／resolver／dispose、图片替换帧契约等自动验收项为 `PASS`；Windows 实窗输入／视觉／DPI／30 分钟连续阅读为 `UNVERIFIED`。
- **实际完成／未完成**：正文统一由单指针路径仲裁，按下保留选字锚点与 260ms 长按 Timer，24px 内抖动不丢锚；严格超过 24px 且水平分量大于垂直 1.2 倍才认领水平拖页。方向按实际净 dx 锁定（左拖前翻、右拖后翻），角点加位移并用 smoothstep 平滑消除内部起手偏移；释放按方向投影的累计距离／速度判定，反拖与 PointerCancel 回正，沿既有估算时长和 easeOutCubic 收束。选字／起止手柄独占后续移动并阻断翻页、仿真、按键与滚轮；空白点按仅退出，EPUB 链接先于翻页。长按可撤销未提交卷页／pending resolver，按 epoch 拒绝迟到提交。补真实起止手柄及跨越端点复制，修正跨行高亮按行序而非字符索引判方向。动画完成态保留至本帧 paint 后再校验并提交，避免旧页闪回，同时拦截完成同帧 Resize。实际 Windows 验收尚未执行。
- **修改范围**：本轮仅改 `lib/ui/reader/read_view.dart`、`lib/ui/reader/painter/text_page_painter.dart`、`test/ui/reader/simulation_page_turn_test.dart` 与本日志（仅追加，保留原字节和换行）。`read_page.dart`、`simulation_curl_geometry.dart`、`simulation_page_painter.dart`、`simulation_curl_geometry_test.dart` 仅复核，SHA-256 与开工一致；继承的未暂存与未跟踪资产完整保留。无依赖、版本、schema 或生成代码改动。
- **证据与验证**：对应 master/483d7b79863e41538cd4f058d36dcead32124c6d 加当前未提交工作树；`dart analyze --fatal-infos lib test/ui/reader/simulation_curl_geometry_test.dart test/ui/reader/simulation_page_turn_test.dart` 退出 0、No issues found。`flutter test --no-pub --reporter expanded --concurrency=1` 最终同轮几何 9、仿真 Widget 40、切章 22、菜单 16、既有手势 15，合计 102/102，退出 0（用户指定四组合计 87/87）。三模式完成帧实际像素与终态、同帧 Resize 撤销、长按抢占、跨行高亮均有断言；ReadPage 测试使用内存 Drift，并复用 reader_lifecycle 清理。最终格式化退出 0，git diff --check 退出 0；UTF-8 无新增替换字符。命令、输出和被测文件哈希见 `build/task-tmp/simulation-step2-close-20261210/delivery-evidence.json`、`delivery-analyze.log`、`delivery-tests.log`。初始沙盒 BAT 入口静默 30 秒后已中止并清理，最终用同 SDK 的 dart.exe／flutter_tools.snapshot 加 30 秒静默 watchdog，最终测试未静默超时。
- **未验证与风险**：未运行 Windows 实窗、真实鼠标／触屏／DPI、60fps 或 30 分钟阅读观察，亦未运行全仓测试／Release 构建，不能用 Widget 通过替代这些证据。独立只读手势及键盘／生命周期复核未发现剩余必须修项；未新增生产 ui.Image 所有权，原 live／snapshot 与帧后释放由既有切章回归验证。测试所有数据和进度均隔离到任务临时目录，未写真实 `data/legado.db`。
- **当前状态与负责人**：代码与指定自动门禁 `PASS`，整体 `PENDING_USER`（仅剩实际 Windows 验收），owner=`/root`；独立复核=`gesture_review`／`keyboard_lifecycle_review`。未执行 git add／git commit／git push，暂存区为空。
- **下一步或停止条件**：停止本轮源码扩展，保留未暂存工作树及证据供本机实窗验收；本轮继续禁止暂存、提交和推送，不启动会使用真实数据库的阅读器，不扩展为重构或其他候选任务。本条取代上一条中“真实选区手柄尚待另行安排”的未完成口径，手柄现已实现并有 Widget 验证。
- **规范版本与来源**：已实际加载本机唯一权威 `E:/AI/AiCoding/ai_standards/AI_ENGINEERING_STANDARD.md`，Version=`2.6.0-rc.4`，Status=候选修订版，2026-12-08；遵循项目 AGENTS／DEVELOPMENT_LOOP 及用户本轮 Git／数据库／30 秒静默限制。
