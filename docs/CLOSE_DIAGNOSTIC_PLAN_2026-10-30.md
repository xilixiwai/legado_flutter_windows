# 关闭缓慢：日志开启清单、诊断设计与真人测试

适用代码：1.0.68+164，基于 59cc682b。本轮只增加目录数量显示；本文描述的新增诊断点、closeId、心跳和独立写入器均为设计，**没有接入程序**。现有日志只能收集初步证据，不能凭开启 Debug 就得到完整的 16 阶段时间线。

## 一、用户下一轮实际开启什么

先打开程序的“设置 → 开发者选项”。设置项可能需要向下滚动。“调试模式”打开后，展开“细分调试开关”。以下开关对主 Isolate 立即生效并持久保存，无需重启；为收集完整启动过程，配置后正常退出并重新启动，再开始测试。

| 项目 | 具体位置及操作 | 怎样确认生效 | 重启要求 |
|---|---|---|---|
| Debug 总开关 | 设置 → 开发者选项 → **调试模式：开** | 出现“调试模式已开启”，细分开关可展开；打开书后文件中出现 `[DEBUG]` | 当场生效；测试前重启一次 |
| 阅读器基础 | 细分调试开关 → 阅读器调试 → **阅读器基础：开** | 主日志出现 `[Reader]`、`[Restore]` 的 DEBUG 初始化/加载记录 | 同上 |
| 预加载 | 同处 → **预加载：开** | 本地书出现 `[字数预加载]` 缓存或进度记录；INFO 开始/结束本来就可见 | 同上 |
| 缓存读写 | 细分调试开关 → 存储调试 → **缓存读写：开** | 有相应操作时出现 `[Cache]`、`[目录缓存]` 记录；没有操作不保证产生记录 | 同上 |
| 目录加载 | 细分调试开关 → 书源调试 → **目录加载：开** | 在线目录有 `[TOC]`、`[ChapterProvider]` 等；**不是 TXT 扫描的总开关** | 同上 |
| 翻页/动画 | 测试 3 的补充轮次才短时开启；首轮保持关 | 翻页时出现 `[翻页]`、`[滚动]`、`[动画]`；结束后关闭 | 当场生效 |
| 听书悬浮窗 | 只有复现涉及浮窗时才开启“听书悬浮窗”，另开“TTS 朗读” | 主日志出现 `[NativeOverlay]` 等；子进程另有原生日志 | 当场生效；子进程需实际启动 |
| 关闭守卫、ProgressQueue、临时进度、DB 错误 | **没有专用开关**，现有 INFO/WARNING/ERROR 自动记录 | 启动可见“窗口关闭保存钩子已安装”；异常可见 `[WindowClose]` / `[ProgressQueue]` / `[TempProgress]` | 不需配置；缺少关闭日志不能反证未触发 |
| 心跳、closeId、DB 成功关闭、日志 drain、WM_CLOSE 时间 | **本版不存在，不能从设置开启** | 无法确认；必须下一轮批准独立诊断改动后才有 | 本轮不要自行改配置寻找这些开关 |
| 进程退出观察 | 任务管理器 → 详细信息，记录主进程及浮窗 PID；手机计时/录像作为初步观察 | 窗口消失后，PID 对应的进程也消失；残留需另记 | 不需重启任务管理器 |

首轮关闭其余无关开关，尤其“搜索/发现流程、网络请求、网页 HTML、正文 HTML 文件、原始 HTML 缓存、登录/Cookie、规则引擎、JavaScript、WebView 加载、正文解析”，减少噪声、日志轮转和隐私暴露。不要点击“清空日志”或清理缓存。

**重要限制**：`compute` 的工作 Isolate 有自己的静态 Logger/DebugFlags，不会因为主 Isolate 打开开关就自动初始化文件日志或同步等级。不要把工作 Isolate 缺少扫描 DEBUG 记录当成未执行扫描。主 Isolate 已有的扫描前后记录仍可收集。

恢复正常：测试并导出后，关闭“调试模式”（恢复 INFO）；需要恢复各模块默认值时点“恢复默认调试开关”。两者不同：恢复模块默认值不会关闭 Debug 总开关。无需编辑 JSON、数据库或 BAT。

## 二、日志完整路径、轮转与磁盘可靠性

日志按**启动工作目录**落盘，不保证在 EXE 旁边。现有 BAT 的 `cd /d "%ROOT%"` 固定到项目根目录，因此沿用该入口启动时：

- `E:\AI\AiCoding\legado_windows\logs\legado-runtime.log`
- `E:\AI\AiCoding\legado_windows\logs\legado-runtime.previous.log`
- 若开启原生浮窗且 LOCALAPPDATA 沿用当前用户默认值：`C:\Users\yao\AppData\Local\LegadoWindows\overlay_native.log`

候选解压后若以 `E:\AI\AiCoding\legado_windows\build\candidate-qa\1.0.68-164\legado-windows` 为工作目录启动，则主日志完整路径改为：

- `E:\AI\AiCoding\legado_windows\build\candidate-qa\1.0.68-164\legado-windows\logs\legado-runtime.log`
- `E:\AI\AiCoding\legado_windows\build\candidate-qa\1.0.68-164\legado-windows\logs\legado-runtime.previous.log`

仅改变工作目录**不能隔离系统 SharedPreferences**。自动化候选验收使用独立测试副本应用身份隔离该目录；不要把“换一个 CWD”描述成完全隔离。真人对真实书籍的测试由用户自己操作；扫描中关闭和重复关闭只能用独立配置及合成/自行准备的书籍副本。

源码默认等级为 **INFO**，调试模式为 **DEBUG**；当前用户持久偏好未读取，实际等级以设置界面和新产生的 `[DEBUG]` 行确认。Release 也支持现有调试开关，无需重新编译。

| 通道 | 实现与限制 |
|---|---|
| 主文件日志 | `logger.dart` 串行 Future 队列追加，每次 `writeAsString(..., flush: true)`；正常存活且磁盘可写时可以落盘，但调用 LogHelper 返回并不代表写盘完成 |
| 主文件轮转 | 约 2 MiB 时换代，只保留 current 和 previous 两代；没有按测试轮次自动归档，长 Debug 会覆盖早先会话 |
| 页面日志查看 | 主菜单 → 日志查看，显示进程内 LogBuffer（最多 1000 条）；复制日志不是完整磁盘导出，进程退出后内存内容消失 |
| 控制台/developer.log | 不是独立退出证据；Release 双击启动未必有可见控制台；早于文件初始化的日志也未必在文件里 |
| 浮窗原生日志 | 原生 `AppendDiagnosticEvent` 使用 WriteFile/CloseHandle，含 PID/TID、stage、event；约 1 MiB 后重建当前文件，无 previous；无 closeId 和单调时钟，未显式 FlushFileBuffers |
| 退出保证 | 主日志没有 drain API，关闭守卫也没有等待日志队列；日志 I/O 错误只发到 developer.log，末尾缺行不能定位退出阶段 |

“持久化完成”目前即使在等待超时后也会输出。它不是所有进度成功提交的证明。Future timeout 只停止等待；原任务可能继续运行。

## 三、现有日志点与缺口

下列文件位置以方法名为准，后续行号会随 UI 改动移动。

| 文件/方法 | 当前已有 | 缺少及可判定范围 |
|---|---|---|
| `window_utils.dart` / `_installCloseGuard`、`onWindowClose`、`_persistThenDestroy` | 钩子安装成功/失败、队列与临时写入超时、持久化异常、统一完成文案、销毁异常 | 关闭入口、closeId/PID、每阶段开始/结束、pending、destroy 返回；无法量 A/B/D |
| `progress_write_queue.dart` / enqueue、flush | 任务失败 WARNING；pendingCount 可供读取 | 入队/开工/完成/flush 成对时间、任务 ID、超时后的尾部状态 |
| `read_page.dart` / `_saveCurrentPosition`、`_saveProgressSync`、dispose | 普通保存失败；退出保存发起记录；dispose DEBUG；加载/恢复/扫描前后记录 | 普通 `_pendingSave` 的数量、最终不可变位置、所有保存配对完成与取消状态；退出发起记录不等于 DAO 已提交 |
| `bookshelf_provider.dart` / updateBookProgressSync | 入架书 DAO 成功/失败；临时保存提示 | 统一任务 ID、队列等待/SQL 执行区分、临时保存真实落盘完成 |
| `temp_progress_manager.dart` / ensureLoaded、persistNow、_doPersist | 加载数量、读取失败、写入失败 | 写入/删除开始结束、实际文件路径、正在写入版本、重复写入次数；内部 catch 后 Future 完成不代表成功 |
| `main.dart` / 根 dispose、_closeDatabaseSafely、_scheduleCacheCleanup | 首帧耗时、DB 关闭失败、清理失败/清理数量 | dispose 是否发生、DB close 开始与成功、公共/隐私连接区分、清理任务起止 |
| `app_database.dart` / _openConnection | 数据库路径 INFO，后台 NativeDatabase | 连接 ID、SQL/事务排队与执行时间、连接关闭确认；没有证据指向当前 DB 锁 |
| `logger.dart` | 日期时间、等级、tag、错误；文件初始化 session 与轮转标记 | 单调时间、PID/Isolate/closeId、队列长度、drain；重复消息可能被 1/2 秒去重 |
| Windows runner / FlutterWindow、Win32Window、wWinMain | 主程序没有关闭阶段磁盘日志 | 原生关闭消息、消息循环退出、Controller/Engine 销毁起止、窗口销毁；插件 destroy 返回只是发起原生退出 |
| TXT quick/full / `read_page.dart`、`txt_parser.dart` | 主侧规则、扫描结果、兜底告警；工作侧部分匹配 DEBUG | 同一 scanId、worker 起止、编码/规则快照哈希、等待状态；worker 文件日志未接通 |
| 目录保存/书签迁移 / LocalBookReaderService | 已移动书签数量、无法对齐/失败 | 保存起止、删除/插入/事务结果、未完成写入数量；本轮不修正既有事务和书签格式问题 |
| 字数预加载 / ChapterWordCountController | 开始、缓存命中/批次、结束及耗时、异常 | taskId、取消请求和确认、退出瞬间是否仍在运行；其耗时不等于关闭耗时 |
| ReadingSessionController、书签 DAO | 会话写入失败被 catch 忽略；书签没有完整阶段日志 | 会话/书签实际写入 taskId、开始、完成、错误与关闭等待关系 |
| ChapterPreloader / 缓存任务 | 部分预加载及批量缓存结果、取消方法 | 活跃任务快照、单个任务耗时、取消确认、DB 队列关联 |
| LyricsOverlayService / 原生伴生程序 | 创建/退出/错误；原生 process_start、parent_exit、flutter_shutdown、process_exit | 统一父子 closeId、父 PID 与子 PID 的完整关联、OS 真实退出时间 |
| WebDAV | `lib/` 未发现实际 WebDAV 关闭等待链 | 记为“未发现实现/等待”，不要为它制造耗时；Web Service 不是 WebDAV |

现有文件日志的持久性限制适用于上表全部 Dart 日志，而非只有 DEBUG。

## 四、下一轮拟增加的统一关闭时间线（尚未实施）

事件至少含 `schema、runId、closeId、taskId、parentTaskId、pid、tid/isolate、event、phase、state、result、monoUs、utc、pending、elapsedUs`。关闭前已开始的任务保留原 taskId，在关闭快照中关联 closeId，不能事后改写历史归属。

原生为每个真实关闭请求生成 `closeId = runId/pid/sequence`，重复点击生成 requestId 并关联首次活动 closeId；Dart 接收同一个 ID，不能两个端各生成互不相认的 ID。用户鼠标点击可由外部观察器记录 clickId，再通过 PID/HWND 与原生请求关联；Alt+F4、任务栏关闭则记录各自来源，不伪造鼠标点击时间。

原生和外部观察器使用 QPC，记录频率；Dart 使用 Stopwatch，同时在桥接握手中采样 QPC 与 Stopwatch，记录往返误差。不同 Stopwatch/Isolate 的零点不能直接相减。utc 只用于读者对应现实时间，跨阶段差值使用校准后的单调时钟。

| 阶段 | 拟记录内容与采集方 | 本版状态 |
|---|---|---|
| 1 用户点击关闭 | 外部记录 clickId、PID/HWND、QPC、来源；手工录像需写明精度 | 仅真人粗测 |
| 2 原生关闭消息 | runner/plugin 边界记录 WM_SYSCOMMAND/SC_CLOSE、WM_CLOSE 收到时间，关联 closeId；若原生线程忙，用外部输入时间与 trace 辨别 | 缺失 |
| 3 Dart 关闭回调 | onWindowClose 入口、重复请求、QPC/Stopwatch 校准值 | 缺失 |
| 4 主 Isolate 状态 | 心跳 expected/actual/lag、关闭前环形摘要、分页/清洗同步跨度 | 缺失 |
| 5 停止后台任务 | 只观察既有取消动作，记录活跃任务、cancel_requested/cancel_ack；不因诊断新增停止行为 | 缺失 |
| 6 最终阅读位置 | 观察当前 bookKey、章索引、页索引、位置版本、采样时间；不额外保存、不读正文 | 缺失 |
| 7 普通保存 | 每次 `_pendingSave` 的任务链、排队/执行/完成/错误、关闭时存量 | 只有失败日志 |
| 8 队列 flush | 开始/结束 pending、等待耗时、timeout 后仍运行的任务；DAO 成功独立标记 | 只有异常和统一完成文案 |
| 9 临时进度 | scope、文件角色/脱敏路径、版本、大小、写入/删除时间、结果；与已有写入是否重复 | 只有加载/失败 |
| 10 书签及其他写入 | bookmark/session/toc 任务数量、DB operationId、事务结果 | 局部异常/迁移数量 |
| 11 DB close | 每个 connectionId 的请求、等待队列、关闭完成/异常；root dispose 没执行则明确 absent | 只有失败 |
| 12 日志 drain | 当前没有 drain，记录为 absent；下一轮若加诊断队列，只排空诊断队列，不能伪称业务日志排空或改变退出顺序 | 缺失 |
| 13 destroy | Dart 请求/返回/异常，原生 handler/quit 请求分别记点 | 只有异常 |
| 14 窗口消失 | 外部 WinEvent DESTROY/HIDE 加 IsWindow/IsWindowVisible，记录观察精度；与原生 OnDestroy 对照 | 缺失 |
| 15 主进程退出 | 外部持有进程句柄，WaitForSingleObject 后取 exit code/QPC；提前注册 ETW 可取得 OS 精确事件；记录 PID+创建时间防 PID 复用 | 缺失 |
| 16 子进程退出 | 启动时保存 child PID/创建时间与 parent；外部独立观察，主进程结束后继续观察；无子进程明确 N/A | 部分原生事件，不等于 OS 退出确认 |

不得依赖进程已经退出后再调用普通 LogHelper 写“退出完成”。观察器没有收到事件时标为 unknown，不补造成功记录。

### 心跳设计

诊断模式下每 500ms 采样一次 Stopwatch 的计划时刻和真实执行时刻；环形保留最近 30 秒。正常每 10 秒输出一条摘要，lag 超过 200ms 才输出异常样本；关闭入口立即输出已保存摘要。不能在每帧写盘或反复串行补发所有错过的 tick。销毁时按既有生命周期释放 Timer。

“主 Isolate 心跳正常但某 Future 很慢”倾向异步 I/O/队列；“心跳明显延迟且采样栈在分页或文本处理”支持同步忙碌。CPU 指标与采样栈共同验证，心跳延迟本身不能区分同步计算、系统调度或 GC。若 Dart 回调始终未进入，应依靠原生/外部证据。

### 后台任务记录清单

| 类型 | 任务边界 | 当前取消能力 | 当前是否被关闭守卫等待 |
|---|---|---|---|
| quickInit / fullScan | parent 分发、worker 开始/结束、结果发布、DB 保存分别记录 | compute 没有现成统一取消；mounted 不是取消确认 | 否 |
| 字数预加载 | 缓存加载、批次、清理、终止 | 有 cancelPreload，实际效果需区分已开始的 I/O | 否 |
| 普通进度 | 调用→等待上一任务→SQL→完成 | 不应取消已需持久化的位置 | 否 |
| 退出队列 | enqueue→dequeue→DAO 结果→pending 减少→flush | timeout 不取消 | 仅外层最多等 3 秒 |
| 临时进度 | debounce→persistNow→写文件/删文件→结束 | 防抖可取消；已开始的必要写入不可假定已取消 | 外层最多等 2 秒 |
| 书签/会话 | Provider/Controller→DAO→返回 | 不取消必要写入；本轮不改机制 | 否 |
| 目录替换 | 迁移→删除→批量插入 | 无整体事务，不能在中间新增诊断取消 | 否 |
| DB 事务/连接 | 排队→执行→commit/rollback→close | 已提交与 pending 分开；不强断连接 | DB close 不在守卫等待中 |
| 日志 | enqueue→磁盘写入→结束 | 调试噪声可丢，关键阶段应走独立通道 | 否 |
| 缓存清理/章节预加载 | 启动、请求、DB/文件操作、取消确认 | 按各现有方法实际行为记录 | 否 |
| WebDAV | 没有找到生产等待链 | N/A | 未发现 |

每类均记录 taskId、开始/结束、bookKey 或 type、状态、可取消性、关闭等待关系。关闭时列出未完成任务，不为了收集日志改变现有等待关系。

### 独立轻量诊断写入方案

现有异步日志无法保证退出尾部完整，下一轮拟采用 opt-in 的小型 JSONL 诊断通道，文件独立于 runtime 两代轮转。原生关键关闭边界 WriteFile，必要关键节点 FlushFileBuffers；外部观察器独立落盘 process_exit。Dart 只发短事件至原生桥接，不能逐条正文或全量 SQL，也不能同步阻塞主 Isolate 等所有日志。

推荐下一轮路径（尚不存在）：`<工作目录>\logs\close-diagnostic-<runId>.jsonl`、`<独立诊断目录>\process-observer-<runId>.jsonl`。限制大小/事件数，结束后由用户导出，不增加永久后台服务。优先沿用既有日志开关；新增总开关、桥接、诊断 drain 属于另一个明确改动，需批准后实施，不与关闭修复混在一起。

## 五、真人测试步骤

### 准备

1. 记下关于页版本、候选包 SHA256、启动入口和工作目录。不要同时开两个版本访问同一份数据。
2. 按第一节开 Debug 与指定模块，正常重启一次。打开任务管理器“详细信息”，记主 PID；没有开浮窗则子 PID 填 N/A。
3. 日志查看中确认出现本轮记录，并在磁盘主日志确认新增 `[DEBUG]`。日志仅在界面有而磁盘不增长时，标记“文件日志异常”，保留现状，不清理。
4. 每次测试结束、再次启动前立刻复制 current/previous 两代日志，避免覆盖。窗口消失后继续观察主 PID 至少 10 秒；若残留，记录“超过观察窗口仍在”，不要用观察窗口长度充当实际退出耗时。
5. 本版没有完整阶段计时。手机录像同时拍应用和任务管理器可供初步比对，记录时间精度（例如约 1 秒）。不宣称该观察具有毫秒精度。

| 测试 | 操作 | 额外检查 |
|---|---|---|
| 1 空闲关闭 | 启动，不开书，等约 15 秒后点击系统关闭按钮 | 无书情况下是否也慢；记录窗口/进程各自消失时间 |
| 2 打开《万族之劫》后关闭 | 用户自行打开真实书，等目录加载和当前预加载稳定；不翻页直接关 | 目录数量行、缓存恢复/扫描路径；不能把扫描时间算关闭时间 |
| 3 正常阅读后关闭 | 用户自行翻若干页，记录章节标题和页码；等数秒后关闭；重开核对位置 | 没有“普通进度成功”完整日志，不能声称等几秒一定保存；记录是否一致；必要时单独短开翻页日志补测 |
| 4 扫描期间关闭 | **隔离配置、合成书籍**中触发重扫，数量行显示“正在扫描”时关闭 | 记录扫描 task 与关闭是否重叠、是否进程残留；本版缺完整任务 ID 需明确证据限制 |
| 5 重复关闭 | **隔离环境**快速点关闭两次 | 是否重复保存、第二次被忽略、销毁失败后卡住；不要对真实库故障注入 |

建议每组做 2 次，顺序固定 1→2→3→4→5；若出现进程残留或保存异常，先导出该组，不继续反复启动同库。不要点任务管理器“结束任务”来完成计时；确需人工终止时单独标明“强制结束”，该轮不能记为正常退出。

每轮记录：

| 用例/轮次 | 版本/主 PID/子 PID | 点击时间 | 窗口消失 | 主进程退出/退出码 | 子进程退出 | 日志目录 | 保存异常/重开位置 | 残留/观察精度 |
|---|---|---|---|---|---|---|---|---|
| T1-1 | | | | 未取得退出码则填 unknown | | | | |

任务管理器只能粗略确认进程存在，不能提供可靠退出码，也不能辨别 WM_CLOSE 与 Dart 延迟。若首轮仍慢，下一轮优先实施第四节诊断，再决定修复 A 事件延迟、B 写入等待、C DB close、D Engine 销毁、E 进程残留中的哪一段。

## 六、导出与隐私

正常关闭且确认进程退出后，在资源管理器复制**对应工作目录的整个 logs 文件夹**到一个新命名的测试目录，再右键压缩。每组立即单独保存；包含 current 与 previous。不要复制 data、book_cache、数据库、临时进度 JSON、书源或书籍文件。

可选 PowerShell 导出（沿用现有 BAT 入口时；只复制日志，不清空原文件）：

```powershell
$diagRoot = 'E:\AI\AiCoding\legado_windows'
$diagExport = Join-Path $diagRoot ('build\diagnostics\close-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $diagExport | Out-Null
Copy-Item -LiteralPath (Join-Path $diagRoot 'logs') -Destination $diagExport -Recurse
# 在此目录另存本轮记录表。若实际开启过浮窗，可自行追加其 overlay_native.log；不要复制 overlay_poc.ini。
Compress-Archive -LiteralPath $diagExport -DestinationPath ($diagExport + '.zip')
```

若使用候选隔离工作目录，先把 `$diagRoot` 换成实际目录。若程序卡住，先复制已有日志并标注“运行中快照”；日志尾部可能不完整，复制失败需记录，不强制关进程。

现有日志**可能包含书名、章名、本机用户名/路径、书籍 URL、规则文本，搜索还会记录正文预览**；网络/登录相关记录可能含 Cookie、请求头等敏感信息。按第一节关闭无关模块也不能保证旧日志已无隐私。导出后在副本中检查并脱敏，保留时间、PID、taskId、阶段与耗时，书名/路径用一致代号替换；原日志保留本机。不要把日志直接提交到 Git，也不要导出 shared_preferences.json。

下一轮新增诊断禁止记录正文、书签内容、密码、Cookie、令牌、完整 SQL 参数；bookKey 使用会话内随机映射，避免直接对可猜书名做无盐哈希。用户要求的临时进度“文件路径”默认只记录角色及工作目录相对路径；需要完整路径时须明确用户知情，并在导出副本中脱敏。

## 七、当前可确认与不能确认

当前已有代码证据：普通保存不在关闭 flush 中、超时不取消任务、DB close 未纳入守卫、日志未 drain、destroy 无明确上限。这些均未在本轮修复，也不能单凭代码断定用户关闭慢的根因。

现有用户日志只能看到扫描、缓存恢复、部分保存和预加载的区间；尚无完整真实关闭 A—E 分段实测。本轮不采用 hide 假关闭、不删保存步骤、不缩短超时、不强制结束进程。
