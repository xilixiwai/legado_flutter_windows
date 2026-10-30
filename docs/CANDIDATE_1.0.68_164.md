# 1.0.68+164 候选验收记录

日期：2026-10-30。功能基线 59cc682b，代码、测试与本文随本轮功能提交；最终提交号以 Git 及交付回复为准。本包等待用户真人验收，**不是正式发布**。

## 候选包

| 项目 | 结果 |
|---|---|
| 版本 | 1.0.68+164（Stable） |
| ZIP | `E:\AI\AiCoding\legado_windows\build\candidate\legado-windows-1.0.68-164-x64.zip` |
| 大小 | 20,141,533 字节（约 19.2 MiB） |
| SHA256 | `B0B387022882B8E4BBBB7CB96E9AFED19F77B459BD464ACD4F13648229354CCF` |
| 构建 | `flutter build windows --release --no-pub`，69.0 秒 |
| 打包 | 原 `scripts/package_release.ps1 -OutputDir build/candidate`；打包前确认 Release 目录没有用户 DB/日志；只在 build 下生成临时目录 |
| 版本核对 | pubspec、AppVersion、原始 Release EXE FileVersion/ProductVersion 均为 1.0.68+164 |
| 内容自检 | 打包白名单通过，无 DB、日志、缓存、PDB；沿用现有脚本剔除原生浮窗实验 EXE，不在本轮改打包政策 |
| 正式版/BAT | 未覆盖 dist、未改启动 BAT、未创建标签 |

原始候选 ZIP 的 EXE、app.so、DLL 没有为了诊断添加任何关闭打点或修改身份。下述验收身份只存在于另行解压的测试副本，不能把该目录再次打包。

## 本次修改

| 文件 | 修改 |
|---|---|
| `lib/ui/reader/reader_drawer.dart` | 目录页签下新增数量行；从当前列表计算总项数/卷数，区分空、全兜底与扫描中；自动换行，无持久计数器 |
| `lib/ui/reader/read_page.dart` | 向抽屉传扫描展示状态，编码扫描只增展示用标志；其余读取、扫描、保存、跳转链路保持原逻辑 |
| `test/ui/reader/reader_drawer_summary_test.dart` | 13 项布局、状态与交互回归测试 |
| `pubspec.yaml`、`lib/config/app_version.dart`、`CHANGELOG.md` | 同步 1.0.68+164 |
| `docs/CLOSE_DIAGNOSTIC_PLAN_2026-10-30.md` | 日志开启清单、现有点/缺口、16 阶段诊断设计、真人测试及导出步骤 |
| `docs/WORK_LOG.md`、本文 | 过程、验证范围与未验收事项 |

目录展示：普通“章节目录 · 共 N 项”；含卷“章节目录 · 共 N 项（M 卷）”（N 含卷和续段）；全兜底“临时目录 · 共 N 段”；扫描“正在扫描 · 当前 N 项”；空“章节目录 · 暂无章节”。当前没有可靠独立续段元数据，不能以标题后缀猜测原书章数，所以统一按项呈现，并提供口径提示。

## 已完成验证

- `flutter test --no-pub --reporter json`：**1224 通过，5 按环境跳过，0 失败**，含新增 13 项与版本同步测试。
- `dart analyze lib --fatal-infos`：0 issue。默认 Dart perf 临时文件清理在本机失败，改用本命令级 APPDATA/LOCALAPPDATA（`build/toc-summary-qa/runtime`）后完成；全局设置、SDK 与仓库配置未改。
- 编码扫描、`git diff --check` 通过。保留 read_page 原有其他格式，未混入整文件格式化。
- Widget 布局验证：280/320/420px、明暗主题、200% 文本缩放；数量行不溢出。空/普通/续段/卷/在线/兜底、扫描完成、同长度标记变化、关闭重开均通过。
- Widget 交互验证：章节与书签回调保持原参数，搜索结果和三页签可切换，计数文案更新不改变滚动偏移。没有实际 UI 自动点击成功的额外声明。

完整测试中的既有 `logger_config_test` 调用 LogConfig.init，会向项目 runtime.log 追加测试会话；本轮没有清理原日志。数据库元数据检查显示真实库写入时间早于本轮，未打开真实数据库连接或改真实缓存/进度。

## 隔离候选启动与 GUI 限制

解压目录：`E:\AI\AiCoding\legado_windows\build\candidate-qa\1.0.68-164\legado-windows`。

Windows SharedPreferences 通过 KnownFolder 和 PE 应用身份查找配置，仅切 CWD 不足以隔离。因此只对解压的验收 EXE 版本资源作同长度替换：CompanyName=`toc.qa.0164`、ProductName=`toc_summary_qa`，使用独立的系统配置命名空间。所有其他包内文件（含 app.so 和 DLL）逐文件 SHA256 不变，交付 ZIP 不变；测试过程也未生成该命名空间的持久设置文件。浮窗 LOCALAPPDATA 另指向 QA 目录。

验收元数据与原始文件哈希：`build/toc-summary-qa/candidate-manifest.json`。启动日志确认 DB 位于 QA 的 `data/legado.db`，首帧 **18ms**，关闭钩子安装成功，未见启动 ERROR；Windows 控件树读到空书架、导入按钮、三类导航等。

**实际 GUI 验收未完成**：computer-use 置前窗口连续两次返回 `failed to activate captured window`，画面受其他窗口遮挡。遵循工具恢复限制停止输入，没有导入合成书籍或冒充完成点击/缩放/扫描中关闭。该未导书进程经 PID 和完整 EXE 路径核对后作测试清理；这不属于正常关闭耗时测试，不能推出关闭性能结论。

## 待用户真人验收

1. 从候选包独立解压，确认关于页 1.0.68+164；不要把本轮修改身份的 QA EXE 当成交付文件。
2. 目录页签显示数量行；卷标题单列卷数，续段仍按项；书签、搜索页不显示该行。
3. 窄/普通/最大化窗口检查遮挡、换行、点击章节、回到当前章、滚动位置及书签跳转。
4. 隔离数据中检查首次 quickInit→fullScan、规则/编码重扫后的数量变化、空与全兜底、关闭重开目录；不为计数触发额外扫描。
5. 按 `docs/CLOSE_DIAGNOSTIC_PLAN_2026-10-30.md` 的开关表收集五组关闭数据。本版没有完整关闭时间线打点，仍不能断言关闭慢的根因。

普通真人测试可由用户自行使用真实书籍；自动化、重扫关闭和重复关闭测试只使用独立配置与合成/副本数据。本轮没有修改任何关闭等待、规则匹配、TXT 扫描算法、书签迁移或数据库结构。

## 保留性检查

- BAT SHA256：`21980429C6786C2799DD14C88E0ACC7553FCDFA97285904AFEB33909D3BDCE90`，与开工一致。
- dist 中既有 1.0.37-133 ZIP SHA256：`6C3D4977DB8CBAB15252F312215BE74E5B4D2ECCF5DAEC371E024519C5C24A44`，与开工一致。
- 既有四个候选包与全部用户未跟踪路径保留。候选 ZIP 只保存在 build；不向 Git 提交运行日志、数据、候选二进制和 QA 脚本。
