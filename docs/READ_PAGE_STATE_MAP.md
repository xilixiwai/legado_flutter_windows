# read_page.dart 状态地图

⑦ 重构的参考底稿，⑦-1 到 ⑦-9 的产出。

- 一到六节：**现状量测**（⑦-1 只读调查、⑦-2 State Map）
- 七节：**设计决定**（⑦-4 核心状态归属）
- 八节：**回归确认点**（⑦-3，会话簇抽取前钉住的行为）
- 十节：**已抽出的 Controller**（⑦-5 起，每抽一个补一条）

每一步的落地记录在 `WORK_LOG.md`，这里只放后续要反复回查的参照内容。

一到六节的行号是 ⑦-1 时的量测，基线 `read_page.dart` **6119 行**；⑦-5 后 6062、⑦-7 后 5913、⑦-8 后 5893、⑦-9 后 **5863 行**。**四簇全部抽完，一到六节的行号已全线失效，只当作「当时是什么形状」的样本读，不要照抄行号。**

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

### 3. 书签簇 —— 中等耦合 ✅ 已于 ⑦-8 抽出（1.0.50+146）

以下是抽取前的量测，保留作为样本。抽出后的形状见第十节第 3 条。

字段：`_bookmarks` / `_isCurrentPageBookmarked` / `_hasLoadedBookmarks` / `_pendingBookmarkChapterIndex` / `_pendingBookmarkPercentage` / `_pendingBookmarkOffset`
方法：`_addBookmark` / `_jumpToBookmark` / `_updateBookmarkState` / `_bookmarkOffset` / `_bookmarkPercentage` / `_bookmarkMatchesCurrentPage`

读 `_currentChapterIndex` / `_pages` / `_currentPageIndex` / `_chapterCount`，且 `_jumpToBookmark` 回调 `_loadChapterContent`——双向。

**这里原先记了一条「动手前先解决」的同帧联动风险，实际读代码后它不存在。** 原话是「`_updateBookmarkState()` 在 4 处翻页里和 `_currentPageIndex` 处在同一个 `setState` 内，要确认能否改成翻页后回调」。真实情况：**`_updateBookmarkState()` 自己从不调 `setState`**，它是被包在调用方 `setState` 里的纯计算，挪进 Controller 后帧时序完全不变，不需要改成回调。

这条留着不删，因为它说明第三节的耦合排序是按**字段引用数**估出来的，估出来的难点未必是真难点：书签簇真正的难点是 3 个 `_pending*` 要写 `_currentPageIndex`（属核心所有），和同帧无关。**⑦-9 动手前同样要先读一遍代码再信这个排序。**

### 4. TTS 簇 —— 部分抽出 ✅ ⑦-9（1.0.51+147）

以下是抽取前的量测，保留作为样本。抽出后的形状见第十节第 4 条。

字段：`_startTtsAfterChapterLoad` / `_showTtsControlBar` / `_ttsStartOffset` / `_ttsTrackedPages` / `_ttsTrackedSentences` / `_ttsSentencePageIndices` / `_lastTtsSentenceIndex`
方法：`_startTts` / `_startTtsSafely` / `_stopTts` / `_onTtsStateChanged` / `_prepareTtsPageTracking` / `_syncReaderPageWithTts` / `_toggleLyricsOverlay`

3848–4042 这段里 `_pages` 出现 11 次、`_currentPageIndex` 8 次，还调 `_nextChapter` / `_loadChapterContent`。

**这里原先写了「朗读驱动翻页、翻页又要同步朗读位置，这是真双向依赖，不是调个读写方向就能解开的」，这个判断是错的。** 实际是**两条方向相反的单向**：朗读位置 → 页码（Tracker 返回目标页码，页面自己写）、页码 → 朗读起点（页面把起始偏移推给 Tracker）。前者是第十节第 3 条的手法，后者是第 1 条的手法，各用一次就解开了，没用上「拆成两个模块」的预案。

这条和簇 3 那条错判一起留着，是同一个教训的两次实例：**第三节的耦合排序是按字段引用数估的，它连续两簇都把难点估错了。** `_pages` 在某段里出现 11 次、那段又回调 `_nextChapter`，只说明存在双向的**引用**，不等于存在双向的**依赖**。排序只用来定顺序，不要用来预判难度——动手前一定重读代码。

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

**要变异的新文件先 `git add`。** ⑦-8 时 `bookmark_controller.dart` 还没进 git，「从 `git show` 取原文」这条退路不存在，只剩内存里的原文字符串 + `finally` 一层保险。先 `git add` 再跑，退路就补回来了。

**变异存活先怀疑等价变异，别急着补测试。** ⑦-8 有一枪存活，查下去发现靶点是死码（两个互斥解析器之间的优先级判定），正确处理是删掉那段代码、改钉互斥性本身。如果当时直接补一条测试去覆盖它，等于给死码上锁。

**变异「被抓」也要确认是测试红的、不是编译红的。** ⑦-9 有一枪是删掉 null 判断后类型检查先报错（`int?` 传不进 `int` 参数），脚本按非零退出码记成 CAUGHT，但它证明的是类型安全、不是测试有效。改成能编译的等效写法（`?? 0`）重跑才算数。

**够不到的防御代码不必强行变异，但要写明它够不到。** 判断标准是「死得能不能本地证明」：⑦-8 那个死分支的前提是两个静态解析器，可本地证明，删掉；⑦-9 那个 `clamp` 的前提是另一个类的返回值契约，跨模块，成本又只是一次整数比较，留着并在注释里写明。两种都要在文档里留一句，否则后人会反复给它写变异。

## 十、已抽出的 Controller

⑦ 的四簇全部抽完：会话（⑦-5）/ 字数（⑦-7）/ 书签（⑦-8）/ 朗读跟随（⑦-9）。阅读页 6119 → 5863 行，新增 70 条单元测试。

四簇用到的手法，按「状态归谁」归纳成三种，后续再抽先对照这张表：

| 情形 | 手法 | 实例 |
| --- | --- | --- |
| 簇只**读**核心状态 | 反转依赖：改成宿主把数据推进来 | 第 1 条（会话） |
| 簇的状态被**多方写** | 收权：写口收进模块，对外只给只读视图 | 第 2 条（字数） |
| 簇要**写**核心状态 | 返回意图：模块返回目标值，宿主执行写入 | 第 3、4 条（书签、朗读跟随） |

四簇都没上 `ChangeNotifier`——它们是页面内的局部状态，不需要跨 Widget 订阅。要通知重建就传一个 `onUpdated` 回调（只有字数簇需要）。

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

### 3. `BookmarkController`（⑦-8，1.0.50+146）

`lib/ui/reader/bookmark_controller.dart`，175 行；测试 `test/reader/bookmark_controller_test.dart`，23 条。

**这个是「要写别人字段的簇」的样板。** 前两簇都能把状态整体搬走，书签簇不能：3 个 `_pending*` 字段的目的就是写 `_currentPageIndex`，而那个字段按第七节归核心所有。抽法是**「Controller 只返回意图，宿主执行写入」**。

三个类：

| 类 | 作用 |
| --- | --- |
| `ReaderPagePosition` | 宿主把「当前在哪」打包传进来：章节名、页码、本页起始偏移、下页起始偏移 |
| `BookmarkJumpTarget` | Controller 交还落点：`offset` 或 `percentage`，`isEmpty` 表示两者皆空 |
| `BookmarkController` | 判定与 pending 管理 |

| 方法 | 由谁调 | 说明 |
| --- | --- | --- |
| `replaceAll(list, {currentPageBookmarked})` | 加载书签、增删完成后 | 命名参数不传就**不动**图标状态 |
| `refreshCurrentPageState(position)` | 4 处翻页（在调用方 `setState` 内） | 纯计算，自己不调 `setState` |
| `bookmarkOnCurrentPage(position)` | `_addBookmark` | 返回落在本页的那条，用于判断「加还是删」 |
| `requestJump({chapterIndex, bookmark})` | `_jumpToBookmark` | 只记意图，不切章不写页码 |
| `takeJumpTarget(loadedChapterIndex)` | 章节加载完成、分页出来后 | 取出并**无条件清掉** pending |
| `matches(bookmark, position)` (static) | 内部 + 测试 | 章节名 → 偏移区间 → 退回比页码 |
| `offsetOf` / `percentageOf` (static) | 内部 + 测试 | 解析 `pagePos`，两者**互斥** |

四个非改不得的性质：

1. **`takeJumpTarget` 返不返回落点都清 pending。** 与抽取前一致——那三个字段是在 `if (_pendingBookmarkChapterIndex != null)` 分支末尾无条件清的。若改成「只在匹配时清」，跳转失败后 pending 会残留，下一次加载任意章节都可能被劫持。
2. **宿主侧的 `hadPendingJump` 不能省。** `takeJumpTarget` 只能返回一个值，无法同时表达「有 pending 但没落点」和「没有 pending」，而这两种情况抽取前的行为不同（前者页码不动，后者恢复上次页码）。宿主必须先读 `hasPendingJump` 存进局部变量：

   ```dart
   final hadPendingJump = _bookmarkCtl.hasPendingJump;
   final jumpTarget = _bookmarkCtl.takeJumpTarget(_currentChapterIndex);
   if (jumpTarget != null) { ...写页码... }
   else if (!hadPendingJump) { ...恢复上次页码... }
   ```

3. **`matches` 的三级判定顺序：章节名 → 偏移区间（左闭右开，末页上界开放）→ 退回比页码。** 优先用偏移是因为分页会随字号和窗口宽度变，页码不稳；退回比页码是老书签（`pagePos` 存百分比或为空）的兼容路径。
4. **`replaceAll` 不传 `currentPageBookmarked` 就不动图标状态。** 增删自己知道结果所以显式传；「删了别的页的书签」这种场景不该顺手把当前页图标灭掉。

**与抽取前的一处刻意差异（加固，不是等价改写）**：`_bookmarkMatchesCurrentPage` 原来判偏移区间时只守 `_pages.isEmpty`，没守 `_currentPageIndex < _pages.length`，越界抛 `RangeError`。现在宿主的 `_currentPagePosition()` 在页码越界时把 `pageStartOffset` 传 null，退回按页码比较。差异只出现在原来会崩的状态上。

**删掉的死分支**：`requestJump` 原来判「有 `offset` 就不取 `percentage`」，但 `offsetOf` 只在 `offset:` 前缀下非空、`percentageOf` 恰好在该前缀下返回 null，三目第二种结果走不到。互斥性现在由测试直接钉（10 种 `pagePos` 断言「至多一个非空」）。**这个死分支是变异验证发现的**：那一枪存活后查下去才发现不是测试漏了、是靶点是死码。变异存活先怀疑等价变异，别急着加测试。

### 4. `TtsPageTracker`（⑦-9，1.0.51+147）

`lib/ui/reader/tts_page_tracker.dart`，107 行；测试 `test/reader/tts_page_tracker_test.dart`，18 条。

**这个是「双向引用其实是两条单向依赖」的样板**，前两种手法各用一次：

| 方向 | 手法 | 同形于 |
| --- | --- | --- |
| 朗读位置 → 页码 | Tracker 返回目标页码，`_currentPageIndex` 由阅读页写 | 第 3 条（书签） |
| 页码 → 朗读起点 | 阅读页把当前页起始偏移推给 Tracker | 第 1 条（会话） |

| 方法 | 由谁调 | 说明 |
| --- | --- | --- |
| `beginFrom(offset)` | `_startTtsSafely` 拼文本前 | 传 null 让这一轮跟随整体停用 |
| `pageForCurrentSentence(...)` | `_syncReaderPageWithTts` | 返回 null 表示不翻页 |
| `requestAutoStartAfterChapterLoad()` | 自然读完一章时 | 只记意图 |
| `takeAutoStartRequest()` | 正文加载完成后 | 取用即清 |

**抽出范围刻意收窄**，只搬「朗读位置 ↔ 页码」。留在阅读页的：`_showTtsControlBar`（纯界面状态）、`_startTts` / `_startTtsSafely` / `_stopTts`（编排：拼文本要读 `_pages`、还要 `_hideMenu()` 和保存进度）、`_onTtsStateChanged`（一个回调管跟随翻页 / 悬浮窗歌词 / 自动切章三件事）、`_toggleLyricsOverlay`（只跟服务打交道）。这些连着 `TtsProvider`、`LyricsOverlayService`、菜单、进度保存四头，搬出去只是把耦合换个地方摆。**若后续还要动 TTS，正确的下一刀是拆 `_onTtsStateChanged` 这个三合一回调，不是把整个 TTS 塞进一个类。**

四个非改不得的性质：

1. **`identical` 比对的是实例不是内容。** 分页重排换新 List，即使文字一样也必须重算——页边界可能变了。有测试钉「内容相同、实例不同 → 重算两次」。换成长度比对或 `==` 都是错的。
2. **`resolveStartPage` 必须由阅读页传进来。** 偏移换页码用的是 `_pageIndexForOffset`（7 处调用，`offset == null` 时还要读 `_currentPageIndex`，归核心所有）。传回调让 Tracker 不认识分页锚定，且只在重算映射时调一次（有测试钉「6 次查询只算 1 次映射」）。
3. **重算映射后必须把去重序号重置成 -1。** 否则分页重排后同一句不会再触发，正文停在旧页不动。
4. **自动续读的条件顺序不能换。** 宿主侧必须是 `if (_currentContent.isNotEmpty && takeAutoStartRequest())`。抽取前的 `if (_startTtsAfterChapterLoad && _currentContent.isNotEmpty)` 在正文为空时**不清标志**、留着等下次加载；而 `takeAutoStartRequest()` 取用即清，只能靠短路求值保住这个行为。写反会在「切到一个空章」时静默丢掉续读。

**一处够不到的防御代码，刻意留着**：目标页码上的 `clamp(0, pages.length - 1)`。按 `TtsPageSync.mapSentencesToPages` 的契约它数学上够不到。**和第 3 条那个死分支的处理不同**——死分支的前提是两个静态解析器，可本地证明；clamp 的前提是**另一个类**的返回值契约，跨模块，而成本只是一次整数比较。所以留着，并在注释和测试 reason 里写明「它够不到」，免得后人再给它写变异。
