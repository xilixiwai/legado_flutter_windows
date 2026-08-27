# read_page.dart 状态地图

⑦ 重构的参考底稿，⑦-1 到 ⑦-7 的产出。

- 一到六节：**现状量测**（⑦-1 只读调查、⑦-2 State Map）
- 七节：**设计决定**（⑦-4 核心状态归属）
- 八节：**回归确认点**（⑦-3，会话簇抽取前钉住的行为）
- 十节：**已抽出的 Controller**（⑦-5 起，每抽一个补一条）

每一步的落地记录在 `WORK_LOG.md`，这里只放后续要反复回查的参照内容。

一到六节的行号是 ⑦-1 时的量测，基线 `read_page.dart` **6119 行**；⑦-5 后 6062 行，⑦-7 后 **5913 行**。会话簇与字数簇的行号已全部失效（见第十节）。**其余簇的行号在动手抽之前都要重新核一遍，不要直接照抄。**

## 一、文件结构

| 行段 | 类 | 规模 | 备注 |
| --- | --- | --- | --- |
| 122–128 | `_QuickInitResult` | 7 行 | 私有数据载体 |
| 129–227 | `_BoundaryPreview` | 99 行 | 私有数据载体 |
| 228–245 | `ReadPage` | 18 行 | StatefulWidget 壳 |
| **246–5209** | **`_ReadPageState`** | **~4960 行** | **重构主体** |
| 5210–5224 | `_SettingsPanel` | 15 行 | 壳 |
| 5225–5236 | `_ReaderSettingsScrollBehavior` | 12 行 | |
| 5237–6119 | `_SettingsPanelState` | ~880 行 | 设置面板，独立第二块 |

`_ReadPageState`：**121 个方法、约 70 个字段、97 处 `setState`、27 处 `context.read/watch`、57 个 import**。

## 二、核心状态：谁是真正的公共状态

按全文件引用次数排（`grep -c`）：

| 字段 | 次数 | 含义 |
| --- | --- | --- |
| `_currentChapterIndex` | 136 | 当前章节索引 |
| `_pages` | 90 | 当前章节分页结果 |
| `_currentPageIndex` | 75 | 当前页码 |
| `_onlineChapters` | 66 | 在线章节列表（null = 非在线源）|
| `_chapters` | 60 | 本地章节列表 |
| `_config` | 46 | `ReadConfig` |
| `_isLoading` | 28 | |
| `_searchSession` | 18 | **已抽出**，见下 |
| `_currentContent` | 16 | 当前章节纯文本 |
| `_showMenu` | 11 | |
| `_bookmarks` | 11 | |
| `_showTtsControlBar` | 9 | |
| `_chapterPagePositions` | 6 | 章节页码记忆 |

**⑦-4 的前提在这里得到实测支持**：前 5 个字段（`_currentChapterIndex` / `_pages` / `_currentPageIndex` / `_onlineChapters` / `_chapters`）是真正的公共状态，合计被引用 427 次。不先定清楚它们归谁持有，抽出来的每个 Controller 都会各自持一份，结果只是把「一个 4960 行 State」换成「五个互相耦合的 Controller」。

`_chapterCount` 是只读 getter：`_onlineChapters?.length ?? _chapters.length`，在线源优先。

## 三、候选簇与耦合度

按耦合从低到高排，这也是建议的抽取顺序（一版一个）。

### 1. 阅读会话簇 —— 完全封闭 ✅ 已于 ⑦-5 抽出（1.0.48+144）

> 以下是抽取前的量测，保留作为「一个簇长什么样才算可抽」的样本。落地结果见第十节。

字段（6）：`_sessionStart` / `_sessionWords` / `_sessionTimer` / `_sessionActive` / `_sessionDb` / （`_db` 只读）
方法（5）：`_startReadingSession` / `_saveSession` / `_endReadingSession` / `_countChineseChars` / `_countPageWords`

`_sessionDb` 单独持有 `AppDatabase` 引用，注释写明「持有 DB 引用，避免 dispose 后 context 失效」——这是有意的，抽出去要保留这个性质。

**对外接触点只有 3 个**：

| 位置 | 调用 |
| --- | --- |
| 1645（章节加载完成）| `_startReadingSession()` |
| 587（`dispose`）| `_endReadingSession()` |
| 2542 / 2563 / 2584 / 3148（翻页）| `_countPageWords()` |

**唯一接触页面状态的是 `_countPageWords`**，而它只干一件事：把当前页文本数中文字符、累加进 `_sessionWords`。

```dart
void _countPageWords() {
  if (!_sessionActive || _currentPageIndex >= _pages.length) return;
  final p = _pages[_currentPageIndex];
  _sessionWords += _countChineseChars(p.lines.map((l) => l.lineText).join(''));
}
```

把依赖方向反过来——**页面把文本推给会话，而不是会话去读页面**——这个簇就彻底解耦。`_countChineseChars` 只被 `_countPageWords` 调用，一起搬走。State 里 `_countPageWords` 退化成一行。

抽出来后它不依赖 `BuildContext`、不依赖 13 个 Provider，只依赖 `AppDatabase`，**可以写真正的单元测试**——这正是「测试跟着 Controller 走」的第一个兑现点。

### 2. 字数统计簇 —— 被多方写入 ✅ 已于 ⑦-7 抽出（1.0.49+145）

> 以下是抽取前的量测，保留作为「被共享写入的簇长什么样」的样本。落地结果见第十节。

字段：`_chapterWordCounts` / `_isBatchLoadingCancelled` / `_batchLoadCanceller`
方法：`_batchLoadWordCounts` / `_loadCachedWordCounts` / `_clearWordCountCache` / `_calculateWordCount`
另依赖：`_chapters` / `_cacheDao` / `_readerService`

**注意反向写入。** `_chapterWordCounts` 全文件 13 处引用（行号按 1.0.48+144 重核），其中 **5 处写**：

| 行 | 写法 | 场合 |
| --- | --- | --- |
| 1428 / 1580 | `[_currentChapterIndex] = wordCount` | 加载章节时按当前索引写 |
| 1807 / 1860 | `[i] = wordCount` / `[index] = wordCount` | 字数预加载批量写 |
| 1150 / 4220 | `.clear()` | 切规则、换源时整体失效 |

其余为读：`1190` / `1741` / `1756` / `1765`（日志与「哪些没缓存」判断）、`3452`（`chapterWordCounts:` 传给下层 Widget）。

抽 Controller 时这 5 处都得改成方法调用，否则 Controller 持有的 Map 被外部直接改，等于没封装。**比会话簇难的地方在这里**：会话簇是纯消费者（只读页面状态），这个簇是被多方写入的共享缓存，抽之前先定清楚「谁有权写、什么时候整体失效」。

### 3. 书签簇 —— 中等耦合 ← ⑦-8 的目标

字段：`_bookmarks` / `_isCurrentPageBookmarked` / `_hasLoadedBookmarks` / `_pendingBookmarkChapterIndex` / `_pendingBookmarkPercentage` / `_pendingBookmarkOffset`
方法：`_addBookmark` / `_jumpToBookmark` / `_updateBookmarkState` / `_bookmarkOffset` / `_bookmarkPercentage` / `_bookmarkMatchesCurrentPage`

读 `_currentChapterIndex` / `_pages` / `_currentPageIndex` / `_chapterCount`，且 `_jumpToBookmark` 回调 `_loadChapterContent`——双向。

**动手前先解决这个**：`_updateBookmarkState()` 在 4 处翻页里和 `_currentPageIndex` 处在**同一个 `setState` 内**（见第四节的翻页序列），即书签状态和核心状态在同一帧联动。要确认这个联动能否改成「翻页后回调」而不改变可感知行为——若拆成两帧，理论上会出现一帧「页码已变、书签图标还是旧的」。这是 ⑦-8 的第一个待答问题，不是实现细节。

### 4. TTS 簇 —— 耦合最重，放最后

字段：`_startTtsAfterChapterLoad` / `_showTtsControlBar` / `_ttsStartOffset` / `_ttsTrackedPages` / `_ttsTrackedSentences` / `_ttsSentencePageIndices` / `_lastTtsSentenceIndex`
方法：`_startTts` / `_startTtsSafely` / `_stopTts` / `_onTtsStateChanged` / `_prepareTtsPageTracking` / `_syncReaderPageWithTts` / `_toggleLyricsOverlay`

3848–4042 这段里 `_pages` 出现 11 次、`_currentPageIndex` 8 次，还调 `_nextChapter` / `_loadChapterContent`。**朗读驱动翻页、翻页又要同步朗读位置，这是真双向依赖**，不是调个读写方向就能解开的。必须等前三个簇抽完、核心状态归属定了再动。

## 四、翻页序列：拆分边界的现成提示

四处翻页点（2542 / 2563 / 2584 / 3148）的代码形状完全一致：

```dart
setState(() {
  _currentPageIndex = ...;   // 或 ++ / --
  _updateBookmarkState();
});
_countPageWords();
_saveCurrentPosition();
```

三步分属三个关注点：UI、会话、持久化。**这个重复出现四次的序列本身就是边界提示**——抽完 Controller 后它应该收敛成一次「页码变更」通知，各 Controller 自己订阅，而不是在四个地方手写三行。

## 五、已有先例：不要另起一套架构

`lib/ui/reader/` 已经分了四层，抽 Controller 是延续它，不是新范式：

| 目录 | 内容 |
| --- | --- |
| `page_entities/` | `TextPage` / `TextLine` / `TextChar` / `TextParagraph` / `ReadConfig` / `PageFlipStyle` |
| `painter/` | `text_page_painter.dart`（751 行）|
| `provider/` | `chapter_provider.dart`（805 行，分页引擎）|
| `widgets/` | `percentage_slider_row.dart` |

**更直接的先例是 `SearchSession`**（`lib/model/text_search_service.dart:28`）：搜索状态已经抽成独立类，`_ReadPageState` 只持有一个 `SearchSession?` 字段、18 处引用。**这就是目标形态**，会话簇按这个样子抽。

## 六、明确不动的地方

- **`_SettingsPanel` / `_SettingsPanelState`（5210–6119，约 910 行）不在 ⑦ 范围内。** 它只通过 `showModalBottomSheet` 打开、已经是独立块，搬进 `widgets/` 只是位移、没有实际收益，还会给 diff 混进 900 行噪音。真要搬，单独一版。
- **不对 `_ReadPageState` 的私有字段写测试。** 理由见 `WORK_LOG.md`「阅读器测试为什么不在 ⑦ 之前做」。测试跟着抽出来的 Controller 走。
- **`read_view.dart` 的回调面先不动。** `_buildReadView` 给 `ReadView` 传 24 个参数，看着该收拢，但那是渲染层接口，改它牵动 1715 行的 `read_view.dart`。两件事分开做。

## 七、⑦-4 的结论：核心状态归谁

先回答那个卡住整个 ⑦ 的问题——`_pages` 能不能交给已有的 `PageProvider`？**不能。**

`PageProvider`（`provider/chapter_provider.dart:198`）的 `config` / `pageWidth` / `pageHeight` 都是 **final**，另带一个 `_cache`。它是「给定配置和窗口尺寸下的纯分页器」，不是状态持有者。配置变或窗口变就必须 new 一个——全文件 5 处构造（495 / 933 / 1509 / 2332 / 2423），其中 2332 的注释写明「创建新的 PageProvider（**空缓存**），确保使用最新 config」，**丢缓存是有意的**，不是疏漏。

495 那处用 `pageWidth: 0, pageHeight: 0` 构造，是 `MediaQuery` 还拿不到时的占位——初始化顺序的权宜之计，抽的时候别当成正常状态。

所以归属结论：

| 东西 | 性质 | 归属 |
| --- | --- | --- |
| `PageProvider` | 纯分页器，按（config, 几何）不可变 | 保持现状，不动 |
| `_pages` | **派生状态** = `paginate(_currentContent, _currentChapterIndex)` | 跟着 `_currentContent` 走 |
| `_currentContent` / `_currentChapterIndex` / `_currentPageIndex` / `_chapters` / `_onlineChapters` | 真源状态 | **同一个所有者** |

**这 5 个字段必须同属一个 Controller**，因为 `_pages` 是它们的函数：换章 → 换 content → 重分页 → 页码要重新落位（`_pageIndexForOffset`）。把它们拆到不同 Controller，等于把一条计算链切断再用回调缝回来。

叫它「正文内容与位置」Controller。剩下四簇（会话、字数、书签、TTS）都是**它的消费者**，只读它、不改它——这就是抽取顺序能从外向内的原因：先把消费者一个个拿走，最后剩下的自然就是这个核心。

**⑦-4 到此完成，不需要单独写代码。** 定归属就是定这张表。

## 八、⑦-3：阅读会话簇的回归确认点

抽会话簇之前，先把它**现在**的行为钉下来。以下每条都是从代码读出来的，不是设想。

### 必须保持的行为

| # | 行为 | 依据 |
| --- | --- | --- |
| 1 | 进阅读器、章节加载完成后开始计时 | `_startReadingSession()` 在 1645，位于 `_loadChapterContent` 内 |
| 2 | **换章不重开计时**——`_sessionStart` / `_sessionWords` 不被重置 | `_startReadingSession` 首行 `if (_sessionActive) return;`。1645 位于 `_loadChapterContent`（1457–1671）内，每次加载章节都会执行，靠这个 guard 变成空操作 |
| 3 | 翻页累加当前页中文字符数 | `_countPageWords()` 在 2542 / 2563 / 2584 / 3148 |
| 4 | 每 30 秒落一次库 | `Timer.periodic(Duration(seconds: 30), (_) => _saveSession())` |
| 5 | 落库后计时和字数从零重开（不是累计快照）| `_saveSession` 里 `_sessionStart = DateTime.now(); _sessionWords = 0;` |
| 6 | **不足 1 秒的片段丢弃** | `_saveSession` 里 `if (elapsed < 1000) return;` |
| 7 | 退出阅读器时补落最后一段 | `dispose` 587 调 `_endReadingSession()`，它先 `_saveSession()` 再清状态 |
| 8 | 退出后统计页能看到这次时长与字数 | 抽屉 → 阅读统计（`main.dart:1017`）|

**第 2 条最容易在重构中弄坏，而且是静默丢数据。** 如果抽出来的 Controller 去掉那个 guard、改成「每次加载章节都 start」，那么 `_sessionStart = DateTime.now(); _sessionWords = 0;` 会把**上次 30 秒落库以来累积的那一段直接抹掉**——换章越勤，丢得越多。不会报错，统计只是偏小。

注意库里的行数**不等于**会话数：`insertSession` 是普通 `INSERT`，每次 `_saveSession` 落一行。读 90 秒会产生 3 行（定时器 3 次）加退出补一行。所以验证要看总时长，不能数行数。

**第 6 条也容易丢。** 那个 1 秒门槛是防抖——快速翻章会连续触发加载，没有它会写入一堆毫秒级垃圾记录。

**第 5 条决定了数据语义**：库里存的是「一段段增量」，不是「当前累计值」。统计口径是 `COALESCE(SUM(duration_ms), 0)`（`reading_session_dao.dart:24`、`:145`、`:159`，另带 `is_visible = 1` 过滤）。抽的时候如果改成存累计值，SUM 会把同一段时间重复累加。

DAO 层还有第二道门槛：`_insertSessionInternal` 里 `if (durationMs <= 0 && wordsRead <= 0) return;`（`:132`）。它和 `_saveSession` 的 1 秒门槛是**两道独立的过滤**，抽 Controller 只影响后者。

### 手动回归怎么点（⑦-6 用）

1. 进一本书读 2 分钟以上、翻若干页、跨至少一次章 → 退出 → 抽屉「阅读统计」看今日时长和字数是否合理（时长 ≈ 真实停留，字数 ≈ 翻过的页数 × 每页中文字数）。
2. 进书后**立刻退出**（不到 1 秒）→ 统计不应新增记录。
3. 进书读 > 30 秒**不退出**，直接看统计页 → 应已有记录（验证定时保存，不依赖退出）。
4. 连续跨 3 章、期间不停留（每章几秒就翻走）→ 总时长应约等于真实停留时间。若明显偏小，就是第 2 条被弄坏了（换章重置了计时）。

**`_sessionDb` 必须保留独立持有 DB 引用的性质**——注释写明「持有 DB 引用，避免 dispose 后 context 失效」。抽出去后如果改成用 `BuildContext` 取，第 7 条会在退出时静默失败。

### 已知的既有性质（不在这次改动范围）

`dispose` 是同步的，而 `_saveSession` 的写库是 `fire-and-forget` 加 `.catchError((_) {})`。退出瞬间进程若立刻结束，最后一段有丢失可能。这是**现状**，抽 Controller 时保持一致即可，不在 ⑦-5 里顺手改——改它要动 dispose 的同步语义，属于另一件事。

## 九、调查方法备忘

用宽松 alternation 的正则在这个文件上跑批量匹配会卡死工具链——`_SettingsPanelState` 那 880 行回调密集，单行会被多个分支重复命中。**先 `grep -c` 确认量级，或直接 `| head`**，再跑完整匹配。

**抽完一簇顺手做一次变异验证。** ⑦ 后面每一簇都会带一批「现状测试」，而现状测试最容易写成永远为真的废话。做法：把刚抽出的 Controller 里最关键的几个 guard 临时删掉，确认对应测试真的红，再恢复。比多写三条断言有用。

**变异脚本必须自带恢复，并且改完要 `diff` 确认。** ⑦-7 踩过：脚本在 Windows 上用 `subprocess.run([...])` 调 `flutter` 起不来（bat 脚本要 `shell=True`），`FileNotFoundError` 恰好打在「第一个 mutant 已写入」和「恢复」之间，留下一个被改坏的源文件；第二次运行又把坏文件备份成了 baseline。做法：恢复放 `try/finally`，或每轮从 `git show` 取原文而不是从上一轮备份取；跑完 `diff` + `dart analyze` 确认干净再删备份。

## 十、已抽出的 Controller

### 1. `ReadingSessionController`（⑦-5，1.0.48+144）

`lib/ui/reader/reading_session_controller.dart`，117 行；测试 `test/reader/reading_session_controller_test.dart`，11 条。

对外 4 个方法：

| 方法 | 由谁调 | 说明 |
| --- | --- | --- |
| `start({db, bookUrl, bookName})` | `_loadChapterContent` 内（现 1642） | 重入被 `if (_active) return;` 拦住 |
| `addPageText(String)` | `_countPageWords`，翻页 4 处间接调 | **依赖反转点** |
| `save()` | 30 秒定时器 + `end()` | 落一条增量记录 |
| `end()` | `dispose`（现 584） | 补最后一段并停止 |

`read_page.dart` 侧只剩一个 `_session` 字段和退化后的 `_countPageWords`：

```dart
void _countPageWords() {
  if (!_session.isActive || _currentPageIndex >= _pages.length) return;
  final p = _pages[_currentPageIndex];
  _session.addPageText(p.lines.map((l) => l.lineText).join(''));
}
```

**这个形状是后面每一簇的模板**：核心状态（`_pages` / `_currentPageIndex`）留在 State，Controller 只收成品数据。判空仍留在 State 一侧，因为 `_pages` 的所有权在那边。

三个不能动的性质（改任一个都是静默失效，不报错）：

1. Controller 自持 `AppDatabase`，`start()` 传入。不能在 `end()` 里现查 context——`end()` 在 `dispose` 中跑，context 已失效。
2. `start()` 首行的重入拦截。调用点每次加载章节都执行，重入会清零上次落库以来的累计。
3. 落库仍是 fire-and-forget（第八节已记为既有性质）。

一处等价改写：书名由「每次落库现取 `widget.book.name`」改为 `start()` 时存一份。`widget.book` 在阅读页生命周期内不变，已实测 `book_name` 仍正确写入。

### 2. `ChapterWordCountController`（⑦-7，1.0.49+145）

`lib/ui/reader/chapter_word_count_controller.dart`，225 行；测试 `test/reader/chapter_word_count_controller_test.dart`，18 条。

**这个是「被共享写入的簇」的样板**，和会话簇那种纯消费者不同：抽法不是反转依赖方向，而是收权。

| 方法 | 由谁调 | 说明 |
| --- | --- | --- |
| `record(index, count)` | 加载章节正文后 2 处 | **刻意不写库**，见下 |
| `preload({bookUrl, chapters, cacheDao, readContent})` | 初始化、切规则、切编码后 | 内部自己重置取消状态 |
| `cancelPreload()` | `dispose`、切规则、切编码前 | 内部判 `isCompleted` |
| `clear({bookUrl, cacheDao})` | 切规则、切编码 | 清内存 + 清库里这本书的键 |
| `counts` getter | `ReaderDrawer` | `UnmodifiableMapView`，只读活视图 |

三个设计要点：

1. **`counts` 用视图不用拷贝。** 抽屉每帧读它，长目录拷贝一次白付成本；用 `UnmodifiableMapView` 既保住只读又不复制。
2. **`onUpdated` 回调替代散落的 `setState(() {})`。** 抽取前 `_batchLoadWordCounts` 里有 3 处，现在宿主在 `initState` 传一次 `() { if (mounted) setState(() {}); }`。没上 `ChangeNotifier`——这是页面内的局部状态，不需要跨 Widget 订阅。
3. **`record` 不写 `caches` 表。** 它算的是替换净化后的正文，`preload` 算的是原始正文，两者口径不同；写进同一张表会让「读过的章」和「预加载的章」数字不一致。保持抽取前的行为，差异只留在内存里。

**`countWords` 与 `ReadingSessionController.countChineseChars` 不是一个口径，别合并**：前者数「去 HTML 去空白后的全部字符」（拉丁字母、数字都算，用于目录显示章节长度），后者只数中文字符（用于阅读统计）。两者各有边界测试。

**抽取过程中修掉的既有缺陷**：抽取前 3 处 `_batchLoadCanceller?.complete()`，后两处靠调用点紧跟着重新赋值新 Completer 兜住，但切规则那处的 `complete()` 和重新赋值之间夹着 3 个 `await`。在这个窗口退出阅读页，`dispose` 会对已完成的 Completer 再 complete 一次抛 `StateError`。现在判 `isCompleted` 收进 `cancelPreload()`，调用点不再需要补赋值。
