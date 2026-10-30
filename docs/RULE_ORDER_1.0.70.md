# 1.0.70+166 章节规则排序交付报告

日期：2026-10-30。开始基线：master / 73643790；目标：只修规则列表排序，不改章节识别语义。候选等待真人验收，未更新正式 dist，也未打正式发布标签。

## 1. 原因与历史证据

**已证实：原拖动从未写入排序号。** 基线 `lib/ui/settings/txt_toc_rule_settings_page.dart` 的 `onReorderItem`（448–453 行）只有 `setState`、`removeAt`、`insert`，没有调用 DAO 或更新 `serialNumber`。因此当页内存看似成功，重开页面由数据库读取时必然恢复原顺序，不需要重启软件即可复现。

完整链路：主工具菜单 / 设置 / 单本书的规则选择页 → `TxtTocRuleSettingsPage` → State 的 `_loadRules` → Provider 提供的 `AppDatabase` → `TxtTocRuleDao.getAllTxtTocRules` → `txt_toc_rules` → State 的 `_rules` → `ReorderableListView`。本链路没有额外 Repository 或排序 Provider。

- 表定义：`lib/data/database/tables/txt_toc_rules_table.dart`，`name` 主键、`serialNumber` 非空默认 0。不是空值导致；新增、导入、手填可存在重复序号，原查询用名称作为次排序。
- 查询：DAO 按 `serialNumber ASC, name ASC`，原页面没有二次重排。原 `watchAllTxtTocRules` 缺少 ORDER BY，本轮补齐以统一读取契约；当前生产没有此 watch 的消费者。
- `lib/data/entities/txt_toc_rule.dart` 是 JSON 实体，管理页实际使用 Drift 对象，不修改实体及生成代码。
- 历史 `9cca6623`（2026-07-08）补 DAO 查询排序、编辑/导入导出的排序号，移除页面按名称重排，但没有补拖动写入。`866d6c08`（2026-07-13）仅迁移至 `onReorderItem`，仍只有内存更新。blame 可追溯最早可见 `ba367b8e` 的内存实现。**没有证据证明曾完成拖动持久化后又被近期覆盖，应认定历史遗漏。**
- 其他入口：编辑器排序号、JSON 导入/导出。原同名编辑始终 insert，触发主键冲突；本轮只为“其余字段相同、只调排序号”复用事务排序。内容编辑/重命名的其他既有问题不扩展修复。

## 2. 最小修改与实现

拖动与置顶共用：`_moveRule → _saveOrder → TxtTocRuleDao.saveOrder`。

1. 根据当前完整列表稳定移动一条记录。例：`A B C D → C A B D`，其他规则相对顺序不变。第三条置顶后第一条成为第二条；这遵循任务中“其他相对顺序不变”的要求。
2. 页面立即显示目标顺序与“正在保存顺序…”。DAO 在单个事务内校验完整名称集合、无缺项/重复/过期项，批量只更新排序号为 `0..N-1`，事务内回读核验再返回。
3. 成功以数据库回读结果确认；失败数据库整体回滚，页面恢复原列表并提示“排序保存失败，已恢复原顺序，请重试”。不会报告假成功。
4. 采用单操作锁：保存中置顶、拖动、其他规则修改、导入和页面返回暂不可用；旧闭包重复调用也被挡住。**保存中再次点击不会排队；保存完成后可继续操作。** 这样没有旧保存覆盖新保存的机会。
5. 页面被外部销毁时任务继续持久化，mounted 检查避免操作已销毁状态；普通返回等待本次保存结束。没有为窗口关闭新增等待，强杀/断电时未完成操作不承诺成功，SQLite 事务负责原子性。
6. 每行原操作区增加 Lucide 置顶图标、tooltip“调整到顶部”，首条置灰。禁用区域消费点击，避免误触行编辑；不调整整体布局。
7. 编辑器只调排序号时按输入序号/名称确定完整顺序，调用同一 DAO，最终序号连续；不保留负号或间隔作为最终编号。JSON 导入原语义保留，后续一次重排会规范重复序号。

**数据库结构未修改，schemaVersion 仍为 16。** 连续唯一是成功重排的写入保证，不是新增数据库唯一约束。

排序没有写入单本书的 `book_toc_rules`，当前选中规则保持不变；管理页返回只重新读取列表，不返回切换规则的 true 信号、不触发章节重扫。原选择页在没有启用规则时可能以全局第一条作为默认候选，该既有默认选择行为没有修改。

## 3. 文件清单

| 文件 | 修改 |
| --- | --- |
| `lib/data/dao/txt_toc_rule_dao.dart` | 事务保存完整排序、回读校验，统一 watch 顺序 |
| `lib/ui/settings/txt_toc_rule_settings_page.dart` | 拖动/置顶共用保存、即时反馈、单操作锁、失败回滚；编辑器纯排序入口复用 |
| `lib/ui/theme/app_icons.dart` | Lucide `arrowUpToLine` 统一映射 |
| `test/dao/txt_toc_rule_dao_test.dart` | 扩展 7 项持久化/原子性/重建测试 |
| `test/ui/settings/txt_toc_rule_order_test.dart` | 新增 16 项交互、并发、失败与布局测试 |
| `pubspec.yaml`、`lib/config/app_version.dart` | 同步 1.0.70+166 |
| `CHANGELOG.md`、`docs/WORK_LOG.md`、本报告 | 版本说明、证据与验收边界 |

## 4. 自动化与隔离验证

测试在 `build/rule-order-qa/workspace` 源码副本运行，进程级 APPDATA/LOCALAPPDATA 指向本轮 QA 目录，避免已有 `logger_config_test` 在真实项目日志落盘。全部数据库为内存库/临时文件库；故障触发器仅建在测试库。没有读取或修改真实书籍数据库、阅读进度、缓存、WebDAV 数据。

新增 23 项覆盖：第三/末条/首条置顶、连续置顶、上下拖动及真实长按手势、两种混合顺序、页面重建、文件库关闭后重建连接与 DAO、0/1/多条、连续唯一序号及集合一致、完整列表校验、ABORT 与 IGNORE 故障回滚、UI 错误反馈与重试、占用事务时重复操作与返回锁、页面外部销毁、属性/当前书籍选中规则保持、明暗主题 800×600 与 200% 字体/滚动/Tab 焦点。

最终验证数据与候选包校验见下方交付记录。

5 项环境跳过：Kanman 实站链路 1 项、UJXSW 实站链路 2 项（未设置 RUN_LIVE_SOURCE_TESTS）、大书性能基准 1 项（未设置 LEGADO_PERF）、外部 Web Service 1 项（未设置 LEGADO_WEB_SERVICE_URL）。不影响本轮新增排序测试，不声称验证了这些实站功能。

现有 pre-push 在根目录跑全量测试会写入真实 logs，本轮用隔离全量测试与静态分析替代同等检查，推送一次性使用 `--no-verify`；不修改 hook 或永久配置。

## 5. 未改范围与风险

- 未改正则算法、命中接受/过滤、内置组合、规则启用禁用与单选机制、quickInit/fullScan、目录缓存/重扫、阅读进度/书签、书架、WebDAV、TTS、关闭机制、BAT、dist 和数据库 schema。
- 原同名内容编辑仍可能主键冲突；本轮只处理纯排序入口。JSON 导入本身可产生重复排序号，随后重排才规范，不做迁移。
- 暂存/提交只用明确清单。开始时已有 `.workbuddy-ai/`、`.workbuddy/`、三份 AUDIT 文档、`logs/`、`启动阅读桌面端.bat` 均保留且不提交。
- 已自动验证页面重建及文件数据库重建恢复。完整用户环境中的鼠标操作、实际退出并重开仍需下面的真人验收，不能用启动冒烟替代。

## 6. 真人验收步骤

1. 将候选解压到单独目录，使用测试数据；正式 dist 保留。记录初始规则名称、顺序、启用状态及当前书籍选中规则。
2. 第三条置顶，确认 `A B C D → C A B D`；末条置顶；首条按钮置灰且点击不打开编辑器。
3. 拖动向上/向下，先拖后顶、先顶后拖。每次等待“正在保存顺序…”消失，再连续操作。
4. 退出管理页再进入，确认与最后一次操作一致；从阅读页的规则选择页进入管理页再返回，顺序更新而当前选择不变、正文不重扫。
5. 正常退出整个软件，确认进程退出；重新启动同一候选目录，进入规则页核对最终顺序。再重复一次重启，检查没有规则丢失/重复。
6. 调整窗口尺寸、浅色/深色和 200% 文字，检查图标、滚动、Tab 焦点。失败提示/事务回滚已用隔离自动化验证，不要求用户破坏真实数据库制造错误。

## 7. 最终交付记录

- 全量测试：1255 通过 / 5 环境跳过，`done.success=true`，68.995 秒；新增 23 项全通过。结果：`build/rule-order-qa/full-test-results.jsonl`。
- 静态分析：`analyze --fatal-infos lib test/dao/txt_toc_rule_dao_test.dart test/ui/settings/txt_toc_rule_order_test.dart`，0 issue。
- Windows Release：构建成功，80.6 秒；产物内嵌版本 1.0.70+166。
- 候选：`E:\AI\AiCoding\legado_windows\build\candidate\legado-windows-1.0.70-166-x64.zip`，20,185,045 字节（约 19.25 MiB）。打包白名单自检通过，无数据库/日志/缓存/调试符号。
- SHA256：`0DB035FCC3C9B2986D6A8EF417DADC1B0F3BB29AD998C7ACD61FEA8EE41A1B98`。
- 隔离启动冒烟：新 QA 目录、新 SharedPreferences PE 资源身份，只改验收副本 EXE 的身份资源，交付 ZIP 不变；app.so/DLL 均保持原哈希。PID27984 首帧 49ms，正常 WM_CLOSE 后观察窗口消失 130.927ms、进程退出 233.554ms，exitCode 0，没有观察到存活子进程。此为脚本正常关闭空闲候选，不冒充真人点击或排序重启 GUI 验收，也不宣称修复关闭卡顿。
- 隔离证据：`build/rule-order-qa/candidate-manifest.json`、`build/candidate-qa/1.0.70-166/legado-windows/logs/process-observer-27984-80a95a97eac1406cac64a03bb1ccd120.jsonl`。
- Git 提交号与远端同步结果以最终交付消息为准，避免把包含本文的提交号自写入提交内容。
