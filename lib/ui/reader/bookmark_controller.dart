import '../../data/entities/bookmark.dart';

/// 判断书签落在哪一页时需要的当前位置快照。
///
/// 只带章节索引等只读值：Controller 不认识 `TextPage`、不认识分页器，
/// 由阅读页在同一帧里现算一份传进来。
class ReaderPagePosition {
  /// 当前章节的显示标题；只有旧标题型记录才允许唯一标题回退。
  final String chapterName;

  /// 只读章节值索引；不持有Widget、TextPage或分页器。
  final BookmarkChapterLookup? chapters;
  final int? chapterIndex;

  /// 当前页码。没有 offset 信息的老书签靠它匹配。
  final int pageIndex;

  /// 当前页的起始字符偏移；`_pages` 为空或页码越界时为 null。
  final int? pageStartOffset;

  /// 下一页的起始偏移，即当前页的结束边界（末页为 null，视为无穷远）。
  final int? nextPageStartOffset;

  const ReaderPagePosition({
    required this.chapterName,
    this.chapters,
    this.chapterIndex,
    required this.pageIndex,
    this.pageStartOffset,
    this.nextPageStartOffset,
  });
}

/// 章节身份与展示名分离；目录和标题规则变化后由阅读页重建。
class BookmarkChapterIdentity {
  final String url;
  final String rawName;
  final String displayName;
  final bool isVolume;

  const BookmarkChapterIdentity({
    required this.url,
    required this.rawName,
    required this.displayName,
    this.isVolume = false,
  });
}

/// 共用唯一解析规则，禁止同名旧书签或失效地址猜中另一章。
class BookmarkChapterLookup {
  final String bookUrl;
  final Map<String, int?> _urls = {};
  final Map<String, int?> _names = {};
  final Set<int> _volumes = {};

  BookmarkChapterLookup(this.bookUrl, List<BookmarkChapterIdentity> chapters) {
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      if (chapter.url.isNotEmpty) _add(_urls, chapter.url, i);
      if (chapter.isVolume) {
        _volumes.add(i);
        continue;
      }
      for (final name in {chapter.rawName, chapter.displayName}) {
        if (name.isNotEmpty) _add(_names, name, i);
      }
    }
  }

  static void _add(Map<String, int?> map, String value, int index) {
    map[value] = map.containsKey(value) ? null : index;
  }

  static bool isLegacy(Bookmark bookmark) =>
      bookmark.chapterUrl.isEmpty ||
      bookmark.chapterUrl == bookmark.chapterName;

  int? indexForUrl(String url) {
    final index = _urls[url];
    return index != null && !_volumes.contains(index) ? index : null;
  }

  int? resolve(Bookmark bookmark) {
    if (bookmark.bookUrl != bookUrl) return null;
    // 即使旧标题型URL恰与真实URL相同，也优先尊重精确身份。
    if (_urls.containsKey(bookmark.chapterUrl)) {
      return indexForUrl(bookmark.chapterUrl);
    }
    return isLegacy(bookmark) ? _names[bookmark.chapterName] : null;
  }
}

/// 书签跳转要落到的位置。二者只会有一个非空。
///
/// Controller 只说「要落到哪」，不直接写页码——`_currentPageIndex` 按 ⑦-4 的
/// 结论归核心状态所有，偏移换页码还要用到 `_pages`，都在阅读页那边。
class BookmarkJumpTarget {
  /// 章节内字符偏移，新书签用这个。
  final int? offset;

  /// 章节内百分比，老书签用这个。
  final double? percentage;

  const BookmarkJumpTarget({this.offset, this.percentage});

  bool get isEmpty => offset == null && percentage == null;
}

/// 阅读页的书签状态：列表、当前页是否有书签、待跳转的位置。
///
/// 从 read_page.dart 抽出的第三簇（⑦-8）。这一簇的特别之处是它**一半是纯计算、
/// 一半会影响核心状态**：
/// - 纯计算那半（`pagePos` 解析、当前页匹配）整体搬进来，不依赖任何页面状态，
///   由调用方传 [ReaderPagePosition] 快照；
/// - 跳转那半原来是三个 `_pendingBookmark*` 字段直接写 `_currentPageIndex`。
///   现在改成 [requestJump] 记下意图、[takeJumpTarget] 交还目标，页码仍由
///   阅读页在自己的 `setState` 里写。
///
/// 不持有 `BookmarkProvider`，也不碰数据库：增删仍走阅读页里的 Provider，
/// 完事把新列表交给 [replaceAll]。所以本类可以完全脱离 Widget 测试。
class BookmarkController {
  List<Bookmark> _bookmarks = const [];
  bool _isCurrentPageBookmarked = false;
  bool _hasLoaded = false;

  int? _pendingChapterIndex;
  int? _pendingOffset;
  double? _pendingPercentage;

  List<Bookmark> get bookmarks => _bookmarks;

  /// 工具栏书签图标是实心还是空心。
  bool get isCurrentPageBookmarked => _isCurrentPageBookmarked;

  /// 书签列表这本书只在首次加载章节时读一次。
  bool get hasLoaded => _hasLoaded;

  void markLoaded() => _hasLoaded = true;

  /// 换上新的书签列表；顺带按需刷新「当前页是否有书签」。
  ///
  /// [currentPageBookmarked] 给增删完成后直接指定结果用——增删自己就知道答案，
  /// 不必再匹配一遍。传 null 表示不动这个标志。
  void replaceAll(List<Bookmark> bookmarks, {bool? currentPageBookmarked}) {
    _bookmarks = bookmarks;
    if (currentPageBookmarked != null) {
      _isCurrentPageBookmarked = currentPageBookmarked;
    }
  }

  /// 重算「当前页是否有书签」。翻页、换章、删书签后调用。
  ///
  /// [position] 传 null 表示当前没有有效章节（章节数为 0 或索引越界），
  /// 此时一律视为无书签——与抽取前 `_updateBookmarkState` 的首个分支一致。
  void refreshCurrentPageState(ReaderPagePosition? position) {
    if (position == null) {
      _isCurrentPageBookmarked = false;
      return;
    }
    _isCurrentPageBookmarked = _bookmarks.any((b) => matches(b, position));
  }

  /// 当前页上的书签，没有则返回 null。加书签时用来判断是「加」还是「取消」。
  Bookmark? bookmarkOnCurrentPage(ReaderPagePosition position) {
    for (final bookmark in _bookmarks) {
      if (matches(bookmark, position)) return bookmark;
    }
    return null;
  }

  /// 记下一次书签跳转的意图。章节切换由阅读页负责，这里只记落点。
  void requestJump({required int chapterIndex, required Bookmark bookmark}) {
    _pendingChapterIndex = chapterIndex;
    // 两个解析器互斥：offsetOf 只认 `offset:` 前缀，percentageOf 只认裸数字。
    // 所以最多有一个非空，不需要再判优先级。阅读页仍优先用 offset。
    _pendingOffset = offsetOf(bookmark);
    _pendingPercentage = percentageOf(bookmark);
  }

  bool get hasPendingJump => _pendingChapterIndex != null;

  /// 取出并清掉待跳转位置。
  ///
  /// 返回 null 有两种情况，行为一致（都让阅读页走「恢复上次页码」的常规路径）：
  /// 没有待跳转，或待跳转的章节和当前加载完的章节不是同一个。
  /// **无论哪种情况都会清掉 pending**，与抽取前一致——那三个字段是在
  /// `if (_pendingBookmarkChapterIndex != null)` 分支末尾无条件清的。
  BookmarkJumpTarget? takeJumpTarget(int loadedChapterIndex) {
    final pendingChapter = _pendingChapterIndex;
    if (pendingChapter == null) return null;

    final target = pendingChapter == loadedChapterIndex
        ? BookmarkJumpTarget(
            offset: _pendingOffset,
            percentage: _pendingPercentage,
          )
        : null;

    _pendingChapterIndex = null;
    _pendingOffset = null;
    _pendingPercentage = null;

    if (target == null || target.isEmpty) return null;
    return target;
  }

  /// 书签是否落在 [position] 这一页上。
  ///
  /// 先按章节身份过滤；旧记录仅允许唯一标题回退。有offset时用区间判断
  /// （分页会随字号窗口变化，页码不可靠，偏移可靠）；否则退回比页码。
  static bool matches(Bookmark bookmark, ReaderPagePosition position) {
    final chapters = position.chapters;
    if (chapters != null) {
      if (position.chapterIndex == null ||
          chapters.resolve(bookmark) != position.chapterIndex) {
        return false;
      }
    } else if (!BookmarkChapterLookup.isLegacy(bookmark) ||
        bookmark.chapterName != position.chapterName) {
      // 兼容尚未提供目录索引的纯值调用方；显式URL不能退成标题匹配。
      return false;
    }

    final offset = offsetOf(bookmark);
    final currentStart = position.pageStartOffset;
    if (offset == null || currentStart == null) {
      return bookmark.pageIndex == position.pageIndex;
    }
    // 末页没有下一页边界，取一个够大的上界，与抽取前的 1 << 30 一致。
    final currentEnd = position.nextPageStartOffset ?? (1 << 30);
    return offset >= currentStart && offset < currentEnd;
  }

  /// 解析 `pagePos` 里的字符偏移，格式 `offset:1234`。
  static int? offsetOf(Bookmark bookmark) {
    final pagePos = bookmark.pagePos;
    if (pagePos == null || pagePos.isEmpty) return null;
    if (!pagePos.startsWith('offset:')) return null;
    return int.tryParse(pagePos.substring('offset:'.length));
  }

  /// 解析老格式 `pagePos` 里的章节内百分比。
  static double? percentageOf(Bookmark bookmark) {
    final pagePos = bookmark.pagePos;
    if (pagePos == null || pagePos.isEmpty || pagePos.startsWith('offset:')) {
      return null;
    }
    return double.tryParse(pagePos);
  }
}
