# 变更记录

## [1.0.49+145] - 2026-08-27

### 修复：规则切换途中退出阅读页会报错

切换 TXT 目录规则或编码时，如果在「正在更新章节列表」期间退出阅读页，会触发一次内部错误（重复完成同一个取消信号）。窗口很窄但确实存在，本版修掉。

### 目录字数独立成模块（⑦-7）

把目录里「每章多少字」这套逻辑从阅读页搬了出来，成为独立的 `ChapterWordCountController`（225 行）。阅读页从 6062 行减到 5913 行，累计比重构前少了 206 行。

这一簇比上一簇难：阅读时长统计只读页面状态，而字数缓存是被多方写入的共享 Map——加载章节时写、后台预加载时写、切规则和切编码时整体清空。搬出来的重点是把写权限收进模块内部，目录抽屉现在拿到的是只读视图，改不动它。

新增 18 条测试，覆盖字数口径、只读视图、预加载吃缓存、跳过卷标题、取消预加载、只清当前书的缓存等。同样做了变异验证：临时改坏 4 处关键判断（只读视图、跳过卷标题、字数为 0 不落库、重复取消保护），4 处都能被测试抓到。

字数口径、缓存键、20 章一批 / 批间隔 50ms 的节奏、字数为 0 时下次重试，全部与之前一致，目录里显示的数字不变。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 954 通过 / 4 按环境跳过（上一版 936，新增 18 条）。

## [1.0.48+144] - 2026-08-27

### 阅读时长与字数统计独立成模块（⑦-5）

把阅读时长与字数统计从阅读页里搬了出来，成为独立的 `ReadingSessionController`（117 行）。阅读页从 6119 行减到 6062 行，少了 6 个字段和 4 个私有方法。

关键改动是把依赖方向反过来。原来统计逻辑自己伸手去读「当前第几页、这页有哪些行」，所以它必须长在阅读页里面。现在改成翻页后由阅读页把当页文本推给它，它不再认识页面。这样它就不依赖界面上下文，能直接写单元测试——新增 11 条，覆盖上一版钉的 8 条行为，加上书名落库和中文字数统计的边界。

这批测试是验证过「会不会失效」的：临时去掉「换章不重开计时」的判断，行为2 立刻失败；临时去掉「不足 1 秒不落库」的门槛，行为4 立刻失败。两处都恢复原样后再跑全绿。

统计口径、落库时机、1 秒门槛、30 秒周期、退出时补最后一段，全部与之前一致，阅读统计页的数字不受影响。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 936 通过 / 4 按环境跳过（上一版 925，新增 11 条）。

## [1.0.47+143] - 2026-08-27

### 阅读器重构的边界设计与回归清单（⑦-3 / ⑦-4）

定下了拆分的核心问题：当前章节、页码、正文、两份章节列表这 5 个状态必须归同一个模块持有。原因是分页结果是它们算出来的——换章要换正文、重新分页、页码重新落位，把它们拆到不同模块等于把一条计算链切断再用回调缝回来。已有的分页器按「配置 + 窗口尺寸」不可变，每次配置或窗口变化都要重建（且有意清空缓存），所以它不能承担这个角色。

其余四个功能簇（阅读时长统计、章节字数、书签、朗读）都只读这个核心、不改它，所以拆的顺序是从外向内：先把消费者一个个拿走，最后剩下的自然就是核心。

同时把第一个要拆的模块——阅读时长与字数统计——现在的行为逐条钉住了 8 条，包括「换章不重开计时」这条最容易在重构中被静默破坏的行为，以及 4 步手动回归怎么点。

纯设计与文档，未改任何代码，用户可感知行为无变化。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 925 通过 / 4 按环境跳过（与上一版持平）。

## [1.0.46+142] - 2026-08-27

### 阅读器重构的前期调查（⑦-1 / ⑦-2）

`lib/ui/reader/read_page.dart` 有 6119 行，其中 `_ReadPageState` 一个类占约 4960 行、121 个方法、约 70 个字段、97 处 `setState`。要拆它得先知道哪些状态是真正共享的、哪些功能簇其实是独立的，否则拆出来只是把一个大类换成几个互相纠缠的小类。

调查结果写成 `docs/READ_PAGE_STATE_MAP.md`：按引用次数排出 5 个核心状态字段（合计 427 次引用），把功能拆成 4 个候选簇并按耦合度定了抽取顺序，标出 3 处明确不动的地方。

第一个要抽的已经定了：**阅读会话簇**（阅读时长与字数统计）。它是唯一完全封闭的——6 个字段、5 个方法、对外只有 3 个接触点，且唯一接触页面状态的地方只是「取当前页文本数中文字符」，把方向反过来让页面推文本给它就能彻底解耦。抽出来后它不再依赖界面上下文，可以写真正的单元测试。

**朗读相关的簇排在最后。** 朗读驱动翻页、翻页又要同步朗读位置，这是真正的双向依赖，必须等核心状态归属确定后再动。

纯调查与文档，未改任何代码，用户可感知行为无变化。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 925 通过 / 4 按环境跳过（与上一版持平）。

## [1.0.45+141] - 2026-08-27

### 给两个第三方 fork 补上补丁文档

`third_party/` 下有两个改过的第三方包副本，都是通过 `pubspec.yaml` 指到本地目录挂进来的。这意味着 pub 上的版本号只是个声明位，实际编译进去的永远是本地这份——**升级依赖、换机器重建、或者合并上游新版时，没有文档就没人知道改了什么、为什么改**。

`webview_windows` 之前是零文档。现在 `third_party/webview_windows/LEGADO_PATCHES.md` 记全了相对上游 0.4.0 的 5 组补丁：CDP cookie 读写（本 fork 存在的主要原因，书源登录和安全验证都依赖它）、Flutter 3.x 的两处废弃 API 迁移、测试用的 cookie 参数解析函数、CMake 的 NuGet 下载竞态修复、SDK 约束放开到 Dart 3。

`flutter_tts` 原有文档只写了第一个补丁，昨天 `ad5fc9f8` 改了它的 C++ 但没更文档——正是这一步要防的情况。现已补上跨线程通知那一组，并把文档统一成中文（原文是英文，与仓库其余文档不一致）。

两份文档都带**已知风险**段：CDP 依赖 WebView2 Runtime 的 DevTools 协议，微软改返回结构的话表现是静默失败（cookie 取空、日志只有一行 debug、症状是"登录过的源又要登录"）；`webviewCookieParamsForTest` 名字带 `ForTest` 但生产代码在用，改名会弄坏写 cookie 的路径；`flutter_tts` 的 SAPI 分支桌面构建不编译，那部分改动编译器没检查过。

`webview_windows` 那份还写了怎么验证 fork 没被悄悄换掉：跟 pub 缓存里的 0.4.0 对比，**必须加 `--strip-trailing-cr`**——本地副本是 CRLF，不加的话 43 个文件全报"differ"，真正有内容差异的只有 6 个。

纯文档，未改任何代码。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 925 通过 / 4 按环境跳过（与上一版持平）。

## [1.0.44+140] - 2026-08-27

### 修复 RSS 1.0（RDF）源订阅后一篇文章都刷不出来

订阅 RSS 1.0 格式的源，刷新后文章列表始终是空的，界面上没有任何报错——看起来像是源没更新。

原因是两种 RSS 的文档结构不同：RSS 2.0 里 `<item>` 在 `<channel>` 内部，而 RSS 1.0 / RDF 规范里 `<item>` 是 `<channel>` 的**兄弟节点**，channel 里只放一份 `<items><rdf:Seq>` 索引。解析器只在 channel 内部找 item，所以 RSS 1.0 源恒定解析出 0 篇，判断根元素是 `rdf` 的那条分支实际是死代码。现在 channel 里找不到 item 就退回根节点找，两种结构都能解析。

**同时补上 `dc:date`。** RSS 1.0 规范里没有 `pubDate`，发布时间走 Dublin Core 的 `dc:date`。不认它的话，即使文章能解析出来，时间也全是 0——而文章列表是按发布时间倒序排的，结果就是顺序随机。`pubDate` 仍然优先，RSS 2.0 的行为没变。

口径和上游 Kotlin 版对齐：上游用的是 pull parser，在整篇文档里认 `item` 标签、根本不看 channel，所以两种结构本来都能过。

**已知限制**：如果某个源把 item 写成带前缀的 `<rss:item>`（RSS 1.0 里极少见，绝大多数用默认命名空间的无前缀写法），仍然解析不出来。这不是漏改一处——`findElements` 按限定名匹配，光把 item 查找改成认本地名也没用，`<rss:title>` 同样取不到、条目会因为标题为空被跳过，结果还是 0 篇。要真支持得把整套取值逻辑改成"先按限定名、再退本地名"，而 `content:encoded` / `media:content` 恰恰依赖限定名匹配，那是另一件事，不塞进这一版。

原先钉住"0 篇"的那个现状测试已翻成期望测试，另加 3 条：`dc:date` 排序、`pubDate` 优先于 `dc:date`、以及 channel 内有 item 时不会再去根节点捞（防止结构正常的 RSS 2.0 把 channel 外的野 item 混进来）。

**为什么单独一版**：这是功能修复，不能并进前面的依赖升级批——那些批次的前提是"可回滚单元"，混进去会导致回滚依赖时连功能修复一起滚掉。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 925 通过 / 4 按环境跳过（较上一版 +3，含一条由现状测试翻成的期望测试）。

## [1.0.43+139] - 2026-08-27

### 平台依赖升级（file_picker 8→12、win32 5→6、window_manager 0.4→0.5）

这一批**不是版本升级，是两次 API 迁移**：`file_picker` 和 `win32` 都把整套 API 重做了，`window_manager` 才是普通升级。三个包必须同时动——`file_picker 12` 拆成了联邦插件，Windows 实现 `windows_file_picker 1.0.2` 自己依赖 `win32 ^6.3.0`。

| 包 | 版本 | 性质 |
|---|---|---|
| `file_picker` | 8.3.7 → 12.1.1 | 联邦化 + 整套 API 重做，11 个调用点全中 |
| `win32` | 5.15.0 → 6.4.0 | `Win32Result` 包装 + 句柄/枚举改扩展类型 |
| `window_manager` | 0.4.3 → 0.5.2 | 普通升级，9 个用到的 API 签名全未变 |

**一处真实的行为变化：备份数据的等待时机变了。** `saveFile()` 的 `bytes` 变成必填、且由它负责落盘，原来的「弹框拿路径 → 收集数据 → 自己写文件」只能反转成「收集数据 → 弹框 → 由它写」。所以现在点了「备份数据」到对话框弹出之间会有一段收集全库数据的延迟，用户在对话框上取消则这份收集白做。没有别的写法。`txt_toc_rule_settings_page.dart` 的导出同理，两处手写的 `writeAsString` 都已删掉——留着会写第二遍。

**`file_picker` 的迁移细节**：`FilePickerResult` 被删除，`pickFiles()` 直接返回 `List<PlatformFile>`，**取消时是空列表而不是 null**；单选改用新的 `pickFile()`（返回 `PlatformFile?`）；`FilePicker.platform.x` 改成静态 `FilePicker.x`；`withData: true` 废弃，`book_source_page.dart` 改成 `readAsBytes()`（顺带删掉了那个文件里因此失去最后一个用处的 `dart:io` import）。

**`win32` 的迁移只落在 `lyrics_overlay.dart` 一个文件**（全仓唯一的 import），改的是听书悬浮窗那条命名管道：`CreateFile` 返回 `Win32Result<HANDLE>`，句柄取 `.value`、判无效用 `handle.isValid`；`WriteFile` 返回 `Win32Result<bool>`，错误码从 `GetLastError()` 改成 `result.error`——由原生侧原子捕获，比事后再查可靠；`0` → `FILE_SHARE_NONE`、`NULL` → `null`（枚举和句柄都成了扩展类型）。

**`window_manager` 一行代码都没改。** 但它的 C++ 侧 `SetFullScreen` 在 0.5 里重写了（改 frameless 实现、去掉 `SC_MAXIMIZE`）——本项目走不到：`WindowUtils.setFullScreen` / `setWindowSize` / `setMinimumSize` / `centerWindow` / `setTitle` 五个方法**全仓零调用方**，只有 `initWindow` 和 `isDesktop` 在用。这批不顺手删，等 ⑦ 一起清。

### 这次能自动验证到什么程度

`file_picker` 涉及原生对话框，没有自动化测试覆盖，所以升级前先把 18 条手动验收清单写进了 `docs/WORK_LOG.md`。在交给人点之前，能用程序确认的都确认了：

- **联邦插件真的注册上了**。`windows_file_picker` 是纯 Dart 插件（`dartPluginClass`），不出现在 `generated_plugin_registrant.cc` 里是正常的——它在 `.dart_tool/flutter_build/dart_plugin_registrant.dart` 的 `Platform.isWindows` 分支里，已确认 `FilePickerWindows.registerWith()` 在列。
- **`PlatformFile.path` 在 Windows 上不会是 null**。这条很要紧：`main.dart` 和 `local_book_import_service.dart` 都有 `.where((f) => f.path != null)`，真返回 null 就会静默丢掉全部导入文件。读了源码——`path` 的实现是 `uri.scheme == 'file' ? uri.toFilePath() : null`，而 Windows 侧每个结果都过 `WindowsPlatformFile.fromPath()` → `Uri.file(path, windows: true)`，scheme 恒为 `file`。
- **`saveFile` 确实自己写盘**：`windows_file_picker` 里是 `File(savedFilePath).writeAsBytes(bytes)`，删掉手写 write 是对的。
- **启动烟测**：跑起来 20 秒不退，首帧 600ms，日志无插件注册报错。
- **窗口几何 A/B 实测**：Win32 `GetWindowRect` 量出 `1200x800` 物理 / `POS=253,109` / 居中偏移 `0,-24`。回退到 0.4.3 重新编译再量，**结果逐字节相同**，所以 0.5 没有改变窗口表现。（顺带量出来一个既有问题：150% DPI 下 `WindowOptions.size` 落成了物理像素，实际逻辑尺寸只有 800×533，比 `minimumSize` 的 800×600 还小——`waitUntilReadyToShow` 时 `devicePixelRatio` 还是 1.0。两个版本都这样，不是这批引入的，也不在这批的范围里。）

**剩下必须真人点的**：文件对话框 10 条、朗读悬浮窗 2 条、窗口最小化/最大化/拖拽缩放/关闭退出 4 条。清单在 `docs/WORK_LOG.md` 的「⑤C 平台批开工前必读」里。

**验证**：`dart analyze --fatal-infos lib` 无问题；`flutter test` 922 通过 / 4 按环境跳过；`flutter build windows --debug` 成功（这批格外要紧，联邦插件只在构建期注册）。

## [1.0.42+138] - 2026-08-27

### 解析依赖升级（xml 6→7、archive 3→4、json_path 0.7→0.9），并修掉 EPUB 坏章节静默变空白

这一批是三个大版本跨越，都动了解析链路，所以捆成一个可回滚单元。

| 包 | 版本 | 风险 |
|---|---|---|
| `xml` | 6.5.0 → 7.0.1 | 命名空间在解析期就地解析，带前缀的元素查找语义可能变 |
| `archive` | 3.6.1 → 4.2.0 | `ArchiveFile.content` 由 `dynamic` 改成非空 `Uint8List` |
| `json_path` | 0.7.6 → 0.9.0 | 被动升级，见下 |

**三个包必须同时升，拆不开。** 原计划把 `json_path` 放在后面单独一批，动手才发现 `xml 7` 要求 `petitparser ^7.0.2`，而 `json_path 0.7.6` 锁死 `petitparser ^6.0.1`——两者互斥。同时 `pubspec.yaml` 里那句 `petitparser: ^6.0.0` 是全仓零 import 的直接声明，等于自己给自己设了一道卡口。删掉该声明（它本来就是 `xml` / `json_path` 的传递依赖），`json_path` 一并升到 0.9.0，约束才解开。

**唯一的功能修复：EPUB 坏章节不再静默渲染成空白。**

`archive 4.x` 把 `ArchiveFile.content` 从 `dynamic` 改成了 `Uint8List get content => readBytes() ?? _emptyData;`——解压失败时返回空字节而不是 null。后果是 `epub_parser.dart` 里原有的 `FormatException` 永远不会再触发，一个读不出来的章节会当成"空章节"渲染成空白页，而样式解析器的"跳过读不出的文件"会悄悄变成"解析空字符串"。两处都改用仍然可空的 `readBytes()`，把"读不出来"和"真的是空文件"重新分开。

这个问题 `dart analyze` 只报成两条 always-true / always-false 的提示，测试全绿也发现不了——是照着 `archive 4.2.0` 源码逐行比对 3.6.1 才认出来的。

**`xml 7` 没有破坏带前缀的元素查找**，这是整批最大的风险点。上一版（1.0.40+136）预埋的契约测试直接覆盖了 `content:encoded` 压过 `description`、`media:content` 读 url 属性这两处，升级后原样通过。顺带发现 `xml 7` 改了一句解析异常的措辞（`Missing </title>` → `Missing closing tag </title>`），项目里断言的是"返回空列表"而不是异常文本，不受影响。

**`json_path` 是个非事件。** 0.8/0.9 的 CHANGELOG 只有 petitparser / SDK 版本和内部类型微调；比对 0.7.6 与 0.9.0 源码，`read()` 与 `JsonPathMatch.value` 签名字节一致，公开 API 没变。已有的 28 个 `analyze_by_jsonpath_test.dart` 测试（含通配符、过滤表达式、`&&` / `||` / `%%` 四种运算符）全部通过。

**影响面核查**（改完才敢说范围）：`archive` 全仓只有 `epub_parser.dart` 一个 import，就是改掉的那个文件；`xml` 有三个 import，`epub_parser.dart` 和 `rss_service.dart` 各有契约测试覆盖，`analyze_by_jsoup.dart` 的 xml 分支需要 `isXml: true` 而全仓无调用方传它，走不到。

**验证**：`dart analyze --fatal-infos lib test` 无问题；`flutter test` 922 通过 / 4 按环境跳过；`flutter build windows --debug` 成功；`test/live/` 带 `RUN_LIVE_SOURCE_TESTS=true` 跑真实网络，3 个用例全通过（含 4734 章的目录解析、发现页、多页正文、下一章）。

路线图里的 ⑤D「审计 petitparser 直接依赖」已被这一批吸收——升级时它就是拦路的那道约束，声明已删除。

## [1.0.41+137] - 2026-08-27

### 依赖安全批升级，并删掉 5 个零引用的死依赖

用户无可感知变化，纯依赖治理。

**升级**（都在原有 caret 约束内，只动 `pubspec.lock`）：

| 包 | 版本 | 说明 |
|---|---|---|
| `dio` | 5.10.0 → 5.11.0 | 新增 QUERY 方法 + 3 个修复 |
| `drift` | 2.34.1 → 2.34.3 | 两处修复都是 Web 端（OPFS / IndexedDB），本项目 Windows-only 不涉及 |
| `drift_dev` | 2.34.3 → 2.34.5 | 与 `drift` 同批 |
| `lucide_icons_flutter` | 3.1.15 → 3.1.17 | 图标集 |
| `json_serializable` | 6.14.0 → 6.14.1 | 代码生成器 |

`drift` 升级后重跑 `build_runner`，**23788 行的 `app_database.g.dart` 字节级完全一致**（md5 未变），全仓 777 个生成产物无一处改动。

**删除 5 个零引用依赖**：`cookie_jar`、`dio_cookie_manager`、`intl`、`convert`、`json5`。

原计划这一批是"升级 shimmer 和 uuid"，动手时才发现这两个包全仓零 import——升级一个没人调用的包没有意义。顺着查下去，一共 7 个直接依赖是死的（含这两个）。为此写了 `scripts/audit_unused_deps.sh` 做一次性排查，避免以后一批一批地绊倒。

逐个的确认依据：

- **`cookie_jar` / `dio_cookie_manager`** — Cookie 是手写管理的：`lib/model/dio_helper.dart` 的 `InterceptorsWrapper` 负责注入请求头，`SourceCookieStore` 负责存取。这两个包从未被 import。
- **`uuid`** — 全仓唯一的 UUID 生成在 QuickJS 沙箱里，`lib/analyzer/js_extensions.dart:185` 用 JS 手写，走不到 Dart 包。
- **`intl`** — 没有 `DateFormat` / `NumberFormat` / `Intl.` 的任何调用，也没有 `l10n.yaml` 和 `.arb` 文件，`flutter gen-l10n` 用不上它。`flutter_localizations` 会把它作为传递依赖带进来，删掉直接声明不影响。
- **`convert`** — 代码里的 `hex` 全是局部变量名，不是 `package:convert` 的 hex codec。实际只用到 `dart:convert`（SDK 库，不是这个包）。
- **`json5`** — 零引用。
- **`shimmer`** — 零引用。

删的是 `pubspec.yaml` 里的**直接声明**。`intl`、`convert`、`uuid` 仍作为传递依赖存在于 `pubspec.lock`，别的包需要它们；变的只是"本项目是否主动声明要用"。

**验证方式**：除了 `dart analyze` 0 issue + 922 项测试通过，这一批额外跑了 `flutter build windows`。删依赖这种改动，测试全绿不足以证明安全——测试跑的是 Dart 侧，而插件依赖可能在构建期才暴露缺失。构建通过才是真正的证据。

## [1.0.40+136] - 2026-08-27

### 补 EPUB / RSS 解析的行为契约测试，为 xml 6→7、archive 3→4 升级做准备

新增 32 项测试，全部针对 `package:xml` 和 `package:archive` 的具体 API 语义。用户无可感知变化，纯测试补充。

- `test/model/rss_xml_contract_test.dart`（15 项）
- `test/local_book/epub_archive_xml_contract_test.dart`（17 项）

基线：analyze 0 issue，922 通过 / 4 按环境跳过（原 890，新增 32 项对得上）。

**为什么先补测试再升级**：`xml` 和 `archive` 这两个升级的失败方式是**静默的**。zip 照样解得开、`XmlDocument.parse` 照样成功、`dart analyze` 干净、程序正常启动——只是书名变成文件名、章节少几条、正文退化成摘要、图片提不出来。没有测试的话，这类退化只能等用户打开一本书才发现。

所以锁的不是"解析大致能用"，是每一处具体的 API 语义：

- `findElements('content:encoded')` / `findElements('media:content')` 走的是**限定名**匹配，一旦改成按本地名匹配，RSS 正文会静默退化成 description
- `ArchiveFile.content is List<int>` —— `_entryBytes` 的类型判断依赖它，archive 4.x 动了 content 的类型，这是最可能先出事的一处
- `element.name.local` 忽略 `dc:` / `opf:` 前缀，OPF 元数据全靠它
- `children.whereType<XmlElement>()` 只取**直接**子元素，NCX 的卷/章分层靠它；若变成取全部后代，层级会整体错位
- `innerText` 对 CDATA 与 XML 实体的还原
- `ZipEncoder().encode` 的返回值可空性（3.x 可空、4.x 非空）

**顺带发现两处现状，已按现状锁住，未修改行为**：

1. **真实 RSS 1.0 / RDF Feed 解析不出文章**。规范里 `<item>` 和 `<channel>` 是同级的，channel 内只放 `<items><rdf:Seq>` 索引；而 `_parseRss` 只在 channel 内部找 item（`lib/model/rss_service.dart:71`），所以根元素 `rdf` 的分支（`:51`）等于形同虚设，结果是 0 篇。这是升级前就存在的问题，跟依赖无关，修它属于另一件事，本次不动。
2. **`_deduplicateToc` 按 `path#fragmentId` 去重**（`lib/model/local_book/epub_parser.dart:463`）。卷和它第一个子章节若都指向同一文件且都无 fragment，后者会被丢掉。

两条都写成"现状测试"而非"期望行为"测试，注释里写明了。用意是：升级后它们仍是原样，说明升级没引入新变化；将来真去改这两处逻辑时，它们会失败，那正是改动生效的信号。

**测试夹具的两个坑**（已在注释里留档，避免下次重踩）：

- 断言正文必须读 `PathUtils.getEpubCachePath()` 指向的缓存文件。`parse()` 返回的 `LocalBookResult.fullContent` **恒为空字符串**（`epub_parser.dart:179`）——正文走缓存落盘，不让整本书常驻内存。
- 构造字节要用 `utf8.encode`，不能用 `String.codeUnits`。后者给的是 UTF-16 码元，中文在写进 zip 之前就先坏了，测出来的不是解析器的问题。
- `ZipEncoder().encode` 故意声明成可空再判空，而不是写 `!`。archive 4.x 下 `!` 会触发 info 级的 `unnecessary_non_null_assertion`，而 pre-push 钩子跑 `--fatal-infos`，那会直接把升级卡住。这样写两个大版本都能编译，升级时不用回头改测试。

## [1.0.39+135] - 2026-08-27

### 新增 pre-push 钩子，推送前自动守住 analyze + test 基线

`git push` 前自动跑 `dart analyze lib --fatal-infos` 和 `flutter test` 全量，任一失败即中止推送。新克隆装一次：

```bash
sh scripts/install_git_hooks.sh
```

用户无可感知变化，纯开发流程改动。

**为什么不是 CI**：仓库主 remote 在 Gitee，`.github/workflows` 放进去不会有任何东西执行。而 `flutter build windows` 需要 MSVC 工具链，加上两个自带 C++ 源码的 fork 插件（`third_party/flutter_tts`、`third_party/webview_windows`）要一起编，真 Windows CI 环境的成本和当前需求不匹配——当前需求只是"别把已知失败推出去"。

**为什么敢跑全量测试**：实测全量 890 项约 40 秒。这个耗时不足以让人养成 `--no-verify` 的习惯，挑子集反而会漏。

**为什么 analyze 带 `--fatal-infos`**：`dart analyze` 默认不把 info 级当失败。实测 `avoid_print` 就是 info 级——不加这个开关，往生产代码里写 `print()` 时钩子退出码是 0，会被放过去，而 `AGENTS.md` 明令避免它。基线是"0 issue"，就得按 0 issue 守。

**为什么钩子写成 sh 而不是 `.ps1`**：git 在 Windows 上用自带的 sh 执行 `.git/hooks/*`，写 sh 少一层 PowerShell 调用，也避开 `.gitattributes` 里记的那个坑（PowerShell 5.1 按 ANSI 读无 BOM 文件，中文会变乱码，所以 `.ps1` 必须存成 UTF-8 with BOM）。

**装进 `.git/hooks/` 的只是转发壳子**，真正的检查在版本库跟踪的 `scripts/pre_push_checks.sh` 里。改检查内容不用重装钩子。没有改 `core.hooksPath`——那样能一步指向脚本目录也不会漂移，但会动用户的仓库配置，影响面更大。

**输出缓冲到临时文件，只在失败时倒出来**：被测代码自己会往 stdout 写东西——`LogHelper` 的 INFO/WARNING、drift 的多实例告警、测试环境下 `flutter_tts` 的 `MissingPluginException` 栈。成功一次两百多行，`--reporter failures-only` 管不住（那些不是测试报告）。刷屏的钩子等于没装。现在成功时只有 4 行。

**纯删除远程引用时跳过检查**：`pre-push` 从 stdin 收到的 local oid 全为 0 时是删除操作，不该触发 40 秒测试。

四条路径都实测过：正常推送通过（36 秒）、纯删除跳过、analyze 有问题时拦住并打印 issue、测试失败时拦住并打印失败断言（退出码 1）。

## [1.0.38+134] - 2026-08-27

### 删除两个从未使用的依赖，并标注 spec.md 已过期

`flutter_riverpod` 和 `google_fonts` 声明在 `pubspec.yaml` 里，但 `lib/` 和 `test/` 中**零处引用**——全仓搜索 `riverpod` / `GoogleFonts` 只命中依赖声明本身和 `spec.md` 的规划描述。项目的状态管理实际是 `provider` + `ChangeNotifier`（14 个 Provider，注册在 `lib/main.dart`）。

移除后 `flutter pub get` 报告去掉 4 个包：`flutter_riverpod`、`google_fonts` 及其传递依赖 `riverpod`、`state_notifier`。

用户无可感知变化——这两个包从未参与运行，Release 构建本来也不会包含未引用代码。

**为什么值得单独一个版本**：本项目由多个 AI 模型交替开发，`pubspec.yaml` 里挂着 Riverpod 会让接手的模型以为项目正处于 Provider → Riverpod 的迁移中，从而把新代码写成 Riverpod 风格，或者试图"完成"一个根本不存在的迁移。`spec.md` 第 3 节的依赖清单加重了这个误导：它写的是 `flutter_riverpod` + `riverpod_annotation` + `riverpod_generator`，还把 EventBus 的替代方案写成"Riverpod + Stream"。

同时在本机的 `spec.md` 顶部加了过期声明，列出五项与实现不符的关键差异（状态管理、`google_fonts`、事件总线、`freezed`/`flutter_svg`/`share_plus`/`animated_text_kit` 均未引入、"不做版本迁移"实际有完整迁移链且 `schemaVersion = 14`），并指向 `pubspec.yaml`、`AGENTS.md`、`docs/WORK_LOG.md` 作为判断依据。该文件与 `checklist.md`、`tasks.md` 一样在 `.gitignore` 中，**这处加注不进版本库**，因此对应的差异清单也写进了 `docs/WORK_LOG.md`，那份是跟踪的。`spec.md` 正文不改——它是 1.0 之前的规划记录，有存档价值。

## [1.0.37+133] - 2026-08-27

### flutter_tts 的完成通知不再跨线程发往 Dart

朗读时引擎会打出：

```
The 'flutter_tts' channel sent a message from native to Flutter on a
non-platform thread. ... may result in data loss or crashes
```

原生插件在后台线程上直接调了平台通道。两处越线：

- **WinRT 路径**（Windows 桌面实际编译的分支）：`MediaPlayer.MediaEnded` 回调在 WinRT 后台线程触发，里面直接 `InvokeMethod("speak.onComplete")` 并完成 `MethodResult`。`asyncSpeak` 的 `catch` 块同样越线——`co_await` 之后协程在线程池线程上恢复，`speak.onError` 是在那里发的。
- **SAPI 路径**：`RegisterWaitForSingleObject` 的两个回调 `onCompletion` / `setResult` 跑在线程池线程上。该分支在桌面构建里不参与编译，一并修掉但无法编译验证。

改为把这些调用排队后 `PostMessage` 给一个插件自建的 message-only 窗口，其窗口过程由平台线程的消息循环派发，任务因而在平台线程上执行。拿不到窗口句柄时退化为就地执行——宁可保留原行为，也不能把通知丢掉，丢掉会让 `awaitSpeakCompletion` 永久挂住。

**没有用 `RegisterTopLevelWindowProcDelegate`**：它只能看到发给顶层窗口的消息，而 registrar 能拿到的 `GetNativeWindow()` 是承载 Flutter 视图的子窗口。先按那个思路写过两版，都让朗读永远不结束——新增的 `integration_test/tts_platform_thread_test.dart` 抓住了这两次回归（原版通过、改动版 20 秒超时），最终改为自建窗口才通过。

**验证到哪一步（如实说明）**：`integration_test/tts_platform_thread_test.dart` 跑真实插件，确认 `awaitSpeakCompletion` 的 `speak()` 会返回、`onComplete` 能收到，即投递链路是通的。但那行引擎警告由 `shell.cc` 的 `FML_LOG` 输出，集成测试框架不转发，因此**警告是否真的消失未能自动化确认**——原版和修复版在测试输出里都不含该行。需要实际朗读一次比对控制台。

第三方插件文件保持纯 ASCII 注释（与其原有风格一致）：中文注释在代码页 936 下会触发 `C4819`，而该工程把警告当作错误，加 BOM 虽能过但依赖 BOM 不被工具剥掉，太脆。

## [1.0.36+132] - 2026-08-27

### 「显示朗读控制条」开关移出「更多」菜单，并修掉控制条遮挡底部菜单

原先的死角是「重新打开」这条路：开始朗读时控制条会自动出现，用它自带的 ⌄ 收起之后，唯一的恢复入口是「更多」菜单里的一个开关——藏在二级菜单，不翻一遍找不到。

- 开关移到底部图标行，紧跟在「朗读 / 停止」后面，**只在朗读时出现**。不朗读时它没有意义，常驻会白占一个位置。所以图标行平时六个按钮，朗读中七个。
- 「更多」菜单里那条 `SwitchListTile` 一并删除，避免同一个开关有两个位置。

顺带修掉一个原先就存在、但这次会直接挡住新按钮的问题：

- **朗读控制条会盖住整行底部按钮。** 控制条和底部菜单原先各自 `Positioned(bottom: 0)`，控制条在 Stack 里排在后面因而画在上层。朗读时打开菜单，控制条正好压住图标行——包括新加的那个用来收起它自己的开关。现改为两者纳入同一个 `Positioned` 的 `Column` 纵向堆叠：控制条坐在底部菜单上方，互不重叠。

底部图标行改由 `_buildBottomActionRow()` 统一构建，七个按钮都是 `Row` 的直接子节点。若把「朗读 + 控制条」包进内层 `Row`，`spaceEvenly` 会把它们当成一个槽位，朗读时按钮间距会歪。

测试补两条：未朗读时不显示「控制条」按钮；控制条底边不越过图标行顶边。后者反向验证过——回退成原先重叠的写法，断言报「控制条底边 900 > 图标行顶边 859」并转红。

## [1.0.35+131] - 2026-08-27

### 朗读与听书悬浮窗的开关移到底部菜单

这两个开关此前挤在顶栏右上角，和刷新、批量缓存、书签排在一起。上游 Legado 的底部菜单（`view_read_menu.xml`）把「朗读」和目录、界面、设置放在同一行，顶部只留换源、刷新、离线缓存这类偶尔用一次的操作——朗读是阅读时反复开关的功能，放底部更顺手。

底部菜单按上游重排成三行：

- **进度条行**：页码 + 滑块（不变）
- **章节行**：「上一章」和「下一章」移到这里，章节标题居中。上游就是这个布局
- **图标行**：目录、详情、搜索、**朗读**、**悬浮窗**、设置

「上一章 / 下一章」上移，是为了让图标行加入两个开关后仍是六个按钮，而不是挤成八个。

两个开关保留原先的高亮方式：激活时图标和文字一起变蓝。朗读按钮的文案随状态在「朗读 / 停止」之间切换，和它原先顶栏 tooltip 的行为一致。

顺带去掉「更多」菜单里重复的「听书悬浮窗」条目——两处入口都只在菜单展开时可见，留着等于同一个开关有两个位置。「显示朗读控制条」开关未动，它控制的是正文页上的朗读控制条，和这次移动的两个开关不是一回事。

新增 `test/ui/reader/read_menu_layout_test.dart`：断言两个开关在进度条下方（即底部菜单而非顶栏）、章节切换在图标行上方、图标行六个按钮齐全。断言用纵向位置而不是图标或文案，避免样式调整就误报。已反向验证——把朗读按钮挪回顶栏，测试确实转红。

## [1.0.34+130] - 2026-08-27

### 移除离线高音质 TTS 引擎（sherpa-onnx / KOKORO）

合成音质不达标，且它在 Windows 上其实一直没真正跑起来过。TTS 现在只有两种：**系统语音**（默认）和**在线引擎**。

- **这个引擎在 Windows 上是死代码。** `shouldFallbackLocalHqOnWindows` 对所有 Windows 用户都返回 true——打包的 DLL 暴露的 TTS C API 比解析到的 Dart 封装旧，创建 `OfflineTts` 会直接中止进程且 Dart 的 try/catch 拦不住，所以实际执行路径永远是回退到系统语音。它却带着 `onnxruntime.dll` 和 `sherpa-onnx-c-api.dll` 一起分发。
- 删除 `sherpa_onnx` 依赖（连带 `pubspec.lock` 里 9 个传递依赖和 `generated_plugins.cmake` 的 `sherpa_onnx_windows`）、常驻合成 Isolate、KOKORO 音色表、只服务离线合成的音频 LRU 缓存、`OfflineTtsTextSanitizer`，以及 `TtsEngineMode` 的 `localHq` 分支。TTS 书源页的模型目录配置和音色选择、阅读页控制条的对应入口一并移除。`tts_provider.dart` 从 2202 行降到 1443 行，三个源文件共净减 1018 行，另删除 53 行的文本清洗器及其测试。
- **发布包 26.3 MB → 18.6 MB，解压后 66 MB → 45 MB。** 本机那个 1.8 GB 的模型目录也不再需要。

**升级影响**：此前选过「本地高质」的用户会自动回落到系统语音——偏好里存的 `localHq` 匹配不到新枚举，`firstWhere` 的 `orElse` 承担迁移职责（已在该处注释说明，勿当冗余代码删除）。启动时还会清掉 `tts_offline_hq_model_path` 和 `tts_offline_hq_sid` 两个遗留键：模型路径是用户本机的绝对路径，不删会跟着备份和迁移一直走，而已无任何代码读它。迁移有测试覆盖，并在解压后的干净目录实测生效（日志出现「已清理离线高音质引擎的遗留设置」，无 KOKORO 初始化，零 ERROR）。

系统语音与在线引擎的行为、播放参数、阅读页朗读同步均未改动。

**构建提示**：`flutter clean` 会删掉 `third_party/flutter_tts` 需要的 NuGet 包，而该插件的 `CMakeLists.txt` 用 `find_program(NUGET_EXE NAMES nuget)` 在 `PATH` 里找 `nuget.exe`——仓库根目录那份不在 `PATH` 上，会报「nuget.exe not found」。清理后构建需先把仓库根目录加入 `PATH`。已记入 `docs/VERSIONING.md`。

## [1.0.33+129] - 2026-08-27

### 打包脚本的行尾与编码固定下来

- `.gitattributes` 增加 `*.ps1 text eol=crlf`。Windows PowerShell 5.1 会按 ANSI 读取没有 BOM 的文件，脚本里的中文注释和提示会变成乱码并直接报语法错误（本次开发中实际撞到过）。因此这类文件必须存成 UTF-8 with BOM，连带把行尾固定为 CRLF，避免检出后与开发时的字节不一致。无功能改动。

## [1.0.32+128] - 2026-08-27

### 对外分发的打包流程，以及一处会泄露开发机路径的提示文字

准备把绿色版发到 Gitee Release（再同步到 GitHub）时，发现直接压缩产物目录会连带发出开发机的内容。

- **「TTS 书源」页的模型目录对话框，提示文字里写的是开发机的真实路径** `D:\BigModel\legado_windows\TtsModel\...`。这行字对所有用户可见，已改成通用示例 `例如 D:\TtsModel\kokoro-multi-lang-v1_0`。
- **新增 `scripts/package_release.ps1`**，从产物目录复制副本再清理后压缩，不改动原目录，可反复运行。应用把可写数据放在当前工作目录下（`PathUtils.projectRoot`），所以在产物目录里运行过一次就会留下 `data\legado.db`（书架、书源、阅读进度、Cookie）、`data\legado_private.db`、`book_cache\`（章节与封面缓存）和 `logs\`（含绝对路径）；同目录还有与正式功能无关的 `legado_overlay_poc.exe`。脚本剔除这些，放进 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`README.md`，输出 `dist\legado-windows-<版本>-x64.zip` 并打印 SHA256。
- 打包前自检按**白名单**执行：顶层只允许产物文件和随包文档，多出任何东西就报错退出且不产出 zip。此前按 `.db`/`.log` 后缀排查的写法漏掉了空的 `book_cache\` 目录——枚举已知的坏东西会漏，白名单不会。
- zip 的版本号取自 exe 内嵌的 `FileVersion` 而非 `pubspec.yaml`，确保包名与「关于」页一致；两者不符时警告。
- `docs/VERSIONING.md` 补「对外分发」一节，含发布前确认清单与 TTS 默认行为说明。基线更新到当前版本（原文停在 `1.0.7+103`）。

**TTS 说明**：新装用户默认走系统 TTS，开箱即用，不需要模型文件。sherpa-onnx 离线高音质引擎是可选项，模型目录由用户自行指定、存在 `%APPDATA%` 下，不随包分发；保存的路径若不存在，只会让该引擎不可用，系统 TTS 照常工作。

**已核实无泄露**：仓库 504 个跟踪文件中无资料库、日志或缓存；`spec.md`、`tasks.md`、`checklist.md` 和 `windows/flutter/ephemeral/` 已被 `.gitignore` 覆盖；SharedPreferences 存在 `%APPDATA%\legado_windows\` 而非产物目录。已从解压后的干净目录启动验证，能自建资料库、日志无报错。

## [1.0.31+127] - 2026-08-27

### 补一条抽屉切页的回归测试

- 上一版把主菜单抽屉抽成独立 Widget 时，顺带调整了抽屉内标签页条目的点击顺序（先关抽屉再切页）。该路径此前没有测试覆盖，补上「点抽屉里的书源 → 抽屉关闭且书源页显示」的用例。无功能改动。

## [1.0.30+126] - 2026-08-27

### 主菜单和主导航按钮的点击卡顿

点击主菜单、在书架／发现／书源／订阅之间切换时有可感知的停顿。用带 400 个书源、120 本书的窗口测量（调试构建，绝对值偏大，相对差值有效），定位到三处重复劳动：

- **书源页和订阅页每次切走都被卸载，切回来整页重建。** 主页面用 `IndexedStack` 承载四个标签页，但只有书架页和发现页的 Widget 实例被缓存下来；书源页和订阅页因为要带上随窗口宽度变化的主菜单按钮开关，每次构建都现场新建，离屏时直接被换成占位空盒。结果是它们的 State 被销毁，切回来要重新 `initState`、重新查库、重新布局整张列表。订阅页尤其明显：它在 `initState` 里读一次订阅源，等于每次点「订阅」都查一遍库。改为记录访问过的标签页，让 `IndexedStack` 继续为它们产出真实页面。重复切到书源页的首帧从 179ms 降到 33ms。
- **四个页面在主页面的每一次重建里全量重建。** 书架搜索框每输入一个字都会 `setState` 整个主页面（只为切换清空按钮的显隐）。缓存页面 Widget 实例后，`IndexedStack` 拿到同一个实例就会跳过整棵子树；窗口跨越导航断点时才丢弃重建，所以窄窗口仍会拿回标题栏里的主菜单入口。
- **主题在每次阅读配置通知时重算。** `MaterialApp` 每帧取一次亮色和一次暗色主题，两次 `ColorScheme.fromSeed` 各要跑一遍 Material 3 色调板推导；而改字号、改行距、切夜间模式等任何 `ReadConfigProvider` 通知都会触发重建。这份计算只依赖（外观，明暗），已按这两个键缓存。

抽屉本身没有再优化的空间：首次打开 95ms、之后每次 30ms，差值是 Material 控件类的一次性预热，不是结构问题。

**兼容性与已知限制**：不改变任何界面外观和交互行为。代价是书源页与订阅页访问过后会常驻内存，与书架页、发现页原本的行为一致——换来的是不再重复查库和重新布局。上面的毫秒数来自调试构建，发布构建的绝对值会小很多，但重复劳动本身在两种构建里都存在。

## [1.0.29+125] - 2026-08-26

### 日志里不再重复打印整条正文规则

- 抓取正文时打出的 `ruleContent` 现在截断到 200 字符，并附上原始长度。此前是原样打全文：一条 `<js>` 正文规则动辄几 KB，而它对同一书源的每一章都是同一份，重复出现没有诊断价值，却会把真正的解析过程冲出可见范围。上一版预加载恢复生效后，每次进书会打四五遍（当前章加三章预载），问题被放大。
- 解析失败时仍会打出规则用于排查，那条路径原本就是截断的。这次只是让成功路径与它一致。

## [1.0.28+124] - 2026-08-26

### 调试日志不再被 drift 的资料库重复创建警告刷屏

- 切换隐私模式时，调试构建的控制台会打出一段「created the database class AppDatabase multiple times」警告并附完整栈。这是误报：隐私模式会同时持有公共库和私密库两个实例，而 drift 只按类型计数、不比对底层连接。两个实例指向不同的 SQLite 文件（`data/legado.db` 与 `data/legado_private.db`），各自独立，不存在警告里说的数据竞争或损坏风险。
- 切换模式时不关闭旧资料库是有意为之：阅读页、WebView 和平台插件可能仍有延迟回调，关掉旧连接会让这些回调访问失效句柄并导致进程退出。所以两个实例必然并存，该警告每次切换都会重复出现，把正在排查的日志冲掉。
- 现已按 drift 官方给出的方式关闭这条提示。仅影响调试输出，不改变任何资料库行为；发布版本原本就不会打印它。

## [1.0.27+123] - 2026-08-26

### WebView 书源的章节预加载恢复生效

- 修复部分书源完全不预加载下一章、每次翻页都要等一次完整网络请求的问题。这类书源在章节地址上带了 `{"webView":true}` 标记，此前只要带这个标记就一律不自动预加载。现在只有「标记存在**且**该站点仍可能走 WebView」时才跳过；站点一旦被判定过不了无头安全验证，后续请求本来就直接走普通请求、不进 WebView 队列，这种章节会正常预加载。
- 桌面端把 WebView2 的创建、加载、销毁全局串成一条队列（并发操作会让阅读器进程崩掉），所以后台预载的 WebView 会顶住前台正在读的那一章，跳过标记章节原本是为了避免这个。收窄后第一次进书仍然不会被无头 WebView 探测拖住，这层保护没有丢。上游没有这条跳过，因为它每个请求单独起一个 WebView，不存在全局队列。
- 新增预加载失败退避：同一章自动预加载连续失败 3 次后不再重试，与上游一致。此前会每次翻页都重排一遍注定失败的请求。用户主动打开该章、或下拉刷新该章后计数归零，不受退避影响。
- 预加载任务被新的阅读位置取代时返回的空结果不计入失败次数——那是我们主动放弃，不是站点拒绝。

## [1.0.26+122] - 2026-08-26

### 修复链式规则失配时把整页 HTML 当成结果

- 修复某些书源正文后面跟着一串「网站分页有时有问题不可用，换个时间刷新试试」的问题。这类书源的下一页规则是「选择器 + JS」的链式写法，当页面里没有对应元素时，JS 段本应拿到空值，此前却拿到了整页 HTML 并原样返回，被当成下一页地址；拼出的畸形地址让站点返回 400/414 错误页，错误页又被当作正文继续往下拼，一章能滚出十几次无效请求，正文末尾于是堆了十来段书源自带的提示文案。
- 现在链式的前一段失配时会把空值传给后一段，与上游一致。`||` 备选不受影响：失败的候选仍会回退到下一个候选，包括「候选本身是链式」的情形。
- 下一页地址的形态校验补到了单值取值路径（此前只有多值路径有），失配时不会再拿非地址的值去请求。
- 日志里的地址类输出统一截断到 200 字符。此前畸形地址会把整页 HTML 打进日志，正常信息被冲掉。

## [1.0.25+121] - 2026-08-26

### 书源声明的请求限速开始生效

- 书源里的「并发率」（`concurrentRate`）此前完全没有生效，现在会被遵守。这个字段由书源作者声明，用来避免把站点请求得太频繁而被封或被限速。搜索、书籍详情、目录、正文、漫画各条路径都已接入，与上游把限流接在统一请求出口的做法一致。
- 支持上游的两种写法：纯数字（如 `1000`，表示同一时刻只允许 1 个请求且两次间隔至少 1 秒）、`次数/毫秒`（如 `100/1000`，表示每秒最多 100 次、其间不限并发）。留空或写 `0` 表示不限速。
- 此前的解析用的是「并发数,间隔毫秒」这种逗号格式，与上游不一致，导致书源里的两种正确写法都解析失败并退化为不限速。
- **行为变化**：若你用的书源声明了较严的限速，批量缓存和多章预加载会比之前慢，这是书源作者的本意。若某个书源慢得不合理，可在书源编辑页把「并发率」清空。
- 限速状态按书源分组，不同书源互不影响。格式写错时按不限速处理，不会把请求卡死。

## [1.0.24+120] - 2026-08-26

### 修复倒序书源多页目录顺序错乱

- 修复倒序目录（`chapterList` 规则以 `-` 开头）在多页时章节顺序错乱的问题。这类站点通常把最新章节放在第一页，此前是逐页反序再拼接，得到的顺序是「第 4、5、6 章，第 1、2、3 章」这样的分段错位；现在改为拼接成完整目录后整体反序一次，与上游一致。
- 单页目录不受影响，两种做法结果相同——绝大多数书源是这种情况。
- 已缓存的目录需要在书籍详情页下拉刷新一次才会重新抓取。

## [1.0.23+119] - 2026-08-26

### 正文分页挡住翻页环

- 正文分页的判重从「只比对上一个地址」改为记录访问过的全部地址，与上游 `BookContent` 一致。此前 A→B→A 这类翻页环会一直循环到 10 页的保护上限才停，白等十几秒；目录侧在 `1.0.22+118` 已经改过，这次是把正文补齐到一致。

## [1.0.22+118] - 2026-08-26

### 修复目录章节重复一倍

- 修复部分书源目录里每章都出现两遍的问题。这类站点的「下一页目录」链接指向同一页的别名地址（例如 `/58/58260/` 与 `/58/58260_1/`），字符串不同但返回的内容相同，而此前只比对上一个地址，挡不住这种情况，整份目录就被追加了两遍——1 章的书显示 2 章，4 章的书显示 8 章。现在按章节地址去重，与上游一致。
- 无地址的卷标题按「标题 + 是否卷名」区分，不会把同名的不同卷误删。
- 同时把「下一页目录」的判重改为记录访问过的全部地址（此前只比对上一个），可以挡住 A→B→A 这类翻页环。
- 已缓存的目录需要在书籍详情页下拉刷新一次才会重新抓取。

## [1.0.21+117] - 2026-08-26

### 修复已登录书源仍取不到正文

- 修复登录过的书源正文依然空白的问题。站点连不上时，内置浏览器会把浏览器自己的网络错误页（`ERR_CONNECTION_CLOSED` 一类）当作页面内容交回来，长度可达几十万字符。此前只按「内容非空」判断成功与否，于是把错误页当成了正文，书源规则在错误页上匹配，结果全空——而这时普通请求往往是好的，它会复用你刚保存的登录/验证 Cookie。现在能识别出错误页并当作失败处理，回退到普通请求，登录态就用上了。
- 搜索、书籍详情、目录此前就能正常带上登录 Cookie（它们走的是普通请求），本次是把正文和目录的内置浏览器路径补齐到一致。
- 顺带修掉正文分页的一处连锁故障：规则没命中时，链式取值可能把整页 HTML 当成「下一页」地址，拼出一个包含整页内容的畸形 URL；站点回 400 错误后又拿这个响应继续拼，一章能套出十几次无效请求、白等十几秒。现在会先判断候选值是否像个 URL（含 HTML 标记、带换行、超长的一律丢弃）。

## [1.0.20+116] - 2026-08-26

### 正文分页抓取结束时不再打出像报错的日志

- 正文分页抓完最后一页时，日志里只有一条「所有规则均未匹配」，看着像解析失败，实际是本章已经抓完。现在会同时输出「无下一页，本章分页抓取结束」说明来由。纯日志改动，不影响抓取逻辑。
- 补充两条测试，锁定 `text.下一页@href` 在分页首页能取到下一页、在末页返回空。

## [1.0.19+115] - 2026-08-26

### 修复书源编辑页清空字段后保存无效

- 修复编辑书源时，把登录 URL 删空并保存，重新打开该书源旧地址还在的问题。原因是 `BookSource.copyWith` 对可空字段用 `值 ?? 原值` 的写法，无法区分「没传这个参数」和「显式传 null 表示清空」，于是清空动作被当成「保持原值」。
- 同一处缺陷影响编辑页所有可空字段，之前都清不掉：分组、注释、请求头、字符编码、搜索 URL、发现 URL，以及搜索/详情/目录/正文/发现各条规则。现在都能正常清空。
- 已存在的书源不需要重新导入，重新编辑保存即可。

### 更正上一版变更记录中的两处错误说明

- `1.0.18+114` 声称修复了 `text.关键词@href` 取不到值的问题——这个说法不成立。实测旧实现同样能取到正确的 href：候选里虽然混入了祖先元素，但链式取属性时会跳过不含该属性的元素，最终结果正确。
- 同一条还声称旧实现单次匹配要花 700 毫秒到 1 秒。实测在 5.7 万字符、408 个元素的正文页上，旧实现无匹配时约 2 毫秒、有匹配时约 18 毫秒，与新实现没有可观察差距。O(n²) 的推断在真实文档规模下不成立。
- `1.0.18+114` 的代码改动本身保留：只匹配元素自身文本与上游 `getElementsContainingOwnText` 一致，返回的是真正带 `href` 的 `<a>` 而不是一串祖先，语义更清晰。但它不修复任何已知故障，也没有性能收益，属于内部整理。
- 日志中 `text.下一页` 之后约 1 秒的间隔尚未定位，与上述规则实现无关。该间隔跨越两次不同的调用，需要开启「正文解析」调试日志才能确认落点。

## [1.0.18+114] - 2026-08-26

### 修复 `text.关键词` 规则取不到内容，且每章白等一秒

- 修复书源规则里 `text.关键词@href` 一类写法始终取不到值的问题。这类规则本应匹配「自身文字里含该关键词」的元素，此前的实现却把关键词的每一层祖先元素都算作命中，于是 `<html>`、`<body>` 排在最前面被取用——它们没有 `href`，规则必然失败。现在与上游 `getElementsContainingOwnText` 对齐，只匹配直接包含该文字的元素。
- 同一处修复顺带解决了明显的卡顿：旧实现对页面里每个元素都要递归拼接一遍全部后代文本，是文档规模的 O(n²)，正文页上单次匹配要花 700 毫秒到 1 秒。带正文分页规则的书源每翻一章都付一次这个开销。
- 影响范围是所有 `text.` 开头的规则（正文分页、目录、详情页均可能用到），三处相同实现已统一。
- 补上 `app_version.dart` 的版本号同步，`1.0.17+113` 漏改了这一处，界面显示的版本会停在 1.0.16。

## [1.0.17+113] - 2026-08-26

### 从阅读器返回详情页不再重复请求，续读位置不再落后一章

- 从阅读器退回书籍详情页时，不再重新抓取一遍详情页。此前每次返回都会把书名、简介、最新章节等整套字段重新联网取一次，而这些内容进页面时刚取过，属于纯粹的多余请求。现在只重新读取阅读进度。
- 修复退出阅读器后，详情页显示的续读位置比实际位置落后一章的问题。阅读器原先在页面销毁时才落盘进度，而销毁发生在返回动画结束之后，详情页的刷新已经先跑完了，于是读到的是上一次保存的旧值。现在返回按钮和 Esc 退出都会先把进度写入再返回。
- 页面销毁时的保存作为兜底保留，重复写入同一位置无副作用。

## [1.0.16+112] - 2026-08-26

### 开发文档更新

- 追溯"安全验证站点取不到正文"的引入点并记入 `docs/WORK_LOG.md`：该问题由 `0.10.10+76` 一行改动引入（超时后不再返回已取到的页面），1.0.0 正式版发布时已带此问题，最后一个正常版本是 `0.10.10+75`。同时写明为何不能简单回退那行改动，以及已采用的普通请求回退为何更合适。无功能变更。

## [1.0.15+111] - 2026-08-26

### 修复内置浏览器抓取会冲掉书源登录状态

- 修复用内置浏览器抓取页面时，会把书源已保存的登录 Cookie 覆盖掉的问题。此前每同步一次 Cookie，都用内置浏览器当前掌握的那一份**整份替换**已保存的记录；而无窗口浏览器每次都是全新的，通常只拿到站点刚下发的验证 Cookie，登录会话就这样被抹掉了。抓取遇到安全验证页时这个同步每秒执行一次，登录态很容易丢。现在改为合并保留，只更新同名项，不再删掉浏览器这次没看到的 Cookie。
- 顺带修掉同一个 Cookie 被重复存两份的问题（站点在不同域/路径下发同名 Cookie 时会出现）。已存下的重复项会在下次同步时自动清理，无需手动处理。
- 如果你的书源此前已经掉了登录态，请到书源管理里重新登录一次；本次修复能防止再被冲掉，但无法找回已丢失的记录。
- 内部整理：登录页原有的一份私有 Cookie 合并实现已改为复用公共实现，行为不变。

## [1.0.14+110] - 2026-08-26

### 修复安全验证站点取不到正文

- 修复带安全验证（Cloudflare 一类）的书源始终读不到正文的问题。这类书源在规则里要求用内置浏览器加载页面，而桌面端的内置浏览器是无窗口运行的，无法完成需要人工点击的验证，于是正文永远为空。现在内置浏览器取不到内容时会自动改用普通网络请求，复用已保存的验证通过凭据（`cf_clearance`），实测同一站点用普通请求可以正常取到内容。
- 目录获取走同一条修复；书籍详情与搜索本来就有这个回退，本次是把正文和目录补齐到一致。
- 同一站点一旦确认无头浏览器过不了验证，接下来 10 分钟内直接走普通请求，不再逐章重复空等。此前打开一本这类书，每章都要先白等约 4 秒才失败，连续预加载几章就是十几秒卡顿。
- 从阅读器退出时正在进行的加载不会再触发额外的网络请求，退出即停。
- 已知限制：若某站点的正文确实依赖浏览器执行 JS 生成，普通请求拿到的原始 HTML 仍可能解析不出内容——这种情况与修复前一样为空，不会更差。

## [1.0.13+109] - 2026-08-25

### 修复换源后仍从旧网站抓取正文

- 修复「批量换源 → 替换主域名」后，书籍仍从换源前的旧网站抓取正文的问题。原因是迁移时把旧目录缓存整份复制到新书籍名下，缓存里的章节地址仍指向旧域名。现在复制目录时会同步把章节地址迁到新域名，已下载的正文也按新地址重新建立索引，离线阅读不受影响。
- 只改写原本属于旧站的地址；章节里指向第三方站点（如图片 CDN）的地址保持不变。
- 兼容性：本次修复只作用于此后新执行的换源。此前换源留下的目录缓存仍是旧域名，请对相应书籍手动刷新一次目录（阅读器目录页下拉刷新）即可恢复。
- 普通换源（按书名作者在新书源搜索匹配）行为不变——那种换源的章节路径本就完全不同，不适用域名改写。

### 修复 Web Service 导入的书籍不在书架首位

- 修复从手机 Web Service 导入书籍后，新书没有排在书架最前面的问题。此前导入会沿用手机端记录的时间戳，导致新书按手机上的旧时间散落在书架中间。现在导入动作本身会被记为最新活动，导入完成即可在书架首位看到。
- 手机端的阅读进度时间保持原样，不会被导入动作覆盖，因此按阅读进度的显示不受影响。

### 缩短安全验证页的无效等待

- 书源站点返回 Cloudflare 一类安全验证页时，不再固定空等约 20 秒。后台浏览器无法完成需要人工点击的验证，现在最多重试 3 次即放弃并回退，阅读器不会再长时间停在加载状态。
- 已知限制：受此类验证保护的站点在桌面端仍然无法自动抓取正文，本次改动只是让失败来得更快、不再阻塞阅读；如需该类书源请改用其他书源或已缓存内容。

### 修复离线时章节预览取不到正文

- 修复书籍绑定了手机 Web Service 后，若该服务不可用，章节预览（翻页边界预览）不会回退到书源、始终为空的问题。现在与正文主流程一致，Web Service 和本机缓存都未命中时会回退书源。

## [1.0.12+108] - 2026-08-25

### 修复书籍详情页退出时的异常

- 修复从搜索结果打开书籍详情页后、在详情加载过程中返回，会抛出 `This widget has been unmounted, so the State no longer has a context` 异常的问题。原因是章节预加载在判断页面是否仍存在之前就读取了页面上下文。
- 该异常不影响已打开的书籍阅读，但会中断章节预加载，返回后再次进入详情页可能需要重新加载目录。

### 代码质量

- 修正书源导入页一处字符串插值写法，`dart analyze lib` 静态分析现已无任何告警。

## [1.0.11+107] - 2026-08-25

### 开发文档更新

- 核实换源 URL 迁移的两套实现后确认无需改动或合并，结论与依据记录在 `docs/WORK_LOG.md`；同时记录本项目数据库未使用外键约束这一事实，供后续开发判断。无功能变更。

## [1.0.10+106] - 2026-08-25

### 听书日志开关修正

- 悬浮窗日志改由设置中的「听书悬浮窗」开关控制，此前被误归到默认开启的「阅读器」开关，导致听书时逐句输出日志。该开关默认关闭，如需排查悬浮窗问题请手动开启。
- 听书时的悬浮窗日志文本改为仅在该开关开启时才拼接，减少长时间朗读的无用开销。

### 清理搜索结果诊断代码

- 移除正文搜索结果预览中遗留的 `[SearchTile]` 与 `[SearchTileBuild]` 诊断日志，这两条是此前排查搜索高亮时的临时输出，问题已解决。
- 移除未生效的搜索结果高亮参数；当前阅读位置所在的搜索结果仍由蓝色底色、蓝色序号圆标标识，高亮显示无变化。

## [1.0.9+105] - 2026-08-25

### 开发文档更新

- 在 `docs/WORK_LOG.md` 记录下一批日志与代码清理的调研结论，供多模型协作时接手。无功能变更。

## [1.0.8+104] - 2026-08-25

### 新增多模型协作交接日志

- 新增 `docs/WORK_LOG.md`，记录当前基线、进行中的工作、已定技术决策和不要改动的结论，供多个 AI 模型交替开发时交接；`AGENTS.md` 与 `docs/DEVELOPMENT_LOOP.md` 已要求每次交付同步更新该文件。

### 清理未使用代码

- 删除早期未接入的 `lib/ui/reader/page_view/` 翻页方案（`ReadPageView` 与 4 个 delegate）；翻页动画的实际实现一直是 `read_view.dart`，本次删除不影响任何翻页行为。
- `PageFlipStyle` 枚举迁至 `lib/ui/reader/page_entities/page_flip_style.dart`。
- 删除无引用的正文搜索弹窗 `text_search_sheet.dart` 和 `utils/error_handler.dart`；正文搜索的线上实现在阅读器抽屉和阅读页，未受影响。
- 修正 `AGENTS.md` 中过期的数据库版本、Provider 数量和阅读页行数。

## [1.0.7+103] - 2026-08-24

### 批量换源主域名替换

- 批量换源新增“仅替换主域名，不搜索”模式，适用于网站仅变更域名而书籍路径不变的情况。
- 该模式保留书籍 URL 的路径、查询参数和锚点，并同步更新所属书源、目录 URL 与书架主 URL。
- 换源时同步迁移书签、阅读记录、分组、章节、阅读统计、目录缓存、正文缓存和 Web Service 绑定，避免 URL 变更后本机数据断开。

## [1.0.6+102] - 2026-08-24

### 删除书源后的离线阅读修复

- 在线书籍现在会在读取 Web Service 前恢复普通书源已持久化的目录缓存，不再因书源删除或禁用而跳过已有目录。
- 书源已删除、手机 Web Service 未开启时，只要本机保留目录和正文缓存，仍可正常打开并阅读缓存章节。
- 仅当本机目录、手机服务和书源均无法提供章节时，才显示“书源已失效”提示。

## [1.0.5+101] - 2026-08-24

### Web Service 阅读离线优先

- 调整在线阅读目录加载顺序：本机缓存目录 → 手机端 Web Service → 书源目录，避免手机服务未开启时先产生无效请求。
- 命中本机目录快照后仍保留已绑定手机服务；仅当前章节正文不在本机缓存时，才继续尝试手机服务并最终回退书源。

## [1.0.4+100] - 2026-08-24

### Web Service 离线正文缓存修复

- Web Service 成功读取目录后，会将章节目录快照持久化到本机；不再只保存在当前阅读会话的内存中。
- 手机端未开启 Web Service 时，阅读器优先恢复本机目录快照，再按原章节 URL 命中已下载正文缓存；只有缺失章节才回退书源。
- 修复 Web Service 目录与书源目录 URL 不一致时，已缓存正文被误判为未命中的问题。

## [1.0.3+99] - 2026-08-24

### 批量缓存取消与搜索提示修复

- 修复取消批量缓存后，后台进度回调继续刷新已销毁弹窗而触发 `setState() called after dispose()` 的异常。
- 批量缓存取消会在当前请求返回后停止后续章节、进度回调和内存缓存写入，并记录明确的“批量缓存已取消”汇总日志，不再误报为完成。
- 修复发现页搜索结果返回按钮仍显示英文 `Back to search` 的提示文本，统一改为“返回搜索”。

## [1.0.2+98] - 2026-08-19

### 听书悬浮窗与正文进度联动修复

- 原生听书悬浮窗的纯歌词正文区域支持点击穿透，不再拦截后方软件；顶部控制/拖动条、缩放边框和设置面板继续可操作。
- 阅读器按 TTS 句子顺序建立一次性分页映射，逐句朗读、上一句和下一句操作跨页时会同步正文页，重复句子不会跳到错误位置。
- 阅读页 TTS 控制条增加直接收起按钮和“更多”菜单显示/隐藏入口；隐藏只影响控件，不会停止朗读，每次重新开始 TTS 时默认显示。

## [1.0.1+97] - 2026-08-19

### 修复隐私模式在线 TTS 配置不同步

- 在线 TTS 引擎改为应用级配置，不再随公共/隐私资料库切换而清空。
- 修复应用启动时在线 TTS 引擎名称已恢复但引擎定义未绑定，导致必须重新选择的问题。
- 保留书籍、书源、阅读记录和正文缓存的公共/隐私资料库隔离。

## [1.0.0+96] - 2026-08-07

### 1.0 正式版

- 发布 Legado 阅读 Windows 桌面端首个稳定版本，发布通道由 Beta 切换为 Stable。
- 完成在线书籍搜索、发现、详情、目录、正文获取、缓存和阅读进度等核心流程。
- 完成本地 TXT/EPUB 导入与阅读，支持 EPUB 原生段落样式、图片、脚注、锚点和全文搜索跳转。
- 完成书架最近阅读排序、书签、阅读设置、TTS、数据备份恢复和书源管理等基础能力。
- 建立 `1.0.0` 稳定兼容基线，后续兼容性和缺陷修复进入 `1.0.x` 版本线。

## [0.10.10+95] - 2026-08-06

### EPUB 长图连续分页修复

- 长表格、图表等 EPUB 图片不再因高度不足被整体推到下一页，避免标题单独占页。
- 图片保持原始宽高比例，并按可用页面高度连续切片，下一页接续显示剩余内容。
- 图片裁剪使用归一化源区域，兼容解码阶段缩放的大尺寸图片且不丢失底部内容。

## [0.10.10+94] - 2026-08-06

### EPUB 图片脚注与阅读性能修复

- 识别 `<a class="footnote"><img src="note.png"></a>` 类型的行内图片脚注，不再拆成居中的独立图片行。
- 图片脚注统一转换为可点击的“注”号，保留原始内部链接目标。
- 含注号的两端对齐行改为按样式分段绘制，减少逐字符 TextPainter 带来的卡顿。
- EPUB 缓存格式升级到版本 10，旧缓存会自动重建并应用修复。

## [0.10.10+93] - 2026-08-06

### EPUB 注号绘制与点击诊断修复

- 修复注号只增加分页宽度、但后续正文仍按原始 TextPainter 坐标绘制导致的视觉重叠。
- 注号和后续正文现在使用同一套布局宽度绘制，保留真实间隔。
- 收窄注号右侧点击容错范围，避免误触相邻正文或目录链接。
- 增加 EPUB 注号实际命中 target、目标章节和目标页日志，便于核对点击链路。

## [0.10.10+92] - 2026-08-06

### EPUB 注号间距与内部链接定位修复

- 修复连续 EPUB 锚点在分页时只保留后一个，导致正文点击注号后章节已找到但页面定位失败的问题。
- 分页器现在会保留同一段落上的多个锚点，body 锚点与页面锚点不会互相覆盖。
- 为脚注注号绘制预留完整的圆形标记宽度及前后间隔，避免注号贴住或压住正文。

## [0.10.10+91] - 2026-08-06

### EPUB 正文内部链接章节定位修复

- 修复 XHTML 的目录目标指向 `<body id="...">` 时，HTML 解析器无法通过 `getElementById` 找到 body，导致下一章正文与目标锚点仍被写入上一章缓存的问题。
- EPUB 缓存版本升级，已有书籍会自动重建正文缓存，正文内部链接将跳转到目标目录章节而不是上一章。
- 增加 body 根节点锚点所属章节回归测试。

## [0.10.10+90] - 2026-08-06

### EPUB 正文根节点锚点修复

- EPUB 的目录、脚注链接可能指向 XHTML 的 `<body id="...">` 根节点，解析时此前没有把 body 锚点写入正文缓存。
- 缓存版本升级并保留正文根节点锚点，修复 `part0004.html`、`part0008.html` 等链接无法跳转的问题。
- 修复目录分段遇到下一个文档的 body 根节点时错误吞入整个下一个文档，导致目录跳转提前一章。

## [0.10.10+88] - 2026-08-06

### EPUB 内部链接路径兼容修复

- 兼容 EPUB 链接目标与正文锚点之间存在 OPF 包根目录前缀差异的情况。
- 锚点所属章节和当前分页均使用规范化路径匹配，修复脚注点击提示“未找到内部链接锚点”。

## [0.10.10+87] - 2026-08-06

### EPUB 搜索定位再次修复

- 搜索改为使用与分页完全一致的可见文本，修复链接、锚点和样式标记造成的偏移不一致。
- 点击搜索结果后自动关闭导航面板，并记录目标页，确保定位结果立即可见。

## [0.10.10+86] - 2026-08-06

### EPUB 搜索结果跳转修复

- EPUB 搜索改为复用阅读器正文清洗规则，避免替换规则导致搜索命中偏移与正文分页不一致。
- 搜索跳转会剥离 EPUB 的块级、链接和锚点标记后再计算页面位置，修复结果计数更新但点击后跳转无反应或停留原页的问题。

## [0.10.10+85] - 2026-08-06

### EPUB 脚注间距与行内锚点修复

- 多位脚注编号改为合并绘制成一个圆角标记，避免每个数字单独画圈后互相挤压，并增加标记与前文之间的视觉间距。
- 支持 EPUB 将脚注目标写在 `a`、`span` 等行内元素上的情况，修复日志中的“未找到内部链接锚点”和对应跳转失败。
- EPUB 正文缓存版本升级，已导入书籍会自动重建旧缓存以应用新的锚点解析规则。

## [0.10.10+84] - 2026-08-06

### 书架最近阅读排序恢复

- 恢复书架默认的“最近活跃”排序：最近阅读的书籍回到最前面，尚未阅读的新书按添加时间参与排序，不再被旧书压到后面。
- 修复阅读进度更新后在书架内存列表中排序失效的问题。
- 持久化用户选择的书架排序方式，避免重启应用后排序设置恢复默认。

## [0.10.10+83] - 2026-08-06

### EPUB 脚注显示与内部跳转

- 识别 EPUB 的 `epub:type="noteref"`、`role="doc-noteref"` 和页内锚点，脚注标记保持与正文同行并以上标圆形样式显示。
- 阅读器支持点击脚注标记跳转到同章节或跨 XHTML/章节的注释正文，并修正居中、右对齐段落的链接点击命中位置。
- EPUB 缓存版本升级并自动重建旧缓存，补齐脚注链接、目标锚点在解析、分页和绘制链路中的元数据传递。

## [0.10.10+82] - 2026-08-06

### 书架与 EPUB 排版完善

- 本地导入书籍记录新增时间，默认按最近加入时间排序，新书显示在书架最前面。
- EPUB 解析保留 XHTML/CSS 的段落对齐信息，支持左对齐、居中、右对齐和两端对齐，缓存版本同步升级并自动重建旧缓存。
- 阅读器分页与绘制层消费 EPUB 对齐元数据，避免将原本右对齐或居中的内容统一排成左对齐。

本项目遵循 [`docs/VERSIONING.md`](docs/VERSIONING.md) 管理版本。版本格式为 `MAJOR.MINOR.PATCH+BUILD`；所有可交付修改都会递增 build number。

## [0.10.10+81] - 2026-08-06

### 阅读排版与本地文件导入修复

- 章节标题恢复居中显示，并继续支持长标题自动换行。
- 正文中的数字列表、“第X节”等内容不再误判为章节标题，修复部分首行异常居中或右移。
- 导入阶段拒绝零字节 TXT/EPUB 文件；已存在的无效 EPUB 打开失败时会提示重新下载，避免只显示模糊的空章节状态。

## [0.10.10+80] - 2026-08-06

### TXT 阅读排版对齐修复

- 章节标题默认改为左对齐，长标题按正文区域自动换行，避免内容溢出或出现意外居中。
- 段落最后一行不再参与两端对齐，匹配源项目的自然左对齐行为。
- 补充 TXT 分页排版回归测试。

## [0.10.10+79] - 2026-08-06

### EPUB 图片与图表显示修复

- EPUB 正文解析保留图片资源并在阅读器中按原始比例渲染，修复表格、图表被转换成纯文本后消失的问题。
- EPUB 缓存增加图片资源校验，资源缺失时自动重新提取。
- 删除本地书籍时同步清理 EPUB 图片缓存。

## [0.10.10+78] - 2026-08-06

### EPUB 缓存自修复

- EPUB 正文缓存增加源文件指纹校验，旧目录、缓存缺失、缓存损坏或 EPUB 文件更新后会自动重新解析。
- 合并正文读取和字数预加载的并发重建请求，避免同一本 EPUB 被重复解压并覆盖缓存。
- 删除本地书籍时同步清理 EPUB 缓存指纹文件，避免残留状态影响下次导入。

## [0.10.10+77] - 2026-08-06

### EPUB 本地阅读修复

- 修复 EPUB 缓存写入使用原始文件路径、阅读器读取使用 `local://` 书籍地址导致 hash 不一致，出现“缓存文件不存在”的问题。
- 阅读器不再把 EPUB ZIP 二进制交给 TXT 章节规则扫描，改为按 EPUB spine 解析章节并读取转换后的正文缓存。
- 兼容迁移旧版本生成的 EPUB 缓存；检测到旧的错误章节目录且正文缓存缺失时会自动重新解析，不要求用户手动删除书籍。

## [0.10.10+76] - 2026-08-05

### WebView 安全验证 Cookie 同步修复

- 在 WebView 页面加载前，将书源请求头或持久 Cookie 注入 WebView2 CookieManager，确保 cf_clearance 等验证 Cookie 与普通 HTTP 请求保持同步，修复详情和目录可访问但正文持续停留在 Cloudflare 验证页的问题。
- 安全验证超时后不再把验证页 HTML 当作正文交给规则解析，避免继续执行 .page-content、.chapterPages 等规则并产生无效重试；新增请求头优先级、Cookie 回退和参数转换回归测试。

## [0.10.10+75] - 2026-08-05

### 详情页书名与作者在线搜索

- 书籍详情页的书名和作者名支持点击，分别以书名或作者名打开在线书籍搜索并立即执行搜索，与源项目交互保持一致。
- 详情页搜索使用独立搜索状态，不覆盖主界面搜索页已有结果；新增部件测试覆盖关键词传递与状态隔离。

## [0.10.10+74] - 2026-08-05

### 在线 TTS 失败恢复与日志轮换

- 修复在线 TTS 连续合成失败后播放循环已经退出，但播放按钮仍只恢复旧音频播放器而导致无声的问题；现在会从当前句重新建立在线合成与播放会话。
- 在线 TTS 分段会过滤仅包含引号、感叹号等纯标点的片段，避免 Edge TTS 因无可朗读文字返回空数据并中断后续正文。
- 合成失败时自动跳过失败句并记录下一次恢复位置，连续失败暂停后再次播放可继续重新合成，不再停留在失效播放器状态。
- 将 Flutter 运行日志限制为 2 MiB 当前日志和 1 份历史日志；原生悬浮窗日志继续保持 1 MiB 上限，避免诊断日志永久增长。
- 增加在线分段、失败恢复判断和持久日志轮换回归测试。

## [0.10.10+73] - 2026-08-05

### TTS shutdown safety and native overlay diagnostics

- Fix the TTS provider disposal race by draining queued native audio operations before detaching and disposing the captured player, while interrupting stale synthesis and cancelling completion listeners first.
- Give each online TTS session unique Windows temp filenames, retain failed deletions for retry, and remove stale audio older than 24 hours on startup.
- Add a bounded native overlay diagnostic log with lifecycle stages, exception codes, and distinct user, Flutter-shutdown, parent-exit, and startup-failure reasons; unexpected companion exits now point to the log path.
- Replace the fixed bottom settings hit ranges with shared responsive button rectangles, keeping bold, italic, all alignment choices, reset, and return clickable at the 360-pixel minimum width.
- Extend text-encoding checks to native and Python sources and reject long question-mark placeholder runs before they reach logs or comments.

## [0.10.10+72] - 2026-08-05

### Configurable native overlay text colors

- Add a dedicated text-color row to the native overlay settings with Auto, Dark, White, and Warm Yellow presets, so reading text remains legible over light or dark desktop content at low opacity.
- Keep Auto following the selected overlay theme while manual text colors remain independent from theme changes; active and surrounding sentences use the selected color with font weight preserving the current-sentence distinction.
- Persist the text-color mode through Flutter preferences and synchronize it across the native IPC style channel, including reset behavior and native hit-test coverage.

## [0.10.10+71] - 2026-08-05

### Complete native overlay migration cleanup

- Remove the retired Flutter child-window UI, legacy message bridge, and obsolete frame preferences now that the native companion overlay is the only production path.
- Remove the desktop_multi_window dependency, generated Windows plugin registration, and the vendored third-party plugin sources, reducing package size and eliminating an extra Flutter engine/plugin lifecycle.
- Simplify reader-page overlay action handling so native TTS controls route directly through the serialized reader action path.

## [0.10.10+70] - 2026-08-05

### Overlay event and rendering performance cleanup

- Rebuild only the reader-page overlay controls when native-window visibility changes instead of refreshing the entire reading page, while preserving immediate close-state synchronization.
- Coalesce duplicate lyric-index and playback-state messages before they cross the isolate/pipe boundary, and remove the unused single-text forwarding wrapper plus unnecessary synchronous Future allocations.
- Keep native opacity changes visually live during dragging but emit persisted style changes only on release or capture loss, reducing layered-window IPC/event traffic from roughly three events per pointer step to one final update.
- Stop the unused demo timer in managed companion mode and add regression coverage for duplicate-message coalescing, cache reset after reopening, and bounded slider style events.

## [0.10.10+69] - 2026-08-04

### Synchronized overlay visibility and fully transparent backgrounds

- Keep the reader-page overlay button synchronized with the real companion-window lifecycle. Closing the native window now emits an explicit event, while process exits and programmatic shutdowns update a shared visibility notifier as a fallback.
- Allow the independent Background opacity slider to reach 0%, making the reading surface fully transparent while hover controls remain visible and usable.
- Preserve the 30% minimum for content and linked opacity controls so text does not accidentally become unreadable, and add regression coverage for zero-background persistence and close-event forwarding.

## [0.10.10+68] - 2026-08-04

### Linked and independent native-overlay opacity controls

- Keep the compact opacity slider linked by default: dragging it updates reading content and the overlay background together.
- Add an expand/collapse control beside the opacity row. Expanded settings expose independent Content and Background opacity sliders without disturbing the existing compact settings layout.
- Persist both values separately, migrate older single-opacity preferences automatically, and keep the existing IPC field compatible with older native clients.
- Apply content opacity to lyric text and background opacity to the reading surface while keeping toolbar and settings controls readable.
- Add regression coverage for preference migration, linked updates, native IPC style fields, and the real Windows overlay interaction path.

## [0.10.10+67] - 2026-08-04

### Precise background-image opacity and smoother chapter scrolling

- Replace the coarse background-image opacity readout with an editable integer percentage field. Values such as 49% and 51% can now be entered directly, the slider moves in one-percent steps, and every valid edit updates the reading background preview immediately.
- Keep asynchronously preloaded next-chapter content out of the stationary short-page view so a chapter title no longer appears suddenly after loading. The cached preview is still reused as soon as scrolling begins.
- Add a 48-pixel visual break at chapter boundaries while preserving compact continuous stacking between pages in the same chapter. Forward and backward scroll thresholds use the same boundary extent, preventing a snap when the chapter turn is committed.
- Add widget regression coverage for exact percentage input, input clamping, hidden idle chapter previews, and chapter-boundary scroll spacing.

## [0.10.10+66] - 2026-08-04

### Seamless TTS engine handoff

- Stop the backend that currently owns playback before applying a new TTS engine. Switching away from Windows system TTS now calls `flutter_tts.stop()` instead of only stopping the audio player, so the old voice cannot keep finishing the previous sentence.
- Ignore delayed start, pause, completion, cancel, and error callbacks from the previous system-TTS session after a switch. These stale callbacks can no longer overwrite online or local high-quality playback state.
- Resume the selected engine from the current sentence and the remaining text rather than restarting the entire page. Remove the fixed 100 ms restart delay and serialize repeated engine selections to avoid overlapping handoffs.
- Add regression tests for current-sentence resume text, completed-index clamping, and fallback behavior before sentence parsing is ready.

## [0.10.10+65] - 2026-08-04

### Safe seeking during synthesis and non-blocking overlay shutdown

- Interrupt stale online and local high-quality synthesis waits as soon as Previous Sentence or Next Sentence is pressed. A completed old request can remain cached, but it can no longer replace the newly selected sentence or start stale playback.
- Serialize all Windows audio-player stop, source, resume, and pause operations inside the TTS provider. Rapid sentence navigation can update the target immediately without overlapping native Media Foundation calls.
- Remove the overlay shutdown path's fixed 500 ms UI wait. Transport detachment is immediate, pending style persistence runs in the background, and the companion process receives a graceful shutdown before a 250 ms force-termination fallback.
- Add stress coverage for 200 serialized native audio operations, synthesis-wait interruption, and a real companion-window close that must return to the reader in under 200 ms.

## [0.10.10+64] - 2026-08-04

### Previous/next sentence controls and rapid-click protection

- Add Previous Sentence and Next Sentence buttons to the compact native overlay, alongside Play/Pause and Stop. The actions use the reader's existing engine-aware `skipPrevious` and `skipNext` paths and only seek while TTS is active or paused.
- Serialize native overlay action delivery before it reaches Windows system TTS, online audio playback, or local high-quality playback. Rapid stop, toggle, and sentence-seek clicks can no longer overlap plugin operations in the same event-loop turn.
- Add a native stress mode that routes 1,000 rapid clicks through the real seven-button hit-test/action path, plus a Dart stress test that delivers 200 actions concurrently and verifies only one handler runs at a time.

## [0.10.10+63] - 2026-08-04

### Stable hover controls and cleaner active text

- Keep the hover-control row entirely in the Windows client area and start window dragging manually from its blank portion. This prevents the client/non-client transition from immediately generating `WM_MOUSELEAVE`, which previously made the controls flash as the pointer moved over the content.
- Delay control hiding briefly and verify that the cursor has actually left the overlay before redrawing. Spurious leave messages after a layered-window refresh no longer hide and immediately recreate the controls.
- Remove the solid current-line highlight rectangle. The active sentence is now identified only by its stronger text weight and theme text color, reducing visual obstruction over the reading content.

## [0.10.10+62] - 2026-08-04

### Compact two-line overlay and live opacity preview

- Size the managed native listening overlay to the current font and line spacing so the normal view keeps only one two-line lyric block plus padding. Opening Settings temporarily expands the window, and Return restores the compact reading height without persisting the temporary settings-panel size.
- Apply the opacity value to the settings-panel background during pointer drag. The underlying desktop now shows through immediately while labels and controls remain readable, allowing the effect to be judged before leaving Settings.
- Return native style changes through the companion process event stream and debounce their persistence in Flutter. Opacity, font size, line spacing, text style, alignment, and topmost state now survive reopening instead of being replaced by stale preferences.

## [0.10.10+61] - 2026-08-03

### Native overlay compact controls and live adjustments

- Replace the full-width hover title bar with a compact, rounded five-button control card in the upper-right corner. It overlays the listening text instead of reserving a row, so entering and leaving the overlay no longer shifts content or makes the window feel wider than the text area.
- Keep a small unobstructed drag strip beside the compact controls, while playback, stop, topmost, settings, and close remain explicit client hit targets.
- Make opacity, font-size, and line-height sliders apply on mouse down and throughout pointer drag with Windows mouse capture. Reading-surface opacity and text style now redraw immediately instead of waiting for mouse release.

## [0.10.10+60] - 2026-08-03

### Content-first native overlay controls

- Apply the overlay opacity preference only to the reading-content surface and active-line background. The hover controls and settings panel now retain full opacity, so reducing background transparency no longer makes Play, Stop, Settings, or their labels difficult to use.
- Hide the native control bar by default so the overlay is visually content-only. Moving the mouse into the overlay reveals the playback/management controls; moving it out hides them again and returns the occupied top area to the reading content.
- Disable hidden-control hit targets and extend the native smoke test to confirm controls cannot be activated while hidden, while visible controls, theme chips, and the settings Return button retain their expected routes.

## [0.10.10+59] - 2026-08-03

### Native overlay settings return control

- Add a persistent Return button to the native overlay settings footer. It remains accessible when a short overlay window causes the settings panel to cover the toolbar, and it collapses the settings panel back to the listening view without affecting TTS playback.
- Extend the native hit-test smoke test to verify the Return control alongside the three theme chips and playback controls.

## [0.10.10+58] - 2026-08-03

### Native overlay text compositing and settings readability

- Replace direct GDI text painting into the layered bitmap with a glyph-mask compositor that blends every label into the premultiplied-alpha buffer using the active palette. This fixes the light/white text that remained unreadable on the Sky theme despite correct palette values.
- Format fractional slider values explicitly to one decimal place, fixing the line-height label that rendered as values such as `1.500000`/`500000` instead of `1.5`.
- Extend the Windows native smoke test to render Chinese glyphs through the new compositor, verify the formatted line-height value, and verify all three theme chips resolve to their intended hit targets alongside the Play and Stop controls.

## [0.10.10+57] - 2026-08-03

### Native overlay visual correction and control smoke test

- Correct the BGRA packing used by the native layered-window bitmap. The previous channel order inverted red and blue, which made the Sky theme render as a warm cream color and its blue highlight as orange.
- Retune the Sky palette for a calmer light-blue surface with navy text and a clear blue active sentence, preserving coherent contrast across the toolbar, body, highlight, and settings panel.
- Add a compile-time pixel-packing assertion plus a Windows native control smoke test. The test uses the real hit-test/click path and verifies that the Play and Stop hit regions emit `tts_toggle` and `tts_stop`; the existing integration path still verifies companion startup, lyric delivery, and shutdown.

## [0.10.10+56] - 2026-08-03

### Native overlay visual consistency and playback control

- Rebuild the native listening overlay around shared palettes, so its toolbar, reading body, current-line highlight, controls, sliders, and settings panel use one coherent visual system instead of independently hard-coded colors.
- Add three native themes: Sky (the new default), Midnight, and Lagoon. The theme selector is in the native settings panel and stores the chosen theme beside the existing overlay window settings.
- Make the active-line background fully palette-controlled, improving contrast and preventing the previous mixed brown/transparent appearance over the reader page.
- Change the native playback button to a state-confirmed toggle: it sends one command to the reader and changes from Play to Pause only after the TTS provider reports actual playback. Stop likewise waits for the real state callback, avoiding labels that drift from failed, queued, or paused TTS operations.

## [0.10.10+55] - 2026-08-03

### Windows online TTS crash and overlay opacity

- Confirm and mitigate the online TTS crash reported by Windows Error Reporting: the faulting module is `audioplayers_windows_plugin.dll` with access violation `0xC0000005` during Edge TTS segmented playback. Windows online TTS now plays a temporary `.mp3` file source instead of passing each network response through the plugin's unsafe in-memory byte-stream path.
- Reject incomplete Edge audio payloads before playback (the failing session returned a 105-byte non-audio fragment), retry synthesis, and never send malformed bytes to Media Foundation. Segment completion subscription and source replacement are serialized, and the native source is allowed to finish releasing before the next segment starts.
- Apply the lyrics overlay opacity at the layered-window level so the toolbar, controls, highlighted line, settings panel, and body share one transparent-window setting; rounded corners and visual highlights retain their intentional per-pixel shape.

## [0.10.10+54] - 2026-08-03

### Windows reader TTS native crash fix

- Fix the direct Windows `flutter_tts` native crash when the reader starts a new system-TTS session: with `awaitSpeakCompletion` enabled, the plugin called `stop()` before the first `speak()` and dereferenced an empty native result pointer. The plugin is now vendored at `third_party/flutter_tts` and safely completes a pending result only when one exists.
- Clear the pending native completion result after success or cancellation so subsequent stop/completion events cannot complete the same Flutter method result twice. Native synthesis errors are returned to Dart through the existing TTS error callback instead of escaping the coroutine.
- Add persistent reader/TTS start-stage markers (button, text assembly, voice loading, stop, speak) so any remaining native fault can be localized from `logs/legado-runtime.log`.

## [0.10.10+53] - 2026-08-03

### Windows reader TTS crash containment

- Confirm the reader crash is a process-level native `sherpa-onnx` ABI mismatch: the resolved Dart wrapper invokes TTS C API revision 27 while the packaged Windows DLL only supports revisions 1 through 17. Constructing `OfflineTts` terminates the process before Dart can write an exception log.
- On Windows, automatically switch the unavailable local high-quality engine to the system TTS engine before reading starts, persist that safe selection, and log the reason. The reader TTS button therefore remains usable instead of terminating the application.
- Keep the high-quality model configuration visible for later restoration after a verified matching native runtime is supplied; no user model files are deleted.

## [0.10.10+52] - 2026-08-03

### WebView reading stability and preload performance

- Serialize WebView2 controller creation, page loading, and disposal globally. A cancellation now marks the task as cancelled and lets the active request release the controller at a safe asynchronous boundary, preventing native lifecycle races that could terminate the reader process.
- Skip automatic next-chapter preload for chapters explicitly marked `{"webView":true}`. These chapters still load normally when the user opens them, but background preload no longer creates competing WebView2 controllers.
- Delay initial automatic preload and briefly yield between ordinary HTTP chapter preload requests, reducing contention with foreground pagination and page turning.
- Add controller initialize/release markers to the persistent runtime log so any remaining native crash can be localized to the WebView lifecycle stage.

## [0.10.10+51] - 2026-08-03

### Windows search, TTS, and overlay stability fixes

- Add an Android-compatible fallback for search responses that return book detail data directly instead of a result list, and restore a visible back action on the desktop search result page.
- Center the main window before it is first shown, preventing its brief appearance at the top-left corner during application startup.
- Persist runtime diagnostics to `logs/legado-runtime.log`, including Flutter errors, uncaught asynchronous exceptions, TTS failures, and overlay service events.
- Make native overlay playback/pause/stop actions report through the companion process standard output channel and keep controller failures from crashing the reader.

## [0.10.10+50] - 2026-08-02

### 原生听书悬浮窗正式接入

- 阅读器的“听书悬浮窗”已直接改用 Windows 原生伴生进程：真实 TTS 句子、当前高亮索引、字号和置顶状态通过本地命名管道发送，旧 Flutter 子窗口不再作为用户入口或自动回退。
- 原生伴生程序随 Windows 应用构建安装在主程序旁；以受管理模式启动时先隐藏，等收到真实样式和显示命令后再展示，避免出现启动瞬间的旧位置或白色标题栏。
- 原生窗口故障仅记录日志并保持 TTS 正常，不会退回旧悬浮窗；新增正式服务的 Windows 集成测试，覆盖启动、真实歌词命令和关闭路径。
- 尚未移除旧 Flutter 子窗口源码；它不再由用户操作触发，待真实游戏、多显示器和长时听书验收稳定后清理。
## [0.10.10+49] - 2026-08-02

### Windows 原生悬浮窗 IPC POC

- 原生悬浮窗 POC 新增仅当前用户可访问的 Windows 命名管道，使用 UTF-8 JSON Lines 协议并校验协议版本、请求标识和消息类型；未知消息仅返回错误，不会结束窗口进程。
- POC 可接收模拟的显示、隐藏、歌词上下文、字体大小、置顶与关闭命令，并把窗口框架、置顶交互和关闭事件回传给客户端；窗口更新在原生 UI 线程执行，管道线程不直接绘制窗口。
- 仍未从 Flutter 正式阅读器启动或连接该 POC，也未读取书籍、数据库、Cookie、隐私模式或 TTS 数据；下一阶段是受控影子运行，不是直接替换现有悬浮窗。
- 新增可复现的 IPC 冒烟脚本，覆盖握手、未知消息拒绝、歌词与样式投递以及 shutdown 后进程退出，防止伴生窗口留下残留进程。
## [0.10.10+48] - 2026-08-02

### Windows 原生悬浮窗迁移 POC

- 新增听书悬浮窗原生伴生进程的架构决策文档：Flutter 主阅读器保持不变，悬浮窗以独立原生进程和版本化本地 IPC 渐进迁移，明确隔离边界、降级策略和真实场景验收矩阵。
- 新增未接入正式朗读流程的 Win32 原生悬浮窗 POC：验证每像素透明圆角、无边框系统拖动/缩放、DPI 变化、置顶、位置恢复和当前句高亮，不影响现有 Flutter 悬浮窗与阅读/TTS 行为。
- 当前 POC 只使用模拟歌词数据，尚未实现 IPC 或替换正式悬浮窗；构建成功不代表拖动、缩放和多显示器场景的人工验收已完成。
## [0.10.10+47] - 2026-08-02

### 听书悬浮窗原生重绘稳定性修复

- 将悬浮窗仅移动与改变尺寸分开处理：尺寸不变时不再触发子视图布局、圆角区域重建或额外重绘，减少拖动时的闪烁和帧间抖动。
- 悬浮窗尺寸变化时禁止 Windows 擦除客户区白色背景，圆角区域更新不再强制同步重绘，并主动请求 Flutter 重绘新尺寸表面，降低调整大小时短暂白屏的概率。
## [0.10.10+46] - 2026-08-02

### 听书悬浮窗交互与桌面歌词修复

- 修复字体调节面板在较矮悬浮窗内的 RenderFlex 溢出：设置区现在受可用空间约束并可滚动，不再因调字号、行距等设置挤爆正文区域。
- 修复 Windows 高 DPI 下悬浮窗移动和缩放距离偏短的问题：子窗口 `setFrame` 统一把 Flutter 逻辑像素转换为当前显示器物理像素，并在切换 DPI 时更新比例；窗口更新频率降至约 40 FPS，减少拖动平台调用造成的卡顿。
- 悬浮窗从单句文本改为有限上下文桌面歌词：当前朗读句高亮显示，窗口可用高度增大时会自动显示更多前后句；只传输当前句附近的上下文，避免长章节反复跨窗口传输全部文本。
## [0.10.10+45] - 2026-08-02

### 听书悬浮窗无边框与位置恢复修复

- 听书悬浮窗改为仅针对 `lyrics_overlay` 子窗口创建的无边框 Windows 弹窗，移除系统白色标题栏和非客户区；窗口本身裁剪为与内容一致的圆角区域，圆角外不再露出黑色底层。
- 保留顶部 Flutter 控制栏作为唯一拖动区域、右下角作为缩放区域；拖动或缩放时以短延迟持久化位置与尺寸，并在关闭时再次保存，重新打开会恢复最后状态。
- 未修改主窗口样式、其他独立窗口或阅读/TTS 流程；悬浮窗置顶继续只作用于对应的已创建子窗口。
## [0.10.10+44] - 2026-08-02

### 听书悬浮窗游戏场景支持

- 悬浮窗默认采用 Windows 系统置顶，并在标题栏提供图钉开关；状态会保存，便于在无边框游戏、办公软件或浏览器前台时继续查看与控制听书。
- 置顶仅通过已创建的悬浮窗 ID 操作对应原生窗口，不再依赖前台窗口猜测或修改主窗口样式。
## [0.10.10+43] - 2026-08-02

### 听书悬浮窗长期体验完善

- 听书悬浮窗会持久保存位置与尺寸，重新打开后恢复；异常位置与尺寸会限制到安全范围，避免旧配置导致窗口异常缩放或落到极端坐标。
- 右上角“调节”面板新增字体大小、行距、粗体、斜体和左中右对齐，透明度也会保存；设置后立即应用到当前朗读文本。
- 子窗口关闭会通知主窗口仅清理状态，不再由主窗口重复关闭已经销毁的原生窗口；位置变更同步回主窗口配置，降低独立窗口状态不同步风险。
## [0.10.10+42] - 2026-08-02

### 听书悬浮窗稳定性与诊断

- 移除悬浮窗通过 `GetForegroundWindow` 改写 Win32 样式的做法，避免误取主窗口句柄；Windows 保留系统原生标题栏和窗口边框，可直接调整尺寸。
- 拖动仅限顶部控制栏，新增右下角缩放手柄；窗口位置和尺寸更新改为每帧合并、串行提交，避免拖动期间并发调用原生 `setFrame` 导致崩溃。
- 修复 Windows 调用仅 macOS 支持的 `resizable` 接口和未 await 的窗口控制调用；关闭与控制消息均记录异常。
- 新增“听书悬浮窗”细分调试开关，子窗口日志会转发到主窗口的日志查看页。关闭“调试模式”即可停止 debug 日志。
## [0.10.10+41] - 2026-08-02

### 隐私模式原生资源稳定性修复

- 将 TTS Provider 从会随隐私资料库切换销毁的 Provider 作用域提升到应用会话根节点；切换隐私模式时保留 Flutter TTS、音频播放器与高质量朗读 Isolate，不再与阅读页的异步停止播放发生释放竞态。
- TTS 在线引擎列表会在切换后按当前资料库重新加载，公共与隐私资料库的在线 TTS 配置仍分别读取。
- 该修复针对退出隐私模式时没有 Dart 错误日志的原生进程闪退路径；仍需实际操作确认。
## [0.10.10+40] - 2026-08-02

### 隐私模式退出稳定性修复

- 隐私模式切换改为公共资料库与隐私资料库各保留一个进程内连接，退出时只切换界面数据作用域，不再关闭刚退出模式的 SQLite。
- 旧阅读页、WebView、平台插件和统计写入的延迟回调可安全在原资料库完成，避免访问已关闭连接造成 Windows 进程闪退；应用整体退出时才统一释放两套资料库连接。
- 快速进入后立即退出隐私模式会以最后一次模式状态为准完成切换。
## [0.10.10+39] - 2026-08-02

### Web Service 缓存与隐私模式稳定性

- Web Service 书籍的用户主动“批量缓存”现在先读取电脑本机缓存，再请求手机 Web Service；手机无正文或不可用时才回退电脑端原书源，避免无谓的网页抓取，同时保证缓存任务可补齐章节。
- 退出或快速切换隐私模式时，应用会先卸载旧资料库的页面与 Provider，并等待已发起的阅读统计写入完成后再关闭旧 SQLite，降低旧 DAO 访问已关闭资料库导致闪退的风险。
- 阅读统计继续按公共资料库与隐私资料库物理隔离；统计页会明确显示当前资料库，避免两种模式的数据产生混淆。
- 新增 Web Service 批量缓存优先级、缓存命中跳过、阅读会话写入收尾和统计隔离回归测试。
## [0.10.10+38] - 2026-08-02

### Web Service 阅读性能修复

- Web Service 书籍正文改为先读取本机持久化缓存，未命中才请求服务端缓存，避免已缓存章节重复等待网络。
- 后续章节与滚动边界的后台预加载在 Web Service 模式仅访问本机缓存或 Web Service，不再自动回退原书源 WebView，避免多页正文规则在后台连续加载网页造成卡顿。
- 用户实际打开章节时，若本机和 Web Service 均无内容，仍保留原书源回退，保证可读性。

## [0.10.10+37] - 2026-08-02

### 书源 JSON 兼容性修复

- 修复嵌套 JSON 书源导入：`header`、规则、变量等对象或数组会自动序列化为兼容字符串，再写入书源数据库。
- 数字与布尔字段兼容字符串格式，异常数组成员会明确提示所在条目，避免自动生成 JSON 解析器直接抛出类型转换错误。

## [0.10.10+36] - 2026-08-02

### 主界面与书源导入修复

- 发现页标题栏移入右侧内容区，宽窗口侧边导航从窗口顶部连续显示，不再被全窗口标题栏截断。
- 订阅页移除外层“订阅”与内层“订阅源”的双标题结构，仅保留内容区“订阅源”标题栏；窄窗口仍可从标题栏打开主菜单。
- 展开侧栏移除与常驻“主菜单”文字重复的悬停提示，紧凑侧栏继续保留图标提示。
- 书源导入新增本地 `.json` 文件选择，并将粘贴、网络和文件导入统一为直接批量导入，数组文件不再只预填第一条。
- 编辑兼容来源时，未知 `bookSourceType` 按源项目规则安全回退为默认文本类型，避免下拉框断言崩溃。
- 新增发现页、订阅页、宽窄导航及未知书源类型回归测试；未修改阅读、滚动、选字、书源规则或 TTS 逻辑。

## [0.10.10+35] - 2026-07-31

### 主页面体验一致性

- 书架页改为与书源管理一致的内容区结构：标题栏显示“书架”，搜索框移到标题栏下方，侧栏不再被全窗口搜索栏截断。
- 展开侧栏时主菜单入口显示图标和“主菜单”文字；紧凑侧栏继续使用图标和悬停提示。
- 宽窗口书源页隐藏重复的内层菜单按钮，只保留侧栏入口；窄窗口仍在书源标题栏提供主菜单按钮。
- 新增宽窄窗口布局回归测试；未修改书架数据、筛选、封面加载、书源管理或阅读逻辑。
## [0.10.10+34] - 2026-07-31

### 应用外观与体验

- 设置页新增“界面与外观”，可在“安静书房”“紧凑工具”“编辑排版”三套应用外观间切换，并支持深色模式。
- 应用外观选择会持久化并在启动时恢复；无效旧配置安全回退到默认方案，首次加载通知延后以避免在 build 阶段刷新 Provider。
- 明确区分“应用外观”和“正文阅读主题”，后者只调整正文配色与排版；紧凑工具方案在宽窗口保持紧凑侧栏，避免标签挤压。
- 本阶段未修改阅读器分页、滚动、选字、章节衔接、书源规则或 TTS 状态机。
## [0.10.10+33] - 2026-07-29

### 修复与界面一致性

- 修复设置隐私密码时 PBKDF2 isolate 闭包意外捕获 Provider 监听器链，导致 Drift 数据库对象不可跨 isolate 传递的异常。
- 统一主菜单入口：宽窗口由侧边导航顶部打开菜单，窄窗口由 AppBar 打开；书源页的独立 AppBar 也接入同一入口，避免重复、缺失或风格不一致的菜单按钮。
- 抽屉导航改为与常驻侧栏一致的中性主题、紧凑品牌区和胶囊式选中状态；未改动页面路由、书源、阅读器或听书逻辑。

## [0.10.10+32] - 2026-07-29

### 界面与流程

- 开发规范新增稳定性优先的协作与迭代边界：有限并行、可验证验收和明确停止条件，不以视觉炫技作为持续改动理由。
- 书籍详情页接入主题布局令牌和 Lucide 图标语义映射，统一封面失败回退、信息标签和书源信息的主题色。
- 详情页操作区使用自适应页面边距，并为主要按钮文案增加溢出保护；未修改目录加载、书源、阅读入口或缓存逻辑。

## [0.10.10+31] - 2026-07-24

### 界面改进

- 接入 Lucide 图标语义映射层，并完成主导航、侧边抽屉和书架操作图标迁移。
- 宽窗口使用侧边导航栏，窄窗口继续使用底部导航，保留原有页面缓存和业务流程。
- 书架开始使用候选布局令牌和主题语义色，减少硬编码颜色与圆角。
- 修复启动阶段在 `runApp` 前等待窗口 ready 状态造成的互等，避免 `flutter run` 进程存在但主窗口始终不显示。

## [0.10.10+30] - 2026-07-24

### 界面基础

- 新增集中式应用主题入口和三套候选布局令牌，为书架与书籍详情的渐进式视觉改版建立底座。
- 默认主题继续使用现有蓝色 Material 3 配色，不改变阅读器、Provider、路由或 TTS 行为。

## [0.10.10+29] - 2026-07-24

### 工程流程

- 固化视觉设计、长时阅读与听书的性能红线和验收要求。
- 强制所有仓库修改同步版本号、变更记录、本地 Git 提交和远程 Git 推送。

## [0.10.10+28] - 2026-07-24

### 修复

- 跟进最新版 Edge TTS 协议，改用可控的 WebSocket Upgrade 握手；首次返回 403 时同步微软服务器时间、重新生成安全令牌并自动重试，修复直连朗读失败。

## [0.10.9+27] - 2026-07-20

### 修复

- 修复切换隐私资料库时旧搜索会话仍访问已关闭数据库，导致发现页出现 Drift 连接异常的问题。

## [0.10.8+26] - 2026-07-20

### 修复

- 修复滚动模式在静止于短页时仅绘制当前页，导致后续章节内容被整屏空白隔开的问题；现在与源项目一致持续绘制相邻两页。

## [0.10.7+25] - 2026-07-20

### 改进

- 参考源项目补齐滚动模式的垂直拖动：上滑、下拉可连续浏览相邻页和跨章节预览，同时保持长按选字与横向翻页互不冲突。

## [0.10.6+24] - 2026-07-20

### 修复

- 修复书架页在构建阶段刷新 Provider，触发 `setState() or markNeedsBuild() called during build` 断言的问题。
- 滚动翻页改为连续绘制当前页、相邻页和再相邻页；短页连续出现时不再只显示两页而产生明显空白。
- 滚动阅读提前缓存上一章末页，改善在线书籍向上跨章节时等待加载造成的衔接中断。

## [0.10.5+23] - 2026-07-19

### 修复

- 修复在线和离线阅读的短页仍按屏幕高度滚动，导致下一页尚未提交时出现整屏空白的问题。
- 滚动跨页阈值改为当前正文页的实际内容高度，并增加单次滚轮跨越短页的回归测试。

## [0.10.4+22] - 2026-07-19

### 修复

- 参考源项目按相邻页实际正文高度连续衔接滚动内容，避免短页滚动时出现大面积空白。
- 修复滚动预览同时向当前页和预览页应用同一选区导致的“触点在上方、实际高亮在下方”问题。
- 添加替换规则时逐行去除选中内容的段首缩进和段尾空白，避免不可见字符进入匹配规则。

## [0.10.3+21] - 2026-07-19

### 修复

- 修复滚动翻页预览按短页正文高度衔接造成的上下大块留白和章节内容错位。
- 新增替换规则保存后立即重新处理当前章节正文，保留阅读进度，无需退出阅读页。

## [0.10.2+20] - 2026-07-19

### 修复

- 修复阅读器文本选中与替换规则预填充可能因标题、粗斜体样式或居中排版出现偏移的问题。
- 优化边缘区域的长按选择：轻微移动不再抢占为翻页手势，降低误触上一页的概率。

## [0.10.1+19] - 2026-07-19

### 修复

- 修复 Flutter 3.44 下 `desktop_multi_window` 在应用启动阶段访问原生窗口句柄导致 Windows 桌面端崩溃的问题。
- 将歌词浮窗插件的主窗口绑定延后到首次创建子窗口，避免 `flutter run` 构建成功后立即退出。

## [0.10.0+18] - 2026-07-19

### 开源合规

- 补充根目录 GPLv3 许可证、项目版权与上游致谢、内嵌第三方组件许可证声明和发布核对说明。

## [0.10.0+17] - 2026-07-19

### 新功能

- 增加隐私模式：密码解锁后进入独立资料库，默认启动时始终处于公共模式。
- 私密书籍、书源、阅读记录、规则和缓存与公共资料库分离；支持忘记密码后清空私密资料库并重新设置。

## [0.9.0+16] - 2026-07-18

### Beta 基线

- 建立应用版本号、变更记录、Git 标签和发布准入流程。
- “关于”弹窗与设置页统一显示 `0.9.0+16 (Beta)`，并通过自动化测试防止与打包版本不一致。

### 已纳入本基线的近期改进

- 修复书源规则编辑器中已有内容无法连续编辑、空规则字段显示示例文本、扩展字段被覆盖等问题。
- 修复发现页到详情页的书名/作者信息传递问题，并持续完善小说、漫画等书源流程。
- 优化阅读器正文长按选择与边缘翻页手势：中央区域拖动不翻页，长按选择不会触发翻页。

### 当前发布定位

- 当前为 **Beta**，尚未达到 `1.0.0` 正式版准入条件。
- 后续优先完成真实书源全流程回归、阅读器性能与无响应问题排查、Windows Release 安装包验收。
