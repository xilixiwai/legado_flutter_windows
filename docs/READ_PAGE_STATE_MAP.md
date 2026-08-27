# read_page.dart 状态地图

⑦ 重构的参考底稿，⑦-1（只读调查）与 ⑦-2（State Map）的产出。
**这份文档只描述现状，不是设计方案。** 拆分方案在 ⑦-4 定，落地记录在 `WORK_LOG.md`。

基线：`lib/ui/reader/read_page.dart` 6119 行，7 个类。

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

### 1. 阅读会话簇 —— 完全封闭，建议作为 ⑦-5 的第一个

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

### 2. 字数统计簇 —— 较干净，但有反向写入

字段：`_chapterWordCounts` / `_isBatchLoadingCancelled` / `_batchLoadCanceller`
方法：`_batchLoadWordCounts` / `_loadCachedWordCounts` / `_clearWordCountCache` / `_calculateWordCount`
另依赖：`_chapters` / `_cacheDao` / `_readerService`

**注意反向写入**：`_loadChapterContent` 在 1430 和 1582 两处直接写 `_chapterWordCounts[_currentChapterIndex] = wordCount`。抽 Controller 时这两处得改成调用，否则 Controller 持有的 Map 被外部直接改，等于没封装。

### 3. 书签簇 —— 中等耦合

字段：`_bookmarks` / `_isCurrentPageBookmarked` / `_hasLoadedBookmarks` / `_pendingBookmarkChapterIndex` / `_pendingBookmarkPercentage` / `_pendingBookmarkOffset`
方法：`_addBookmark` / `_jumpToBookmark` / `_updateBookmarkState` / `_bookmarkOffset` / `_bookmarkPercentage` / `_bookmarkMatchesCurrentPage`

读 `_currentChapterIndex` / `_pages` / `_currentPageIndex` / `_chapterCount`，且 `_jumpToBookmark` 回调 `_loadChapterContent`——双向。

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

## 七、调查方法备忘

用宽松 alternation 的正则在这个文件上跑批量匹配会卡死工具链——`_SettingsPanelState` 那 880 行回调密集，单行会被多个分支重复命中。**先 `grep -c` 确认量级，或直接 `| head`**，再跑完整匹配。
