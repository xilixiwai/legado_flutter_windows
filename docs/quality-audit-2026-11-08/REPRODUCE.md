# 同条件复测

主报告：`docs/QUALITY_AUDIT_2026-11-08.md`。本轮不改产品版本，不把诊断探针混入正式test目录；Git记录报告和结构化结果，可执行脚本及完整日志在本地证据包。**请保留该ZIP**；`build/`不受Git保护，Git bundle不包含它。

2026-11-26 资料重新归并：原 ZIP 已按原字节保留在 `build/retained-archive/2026-11-13/history-evidence.tar.xz`，先依 [归并与恢复索引](../ARCHIVE_RETENTION_2026-11-26.md) 将 `2026-11-13/history/build/quality-audit-20261108/quality-audit-evidence.zip` 单独恢复到新任务目录，再按本目录 `artifacts.json` 核对原 SHA256。下文旧路径表示原证据位置，执行复测时应改指恢复后的 ZIP 和独立目录；原始哈希及同条件复测要求不变。

- 证据包：`build/quality-audit-20261108/quality-audit-evidence.zip`。
- SHA256及逐文件摘要：本目录 `artifacts.json`。
- 脚本原件：`build/quality-audit-20261108/run_audit.py`、`audit_benchmark_test.dart`、`audit_probes_test.dart`、`prepare_probes.py`、`audit_memory_test.dart`、`prepare_memory.py`、`audit_controls_test.dart`、`summarize.py`。
- 源码基线：`e37066da`。本次598个已跟踪文件逐字节复制；全量回归和性能基准均使用原始产品源码。探针只在副本read_page末尾追加私有函数导出，完整追加内容保存在ZIP的diagnostic-exports文件；产品逻辑没被替换。结束后该文件恢复原始字节。
- 不运行根BAT、不构建日常Release、不触碰真实书籍/缓存。不使用`flutter clean`、真实profile或`dist/`。缺陷探针使用合成书和两套内存DB，在线请求经override返回合成HTML，既有回归的HTTP测试只用loopback。

## 新建复测目录

在项目根PowerShell执行。先核对证据包摘要与artifacts.json相同。以下仅解压到新建的审查目录；如果`quality-audit-replay`已存在，另选目录名，不覆盖上次结果。

```powershell
Get-FileHash build/quality-audit-20261108/quality-audit-evidence.zip -Algorithm SHA256
$replayRoot = Join-Path (Get-Location) 'build/quality-audit-replay'
New-Item -ItemType Directory -Path $replayRoot
Expand-Archive build/quality-audit-20261108/quality-audit-evidence.zip (Join-Path $replayRoot 'archive')
Copy-Item (Join-Path $replayRoot 'archive/scripts/*') $replayRoot
python (Join-Path $replayRoot 'run_audit.py') setup
```

setup将当前已跟踪源码复制到workspace，并校验字节；同时记录保护清单。以新提交评估优化时使用当前源码即可，必须记录其HEAD；不要悄悄以新源码覆盖“before”结果。脚本按本机已安装SDK `D:/flutter`及PUB_CACHE配置，如其他机器路径不同只调整运行器路径，并记录变化；字体路径固定`C:/Windows/Fonts/msyh.ttc`，SHA见baseline.json。

## 执行顺序

```powershell
python (Join-Path $replayRoot 'run_audit.py') analyze D:/flutter/bin/dart.bat analyze lib --fatal-infos
python (Join-Path $replayRoot 'run_audit.py') suite D:/flutter/bin/flutter.bat test --no-pub --coverage --reporter json
Copy-Item (Join-Path $replayRoot 'audit_benchmark_test.dart') (Join-Path $replayRoot 'workspace/test/audit_benchmark_test.dart')
python (Join-Path $replayRoot 'run_audit.py') benchmark D:/flutter/bin/flutter.bat test --no-pub test/audit_benchmark_test.dart --concurrency=1 --reporter expanded
python (Join-Path $replayRoot 'prepare_probes.py')
python (Join-Path $replayRoot 'run_audit.py') probes D:/flutter/bin/flutter.bat test --no-pub test/audit_probes_test.dart --concurrency=1 --reporter expanded
python (Join-Path $replayRoot 'prepare_memory.py')
python (Join-Path $replayRoot 'run_audit.py') memory D:/flutter/bin/flutter.bat test --no-pub test/audit_memory_test.dart --concurrency=1 --reporter expanded
Copy-Item lib/ui/reader/read_page.dart (Join-Path $replayRoot 'workspace/lib/ui/reader/read_page.dart')
Copy-Item (Join-Path $replayRoot 'audit_controls_test.dart') (Join-Path $replayRoot 'workspace/test/audit_controls_test.dart')
python (Join-Path $replayRoot 'run_audit.py') control D:/flutter/bin/flutter.bat test --no-pub test/audit_controls_test.dart --concurrency=1 --reporter expanded
python (Join-Path $replayRoot 'summarize.py')
python (Join-Path $replayRoot 'run_audit.py') protect
```

诊断导出依赖当前private符号，未来重命名需先适配；不可为使探针通过而改变产品。旧缺陷修复后这些“断言错误存在”的探针应失败，正式回归必须另写正确期望。内存探针调用已挂载ReadPage实际边界预载，快速访问章节；不是GUI点击，也没有模拟30分钟真实阅读。

不要在追加诊断测试后直接运行全量：恢复产品文件后诊断导出已移除；要重跑全量，先在同一隔离目录运行setup，它会只清除四个生成的audit测试并重新同步源码，再按顺序执行。

## 数据与统计契约

| 数据 | 固定内容/尺度 | 时间边界 |
|---|---|---|
| TXT3000 | 3000章、3877893字符、11593893字节；内容SHA在baseline | 流式全扫；单独整本readAsString解码；不包含生成文件 |
| 纯文本分页/搜索 | 5000/50000/500000 UTF16码元；固定中英、数字、URL、标点句循环 | fresh=新Provider，同引擎静态字宽缓存可能已热；hit=同实例重复同章，不能当切章性能 |
| EPUB50/200 | 每章60段×71字符，正文4260字符/章；归一化缓存565029/2260380字节；无图片、无内嵌字体 | parse每次清合成txt/meta再解析，删除计入；OS缓存warm；归一化文本hash见dataset-content-hashes |
| 连续切章 | 前10章逐一readerService.read+新PageProvider.paginate | 10章合计，不含路由、绘制/动画/用户输入 |
| 全文搜索 | 所有章read→displayTextForSearch→searchInSingleChapter；关键词“搜索标记” | 包含投影和命中对象；不含UI结果列表/在线延迟/标题替换；50章3000、200章12000命中 |
| 对照 | 同一200章书，current与一次snapshot交替顺序 | 各3预热、9采样；同命中；对照未接入产品 |
| DB | 100/1000本书查询；100/1000条×10000字符cache | 内存库SELECT；无关cache全表读成本，不等于整个打开书链 |
| 绘制 | 1200×800、微软雅黑20px、DPR1、固定首屏 | picture记录、toImage离屏光栅各30次；JIT无真实GPU/FrameTiming结论 |

一般项预热1次、7采样；median为中间值（偶数取中间两项均值）；P95按nearest-rank。n=7或9时P95就是最大样本，不能用作稳定尾延迟SLA。raw `ms`数组全部保留；7样本JIT有预热/GC波动，应看原始分布。未来重大性能比较沿用paired control的交替次序、≥3预热和≥9样本，并独立重复一个进程批次再认定收益。

EPUB ZIP头带生成时间，原始包散列会变；正文模板和归一化缓存完全固定，需比较其hash、字符数、章节数、命中结果。未报告磁盘物理读取量，N×S是应用逻辑读取量，OS页缓存可能避免实际磁盘IO。

RSS是flutter_tester进程Working Set量级，含JIT/引擎/分配器和其他夹具；没有强制GC，不能把单次差额全解释为泄漏。boundary-memory的主要证据是Map条目和存活TextChar对象随访问章数增长；重复同键100章保持不变。

## 本轮环境问题与处理

初次沙箱中SDK启动/分析子进程受限，已停止无输出的包装器，改为获自动批准的隔离运行。没有把这次环境失败记成产品失败。基准脚手架首次有接口编译错误，修正后记录最终成功采样；内存探针首次把文件IO放在FakeAsync导致等待，移入tester.runAsync后成功。失败/中止日志保留本地，不重复全量测试来掩盖它们。

已运行测试中的MissingPluginException和Drift多实例告警需看对应断言；本轮原套件success=true。原生浮窗通过LEGADO_NATIVE_OVERLAY_EXE指向既有伴生程序仅运行self-test；没有新建GUI会话。最终保护复核439文件零变化。

## 改进后报告模板

每项记录：before/after提交、设备/SDK/字体、模式/窗口、输入hash及规模、预热/样本数、完整耗时数组、median/P95、逻辑读量/缓存命中或存活对象、正确性差异、未测事项。先验证数据/命中/offset一致，再计算变化百分比。任何改变缓存/坐标的方案须说明旧数据兼容；不将清理历史缓存算作性能收益。
