# AGENTS.md — AI 开发指南

本文件帮助 AI 编程工具快速理解项目结构和开发规范。

> **多模型协作**：本项目由多个 AI 模型交替开发。动手前必须先读 `docs/WORK_LOG.md`，它记录当前基线、进行中的工作、已定的技术决策和明确不要改动的地方；每次交付后也必须回写该文件。

## 通用 AI 工程规范

本工作树通过 [AI_ENGINEERING_STANDARD.md](../../AI_ENGINEERING_STANDARD.md) 加载通用工程规则的唯一权威正文。当前采用 `2.5.0`（稳定可用版，更新日期 `2026-11-28`），正文 SHA-256：`F50C9B4601B2A622B23B67B137481661B5B4BAA8AE8FE48CDBC1432D672F3D9C`。开始开发前必须实际读取并核对版本、状态和来源；与声明不一致时以磁盘内容重新核对并报告影响，不自动扩大任务或改写规范。

该相对路径依赖现有外层项目布局，新克隆不保证包含规范源。源文件缺失时应明确报告“通用规范未加载”，按项目既有治理核实并找到当前采用的可访问来源；不得仅凭本声明视为已加载，也不在本树复制维护另一份正文。本文件维护项目事实和专属约束，`docs/DEVELOPMENT_LOOP.md` 维护工作流，`docs/WORK_LOG.md` 维护当前基线与交接状态。

## 项目简介

Legado 阅读 Windows 桌面版，基于 Flutter 的多源网络小说阅读器。

- **技术栈**: Flutter 3.12+ / Dart 3.x
- **平台**: Windows Desktop
- **状态管理**: Provider + ChangeNotifier
- **数据库**: Drift (SQLite)，schemaVersion = 14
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
├── providers/                # 状态管理（14 个 Provider）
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

`.git/hooks/` 不进版本库，所以每个新克隆都要跑一次。装好后 `git push` 前会自动跑 `dart analyze lib --fatal-infos` 和 `flutter test` 全量（约 40 秒），任一失败即中止推送。

检查逻辑在 `scripts/pre_push_checks.sh`，改那份即时生效，不用重装。确认要跳过某次检查时用 `git push --no-verify`。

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

## 开发规范

固定协作流程、书源格式兼容流程、UI 修改流程和 Git 备份流程见 `docs/DEVELOPMENT_LOOP.md`。后续代码修改应优先遵守该文档，再结合本文件的模块规范执行。

UI改版按 [UI视觉与体验审核职责](docs/DEVELOPMENT_LOOP.md#ui视觉与体验审核职责) 核对原图、代表页面与实际效果；较大改版安排独立复核，具体职责及扩页条件只维护在开发循环。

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

`lib/ui/reader/read_page.dart` 是最复杂的文件（6000+ 行），包含：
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

完整的项目结构和文件表见 `PROJECT_MAP.md`。
