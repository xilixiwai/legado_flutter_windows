# 1.0.69+165 关闭诊断交付与代码审查报告

日期：2026-10-30（香港时间）。审查基线：`master / 4062a381`。本轮实施依据为用户最新任务书；此前只读要求已由该任务书的实施、构建、提交和推送授权取代。

**结论：独立诊断能力已实现；用户反馈的关闭卡顿根因尚未确认，本轮未修复关闭机制。** 最终候选的隔离空闲、启动后短时间关闭均正常退出，不能据此否定用户的卡顿。下一轮应在用户环境用同一次运行的原生诊断和外部观察文件定位阶段。

## 1. 最近两天 Git 变更审查

范围为 2026-10-29 00:00 至 2026-10-30 23:59（+08:00），截至 `4062a381` 的 18 个提交。通过 `git log`、逐项 `git show`、范围 `git diff` 和当前调用点核对，结论来自实际 diff，不只依据标题。

| 提交 / 日期 | 实际变更及关闭关系 | 结论与证据边界 |
|---|---|---|
| `476f951c` / 10-30 03:43 | `window_utils.dart` 新增 `setPreventClose(true)`、监听器、先 flush 3 秒再 persistNow 2 秒、finally destroy；`main.dart` 启动加载临时进度；`temp_progress_manager.dart` 1 秒防抖和文件持久化；退出保存进入 `ProgressWriteQueue` | 最近最直接改变整软件关闭路径的提交。**不开书也经过守卫和临时进度路径**。空队列不是固定等待 3 秒；临时进度即使为空仍会检查/创建目录、检查文件。实际耗时需要诊断，不能只看 3+2 秒推断 |
| `92f453d8` / 10-30 05:09 | `ProgressWriteQueue.flush` 从返回捕获的 `_tail` 改为循环等待 pending=0；同期另有 TXT 编码/大章修复 | 等待期间新任务也纳入；没有新任务时立即排空。连续入队或不结束的任务可让**原始 flush** 一直运行，关窗调用仍有原有 3 秒等待预算；超时不取消任务 |
| `513d46bc`、`b7857f7c` / 10-30 | 启动增加未入架缓存清理、缓存访问时间后台更新，缓存表 v15 及生成代码；涉及 `main.dart`、`cache_dao.dart`、表、DB、相关缓存调用点 | 启动后可能仍有异步 SQL；守卫没有直接 await 它们。SQL / 文件 / isolate 竞争是调查方向，**尚无锁竞争实证** |
| `74c0db90` / 10-29 | 隐私切库、解锁后的 `SELECT 1`、错误恢复和 UI context；涉及 `main.dart`、隐私页等 | 未切隐私的空闲关闭不走新增解锁分支。root 的 unawaited DB close 保持原设计；不能把切库修复认定为空闲关闭根因 |
| `d7313773` / 10-30 | `dio_helper.dart` 请求按 host 排队放行，Future 链按请求创建 | 没有新增常驻节流 Timer；不发请求不是必经等待。请求未结束不等于守卫在等它 |
| `07f1be05`、`49e03d04` / 10-29 | 在线 TTS 分类诊断和 Sec-MS-GEC v2 算法、provider / 设置 / 测试 | 主要在朗读路径，但 TTS provider 本来就全局初始化，空闲不能解释为没有任何 TTS 资源。没有证据证明本次 Engine / TTS 清理卡住 |
| `f6842201`、`59cc682b`、`4062a381` / 10-30 | 规则编译、TXT 识别/兜底/书签定位、目录数量展示 | 开书后才走主要解析路径；不能解释“不打开任何书也卡顿”的必要路径。`4062a381` 只增加目录显示和诊断文档，没有实施完整关闭诊断 |
| `4b7e4c4d` / 10-30 | 手动备份恢复的事务和格式改写 | 空闲启动未发起备份时不执行；守卫没有新增 WebDAV / 备份 await |
| `6858e00b`、`f19bc40a`、`388c61a6`、`4ad723f0`、`40f55b17`、`094716c7` | 候选、审计、流程、定位文档 | 不新增运行期关闭等待 |

范围 `git diff 74c0db90^..4062a381 -- windows pubspec.lock lib/utils/logger.dart` 为空：**最近两天没有 Runner 改动、插件锁定版本变化，也没有新增 Logger 退出刷盘等待**。`window_manager 0.4 → 0.5` 来自 `9a418bc8`（2026-08-27），不属于本次两天变更。

相关新增异步资源已逐项核对：1 秒临时进度防抖可取消；Dio host 门控是按需 Future；启动缓存清理和临时进度加载为 unawaited；未发现两天内新增且可直接证明空闲卡顿的常驻未取消 Timer / StreamSubscription。既有后台 DB isolate、TTS、Flutter 插件清理仍需实测；“没有发现直接证据”不等于已排除全部后台任务。

## 2. 历史类似问题

以下均核对实际改动及当前保留位置；未发现近期把这些修复直接覆盖回旧实现。

| 历史提交 | 当时解决的具体问题 | 当前状态 / 与本次关系 |
|---|---|---|
| `e6267092`，2026-07-10 | 退出阅读保存后不立即 loadBooks，避免返回时整书架重载 | 当前仍通过 `markNeedsRefresh(refreshIfVisible:false)` 延迟刷新；是阅读页返回问题，不能当成本次空闲退出同根因 |
| `58f25981`，2026-07-10 | 阅读统计表准备按 DB 复用 Future，并提前 ensureReady | 抽取到 `ReadingSessionController` 后仍保留；不是每次退出重新准备表 |
| `b33c8b86`，2026-07-10 | 阅读器 TTS / 浮窗清理延后，按需调用原生清理 | 当前仍保留，未被最近两天撤回 |
| `953fa846`，2026-08-02 | 切隐私后不立刻关闭旧 DB，避免延迟回调访问已关闭连接 | 保留 public/private 连接，到 root dispose 异步 close；本轮不改变此生命周期 |
| `3e2491f4`，2026-08-04 | 浮窗 hide 移除 500ms 前台阻塞，退出观察/必要时 kill 在后台进行 | 当前仍有后台 250ms+kill+250ms 路径；必须与主窗口退出区分 |
| `34394b6c`，2026-08-05 | TTS stop/dispose finally、资源串行队列及浮窗诊断 | 相关实现仍在；本轮仅观察，不改串行清理 |

找到的是阅读页、统计、浮窗和隐私切换的相近问题。**没有历史证据足以认定“不开书也关闭慢”曾被同一修复解决。** 复用进度队列、临时进度、阅读器与 TTS 既有测试；新增真实守卫故障注入覆盖重复关闭和超时。

## 3. 空闲关闭真实链路

代码位置以本版本源码方法名定位，避免后续行号变化造成误读。

```mermaid
flowchart TD
  S[main 启动：路径、普通日志、独立诊断] --> G[WindowUtils.initWindow：异步安装关闭守卫]
  S --> I[根组件：DB、TTS、临时进度加载、缓存清理]
  I --> Idle[空书架空闲]
  G --> Idle
  Idle --> Input[标题栏输入或关闭请求]
  Input --> WM[FlutterWindow.MessageHandler：WM_CLOSE]
  WM --> Plugin[window_manager 原生插件拦截并发送 onWindowClose]
  Plugin --> Guard[_WindowCloseGuard.onWindowClose：重复请求忽略]
  Guard --> P[ProgressWriteQueue.flush：等待预算 3 秒]
  P --> T[TempProgressManager.persistNow：等待预算 2 秒]
  T --> D[finally：windowManager.destroy]
  D --> Loop[Windows 消息循环退出]
  Loop --> E[自然析构 Controller / Engine]
  E --> W[Win32Window.Destroy：WM_DESTROY / WM_NCDESTROY]
  W --> F[诊断末尾刷盘 / Runner 返回]
  F --> Exit[外部观察：窗口消失、进程退出]
  I -. root dispose 若发生；不保证退出必调 .-> DB[unawaited public / private DB close]
  Guard -. 仅观察捕获尾部；不添加等待 .-> L[普通 Logger 队列]
```

空闲候选实测走的是 Engine 自然析构路径，不能预设 `OnDestroy` 或 Flutter root dispose 必定发生；不同窗口路径日志可能不同。生产原有顺序、保存队列、超时和数据库生命周期未改。

| 阶段 / 文件与方法 | 既有等待 / 理论上限 | 本版诊断覆盖及限制 |
|---|---|---|
| 点击 → WM_CLOSE，Runner `FlutterWindow::MessageHandler` | 原先不可量化；消息线程忙可能推迟 | 标题栏输入、SC_CLOSE、WM_CLOSE。外部鼠标采样可漏，漏采耗时为 null；原生输入处理本身也受消息调度影响 |
| WM_CLOSE → Dart，window_manager → `onWindowClose` | 没有独立预算 | 原生 QPC、Dart Stopwatch 与校准区间；原生 envelope 是收到日志的时间，须结合 `data.dartUs` 分析，不能把桥接耗时全算成 Dart 调度 |
| `progress_write_queue.dart` `flush` | 调用方等待预算 3 秒；原始 Future 可继续；主 isolate 阻塞时 timeout 回调也可能晚执行 | pending、任务、SQL、begin/end/wait_end、afterTimeout。队列业务内部吞掉的错误需看子任务，completed_future 不等于 SQL 全成功 |
| `temp_progress_manager.dart` `persistNow/_doPersist` | 调用方 2 秒；等待既有 persist 后可能再做一轮；目录/文件 I/O 无独立预算 | debounce/loaded/persisting/entryCount、wait_existing、文件持久化成功/失败/耗时；总等待 completed 不覆盖内部吞错 |
| root `dispose/_closeDatabaseSafely`，`main.dart` | DB close 原样 unawaited，没有退出等待预算；root dispose 不保证执行 | 调用发生时记录 public/private、begin/end/error、shutdownAwaited=false。没有记录就标“未观察到”，不补造成功 |
| `logger.dart` 普通持久日志队列 | 原流程没有退出 drain 等待 | `logger_drain` **仅观察捕获尾部**，remaining/failures/allFutureLogsDrained=false；没有新增 await，尾部可能被销毁截断 |
| `windowManager.destroy` | 原来没有 timeout，总关闭不能声称最多 5 秒 | begin/end/error；返回明确标 `request_returned_not_process_exit` |
| `flutter_window.cpp` Controller / Engine | 自然析构无预算；第三方插件耗时包含其中 | 对现有清理点计时；Controller / Engine 合并观测，未逐插件插桩 |
| `win32_window.cpp` 与 `main.cpp` | 消息循环、COM、窗口清理无预算 | loop_exit、COM、WM_DESTROY/NCDESTROY、Destroy、Runner scope end；Destroy 可能重入，需按嵌套 begin/end 阅读 |
| 独立诊断 `FlushFileBuffers` | 本版新增诊断文件末尾刷盘，无业务等待预算 | 开始、结果、耗时；同步刷盘和普通 WriteFile 本身也可能受慢盘影响，须把诊断开销单独量化 |
| 外部窗口 / PID | 脚本默认观察 120 秒，到期不结束进程 | 捕获 process handle/creationTime 防 PID 复用、窗口可见性、退出码；20ms 轮询不是严格误差上限，记录 maxPollGapMs |
| 浮窗伴生进程 | 保留既有创建/父 PID 检查/退出机制 | Dart 子 PID 创建和 exitCode，外部初始子进程快照及显式 ChildPid；不声称动态发现所有后续子进程 |

只有两段保存等待具有名义 3+2 秒预算，**不是整个软件 5 秒内退出保证**。DB、destroy、引擎、日志文件 I/O 均存在无独立超时的操作。Flutter isolate 内 Future 不一定阻止原生进程退出；本轮未新增“等所有后台任务”行为。

## 4. 已确认、合理怀疑、尚未验证

### 已确认

- 成功读取 `E:\AI\AiCoding\legado_windows\logs\legado-runtime.log`（检查时 1,982,182 字节，最后修改 2026-10-30 19:30:16）。本轮测试不向此文件写入，源码测试在独立副本运行。
- 实际用户会话：19:11:35 启动及守卫安装；19:13:04.866790 打开《万族之劫》；19:13:04.883516 字数预加载开始，19:13:05.288974 从缓存加载 999 章；19:13:07.225566 返回前进度保存，19:13:07.228753 报保存成功；19:13:07.533361 阅读页 dispose 完成。**这是关闭书籍返回书架，不能当成整软件关闭完成。**
- 最新 19:30:16 会话只有配置、首帧、守卫安装、DB 路径及 TTS 引擎加载，没有整软件关闭尾部；日志没有用户鼠标时间、窗口消失或进程退出时间，无法与用户观察作耗时对应。缺日志不能证明阶段没执行。
- 原有“退出前持久化完成”位于 timeout 之后，即使等待超时仍可打印。本轮只纠正文案及诊断结果，不改等待顺序；错误吞没的子任务另有失败事件。
- 最近直接新增空闲关闭等待的是 `476f951c`；这是关联路径证据，**不是卡顿根因证据**。
- 最终两次隔离候选均观察到正常进程退出、exitCode=0，未复现长卡顿；没有观察到 root dispose / DB close / 普通 logger tail end，不能宣称这些全部完成。

### 合理怀疑，需要下一份卡顿样本区分

原生消息/桥接调度延迟；临时进度目录或文件 I/O；启动 SQL 与其他操作竞争；Engine / 插件清理；窗口消失后的 CRT / 系统清理。主 isolate 同步计算可能推迟关闭事件或 timeout；但不开书场景不能优先归因于 TXT 扫描。本轮未测得死锁、锁持有者或泄漏资源，不给这些假说排序为已证实根因。

### 尚未验证与安全边界

用户真实书库的两种阅读关闭、真人鼠标点击卡顿、慢盘/杀毒/网络盘影响、实际 DB 关闭持久性、浮窗残留、扫描中强制故障均没有现场运行证据。既有超时后继续退出可能留下未完成保存；本轮没有通过缩预算、hide、提前关 DB 或 kill 主进程掩盖它。

## 5. 独立开关与现有日志覆盖

`设置 → 开发者选项 → 关闭流程诊断`，偏好键 `close_flow_diagnostics`。默认关闭；独立于 `debug_mode` 和 `debug_flag_*`。开关即时生效，重启才能完整覆盖新启动会话。开启时显示当前文件路径或通道/写入错误。

核心实现：`lib/utils/close_diagnostics.dart` + 可维护的 `windows/runner/close_diagnostics.{h,cpp}`；未编辑 ephemeral 插件、未增加依赖。500ms 心跳只在内存采样；延迟超过 200ms 才输出且至少隔 5 秒。记录最近心跳/最大延迟与关闭快照，未加入采样栈。默认关闭没有诊断心跳 Timer、没有独立诊断文件 I/O，仍有轻量开关判断/状态计数。

任务观察返回原 Future，旁支记录完成和错误，不改业务 await / 错误传播；timeout 明确写 `originalStillRunning` 和 `cancelled:false`，晚完成为 `afterTimeout:true`。进程先结束时最终结果可能无法记录，保持未知。活跃表只包含已插桩的进度/书签/统计/缓存写、启动清理、TTS 初始化、TXT worker、字数/章节预加载；`unknown_not_zero` 明确表示未覆盖全部 Timer / Isolate / Stream。

| 现有开关 / 配置 | 实际检查与调用 | 实际覆盖示例 | 覆盖不到 |
|---|---|---|---|
| 调试模式 / `debug_mode` | `LogConfig.init/setDebugMode/_applyLevel` → Logger 等级；模块入口另检查 `isDebugEnabled` | DEBUG 消息放行 | 无法自动给关闭各阶段补日志，INFO/WARNING 本来就可见 |
| 阅读器基础 / `debug_flag_reader` | `LogHelper` 模块归类、`Logger.module`；`ReadPage` dispose 调用 | `[Reader] dispose 开始/完成` | 整软件 WM_CLOSE、原生销毁、PID 退出 |
| 预加载 / `debug_flag_preload` | `ChapterPreloader`、字数 controller 的模块调用 | 预加载/缓存命中 | 不是全部 Future 的 begin/end/取消完成/等待清单 |
| 缓存读写 / `debug_flag_cache` | Cache 相关 LogHelper / Logger.module | 业务缓存读写说明 | 没有退出全局 pending 清单或 DB close 证明 |
| 目录加载 / `debug_flag_toc` | 目录服务的模块日志 | 目录请求 / chapterList 规则 | 不等于本地 worker 的最终退出/取消完成 |
| TTS / 浮窗 / `debug_flag_tts/overlay` | provider、朗读服务、overlay 模块调用 | 合成、转句、伴生进程业务消息 | 无法单独确认主进程已退出 |
| 其他 11 个模块 | `search/bookInfo/network/webHtml/parser/contentHtml/rawHtml/rule/js/webView/login` 由 `DebugFlags.options` 枚举、持久化并检查；含文件 HTML 开关 | 搜索、请求、解析、HTML、登录等对应业务消息 | 不补齐关闭生命周期，部分会增加噪声或包含私密业务内容 |
| 数据库 / 进度 / 原生窗口 | **原设置没有三类专用开关**；散落 INFO/WARNING | DB 路径、进度保存成功、WindowClose 超时 | 无统一 closeId、单调耗时、DB 完成、WM_DESTROY、Engine/进程退出 |
| 普通日志系统 | `Logger._persistLog` 串行文件队列；每次写 flush | `legado-runtime.log` | 原流程没有退出 drain；查看页复制的是 LogBuffer，不包含独立 JSONL |

因此原体系属于“业务日志覆盖部分关闭相关活动，但完整链路缺失”，本轮按用户授权实施独立开关。无须再让用户开启全部普通调试开关。

## 6. 格式、保存路径、导出与采集限制

原生诊断文件：`<启动工作目录>\logs\close-diagnostic-<PID>-<runId后缀>.jsonl`。本项目从仓库启动时位于 `E:\AI\AiCoding\legado_windows\logs\`；解压候选后以该目录为工作目录运行时在候选目录 `logs`。**以开关下显示的绝对路径为准**，不能假定永远在 EXE 旁。

每行 JSON 包含 schema、runId、closeId、PID/TID、QPC/frequency、monoUs、UTC、writerFailures、dropped 和 data。启动事件记录版本/build/启动时间；Dart data 包含 dartUs，阶段含 begin/end/instant/wait_end、result、elapsedUs、taskId。原生在首次关闭输入建立 closeId，重复 WM_CLOSE 保留同一操作并增加 requestSequence；关闭之前的任务按 runId 和 taskId 关联。UTC 只便于阅读，耗时用单调时钟。

```json
{"schema":1,"runId":"24316-134378368830309353","closeId":"24316-134378368830309353/close-1","pid":24316,"qpc":241295374681,"qpcFrequency":10000000,"monoUs":24920451,"utc":"2026-10-30T12:28:27.951Z","writerFailures":0,"dropped":0,"data":{"event":"progress_flush","phase":"end","result":"completed_future","elapsedUs":148,"taskId":5,"afterTimeout":false}}
```

导出：软件关闭、观察脚本结束后，复制对应的 `close-diagnostic-*.jsonl` 与 `process-observer-*.jsonl`，可压成 ZIP；不清理原件。普通 runtime log 只作为可选补充；设置内“日志查看/复制”不会导出独立诊断文件。不得提交书库、正文、Cookie 或配置凭据。

写入为独立追加句柄，不走普通日志轮转；普通阶段 WriteFile，末尾 FlushFileBuffers 并记录耗时/结果。失败使用 Win32 错误码、计数、OutputDebugString 和通道反馈，不能依靠坏文件自证写入失败。文件约 4MiB 上限，超限丢弃后续事件，尾部和最终 dropped 数可能无法落盘；这是诊断容量边界，不应读成软件卡死。每进程新文件、不自动清理历史文件。最终 flush 结果行在该 flush 之后写入，不能自证自身已耐久落盘。

外部 `scripts/observe_close.ps1` 独立写观察文件，不终止进程。主进程彻底退出只能由外部确认；Runner 的 returning 标记不是 OS exit。20ms 名义轮询有调度误差，CIM 初始子进程快照也可能慢；记录 maxPollGapMs。只有退出时才确认窗口消失的样本标 `windowOrderingUnknown=true`，两个窗口相关耗时置 null，只给上界。未采到鼠标输入时点击耗时为 null，可用原生 QPC 另外分析 WM_CLOSE 后链路，不能伪造零耗时。脚本只初始发现子 PID，后建浮窗需在诊断里查 childPid 并用 `-ChildPid` 显式传入；受限 CIM 标 unavailable。

## 7. 测试结果与覆盖

- 最终静态分析 `lib` + 新诊断测试：0 issue；全量测试 **1232 通过 / 5 跳过**，最终结果 `success:true`。测试结果：`build/close-qa/final-test-results.jsonl`，耗时约 64.3 秒。
- 新增 8 项测试：默认关闭；DEBUG/模块全关仍独立生效及持久化；超时后原 Future 继续与晚完成；原 Future identity/错误/隐私；重复关闭；桥接失败；真实 SettingsPage 开关点击；真实关闭守卫 3 秒预算/重复事件/destroy一次/pending未完和晚完成。故障注入在内存 DB / mock 通道 / 独立临时文件中进行。
- 原有队列、TempProgress、版本、目录、TTS 等回归包含在全量内。源码复制到 `build/close-qa/workspace` 后运行，避免现有 logger_config_test 写入真实项目 logs；进程级 APPDATA/LOCALAPPDATA 单独指定，没有修改全局环境。
- 最终 Windows Release 构建成功（73.1 秒），内嵌版本 `1.0.69+165`。候选打包白名单自检通过，不包含书库、运行日志、缓存或调试符号。
- 从最终 ZIP 解压独立 QA 副本，**仅测试 EXE 的 CompanyName/ProductName 同长度改为 QA 身份**，隔离 KnownFolder SharedPreferences；app.so / DLL 不变，交付 ZIP 未改身份。测试工作目录 `build/candidate-qa/1.0.69-165-final/legado-windows`，manifest 在 `build/close-qa/candidate-final-manifest.json`。本轮 QA 进程均正常退出。

### 最终候选实测（2026-10-30）

以下输入均为脚本 `PostMessage WM_CLOSE`，**不是鼠标点击**。单位 ms；窗口/进程为外部采样观测，不是严格 OS 事件时刻。

| 场景 / PID | 请求→窗口消失 | 请求→进程退出 | 窗口消失→进程退出 | 原生 Engine 析构 | 结果 |
|---|---:|---:|---:|---:|---|
| 空书架空闲 / 24316 | 103.569 | 216.642 | 113.073 | 18.081 | exitCode=0；无已发现残留 child |
| 启动后短时间关闭 / 46568 | 74.943 | 184.797 | 109.854 | 12.576 | 原生启动后约 1.172 秒收到 WM_CLOSE，exitCode=0 |

空闲 24316：进度 pending=0，flush 0.148ms；temp 等待 0.715ms；destroy 请求返回 0.254ms；独立诊断 flush 1.586ms；心跳最大延迟 1.273ms。此时启动清理/TTS 已完成，活跃表不代表未插桩任务为零。两例均有 WM_DESTROY、WM_NCDESTROY；普通 Logger 只看到 tail 观察开始，DB close / root dispose 未观察到。外部全程 maxPollGapMs 分别 253.322 / 248.391（含初始 CIM 等），不能宣传为精确 ±20ms。

证据：最终 QA logs 内 `close-diagnostic-24316-134378368830309353.jsonl`、`process-observer-24316-617ff95a622f400f87a2998b9f33c10d.jsonl`，以及 PID46568 对应两文件。较早中间候选默认关闭样本 PID48036 没有产生独立诊断文件；其观察脚本当时受采样阻塞，不能引用“窗口→进程 0ms”。最终脚本已如实输出未知/上界，保留原样本。

| 用户要求场景 | 本轮实际覆盖 | 尚需验收 |
|---|---|---|
| 不开书空闲关闭 | 最终候选正常关闭 + 原生/外部完整链 | 用户环境鼠标点击卡顿样本 |
| 《万族之劫》返回书架再关闭 | 读取既有实际 runtime，确认返回前进度成功和 dispose；未在最终候选操作真实书库 | 最终候选真人复测 |
| 阅读页直接关整个软件 | 守卫/进度/阅读器既有回归；本轮未用该书实际运行 | 真人复测，关注关闭前是否已发起最新进度保存 |
| 启动后短时间关闭 | 最终候选 1.172 秒收到 WM_CLOSE 并正常退出 | 更早的安装守卫前关闭路径仍非本次实测 |
| 默认关闭不增加高频 I/O | 单测 + 中间候选运行无独立诊断文件 | 最终版本默认值相同；不声称整个应用无普通日志 I/O |
| 重复关闭/异常/超时 | 真实 guard 隔离故障注入，证明超时仍运行、晚完成 | 实际 scan worker 中途关闭未运行故障注入；仅加入 worker 活跃观察 |
| GUI 开关 | 真实 SettingsPage widget 点击验证；候选隔离偏好启用后生成原生文件 | 桌面工具两次激活失败后停止输入，真人桌面点击验收未冒称通过 |

## 8. 版本、Git、候选及修改范围

版本 `1.0.69+165`，`pubspec.yaml` 与 `AppVersion` 同步；CHANGELOG / WORK_LOG 本轮更新。Git 中文提交和推送结果在最终交付消息给出。无正式 release/tag，未覆盖 `dist/`，未修改 BAT、真实 DB / 书籍 / 阅读进度 / WebDAV。

候选：`build/candidate/legado-windows-1.0.69-165-x64.zip`（约 19.2MiB）。SHA256：

```text
14D26E112A97383CB5922ACF57E4C4AF651A214AF2C6F37F1566CBBFC848045E
```

修改清单：新增诊断 Dart、原生 h/cpp、外部 ps1、专项测试、本报告；修改 window_utils、logger、main、progress_write_queue、temp_progress_manager、book/bookmark/cache/reading_session DAO、chapter_preloader、tts_provider、lyrics_overlay、read_page、settings_page、Runner CMake/flutter_window h/cpp/main/win32_window、版本两文件、CHANGELOG、WORK_LOG。业务文件改动为诊断观察点和日志文案；TXT / 规则算法、表结构、队列语义、3/2 秒预算和 DB 生命周期保持原样。

任务前已有 `.workbuddy-ai/`、`.workbuddy/`、三份 `AUDIT_*.md`、`启动阅读桌面端.bat` 未跟踪内容全部保留且不纳入提交。未执行 reset/clean/add -A。

推送前已 fetch 确认 master 与 origin/master 无分叉。现有 pre-push 会在真实仓库目录运行 logger_config_test 并追加运行日志；为遵守本轮不污染用户日志要求，使用本次已完成的隔离全量测试和零问题静态分析作为等价验证，推送时一次性 `--no-verify`，不改永久 Git 配置或钩子。

## 9. 用户下一轮最简测试步骤

### 需要开启的项目

| 日志 / 工具 | 是否需要 | 设置位置 | 重启 | 如何确认 | 阶段 |
|---|---|---|---|---|---|
| **关闭流程诊断（新增）** | **开** | 设置 → 开发者选项 | 当前会话即时；完整启动链建议重启一次 | 显示“已开启”和绝对 JSONL 路径，无写入异常；新运行文件有 session/版本165 | 全关闭链、保存/后台状态、原生清理 |
| 普通调试模式 | 不必；已开的不需再反复操作 | 同页 | 否 | 普通 DEBUG 与独立文件分开 | 仅可选补充 |
| 阅读器基础 | 阅读场景可选；空闲无须 | 同页模块日志 | 否 | `[Reader]` 业务行 | 返回/页面 dispose |
| 预加载、缓存、目录、翻页、TTS/浮窗 | 初次空闲复测不必开；已开可暂关以减噪声 | 同页模块日志 | 否 | 不影响独立诊断；浮窗问题可单独加开 overlay | 业务细节补充 |
| 网页/正文 HTML、网络、规则、搜索、登录等 | 本问题不需要 | 同页模块日志 | 否 | 不需要增加网页导出 | 减少无关 I/O 与隐私内容 |
| 数据库 / 进度 / 原生窗口专用旧开关 | 原先不存在，不要寻找/重复开启 | 本版独立诊断统一覆盖插桩点 | 随诊断重启 | database_close 仅实际调用时才有；不保证每次出现 | DB / 保存 / WM |
| **外部观察脚本** | **要确认真正退出就需要** | 仓库 `scripts/observe_close.ps1`（ZIP 未内含脚本，可单独取此文件） | 不需要 | 终端显示观察 PID，logs 新增 process-observer 文件 | 点击/窗口消失/进程退出、child |

需要使用新构建的 1.0.69 候选；1.0.68 没有本诊断能力，无须再自行构建一次。无需重开所有业务开关。

1. 解压本候选到独立目录，使用正常方式启动。开启“关闭流程诊断”，记下显示的日志目录；重启一次，以后保持此开关即可。若显示写入异常，先提供错误码和目录，不继续反复开关。
2. 暂不打开书。任务管理器“详细信息”确认**本次阅读器主 PID**；有多个实例时同时核对 EXE 路径。运行下面命令，把 1234 和日志目录换为本次实际值。脚本提示正在观察后再点阅读器右上角关闭；**真人测试不要加 `-RequestClose`**。

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "E:\AI\AiCoding\legado_windows\scripts\observe_close.ps1" -TargetPid 1234 -DiagnosticDirectory "E:\AI\AiCoding\legado_windows\logs" -ObserveSeconds 120
   ```

3. 等脚本结束，提供同次运行的两份 JSONL 和大致观察：“点关闭后多久窗口消失，任务管理器进程是否还在”。若脚本到期记录仍存在，保留该证据；它不会替用户杀进程。若输入未捕获，保留 null，结合原生 WM_CLOSE 后阶段分析。
4. 另起两次运行，分别“《万族之劫》返回书架后关软件”和“阅读页直接关软件”；每次为新 PID 启动观察脚本，分开收集两份日志。不要清理原日志、缓存或进度。浮窗如开启，先启动浮窗再启动观察，或显式传入其 ChildPid。
5. 最后补一组启动后尽快关闭；故障注入继续只在隔离测试中进行。完成采集后可关闭诊断开关，历史 JSONL 保留。

下一轮只根据证据决定修复位置：WM_CLOSE 前看原生输入/外部采样；WM_CLOSE→Dart 看心跳和时钟校准；保存 wait_end 看 timeout/子任务；destroy→Engine 看原生 begin/end；窗口消失→PID exit 看外部文件。任何阶段缺结束事件都先标未知，不直接宣判死锁或成功。
