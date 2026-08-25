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
- `dart analyze lib`：0 error，2 条既有 info（`web_service_import_page.dart:285` 字符串插值花括号）
- `flutter test`：全量通过，4 项按环境跳过
- 分支：`master`，直接提交推送，不新建分支

## 进行中

### 第二批小修复（已调研完，未动代码）

目标四项：`[悬浮窗]` 日志归错模块、`reader_drawer.dart` 同分支三元、两处诊断日志残留、TTS 日志惰性求值。**当前仓库尚无任何相关改动**，下面是已确认的事实,可直接据此动手。

**1. `[悬浮窗]` 日志归错模块（read_page.dart）**

先纠正一个此前的错误判断：`DebugFlags.overlayKey`（界面标题「听书悬浮窗」）**不是死开关**。`lib/ui/reader/lyrics_overlay.dart:182` 用的是 `Logger.module(DebugFlags.overlayKey, ...)`，显式传模块，开关对它是生效的。

真正的问题只在 `read_page.dart` 的 `_onTtsStateChanged` 里那两条 `LogHelper.debug('[悬浮窗] ...')`：它们走消息推断，而 `logger.dart` 的 `_inferModule` 把 `[悬浮窗]` 归到了 `readerKey`（和 `[Reader]`、`[Restore]` 同一分支）。

注意默认值：`reader = true`、`overlay = false`。所以把这两条改归 `overlayKey` 后，它们会从「默认可见」变成「默认隐藏」——这符合开关本意（tip 写的就是记录悬浮窗流程），也能减少长时间听书的日志量，但属于可感知的行为变化，需在 CHANGELOG 说明。

**2. TTS 日志惰性求值（同一处代码）**

`_onTtsStateChanged` 每次 TTS 通知都会先把字符串拼好（含 `text.length > 30 ? text.substring(0, 30) : text`）再交给 `LogHelper.debug`，被级别门槛丢掉也已经算完了。听书时每句触发一次。

已确认 `lib/` 内**没有任何现成的惰性日志写法**（`isDebugEnabled` / `DebugFlags.isEnabled` 在 `logger.dart` 之外零引用），所以要么新增一个接受回调的日志 API，要么在调用点用 `if (LogConfig.isDebugEnabled(DebugFlags.overlayKey))` 包一层。倾向后者：改动面小，不引入新 API。`LogConfig.isDebugEnabled(module)` 已存在（`logger.dart`，返回 `isDebugMode && DebugFlags.isEnabled(module)`）。

**3. `reader_drawer.dart:929` 同分支三元**

`highlightOnlyCurrent ? const TextStyle(color: Colors.red, fontWeight: FontWeight.bold) : const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)` —— 两个分支完全相同。删三元保留一个 `TextStyle` 即可。**但先确认 `highlightOnlyCurrent` 的本意**：命名暗示"只高亮当前命中"应该有不同样式，可能是未完成的功能而非纯冗余。若属未完成功能，应问用户要不要补，而不是直接抹掉参数。

**4. `reader_drawer.dart:901 / 949` 诊断日志残留**

`[SearchTile]` 和 `[SearchTileBuild]` 两条，由 `_previewLogCount <= 3` 限制每次搜索只出前 3 条。是 `Logger.info`（info 级不受模块开关控制，会落盘）。是当初排查搜索高亮的临时诊断，问题已解决，可整段删除（含 `_previewLogCount` 计数器，若无其他用途）。

**验收要求**：改完跑 `dart analyze lib`（基线 2 条既有 info）、`flutter test`（基线 820 通过 4 跳过）、`python scripts/check_text_encoding.py`，然后按 `docs/VERSIONING.md` 升 PATCH 版本、写 CHANGELOG、回写本文件、中文提交推送。

## 技术决策

### 翻页动画的实现位置（2026-08-25）

真实翻页动画由 `lib/ui/reader/read_view.dart` 的 `_AnimationPainter` 实现，覆盖 `PageFlipStyle` 全部 5 种样式。

早期的 `lib/ui/reader/page_view/` delegate 方案（`ReadPageView` + `PageDelegate` 及 4 个子类）已删除：`ReadPageView` 从未被实例化，且各 delegate 的 `_paintWidget` 只有 `canvas.save/translate/restore`、没有任何 draw 调用，接上也只会渲染空白页。

`PageFlipStyle` 枚举保留，已迁至 `lib/ui/reader/page_entities/page_flip_style.dart`。**不要重建 delegate 方案**；翻页动画改动一律在 `read_view.dart` 内进行。

### 换源 URL 迁移存在两套实现（2026-08-25，待处理）

- **线上使用**：`lib/model/book_url_migration_service.dart` 的 `BookUrlMigrationService`（1.0.7 起）。迁移面广，覆盖章节、书签、阅读记录、分组、阅读统计、目录/正文缓存和 Web Service 绑定。但在事务内**先更新 6 张子表的 `book_url`、后更新 `books`**，且没有 `PRAGMA defer_foreign_keys`。
- **已孤立**：`lib/data/database/book_source_migration.dart` 的 `BookSourceMigration`（`tasks.md` T3.5 方案）。写入顺序用 `defer_foreign_keys ON/OFF` 包裹，另有缓存目录合并与冲突改名逻辑，有 `test/dao/book_source_migration_test.dart` 覆盖，并有一个未接入路由的 UI 页 `lib/ui/source/book_source_migration_page.dart`。

**当前不是线上缺陷**：`app_database.dart` 的 `beforeOpen` 没有 `PRAGMA foreign_keys = ON`，`chapters`/`bookmarks` 等表也没有 `references()` 声明，外键未启用，因此不会触发 SQLite 787。但写入顺序是"子表先于父表"，一旦启用外键会立即失败。

**已确定方向**（尚未实施）：保留 `BookUrlMigrationService`，把旧实现的 `defer_foreign_keys` 包裹和缓存目录合并/冲突改名补进去，然后删除 `BookSourceMigration` 与未接入的迁移页，并把 FK 断言迁到新服务的测试上。理由是新实现已在 1.0.7 跑通真实链路、覆盖面更广，旧实现只在这两点上更完善。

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
