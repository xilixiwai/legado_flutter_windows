# 开发交接日志

本文件用于**多个 AI 模型之间交接开发状态**。`CHANGELOG.md` 记录面向用户的已发布变更，本文件记录**过程信息**：当前基线、正在进行的工作、已做的技术决策及其理由、以及明确不要动的地方。

## 给接手模型的使用说明

1. **接手前先读本文件全文**，再读 `AGENTS.md` 和 `docs/DEVELOPMENT_LOOP.md`。
2. 每次交付（含纯文档、纯配置改动）必须在「交付记录」顶部新增一条，与 `CHANGELOG.md` 的版本号一致。
3. 工作**中途被打断**时，必须更新「进行中」小节，写清下一步的具体动作，不要只写"待继续"。
4. 做了架构或方案取舍时，写进「技术决策」并附理由，避免后续模型反复推翻同一决定。
5. 「不要动的地方」是已经确认过的结论，改动前必须先和用户确认，不要当成待清理项。

---

## 当前基线

- 版本：见 `pubspec.yaml` 与 `lib/config/app_version.dart`（两者必须一致）
- `dart analyze lib`：**完全干净，0 issue**（1.0.12+108 起）。若出现新 info，说明是本次改动引入的，不要当成既有噪声放过。
- `flutter test`：全量通过，4 项按环境跳过
- 分支：`master`，直接提交推送，不新建分支

## 进行中

（无）

## 技术决策

### 翻页动画的实现位置（2026-08-25）

真实翻页动画由 `lib/ui/reader/read_view.dart` 的 `_AnimationPainter` 实现，覆盖 `PageFlipStyle` 全部 5 种样式。

早期的 `lib/ui/reader/page_view/` delegate 方案（`ReadPageView` + `PageDelegate` 及 4 个子类）已删除：`ReadPageView` 从未被实例化，且各 delegate 的 `_paintWidget` 只有 `canvas.save/translate/restore`、没有任何 draw 调用，接上也只会渲染空白页。

`PageFlipStyle` 枚举保留，已迁至 `lib/ui/reader/page_entities/page_flip_style.dart`。**不要重建 delegate 方案**；翻页动画改动一律在 `read_view.dart` 内进行。

### 数据库没有任何外键约束（2026-08-25，实测）

**这条会影响所有涉及 URL 迁移、级联删除的判断，动手前务必先看。**

用 `PRAGMA foreign_key_list(<table>)` 遍历全部 25 张表实测：**没有任何一张表声明外键**，且 `PRAGMA foreign_keys` 为 `0`（未启用）。`test/dao/constraint_test.dart` 测的是主键和唯一约束，不是外键，与实测一致。

注意 `checklist.md` 和 `tasks.md` 里"外键关系已记录（chapters→books）""外键级联删除测试""验证 FK 不报 787 错误"等说法**与当前实现不符**。那两份是 1.0 之前的移植规划文档（源项目 Room 版确实有外键），不是当前实现的描述，不要据此假设有 FK 语义。

推论：更新 URL 时"先改子表、后改父表"在本项目里不会触发 SQLite 787，因为没有约束可检查；`PRAGMA defer_foreign_keys` 在本项目里是**空操作**，不要为了"保险"到处加。级联删除若有需要，必须在应用层显式实现。

### 换源 URL 迁移存在两套实现（2026-08-25，已定：保持现状）

- **线上使用**：`lib/model/book_url_migration_service.dart` 的 `BookUrlMigrationService`（1.0.7 起）。迁移面广，覆盖章节、书签、阅读记录、分组、阅读统计、目录/正文缓存和 Web Service 绑定。但在事务内**先更新 6 张子表的 `book_url`、后更新 `books`**，且没有 `PRAGMA defer_foreign_keys`。
- **已孤立**：`lib/data/database/book_source_migration.dart` 的 `BookSourceMigration`（`tasks.md` T3.5 方案）。写入顺序用 `defer_foreign_keys ON/OFF` 包裹，另有缓存目录合并与冲突改名逻辑，有 `test/dao/book_source_migration_test.dart` 覆盖，并有一个未接入路由的 UI 页 `lib/ui/source/book_source_migration_page.dart`。

**两者不是重复实现，粒度不同**，这点此前描述有误：

- `BookUrlMigrationService.migrateBook` 是**单本书**迁移，按书籍 URL 精确匹配，更新 `chapters.book_url`、`bookmarks`、`read_records`、`book_group_relations`、`book_toc_rules`、`reading_sessions` 和 `books`，并复制 `CacheDao` 中的目录/正文/图片/原始 HTML 缓存行。批量换源页按选中书籍逐本调用。
- `BookSourceMigration.migrateBookSourceUrl` 是**整个书源**换 URL，按前缀匹配批量改写 `chapters.book_url`、`chapters.url`、`books.book_url`、`books.toc_url`、`search_books.origin`、`book_sources.book_source_url`。它**不碰**书签、阅读记录、分组、自定义目录规则和阅读统计。

**结论：不做合并，也不删除任何一方。** 原计划（把 `defer_foreign_keys` 和缓存目录合并补进新实现，再删旧实现）经核实后作废，三条依据：

1. `defer_foreign_keys` 在本项目是空操作，见上一条「数据库没有任何外键约束」。补进去是无效防御代码。
2. 旧实现的缓存目录逻辑（`_migrateCacheDirectory` / `_mergeCacheDirectories` / `_conflictCachePath` / `_getCacheDirName`）针对的是 `book_cache/<host>_<path>/` 这种**从未存在过的目录结构**。实际 `book_cache/` 是按 `bookUrl.hashCode.abs()` 命名的扁平文件（见 `PathUtils.getBookCachePath` / `getEpubCachePath`），且只用于本地 TXT/EPUB 书籍，本地书不存在换域名场景。补进去等于移植一套面向虚构结构的死逻辑。
3. 旧实现有 329 行测试，覆盖了前缀边界这个真正难写的部分（`should not update URLs with a shared prefix`、`supports delimiter-terminated prefixes`，即避免 `.../57` 误匹配 `.../5789`）。删掉会连带删掉这批测试。它从未被实例化，Release 构建会 tree-shake，运行期零成本。

**给后续模型的判断口径**：`BookUrlMigrationService` 是线上路径，换源相关改动都在它里面做；`BookSourceMigration` 是有测试覆盖但未接线的书源级迁移储备，`cleanSourceConfig()` / `fixBookSourceData()` 两个数据修复工具同理（仅被未接线的 `book_source_migration_page.dart` 调用）。多模型协作的混淆用本文档消除，不要靠删代码消除。要接线或要删除，都先问用户。

**已知设计取舍（非缺陷）**：`migrateBook` 迁移后**不改写 `chapters.url`**，章节 URL 仍指向旧域名，`test/model/book_url_migration_service_test.dart:129` 显式断言了这一点。这样已缓存正文（按 `bookUrl + chapter.url` 作键）在换域名后仍能命中；换源后重新拉取目录时章节 URL 才会更新为新域名。如果用户反馈"换域名后未缓存章节抓取失败"，根因在这里，届时再评估是否需要同步改写 `chapters.url`。

## 不要动的地方

### 未接入但有测试覆盖的 entity / DAO

`lib/data/entities/` 与 `lib/data/dao/` 下有约 20 个文件在 lib 内没有任何 import，例如 `read_record_dao`、`dict_rule_dao`、`keyboard_assist_dao`、`server_dao`、`rss_star_dao`、`cache`、`cookie`、`search_keyword`、`txt_toc_rule`、`http_tts`、`book_list_rule`。

这些是照源项目 21 个 DAO 铺好的预留数据层表面（见 `tasks.md` T3），**大部分在 `test/dao/` 下有对应测试**，不是死代码。删除会连带删掉测试并缩小回归基线。清理前必须先和用户确认。

注意 `read_record_dao`（未接入）与 `rss_read_record_dao`（`rss_provider.dart` 在用）是两个不同文件，容易混淆。

### 阅读器性能红线

见 `docs/DEVELOPMENT_LOOP.md`「长时阅读与听书性能红线」。已确认当前实现是干净的：阅读器内无 `BackdropFilter`，Timer / StreamSubscription / AnimationController 均在 `dispose` 中释放。新增改动不要破坏这两点。

---

## 交付记录

格式：`版本 — 日期 — 摘要`；只写对后续开发有用的过程信息，用户可感知的变更写在 `CHANGELOG.md`。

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
