# EPUB 引用定位与 Windows 文件拖入

日期：2026-11-08。起点 master / fb94917c，源码及 BAT 目标 EXE 均为 1.0.90+186；远端只读核实为 b0f3333c。工作区起初没有已跟踪修改；原有未跟踪书籍、BAT、日志和审查文件保持。交付版本 1.0.91+187，仅本轮两个需求。

## 1. 引用跳转定位

链路：`ReadView._handleTapUp` → `ReadPage._handleEpubLinkTap` → 同章 `_findEpubAnchorPage` 或跨章 `findEpubAnchorChapter` / `_loadChapterContent` → `_jumpToEpubAnchorPage` → `TextPage.withReferenceHighlight` → `_epubLinkHighlight` → `ReadView._revealEpubLinkHighlight`。正文定位用既有锚点/行范围；列表条目沿上轮已核实范围跨页延续，目标源解析、范围、编号和两秒计时未修改。

根因有三处：旧定位仅在已有非零滚动预览时生效；只检查锚点首行，已可见的底部目标直接返回；通知先于父页面重建，新页尚未传到 ReadView 时检查的是旧页。不是 EPUB/CSS/分页算法异常。

本次只修改 `read_view.dart` 的引用反馈定位：在目标页重建后的帧末执行一次，根据完整页内高亮及已分页的两张后续页计算区域中心；复用现有 `_scrollVisualOffset`、相邻页预览和行高度。可视正文高为 RenderBox 高度减上下 padding，偏移不超过实际已有正文和相邻页范围。超过视区的长引用保留开头；章首/章末空间不足时不造空白、不请求别章填充，也不重新分页。页首可用已有上一页空间。仅连续滚动模式应用居中，固定分页模式保持原页布局。

普通进度/书签、搜索 `_jumpToSearchHit`、翻页及外部链接不触发此定位通知；没有新增通用跳转系统。清除高亮仅重绘，保留已经调整的位置，手势继续使用原有偏移命中机制。

固定 400×300、上下 padding=20 的组件对照（单位：逻辑像素）：

| 场景 | 旧偏移 | 新偏移 | 验证 |
|---|---:|---:|---|
| 当前页末尾两行，后续正文足够 | 0 | 80 | 两行区域中心为150，page身份不变 |
| 页末一行加续页三行 | 0 | 140 | 完整四行区域中心为150 |
| 高亮超过视区 | 0 | 210 | 从引用开头阅读 |
| 后续仅剩一行 | 0 | 10 | 最大滚动量10，不制造空白 |
| 最后一页无后续 | 0 | 0 | 保持真实末尾 |
| 页首两行且有上一页 | 0 | -100 | 复用上一页正文 |
| 固定分页、无引用通知的普通换页 | 0 | 0 | 原行为不变 |

新增7项定位测试在旧代码上6失败/1通过，修复后全部通过；相关引用/像素/链接/滚动手势合计37通过。原有三个“只恢复可见/保持偏移”像素测试按用户新要求改为明确中心坐标（-10、-110、90），仍检查搜索词、清除效果及高亮外像素，不放宽为任意位置。

## 2. Windows 文件拖入

原实现有 FilePicker 多选、`BookshelfProvider.batchImportFiles`、`LocalBookImportService.addBookFromFile`，没有主窗口文件拖入入口。实际支持 TXT、EPUB；导入阶段保存路径、文件名提取的书名/作者和时间，正文格式解析在打开时执行。原流程拒绝缺失、零字节及不支持扩展名；以 `local://文件路径` 为身份查重，命中直接返回，不覆盖数据库记录。继续使用此规则，不新增内容哈希去重或文件复制。

实现：`BookDropTarget` 在主 HWND 和 Flutter 子 HWND 注册 `DragAcceptFiles` 与局部 subclass，接收 `WM_DROPFILES`，用 `DragQueryFileW` 动态长度读取整个文件列表，RAII 调用 `DragFinish`；沿已有 UTF-16→UTF-8 工具经 `legado/book_drop` MethodChannel 传给 Dart。系统 shell32/comctl32 链接，无新 Flutter 包或第三方依赖。

`DesktopBookDrop` 随当前资料库页面挂载/释放；等待导入时拒绝并发拖入并提示稍候。同帧替换时旧监听不会清掉新监听。收到列表后区分不支持格式和文件夹（仅忽略，不扫描），有效路径交给原 `batchImportFiles`；一个文件失败不影响其余文件，结果给出成功处理/失败/格式提示。重复文件按照既有规则计入已处理，提示明确“已在书架的文件保留原数据”，不声称重复文件是新添加。

`main.dart` 只挂载此监听并使用现有全局 ScaffoldMessenger。手动选择、导入服务、Provider、DAO、数据库表及元数据处理代码均未改变。

自动化涵盖：单文件、多文件及大写扩展名，混合不支持格式/文件夹，空文件/缺失文件，异常后重试，重复文件整条数据库记录相等，手动入库后重复拖入、拖入后手动批量入口，忙碌提示，平台错误参数，卸载后不接收，同帧资料库页面替换。使用内存数据库和隔离临时文件；这里测的是现有“添加”阶段，非 EPUB 解压解析性能。

原生 C++ 测试使用不显示的父/子窗口和合成 HDROP，实际验证两种 HWND、中文、多文件、超过 MAX_PATH 的路径、启用/禁用和析构释放。它不是资源管理器人工拖放验收。Microsoft API 和 Flutter 平台通道官方资料快照及 SHA 在本轮 evidence/native-api-references.json。

## 3. 文件与验证

产品变更：`lib/ui/reader/read_view.dart`；`lib/ui/bookshelf/desktop_book_drop.dart`、`lib/main.dart`；`windows/runner/book_drop.{h,cpp}`、`flutter_window.{h,cpp}`、`CMakeLists.txt`。测试变更：`test/reader/epub_reference_position_test.dart`、`epub_link_highlight_paint_test.dart`、`test/ui/desktop_book_drop_test.dart`、`test/native/book_drop_test.cpp`。另同步版本、CHANGELOG、WORK_LOG、日常运行记录及本报告。

隔离工作区：`build/reader-experience-20261108/workspace`，APPDATA/LOCALAPPDATA/USERPROFILE/TEMP 均隔离。测试源码字节核对见 `evidence/validated-source.json`；测试、分析、构建命令和耗时见 `*-run.json`，汇总见 `docs/reader-experience-2026-11-08/validation.json`。完整测试1522通过/20环境跳过，严格静态分析0问题；原生测试通过。测试开发中一次因测试内文件IO停在fake_async而主动终止，修正测试调度后通过；初次分析的一个测试mock返回值警告已修复。相关失败日志保留，不作为产品验收通过证据。

最终 EXE 版本、哈希和变化清单见本轮 `evidence/runtime-after.json`。构建原 BAT 的 `build/windows/x64/runner/Release/legado_windows.exe`，工作目录仍项目根，不改 BAT 参数。旧运行文件在 `backup/runtime/`，正式 `dist/` 未更新。保护快照覆盖真实数据库、缓存、偏好、原书和 BAT；交付前后逐文件核对。

Git 按显式文件白名单暂存，中文本地提交；正常推送一次并保留原安全钩子。为避免上轮fresh clone下载故障，仅为推送隔离工作区预置本机已有且SHA等于sqlite3包预期的原生DLL，原钩子仍自行校验并执行严格分析和全量测试，没有修改依赖或绕过校验。Bundle 包含完整历史，实际恢复后核对 HEAD、源文件并执行 `git fsck --full`。提交、单次推送状态、Bundle路径/hash及恢复证据以本轮 `evidence/git-delivery.json` 和交付回复为准，不预先写成功。

## 4. 人工验收与边界

本轮 GUI=0，未通过 BAT 启动真实阅读器；不把隐藏原生消息测试或 Flutter 组件测试当作真实界面验收。用户此前确认的是上轮高亮范围，本轮位置和拖放体验尚待验收。

最小人工步骤：
1. 用原 BAT 启动，关于页确认1.0.91+187；连续滚动模式点击页底参考，检查完整区域尽量居中；测试末尾、跨页引用及两秒后清除，随后滚轮/翻页和搜索正常。
2. 从资源管理器拖入一个TXT，再批量拖入TXT/EPUB；重复拖入已有书籍，检查数量/进度/书签不变。
3. 混入不支持格式、空文件与文件夹，检查提示及有效文件成功；再用原手动添加入口确认正常。

已确认并修复：引用只保首行可见及重建时序，Windows缺少拖入入口。已自动验证：居中/clamp/跨页/原行为、入库与失败保护、原生消息生命周期。尚未验证：资源管理器真实拖放、实际屏幕视觉/高DPI和窗口重启体验。固定分页不移动正文布局，目录扫描、PDF、新格式、数据迁移及其他模块优化均不在本轮。
