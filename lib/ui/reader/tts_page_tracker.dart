import 'page_entities/text_page.dart';
import 'tts_page_sync.dart';

/// 朗读位置与正文页码的对应关系。
///
/// 朗读拿到的是「当前页到本章末尾」拼起来的一整段文本，引擎回报的是句子序号。
/// 这个类负责把句子序号换算回页码，并缓存换算结果——回调是逐句触发的，
/// 每句都重算一次全章映射太贵。
///
/// **它只回答「该翻到第几页」，不负责翻页。** `_currentPageIndex` 归阅读页所有
/// （见 `docs/READ_PAGE_STATE_MAP.md` 第七节），所以这里返回目标页码，
/// 由阅读页自己写。这和 [BookmarkController] 的形状一致。
class TtsPageTracker {
  /// 本轮朗读从哪个字符偏移开始。null 表示这一轮还没准备好，跟随整体停用。
  int? _startOffset;

  /// 上次算映射时用的分页和句子列表，用 `identical` 比对。
  ///
  /// 比的是**实例**不是内容：分页重排会换一个新 List，即使文字一样也必须重算，
  /// 因为页边界可能变了。内容相同但实例不同时重算是刻意的，不是漏判。
  List<TextPage>? _trackedPages;
  List<String>? _trackedSentences;

  /// 句子序号 → 页码（绝对页码，已加上起始页偏移）。
  List<int> _sentencePages = const [];

  /// 上一次已经处理过的句子序号，用来吃掉重复回调。
  int _lastSentenceIndex = -1;

  /// 换章后要不要接着朗读。自然读完一章时置位，下一章正文加载完成后取用。
  bool _autoStartAfterChapterLoad = false;

  int? get startOffset => _startOffset;

  /// 开一轮新的跟随，[offset] 是当前页的起始字符偏移。
  ///
  /// 传 null 会让这一轮的跟随整体停用（拿不到当前页偏移时的既有行为）。
  void beginFrom(int? offset) {
    _startOffset = offset;
    _trackedPages = null;
    _trackedSentences = null;
    _sentencePages = const [];
    _lastSentenceIndex = -1;
  }

  /// 当前朗读到的句子该落在第几页；返回 null 表示不需要翻页。
  ///
  /// 返回 null 有四种情况，行为一致（阅读页什么都不做）：没有分页 / 没有句子 /
  /// 这一轮没准备好、句子序号越界或与上次相同、算出来的页码就是当前页。
  ///
  /// [resolveStartPage] 把起始偏移换算成起始页码。这个换算依赖阅读页的分页状态
  /// 和当前页码，所以由阅读页传进来，而不是在这里重新实现一遍。只在需要重算
  /// 映射时才会被调用。
  int? pageForCurrentSentence({
    required List<TextPage> pages,
    required List<String> sentences,
    required int currentSentenceIndex,
    required int currentPageIndex,
    required int Function(int offset) resolveStartPage,
  }) {
    final startOffset = _startOffset;
    if (pages.isEmpty || sentences.isEmpty || startOffset == null) return null;

    if (!identical(_trackedPages, pages) ||
        !identical(_trackedSentences, sentences)) {
      final startPage = resolveStartPage(startOffset);
      final relativePages = TtsPageSync.mapSentencesToPages(
        pageTexts: pages
            .sublist(startPage)
            .map((page) => page.pageText)
            .toList(growable: false),
        sentences: sentences,
      );
      _sentencePages = relativePages
          .map((pageIndex) => startPage + pageIndex)
          .toList(growable: false);
      _trackedPages = pages;
      _trackedSentences = sentences;
      _lastSentenceIndex = -1;
    }

    if (currentSentenceIndex < 0 ||
        currentSentenceIndex >= _sentencePages.length ||
        currentSentenceIndex == _lastSentenceIndex) {
      return null;
    }
    _lastSentenceIndex = currentSentenceIndex;

    final targetPage = _sentencePages[currentSentenceIndex]
        .clamp(0, pages.length - 1)
        .toInt();
    if (targetPage == currentPageIndex) return null;
    return targetPage;
  }

  /// 记下「下一章加载完成后接着读」。
  void requestAutoStartAfterChapterLoad() {
    _autoStartAfterChapterLoad = true;
  }

  /// 取出并清掉自动续读的意图。取过一次就没了，不会连锁触发。
  bool takeAutoStartRequest() {
    if (!_autoStartAfterChapterLoad) return false;
    _autoStartAfterChapterLoad = false;
    return true;
  }
}
