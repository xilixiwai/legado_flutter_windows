# AGENTS.md — AI 开发指南

本文件帮助 AI 编程工具快速理解项目结构和开发规范。

> **多模型协作**：本项目由多个 AI 模型交替开发。动手前必须先读 `docs/WORK_LOG.md`，它记录当前基线、进行中的工作、已定的技术决策和明确不要改动的地方；每次交付后也必须回写该文件。

## 通用 AI 工程规范

本工作树采用 `E:\AI\AiCoding\ai_standards\AI_ENGINEERING_STANDARD.md` 作为跨项目通用工程规则的唯一权威来源，当前试点版本为 `2.6.0-rc.3`（候选修订版，更新日期 `2026-11-30`）。开始开发前必须实际读取该文件并确认版本、状态和来源；版本不符时以磁盘为准复核并报告影响，不自动扩大任务或改写规范。

该权威源为本机目录；新克隆或无法访问时应报告“通用规范未加载”，不得仅凭本声明视为已加载，也不在本树复制维护另一份正文。本文件维护项目事实和专属约束，`docs/DEVELOPMENT_LOOP.md` 维护工作流，`docs/WORK_LOG.md` 维护当前基线与交接状态。

维护、升级、项目接入和候选验收流程见 `E:\AI\AiCoding\ai_standards\STANDARD_GOVERNANCE.md`；需要改变项目决定时遵循现有治理和授权流程，不复制通用规范正文。

## 项目简介

Legado 阅读 Windows 桌面版，基于 Flutter 的多源网络小说阅读器。

- **技术栈**: Flutter 3.12+ / Dart 3.x
- **平台**: Windows Desktop
- **状态管理**: Provider + ChangeNotifier
- **数据库**: Drift (SQLite)，表结构与迁移见 `lib/data/database/app_database.dart`
- **网络**: Dio
- **解析引擎**: XPath / JsonPath / Jsoup / 正则 / JavaScript

## 项目定位与外部参考规则

本项目历史上参考了原 Legado 项目（gedoor/legado，Android）的部分功能、设计和实现思路，现面向 Windows 桌面环境独立开发和维护。官方上游仓库已于 2026-05-27 清空并停止更新（详见 `docs/adr/ADR-0002-independent-upstream-policy.md`），后续开发**不再主动跟踪原项目**，也不以原项目的维护状态作为任何开发工作的前提。

后续开发 Agent 必须遵守：

- **普通开发任务**：先分析本项目自身源码、测试和现有架构，不必主动搜索或调查原项目。
- **遇到尚无解决方案的具体问题**：围绕该问题检索成熟阅读器、Legado 社区延续仓库与复刻项目、官方文档和可靠技术资料，比较可行方案后再决定是否采用。
- **发现其他项目的可行实现**：先评估与 Windows 环境的适配性、维护状态、许可证、依赖和回归风险，再决定是否借鉴；优先学习设计思路和问题解决方法。需要移植代码时，必须核实许可证、版权声明和技术兼容性。
- **本项目已有可用实现时**：不要为了跟随其他项目而无理由替换。
- 外部资料仅作为解决问题的依据，不要求与任何单一项目保持同步。

## 目录结构

```
lib/
├── main.dart                 # 入口，Provider 注册，路由
├── analyzer/                 # 书源规则解析引擎
├── data/
│   ├── database/             # Drift 数据库（表定义 + 迁移）
│   │   ├── tables/           # 表定义文件
│   │   └── app_database.dart # 数据库主类，schemaVersion，迁移策略
│   ├── entities/             # 数据实体（Book, BookChapter, BookSource...）
│   └── dao/                  # 数据访问对象
├── model/                    # 业务逻辑层
│   ├── local_book/           # 本地书籍（TXT/EPUB 解析）
│   ├── book_chapter_list.dart
│   ├── book_content.dart
│   ├── chapter_preloader.dart
│   └── content_processor.dart
├── providers/                # ChangeNotifier 状态管理
├── ui/                       # 界面层
│   ├── bookshelf/            # 书架
│   ├── reader/               # 阅读器（最复杂的模块）
│   ├── search/               # 搜索
│   ├── source/               # 书源管理
│   ├── settings/             # 设置
│   ├── book_info/            # 书籍详情
│   └── rss/                  # RSS
└── utils/                    # 工具类
```

## 新克隆的第一步：装 pre-push 钩子

```bash
sh scripts/install_git_hooks.sh
```

`.git/hooks/` 不进版本库，所以每个新克隆都要跑一次。装好后 `git push` 前会自动跑 `dart analyze lib --fatal-infos` 和 `flutter test` 全量，任一失败即中止推送；实际耗时随测试规模和环境变化。

检查逻辑在 `scripts/pre_push_checks.sh`，改那份即时生效，不用重装。提交、推送授权、交付及允许跳过检查的条件见 `docs/DEVELOPMENT_LOOP.md`，不得仅凭本入口自行跳过。

## 常用命令

```bash
# 运行应用
flutter run

# 静态分析
dart analyze lib/

# 运行测试
flutter test

# 生成 Drift / JSON 序列化代码
dart run build_runner build --delete-conflicting-outputs

# 仅分析单个文件
dart analyze lib/path/to/file.dart

# 审计零引用的直接依赖（加依赖前后都值得跑一次）
sh scripts/audit_unused_deps.sh
```

**加新依赖前先确认现有的能不能做到。** 项目历史上攒过 9 个零引用的直接依赖（`flutter_riverpod`、`google_fonts`、`shimmer`、`uuid`、`cookie_jar`、`dio_cookie_manager`、`json5`、`intl`、`convert`），都是"先加上以后可能用"留下的。`scripts/audit_unused_deps.sh` 能列出当前零 import 的直接依赖，但输出只是线索——原生插件、代码生成器、lint 规则集本来就不会被 import，每条都要人工确认再动手。

**删依赖后必须跑 `flutter build windows`**，`flutter test` 全绿不足以证明安全：测试只覆盖 Dart 侧，插件类依赖可能只在构建期才暴露缺失。

## UI 开发默认工作流（极速防拖慢版）

**触发边界**：仅用于新页面开发或实质性视觉／布局改版。错字、几像素尺寸或间距微调等局部小修直接修改并局部验证，不走预览。前述适用任务若用户尚未提供设计图或路径，先用一句话询问：“是否有对应的设计图，如有请提供其路径或位置？”并等待答复。

**主题依据**：用户确认设计依据后，核对当前工作树的主题索引、适用主题规范和参考图；月隐山海沿用已确认的透景银蓝玻璃，其他主题保持各自风格与令牌。旧页清单仅用于分批规划，不授权批量改源码。

### Step 1 — 极简 HTML 预览校准（严禁先改业务代码，严格控制在极少轮次内直出）

- **严格豁免重流程**：预览阶段不跑空间门禁、不读取 `WORK_LOG.md`、不通读无关业务／Provider／历史测试源码；不编写复杂 JavaScript 交互（例如真实筛选或分页），也不自行启动浏览器为 HTML 截图。只查看用户提供的设计依据及当前主题所需的规范／参考图。
- 只在 `build/task-tmp/` 等任务临时目录生成自包含的单文件 HTML；用户确认前不得修改业务源码。根据设计依据直出预览，将迭代控制在极少轮次。
- 仅用目标端可 1:1 等价绘制的基础 CSS：圆角矩形、尺寸与间距、字号、纯色或线性渐变、RGBA 透明度、1px 边框。禁用未确认支持的跨窗口模糊（如 `backdrop-filter`）及混合模式；不添加无依据的编号、徽章或占位文案。
- 同页画清适用的关键视觉状态；涉及半透明或悬浮效果时，提供“浅色密集文字／深色密集文字／纯色”背景切换，核对文字与控件可读性。
- 生成后直接汇报 HTML 文件路径及核心视觉参数摘要（视口／缩放、尺寸／间距、字号、圆角、RGBA／HEX、边框和 CSS px 到目标端逻辑像素／DIP 的映射），然后停止并等待用户确认或提出微调。

### Step 2 — 确认后 1:1 复现编码与克制验证

- 用户确认 HTML 后，按已确认的尺寸、间距、字号、圆角、RGBA／HEX、边框及单位映射实现真实 UI，不擅改视觉或扩大范围；单页 UI 任务不顺手修改全局版本号、发版变更记录。
- 仅对受影响文件运行静态分析，并运行一个局部测试文件；不跑全量回归或自建易挂死的无头批量截图测试。单条命令超过 2–3 分钟无输出时立即中止并排查。
- 桌面端视觉验收优先给出最小实窗启动方式，由用户目检或手动截取 1–2 张图确认；按 §6.5 汇报验证结果和未验证项。

## 开发规范

固定协作流程、书源格式兼容流程、UI 修改流程和 Git 备份流程见 `docs/DEVELOPMENT_LOOP.md`。后续代码修改应优先遵守该文档，再结合本文件的模块规范执行。

UI改版按 [UI视觉与体验审核职责](docs/DEVELOPMENT_LOOP.md#ui视觉与体验审核职责) 核对原图、代表页面与实际效果；较大改版安排独立复核，具体职责及扩页条件只维护在开发循环。

**先判断必要性，再按轻量 SDD 开发**：在现有任务卡中写清用户收益、证据与取舍、可观察行为、范围及验收/停止条件；小改动几句话即可。发现的缺口或技术研究只是候选，不能自动变成近期任务。用户问“还有什么没完成/下一阶段”时，先说明真实未完收尾，再给少量有理由的建议；完整候选盘点不等于连续实施授权。信息充分的已授权任务自主推进，严重正确性风险按证据处理，验收并完成必要交付后停止扩展。具体规则见 [开发前的必要性与优先级判断](docs/DEVELOPMENT_LOOP.md#开发前的必要性与优先级判断2026-11-27)。

### 数据流架构

```
UI (Consumer<Provider>)
  ↓ 调用方法
Provider (ChangeNotifier)
  ↓ 调用 DAO / Service
DAO (DriftAccessor) → Database
Service (Model 层) → 网络 / 文件
```

### 修改数据库表的流程

1. 修改 `lib/data/database/tables/xxx_table.dart` 添加列
2. 修改 `lib/data/database/app_database.dart`：
   - 递增 `schemaVersion`
   - 在 `onUpgrade` 中添加 `m.addColumn()` 迁移代码
3. 修改对应的 `lib/data/entities/xxx.dart` 实体类
4. 运行 `dart run build_runner build` 重新生成代码
5. 更新 `lib/providers/xxx_provider.dart` 中的 `_fromDbModel` 和 `_toCompanion`

### Provider 规范

- 每个 Provider 继承 `ChangeNotifier`
- 状态变更后必须调用 `notifyListeners()`
- 异步操作用 `_isLoading` 标记加载状态
- UI 层通过 `Consumer<XxxProvider>` 或 `context.read<XxxProvider>()` 访问
- 跨 Provider 依赖：在 UI 层协调，不在 Provider 构造函数中注入

### 翻页动画

翻页动画统一在 `lib/ui/reader/read_view.dart` 的 `_AnimationPainter` 中实现，`PageFlipStyle` 枚举定义在 `lib/ui/reader/page_entities/page_flip_style.dart`。早期基于 `PageDelegate` 的 `page_view/` 方案已删除，不要重建，详见 `docs/WORK_LOG.md`。

### 阅读器模块注意事项

`lib/ui/reader/read_page.dart` 是阅读器主入口，包含：
- 章节加载与分页
- 翻页逻辑（上下章、跳过卷标题）
- TTS 朗读控制
- 搜索功能
- 书签管理
- 阅读会话追踪

修改阅读器时需注意：
- `_chapters` 是本地书籍章节列表（`ChapterInfo`）
- `_onlineChapters` 是在线书源章节列表（`BookChapter`）
- 卷标题（`isVolume = true`）在翻页、搜索、字数预加载中应被跳过
- 使用 `_findNextChapterIndex()` / `_findPreviousChapterIndex()` 进行章节导航

### 本地书籍章节解析

`lib/model/local_book/txt_parser.dart`：
- `_chapterPatterns`：章节标题正则列表
- `_volumePatterns`：卷标题正则列表
- `_isChapterTitle()`：检测章标题
- `_isVolumeTitle()`：检测卷标题
- `_extractTitle()`：去除标题末尾标点
- `fullScanChapters()`：全文章节扫描，返回 `ChapterOffset` 列表

修改解析逻辑后，需要在测试样本 `test/fixtures/sample_chapters.txt` 中验证。

### 调试日志

使用 `lib/utils/logger.dart` 中的 `LogHelper`：
```dart
LogHelper.debug('调试信息');
LogHelper.info('运行信息');
LogHelper.warning('警告', error: e);
LogHelper.error('错误', error: e, stackTrace: st);
```

避免在 build 路径中使用 `print()`，会导致日志泛滥。

### 代码生成

以下文件由 `build_runner` 自动生成，**不要手动编辑**：
- `*.g.dart`（Drift 数据库代码、JSON 序列化）
- `*.freezed.dart`（不可变数据类）

修改源文件后运行：
```bash
dart run build_runner build --delete-conflicting-outputs
```

## 关键数据流

### 在线书籍阅读
```
SearchProvider → BookInfoPage → ChapterProvider
  → BookChapterListService (获取目录)
  → ReadPage → BookContentService (获取内容)
  → ChapterPreloader (预加载)
```

### 本地书籍阅读
```
BookshelfProvider.importLocalBook()
  → LocalBookImportService (保存到 DB)
  → ReadPage → TxtParser.fullScanChapters() (扫描章节)
  → LocalBookReaderService (读取内容)
```

### 数据备份/恢复
```
SettingsPage → BackupService.backupData() / restoreData()
  → 直接操作 DB (raw SQL)
  → 完成后调用 BookshelfProvider.refreshBooks() 刷新 UI
```

## 测试

```bash
# 运行所有测试
flutter test

# 运行单个测试文件
flutter test test/local_book/txt_parser_test.dart

# 运行指定测试用例
flutter test --plain-name "测试名称"
```

测试文件位于 `test/` 目录，按模块组织。

## 详细文档

按需使用 `PROJECT_MAP.md` 定位模块；项目规则以本文件为准，当前状态与决策以 `docs/WORK_LOG.md` 为准，具体实现以源码为准。

- **交付格式收尾自检**：项目入口（如 `AGENTS.md`）应在末尾保留交付格式收尾核对提醒：涉及 `§6.5` 规定的重要、跨会话／跨 Agent、数据迁移、重要诊断或明确排查任务（含对应 `BLOCKED`/`UNVERIFIED` 结论）时，发送前核对是否按 `§6.5` 逐一列出 8 个固定字段（用户或项目另有指定格式时优先遵循）；简单、低风险任务按 `§6.5` 可压缩汇报，但不得省略影响判断的完成状态、验证结果、风险或下一步。
