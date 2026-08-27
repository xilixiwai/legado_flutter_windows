import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/replace_rule.dart';
import '../../data/database/app_database.dart'
    hide Book, BookSource, Bookmark, ReplaceRule;
import '../../data/dao/book_source_dao.dart';
import '../../data/dao/book_toc_rule_dao.dart';
import '../../data/dao/book_dao.dart';
import '../../data/dao/book_chapter_dao.dart';
import '../../model/book_chapter_list.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../model/local_book/txt_parser.dart';
import '../../model/local_book/epub_parser.dart';
import '../../model/local_book/epub_content_marker.dart';
import '../../utils/path_utils.dart';
import '../../config/app_constants.dart';
import '../../utils/logger.dart';
import 'provider/chapter_provider.dart' as page;
import 'page_entities/text_page.dart';
import 'page_entities/read_config.dart';
import 'page_entities/page_flip_style.dart';
import 'read_view.dart';
import 'book_toc_rule_page.dart';
import '../../data/dao/reading_session_dao.dart';
import '../../providers/bookmark_provider.dart';
import '../../data/entities/bookmark.dart';
import 'reader_drawer.dart';
import '../book_info/book_info_page.dart';
import '../settings/tts_engine_page.dart';
import '../../providers/tts_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/replace_rule_provider.dart';
import '../../providers/read_config_provider.dart';
import '../../model/chapter_preloader.dart';
import '../../model/book_content.dart';
import '../../model/web_service_reader_service.dart';
import '../../loader/web_view_loader.dart';
import '../../model/temp_progress_manager.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../model/content_processor.dart';
import '../../model/text_search_service.dart';
import '../../utils/source_variable_utils.dart';
import 'tts_control_bar.dart';
import 'tts_page_sync.dart';
import 'lyrics_overlay.dart';
import 'widgets/percentage_slider_row.dart';
import '../source/book_source_login_page.dart';

// 顶层跟踪函数，供 _quickInitInIsolate（顶层函数） 使用
// args[0] = bookUrl, args[1] = extraPatterns (List<String>), args[2] = charsetName (可选)
Future<List<ChapterInfo>> _fullScanInIsolate(List<Object?> args) async {
  TextEncodingDecode.resetErrorFlags();
  final bookUrl = args[0] as String;
  final extraPatterns = (args[1] as List<dynamic>).cast<String>();
  final filePath = bookUrl.replaceFirst(AppConstants.localScheme, '');

  // EPUB 不是纯文本，不能交给 TXT 章节正则扫描。EPUB 的 spine 才是
  // 可靠的阅读顺序，解析器同时负责生成正文缓存。
  if (filePath.toLowerCase().endsWith('.epub')) {
    final result = await EpubParser().parse(File(filePath));
    return result.chapters
        .map(
          (c) => ChapterInfo(
            title: c.title,
            startByte: c.startIndex,
            endByte: c.endIndex,
            isVolume: c.isVolume,
            level: c.level,
            parentId: c.parentId,
          ),
        )
        .toList();
  }

  final charsetName = args.length > 2 ? args[2] as String? : null;
  TextEncodingType? encoding;
  if (charsetName != null && charsetName.isNotEmpty) {
    encoding = charsetName == 'UTF-8'
        ? TextEncodingType.utf8
        : charsetName == 'UTF-16LE'
        ? TextEncodingType.utf16le
        : charsetName == 'UTF-16BE'
        ? TextEncodingType.utf16be
        : charsetName == 'GB18030'
        ? TextEncodingType.gb18030
        : charsetName == 'GBK'
        ? TextEncodingType.gbk
        : charsetName == 'Latin1'
        ? TextEncodingType.latin1
        : null;
  }
  final offsets = await TxtParser.fullScanChapters(
    filePath,
    extraPatterns: extraPatterns,
    encoding: encoding,
  );
  return offsets
      .map(
        (o) => ChapterInfo(
          title: o.title,
          startByte: o.startByte,
          endByte: o.endByte,
          isVolume: o.isVolume,
          level: o.level,
          parentId: o.parentId,
        ),
      )
      .toList();
}

class _QuickInitResult {
  final List<ChapterInfo> chapters;
  final String content;
  final TextEncodingType encoding;
  const _QuickInitResult(this.chapters, this.content, this.encoding);
}

class _BoundaryPreview {
  final String content;
  final List<TextPage> pages;

  const _BoundaryPreview({required this.content, required this.pages});
}

// args[0] = bookUrl, args[1] = extraPatterns (List<String>)
Future<_QuickInitResult> _quickInitInIsolate(List<Object?> args) async {
  TextEncodingDecode.resetErrorFlags();
  final bookUrl = args[0] as String;
  final extraPatterns = (args[1] as List<dynamic>).cast<String>();
  final filePath = bookUrl.replaceFirst(AppConstants.localScheme, '');
  final file = File(filePath);

  if (filePath.toLowerCase().endsWith('.epub')) {
    final result = await EpubParser().parse(file);
    final chapters = result.chapters
        .map(
          (c) => ChapterInfo(
            title: c.title,
            startByte: c.startIndex,
            endByte: c.endIndex,
            isVolume: c.isVolume,
            level: c.level,
            parentId: c.parentId,
          ),
        )
        .toList();
    if (chapters.isEmpty) {
      throw StateError('EPUB 未包含可阅读章节');
    }

    final cacheFile = File(PathUtils.getEpubCachePath(bookUrl));
    final cachedContent = await cacheFile.readAsString();
    final firstChapter = chapters.first;
    var previewEnd = firstChapter.endByte;
    final maxPreviewEnd = firstChapter.startByte + 102400;
    if (previewEnd > maxPreviewEnd) previewEnd = maxPreviewEnd;
    final preview = cachedContent.substring(
      firstChapter.startByte,
      previewEnd > cachedContent.length ? cachedContent.length : previewEnd,
    );

    return _QuickInitResult(chapters, preview, TextEncodingType.utf8);
  }

  final fileSize = await file.length();

  final sampleRaf = await file.open(mode: FileMode.read);
  List<int> sampleBytes;
  try {
    sampleBytes = await sampleRaf.read(fileSize < 4096 ? fileSize : 4096);
  } finally {
    await sampleRaf.close();
  }
  final encoding = TxtParser.detectEncoding(sampleBytes);

  final firstChapter = await TxtParser.quickScanFirstChapter(
    filePath,
    extraPatterns: extraPatterns,
  );
  final ChapterOffset offset;
  if (firstChapter != null) {
    offset = firstChapter;
  } else {
    offset = ChapterOffset(title: '全文', startByte: 0, endByte: fileSize);
  }

  // 只读取 100KB，防止大文件导致 isolate 内存崩溃
  const maxBytes = 102400; // 100KB
  final content = await TxtParser.readChapterContent(
    filePath,
    ChapterOffset(
      title: offset.title,
      startByte: offset.startByte,
      endByte: offset.startByte + maxBytes < offset.endByte
          ? offset.startByte + maxBytes
          : offset.endByte,
    ),
    encoding: encoding,
  );

  return _QuickInitResult(
    [
      ChapterInfo(
        title: offset.title,
        startByte: offset.startByte,
        endByte: offset.endByte,
        isVolume: offset.isVolume,
        level: offset.level,
        parentId: offset.parentId,
      ),
    ],
    content,
    encoding,
  );
}

class ReadPage extends StatefulWidget {
  final Book book;
  final BookSource? source;
  final int initialChapterIndex;
  final bool useIsolate;

  const ReadPage({
    super.key,
    required this.book,
    this.source,
    this.initialChapterIndex = 0,
    this.useIsolate = true,
  });

  @override
  State<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends State<ReadPage> {
  late ReadConfig _config;
  late page.PageProvider _pageProvider;
  late LocalBookReaderService _readerService;
  late AppDatabase _db; // 保存引用，dispose 中不能用 context.read
  late BookshelfProvider _bookshelfProvider; // 同上
  late TtsProvider _ttsProvider;
  late ReadConfigProvider _readConfigProvider;
  final FocusNode _focusNode = FocusNode();
  final ChapterPreloader _preloader = ChapterPreloader();
  CacheDao? _cacheDao;
  BookSource? _runtimeSource;
  String? _webServiceServer;
  WebServiceReaderService? _webServiceReader;
  int _lastPreloadIndex = -1; // 上次触发预加载的章节索引，避免重复触发

  // ═══════════════════════════════════════════════════════════
  // 核心状态变量 (Core States)
  // ═══════════════════════════════════════════════════════════
  //
  // 章节数据:
  //   _chapters        - 本地书籍章节列表 (ChapterInfo)
  //   _onlineChapters  - 在线书源章节列表 (BookChapter)，为 null 表示非在线书源
  //   _chapterCount    - 有效章节数量（在线优先）只读 getter
  //
  // 页面数据:
  //   _pages           - 当前章节的分页数据 (TextPage)
  //   _currentPageIndex    - 当前页码索引
  //   _currentChapterIndex - 当前章节索引
  //   _currentContent      - 当前章节已清洗的纯文本
  //
  // 加载状态:
  //   _isLoading       - 是否正在加载（控制 Loading 圈显示）
  //   _loadingMessage  - 加载提示文字
  //
  // UI 状态:
  //   _showMenu        - 是否显示底部菜单
  //   _showNavigationPanel - 是否显示侧边目录面板
  //
  // 搜索状态:
  //   _currentSearchKeyword - 当前搜索关键词
  //   _searchSession - 搜索会话（集中管理搜索状态）
  //
  // 其他:
  //   _needsBackgroundScan   - 是否需要后台章节扫描
  //   _backgroundScanCompleted - 后台扫描是否完成
  //   _chapterPagePositions  - 章节页码记忆（退出后恢复）
  // ═══════════════════════════════════════════════════════════

  List<ChapterInfo> _chapters = [];
  List<BookChapter>? _onlineChapters;
  List<TextPage> _pages = [];
  final Map<int, int> _chapterWordCounts = {};
  bool _isBatchLoadingCancelled = false; // 字数预加载取消标志
  Completer<void>? _batchLoadCanceller; // 用于强制取消预加载

  /// 获取有效章节数量（在线书源优先）
  int get _chapterCount => _onlineChapters?.length ?? _chapters.length;

  /// 获取有效章节标题
  String _chapterTitle(int index) {
    final rawTitle = _rawChapterTitle(index);
    if (!mounted) return rawTitle;
    try {
      final replaceProvider = context.read<ReplaceRuleProvider>();
      return ContentProcessor.applyReplaceRules(
        content: rawTitle,
        rules: replaceProvider.allEnabledRules,
        targetScopeType: ContentProcessor.scopeTitle,
        bookName: widget.book.name,
        bookOrigin: widget.book.origin,
        bookSourceUrl: _replaceRuleSourceUrl,
      );
    } catch (_) {
      return rawTitle;
    }
  }

  String _rawChapterTitle(int index) {
    if (_onlineChapters != null && index < _onlineChapters!.length) {
      return _onlineChapters![index].title;
    }
    if (index < _chapters.length) return _chapters[index].title;
    return '';
  }

  void _applyOnlineChapterUpdate(BookChapter updatedChapter) {
    final chapters = _onlineChapters;
    if (chapters == null || chapters.isEmpty) return;
    final index = chapters.indexWhere(
      (chapter) =>
          chapter.bookUrl == updatedChapter.bookUrl &&
          chapter.url == updatedChapter.url,
    );
    if (index < 0 || chapters[index].title == updatedChapter.title) return;
    chapters[index] = updatedChapter;
    unawaited(
      BookChapterDao(_db)
          .updateChapterTitle(
            url: updatedChapter.url,
            bookUrl: updatedChapter.bookUrl,
            title: updatedChapter.title,
          )
          .catchError((Object e, StackTrace stackTrace) {
            LogHelper.warning(
              '[Reader] ContentRule.title 标题持久化失败',
              error: e,
              stackTrace: stackTrace,
            );
            return 0;
          }),
    );
    LogHelper.info(
      '[Reader] ContentRule.title 更新章节标题: index=$index title=${updatedChapter.title}',
    );
  }

  String? get _replaceRuleSourceUrl {
    final sourceUrl = _activeSource?.bookSourceUrl;
    if (sourceUrl != null && sourceUrl.isNotEmpty) return sourceUrl;
    return widget.book.origin.isNotEmpty ? widget.book.origin : null;
  }

  BookSource? get _activeSource => _runtimeSource ?? widget.source;

  Future<void> _persistSourceVariables(Map<String, String> variables) async {
    if (variables.isEmpty) return;
    final source = _activeSource;
    if (source == null) return;
    try {
      final dao = BookSourceDao(_db);
      final latest = await dao.getBookSourceByUrl(source.bookSourceUrl);
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await dao.updateBookSourceVariable(source.bookSourceUrl, merged);
      _runtimeSource = source.copyWith(variable: merged);
      LogHelper.debug(
        '[Reader] 已持久化正文书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      LogHelper.warning(
        '[Reader] 持久化正文书源变量失败: ${source.bookSourceUrl}',
        error: e,
      );
    }
  }

  int _currentPageIndex = 0;
  int _currentChapterIndex = 0;
  String? _currentCharset;
  bool _isLoading = true;
  bool _showMenu = false;
  bool _needsBackgroundScan = false;
  bool _backgroundScanCompleted = false;
  int _quickScanStartByte = 0;
  String _loadingMessage = '正在加载章节...';
  String? _initializationError;
  String _currentContent = ''; // 当前章节已清洗的文本（用于窗口缩放重排）
  double _lastPageWidth = 0; // 上次分页时的窗口宽度
  double _lastPageHeight = 0; // 上次分页时的窗口高度
  Timer? _reflowDebounceTimer;
  Timer? _preloadStartTimer;
  Size? _pendingReflowSize;
  static const Duration _reflowDebounceDuration = Duration(milliseconds: 180);
  static const Duration _preloadStartDelay = Duration(milliseconds: 900);
  static const Duration _preloadResumeDelay = Duration(milliseconds: 900);
  final Map<int, int> _chapterPagePositions = {};
  final Map<int, int> _chapterStartOffsets = {};
  final Map<String, _BoundaryPreview> _boundaryPreviewPages = {};
  final Map<String, Future<List<TextPage>>> _boundaryPreviewTasks = {};
  int _boundaryPreviewGeneration = 0;
  bool _isChapterTransitioning = false;
  List<Bookmark> _bookmarks = [];
  bool _isCurrentPageBookmarked = false;
  bool _hasLoadedBookmarks = false;
  int? _pendingBookmarkChapterIndex;
  double? _pendingBookmarkPercentage;
  int? _pendingBookmarkOffset;
  bool _showNavigationPanel = false;
  final GlobalKey<State<ReaderDrawer>> _drawerKey =
      GlobalKey<State<ReaderDrawer>>();
  int _navInitialTab = 0;
  String _navSearchKeyword = '';
  String _currentSearchKeyword = '';
  SearchSession? _searchSession; // 搜索会话（集中管理搜索状态）
  OverlayEntry? _activeHighlightOverlay;
  int _searchHighlightVersion = 0;
  bool _startTtsAfterChapterLoad = false;
  bool _showTtsControlBar = false;
  int? _ttsStartOffset;
  List<TextPage>? _ttsTrackedPages;
  List<String>? _ttsTrackedSentences;
  List<int> _ttsSentencePageIndices = const [];
  int _lastTtsSentenceIndex = -1;
  ui.Image? _bgImage;
  final Map<String, ui.Image> _epubInlineImages = {};
  int _epubImageLoadGeneration = 0;

  // 阅读会话追踪
  DateTime? _sessionStart;
  int _sessionWords = 0;
  Timer? _sessionTimer;
  bool _sessionActive = false;
  int _chapterLoadGeneration = 0;

  // 规则切换状态
  bool _isProcessingRules = false;
  String _processingMessage = '';

  @override
  void initState() {
    super.initState();
    _config = const ReadConfig();

    // 立即从 widget.book 获取进度，避免先显示 0 再跳到正确位置
    if (widget.initialChapterIndex > 0) {
      // 如果指定了 initialChapterIndex，使用它
      _currentChapterIndex = widget.initialChapterIndex;
    } else {
      // 检查是否在书架中，如果不在则从临时进度恢复
      final bookshelf = context.read<BookshelfProvider>();
      if (!bookshelf.hasBook(widget.book.bookUrl)) {
        // 不在书架中，从临时进度恢复
        final tempProgress = TempProgressManager().getProgress(
          widget.book.bookUrl,
        );
        if (tempProgress != null) {
          _currentChapterIndex = tempProgress['chapterIndex'] as int? ?? 0;
          LogHelper.info('[Reader] 从临时进度恢复: 章节=$_currentChapterIndex');
        } else {
          _currentChapterIndex = widget.book.durChapterIndex;
        }
      } else {
        // 在书架中，从 book 的阅读进度恢复
        _currentChapterIndex = widget.book.durChapterIndex;
      }
      if (_currentChapterIndex < 0) {
        _currentChapterIndex = 0;
      }
    }

    _currentCharset = widget.book.charset;
    // 保存 Provider 引用，dispose 中不能使用 context.read
    _db = context.read<AppDatabase>();
    _bookshelfProvider = context.read<BookshelfProvider>();
    _ttsProvider = context.read<TtsProvider>();
    _readConfigProvider = context.read<ReadConfigProvider>();
    _pageProvider = page.PageProvider(
      config: _config,
      pageWidth: 0,
      pageHeight: 0,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 从全局配置读取
      if (_readConfigProvider.useGlobalConfig) {
        setState(() {
          _config = _readConfigProvider.globalConfig;
        });
      } else {
        // 全局关闭时加载单书配置
        final bookConfig = await _readConfigProvider.getBookConfig(
          widget.book.bookUrl,
        );
        if (mounted) {
          setState(() {
            _config = bookConfig.copyWith(
              showNightModeColors: _readConfigProvider.isNightMode,
            );
          });
        }
      }
      if (!mounted) return;
      _focusNode.requestFocus();
      _initReader();
      // 监听 TTS 状态变化以实现连续朗读
      _ttsProvider.addListener(_onTtsStateChanged);
      // 监听全局配置变化
      _readConfigProvider.addListener(_onGlobalConfigChanged);
      // 注册悬浮窗控制命令处理器
      LyricsOverlayService.setActionHandler(_onNativeOverlayAction);
    });
  }

  Future<void> _onNativeOverlayAction(String action) async {
    Logger.module(
      DebugFlags.overlayKey,
      '[Reader] native overlay action: $action',
      tag: 'LyricsOverlay',
    );
    if (!mounted) return;
    switch (action) {
      case 'tts_play':
        if (_ttsProvider.isPaused) {
          await _ttsProvider.resume();
        } else if (!_ttsProvider.isPlaying) {
          _startTts();
        }
        break;
      case 'tts_pause':
        if (_ttsProvider.isPlaying) {
          await _ttsProvider.pause();
        }
        break;
      case 'tts_toggle':
        if (_ttsProvider.isPlaying) {
          await _ttsProvider.pause();
        } else if (_ttsProvider.isPaused) {
          await _ttsProvider.resume();
        } else {
          _startTts();
        }
        break;
      case 'tts_previous':
        if (_ttsProvider.isPlaying || _ttsProvider.isPaused) {
          await _ttsProvider.skipPrevious();
        }
        break;
      case 'tts_next':
        if (_ttsProvider.isPlaying || _ttsProvider.isPaused) {
          await _ttsProvider.skipNext();
        }
        break;
      case 'tts_stop':
        _stopTts();
        break;
    }
  }

  @override
  void dispose() {
    LogHelper.debug(
      '[Reader] dispose 开始: 章节=$_currentChapterIndex, 页=$_currentPageIndex',
    );
    _isBatchLoadingCancelled = true;
    _chapterLoadGeneration++;
    _batchLoadCanceller?.complete();
    _cancelPendingReflow();
    _preloadStartTimer?.cancel();
    _endReadingSession();

    // 使用同步方式保存进度，确保退出时进度被持久化
    _saveProgressSync();

    try {
      _bookshelfProvider.markNeedsRefresh(refreshIfVisible: false);
      LogHelper.debug('[Reader] 标记书架稍后刷新');
    } catch (_) {}

    _preloader.clearCache();
    WebViewLoader.cancelAll();
    final shouldStopTts =
        _ttsProvider.isPlaying ||
        _ttsProvider.isPaused ||
        _ttsProvider.isPreparing;
    final shouldHideOverlay = LyricsOverlayService.isVisible;
    try {
      _ttsProvider.removeListener(_onTtsStateChanged);
    } catch (_) {}
    try {
      _readConfigProvider.removeListener(_onGlobalConfigChanged);
    } catch (_) {}
    LyricsOverlayService.setActionHandler(null);
    _cleanupNativeReaderResources(
      stopTts: shouldStopTts,
      hideOverlay: shouldHideOverlay,
    );
    _disposeEpubInlineImages();
    _bgImage?.dispose();
    _bgImage = null;
    _focusNode.dispose();
    super.dispose();
    LogHelper.debug('[Reader] dispose 完成');
  }

  void _cleanupNativeReaderResources({
    required bool stopTts,
    required bool hideOverlay,
  }) {
    if (!stopTts && !hideOverlay) return;
    unawaited(
      Future<void>.delayed(Duration.zero, () async {
        if (stopTts) {
          try {
            await _ttsProvider.stop();
          } catch (e) {
            LogHelper.warning('[Reader] 延后停止 TTS 失败', error: e);
          }
        }
        if (hideOverlay) {
          try {
            await LyricsOverlayService.hide();
          } catch (e) {
            LogHelper.warning('[Reader] 延后关闭悬浮窗失败', error: e);
          }
        }
      }),
    );
  }

  /// 退出阅读器：先落盘进度再 pop。
  /// dispose 在路由动画结束后才执行，而上一页的返回回调此时已经跑完，
  /// 只靠 dispose 保存会让详情页/书架读到上一次的旧进度。
  void _exitReader() {
    _saveProgressSync();
    Navigator.pop(context);
  }

  /// 同步保存进度（用于 dispose 中，确保保存完成）
  void _saveProgressSync() {
    try {
      if (_pages.isEmpty) return;
      _chapterPagePositions[_currentChapterIndex] = _currentPageIndex;

      // 获取章节标题
      String? title;
      if (_onlineChapters != null &&
          _currentChapterIndex < _onlineChapters!.length) {
        title = _onlineChapters![_currentChapterIndex].title;
      } else if (_chapters.isNotEmpty &&
          _currentChapterIndex < _chapters.length) {
        title = _chapters[_currentChapterIndex].title;
      }

      // 同步更新数据库
      _bookshelfProvider.updateBookProgressSync(
        widget.book.bookUrl,
        _currentChapterIndex,
        _currentPageIndex,
        title,
      );

      LogHelper.info(
        '[Reader] 退出时同步保存进度: 章节=$_currentChapterIndex, 页=$_currentPageIndex, 标题=$title',
      );
    } catch (e) {
      LogHelper.error('[Reader] 退出时同步保存进度失败', error: e);
    }
  }

  Future<void> _initReader() async {
    setState(() {
      _isLoading = true;
      _loadingMessage = '正在打开书籍...';
      _initializationError = null;
    });

    try {
      final db = context.read<AppDatabase>();
      _readerService = LocalBookReaderService(db);

      // 初始化 CacheDao（在线和本地书籍都需要，用于字数缓存）
      _cacheDao = CacheDao(db);
      _webServiceReader = WebServiceReaderService();

      // 配置章节预加载器（仅在线书源生效）
      final initialSource = _activeSource;
      if (initialSource != null) {
        _preloader.configure(
          source: initialSource,
          book: widget.book,
          cacheDao: _cacheDao,
          preloadCount: _config.preloadCount,
          onSourceVariablesStored: _persistSourceVariables,
        );
      }

      // 离线优先：先恢复普通书源或 Web Service 留在本机的目录，确保已下载
      // 正文继续沿用原章节 URL。没有本机目录时，才尝试手机服务和书源。
      final boundServer = await WebServiceReaderService.getBoundServer(
        _cacheDao!,
        widget.book.bookUrl,
      );
      var cachedChapters = await BookChapterListService.getStoredChapterList(
        book: widget.book,
        cacheDao: _cacheDao,
      );
      if (cachedChapters.isEmpty) {
        cachedChapters = await WebServiceReaderService.getCachedChapters(
          _cacheDao!,
          bookUrl: widget.book.bookUrl,
        );
      }
      if (cachedChapters.isNotEmpty) {
        _onlineChapters = cachedChapters;
        // 保留已绑定服务，正文缓存未命中时仍可再向手机端补取。
        _webServiceServer = boundServer;
        LogHelper.info('[Reader] 优先使用本机缓存目录: ${cachedChapters.length} 章');
      } else if (boundServer != null && boundServer.isNotEmpty) {
        try {
          final chapters = await _webServiceReader!.fetchChapters(
            serverUrl: boundServer,
            book: widget.book,
          );
          if (chapters.isNotEmpty) {
            _webServiceServer = boundServer;
            _onlineChapters = chapters;
            await WebServiceReaderService.saveCachedChapters(
              _cacheDao!,
              bookUrl: widget.book.bookUrl,
              chapters: chapters,
            );
            LogHelper.info(
              '[Reader] 使用 Web Service 缓存目录: ${chapters.length} 章',
            );
          }
        } catch (e) {
          LogHelper.warning('[Reader] Web Service 目录不可用，回退书源', error: e);
        }
      }

      // 在线书源：加载 BookChapter 列表
      if (_onlineChapters == null && initialSource != null) {
        try {
          _onlineChapters = await BookChapterListService.getChapterList(
            source: initialSource,
            book: widget.book,
            cacheDao: _cacheDao,
            onSourceVariablesStored: _persistSourceVariables,
          );
        } catch (e) {
          LogHelper.error('[Reader] 获取目录失败', error: e);
          _onlineChapters = [];
        }

        if (_onlineChapters == null || _onlineChapters!.isEmpty) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _loadingMessage = '获取目录失败，请检查书源配置或网络连接';
            });
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('目录为空，请检查书源配置'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }

      if (_onlineChapters == null && initialSource == null) {
        final url = widget.book.bookUrl.toLowerCase();
        final isOnlineBook =
            url.startsWith('http://') || url.startsWith('https://');
        if (isOnlineBook) {
          _onlineChapters = [];
          if (mounted) {
            setState(() {
              _isLoading = false;
              _loadingMessage = '服务不可用且未找到书源';
            });
          }
          LogHelper.warning('[Reader] Web Service 不可用，且未找到匹配书源');
          return;
        }
      }

      // 在线书源已有章节，跳过本地章节加载
      if (_onlineChapters != null && _onlineChapters!.isNotEmpty) {
        // 恢复上次阅读进度（在线书源）
        // 如果指定了 initialChapterIndex（从目录点击跳转），使用它
        if (widget.initialChapterIndex > 0) {
          LogHelper.info(
            '[Restore] 使用指定的 initialChapterIndex=${widget.initialChapterIndex}',
          );
          _currentChapterIndex = widget.initialChapterIndex;
        } else {
          // 始终从 book 的 durChapterIndex 恢进度（不论 rememberPosition 设置）
          final savedIndex = widget.book.durChapterIndex;
          LogHelper.info(
            '[Restore] chaptersLoaded=true, chapterCount=$_chapterCount, savedIndex=$savedIndex',
          );
          if (savedIndex > 0 && savedIndex < _chapterCount) {
            _currentChapterIndex = savedIndex;
            LogHelper.info('[Restore] 成功恢复到章节 $_currentChapterIndex');
          } else {
            LogHelper.info(
              '[Restore] savedIndex=$savedIndex 无效或为0，保持当前章节 $_currentChapterIndex',
            );
          }
        }
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        await _loadChapterContent();
        return;
      }

      final isLocalEpub = widget.book.bookUrl.toLowerCase().endsWith('.epub');
      _chapters = await _readerService.getChaptersFromDb(widget.book);

      // 旧版本曾把 EPUB 当作 TXT 扫描并把错误目录写入数据库。只要正式
      // EPUB 缓存不存在、没有指纹，或源文件已变化，就丢弃这份旧目录，
      // 让快速初始化重新按 spine 解析，避免继续读取过期/错误的章节偏移。
      if (isLocalEpub &&
          _chapters.isNotEmpty &&
          !await EpubParser.isCacheValid(
            File(
              widget.book.bookUrl.replaceFirst(AppConstants.localScheme, ''),
            ),
            widget.book.bookUrl,
          )) {
        LogHelper.info('[Reader] EPUB 正文缓存无效，忽略旧目录并重新解析');
        _chapters = [];
      }

      if (_chapters.isEmpty) {
        // 加载按书章节正则规则
        final ruleDao = BookTocRuleDao(db);
        var bookRules = await ruleDao.getEnabledRulesForBook(
          widget.book.bookUrl,
        );
        if (bookRules.isEmpty) {
          final hasRules = await ruleDao.hasRulesForBook(widget.book.bookUrl);
          if (!hasRules) {
            await ruleDao.copyBuiltinToBook(widget.book.bookUrl);
            bookRules = await ruleDao.getEnabledRulesForBook(
              widget.book.bookUrl,
            );
          }
        }
        final extraPatterns = bookRules
            .map((r) => r.rule ?? '')
            .where((s) => s.isNotEmpty)
            .toList();

        final _QuickInitResult result;
        final args = [widget.book.bookUrl, extraPatterns];
        if (widget.useIsolate) {
          result = await compute(_quickInitInIsolate, args);
        } else {
          result = await _quickInitInIsolate(args);
        }

        _chapters = result.chapters;
        // 诊断日志：记录章节解析结果
        LogHelper.info('[Reader] 章节解析出的章节数: ${_chapters.length}');
        if (_chapters.isNotEmpty) {
          LogHelper.debug(
            '[Reader] 前3章标题: ${_chapters.take(3).map((c) => c.title).toList()}',
          );
          LogHelper.debug(
            '[Reader] 后3章标题: ${_chapters.reversed.take(3).map((c) => c.title).toList()}',
          );
          LogHelper.debug('[Reader] 首章 startByte: ${_chapters[0].startByte}');
        }
        _readerService.detectedEncoding = result.encoding;
        if (isLocalEpub) {
          // EPUB 快速初始化已经完成正式解析，立即持久化 spine 目录，
          // 下次打开无需再次解压，也避免回到 TXT 的二进制扫描路径。
          await _readerService.saveChaptersToDb(widget.book.bookUrl, _chapters);
        }
        if (widget.book.charset == null || widget.book.charset!.isEmpty) {
          final bookDao = BookDao(db);
          final charsetName = result.encoding == TextEncodingType.utf8
              ? 'UTF-8'
              : result.encoding == TextEncodingType.utf16le
              ? 'UTF-16LE'
              : result.encoding == TextEncodingType.utf16be
              ? 'UTF-16BE'
              : result.encoding == TextEncodingType.gb18030
              ? 'GB18030'
              : result.encoding == TextEncodingType.gbk
              ? 'GBK'
              : 'Latin1';
          await bookDao.updateBookCharset(widget.book.bookUrl, charsetName);
          _currentCharset = charsetName;
        }
        // EPUB 在快速初始化阶段已经按 spine 完成解析并写入缓存；
        // 再按 TXT 规则后台扫描会把 ZIP 二进制误判为章节，也会重复解压。
        _needsBackgroundScan = _chapters.isNotEmpty && !isLocalEpub;

        // 记录快速扫描内容的起始偏移，用于后续匹配
        _quickScanStartByte = _chapters.isNotEmpty ? _chapters[0].startByte : 0;

        if (!mounted) return;
        final size = MediaQuery.of(context).size;
        _lastPageWidth = size.width;
        _lastPageHeight = size.height;
        _pageProvider = page.PageProvider(
          config: _config,
          pageWidth: size.width,
          pageHeight: size.height,
        );
        await _loadEpubInlineImages(result.content);
        if (!mounted) return;
        final pages = _pageProvider.paginate(
          content: result.content,
          chapterIndex: 0,
          chapterTitle: _chapters[0].title,
        );
        if (mounted) {
          setState(() {
            _pages = pages;
            _isLoading = false;
          });
        }

        if (_needsBackgroundScan) {
          _backgroundScanChapters();
        }
      } else {
        // 恢复上次阅读章节
        // 如果指定了 initialChapterIndex（从目录点击跳转），跳过进度恢复
        if (widget.initialChapterIndex > 0) {
          LogHelper.info(
            '[Restore] 跳过进度恢复: 使用指定的 initialChapterIndex=${widget.initialChapterIndex}',
          );
        } else if (_config.rememberPosition) {
          final savedIndex = widget.book.durChapterIndex;
          final savedTitle = widget.book.durChapterTitle;
          LogHelper.info(
            '[Restore] chaptersLoaded=true, chapterCount=${_chapters.length}, savedIndex=$savedIndex, savedTitle=$savedTitle',
          );
          if (savedIndex >= 0 && savedIndex < _chapters.length) {
            LogHelper.debug(
              '[Restore] 当前索引对应标题=${_chapters[savedIndex].title}',
            );
          }

          if (savedIndex >= 0 && savedIndex < _chapterCount) {
            _currentChapterIndex = savedIndex;

            // 校验章节标题是否匹配
            if (savedTitle != null &&
                savedTitle.isNotEmpty &&
                _chapters.isNotEmpty) {
              final currentTitle = _chapters[_currentChapterIndex].title;
              if (savedTitle != currentTitle) {
                LogHelper.warning(
                  '[Restore] 章节标题不匹配: "$savedTitle" vs "$currentTitle"',
                );

                // 使用智能匹配查找正确的章节
                final correctedIndex = _findChapterByTitle(savedTitle);
                if (correctedIndex != -1) {
                  _currentChapterIndex = correctedIndex;
                  LogHelper.info('[Restore] 已修正到章节 $_currentChapterIndex');
                } else {
                  LogHelper.info(
                    '[Restore] 未找到匹配章节，使用原索引 $_currentChapterIndex',
                  );
                }
              }
            }
            LogHelper.info('[Restore] 最终章节=$_currentChapterIndex');
          } else {
            LogHelper.info(
              '[Restore] savedIndex=$savedIndex 无效 (chapterCount=${_chapters.length})，保持当前章节 $_currentChapterIndex',
            );
          }
        } else {
          LogHelper.info('[Restore] rememberPosition=false，跳过恢复');
        }
        await _loadChapterContent();
        // 启动分批预加载字数
        _batchLoadWordCounts();
      }
    } catch (e, stackTrace) {
      LogHelper.error('[Reader] 初始化失败', error: e, stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _initializationError = _readerInitializationMessage(e);
        });
      }
    }
  }

  String _readerInitializationMessage(Object error) {
    final message = error.toString();
    if (message.contains('EPUB 文件为空')) {
      return 'EPUB 文件为空，可能尚未下载完成\n请重新下载完整文件后再导入';
    }
    if (message.contains('EPUB ZIP 结构损坏')) {
      return 'EPUB 文件结构损坏或下载不完整\n请重新下载后再导入';
    }
    if (message.contains('EPUB 文件不存在')) {
      return '本地 EPUB 文件已移动或删除\n请重新选择文件导入';
    }
    return '无法加载章节内容';
  }

  Future<void> _backgroundScanChapters() async {
    LogHelper.debug('[Reader] _backgroundScanChapters 开始执行');

    // 设置加载状态
    if (mounted) {
      setState(() {
        _isProcessingRules = true;
        _processingMessage = '正在解析章节...';
      });
    }

    try {
      // 加载按书章节正则规则
      final db = context.read<AppDatabase>();
      final ruleDao = BookTocRuleDao(db);
      var bookRules = await ruleDao.getEnabledRulesForBook(widget.book.bookUrl);
      // 如果该书没有规则记录，先复制内置规则
      if (bookRules.isEmpty) {
        final hasRules = await ruleDao.hasRulesForBook(widget.book.bookUrl);
        if (!hasRules) {
          await ruleDao.copyBuiltinToBook(widget.book.bookUrl);
          bookRules = await ruleDao.getEnabledRulesForBook(widget.book.bookUrl);
        }
      }
      final extraPatterns = bookRules
          .map((r) => r.rule ?? '')
          .where((s) => s.isNotEmpty)
          .toList();

      // 调试日志：显示每条规则的详细信息
      for (final rule in bookRules) {
        LogHelper.debug(
          '[Reader] 规则详情: name=${rule.name}, rule="${rule.rule}", isEnabled=${rule.isEnabled}',
        );
      }
      LogHelper.debug(
        '[Reader] 规则切换后重新扫描: 启用规则数=${bookRules.length}, 有效规则数=${extraPatterns.length}',
      );
      if (extraPatterns.isNotEmpty) {
        LogHelper.debug('[Reader] 传递到解析器的规则: $extraPatterns');
      }

      final List<ChapterInfo> chapters;
      final args = [widget.book.bookUrl, extraPatterns, _currentCharset];
      if (widget.useIsolate) {
        chapters = await compute(_fullScanInIsolate, args);
      } else {
        chapters = await _fullScanInIsolate(args);
      }

      if (!mounted) return;
      if (chapters.isEmpty) {
        setState(() {
          _needsBackgroundScan = false;
          _backgroundScanCompleted = true;
          _quickScanStartByte = 0;
        });
        LogHelper.warning('[Reader] 章节扫描结果为空');
        return;
      }

      // 调试日志：显示解析结果详情
      final volumeCount = chapters.where((c) => c.isVolume).length;
      final chapterCount = chapters.where((c) => !c.isVolume).length;
      LogHelper.debug(
        '[Reader] 规则切换后解析完成: ${chapters.length} 章 (卷=$volumeCount, 章=$chapterCount)',
      );
      if (chapters.length > 5) {
        LogHelper.debug(
          '[Reader] 前3章: ${chapters.take(3).map((c) => '${c.title}${c.isVolume ? "(卷)" : ""}').toList()}',
        );
        LogHelper.debug(
          '[Reader] 后3章: ${chapters.skip(chapters.length - 3).map((c) => '${c.title}${c.isVolume ? "(卷)" : ""}').toList()}',
        );
      }

      // 更新加载状态
      if (mounted) {
        setState(() {
          _processingMessage = '正在更新章节列表...';
        });
      }

      // 替换前先保存旧章节列表用于索引定位
      final oldChapters = _chapters;
      final oldChapterCount = oldChapters.length;

      // 取消正在进行的字数预加载（避免竞态条件）
      _isBatchLoadingCancelled = true;
      _batchLoadCanceller?.complete();

      setState(() {
        // 根据旧章节的 startByte 在新列表中重新定位
        final oldChapter = _currentChapterIndex < oldChapters.length
            ? oldChapters[_currentChapterIndex]
            : null;
        _currentChapterIndex = oldChapter != null
            ? chapters.indexWhere((c) => c.startByte == oldChapter.startByte)
            : -1;
        // 边界检查：确保索引在有效范围内
        if (_currentChapterIndex < 0 ||
            _currentChapterIndex >= chapters.length) {
          _currentChapterIndex = 0;
        }
        _chapters = chapters;
        _needsBackgroundScan = false;
        _backgroundScanCompleted = true;
        _quickScanStartByte = 0;
      });

      if (!mounted) return;

      // 保存到数据库
      await _readerService.saveChaptersToDb(widget.book.bookUrl, chapters);

      // 无条件清空所有缓存（规则切换/编码切换可能导致章节边界变化）
      _chapterWordCounts.clear();
      await _clearWordCountCache(widget.book.bookUrl); // 等待数据库缓存清除完成
      LogHelper.debug(
        '[Reader] 已清空字数缓存: $oldChapterCount → ${chapters.length} 章',
      );

      // 更新加载状态
      if (mounted) {
        setState(() {
          _processingMessage = '正在加载章节内容...';
        });
      }

      // 重新加载当前章节内容（确保 UI 刷新）
      if (mounted) {
        LogHelper.debug('[Reader] 规则切换完成，重新加载章节内容');
        await _loadChapterContent();
      }

      // 如果目录面板是打开的，强制刷新（通过重新赋值触发重建）
      if (mounted && _showNavigationPanel) {
        setState(() {
          _showNavigationPanel = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _showNavigationPanel = true;
            });
          }
        });
      }

      // 重置取消标志并启动新的字数预加载
      _isBatchLoadingCancelled = false;
      _batchLoadCanceller = Completer<void>();
      _batchLoadWordCounts();

      // 调试日志：确认最终状态
      LogHelper.debug(
        '[Reader] 规则切换完成: 当前索引=$_currentChapterIndex, 章节列表=${chapters.length} 章, 缓存字数=${_chapterWordCounts.length} 章',
      );
    } catch (e) {
      LogHelper.error('[Reader] 章节扫描失败', error: e);
    } finally {
      // 无论成功或失败，都清除加载状态
      if (mounted) {
        setState(() {
          _isProcessingRules = false;
          _processingMessage = '';
        });
      }
    }
  }

  /// 重试加载当前章节内容（清除预加载缓存后重新请求）
  Future<void> _retryLoadContent() async {
    if (_onlineChapters != null &&
        _currentChapterIndex < _onlineChapters!.length) {
      _preloader.invalidate(_onlineChapters![_currentChapterIndex]);
    }
    await _loadChapterContent();
  }

  /// 刷新正文：清除所有缓存（内存+持久化），重新从网络获取
  Future<void> _refreshCurrentChapter() async {
    if (_onlineChapters == null ||
        _currentChapterIndex >= _onlineChapters!.length) {
      return;
    }
    if (_cacheDao == null) return;
    final chapter = _onlineChapters![_currentChapterIndex];
    // 1. 清除内存预加载缓存
    _preloader.invalidate(chapter);
    // 2. 清除持久化缓存
    await BookContentService.deleteContentCache(
      bookUrl: widget.book.bookUrl,
      chapterUrl: chapter.url,
      cacheDao: _cacheDao!,
    );
    // 3. 重新加载（forceRefresh 跳过持久化缓存检查）
    await _loadChapterContent(forceRefresh: true);
  }

  /// 当前章节是否需要显示书源付费动作入口
  bool get _canRunCurrentChapterPayAction {
    final source = _activeSource;
    final chapters = _onlineChapters;
    if (source == null || chapters == null) return false;
    if (_currentChapterIndex < 0 || _currentChapterIndex >= chapters.length) {
      return false;
    }
    final hasLogin = (source.loginUrl ?? '').trim().isNotEmpty;
    final hasAction = (source.contentRule?.payAction ?? '').trim().isNotEmpty;
    final chapter = chapters[_currentChapterIndex];
    return hasLogin && hasAction && chapter.isVip && !chapter.isPay;
  }

  Future<void> _runCurrentChapterPayAction() async {
    final source = _activeSource;
    final chapters = _onlineChapters;
    if (source == null || chapters == null || !_canRunCurrentChapterPayAction) {
      return;
    }
    final chapter = chapters[_currentChapterIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('购买章节'),
        content: Text('确认执行“${chapter.title}”的购买/解锁操作？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('继续'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _loadingMessage = '正在执行购买操作...';
    });

    try {
      final result = await BookContentService.evaluatePayAction(
        source: source,
        book: widget.book,
        chapter: chapter,
      );
      if (!mounted) return;

      if (result.isUrl) {
        final cacheDao = _cacheDao;
        if (cacheDao == null) {
          throw StateError('正文缓存尚未初始化');
        }
        final completed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => BookSourceLoginPage(
              source: source,
              cacheDao: cacheDao,
              cookieDao: CookieDao(context.read<AppDatabase>()),
              initialUrl: result.value,
              pageTitle: '购买章节',
            ),
          ),
        );
        if (!mounted) return;
        if (completed == true) {
          await _refreshChapterListAfterPayAction(chapter);
        } else {
          setState(() => _isLoading = false);
        }
        return;
      }

      if (result.isTruthy) {
        await _refreshChapterListAfterPayAction(chapter);
        if (!mounted) return;
        return;
      }

      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.value.isEmpty ? '购买操作未返回有效结果' : '购买操作返回：${result.value}',
          ),
        ),
      );
    } catch (e, stackTrace) {
      LogHelper.error(
        '[Reader] payAction 执行失败',
        error: e,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('购买操作失败: $e')));
    }
  }

  Future<void> _refreshChapterListAfterPayAction(BookChapter chapter) async {
    final source = _activeSource;
    if (source == null) return;
    _preloader.invalidate(chapter);
    if (_cacheDao != null) {
      await BookContentService.deleteContentCache(
        bookUrl: widget.book.bookUrl,
        chapterUrl: chapter.url,
        cacheDao: _cacheDao!,
      );
    }
    BookChapterListService.clearCache(widget.book.bookUrl);
    _onlineChapters = await BookChapterListService.getChapterList(
      source: source,
      book: widget.book,
      cacheDao: _cacheDao,
      forceRefresh: true,
      onSourceVariablesStored: _persistSourceVariables,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('购买操作完成，已刷新目录和正文')));
    await _loadChapterContent(forceRefresh: true);
  }

  /// 重新解析正文：不重新请求网络，直接对已缓存 HTML 重新应用书源规则
  Future<void> _reparseCurrentChapter() async {
    if (_onlineChapters == null ||
        _currentChapterIndex >= _onlineChapters!.length) {
      return;
    }
    final source = _activeSource;
    if (source == null || _cacheDao == null) return;
    final chapter = _onlineChapters![_currentChapterIndex];

    setState(() {
      _isLoading = true;
      _loadingMessage = '正在重新解析...';
    });
    try {
      final parsed = await BookContentService.reparseFromRawHtml(
        source: source,
        book: widget.book,
        chapter: chapter,
        cacheDao: _cacheDao!,
        onSourceVariablesStored: _persistSourceVariables,
      );
      if (parsed == null || parsed.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('没有找到缓存的原始内容，请先刷新正文')));
        }
        return;
      }
      // 跑后处理
      final chapterTitle = _chapterTitle(_currentChapterIndex);
      var cleanedContent = _sanitizeText(
        _stripDuplicateTitle(parsed, chapterTitle),
      );
      if (!mounted) return;
      final replaceProvider = context.read<ReplaceRuleProvider>();
      final bodyRules = ContentProcessor.filterReplaceRules(
        rules: replaceProvider.allEnabledRules,
        targetScopeType: ContentProcessor.scopeContent,
        bookName: widget.book.name,
        bookOrigin: widget.book.origin,
        bookSourceUrl: _replaceRuleSourceUrl,
      );
      if (bodyRules.isNotEmpty) {
        cleanedContent = ContentProcessor.process(
          content: cleanedContent,
          replaceRules: bodyRules,
          targetScopeType: ContentProcessor.scopeContent,
          bookName: widget.book.name,
          bookOrigin: widget.book.origin,
          bookSourceUrl: _replaceRuleSourceUrl,
          removeHtmlTags: false,
          normalizeWhitespace: false,
          removeEmptyLines: false,
        );
      }
      _currentContent = cleanedContent;
      final wordCount = _calculateWordCount(cleanedContent);
      _chapterWordCounts[_currentChapterIndex] = wordCount;
      final pages = _pageProvider.paginate(
        content: cleanedContent,
        chapterIndex: _currentChapterIndex,
        chapterTitle: chapterTitle,
      );
      if (mounted) {
        setState(() {
          _pages = pages;
          _currentPageIndex = _getRestoredPageIndex().clamp(
            0,
            _pages.length - 1,
          );
          _isLoading = false;
        });
      }
    } catch (e) {
      LogHelper.error('[Reader] 重新解析失败', error: e);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadChapterContent({
    bool forceRefresh = false,
    bool fromSearch = false,
  }) async {
    // 确保在下一帧执行，避免布局冲突
    await Future.delayed(Duration.zero);
    if (!mounted) return;
    final loadGeneration = ++_chapterLoadGeneration;
    _preloader.cancelPendingPreloads();
    _preloadStartTimer?.cancel();
    bool isLoadActive() => mounted && loadGeneration == _chapterLoadGeneration;

    final chapterTitle = _currentChapterIndex < _chapterCount
        ? (_onlineChapters != null
              ? _onlineChapters![_currentChapterIndex].title
              : _chapters[_currentChapterIndex].title)
        : '越界';
    Logger.info(
      '[ReaderOpen] chapterIndex=$_currentChapterIndex title="$chapterTitle" fromSearch=$fromSearch forceRefresh=$forceRefresh',
      tag: 'Reader',
    );

    if (_currentChapterIndex < 0 || _currentChapterIndex >= _chapterCount) {
      Logger.warning('章节索引越界: $_currentChapterIndex', tag: 'Reader');
      setState(() {
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = '正在加载第 ${_currentChapterIndex + 1} 章...';
    });

    try {
      _cancelPendingReflow();
      _currentContent = '';
      final chapterTitle = _chapterTitle(_currentChapterIndex);
      final encoding = _encodingFromCharset(_currentCharset);

      final size = MediaQuery.of(context).size;
      _lastPageWidth = size.width;
      _lastPageHeight = size.height;

      // 同步配置
      final configProvider = context.read<ReadConfigProvider>();
      if (configProvider.useGlobalConfig) {
        _config = configProvider.globalConfig;
      }
      // 单书配置在 initState 已加载，此处无需重复加载

      _pageProvider = page.PageProvider(
        config: _config,
        pageWidth: size.width,
        pageHeight: size.height,
      );

      // 当前章
      String content;
      if (_onlineChapters != null &&
          _currentChapterIndex < _onlineChapters!.length) {
        // 在线书源：优先使用预加载缓存（forceRefresh 时跳过）
        final onlineChapter = _onlineChapters![_currentChapterIndex];
        String? cached;
        if (!forceRefresh) {
          cached = _preloader.getCachedContent(onlineChapter);
        }
        if (cached != null && cached.isNotEmpty) {
          content = cached;
        } else {
          content =
              await _loadWebServiceChapterContent(
                chapter: onlineChapter,
                chapterIndex: _currentChapterIndex,
                forceRefresh: forceRefresh,
              ) ??
              '';
          if (content.trim().isEmpty && _activeSource != null) {
            try {
              LogHelper.debug(
                '[Reader] ${forceRefresh ? "强制刷新" : "Web Service 与本机缓存均未命中"}，回退书源: ${onlineChapter.title}',
              );
              content =
                  await BookContentService.getContent(
                    source: _activeSource!,
                    book: widget.book,
                    chapter: onlineChapter,
                    cacheDao: _cacheDao,
                    forceRefresh: forceRefresh,
                    nextChapterUrl: _onlineNextChapterUrl(_currentChapterIndex),
                    onChapterUpdated: _applyOnlineChapterUpdate,
                    onSourceVariablesStored: _persistSourceVariables,
                  ) ??
                  '';
            } catch (e) {
              LogHelper.error(
                '[Reader] 加载章节失败: ${onlineChapter.title}',
                error: e,
              );
              content = '';
            }
          }
        }
      } else {
        // 本地书籍：使用 LocalBookReaderService
        if (_currentChapterIndex < _chapters.length) {
          content = await _readerService.readChapterContent(
            widget.book,
            _chapters[_currentChapterIndex],
            encoding: encoding,
          );
        } else {
          content = '';
        }
      }
      if (!isLoadActive()) return;
      final cleanedContent = _prepareChapterContent(content, chapterTitle);

      _currentContent = cleanedContent;

      await _loadEpubInlineImages(cleanedContent);
      if (!isLoadActive()) return;

      // 计算并缓存章节字数
      final wordCount = _calculateWordCount(cleanedContent);
      _chapterWordCounts[_currentChapterIndex] = wordCount;

      // 加载背景图片
      _loadBackgroundImage();

      // 首次加载时获取书签
      if (!_hasLoadedBookmarks) {
        _hasLoadedBookmarks = true;
        if (!mounted) return;
        final provider = context.read<BookmarkProvider>();
        await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
        if (!isLoadActive()) return;
        _bookmarks = provider.bookmarks;
      }

      // 空内容章节：不自动跳转，直接显示（用户可手动翻页）
      if (cleanedContent.trim().isEmpty && _chapterCount > 1) {
        LogHelper.warning(
          '[Reader] 章节内容为空: index=$_currentChapterIndex, title=$chapterTitle',
        );
        // 不修改 _currentChapterIndex，不递归调用，直接显示空内容
      }

      final pages = _pageProvider.paginate(
        content: cleanedContent,
        chapterIndex: _currentChapterIndex,
        chapterTitle: chapterTitle,
      );

      if (isLoadActive()) {
        setState(() {
          _pages = pages;
          // 优先处理书签跳转
          if (_pendingBookmarkChapterIndex != null) {
            if (_currentChapterIndex == _pendingBookmarkChapterIndex) {
              if (_pendingBookmarkOffset != null) {
                _currentPageIndex = _pageIndexForOffset(
                  _pendingBookmarkOffset,
                  pages,
                );
              } else if (_pendingBookmarkPercentage != null) {
                _currentPageIndex =
                    (_pendingBookmarkPercentage! * _pages.length).round().clamp(
                      0,
                      _pages.length - 1,
                    );
              }
            }
            _pendingBookmarkChapterIndex = null;
            _pendingBookmarkPercentage = null;
            _pendingBookmarkOffset = null;
          } else {
            _currentPageIndex = _getRestoredPageIndex().clamp(
              0,
              _pages.length - 1,
            );
          }
          _isLoading = false;
          _updateBookmarkState();
        });
      }

      _startReadingSession();

      // 预加载后续章节（仅在线书源生效）
      _triggerPreload();
      _preloadPreviousScrollBoundary();

      // TTS 自动切章：当前章朗读完成后自动启动下一章
      if (_startTtsAfterChapterLoad && _currentContent.isNotEmpty) {
        _startTtsAfterChapterLoad = false;
        // 简短延迟让 UI 完成渲染再启动 TTS
        Future.delayed(const Duration(milliseconds: 100), () {
          if (isLoadActive()) {
            _startTts();
          }
        });
      }
    } catch (e) {
      LogHelper.error('[Reader] 加载内容失败', error: e);
      if (isLoadActive()) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 从标题中提取章节号（如 "===第1013章 封星诀！===" -> 1013）
  int? _extractChapterNumber(String title) {
    final match = RegExp(r'第(\d+)章').firstMatch(title);
    return match != null ? int.parse(match.group(1)!) : null;
  }

  /// 根据章节号查找章节索引
  int _findChapterByNumber(int chapterNumber) {
    for (int i = 0; i < _chapters.length; i++) {
      final num = _extractChapterNumber(_chapters[i].title);
      if (num == chapterNumber) {
        return i;
      }
    }
    return -1; // 未找到
  }

  /// 根据标题查找章节索引（支持精确和模糊匹配）
  int _findChapterByTitle(String targetTitle) {
    // 1. 精确匹配
    final exactIndex = _chapters.indexWhere((c) => c.title == targetTitle);
    if (exactIndex != -1) return exactIndex;

    // 2. 按章节号匹配
    final chapterNum = _extractChapterNumber(targetTitle);
    if (chapterNum != null) {
      final numIndex = _findChapterByNumber(chapterNum);
      if (numIndex != -1) {
        LogHelper.debug('[Reader] 按章节号匹配成功: $chapterNum -> 索引 $numIndex');
        return numIndex;
      }
    }

    // 3. 包含匹配（标题包含目标或目标包含标题）
    final containsIndex = _chapters.indexWhere(
      (c) => c.title.contains(targetTitle) || targetTitle.contains(c.title),
    );
    if (containsIndex != -1) {
      LogHelper.debug('[Reader] 包含匹配成功: "$targetTitle" -> 索引 $containsIndex');
      return containsIndex;
    }

    return -1; // 未找到
  }

  /// 计算文本字数（去除 HTML 标签后统计）
  int _calculateWordCount(String content) {
    if (content.isEmpty) return 0;
    final plainText = content.replaceAll(_htmlTagRegExp, '');
    return plainText.replaceAll(_whitespaceRegExp, '').length;
  }

  /// 分批预加载所有章节字数（仅本地书籍，支持持久化缓存）
  Future<void> _batchLoadWordCounts() async {
    if (_chapters.isEmpty || _cacheDao == null) return;

    _isBatchLoadingCancelled = false;
    _batchLoadCanceller = Completer<void>(); // 创建取消信号
    final cancelFuture = _batchLoadCanceller!.future; // 取消 Future

    final totalChapters = _chapters.length;
    const batchSize = 20; // 每批 20 章
    const batchDelay = Duration(milliseconds: 50); // 批间隔 50ms
    final startTime = DateTime.now().millisecondsSinceEpoch;

    LogHelper.info('[字数预加载] 开始: 总章节=$totalChapters');

    // 先从数据库读取已缓存的字数
    await _loadCachedWordCounts();
    final cachedCount = _chapterWordCounts.length;
    if (cachedCount > 0) {
      LogHelper.debug('[字数预加载] 从缓存加载了 $cachedCount 章');
    }

    // 检查是否已取消
    if (_isBatchLoadingCancelled) return;

    // 更新 UI
    if (mounted) setState(() {});

    // 只加载未缓存的章节
    int loadedCount = 0;
    const showCount = 3; // 首尾各显示 3 条
    bool middleLogged = false;
    final totalUncached = totalChapters - _chapterWordCounts.length;
    final enableCompression = totalUncached > showCount * 2; // 超过 6 条才压缩
    for (int start = 0; start < totalChapters; start += batchSize) {
      if (_isBatchLoadingCancelled) return;

      final end = (start + batchSize).clamp(0, totalChapters);
      bool hasNewData = false;

      for (int i = start; i < end; i++) {
        if (_chapterWordCounts.containsKey(i)) continue; // 已缓存，跳过
        if (i < _chapters.length && _chapters[i].isVolume) continue; // 跳过卷标题
        if (_isBatchLoadingCancelled) return;

        try {
          final chapter = _chapters[i];

          // 智能首尾日志：超过 6 条时只显示前 3、后 3，中间用统计替代
          final uncachedIndex = loadedCount;
          if (!enableCompression) {
            LogHelper.debug('[字数预加载] 第${i + 1}章: ${chapter.title}');
          } else if (uncachedIndex < showCount) {
            LogHelper.debug('[字数预加载] 第${i + 1}章: ${chapter.title}');
          } else if (uncachedIndex == showCount && !middleLogged) {
            LogHelper.debug(
              '[字数预加载] 中间已处理 ${totalUncached - showCount * 2} 章...',
            );
            middleLogged = true;
          }

          // 使用 Future.any 同时等待读取和取消信号
          String? content;
          try {
            content = await Future.any([
              _readerService.readChapterContent(
                widget.book,
                chapter,
                silent: true,
              ),
              cancelFuture.then((_) => null), // 取消时返回 null
            ]);
          } catch (e) {
            // Future.any 可能抛出异常，忽略
          }

          // 检查是否被取消
          if (_isBatchLoadingCancelled || content == null) return;

          final wordCount = _calculateWordCount(content);

          // 只有字数大于 0 才保存，0 表示加载失败，下次会重试
          if (wordCount > 0) {
            _chapterWordCounts[i] = wordCount;
            hasNewData = true;
            loadedCount++;

            // 后 3 条日志（仅压缩模式下）
            if (enableCompression &&
                uncachedIndex >= totalUncached - showCount) {
              LogHelper.debug('[字数预加载] 第${i + 1}章: ${chapter.title}');
            }

            // 保存到数据库
            final cacheKey = 'wordcount_${widget.book.bookUrl}_$i';
            await _cacheDao!.saveCache(cacheKey, wordCount.toString(), 0);
          }
        } catch (e) {
          // 不设置字数，保持未加载状态，下次打开时会重试
        }
      }

      // 每批次输出进度
      if (hasNewData && end % 100 == 0) {
        LogHelper.debug('[字数预加载] 进度: $end/$totalChapters');
      }

      // 更新 UI
      if (hasNewData && mounted) setState(() {});

      // 等待一段时间，避免卡顿
      if (end < totalChapters) {
        await Future.delayed(batchDelay);
      }
    }

    final endTime = DateTime.now().millisecondsSinceEpoch;
    final elapsed = endTime - startTime;
    LogHelper.info(
      '[字数预加载] 完成: 新增加载 $loadedCount 章, 总计 ${_chapterWordCounts.length} 章, 耗时 ${elapsed}ms',
    );
  }

  /// 从数据库加载已缓存的字数
  Future<void> _loadCachedWordCounts() async {
    if (_cacheDao == null) return;
    try {
      final bookUrl = widget.book.bookUrl;
      // 查询所有以 wordcount_${bookUrl}_ 开头的缓存
      final allCaches = await _cacheDao!.getAllCaches();
      for (final cache in allCaches) {
        if (cache.key.startsWith('wordcount_${bookUrl}_')) {
          final indexStr = cache.key.replaceFirst('wordcount_${bookUrl}_', '');
          final index = int.tryParse(indexStr);
          final wordCount = int.tryParse(cache.value ?? '0');
          if (index != null && wordCount != null) {
            _chapterWordCounts[index] = wordCount;
          }
        }
      }
    } catch (e) {
      LogHelper.error('[字数预加载] 读取缓存失败', error: e);
    }
  }

  /// 清除指定书籍的字数缓存（编码切换/规则切换后调用）
  Future<void> _clearWordCountCache(String bookUrl) async {
    if (_cacheDao == null) return;
    try {
      final allCaches = await _cacheDao!.getAllCaches();
      for (final cache in allCaches) {
        if (cache.key.startsWith('wordcount_${bookUrl}_')) {
          await _cacheDao!.deleteCache(cache.key);
        }
      }
    } catch (e) {
      LogHelper.error('[字数预加载] 清除缓存失败', error: e);
    }
  }

  /// 去掉内容开头与章节标题重复的部分
  String _stripDuplicateTitle(String content, String chapterTitle) {
    if (content.isEmpty || chapterTitle.isEmpty) return content;
    final trimmed = content.trimLeft();
    if (trimmed.startsWith(chapterTitle)) {
      return trimmed.substring(chapterTitle.length).trimLeft();
    }
    return content;
  }

  /// 清除文本中会导致 Flutter 渲染崩溃的无效 UTF-16 代理字符
  /// 清除文本中会导致 Flutter 崩溃或显示乱码的无效字符
  /// - U+D800-DFFF: 无效 UTF-16 代理对（Flutter 渲染崩溃原因）
  /// - U+E000-F8FF: 私用区字符（GBK 解码边界错位产生）
  /// - U+FFFD: Unicode 替换字符（解码失败的标记）
  static final RegExp _sanitizeRegex = RegExp(
    r'[\uD800-\uDFFF\uE000-\uF8FF\uFFFD]',
  );
  static final RegExp _htmlTagRegExp = RegExp(r'<[^>]*>');
  static final RegExp _whitespaceRegExp = RegExp(r'\s+');

  String _sanitizeText(String text) {
    return text.replaceAll(_sanitizeRegex, '');
  }

  TextEncodingType? _encodingFromCharset(String? charset) {
    if (charset == null || charset.isEmpty) return null;
    return charset == 'UTF-8'
        ? TextEncodingType.utf8
        : charset == 'UTF-16LE'
        ? TextEncodingType.utf16le
        : charset == 'UTF-16BE'
        ? TextEncodingType.utf16be
        : charset == 'GB18030'
        ? TextEncodingType.gb18030
        : charset == 'GBK'
        ? TextEncodingType.gbk
        : charset == 'Latin1'
        ? TextEncodingType.latin1
        : null;
  }

  List<ReplaceRule> _enabledBodyReplaceRules() {
    final replaceProvider = context.read<ReplaceRuleProvider>();
    return ContentProcessor.filterReplaceRules(
      rules: replaceProvider.allEnabledRules,
      targetScopeType: ContentProcessor.scopeContent,
      bookName: widget.book.name,
      bookOrigin: widget.book.origin,
      bookSourceUrl: _replaceRuleSourceUrl,
    );
  }

  String _prepareChapterContent(
    String content,
    String chapterTitle, {
    List<ReplaceRule>? bodyRules,
  }) {
    var cleanedContent = _sanitizeText(
      _stripDuplicateTitle(content, chapterTitle),
    );

    final effectiveRules = bodyRules ?? _enabledBodyReplaceRules();
    if (effectiveRules.isNotEmpty) {
      cleanedContent = ContentProcessor.process(
        content: cleanedContent,
        replaceRules: effectiveRules,
        targetScopeType: ContentProcessor.scopeContent,
        bookName: widget.book.name,
        bookOrigin: widget.book.origin,
        bookSourceUrl: _replaceRuleSourceUrl,
        removeHtmlTags: false,
        normalizeWhitespace: false,
        removeEmptyLines: false,
      );
    }
    return cleanedContent;
  }

  Future<String?> _loadWebServiceChapterContent({
    required BookChapter chapter,
    required int chapterIndex,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cacheDao != null) {
      final cached = await _cacheDao!.getCacheValue(
        BookContentService.contentCacheKey(widget.book.bookUrl, chapter.url),
      );
      if (cached != null && cached.isNotEmpty) {
        LogHelper.debug('[Reader] 命中本机正文缓存: ${chapter.title}');
        return cached;
      }
    }

    final server = _webServiceServer;
    final reader = _webServiceReader;
    if (server == null || server.isEmpty || reader == null) return null;

    try {
      final content = await reader.fetchContent(
        serverUrl: server,
        book: widget.book,
        index: chapterIndex,
      );
      if (content == null || content.trim().isEmpty) return null;
      if (_cacheDao != null) {
        await _cacheDao!.saveCache(
          BookContentService.contentCacheKey(widget.book.bookUrl, chapter.url),
          content,
          0,
        );
      }
      LogHelper.debug('[Reader] 使用 Web Service 正文: ${chapter.title}');
      return content;
    } catch (e) {
      LogHelper.warning(
        '[Reader] Web Service 正文不可用: ${chapter.title}',
        error: e,
      );
      return null;
    }
  }

  ChapterContentLoader? _webServicePreloadLoader() {
    if (_webServiceServer == null || _webServiceReader == null) return null;
    return (_, _, chapter, _, _) {
      final chapterIndex = _onlineChapters?.indexWhere(
        (item) => item.url == chapter.url,
      );
      return _loadWebServiceChapterContent(
        chapter: chapter,
        chapterIndex: chapterIndex == null || chapterIndex < 0
            ? chapter.index
            : chapterIndex,
      );
    };
  }

  Future<String> _readChapterContentForPreview(int chapterIndex) async {
    if (_onlineChapters != null && chapterIndex < _onlineChapters!.length) {
      final source = _activeSource;
      final onlineChapter = _onlineChapters![chapterIndex];
      final cached = _preloader.getCachedContent(onlineChapter);
      if (cached != null && cached.isNotEmpty) return cached;
      final webServiceContent = await _loadWebServiceChapterContent(
        chapter: onlineChapter,
        chapterIndex: chapterIndex,
      );
      if (webServiceContent != null && webServiceContent.isNotEmpty) {
        return webServiceContent;
      }
      // A bound but unreachable Web Service must still fall through to the
      // book source, matching the main content path.
      if (source == null) return '';
      return await BookContentService.getContent(
            source: source,
            book: widget.book,
            chapter: onlineChapter,
            cacheDao: _cacheDao,
            nextChapterUrl: _onlineNextChapterUrl(chapterIndex),
            onSourceVariablesStored: _persistSourceVariables,
          ) ??
          '';
    }

    if (chapterIndex >= 0 && chapterIndex < _chapters.length) {
      return _readerService.readChapterContent(
        widget.book,
        _chapters[chapterIndex],
        encoding: _encodingFromCharset(_currentCharset),
        silent: true,
      );
    }
    return '';
  }

  String _boundaryPreviewKey(int chapterIndex, Size size) {
    return [
      chapterIndex,
      size.width.round(),
      size.height.round(),
      _config.fontSize,
      _config.lineHeight,
      _config.paragraphSpacing,
      _config.letterSpacing,
      _config.pagePaddingHorizontal,
      _config.pagePaddingVertical,
      _config.enableJustify,
      _config.enableIndent,
      _config.enableTextStyles,
      _config.fontBold,
      _config.fontItalic,
      _currentCharset ?? '',
    ].join('|');
  }

  Future<List<TextPage>> _loadBoundaryPreviewPages(int chapterIndex) async {
    if (!mounted || chapterIndex < 0 || chapterIndex >= _chapterCount) {
      return const [];
    }
    final size = MediaQuery.of(context).size;
    if (size.width <= 0 || size.height <= 0) return const [];

    final cacheKey = _boundaryPreviewKey(chapterIndex, size);
    final cached = _boundaryPreviewPages[cacheKey];
    if (cached != null) return cached.pages;

    final runningTask = _boundaryPreviewTasks[cacheKey];
    if (runningTask != null) return runningTask;

    final generation = _boundaryPreviewGeneration;
    late final Future<List<TextPage>> task;
    task = _createBoundaryPreviewPages(chapterIndex, size, cacheKey, generation)
        .whenComplete(() {
          if (identical(_boundaryPreviewTasks[cacheKey], task)) {
            _boundaryPreviewTasks.remove(cacheKey);
          }
        });
    _boundaryPreviewTasks[cacheKey] = task;
    return task;
  }

  Future<List<TextPage>> _createBoundaryPreviewPages(
    int chapterIndex,
    Size size,
    String cacheKey,
    int generation,
  ) async {
    final title = _chapterTitle(chapterIndex);
    final bodyRules = _enabledBodyReplaceRules();
    final content = await _readChapterContentForPreview(chapterIndex);
    if (!mounted) return const [];
    final cleanedContent = _prepareChapterContent(
      content,
      title,
      bodyRules: bodyRules,
    );
    await _loadEpubInlineImages(cleanedContent, retainExisting: true);
    if (!mounted) return const [];
    final previewProvider = page.PageProvider(
      config: _config,
      pageWidth: size.width,
      pageHeight: size.height,
    );
    final pages = previewProvider.paginate(
      content: cleanedContent,
      chapterIndex: chapterIndex,
      chapterTitle: title,
    );
    if (pages.isNotEmpty && generation == _boundaryPreviewGeneration) {
      _boundaryPreviewPages[cacheKey] = _BoundaryPreview(
        content: cleanedContent,
        pages: pages,
      );
    }
    return pages;
  }

  _BoundaryPreview? _cachedBoundaryPreview(int chapterIndex) {
    if (!mounted || chapterIndex < 0 || chapterIndex >= _chapterCount) {
      return null;
    }
    final size = MediaQuery.of(context).size;
    if (size.width <= 0 || size.height <= 0) return null;
    return _boundaryPreviewPages[_boundaryPreviewKey(chapterIndex, size)];
  }

  Future<TextPage?> _resolveNextBoundaryPage() async {
    if (_currentPageIndex < _pages.length - 1) {
      return _pages[_currentPageIndex + 1];
    }
    final targetIndex = _nextChapterTargetIndex();
    if (targetIndex == null) return null;
    final pages = await _loadBoundaryPreviewPages(targetIndex);
    return pages.isEmpty ? null : pages.first;
  }

  Future<TextPage?> _resolvePreviousBoundaryPage() async {
    if (_currentPageIndex > 0) {
      return _pages[_currentPageIndex - 1];
    }
    final targetIndex = _findPreviousChapterIndex(_currentChapterIndex);
    if (targetIndex == null) return null;
    final pages = await _loadBoundaryPreviewPages(targetIndex);
    return pages.isEmpty ? null : pages.last;
  }

  Future<TextPage?> _resolveNextSecondaryBoundaryPage() async {
    if (_currentPageIndex < _pages.length - 2) {
      return _pages[_currentPageIndex + 2];
    }
    final nextIndex = _nextChapterTargetIndex();
    if (nextIndex == null) return null;
    final nextPages = await _loadBoundaryPreviewPages(nextIndex);
    if (_currentPageIndex == _pages.length - 2) {
      return nextPages.isEmpty ? null : nextPages.first;
    }
    if (nextPages.length > 1) return nextPages[1];
    final afterNextIndex = _findNextChapterIndex(nextIndex);
    if (afterNextIndex == null) return null;
    final afterNextPages = await _loadBoundaryPreviewPages(afterNextIndex);
    return afterNextPages.isEmpty ? null : afterNextPages.first;
  }

  Future<TextPage?> _resolvePreviousSecondaryBoundaryPage() async {
    if (_currentPageIndex > 1) {
      return _pages[_currentPageIndex - 2];
    }
    final previousIndex = _findPreviousChapterIndex(_currentChapterIndex);
    if (previousIndex == null) return null;
    final previousPages = await _loadBoundaryPreviewPages(previousIndex);
    if (_currentPageIndex == 1) {
      return previousPages.isEmpty ? null : previousPages.last;
    }
    if (previousPages.length > 1) {
      return previousPages[previousPages.length - 2];
    }
    final beforePreviousIndex = _findPreviousChapterIndex(previousIndex);
    if (beforePreviousIndex == null) return null;
    final beforePreviousPages = await _loadBoundaryPreviewPages(
      beforePreviousIndex,
    );
    return beforePreviousPages.isEmpty ? null : beforePreviousPages.last;
  }

  void _preloadPreviousScrollBoundary() {
    if (_config.flipStyle != PageFlipStyle.scroll) return;
    final previousIndex = _findPreviousChapterIndex(_currentChapterIndex);
    if (previousIndex == null) return;
    unawaited(
      _loadBoundaryPreviewPages(previousIndex).catchError((error, stackTrace) {
        LogHelper.warning('[滚动] 预加载上一章边界页失败', error: error);
        return <TextPage>[];
      }),
    );
  }

  /// 触发后续章节预加载（仅在线书源生效，内容写入持久化缓存）
  void _triggerPreload() {
    final source = _activeSource;
    if (source == null) return;
    if (_onlineChapters == null || _onlineChapters!.isEmpty) return;

    // 同一章节不重复触发预加载
    if (_currentChapterIndex == _lastPreloadIndex) {
      LogHelper.debug('[预加载] 跳过重复触发: 章节 $_currentChapterIndex');
      return;
    }
    _lastPreloadIndex = _currentChapterIndex;
    final targetIndex = _currentChapterIndex;

    // 留出首帧时间，避免 WebView 初始化与阅读器绘制争用主窗口资源。
    _preloadStartTimer?.cancel();
    _preloadStartTimer = Timer(_preloadStartDelay, () {
      if (!mounted || _currentChapterIndex != targetIndex) return;
      _preloader.configure(
        source: source,
        book: widget.book,
        cacheDao: _cacheDao,
        preloadCount: _config.preloadCount,
        contentLoader: _webServicePreloadLoader(),
        onSourceVariablesStored: _persistSourceVariables,
      );
      unawaited(_preloader.preloadNextChapters(_onlineChapters!, targetIndex));
    });
  }

  void _pausePreloadingForInteraction() {
    _preloader.cancelPendingPreloads();
    _preloadStartTimer?.cancel();
    _lastPreloadIndex = -1;
    _preloadStartTimer = Timer(_preloadResumeDelay, () {
      if (mounted) _triggerPreload();
    });
  }

  int? _currentPageStartOffset() {
    if (_pages.isEmpty) return null;
    if (_currentPageIndex < 0 || _currentPageIndex >= _pages.length) {
      return null;
    }
    return _pages[_currentPageIndex].startOffset;
  }

  int _pageIndexForOffset(int? offset, [List<TextPage>? sourcePages]) {
    final pageList = sourcePages ?? _pages;
    if (pageList.isEmpty) return 0;
    if (offset == null) {
      return _currentPageIndex.clamp(0, pageList.length - 1);
    }

    var target = 0;
    for (var i = 0; i < pageList.length; i++) {
      final start = pageList[i].startOffset;
      final end = i < pageList.length - 1
          ? pageList[i + 1].startOffset
          : 1 << 30;
      if (offset >= start && offset < end) {
        return i;
      }
      if (offset < start) {
        return i == 0 ? 0 : i - 1;
      }
      target = i;
    }
    return target.clamp(0, pageList.length - 1);
  }

  int? _bookmarkOffset(Bookmark bookmark) {
    final pagePos = bookmark.pagePos;
    if (pagePos == null || pagePos.isEmpty) return null;
    if (!pagePos.startsWith('offset:')) return null;
    return int.tryParse(pagePos.substring('offset:'.length));
  }

  double? _bookmarkPercentage(Bookmark bookmark) {
    final pagePos = bookmark.pagePos;
    if (pagePos == null || pagePos.isEmpty || pagePos.startsWith('offset:')) {
      return null;
    }
    return double.tryParse(pagePos);
  }

  bool _bookmarkMatchesCurrentPage(Bookmark bookmark) {
    final chapterName = _chapterTitle(_currentChapterIndex);
    if (bookmark.chapterName != chapterName) return false;

    final offset = _bookmarkOffset(bookmark);
    if (offset == null || _pages.isEmpty) {
      return bookmark.pageIndex == _currentPageIndex;
    }

    final currentStart = _pages[_currentPageIndex].startOffset;
    final currentEnd = _currentPageIndex < _pages.length - 1
        ? _pages[_currentPageIndex + 1].startOffset
        : 1 << 30;
    return offset >= currentStart && offset < currentEnd;
  }

  /// 轻量分页：仅用当前内容重新排版（不读磁盘），用于设置预览
  void _repaginateForPreview() {
    if (_currentContent.isEmpty || _chapterCount == 0) return;
    if (_currentChapterIndex >= _chapterCount) return;

    final size = MediaQuery.of(context).size;
    final anchorOffset = _currentPageStartOffset();
    final chapterTitle = _chapterTitle(_currentChapterIndex);

    // 创建新的 PageProvider（空缓存），确保使用最新 config
    _pageProvider = page.PageProvider(
      config: _config,
      pageWidth: size.width,
      pageHeight: size.height,
    );

    final pages = _pageProvider.paginate(
      content: _currentContent,
      chapterIndex: _currentChapterIndex,
      chapterTitle: chapterTitle,
    );

    if (!mounted) return;

    setState(() {
      _pages = pages;
      _currentPageIndex = _pageIndexForOffset(anchorOffset, pages);
      _updateBookmarkState();
    });
  }

  /// 窗口缩放时延迟重新排版，避免拖动期间反复执行同步分页。
  void _scheduleReflow(Size size) {
    if (_isLoading ||
        _currentContent.isEmpty ||
        _pages.isEmpty ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }

    if ((size.width - _lastPageWidth).abs() < 0.5 &&
        (size.height - _lastPageHeight).abs() < 0.5) {
      return;
    }

    if (_pendingReflowSize == size && _reflowDebounceTimer?.isActive == true) {
      return;
    }

    _pendingReflowSize = size;
    _reflowDebounceTimer?.cancel();
    _reflowDebounceTimer = Timer(_reflowDebounceDuration, () {
      _reflowDebounceTimer = null;
      if (!mounted) return;

      final targetSize = _pendingReflowSize;
      _pendingReflowSize = null;
      if (targetSize == null) {
        return;
      }
      _reflowPages(targetSize);
    });
  }

  void _cancelPendingReflow() {
    _reflowDebounceTimer?.cancel();
    _reflowDebounceTimer = null;
    _pendingReflowSize = null;
  }

  /// 窗口缩放结束后重新排版当前章节，保持阅读进度。
  void _reflowPages(Size size) {
    try {
      if (_currentContent.isEmpty ||
          _chapterCount == 0 ||
          _currentChapterIndex >= _chapterCount) {
        return;
      }

      if ((size.width - _lastPageWidth).abs() < 0.5 &&
          (size.height - _lastPageHeight).abs() < 0.5) {
        return;
      }

      final anchorOffset = _currentPageStartOffset();
      final chapterTitle = _chapterTitle(_currentChapterIndex);
      final pageProvider = page.PageProvider(
        config: _config,
        pageWidth: size.width,
        pageHeight: size.height,
      );
      final pages = pageProvider.paginate(
        content: _currentContent,
        chapterIndex: _currentChapterIndex,
        chapterTitle: chapterTitle,
      );

      if (!mounted || pages.isEmpty) return;

      setState(() {
        _pageProvider = pageProvider;
        _lastPageWidth = size.width;
        _lastPageHeight = size.height;
        _pages = pages;
        _currentPageIndex = _pageIndexForOffset(anchorOffset, pages);
        _updateBookmarkState();
      });
    } catch (e, stackTrace) {
      LogHelper.warning('[Reader] 窗口缩放重排失败', error: e, stackTrace: stackTrace);
    }
  }

  Future<void>? _pendingSave; // 用于串行化进度保存

  /// 保存当前页码到会话记录和数据库（串行化，避免并发写入竞态）
  Future<void> _saveCurrentPosition() async {
    if (_pages.isEmpty) return;
    _chapterPagePositions[_currentChapterIndex] = _currentPageIndex;
    final startOffset = _currentPageStartOffset();
    if (startOffset != null) {
      _chapterStartOffsets[_currentChapterIndex] = startOffset;
    }

    // 等待上一次保存完成后再执行，确保写入顺序与调用顺序一致
    final previous = _pendingSave;
    final completer = Completer<void>();
    _pendingSave = completer.future;
    if (previous != null) await previous;

    // 在 dispose 中调用时 context 可能已失效
    if (!mounted) {
      completer.complete();
      return;
    }

    try {
      final bookDao = BookDao(_db);
      // 优先使用在线书源章节标题
      String? title;
      if (_onlineChapters != null &&
          _currentChapterIndex < _onlineChapters!.length) {
        title = _onlineChapters![_currentChapterIndex].title;
      } else if (_chapters.isNotEmpty &&
          _currentChapterIndex < _chapters.length) {
        title = _chapters[_currentChapterIndex].title;
      }
      await bookDao.updateBookProgress(
        widget.book.bookUrl,
        _currentChapterIndex,
        _currentPageIndex,
        title,
      );
      // 同步更新书架 Provider 中的内存 Book 对象，确保返回时位置正确
      try {
        _bookshelfProvider.updateBookProgress(
          widget.book.bookUrl,
          _currentChapterIndex,
          _currentPageIndex,
          title,
        );
      } catch (e) {
        // ignore
      }
    } catch (e) {
      LogHelper.error('[Reader] 保存进度失败', error: e);
    } finally {
      completer.complete();
    }
  }

  /// 更新当前页的书签状态（控制工具栏图标 filled/outline）
  void _updateBookmarkState() {
    if (_chapterCount == 0 || _currentChapterIndex >= _chapterCount) {
      _isCurrentPageBookmarked = false;
      return;
    }
    _isCurrentPageBookmarked = _bookmarks.any(_bookmarkMatchesCurrentPage);
  }

  /// 获取要恢复的页码
  int _getRestoredPageIndex() {
    if (!_config.rememberPosition || _pages.isEmpty) return 0;
    // 优先使用本会话中记录的页码
    if (_chapterStartOffsets.containsKey(_currentChapterIndex)) {
      return _pageIndexForOffset(_chapterStartOffsets[_currentChapterIndex]);
    }
    if (_chapterPagePositions.containsKey(_currentChapterIndex)) {
      return _chapterPagePositions[_currentChapterIndex]!.clamp(
        0,
        _pages.length - 1,
      );
    }
    // 从临时进度恢复（不在书架中的书籍）
    final tempProgress = TempProgressManager().getProgress(widget.book.bookUrl);
    if (tempProgress != null &&
        _currentChapterIndex == (tempProgress['chapterIndex'] as int? ?? 0)) {
      return (tempProgress['chapterPos'] as int? ?? 0).clamp(
        0,
        _pages.length - 1,
      );
    }
    // 从数据库恢复当前章的位置
    if (_currentChapterIndex == widget.book.durChapterIndex) {
      return widget.book.durChapterPos.clamp(0, _pages.length - 1);
    }
    return 0;
  }

  Future<void> _nextPage() async {
    if (_showMenu) {
      _hideMenu();
      return;
    }

    if (_currentPageIndex < _pages.length - 1) {
      setState(() {
        _currentPageIndex++;
        _updateBookmarkState();
      });
      _countPageWords();
      // 先 setState 确保 _currentPageIndex 已递增，再持久化
      _saveCurrentPosition();
    } else {
      await _nextChapter(
        useBoundaryPreview: _config.flipStyle == PageFlipStyle.scroll,
      );
    }
  }

  Future<void> _previousPage() async {
    if (_showMenu) {
      _hideMenu();
      return;
    }

    if (_currentPageIndex > 0) {
      setState(() {
        _currentPageIndex--;
        _updateBookmarkState();
      });
      _countPageWords();
      // 先 setState 确保 _currentPageIndex 已递减，再持久化
      _saveCurrentPosition();
    } else {
      await _previousChapter(
        goToLastPage: true,
        useBoundaryPreview: _config.flipStyle == PageFlipStyle.scroll,
      );
    }
  }

  void _jumpToPageByProgress(double value) {
    if (_pages.isEmpty) return;
    final pageIndex = ((value * _pages.length).ceil() - 1).clamp(
      0,
      _pages.length - 1,
    );
    setState(() {
      _currentPageIndex = pageIndex;
      _updateBookmarkState();
    });
    _countPageWords();
    _saveCurrentPosition();
  }

  /// 查找下一个非卷章节索引（跳过卷标题）
  int? _findNextChapterIndex(int from) {
    for (int i = from + 1; i < _chapterCount; i++) {
      if (_onlineChapters != null) {
        if (i < _onlineChapters!.length && !_onlineChapters![i].isVolume) {
          return i;
        }
      } else {
        if (i < _chapters.length && !_chapters[i].isVolume) {
          return i;
        }
      }
    }
    return null;
  }

  String? _onlineNextChapterUrl(int from) {
    final chapters = _onlineChapters;
    if (chapters == null) return null;
    final nextIndex = _findNextChapterIndex(from);
    if (nextIndex == null || nextIndex >= chapters.length) return null;
    final url = chapters[nextIndex].url.trim();
    return url.isEmpty ? null : url;
  }

  /// 查找上一个非卷章节索引（跳过卷标题）
  int? _findPreviousChapterIndex(int from) {
    for (int i = from - 1; i >= 0; i--) {
      if (_onlineChapters != null) {
        if (i < _onlineChapters!.length && !_onlineChapters![i].isVolume) {
          return i;
        }
      } else {
        if (i < _chapters.length && !_chapters[i].isVolume) {
          return i;
        }
      }
    }
    return null;
  }

  int? _nextChapterTargetIndex({bool consumeBackgroundScan = false}) {
    final nextIdx = _findNextChapterIndex(_currentChapterIndex);
    if (nextIdx == null) return null;

    var targetIndex = nextIdx;
    if (_backgroundScanCompleted &&
        _quickScanStartByte > 0 &&
        _pages.isNotEmpty) {
      final progress = _pages.length > 1
          ? _currentPageIndex / (_pages.length - 1)
          : 1.0;
      const quickScanSize = 102400;
      final estimatedByte =
          _quickScanStartByte + (progress * quickScanSize).toInt();

      var lastCovered = 0;
      for (var i = 0; i < _chapters.length; i++) {
        if (_chapters[i].startByte < estimatedByte) {
          lastCovered = i;
        } else {
          break;
        }
      }
      final correctedIdx = _findNextChapterIndex(lastCovered);
      if (correctedIdx != null) {
        targetIndex = correctedIdx;
      }
      if (targetIndex - _currentChapterIndex > 3) {
        targetIndex = _currentChapterIndex + 3;
      }
      if (consumeBackgroundScan) {
        _backgroundScanCompleted = false;
        _quickScanStartByte = 0;
      }
    }
    return targetIndex;
  }

  Future<void> _nextChapter({bool useBoundaryPreview = false}) async {
    if (_isChapterTransitioning) return;
    LogHelper.debug(
      '[Reader] 下一章: 当前=$_currentChapterIndex, 总数=$_chapterCount',
    );
    final targetIndex = _nextChapterTargetIndex(consumeBackgroundScan: true);
    if (targetIndex == null) return;

    _isChapterTransitioning = true;
    try {
      _BoundaryPreview? preview;
      if (useBoundaryPreview) {
        preview = _cachedBoundaryPreview(targetIndex);
        if (preview == null) {
          await _loadBoundaryPreviewPages(targetIndex);
          preview = _cachedBoundaryPreview(targetIndex);
        }
      }
      if (!mounted) return;

      await _saveCurrentPosition();
      if (preview != null) {
        setState(() {
          _currentChapterIndex = targetIndex;
          _currentContent = preview!.content;
          _pages = preview.pages;
          _currentPageIndex = 0;
          _isLoading = false;
          _updateBookmarkState();
        });
        _triggerPreload();
        return;
      }

      setState(() {
        _currentChapterIndex = targetIndex;
      });
      await _loadChapterContent();
    } finally {
      _isChapterTransitioning = false;
    }
  }

  Future<void> _previousChapter({
    bool goToLastPage = false,
    bool useBoundaryPreview = false,
  }) async {
    if (_isChapterTransitioning) return;
    final prevIdx = _findPreviousChapterIndex(_currentChapterIndex);
    if (prevIdx == null) return;

    _isChapterTransitioning = true;
    try {
      _BoundaryPreview? preview;
      if (useBoundaryPreview) {
        preview = _cachedBoundaryPreview(prevIdx);
        if (preview == null) {
          await _loadBoundaryPreviewPages(prevIdx);
          preview = _cachedBoundaryPreview(prevIdx);
        }
      }
      if (!mounted) return;

      await _saveCurrentPosition();
      if (preview != null) {
        setState(() {
          _currentChapterIndex = prevIdx;
          _currentContent = preview!.content;
          _pages = preview.pages;
          _currentPageIndex = goToLastPage ? _pages.length - 1 : 0;
          _isLoading = false;
          _updateBookmarkState();
        });
        _triggerPreload();
        return;
      }

      setState(() {
        _currentChapterIndex = prevIdx;
      });
      await _loadChapterContent();
      if (goToLastPage && mounted && _pages.isNotEmpty) {
        setState(() {
          _currentPageIndex = _pages.length - 1;
        });
      }
    } finally {
      _isChapterTransitioning = false;
    }
  }

  void _toggleMenu() {
    setState(() {
      _showMenu = !_showMenu;
    });
  }

  void _hideMenu() {
    setState(() {
      _showMenu = false;
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.pageDown:
        _nextPage();
        return KeyEventResult.handled;

      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.pageUp:
        _previousPage();
        return KeyEventResult.handled;

      case LogicalKeyboardKey.space:
        _nextPage();
        return KeyEventResult.handled;

      case LogicalKeyboardKey.escape:
        if (_showMenu) {
          _hideMenu();
          return KeyEventResult.handled;
        } else {
          _exitReader();
          return KeyEventResult.handled;
        }

      default:
        break;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      autofocus: true,
      child: Scaffold(
        backgroundColor: _config.effectiveBackgroundColor,
        body: LayoutBuilder(
          builder: (context, constraints) {
            // 确保布局完成后再渲染内容
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            _scheduleReflow(Size(constraints.maxWidth, constraints.maxHeight));
            return GestureDetector(
              onTap: _toggleMenu,
              behavior: HitTestBehavior.translucent,
              child: Stack(
                children: [
                  _buildReadView(),
                  if (_showMenu) _buildTopBar(),
                  if (_showMenu) _buildBottomBar(),
                  // 左侧 → 按钮（菜单显示且面板未打开时）
                  if (_showMenu && !_showNavigationPanel) _buildLeftNavButton(),
                  // 规则切换加载提示
                  if (_isProcessingRules) _buildProcessingOverlay(),
                  if (_showTtsControlBar)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: TtsControlBar(
                        onHide: () {
                          if (!mounted) return;
                          setState(() => _showTtsControlBar = false);
                        },
                      ),
                    ),
                  // 右下角进度文字（始终显示）
                  if (_pages.isNotEmpty && !_isLoading) _buildProgressText(),
                  // 导航面板覆盖层（从左侧滑出）
                  if (_showNavigationPanel) _buildNavigationOverlay(),
                  // 搜索模式浮层
                  if (_currentSearchKeyword.isNotEmpty) _buildSearchModeBar(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 规则切换加载提示浮层
  Widget _buildProcessingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 40),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    _processingMessage.isNotEmpty
                        ? _processingMessage
                        : '正在处理...',
                    style: const TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '请稍候，正在重新解析章节',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadView() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_loadingMessage),
          ],
        ),
      );
    }

    if (_chapterCount == 0) {
      final isOnline =
          widget.book.origin != AppConstants.localOrigin &&
          widget.book.origin != AppConstants.localBookOrigin;
      final sourceMissing =
          isOnline && widget.source == null && _webServiceServer == null;

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              sourceMissing ? Icons.link_off : Icons.error_outline,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              sourceMissing
                  ? '书源已失效'
                  : _initializationError != null
                  ? '本地书籍无法打开'
                  : '没有找到章节',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sourceMissing
                  ? '该书籍的书源已删除或未启用\n请重新搜索添加或启用对应书源'
                  : _initializationError ?? '无法加载章节内容',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[500], fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('返回书架'),
            ),
          ],
        ),
      );
    }

    if (_pages.isEmpty) {
      final isOnline = widget.source != null || _webServiceServer != null;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.article, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_chapterTitle(_currentChapterIndex)),
            const SizedBox(height: 8),
            const Text('章节内容为空', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isOnline)
                  ElevatedButton.icon(
                    onPressed: _retryLoadContent,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重试'),
                  ),
                if (isOnline) const SizedBox(width: 16),
                if (_currentChapterIndex > 0)
                  ElevatedButton(
                    onPressed: _previousChapter,
                    child: const Text('上一章'),
                  ),
                if (_currentChapterIndex > 0 &&
                    _currentChapterIndex < _chapterCount - 1)
                  const SizedBox(width: 16),
                if (_currentChapterIndex < _chapterCount - 1)
                  ElevatedButton(
                    onPressed: _nextChapter,
                    child: const Text('下一章'),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final activeSearchHit = _searchSession?.activeHit;
    final activeSearchDisplayStart = activeSearchHit == null
        ? null
        : _displayOffsetForContentOffset(activeSearchHit.startOffset);
    final activeSearchDisplayEnd = activeSearchHit == null
        ? null
        : _displayOffsetForContentOffset(activeSearchHit.endOffset);

    return ReadView(
      key: ValueKey('${_currentChapterIndex}_$_currentPageIndex'),
      page: _pages[_currentPageIndex],
      nextPage: _currentPageIndex < _pages.length - 1
          ? _pages[_currentPageIndex + 1]
          : null,
      previousPage: _currentPageIndex > 0
          ? _pages[_currentPageIndex - 1]
          : null,
      nextNextPage: _currentPageIndex < _pages.length - 2
          ? _pages[_currentPageIndex + 2]
          : null,
      previousPreviousPage: _currentPageIndex > 1
          ? _pages[_currentPageIndex - 2]
          : null,
      resolveNextBoundaryPage: _resolveNextBoundaryPage,
      resolvePreviousBoundaryPage: _resolvePreviousBoundaryPage,
      resolveNextSecondaryBoundaryPage: _resolveNextSecondaryBoundaryPage,
      resolvePreviousSecondaryBoundaryPage:
          _resolvePreviousSecondaryBoundaryPage,
      flipStyle: _config.flipStyle,
      config: _config,
      backgroundImage: _bgImage,
      inlineImages: _epubInlineImages,
      onNextPage: _nextPage,
      onPreviousPage: _previousPage,
      onToggleMenu: _toggleMenu,
      onUserInteraction: _pausePreloadingForInteraction,
      onLinkTap: _handleEpubLinkTap,
      searchKeyword: _currentSearchKeyword.isNotEmpty
          ? _currentSearchKeyword
          : null,
      searchHitStartOffset: activeSearchDisplayStart,
      searchHitEndOffset: activeSearchDisplayEnd,
      searchHighlightVersion: _searchHighlightVersion,
      pageStartOffset: _pages.isNotEmpty
          ? _pages[_currentPageIndex].startOffset
          : 0,
      onSearch: (text) {
        setState(() {
          _showNavigationPanel = true;
          _navInitialTab = 2;
          _navSearchKeyword = text;
        });
      },
      onReplaceRulesChanged: _refreshCurrentChapterAfterReplaceRulesChanged,
    );
  }

  Future<void> _refreshCurrentChapterAfterReplaceRulesChanged() async {
    if (!mounted || _isLoading || _chapterCount == 0) return;

    final currentOffset = _currentPageStartOffset();
    if (currentOffset != null) {
      _chapterStartOffsets[_currentChapterIndex] = currentOffset;
    }
    _boundaryPreviewPages.clear();
    _boundaryPreviewTasks.clear();
    _boundaryPreviewGeneration++;
    await _loadChapterContent();
  }

  Future<void> _handleEpubLinkTap(String target) async {
    if (_isLoading || _pages.isEmpty || !_isLocalEpubBook) return;

    LogHelper.info(
      '[EPUB-LINK] tap target=$target currentChapter=$_currentChapterIndex '
      'currentPage=$_currentPageIndex pageCount=${_pages.length}',
    );

    final separator = target.lastIndexOf('#');
    if (separator <= 0 || separator >= target.length - 1) {
      LogHelper.warning('[EPUB] 无效的内部链接: $target');
      return;
    }

    final targetPage = _findEpubAnchorPage(target);
    if (targetPage != null) {
      LogHelper.info('[EPUB-LINK] 当前章节命中目标页: target=$target page=$targetPage');
      _jumpToEpubAnchorPage(targetPage);
      return;
    }

    final targetPath = target.substring(0, separator);
    final fragmentId = target.substring(separator + 1);
    final marker = EpubAnchorMarker.encode(
      fragmentId,
      documentPath: targetPath,
    );
    final targetChapterIndex = await _readerService.findEpubAnchorChapter(
      widget.book,
      _chapters,
      marker,
    );

    LogHelper.info(
      '[EPUB-LINK] 目标章节查找: target=$target marker=$marker '
      'chapterIndex=$targetChapterIndex',
    );

    if (targetChapterIndex == null) {
      LogHelper.warning('[EPUB] 未找到内部链接锚点: $target');
      return;
    }

    if (targetChapterIndex != _currentChapterIndex) {
      await _saveCurrentPosition();
      if (!mounted) return;
      setState(() {
        _currentChapterIndex = targetChapterIndex;
      });
      await _loadChapterContent();
      if (!mounted) return;
    }

    final loadedTargetPage = _findEpubAnchorPage(target);
    final matchingPages = <int>[];
    for (var i = 0; i < _pages.length; i++) {
      if (_pages[i].anchorIds.any(
        (anchor) => EpubAnchorMarker.matchesTarget(anchor, target),
      )) {
        matchingPages.add(i);
      }
    }
    LogHelper.info(
      '[EPUB-LINK] 目标章节已加载: chapter=$_currentChapterIndex '
      'title="${_chapterTitle(_currentChapterIndex)}" '
      'matchingPages=$matchingPages targetPage=$loadedTargetPage',
    );
    if (loadedTargetPage == null) {
      LogHelper.warning('[EPUB] 锚点章节已加载但分页定位失败: $target');
      return;
    }
    _jumpToEpubAnchorPage(loadedTargetPage);
  }

  int? _findEpubAnchorPage(String target) {
    for (var i = 0; i < _pages.length; i++) {
      if (_pages[i].anchorIds.any(
        (anchor) => EpubAnchorMarker.matchesTarget(anchor, target),
      )) {
        return i;
      }
    }
    return null;
  }

  void _jumpToEpubAnchorPage(int pageIndex) {
    if (!mounted || pageIndex < 0 || pageIndex >= _pages.length) return;
    setState(() {
      _currentPageIndex = pageIndex;
      _updateBookmarkState();
    });
    _countPageWords();
    unawaited(_saveCurrentPosition());
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 8,
          right: 8,
          bottom: 8,
        ),
        decoration: BoxDecoration(
          color: Colors.black87,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              tooltip: '返回书架',
              onPressed: _exitReader,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.book.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.source != null) ...[
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                tooltip: '刷新正文',
                onPressed: _refreshCurrentChapter,
              ),
              IconButton(
                icon: const Icon(Icons.download, color: Colors.white),
                tooltip: '批量缓存',
                onPressed: _showBatchCacheDialog,
              ),
            ],
            IconButton(
              icon: Icon(
                _isCurrentPageBookmarked
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                color: Colors.white,
              ),
              tooltip: _isCurrentPageBookmarked ? '取消书签' : '添加书签',
              onPressed: _addBookmark,
            ),
            // 朗读与听书悬浮窗的开关在底部菜单（对齐上游把「朗读」放在底部的
            // 做法）。顶栏只保留刷新、缓存、书签这些偶尔用一次的操作。
            IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              tooltip: '更多',
              onPressed: _showMoreMenu,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: Colors.black87,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 进度条
            Row(
              children: [
                Text(
                  '${_currentPageIndex + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                Expanded(
                  child: Slider(
                    value: _pages.isEmpty
                        ? 0
                        : (_currentPageIndex + 1) / _pages.length,
                    activeColor: Colors.white,
                    inactiveColor: Colors.white30,
                    onChanged: _jumpToPageByProgress,
                  ),
                ),
                Text(
                  '${_pages.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // 章节信息 + 两侧章节切换
            Row(
              children: [
                _buildChapterNavButton(
                  icon: Icons.arrow_back_ios,
                  label: '上一章',
                  onPressed: _previousChapter,
                  trailingIcon: false,
                ),
                Expanded(
                  child: Text(
                    _chapterCount > 0 ? _chapterTitle(_currentChapterIndex) : '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                _buildChapterNavButton(
                  icon: Icons.arrow_forward_ios,
                  label: '下一章',
                  onPressed: _nextChapter,
                  trailingIcon: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 操作按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildBottomButton(
                  icon: Icons.list,
                  label: '目录',
                  onPressed: _openNavigationPanel,
                ),
                _buildBottomButton(
                  icon: Icons.info_outline,
                  label: '详情',
                  onPressed: _goToBookInfo,
                ),
                _buildBottomButton(
                  icon: Icons.search,
                  label: '搜索',
                  onPressed: () {
                    _navSearchKeyword = ''; // 不自动搜索，让用户手动输入
                    setState(() {
                      _showNavigationPanel = true;
                      _navInitialTab = 2;
                    });
                  },
                ),
                // 朗读开关：跟随 TTS 状态高亮
                Consumer<TtsProvider>(
                  builder: (context, tts, _) {
                    final isPlaying =
                        tts.state == TtsState.playing ||
                        tts.state == TtsState.paused;
                    return _buildBottomButton(
                      icon: isPlaying
                          ? Icons.volume_up
                          : Icons.volume_up_outlined,
                      label: isPlaying ? '停止' : '朗读',
                      isActive: isPlaying,
                      onPressed: isPlaying ? _stopTts : _startTts,
                    );
                  },
                ),
                // 听书悬浮窗开关：只在可见性变化时重建这一个按钮
                ValueListenableBuilder<bool>(
                  valueListenable: LyricsOverlayService.visibilityListenable,
                  builder: (context, isVisible, _) => _buildBottomButton(
                    icon: isVisible ? Icons.lyrics : Icons.lyrics_outlined,
                    label: '悬浮窗',
                    isActive: isVisible,
                    onPressed: _toggleLyricsOverlay,
                  ),
                ),
                _buildBottomButton(
                  icon: Icons.text_fields,
                  label: '设置',
                  onPressed: _showSettingsPanel,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 左侧中间"☰" 按钮，菜单显示时出现
  Widget _buildLeftNavButton() {
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      child: Center(
        child: GestureDetector(
          onTap: _openNavigationPanel,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 6),
            decoration: const BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }

  /// 左侧导航面板覆盖层（半透明背景 + ReaderDrawer）
  Widget _buildNavigationOverlay() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final preferredDrawerWidth = (screenWidth * 0.82)
        .clamp(280.0, 420.0)
        .toDouble();
    final drawerWidth = preferredDrawerWidth.clamp(0.0, screenWidth).toDouble();

    return Container(
      color: Colors.black26,
      child: Row(
        children: [
          SizedBox(
            width: drawerWidth,
            child: ReaderDrawer(
              key: _drawerKey,
              chapters: _onlineChapters ?? _chapters,
              currentChapterIndex: _currentChapterIndex,
              bookmarks: _bookmarks,
              book: widget.book,
              chapterWordCounts: _chapterWordCounts,
              cacheDao: _cacheDao,
              initialTab: _navInitialTab,
              initialSearchKeyword: _navSearchKeyword,
              initialSearchResults: _searchSession?.hits ?? [],
              initialSearchDone: _searchSession?.isDone ?? true,
              onSearchResultsChanged: (results, isDone, keyword) {
                if (_searchSession == null ||
                    _searchSession!.keyword != keyword) {
                  _searchSession = SearchSession(keyword);
                }
                _searchSession!.hits.clear();
                _searchSession!.hits.addAll(results);
                if (isDone) _searchSession!.markDone();
                _navSearchKeyword = keyword;
              },
              onClose: () => setState(() {
                _showNavigationPanel = false;
              }),
              onChapterTap: (index) {
                _saveCurrentPosition();
                // 如果是卷标题，自动跳到该卷下的第一章
                int targetIndex = index;
                if (_onlineChapters != null) {
                  // 在线书源
                  if (index < _onlineChapters!.length &&
                      _onlineChapters![index].isVolume) {
                    for (int i = index + 1; i < _onlineChapters!.length; i++) {
                      if (!_onlineChapters![i].isVolume) {
                        targetIndex = i;
                        break;
                      }
                    }
                  }
                } else {
                  // 本地书籍
                  if (index < _chapters.length && _chapters[index].isVolume) {
                    for (int i = index + 1; i < _chapters.length; i++) {
                      if (!_chapters[i].isVolume) {
                        targetIndex = i;
                        break;
                      }
                    }
                  }
                }
                // 延迟到下一帧执行，确保布局完成
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  setState(() {
                    _showNavigationPanel = false;
                    _currentChapterIndex = targetIndex;
                    _currentPageIndex = 0;
                  });
                  _loadChapterContent();
                });
              },
              onBookmarkTap: _jumpToBookmark,
              onBookmarkDelete: (int id) async {
                final provider = context.read<BookmarkProvider>();
                await provider.deleteBookmark(id);
                await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
                setState(() {
                  _bookmarks = provider.bookmarks;
                  _updateBookmarkState();
                });
              },
              onSearchIncremental:
                  (keyword, onBatch, onDone, isCancelled) async {
                    final tag = LogHelper.beginSearchSession(keyword);
                    await _searchAllChaptersIncremental(
                      keyword,
                      onBatch,
                      onDone,
                      isCancelled,
                      searchTag: tag,
                    );
                  },
              onSearchHitTap: (hit, keyword) {
                setState(() {
                  // 点击搜索结果后关闭左侧面板，确保用户能立即看到定位后的正文。
                  _showNavigationPanel = false;
                  if (keyword.isNotEmpty) {
                    _currentSearchKeyword = keyword;
                  }
                  _searchHighlightVersion++;
                });
                _jumpToSearchHit(hit);
              },
            ),
          ),
          // 仅右侧遮罩区域用于点击关闭，避免抽屉内部空白点击被误判。
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _showNavigationPanel = false;
              }),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressText() {
    if (_pages.isEmpty || _chapterCount == 0) return const SizedBox.shrink();

    final pageText = '${_currentPageIndex + 1}/${_pages.length}';

    // 整书进度 = (当前章索引 + 本章内进度) / 总章数
    final chapterProgress = _pages.length > 1
        ? (_currentPageIndex + 1) / _pages.length
        : 1.0;
    final bookProgress =
        (_currentChapterIndex + chapterProgress) / _chapterCount;
    final pct = (bookProgress * 100).round().clamp(0, 100);
    final pctText = '$pct%';

    String displayText;
    switch (_config.progressDisplay) {
      case ProgressDisplay.pageNumber:
        displayText = '$pageText  $pctText';
      case ProgressDisplay.percentage:
        displayText = pctText;
    }

    return Positioned(
      right: 12,
      bottom: 12,
      child: Text(
        displayText,
        style: TextStyle(
          color: _config.effectiveTextColor.withValues(alpha: 0.5),
          fontSize: _config.fontSize * 0.55,
          fontFamily: _config.fontFamily.isNotEmpty ? _config.fontFamily : null,
        ),
      ),
    );
  }

  // === 阅读会话追踪 ===
  AppDatabase? _sessionDb; // 持有 DB 引用，避免 dispose 后 context 失效

  void _startReadingSession() {
    if (_sessionActive) return;
    _sessionActive = true;
    _sessionStart = DateTime.now();
    _sessionWords = 0;
    _sessionDb = _db;
    ReadingSessionDao(_db).ensureReady().catchError((_) {});
    _sessionTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _saveSession(),
    );
  }

  void _saveSession() {
    if (!_sessionActive || _sessionStart == null || _sessionDb == null) return;
    final elapsed = DateTime.now().difference(_sessionStart!).inMilliseconds;
    if (elapsed < 1000) return;
    // 先重置状态，防止重复保存
    final db = _sessionDb!;
    final words = _sessionWords;
    _sessionStart = DateTime.now();
    _sessionWords = 0;
    // 异步写入 DB（fire-and-forget，不阻塞 UI）
    ReadingSessionDao(db)
        .insertSession(
          bookUrl: widget.book.bookUrl,
          bookName: widget.book.name,
          durationMs: elapsed,
          wordsRead: words,
        )
        .catchError((_) {});
  }

  void _endReadingSession() {
    _saveSession();
    _sessionActive = false;
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _sessionStart = null;
    _sessionDb = null;
  }

  int _countChineseChars(String text) {
    if (text.isEmpty) return 0;
    int c = 0;
    for (final r in text.runes) {
      if ((r >= 0x4E00 && r <= 0x9FFF) ||
          (r >= 0x3400 && r <= 0x4DBF) ||
          (r >= 0x3000 && r <= 0x303F) ||
          (r >= 0xFF00 && r <= 0xFFEF)) {
        c++;
      }
    }
    return c;
  }

  void _countPageWords() {
    if (!_sessionActive || _currentPageIndex >= _pages.length) return;
    final p = _pages[_currentPageIndex];
    _sessionWords += _countChineseChars(
      p.lines.map((l) => l.lineText).join(''),
    );
  }

  Widget _buildBottomButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    // 朗读和听书悬浮窗是开关，激活时整个按钮（图标 + 文字）变蓝，
    // 和它们原先在顶栏时的高亮方式保持一致。
    bool isActive = false,
  }) {
    final color = isActive ? Colors.lightBlue : Colors.white;
    return InkWell(
      onTap: () {
        onPressed();
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  /// 进度条两侧的章节切换按钮。
  ///
  /// 上游把「上一章 / 下一章」放在进度条行而不是图标行，这样图标行不会因为
  /// 塞进朗读和悬浮窗而挤成八个。
  Widget _buildChapterNavButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required bool trailingIcon,
  }) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!trailingIcon) ...[
            Icon(icon, size: 16),
            const SizedBox(width: 4),
          ],
          Text(label, style: const TextStyle(fontSize: 13)),
          if (trailingIcon) ...[
            const SizedBox(width: 4),
            Icon(icon, size: 16),
          ],
        ],
      ),
    );
  }

  void _addBookmark() async {
    if (_chapterCount == 0 || _currentChapterIndex >= _chapterCount) return;

    final provider = context.read<BookmarkProvider>();
    final chapterName = _chapterTitle(_currentChapterIndex);

    // 查找当前页是否已有书签
    final existing = _bookmarks.where(_bookmarkMatchesCurrentPage);

    if (existing.isNotEmpty) {
      // 已有 → 删除
      await provider.deleteBookmark(existing.first.id);
      await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (mounted) {
        setState(() {
          _bookmarks = provider.bookmarks;
          _isCurrentPageBookmarked = false;
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已取消书签'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } else {
      // 没有 → 添加
      final content = _pages.isNotEmpty
          ? _pages[_currentPageIndex].pageText
          : '';
      final preview = content.length > 100
          ? content.substring(0, 100)
          : content;

      await provider.addBookmark(
        Bookmark(
          bookUrl: widget.book.bookUrl,
          bookName: widget.book.name,
          chapterName: chapterName,
          chapterUrl: chapterName,
          pageIndex: _currentPageIndex,
          pagePos: 'offset:${_currentPageStartOffset() ?? 0}',
          content: preview,
        ),
      );
      await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (mounted) {
        setState(() {
          _bookmarks = provider.bookmarks;
          _isCurrentPageBookmarked = true;
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已添加书签'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    }
  }

  /// 从书签跳转到对应章节和位置
  void _jumpToBookmark(Bookmark bookmark) {
    // 优先在在线章节中查找
    int chapterIndex;
    if (_onlineChapters != null) {
      chapterIndex = _onlineChapters!.indexWhere(
        (c) => c.title == bookmark.chapterName,
      );
    } else {
      chapterIndex = _chapters.indexWhere(
        (c) => c.title == bookmark.chapterName,
      );
    }
    if (chapterIndex < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('未找到对应章节')));
      return;
    }

    // 关闭导航面板
    setState(() {
      _showNavigationPanel = false;
    });

    _saveCurrentPosition();
    setState(() {
      _currentChapterIndex = chapterIndex;
      _pendingBookmarkChapterIndex = chapterIndex;
      _pendingBookmarkOffset = _bookmarkOffset(bookmark);
      _pendingBookmarkPercentage = _pendingBookmarkOffset == null
          ? _bookmarkPercentage(bookmark)
          : null;
    });
    _loadChapterContent();
  }

  /// 显示导航面板（同时隐藏菜单）
  void _openNavigationPanel() {
    _hideMenu();
    _navInitialTab = 0; // 默认打开目录 Tab
    setState(() {
      _showNavigationPanel = true;
    });
    // 打开面板后，触发目录滚动到当前章节
    _scrollDrawerToCurrentChapter();
  }

  /// 触发目录抽屉滚动到当前章节（延迟执行确保布局完成）
  void _scrollDrawerToCurrentChapter() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final drawerState = _drawerKey.currentState;
      if (drawerState != null) {
        // 调用 ReaderDrawer 的公开方法
        (drawerState as dynamic).scrollToCurrentChapter();
      }
    });
  }

  /// 朗读从当前页到本章末尾
  void _startTts() {
    LogHelper.info(
      '[Reader][TTS] start button pressed: chapter=$_currentChapterIndex, page=$_currentPageIndex, pages=${_pages.length}',
    );
    if (!_showTtsControlBar && mounted) {
      setState(() => _showTtsControlBar = true);
    }
    unawaited(_startTtsSafely());
  }

  Future<void> _startTtsSafely() async {
    LogHelper.info('[Reader][TTS] start task entered');
    if (_chapterCount == 0 || _currentChapterIndex >= _chapterCount) {
      LogHelper.warning(
        '[Reader][TTS] start skipped: invalid chapter index=$_currentChapterIndex, count=$_chapterCount',
      );
      return;
    }
    if (_pages.isEmpty || _currentPageIndex >= _pages.length) {
      LogHelper.warning(
        '[Reader][TTS] start skipped: invalid page index=$_currentPageIndex, pages=${_pages.length}',
      );
      return;
    }

    try {
      final pageCount = _pages.length - _currentPageIndex;
      LogHelper.info(
        '[Reader][TTS] assembling text: remainingPages=$pageCount',
      );
      final text = _pages
          .sublist(_currentPageIndex)
          .map((p) => p.pageText)
          .join('\n');
      _prepareTtsPageTracking();
      LogHelper.info(
        '[Reader][TTS] text assembled: remainingPages=$pageCount, chars=${text.length}',
      );
      if (text.trim().isEmpty) {
        LogHelper.warning(
          '[Reader][TTS] start skipped: assembled text is empty',
        );
        return;
      }
      LogHelper.info('[Reader][TTS] before hide menu');
      _hideMenu();
      if (_ttsProvider.availableVoices.isEmpty) {
        LogHelper.info('[Reader][TTS] before load voices');
        await _ttsProvider.loadVoices();
        LogHelper.info(
          '[Reader][TTS] voices loaded: count=${_ttsProvider.availableVoices.length}',
        );
      }
      LogHelper.info('[Reader][TTS] before speakText');
      await _ttsProvider.speakText(text);
      LogHelper.info('[Reader][TTS] speakText returned');
    } catch (error, stackTrace) {
      LogHelper.error(
        '[Reader][TTS] start from page failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Stop TTS after saving the current reading position.
  void _stopTts() {
    _saveCurrentPosition();
    _ttsProvider.stop();
  }

  /// TTS 状态变化回调：自然完成时自动切换到下一章 + 同步悬浮窗
  void _onTtsStateChanged() {
    if (!mounted) return;
    final tts = _ttsProvider;
    final overlayVisible = LyricsOverlayService.isVisible;

    if (tts.isPlaying || tts.isPaused) {
      _syncReaderPageWithTts(tts);
    }

    // 同步当前朗读句子到悬浮窗
    if (overlayVisible && tts.isPlaying) {
      final idx = tts.currentSentenceIndex;
      final sentencesLen = tts.sentences.length;
      // 逐句触发，日志字符串只在「听书悬浮窗」调试开关开启时才拼接
      final logOverlay = LogConfig.isDebugEnabled(DebugFlags.overlayKey);
      if (logOverlay) {
        LogHelper.debug(
          '[悬浮窗] TTS播放中: idx=$idx, sentences=$sentencesLen',
          module: DebugFlags.overlayKey,
        );
      }
      if (idx >= 0 && idx < sentencesLen) {
        if (logOverlay) {
          final text = tts.sentences[idx];
          LogHelper.debug(
            '[悬浮窗] 更新歌词上下文: "${text.length > 30 ? text.substring(0, 30) : text}..."',
            module: DebugFlags.overlayKey,
          );
        }
        LyricsOverlayService.updateLyrics(tts.sentences, idx);
      }
      LyricsOverlayService.setPlaying(true);
    } else if (overlayVisible) {
      // 暂停或停止时，_isPlaying = false（显示播放图标）
      LyricsOverlayService.setPlaying(false);
    }

    if (tts.state == TtsState.stopped && tts.ttsCompletedNaturally) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final nextIndex = _findNextChapterIndex(_currentChapterIndex);
        if (nextIndex != null) {
          _startTtsAfterChapterLoad = true;
          _nextChapter();
        }
      });
    }
  }

  void _prepareTtsPageTracking() {
    _ttsStartOffset = _currentPageStartOffset();
    _ttsTrackedPages = null;
    _ttsTrackedSentences = null;
    _ttsSentencePageIndices = const [];
    _lastTtsSentenceIndex = -1;
  }

  void _syncReaderPageWithTts(TtsProvider tts) {
    if (_pages.isEmpty || tts.sentences.isEmpty || _ttsStartOffset == null) {
      return;
    }

    if (!identical(_ttsTrackedPages, _pages) ||
        !identical(_ttsTrackedSentences, tts.sentences)) {
      final startPage = _pageIndexForOffset(_ttsStartOffset);
      final relativePages = TtsPageSync.mapSentencesToPages(
        pageTexts: _pages
            .sublist(startPage)
            .map((page) => page.pageText)
            .toList(growable: false),
        sentences: tts.sentences,
      );
      _ttsSentencePageIndices = relativePages
          .map((pageIndex) => startPage + pageIndex)
          .toList(growable: false);
      _ttsTrackedPages = _pages;
      _ttsTrackedSentences = tts.sentences;
      _lastTtsSentenceIndex = -1;
    }

    final sentenceIndex = tts.currentSentenceIndex;
    if (sentenceIndex < 0 ||
        sentenceIndex >= _ttsSentencePageIndices.length ||
        sentenceIndex == _lastTtsSentenceIndex) {
      return;
    }
    _lastTtsSentenceIndex = sentenceIndex;

    final targetPage = _ttsSentencePageIndices[sentenceIndex]
        .clamp(0, _pages.length - 1)
        .toInt();
    if (targetPage == _currentPageIndex) return;

    LogHelper.debug(
      '[Reader][TTS] 正文跟随: sentence=$sentenceIndex page=$_currentPageIndex->$targetPage',
    );
    setState(() {
      _currentPageIndex = targetPage;
      _updateBookmarkState();
    });
    unawaited(_saveCurrentPosition());
  }

  /// 切换听书悬浮窗
  Future<void> _toggleLyricsOverlay() async {
    if (LyricsOverlayService.isVisible) {
      await LyricsOverlayService.hide();
    } else {
      await LyricsOverlayService.show();
      // 立即同步当前 TTS 状态
      final tts = _ttsProvider;
      final idx = tts.currentSentenceIndex;
      final sentencesLen = tts.sentences.length;
      LyricsOverlayService.setPlaying(tts.isPlaying);
      if (tts.isPlaying || tts.isPaused) {
        if (idx >= 0 && idx < sentencesLen) {
          LyricsOverlayService.updateLyrics(tts.sentences, idx);
        }
      }
    }
  }

  /// 全局配置变化回调
  void _onGlobalConfigChanged() {
    final provider = _readConfigProvider;
    if (!mounted) return;
    if (provider.useGlobalConfig) {
      _applyReaderConfig(provider.globalConfig);
    } else {
      // 切换到单书模式时加载单书配置
      provider.getBookConfig(widget.book.bookUrl).then((bookConfig) {
        if (!mounted || provider.useGlobalConfig) return;
        _applyReaderConfig(
          bookConfig.copyWith(showNightModeColors: provider.isNightMode),
        );
      });
    }
  }

  /// 应用外部配置变更，并仅在排版相关项变化时保持当前位置重排。
  void _applyReaderConfig(ReadConfig newConfig) {
    final oldConfig = _config;
    final needsRepaginate = _requiresRepagination(oldConfig, newConfig);
    final backgroundImageChanged =
        oldConfig.backgroundImagePath != newConfig.backgroundImagePath;

    setState(() {
      _config = newConfig;
    });

    if (needsRepaginate) {
      _repaginateForPreview();
    }
    if (backgroundImageChanged) {
      _loadBackgroundImage();
    }
  }

  /// 加载背景图片
  Future<void> _loadBackgroundImage() async {
    final path = _config.backgroundImagePath;
    if (path == null || path.isEmpty) {
      if (_bgImage != null) {
        setState(() => _bgImage = null);
      }
      return;
    }
    try {
      final file = File(path);
      if (!await file.exists()) {
        if (_bgImage != null && mounted) {
          setState(() => _bgImage = null);
        }
        return;
      }
      final bytes = await file.readAsBytes();
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(bytes, (img) => completer.complete(img));
      final image = await completer.future;
      if (mounted) {
        setState(() => _bgImage = image);
      }
    } catch (e) {
      LogHelper.warning('[Reader] 加载背景失败', error: e);
      if (mounted) {
        setState(() => _bgImage = null);
      }
    }
  }

  bool get _isLocalEpubBook {
    final path = widget.book.bookUrl
        .replaceFirst(AppConstants.localScheme, '')
        .toLowerCase();
    return path.endsWith('.epub');
  }

  Future<void> _loadEpubInlineImages(
    String content, {
    bool retainExisting = false,
  }) async {
    if (!_isLocalEpubBook) {
      if (!retainExisting) _disposeEpubInlineImages();
      return;
    }

    final markers = EpubImageMarker.extract(content);
    final requiredPaths = markers.map((marker) => marker.path).toSet();
    final generation = retainExisting
        ? _epubImageLoadGeneration
        : ++_epubImageLoadGeneration;
    final loaded = <String, ui.Image>{};

    for (final marker in markers) {
      if (_epubInlineImages.containsKey(marker.path) ||
          loaded.containsKey(marker.path)) {
        continue;
      }
      try {
        final file = File(marker.path);
        if (!await file.exists()) {
          LogHelper.warning('[EPUB] 内嵌图片文件不存在: ${marker.path}');
          continue;
        }
        final bytes = await file.readAsBytes();
        final image = await _decodeEpubImage(bytes, marker.width);
        if (!mounted ||
            (!retainExisting && generation != _epubImageLoadGeneration)) {
          image.dispose();
          continue;
        }
        loaded[marker.path] = image;
      } catch (e, stackTrace) {
        LogHelper.warning(
          '[EPUB] 内嵌图片加载失败: ${marker.path}',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }

    if (!mounted ||
        (!retainExisting && generation != _epubImageLoadGeneration)) {
      for (final image in loaded.values) {
        image.dispose();
      }
      return;
    }

    if (!retainExisting) {
      final stalePaths = _epubInlineImages.keys
          .where((path) => !requiredPaths.contains(path))
          .toList();
      for (final path in stalePaths) {
        _epubInlineImages.remove(path)?.dispose();
      }
    }
    _epubInlineImages.addAll(loaded);
  }

  Future<ui.Image> _decodeEpubImage(Uint8List bytes, int sourceWidth) async {
    const maxDecodedWidth = 1600;
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: sourceWidth > maxDecodedWidth ? maxDecodedWidth : null,
    );
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  void _disposeEpubInlineImages() {
    _epubImageLoadGeneration++;
    for (final image in _epubInlineImages.values) {
      image.dispose();
    }
    _epubInlineImages.clear();
  }

  void _showEncodingSelector() {
    const encodings = ['UTF-8', 'GBK', 'GB18030', 'Latin1', '自动检测'];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Text(
                '选择编码',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ...encodings.map(
              (enc) => ListTile(
                title: Text(enc),
                trailing:
                    _currentCharset == enc ||
                        (enc == '自动检测' && _currentCharset == null)
                    ? const Icon(Icons.check)
                    : null,
                onTap: () async {
                  Navigator.pop(ctx);
                  final db = context.read<AppDatabase>();
                  final bookDao = BookDao(db);
                  final chapterDao = BookChapterDao(db);
                  final newCharset = enc == '自动检测' ? '' : enc;
                  await bookDao.updateBookCharset(
                    widget.book.bookUrl,
                    newCharset,
                  );
                  if (mounted) {
                    setState(() {
                      _currentCharset = newCharset.isEmpty ? null : newCharset;
                      _isLoading = true;
                      _loadingMessage = '正在重新扫描章节...';
                    });
                  }
                  await chapterDao.deleteChaptersByBookUrl(widget.book.bookUrl);
                  _readerService.detectedEncoding = null;
                  final ruleDao = BookTocRuleDao(db);
                  final bookRules = await ruleDao.getEnabledRulesForBook(
                    widget.book.bookUrl,
                  );
                  final extraPatterns = bookRules
                      .map((r) => r.rule ?? '')
                      .where((s) => s.isNotEmpty)
                      .toList();
                  final freshArgs = [
                    widget.book.bookUrl,
                    extraPatterns,
                    newCharset,
                  ];
                  List<ChapterInfo> freshChapters;
                  if (widget.useIsolate) {
                    freshChapters = await compute(
                      _fullScanInIsolate,
                      freshArgs,
                    );
                  } else {
                    freshChapters = await _fullScanInIsolate(freshArgs);
                  }
                  if (freshChapters.isNotEmpty && mounted) {
                    await _readerService.saveChaptersToDb(
                      widget.book.bookUrl,
                      freshChapters,
                    );

                    // 取消正在进行的字数预加载
                    _isBatchLoadingCancelled = true;
                    _batchLoadCanceller?.complete();

                    // 清空字数缓存（编码切换导致章节重编）
                    _chapterWordCounts.clear();
                    _clearWordCountCache(widget.book.bookUrl);
                    LogHelper.debug('[Reader] 编码切换已清空字数缓存');

                    setState(() {
                      _chapters = freshChapters;
                      _currentChapterIndex = 0;
                    });
                    await _loadChapterContent();

                    // 重置取消标志并启动新的字数预加载
                    _isBatchLoadingCancelled = false;
                    _batchLoadCanceller = Completer<void>();
                    _batchLoadWordCounts();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.text_fields),
                title: const Text('编码选择'),
                subtitle: Text(_currentCharset ?? '自动检测'),
                onTap: () {
                  Navigator.pop(context);
                  _showEncodingSelector();
                },
              ),
              if (widget.source != null)
                ListTile(
                  leading: const Icon(Icons.autorenew),
                  title: const Text('重新解析正文'),
                  subtitle: const Text('对缓存内容重新应用书源规则'),
                  onTap: () {
                    Navigator.pop(context);
                    _reparseCurrentChapter();
                  },
                ),
              const Divider(),
              ListTile(
                leading: Icon(
                  context.read<ReadConfigProvider>().isNightMode
                      ? Icons.brightness_7
                      : Icons.brightness_6,
                ),
                title: Text(
                  context.read<ReadConfigProvider>().isNightMode
                      ? '日间模式'
                      : '夜间模式',
                ),
                onTap: () {
                  Navigator.pop(context);
                  final provider = context.read<ReadConfigProvider>();
                  final newValue = !provider.isNightMode;
                  provider.setNightMode(newValue);
                  setState(() {
                    _config = _config.copyWith(showNightModeColors: newValue);
                  });
                  _loadChapterContent();
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark),
                title: Text(
                  '书签列表',
                  style: TextStyle(
                    color: _bookmarks.isNotEmpty
                        ? Theme.of(context).primaryColor
                        : null,
                  ),
                ),
                trailing: _bookmarks.isNotEmpty
                    ? Text(
                        '${_bookmarks.length}',
                        style: TextStyle(
                          color: Theme.of(context).primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  _openNavigationPanel();
                },
              ),
              ListTile(
                leading: const Icon(Icons.volume_up),
                title: const Text('朗读设置'),
                subtitle: const Text('TTS 引擎管理'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    this.context,
                    MaterialPageRoute(
                      builder: (context) => const TtsEnginePage(),
                    ),
                  );
                },
              ),
              Consumer<TtsProvider>(
                builder: (context, tts, _) {
                  if (tts.state == TtsState.stopped) {
                    return const SizedBox.shrink();
                  }
                  return SwitchListTile(
                    secondary: Icon(
                      _showTtsControlBar
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    title: const Text('显示朗读控制条'),
                    subtitle: const Text('仅切换正文页控件，不会停止朗读'),
                    value: _showTtsControlBar,
                    onChanged: (value) {
                      Navigator.pop(context);
                      if (!mounted) return;
                      setState(() => _showTtsControlBar = value);
                    },
                  );
                },
              ),
              // 听书悬浮窗的开关已移到底部菜单。这里不再重复一份：两处入口都
              // 只在菜单展开时可见，留着等于同一个开关有两个位置。
              if (_canRunCurrentChapterPayAction)
                ListTile(
                  leading: const Icon(Icons.lock_open),
                  title: const Text('购买章节'),
                  subtitle: const Text('执行书源 payAction 解锁当前章节'),
                  onTap: () {
                    Navigator.pop(context);
                    _runCurrentChapterPayAction();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.rule),
                title: const Text('章节规则'),
                subtitle: const Text('自定义本章节识别规则'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    this.context,
                    MaterialPageRoute(
                      builder: (context) => BookTocRuleSettingsPage(
                        bookUrl: widget.book.bookUrl,
                        bookName: widget.book.name,
                      ),
                    ),
                  ).then((result) async {
                    if (!mounted || result != true) return;
                    await _backgroundScanChapters();
                    // _backgroundScanChapters 内部已调用 _loadChapterContent，无需重复调用
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('复制分享信息'),
                onTap: () async {
                  Navigator.pop(context);
                  await _copyShareInfo();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyShareInfo() async {
    final chapterTitle = _chapterCount > 0
        ? _chapterTitle(_currentChapterIndex)
        : '';
    final chapterUrl =
        _onlineChapters != null &&
            _currentChapterIndex < _onlineChapters!.length
        ? _onlineChapters![_currentChapterIndex].url
        : null;
    final lines = [
      widget.book.name,
      if (chapterTitle.isNotEmpty) chapterTitle,
      if (chapterUrl != null && chapterUrl.isNotEmpty) chapterUrl,
    ];

    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已复制书籍与章节信息')));
  }

  void _showBatchCacheDialog() {
    if (_onlineChapters == null || _onlineChapters!.isEmpty) return;
    final chapters = _onlineChapters!;

    final startController = TextEditingController(
      text: '${_currentChapterIndex + 1}',
    );
    final endController = TextEditingController(text: '${chapters.length}');
    bool isCaching = false;
    int progress = 0;
    int total = 0;
    int skipped = 0;
    int downloaded = 0;
    int failed = 0;
    var dialogOpen = true;
    var batchFinished = false;
    final pageContext = context;

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              void closeDialog({bool cancelBatchCache = false}) {
                if (cancelBatchCache) {
                  _preloader.cancelBatchCache();
                }
                dialogOpen = false;
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              }

              Future<void> runBatchCache(int startIdx, int endIdx) async {
                try {
                  final result = await _preloader.batchCache(
                    chapters: chapters,
                    start: startIdx,
                    end: endIdx,
                    cacheDao: _cacheDao!,
                    onProgress: (current, t, s, d, f) {
                      if (!dialogOpen || !mounted || !dialogContext.mounted) {
                        return;
                      }
                      setDialogState(() {
                        progress = current;
                        total = t;
                        skipped = s;
                        downloaded = d;
                        failed = f;
                      });
                    },
                  );
                  batchFinished = true;
                  if (!dialogOpen || !mounted || !dialogContext.mounted) return;

                  closeDialog();
                  if (!result.cancelled) {
                    ScaffoldMessenger.of(pageContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          '批量缓存完成: 已缓存${result.downloaded}, '
                          '跳过${result.skipped}, 失败${result.failed}',
                        ),
                      ),
                    );
                  }
                } catch (error, stackTrace) {
                  batchFinished = true;
                  LogHelper.error(
                    '批量缓存任务异常',
                    error: error,
                    stackTrace: stackTrace,
                  );
                  if (!dialogOpen || !mounted || !dialogContext.mounted) return;
                  closeDialog();
                  ScaffoldMessenger.of(pageContext).showSnackBar(
                    const SnackBar(content: Text('批量缓存异常中断，请查看日志')),
                  );
                }
              }

              return AlertDialog(
                title: const Text('批量缓存章节'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isCaching) ...[
                      Text(
                        '共 ${chapters.length} 章',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: startController,
                              decoration: const InputDecoration(
                                labelText: '起始章节',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('—'),
                          ),
                          Expanded(
                            child: TextField(
                              controller: endController,
                              decoration: const InputDecoration(
                                labelText: '结束章节',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      LinearProgressIndicator(
                        value: total > 0 ? progress / total : null,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '$progress / $total',
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '已缓存: $downloaded  跳过: $skipped  失败: $failed',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  if (!isCaching)
                    TextButton(onPressed: closeDialog, child: const Text('取消')),
                  if (!isCaching)
                    FilledButton(
                      onPressed: () {
                        final startIdx =
                            (int.tryParse(startController.text) ?? 1) - 1;
                        final endIdx =
                            (int.tryParse(endController.text) ??
                                chapters.length) -
                            1;
                        if (startIdx < 0 ||
                            endIdx >= chapters.length ||
                            startIdx > endIdx) {
                          ScaffoldMessenger.of(pageContext).showSnackBar(
                            const SnackBar(content: Text('章节范围无效')),
                          );
                          return;
                        }
                        setDialogState(() {
                          isCaching = true;
                          total = endIdx - startIdx + 1;
                          progress = 0;
                        });
                        unawaited(runBatchCache(startIdx, endIdx));
                      },
                      child: const Text('开始缓存'),
                    ),
                  if (isCaching)
                    TextButton(
                      onPressed: () {
                        closeDialog(cancelBatchCache: true);
                      },
                      child: const Text('取消'),
                    ),
                ],
              );
            },
          );
        },
      ).whenComplete(() {
        dialogOpen = false;
        if (isCaching && !batchFinished) {
          _preloader.cancelBatchCache();
        }
        startController.dispose();
        endController.dispose();
      }),
    );
  }

  Future<void> _searchAllChaptersIncremental(
    String keyword,
    Function(List<SearchHit> batch) onBatch,
    VoidCallback onDone,
    bool Function() isCancelled, {
    String? searchTag,
  }) async {
    final tag = searchTag ?? LogHelper.searchTag();
    final isOnline = _onlineChapters != null && _onlineChapters!.isNotEmpty;
    final chapterCount = isOnline ? _onlineChapters!.length : _chapters.length;

    if (chapterCount == 0 || keyword.isEmpty) {
      onDone();
      return;
    }

    LogHelper.info(
      '开始: keyword="$keyword", ${isOnline ? "在线" : "本地"}, 章节数=$chapterCount',
      tag: tag,
    );

    var totalHits = 0;
    var skippedChapters = 0;
    var cacheHits = 0;
    var networkFetches = 0;

    const batchSize = 5; // 每批搜索 5 个章节
    for (var start = 0; start < chapterCount; start += batchSize) {
      if (isCancelled()) {
        onDone();
        return;
      }

      final end = (start + batchSize).clamp(0, chapterCount);
      final batchHits = <SearchHit>[];

      for (var i = start; i < end; i++) {
        if (isCancelled()) {
          onDone();
          return;
        }
        try {
          final chapterTitle = isOnline
              ? _onlineChapters![i].title
              : _chapters[i].title;
          final isVolume = isOnline
              ? _onlineChapters![i].isVolume
              : _chapters[i].isVolume;

          // 跳过分隔符/空章节/卷标题
          if (isVolume ||
              chapterTitle.startsWith('(本章完)') ||
              chapterTitle.trim().isEmpty) {
            skippedChapters++;
            continue;
          }

          String content;
          if (isOnline) {
            // 在线书源：优先使用预加载内存缓存，否则走持久化缓存
            final onlineChapter = _onlineChapters![i];
            final cached = _preloader.getCachedContent(onlineChapter);
            if (cached != null && cached.isNotEmpty) {
              content = cached;
              cacheHits++;
            } else {
              content =
                  await BookContentService.getContent(
                    source: _activeSource!,
                    book: widget.book,
                    chapter: onlineChapter,
                    cacheDao: _cacheDao,
                    nextChapterUrl: _onlineNextChapterUrl(i),
                    onSourceVariablesStored: _persistSourceVariables,
                  ) ??
                  '';
              // 网络请求后立即检查取消，避免长时间等待
              if (isCancelled()) {
                onDone();
                return;
              }
              if (content.isNotEmpty) networkFetches++;
            }
          } else {
            content = await _readerService.readChapterContent(
              widget.book,
              _chapters[i],
              silent: true,
            );
            if (isCancelled()) {
              onDone();
              return;
            }
          }

          // 跳过无效内容
          if (content.isEmpty ||
              content.startsWith('file not found') ||
              content.startsWith('read failed')) {
            skippedChapters++;
            continue;
          }

          // 搜索内容必须与打开章节时使用同一套清洗规则，否则替换规则和
          // EPUB 排版标记会改变命中偏移，点击结果后可能看起来没有跳转。
          final cleaned = _prepareChapterContent(content, chapterTitle);
          // EPUB 分页会移除排版/链接/锚点标记，搜索也必须使用同一份可见文本，
          // 否则命中偏移会落在错误页面，表现为点击结果没有跳转。
          final searchableContent = _isLocalEpubBook
              ? page.displayTextForSearch(cleaned)
              : cleaned;
          if (searchableContent.trim().length < 10) {
            skippedChapters++;
            continue;
          }

          final hits = TextSearchService.searchInSingleChapter(
            content: searchableContent,
            chapterTitle: chapterTitle,
            chapterIndex: i,
            keyword: keyword,
          );

          // 诊断：每个命中结果的 snippet 内容
          for (final h in hits) {
            final contains = h.contextPreview.toLowerCase().contains(
              keyword.toLowerCase(),
            );
            Logger.module(
              'search',
              '命中 ch${h.chapterIndex} "${h.chapterTitle}" contains=$contains preview="${h.contextPreview.substring(0, h.contextPreview.length.clamp(0, 60))}"',
              tag: tag,
            );
          }

          batchHits.addAll(hits);
        } catch (_) {
          skippedChapters++;
        }
      }

      // 每批搜完立即通知 UI 更新
      if (batchHits.isNotEmpty && !isCancelled()) {
        totalHits += batchHits.length;
        onBatch(batchHits);
      }
    }

    LogHelper.info(
      '完成: $totalHits 个结果, 跳过 $skippedChapters 章, 缓存=$cacheHits, 网络=$networkFetches',
      tag: tag,
    );
    if (!isCancelled()) onDone();
  }

  void _jumpToSearchHit(SearchHit hit) {
    final keyword = _currentSearchKeyword;
    Logger.info(
      '[SearchJump] keyword="$keyword" ch=${hit.chapterIndex} offset=${hit.startOffset} current=$_currentChapterIndex',
      tag: 'Search',
    );

    // 设置当前激活的搜索命中（用于单命中高亮和计数显示）
    _searchSession?.indexOf(hit);
    setState(() {
      _searchHighlightVersion++;
    });

    if (hit.chapterIndex != _currentChapterIndex) {
      // 不同章节：切换章节后用偏移量精确定位
      _saveCurrentPosition();
      setState(() {
        _currentChapterIndex = hit.chapterIndex;
      });
      _loadChapterContent(fromSearch: true).then((_) {
        if (!mounted) return;
        final displayOffset = _displayOffsetForContentOffset(hit.startOffset);
        _navigateToOffset(displayOffset);
        setState(() {
          _searchHighlightVersion++;
        });
      });
    } else {
      // 同章节：用偏移量精确定位到对应页面
      final displayOffset = _displayOffsetForContentOffset(hit.startOffset);
      _navigateToOffset(displayOffset);
      setState(() {
        _searchHighlightVersion++;
      });
    }
  }

  int _displayOffsetForContentOffset(int contentOffset) {
    if (_currentContent.isEmpty || contentOffset <= 0) return 0;

    final safeOffset = contentOffset.clamp(0, _currentContent.length);
    if (_isLocalEpubBook) {
      // EPUB 搜索已经基于分页使用的可见文本计算偏移，直接使用即可。
      return safeOffset.toInt();
    }

    var displayOffset = 0;
    var rawOffset = 0;
    final lines = _currentContent.split('\n');
    for (final line in lines) {
      final lineStart = rawOffset;
      final lineEnd = lineStart + line.length;
      final trimmed = line.trim();

      if (contentOffset <= lineEnd) {
        if (trimmed.isEmpty) return displayOffset;

        final trimStart = line.indexOf(trimmed);
        final trimEnd = trimStart + trimmed.length;
        final offsetInLine = (contentOffset - lineStart)
            .clamp(0, line.length)
            .toInt();
        if (offsetInLine <= trimStart) return displayOffset;
        if (offsetInLine >= trimEnd) return displayOffset + trimmed.length;
        return displayOffset + offsetInLine - trimStart;
      }

      if (trimmed.isNotEmpty) {
        displayOffset += trimmed.length;
      }
      rawOffset = lineEnd + 1;
    }

    return displayOffset;
  }

  void _navigateToOffset(int charOffset) {
    if (_pages.isEmpty) return;

    var targetPage = _pages.length - 1;
    for (var i = 0; i < _pages.length; i++) {
      final start = _pages[i].startOffset;
      final end = i < _pages.length - 1 ? _pages[i + 1].startOffset : 1 << 30;
      if (charOffset >= start && charOffset < end) {
        targetPage = i;
        break;
      }
      if (charOffset < start) {
        targetPage = i;
        break;
      }
    }
    LogHelper.info(
      '[SearchJump] displayOffset=$charOffset targetPage=$targetPage/${_pages.length} currentPage=$_currentPageIndex targetStart=${_pages[targetPage].startOffset}',
      tag: 'Search',
    );
    setState(() {
      _currentPageIndex = targetPage;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showSearchHighlight();
    });
  }

  /// 搜索模式浮层：显示关键词 + 上一个/下一个/退出
  Widget _buildSearchModeBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 60,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 上一个
              GestureDetector(
                onTap: _searchGoPrevious,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  child: const Icon(
                    Icons.keyboard_arrow_up,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ),
              Icon(Icons.search, color: Colors.orange[300], size: 16),
              const SizedBox(width: 4),
              Text(
                _searchSession != null && _searchSession!.totalCount > 0
                    ? '"$_currentSearchKeyword"  ${_searchSession!.counterText}'
                    : '"$_currentSearchKeyword"',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              // 下一个
              GestureDetector(
                onTap: _searchGoNext,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  child: const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 退出搜索模式
              GestureDetector(
                onTap: () {
                  _activeHighlightOverlay?.remove();
                  _activeHighlightOverlay = null;
                  setState(() {
                    _currentSearchKeyword = '';
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.close, color: Colors.white70, size: 14),
                      SizedBox(width: 2),
                      Text(
                        '退出',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _searchGoNext() {
    if (_searchSession == null || _searchSession!.totalCount == 0) return;
    final next = _searchSession!.next();
    if (next != null) {
      _jumpToSearchHit(next);
    } else {
      _showSearchHighlight();
    }
  }

  void _searchGoPrevious() {
    if (_searchSession == null || _searchSession!.totalCount == 0) return;
    final prev = _searchSession!.previous();
    if (prev != null) {
      _jumpToSearchHit(prev);
    } else {}

    _showSearchHighlight();
  }

  void _showSearchHighlight() {
    // 移除之前的高亮提示
    _activeHighlightOverlay?.remove();
    _activeHighlightOverlay = null;

    if (_currentSearchKeyword.isEmpty) return;

    final keyword = _currentSearchKeyword;
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => Positioned(
        bottom: 120,
        left: 40,
        right: 40,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 1.0, end: 0.0),
          duration: const Duration(milliseconds: 2000),
          onEnd: () {
            entry.remove();
            if (_activeHighlightOverlay == entry) {
              _activeHighlightOverlay = null;
            }
          },
          builder: (ctx, opacity, child) {
            return IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: opacity * 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search,
                        color: Colors.white.withValues(alpha: opacity),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '已定位: $keyword',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: opacity),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    _activeHighlightOverlay = entry;
    overlay.insert(entry);
  }

  /// 跳转到书籍详情页
  void _goToBookInfo() {
    _saveCurrentPosition();

    // 传递 bookUrl，让详情页从数据库读取包含阅读进度的完整数据
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            BookInfoPage(bookUrl: widget.book.bookUrl, source: _activeSource),
      ),
    );
  }

  void _showSettingsPanel() {
    _saveCurrentPosition();
    // 保存面板打开时的原始配置，用于判断是否需要重新分页
    final originalConfig = _config;
    ReadConfig? lastPreviewedConfig;
    final configProvider = context.read<ReadConfigProvider>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SettingsPanel(
        config: _config,
        onConfigPreview: (newConfig) {
          if (!mounted) return;
          final oldBackgroundImagePath = _config.backgroundImagePath;
          final needsRepaginate = _requiresRepagination(_config, newConfig);
          setState(() {
            _config = newConfig;
          });
          if (needsRepaginate) {
            _repaginateForPreview();
          }
          if (oldBackgroundImagePath != newConfig.backgroundImagePath) {
            _loadBackgroundImage();
          }
          lastPreviewedConfig = newConfig;
        },
        onConfigSaved: (newConfig) {
          if (!mounted) return;
          // 关闭面板时保存配置
          if (configProvider.useGlobalConfig) {
            configProvider.updateGlobalConfig(newConfig);
          } else {
            // 全局关闭时保存单书配置
            configProvider.updateBookConfig(widget.book.bookUrl, newConfig);
          }

          final needsRepaginate = _requiresRepagination(
            originalConfig,
            newConfig,
          );
          final previewIsCurrent =
              lastPreviewedConfig != null &&
              !_requiresRepagination(lastPreviewedConfig!, newConfig);

          setState(() {
            _config = newConfig;
          });

          if (needsRepaginate && !previewIsCurrent) {
            _saveCurrentPosition(); // 重新分页前保存当前位置
            _repaginateForPreview();
          }

          // 背景图片变化需要重新加载
          if (originalConfig.backgroundImagePath !=
              newConfig.backgroundImagePath) {
            _loadBackgroundImage();
          }

          // 预加载数量变化时重新配置预加载器
          final source = _activeSource;
          if (originalConfig.preloadCount != newConfig.preloadCount &&
              source != null) {
            _preloader.configure(
              source: source,
              book: widget.book,
              cacheDao: _cacheDao,
              preloadCount: newConfig.preloadCount,
              contentLoader: _webServicePreloadLoader(),
              onSourceVariablesStored: _persistSourceVariables,
            );
          }
        },
      ),
    );
  }

  bool _requiresRepagination(ReadConfig oldConfig, ReadConfig newConfig) {
    return oldConfig.fontSize != newConfig.fontSize ||
        oldConfig.lineHeight != newConfig.lineHeight ||
        oldConfig.paragraphSpacing != newConfig.paragraphSpacing ||
        oldConfig.letterSpacing != newConfig.letterSpacing ||
        oldConfig.fontFamily != newConfig.fontFamily ||
        oldConfig.pagePaddingHorizontal != newConfig.pagePaddingHorizontal ||
        oldConfig.pagePaddingVertical != newConfig.pagePaddingVertical ||
        oldConfig.enableJustify != newConfig.enableJustify ||
        oldConfig.enableIndent != newConfig.enableIndent ||
        oldConfig.enableTextStyles != newConfig.enableTextStyles ||
        oldConfig.fontBold != newConfig.fontBold ||
        oldConfig.fontItalic != newConfig.fontItalic;
  }
}

class _SettingsPanel extends StatefulWidget {
  final ReadConfig config;
  final Function(ReadConfig) onConfigPreview;
  final Function(ReadConfig)? onConfigSaved;

  const _SettingsPanel({
    required this.config,
    required this.onConfigPreview,
    this.onConfigSaved,
  });

  @override
  State<_SettingsPanel> createState() => _SettingsPanelState();
}

class _ReaderSettingsScrollBehavior extends MaterialScrollBehavior {
  const _ReaderSettingsScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class _SettingsPanelState extends State<_SettingsPanel> {
  late double _fontSize;
  late double _lineHeight;
  late bool _rememberPosition;
  late double _paragraphSpacing;
  late double _letterSpacing;
  late bool _enableJustify;
  late bool _enableIndent;
  late double _pagePaddingHorizontal;
  late double _pagePaddingVertical;
  late Color _backgroundColor;
  late Color _textColor;
  late String? _backgroundImagePath;
  late double _backgroundImageOpacity;
  late PageFlipStyle _flipStyle;
  late ProgressDisplay _progressDisplay;
  late bool _enableTextStyles;
  late bool _fontBold;
  late bool _fontItalic;
  late int _preloadCount;
  Timer? _previewDebounceTimer;
  ReadConfig? _pendingPreviewConfig;
  bool _didSyncInitialImagePreset = false;

  static const Duration _previewDebounceDuration = Duration(milliseconds: 140);

  @override
  void initState() {
    super.initState();
    _fontSize = widget.config.fontSize;
    _lineHeight = widget.config.lineHeight;
    _rememberPosition = widget.config.rememberPosition;
    _paragraphSpacing = widget.config.paragraphSpacing;
    _letterSpacing = widget.config.letterSpacing;
    _enableJustify = widget.config.enableJustify;
    _enableIndent = widget.config.enableIndent;
    _pagePaddingHorizontal = widget.config.pagePaddingHorizontal;
    _pagePaddingVertical = widget.config.pagePaddingVertical;
    _backgroundColor = widget.config.backgroundColor;
    _textColor = widget.config.textColor;
    _backgroundImagePath = widget.config.backgroundImagePath;
    _backgroundImageOpacity = widget.config.effectiveBackgroundImageOpacity;
    _flipStyle = widget.config.flipStyle;
    _progressDisplay = widget.config.progressDisplay;
    _enableTextStyles = widget.config.enableTextStyles;
    _fontBold = widget.config.fontBold;
    _fontItalic = widget.config.fontItalic;
    _preloadCount = widget.config.preloadCount;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didSyncInitialImagePreset) return;
    _didSyncInitialImagePreset = true;
    final path = _backgroundImagePath;
    if (path != null && path.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ReadConfigProvider>().addBackgroundImagePreset(path);
      });
    }
  }

  @override
  void dispose() {
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = null;
    _pendingPreviewConfig = null;
    final config = _buildConfig();
    final onConfigSaved = widget.onConfigSaved;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onConfigSaved?.call(config);
    });
    super.dispose();
  }

  ReadConfig _buildConfig() {
    return widget.config.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      letterSpacing: _letterSpacing,
      enableJustify: _enableJustify,
      enableIndent: _enableIndent,
      backgroundColor: _backgroundColor,
      textColor: _textColor,
      backgroundImagePath: _backgroundImagePath,
      backgroundImageOpacity: _normalizedBackgroundImageOpacity(),
      pagePaddingHorizontal: _pagePaddingHorizontal,
      pagePaddingVertical: _pagePaddingVertical,
      rememberPosition: _rememberPosition,
      flipStyle: _flipStyle,
      progressDisplay: _progressDisplay,
      enableTextStyles: _enableTextStyles,
      fontBold: _fontBold,
      fontItalic: _fontItalic,
      preloadCount: _preloadCount,
    );
  }

  double _normalizedBackgroundImageOpacity() {
    final max = _backgroundImagePath == null
        ? 1.0
        : _backgroundColor == Colors.transparent
        ? 1.0
        : ReaderDefaults.backgroundImageMaxReadableOpacity;
    return _backgroundImageOpacity.clamp(0.0, max).toDouble();
  }

  void _setBackgroundColor(Color color) {
    _backgroundColor = color;
    if (color == Colors.transparent && _backgroundImagePath != null) {
      _backgroundImageOpacity = 1.0;
    } else if (_backgroundImagePath != null &&
        _backgroundImageOpacity >
            ReaderDefaults.backgroundImageMaxReadableOpacity) {
      _backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity;
    }
  }

  void _setBackgroundImagePath(String? path) {
    _backgroundImagePath = path;
    if (path != null && _backgroundColor == Colors.transparent) {
      _backgroundImageOpacity = 1.0;
    } else if (path != null &&
        _backgroundImageOpacity >
            ReaderDefaults.backgroundImageMaxReadableOpacity) {
      _backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity;
    }
  }

  void _notifyPreview({bool debounce = false}) {
    final config = _buildConfig();
    if (!debounce) {
      _previewDebounceTimer?.cancel();
      _previewDebounceTimer = null;
      _pendingPreviewConfig = null;
      widget.onConfigPreview(config);
      return;
    }

    _pendingPreviewConfig = config;
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = Timer(_previewDebounceDuration, () {
      final pendingConfig = _pendingPreviewConfig;
      _previewDebounceTimer = null;
      _pendingPreviewConfig = null;
      if (!mounted || pendingConfig == null) return;
      widget.onConfigPreview(pendingConfig);
    });
  }

  void _applyThemePreset(ReadThemePreset preset) {
    final themed = preset.applyTo(_buildConfig());
    setState(() {
      _fontSize = themed.fontSize;
      _lineHeight = themed.lineHeight;
      _paragraphSpacing = themed.paragraphSpacing;
      _letterSpacing = themed.letterSpacing;
      _backgroundColor = themed.backgroundColor;
      _textColor = themed.textColor;
      _pagePaddingHorizontal = themed.pagePaddingHorizontal;
      _pagePaddingVertical = themed.pagePaddingVertical;
      _enableJustify = themed.enableJustify;
      _enableIndent = themed.enableIndent;
      _fontBold = themed.fontBold;
      _fontItalic = themed.fontItalic;
      if (_backgroundImagePath != null &&
          _backgroundImageOpacity >
              ReaderDefaults.backgroundImageMaxReadableOpacity) {
        _backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity;
      }
    });
    _notifyPreview();
  }

  Future<void> _pickBackgroundImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'webp'],
    );
    final path = result?.files.single.path;
    if (!mounted || path == null || path.trim().isEmpty) return;
    await context.read<ReadConfigProvider>().addBackgroundImagePreset(path);
    if (!mounted) return;
    setState(() => _setBackgroundImagePath(path));
    _notifyPreview();
  }

  Widget _buildHorizontalScroller({required Widget child}) {
    return ScrollConfiguration(
      behavior: const _ReaderSettingsScrollBehavior(),
      child: child,
    );
  }

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSettingGroup(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    String Function(double value)? display,
    bool debouncePreview = true,
  }) {
    final text = display?.call(value) ?? value.toStringAsFixed(1);
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(label, style: const TextStyle(fontSize: 13)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: text,
            onChanged: (v) {
              onChanged(v);
              _notifyPreview(debounce: debouncePreview);
            },
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, color: Colors.grey[700]),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchRow({
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontSize: 13)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(fontSize: 12)),
        value: value,
        onChanged: (v) {
          onChanged(v);
          _notifyPreview();
        },
      ),
    );
  }

  Widget _buildThemePresetStrip(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 82,
      child: _buildHorizontalScroller(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: ReadThemePreset.presets.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            final preset = ReadThemePreset.presets[index];
            final isSelected =
                _backgroundColor == preset.backgroundColor &&
                _textColor == preset.textColor;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _applyThemePreset(preset),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 76,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.blue[50] : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? primary : Colors.grey.shade300,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Container(
                            width: 42,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: preset.backgroundColor,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              '阅',
                              style: TextStyle(
                                color: preset.textColor,
                                fontSize: 15,
                                height: 1,
                                fontWeight: preset.fontBold
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 18,
                        child: Center(
                          child: Text(
                            preset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1,
                              color: isSelected ? primary : null,
                              fontWeight: isSelected ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildColorStrip(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final colors = <Color, String>{
      Colors.transparent: '无色',
      ReaderColors.beige: '米黄',
      ReaderColors.white: '纯白',
      ReaderColors.lightGreen: '浅绿',
      ReaderColors.lightBlue: '浅蓝',
      ReaderColors.lightOrange: '浅橙',
      ReaderColors.lightPurple: '浅紫',
      const Color(0xFFF6EEDC): '纸张',
      const Color(0xFF1F2329): '深色',
    };

    return SizedBox(
      height: 64,
      child: _buildHorizontalScroller(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: colors.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            final entry = colors.entries.elementAt(index);
            final selected = _backgroundColor == entry.key;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() => _setBackgroundColor(entry.key));
                _notifyPreview();
              },
              child: Container(
                width: 58,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected ? primary : Colors.grey.shade300,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: entry.key == Colors.transparent
                          ? Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Icon(
                                Icons.block,
                                size: 18,
                                color: Colors.grey[600],
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                color: entry.key,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackgroundImageStrip(BuildContext context) {
    final provider = context.watch<ReadConfigProvider>();
    final primary = Theme.of(context).colorScheme.primary;
    final imagePaths = <String>[];
    final currentPath = _backgroundImagePath;
    if (currentPath != null && currentPath.trim().isNotEmpty) {
      imagePaths.add(currentPath);
    }
    for (final path in provider.backgroundImagePresets) {
      if (!imagePaths.contains(path)) imagePaths.add(path);
    }

    return SizedBox(
      height: 96,
      child: _buildHorizontalScroller(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: imagePaths.length + 2,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            if (index == 0) {
              return _buildBackgroundImageTile(
                label: '无图',
                selected: _backgroundImagePath == null,
                borderColor: primary,
                child: Icon(Icons.block, color: Colors.grey[600]),
                onTap: () {
                  setState(() => _setBackgroundImagePath(null));
                  _notifyPreview();
                },
              );
            }

            if (index == imagePaths.length + 1) {
              return _buildBackgroundImageTile(
                label: '添加',
                selected: false,
                borderColor: primary,
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  color: Colors.grey[700],
                ),
                onTap: _pickBackgroundImage,
              );
            }

            final path = imagePaths[index - 1];
            final selected = _backgroundImagePath == path;
            return _buildBackgroundImageTile(
              label: _fileLabel(path),
              selected: selected,
              borderColor: primary,
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.broken_image_outlined, color: Colors.grey[600]),
              ),
              onTap: () async {
                await context
                    .read<ReadConfigProvider>()
                    .addBackgroundImagePreset(path);
                if (!mounted) return;
                setState(() => _setBackgroundImagePath(path));
                _notifyPreview();
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackgroundImageTile({
    required String label,
    required bool selected,
    required Color borderColor,
    required Widget child,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 72,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: selected ? Colors.blue[50] : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? borderColor : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: double.infinity,
                  color: _backgroundColor,
                  alignment: Alignment.center,
                  child: child,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  String _fileLabel(String path) {
    final segments = Uri.file(path).pathSegments;
    if (segments.isEmpty) return '图片';
    return segments.last;
  }

  Widget _buildThemeTab(BuildContext context) {
    return _buildTabScroller(
      children: [
        _buildSectionTitle('样式预设', subtitle: '点击后立即预览'),
        _buildThemePresetStrip(context),
        const SizedBox(height: 14),
        _buildSectionTitle('背景颜色', subtitle: '图片背景也会叠加底色'),
        _buildColorStrip(context),
        const SizedBox(height: 14),
        _buildSectionTitle('背景图片', subtitle: '可保存多个图片预设'),
        _buildBackgroundImageStrip(context),
        if (_backgroundImagePath != null) ...[
          const SizedBox(height: 12),
          _buildSettingGroup([
            PercentageSliderRow(
              label: '图片透明',
              value: _backgroundImageOpacity,
              min: 0.25,
              max: _backgroundColor == Colors.transparent
                  ? 1.0
                  : ReaderDefaults.backgroundImageMaxReadableOpacity,
              inputKey: const ValueKey('backgroundImageOpacityInput'),
              onChanged: (value) {
                setState(() => _backgroundImageOpacity = value);
                _notifyPreview(debounce: false);
              },
            ),
          ]),
        ],
      ],
    );
  }

  Widget _buildTypographyTab() {
    return _buildTabScroller(
      children: [
        _buildSettingGroup([
          _buildSliderRow(
            label: '字号',
            value: _fontSize,
            min: AppFontSize.readerMin,
            max: AppFontSize.readerMax,
            divisions: 20,
            display: (v) => v.round().toString(),
            onChanged: (v) => setState(() => _fontSize = v),
          ),
          _buildSliderRow(
            label: '行距',
            value: _lineHeight,
            min: 1.0,
            max: 3.0,
            divisions: 20,
            onChanged: (v) => setState(() => _lineHeight = v),
          ),
          _buildSliderRow(
            label: '段距',
            value: _paragraphSpacing,
            min: 0,
            max: 2.0,
            divisions: 20,
            onChanged: (v) => setState(() => _paragraphSpacing = v),
          ),
          _buildSliderRow(
            label: '字距',
            value: _letterSpacing,
            min: -0.5,
            max: 2.0,
            divisions: 25,
            onChanged: (v) => setState(() => _letterSpacing = v),
          ),
        ]),
        _buildSettingGroup([
          _buildSliderRow(
            label: '水平边距',
            value: _pagePaddingHorizontal,
            min: 5,
            max: 60,
            divisions: 11,
            display: (v) => v.round().toString(),
            onChanged: (v) => setState(() => _pagePaddingHorizontal = v),
          ),
          _buildSliderRow(
            label: '垂直边距',
            value: _pagePaddingVertical,
            min: 10,
            max: 100,
            divisions: 9,
            display: (v) => v.round().toString(),
            onChanged: (v) => setState(() => _pagePaddingVertical = v),
          ),
        ]),
        _buildSettingGroup([
          _buildSwitchRow(
            label: '首行缩进',
            value: _enableIndent,
            onChanged: (v) => setState(() => _enableIndent = v),
          ),
          _buildSwitchRow(
            label: '两端对齐',
            value: _enableJustify,
            onChanged: (v) => setState(() => _enableJustify = v),
          ),
          _buildSwitchRow(
            label: '保留字体样式',
            value: _enableTextStyles,
            onChanged: (v) => setState(() => _enableTextStyles = v),
          ),
          _buildSwitchRow(
            label: '粗体',
            value: _fontBold,
            onChanged: (v) => setState(() => _fontBold = v),
          ),
          _buildSwitchRow(
            label: '斜体',
            value: _fontItalic,
            onChanged: (v) => setState(() => _fontItalic = v),
          ),
        ]),
      ],
    );
  }

  Widget _buildBehaviorTab(BuildContext context) {
    return _buildTabScroller(
      children: [
        _buildSettingGroup([
          _buildSwitchRow(
            label: '记住阅读位置',
            value: _rememberPosition,
            onChanged: (v) => setState(() => _rememberPosition = v),
          ),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('使用全局配置', style: TextStyle(fontSize: 13)),
              subtitle: const Text(
                '关闭后保存为当前书籍配置',
                style: TextStyle(fontSize: 12),
              ),
              value: context.watch<ReadConfigProvider>().useGlobalConfig,
              onChanged: (_) {
                context.read<ReadConfigProvider>().toggleUseGlobalConfig();
              },
            ),
          ),
          _buildSliderRow(
            label: '预加载',
            value: _preloadCount.toDouble(),
            min: 0,
            max: 10,
            divisions: 10,
            display: (v) => '${v.round()}章',
            onChanged: (v) => setState(() => _preloadCount = v.round()),
          ),
        ]),
        _buildSettingGroup([
          _buildChoiceRow<ProgressDisplay>(
            label: '进度显示',
            value: _progressDisplay,
            values: const {
              ProgressDisplay.pageNumber: '页码',
              ProgressDisplay.percentage: '百分比',
            },
            onChanged: (v) => setState(() => _progressDisplay = v),
          ),
          const SizedBox(height: 10),
          _buildChoiceRow<PageFlipStyle>(
            label: '翻页动画',
            value: _flipStyle,
            values: const {
              PageFlipStyle.cover: '覆盖',
              PageFlipStyle.slide: '滑动',
              PageFlipStyle.simulation: '仿真',
              PageFlipStyle.scroll: '滚动',
              PageFlipStyle.none: '无',
            },
            onChanged: (v) => setState(() => _flipStyle = v),
          ),
        ]),
      ],
    );
  }

  Widget _buildChoiceRow<T>({
    required String label,
    required T value,
    required Map<T, String> values,
    required ValueChanged<T> onChanged,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: values.entries.map((entry) {
            final selected = value == entry.key;
            return ChoiceChip(
              label: Text(entry.value),
              selected: selected,
              selectedColor: Colors.blue[50],
              labelStyle: TextStyle(
                color: selected ? primary : null,
                fontWeight: selected ? FontWeight.w600 : null,
              ),
              onSelected: (_) {
                onChanged(entry.key);
                _notifyPreview();
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTabScroller({required List<Widget> children}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    return Container(
      height: maxHeight,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: Material(
        color: const Color(0xFFF7F9FC),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: DefaultTabController(
          length: 3,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '阅读设置',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const TabBar(
                tabs: [
                  Tab(text: '主题'),
                  Tab(text: '排版'),
                  Tab(text: '更多'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildThemeTab(context),
                    _buildTypographyTab(),
                    _buildBehaviorTab(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
