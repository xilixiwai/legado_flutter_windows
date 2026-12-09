import '../../utils/close_diagnostics.dart';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:window_manager/window_manager.dart';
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
import '../../model/local_book/epub_open_worker.dart';
import '../../model/local_book/epub_content_marker.dart';
import '../../utils/path_utils.dart';
import '../../config/app_constants.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';
import 'provider/chapter_provider.dart' as page;
import 'page_entities/text_page.dart';
import 'page_entities/read_config.dart';
import 'page_entities/page_flip_style.dart';
import 'painter/text_page_painter.dart';
import 'read_view.dart';
import 'reader_background_image.dart';
import 'book_toc_rule_page.dart';
import 'reading_session_controller.dart';
import 'chapter_word_count_controller.dart';
import 'bookmark_controller.dart';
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
import '../../model/progress_write_queue.dart';
import '../../model/book_content.dart';
import '../../model/web_service_book_binding.dart';
import '../../model/web_service_reader_service.dart';
import '../../model/web_service_progress_sync_controller.dart';
import '../../loader/web_view_loader.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../model/content_processor.dart';
import '../../model/text_search_service.dart';
import '../../utils/source_variable_utils.dart';
import '../../utils/window_utils.dart';
import 'tts_control_bar.dart';
import 'tts_settings_dialog.dart';
import 'tts_page_tracker.dart';
import 'full_screen_session.dart';
import 'lyrics_overlay.dart';
import 'widgets/reader_chrome.dart';
import '../source/book_source_login_page.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import '../theme/moon_reader_window_scope.dart';
import '../theme/app_background.dart';

part 'reader_settings_moon.dart';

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
          isFallback: o.isFallback,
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

class _EpubPreviewState {
  final int revision;
  final int buildGeneration;
  final int chapterIndex;
  final int chapterLoadGeneration;
  final bool restoredPageWasClamped;
  int? requestedOffset;

  _EpubPreviewState({
    required this.revision,
    required this.buildGeneration,
    required this.chapterIndex,
    required this.chapterLoadGeneration,
    required this.restoredPageWasClamped,
  });
}

/// 同书后台构建的运行句柄（key=bookUrl）。
///
/// 用于治理"快速关开同一本书出现双 worker 整书构建"的重复峰值：新页面
/// spawn 前发现同书构建仍在进行，先发 `['cancel']` 协作取消（worker 在
/// 章节边界清理退出），超时 kill 兜底；旧 done future 唤醒等待者后才
/// 接管注册表。
///
/// 句柄在 spawn 前同步注册（防 spawn 等待窗口内同书第二个页面看不到
/// 旧句柄而并发 spawn），因此 [isolate] 在 spawn 完成前为 null；此时
/// kill 兜底为空操作，等待方仍由 doneCompleter 的完成/失败路径唤醒。
class _EpubBuildHandle {
  /// spawn 完成前为 null（句柄先于 spawn 同步注册），完成后回填；
  /// kill 兜底对 null 为空操作，等待方由 doneCompleter 唤醒。
  Isolate? isolate;
  final Completer<void> doneCompleter;

  /// worker 控制端口（replyPort 首条消息送达后由旧页面回填）；
  /// 取消请求在端口就绪前到达时只能走超时兜底。
  SendPort? controlPort;

  _EpubBuildHandle({required this.doneCompleter});
}

// args: filePath, projectRoot, privateStorage.
// EPUB 打开 worker 失败后的一次性整书回退构建：在独立 isolate 完成
// `EpubParser.parse`（含缓存提交），主 isolate 只等待结果，不做全书转换。
Future<void> _epubFullBuildInIsolate(List<Object?> args) async {
  PathUtils.init(projectRoot: args[1] as String);
  PathUtils.usePrivateStorage(args[2] as bool);
  final filePath = args[0] as String;
  await EpubParser().parse(File(filePath));
}

// args: bookUrl, extraPatterns, projectRoot, privateStorage.
Future<_QuickInitResult> _quickInitInIsolate(List<Object?> args) async {
  PathUtils.init(projectRoot: args[2] as String);
  PathUtils.usePrivateStorage(args[3] as bool);
  TextEncodingDecode.resetErrorFlags();
  final bookUrl = args[0] as String;
  final extraPatterns = (args[1] as List<dynamic>).cast<String>();
  final filePath = bookUrl.replaceFirst(AppConstants.localScheme, '');
  final file = File(filePath);

  final fileSize = await file.length();

  final sampleRaf = await file.open(mode: FileMode.read);
  List<int> sampleBytes;
  try {
    // 64KB 采样：GBK 等双字节编码的文件可能以较长 ASCII 头开始，
    // 采样过短会让编码判定缺少证据（与 TxtParser.fullScanChapters 一致）。
    sampleBytes = await sampleRaf.read(fileSize < 65536 ? fileSize : 65536);
  } finally {
    await sampleRaf.close();
  }
  final encoding = TxtParser.detectEncoding(sampleBytes);

  final firstChapter = await TxtParser.quickScanFirstChapter(
    filePath,
    extraPatterns: extraPatterns,
  );
  // 与 fullScan 的结构整理保持一致：
  // - 找不到任何章节标记 → 同样走等长兜底（带 isFallback 标记），
  //   首开与重扫结果一致，不再出现"首开 1 章、重扫 1847 段"的落差；
  // - 首章超大（>1.5MB）→ 按同一套换行拆分规则拆成续段，
  //   避免首开时用整章分页造成秒级卡顿。
  List<ChapterOffset> offsets;
  if (firstChapter != null) {
    offsets = await TxtParser.splitOversizeChapters(filePath, [
      firstChapter,
    ], encoding);
  } else {
    offsets = await TxtParser.splitByFixedLengthForFile(filePath, encoding);
    LogHelper.warning(
      '[TxtParser] quickInit 未找到章节标记，按等长切分临时目录（fileSize=$fileSize）',
    );
  }

  // 只读取 100KB，防止大文件导致 isolate 内存崩溃
  const maxBytes = 102400; // 100KB
  final first = offsets.first;
  final content = await TxtParser.readChapterContent(
    filePath,
    ChapterOffset(
      title: first.title,
      startByte: first.startByte,
      endByte: first.startByte + maxBytes < first.endByte
          ? first.startByte + maxBytes
          : first.endByte,
    ),
    encoding: encoding,
  );

  return _QuickInitResult(
    offsets
        .map(
          (o) => ChapterInfo(
            title: o.title,
            startByte: o.startByte,
            endByte: o.endByte,
            isVolume: o.isVolume,
            level: o.level,
            parentId: o.parentId,
            isFallback: o.isFallback,
          ),
        )
        .toList(),
    content,
    encoding,
  );
}

/// The last committed presentation owns its identity and image references while
/// loading. Exit saves its displayed position rather than the pending target.
class _ReaderDisplaySnapshot {
  final List<TextPage> pages;
  final int chapterIndex;
  final int pageIndex;
  final int? remoteChapterIndex;
  final int? remoteCharOffset;
  final String? remoteChapterTitle;
  final ReadConfig displayConfig;
  final ReadView view;

  const _ReaderDisplaySnapshot({
    required this.pages,
    required this.chapterIndex,
    required this.pageIndex,
    required this.remoteChapterIndex,
    required this.remoteCharOffset,
    required this.remoteChapterTitle,
    required this.displayConfig,
    required this.view,
  });
}

class _WebServiceCharacterRestore {
  const _WebServiceCharacterRestore({
    required this.binding,
    required this.progress,
    required this.displayChapterIndex,
    required this.consumePending,
    required this.applyOffset,
  });

  final WebServiceBookBinding binding;
  final WebServiceBookProgress progress;
  final int displayChapterIndex;
  final bool consumePending;
  final bool applyOffset;
}

class ReadPage extends StatefulWidget {
  final Book book;
  final BookSource? source;
  final int initialChapterIndex;
  final bool useIsolate;
  @visibleForTesting
  final Future<void> Function()? beforeEpubPreviewCompletionForTesting;
  @visibleForTesting
  final ReadingSessionController? sessionForTesting;
  @visibleForTesting
  final Future<void> Function(int chapterIndex)?
  beforeChapterContentLoadForTesting;

  const ReadPage({
    super.key,
    required this.book,
    this.source,
    this.initialChapterIndex = 0,
    this.useIsolate = true,
    this.beforeEpubPreviewCompletionForTesting,
    this.sessionForTesting,
    this.beforeChapterContentLoadForTesting,
  });

  @override
  State<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends State<ReadPage>
    with WidgetsBindingObserver, WindowListener {
  late ReadConfig _config;
  ReadConfig? _displaySource, _displayConfig;
  bool? _displayLightScene;
  String? _displaySceneImage;

  ReadConfig _moonDisplayConfig() {
    final lightScene = MoonSceneScope.needsTextBackingOf(context);
    final background = _readConfigProvider.appBackground;
    final sceneImage =
        background.userImagePath ??
        _readConfigProvider.appBackgroundCatalog
            .background(background.backgroundId)
            .asset;
    if (!identical(_displaySource, _config) ||
        _displayLightScene != lightScene ||
        _displaySceneImage != sceneImage) {
      _displaySource = _config;
      _displayLightScene = lightScene;
      _displaySceneImage = sceneImage;
      _displayConfig = moonReaderDisplayConfig(
        _config,
        sceneImage: sceneImage,
        lightScene: lightScene,
      );
    }
    return _displayConfig!;
  }

  late page.PageProvider _pageProvider;
  late LocalBookReaderService _readerService;
  late AppDatabase _db; // 保存引用，dispose 中不能用 context.read
  late BookshelfProvider _bookshelfProvider; // 同上
  late TtsProvider _ttsProvider;
  late ReadConfigProvider _readConfigProvider;
  final FocusNode _focusNode = FocusNode();
  final ValueNotifier<SimulationTurnRequest?> _simulationTurnRequests =
      ValueNotifier(null);
  final ValueNotifier<int> _readerTurnInvalidations = ValueNotifier(0);
  int _simulationTurnSerial = 0;
  final ChapterPreloader _preloader = ChapterPreloader();
  CacheDao? _cacheDao;
  BookSource? _runtimeSource;
  WebServiceBookBinding? _webServiceBinding;
  bool _webServiceDirectoryReady = false;
  bool _webServiceVisibleContentReady = false;
  String? _webServiceServer;
  WebServiceReaderService? _webServiceReader;
  WebServiceProgressSyncController? _webServiceProgressSync;
  WebServiceProgressSyncRegistration? _webServiceProgressRegistration;
  _WebServiceCharacterRestore? _pendingWebServiceRestore;
  int _webServiceRestoreGeneration = 0;
  bool _webServiceRemoteProbeCompleted = false;
  bool _webServiceInitialRestoreActive = false;
  bool _webServiceUserNavigated = false;
  bool _allowReaderPop = false;
  bool _exitReaderInProgress = false;
  int _lastPreloadIndex = -1; // 上次触发预加载的章节索引，避免重复触发

  // ═══ EPUB 阶段化打开构建（worker isolate）═══
  //   首开时 worker 先转换目标章供首屏显示，再在后台按 spine 顺序完成整书
  //   转换与缓存提交。构建期间读章经 worker 按需取文本；完成后统一刷新
  //   正式章节目录。退出阅读页不打断 worker（让它完成缓存提交后自退），
  //   消息监听持续到构建结束才关闭。
  Isolate? _epubBuildIsolate;
  ReceivePort? _epubBuildPort;
  SendPort? _epubWorkerControlPort;
  Completer<void>? _epubBuildDoneCompleter;
  Future<void>? _epubBuildDone;
  final Map<int, Completer<String>> _epubChapterRequests = {};
  bool _epubBuildActive = false;
  int _epubBuildGeneration = 0;
  int _completedEpubBuildGeneration = -1;
  int _epubPreviewRevision = 0;
  _EpubPreviewState? _activeEpubPreview;

  /// 由 `_startEpubOpenWorker` 注入的会话收尾（注销注册表、结束 done
  /// future、清理端口），供完成/失败处理器调用。
  void Function()? _epubBuildFinish;

  /// 同书后台构建注册表：key=bookUrl。仅治理同一本书的双构建；不同书
  /// 的并行构建是"快速关开"的既有设计，不在本治理范围。
  static final Map<String, _EpubBuildHandle> _activeEpubBuilds = {};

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
  // 目录里的章节字数，见 chapter_word_count_controller.dart
  late final ChapterWordCountController _wordCounts;
  Future<void>? _wordCountPreload;
  int _wordCountPreloadGeneration = 0;

  /// 获取有效章节数量（在线书源优先）
  int get _chapterCount => _onlineChapters?.length ?? _chapters.length;

  BookmarkChapterLookup? _bookmarkChapterLookup;
  Object? _bookmarkDirectory;
  List<ReplaceRule> _bookmarkTitleRules = const [];

  String _chapterUrl(int index) => _onlineChapters != null
      ? _onlineChapters![index].url
      : '${widget.book.bookUrl}#chapter=$index';

  BookmarkChapterLookup get _bookmarkLookup {
    final directory = _onlineChapters ?? _chapters;
    final rules = context.read<ReplaceRuleProvider>().allEnabledRules;
    // Provider返回新List，但规则实体不可变。逐对象比较，避免同id编辑漏失效。
    final sameRules =
        rules.length == _bookmarkTitleRules.length &&
        Iterable<int>.generate(
          rules.length,
        ).every((i) => identical(rules[i], _bookmarkTitleRules[i]));
    if (_bookmarkChapterLookup == null ||
        !identical(directory, _bookmarkDirectory) ||
        !sameRules) {
      _bookmarkDirectory = directory;
      _bookmarkTitleRules = rules;
      _bookmarkChapterLookup = BookmarkChapterLookup(widget.book.bookUrl, [
        for (var i = 0; i < _chapterCount; i++)
          BookmarkChapterIdentity(
            url: _chapterUrl(i),
            rawName: _rawChapterTitle(i),
            displayName: _chapterTitle(i),
            isVolume: _onlineChapters != null
                ? _onlineChapters![i].isVolume
                : _chapters[i].isVolume,
          ),
      ]);
    }
    return _bookmarkChapterLookup!;
  }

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
    _bookmarkChapterLookup = null;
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
  late int _restoredChapterIndex;
  late int _restoredChapterPos;
  late int _restoredChapterTime;
  String? _restoredChapterTitle;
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
  final Map<String, Set<String>> _boundaryPreviewImagePaths = {};
  bool _previewTrimScheduled = false;
  int _boundaryPreviewGeneration = 0;
  bool _isChapterTransitioning = false;
  // 书签，见 bookmark_controller.dart
  final BookmarkController _bookmarkCtl = BookmarkController();
  bool _showNavigationPanel = false;
  final _readerForegroundKey = GlobalKey();
  GlobalKey? _settingsOverlayKey;
  Rect? _settingsOverlayRect;
  final GlobalKey<State<ReaderDrawer>> _drawerKey =
      GlobalKey<State<ReaderDrawer>>();
  int _navInitialTab = 0;
  String _navSearchKeyword = '';
  String _currentSearchKeyword = '';
  SearchSession? _searchSession; // 搜索会话（集中管理搜索状态）
  OverlayEntry? _activeHighlightOverlay;
  int _searchHighlightVersion = 0;
  int _searchJumpRequest = 0;
  final ValueNotifier<String?> _epubLinkHighlight = ValueNotifier(null);
  Timer? _epubLinkHighlightTimer;
  int _epubLinkRequest = 0;

  /// 朗读位置 → 页码的换算与缓存。见 `tts_page_tracker.dart`。
  final TtsPageTracker _ttsTracker = TtsPageTracker();

  /// F11 全屏。还原挂在 `dispose` 里的 `close()` 上，见 `full_screen_session.dart`。
  final FullScreenSession _fullScreen = FullScreenSession();

  /// 纯界面状态，留在页面里：控制条显不显示只有 build 和几处 setState 关心。
  bool _showTtsControlBar = false;

  /// 已经提示过的朗读失败序号，避免同一次失败反复弹提示。
  int _shownTtsFailureSerial = 0;
  ui.Image? _bgImage;
  int _backgroundImageLoadGeneration = 0;
  String? _loadedBackgroundImagePath;
  String? _loadingBackgroundImagePath;
  Future<void>? _backgroundImageLoadTask;
  _ReaderDisplaySnapshot? _chapterDisplaySnapshot;
  String? _chapterLoadError;
  int _chapterNavigationGeneration = 0;
  final Set<ui.Image> _retiredReaderImages = Set<ui.Image>.identity();
  bool _readerImageReleaseScheduled = false;
  bool _readerImagesDisposed = false;
  final Map<String, ui.Image> _epubInlineImages = {};
  int _epubImageLoadGeneration = 0;

  // 阅读会话追踪，见 reading_session_controller.dart
  late final ReadingSessionController _session;
  bool _sessionPageScheduled = false;
  bool _appResumed = true;
  bool _windowFocused = true;
  bool _windowMinimized = false;
  bool _sessionEffectiveActive = false;
  int _windowActivityRevision = 0;
  String? _statsContentSource;
  String _statsDisplayText = '';
  int _chapterLoadGeneration = 0;

  // 规则切换状态
  bool _isProcessingRules = false;
  // 仅供目录数量行显示；编码切换沿用原有扫描和保存流程。
  bool _isEncodingTocScanning = false;
  bool _encodingCommitInFlight = false;
  String _processingMessage = '';

  @override
  void initState() {
    super.initState();
    _session = widget.sessionForTesting ?? ReadingSessionController();
    _config = const ReadConfig();
    _wordCounts = ChapterWordCountController(
      onUpdated: () {
        if (mounted) setState(() {});
      },
    );

    // 加载正文前再从持久化存储确定恢复来源，暂用调用方进度。
    _restoredChapterIndex = widget.book.durChapterIndex;
    _restoredChapterPos = widget.book.durChapterPos;
    _restoredChapterTime = widget.book.durChapterTime;
    _restoredChapterTitle = widget.book.durChapterTitle;
    _currentChapterIndex = widget.initialChapterIndex > 0
        ? widget.initialChapterIndex
        : (_restoredChapterIndex < 0 ? 0 : _restoredChapterIndex);

    _currentCharset = widget.book.charset;
    // 保存 Provider 引用，dispose 中不能使用 context.read
    _db = context.read<AppDatabase>();
    _readerService = LocalBookReaderService(_db);
    _bookshelfProvider = context.read<BookshelfProvider>();
    _ttsProvider = context.read<TtsProvider>();
    WidgetsBinding.instance.addObserver(this);
    _appResumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (Platform.isWindows) {
      windowManager.addListener(this);
      unawaited(_readInitialWindowActivity());
    }
    _updateSessionActivity();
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

  Future<void> _readInitialWindowActivity() async {
    final revision = _windowActivityRevision;
    try {
      final states = await Future.wait([
        windowManager.isFocused(),
        windowManager.isMinimized(),
      ]);
      if (!mounted || revision != _windowActivityRevision) return;
      _windowFocused = states[0];
      _windowMinimized = states[1];
      _updateSessionActivity();
    } catch (error) {
      // 非 Windows 测试宿主可能没有原生插件，生命周期事件仍然有效。
      LogHelper.debug('[ReadingSession] 无法读取初始窗口状态: $error');
    }
  }

  void _updateSessionActivity() {
    final foreground = _appResumed && _windowFocused && !_windowMinimized;
    final ttsPlaying = _ttsProvider.isPlaying;
    final effectiveActive = foreground || ttsPlaying;
    final resumed = effectiveActive && !_sessionEffectiveActive;
    _sessionEffectiveActive = effectiveActive;
    _session.setActivity(foreground: foreground, ttsPlaying: ttsPlaying);
    // 后台加载的首屏可能尚未计字；TTS在同页开始时也应补采集。
    if (resumed) _countPageWords();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _updateSessionActivity();
    if (_appResumed) _countPageWords();
  }

  @override
  void onWindowBlur() {
    _windowActivityRevision++;
    _windowFocused = false;
    _updateSessionActivity();
  }

  @override
  void onWindowFocus() {
    _windowActivityRevision++;
    _windowFocused = true;
    _updateSessionActivity();
    _countPageWords();
  }

  @override
  void onWindowMinimize() {
    _windowActivityRevision++;
    _windowMinimized = true;
    _updateSessionActivity();
  }

  @override
  void onWindowRestore() {
    _windowActivityRevision++;
    _windowMinimized = false;
    _updateSessionActivity();
    _countPageWords();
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
    WidgetsBinding.instance.removeObserver(this);
    if (Platform.isWindows) windowManager.removeListener(this);
    _epubLinkRequest++;
    _epubLinkHighlightTimer?.cancel();
    _epubLinkHighlight.dispose();
    _invalidateEpubPreview();
    LogHelper.debug(
      '[Reader] dispose 开始: 章节=$_currentChapterIndex, 页=$_currentPageIndex',
    );
    CloseDiagnostics.event('word_count_cancel_requested');
    _wordCounts.cancelPreload();
    _readerService.releaseEpubSession();
    _chapterLoadGeneration++;
    _webServiceRestoreGeneration++;
    _cancelPendingReflow();
    _preloadStartTimer?.cancel();
    unawaited(_session.end());
    // 不管走哪条路退出（Esc / 返回 / 关窗 / 被替换），窗口都要还原。
    _fullScreen.close();

    // 使用同步方式保存进度，确保退出时进度被持久化
    _saveProgressSync();
    _webServiceProgressRegistration?.unregister();
    _webServiceProgressRegistration = null;
    _webServiceProgressSync?.dispose();
    _webServiceProgressSync = null;

    try {
      _bookshelfProvider.markNeedsRefresh(refreshIfVisible: false);
      LogHelper.debug('[Reader] 标记书架稍后刷新');
    } catch (_) {}

    CloseDiagnostics.event('chapter_preload_cancel_requested');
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
    _disposeReaderImages();
    _simulationTurnRequests.dispose();
    _readerTurnInvalidations.dispose();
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
  Future<void> _exitReader() async {
    if (_exitReaderInProgress || !mounted) return;
    _prepareReaderExit();
    final controller = _webServiceProgressSync;
    if (controller != null) {
      try {
        await controller.flush(timeout: const Duration(seconds: 2));
      } catch (error) {
        LogHelper.warning('[Reader] 退出前同步手机进度失败', error: error);
      }
    }
    if (!mounted) return;
    setState(() => _allowReaderPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.maybePop(context);
    });
  }

  void _prepareReaderExit() {
    if (_exitReaderInProgress) return;
    // Pin the visible page before invalidating a load or awaiting the phone.
    // A chapter that finishes during flush must not replace this exit position.
    _freezeReaderDisplay();
    _exitReaderInProgress = true;
    _chapterNavigationGeneration++;
    _chapterLoadGeneration++;
    _webServiceRestoreGeneration++;
    _captureFinalWebServiceProgress();
    _saveProgressSync();
  }

  /// 同步保存进度（用于 dispose 中，确保保存完成）
  void _saveProgressSync() {
    // A queued async save must not overwrite the exit snapshot during the
    // route's closing animation, when this State can still be mounted.
    _progressSaveEpoch++;
    try {
      // COMMIT完成前仍是旧页；不能让退出队列在新目录之后回写旧坐标。
      final snapshot = _chapterDisplaySnapshot;
      if (_webServiceBinding != null &&
          _webServiceDirectoryReady &&
          !_webServiceVisibleContentReady) {
        return;
      }
      if (_encodingCommitInFlight ||
          (snapshot == null && !_hasReadyReaderPage)) {
        return;
      }
      final chapterIndex = snapshot?.chapterIndex ?? _currentChapterIndex;
      final pageIndex = snapshot?.pageIndex ?? _currentPageIndex;
      final pages = snapshot?.pages ?? _pages;
      if (pageIndex < 0 || pageIndex >= pages.length) return;
      _chapterPagePositions[chapterIndex] = pageIndex;

      // 获取章节标题
      String? title;
      if (_onlineChapters != null && chapterIndex < _onlineChapters!.length) {
        title = _onlineChapters![chapterIndex].title;
      } else if (_chapters.isNotEmpty && chapterIndex < _chapters.length) {
        title = _chapters[chapterIndex].title;
      }

      // 同步更新数据库
      _bookshelfProvider.updateBookProgressSync(
        widget.book.bookUrl,
        chapterIndex,
        pageIndex,
        title,
      );

      LogHelper.info(
        '[Reader] 退出时同步保存进度: 章节=$chapterIndex, 页=$pageIndex, 标题=$title',
      );
    } catch (e) {
      LogHelper.error('[Reader] 退出时同步保存进度失败', error: e);
    }
  }

  Future<void> _initReader() async {
    // Isolate statics do not inherit the library selected by the UI.
    final projectRoot = PathUtils.projectRoot;
    final privateStorage = PathUtils.isUsingPrivateStorage;
    setState(() {
      _isLoading = true;
      _loadingMessage = '正在打开书籍...';
      _initializationError = null;
    });

    try {
      final db = context.read<AppDatabase>();
      // SQL有书籍行时不用JSON；保留书架传入的较新内存进度回退。
      // 书架列表异步加载不能证明行不存在，JSON清理失败也不能夺回归属。
      final savedBook = await BookDao(_db).getBookByUrl(widget.book.bookUrl);
      if (!mounted || _exitReaderInProgress) return;
      if (savedBook != null) {
        if (savedBook.durChapterTime >= widget.book.durChapterTime) {
          _restoredChapterIndex = savedBook.durChapterIndex;
          _restoredChapterPos = savedBook.durChapterPos;
          _restoredChapterTime = savedBook.durChapterTime;
          _restoredChapterTitle = savedBook.durChapterTitle;
        }
      } else {
        final tempProgress = _bookshelfProvider.tempProgress;
        await tempProgress.ensureLoaded();
        if (!mounted || _exitReaderInProgress) return;
        final saved = tempProgress.getProgress(widget.book.bookUrl);
        if (saved != null) {
          _restoredChapterIndex = saved['chapterIndex'] as int? ?? 0;
          _restoredChapterPos = saved['chapterPos'] as int? ?? 0;
          _restoredChapterTitle = saved['chapterTitle'] as String?;
        }
      }
      if (widget.initialChapterIndex <= 0) {
        _currentChapterIndex = _restoredChapterIndex < 0
            ? 0
            : _restoredChapterIndex;
      }
      _readerService.releaseEpubSession();

      // 初始化 CacheDao（在线和本地书籍都需要，用于字数缓存）
      _cacheDao = CacheDao(db);
      _webServiceReader = WebServiceReaderService();
      final binding = await WebServiceReaderService.getBinding(
        _cacheDao!,
        widget.book.bookUrl,
      );
      if (!mounted || _exitReaderInProgress) return;
      _webServiceBinding = binding;
      _webServiceServer = binding?.serverUrl;
      final probeGeneration = _chapterLoadGeneration;
      final probeChapterIndex = _currentChapterIndex;
      final remoteProgressFuture =
          binding != null && widget.initialChapterIndex <= 0
          ? _webServiceReader!.fetchRemoteBookProgress(binding: binding)
          : Future<WebServiceBookProgress?>.value();
      if (binding != null) _installWebServiceProgressSync(binding);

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
      if (binding != null) {
        _configureWebServicePreloader(binding);
      }

      // 离线优先：先恢复普通书源或 Web Service 留在本机的目录，确保已下载
      // 正文继续沿用原章节 URL。没有本机目录时，才尝试手机服务和书源。
      var cachedChapters = binding == null
          ? <BookChapter>[]
          : await WebServiceReaderService.getCachedChapters(
              _cacheDao!,
              bookUrl: widget.book.bookUrl,
              binding: binding,
            );
      if (cachedChapters.isNotEmpty) {
        _onlineChapters = cachedChapters;
        _webServiceDirectoryReady = true;
        LogHelper.info('[Reader] 优先使用绑定服务目录缓存: ${cachedChapters.length} 章');
      } else if (binding != null && binding.serverUrl.isNotEmpty) {
        try {
          final chapters = await _webServiceReader!.fetchChapters(
            serverUrl: binding.serverUrl,
            book: widget.book,
            binding: binding,
          );
          if (chapters.isNotEmpty) {
            _onlineChapters = chapters;
            _webServiceDirectoryReady = true;
            await WebServiceReaderService.saveCachedChapters(
              _cacheDao!,
              bookUrl: widget.book.bookUrl,
              chapters: chapters,
              binding: binding,
            );
            LogHelper.info(
              '[Reader] 使用 Web Service 缓存目录: ${chapters.length} 章',
            );
          }
        } catch (e) {
          LogHelper.warning('[Reader] Web Service 目录不可用，回退书源', error: e);
        }
      }

      if (!mounted || _exitReaderInProgress) return;
      // Bound books never let an ordinary source TOC cache shadow the Android
      // service namespace. It remains a later fallback for regular online books.
      if (_onlineChapters == null) {
        cachedChapters = await BookChapterListService.getStoredChapterList(
          book: widget.book,
          cacheDao: _cacheDao,
        );
        if (cachedChapters.isEmpty && binding == null) {
          cachedChapters = await WebServiceReaderService.getCachedChapters(
            _cacheDao!,
            bookUrl: widget.book.bookUrl,
          );
        }
        if (cachedChapters.isNotEmpty) {
          _onlineChapters = cachedChapters;
          LogHelper.info('[Reader] 使用本机目录缓存: ${cachedChapters.length} 章');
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
        var adoptedWebServiceProgress = false;
        if (binding != null &&
            _webServiceDirectoryReady &&
            widget.initialChapterIndex <= 0) {
          final remoteProgress = await remoteProgressFuture;
          if (mounted &&
              !_exitReaderInProgress &&
              probeGeneration == _chapterLoadGeneration &&
              probeChapterIndex == _currentChapterIndex) {
            adoptedWebServiceProgress = _adoptInitialWebServiceProgress(
              binding: binding,
              chapters: _onlineChapters!,
              remoteProgress: remoteProgress,
            );
          }
        }
        if (!mounted || _exitReaderInProgress) return;
        // 恢复上次阅读进度（在线书源）
        // 如果指定了 initialChapterIndex（从目录点击跳转），使用它
        if (widget.initialChapterIndex > 0) {
          LogHelper.info(
            '[Restore] 使用指定的 initialChapterIndex=${widget.initialChapterIndex}',
          );
          _currentChapterIndex = widget.initialChapterIndex;
        } else if (!adoptedWebServiceProgress) {
          // 沿用选定来源的章节进度（不论 rememberPosition 设置）。
          final savedIndex = _restoredChapterIndex;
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
        if (isLocalEpub) {
          // EPUB 首开：worker 阶段化构建。首屏只准备恢复进度指向的目标章，
          // 整书在后台继续转换并提交缓存；期间章节偏移为占位值，读章经
          // worker 按需取文本，完成回调统一刷新正式目录（见
          // _openEpubWithBuildWorker / _handleEpubBuildCompleted）。
          await _openEpubWithBuildWorker();
          return;
        }

        // 加载按书章节正则规则
        final ruleDao = BookTocRuleDao(db);
        // 内置规则文本收紧后，把仍与旧文本一致的规则副本升级到新文本
        //（用户改过的规则不动，启用状态不动）
        await ruleDao.ensureBuiltinRulesUpToDate(widget.book.bookUrl);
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
        final args = [
          widget.book.bookUrl,
          extraPatterns,
          projectRoot,
          privateStorage,
        ];
        if (widget.useIsolate) {
          result = await CloseDiagnostics.observe(
            'txt_quick_worker',
            compute(_quickInitInIsolate, args),
          );
        } else {
          result = await _quickInitInIsolate(args);
        }

        _chapters = result.chapters;
        // 诊断日志：记录章节解析结果
        LogHelper.info('[Reader] 章节解析出的章节数: ${_chapters.length}');
        if (_chapters.isNotEmpty && _chapters.every((c) => c.isFallback)) {
          LogHelper.warning(
            '[Reader] 章节规则未命中任何行，当前目录为等长兜底切分（${_chapters.length} 段临时章节）',
          );
        }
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
        // 快速初始化完成后仍需按 TXT 规则后台扫描补全章节。
        _needsBackgroundScan = _chapters.isNotEmpty;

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
        final quickContent = _prepareChapterContent(
          result.content,
          _chapters[0].title,
        );
        await _loadEpubInlineImages(quickContent);
        if (!mounted) return;
        final pages = _pageProvider.paginate(
          content: quickContent,
          chapterIndex: 0,
          chapterTitle: _chapters[0].title,
        );
        if (mounted) {
          setState(() {
            _currentChapterIndex = 0;
            _currentPageIndex = 0;
            _currentContent = quickContent;
            _pages = pages;
            _isLoading = false;
          });
        }
        _countPageWords();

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
          final savedIndex = _restoredChapterIndex;
          final savedTitle = _restoredChapterTitle;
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
        _startWordCountPreload();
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

  // ═════════════════════════════════════════════════════════════
  // EPUB 阶段化打开构建（worker isolate）
  // ═════════════════════════════════════════════════════════════

  /// EPUB 首开入口：worker 先准备恢复进度指向的目标章，首屏立即可读；
  /// 整书在后台继续按 spine 顺序转换并提交完整缓存。
  Future<void> _openEpubWithBuildWorker() async {
    final opened = await CloseDiagnostics.observe(
      'epub_open_worker',
      _startEpubOpenWorker(),
    );
    if (!mounted) return;

    _chapters = opened.chapters
        .map(
          (record) => ChapterInfo(
            title: record.title,
            startByte: record.startIndex,
            endByte: record.endIndex,
            isVolume: record.isVolume,
            level: record.level,
            parentId: record.parentId,
          ),
        )
        .toList();
    _readerService.detectedEncoding = TextEncodingType.utf8;
    if (widget.book.charset == null || widget.book.charset!.isEmpty) {
      final bookDao = BookDao(_db);
      await bookDao.updateBookCharset(widget.book.bookUrl, 'UTF-8');
      _currentCharset = 'UTF-8';
    }
    // EPUB 不走 TXT 规则后台扫描；目录结构来自 spine/TOC。
    _needsBackgroundScan = false;
    _quickScanStartByte = 0;

    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    _lastPageWidth = size.width;
    _lastPageHeight = size.height;
    _pageProvider = page.PageProvider(
      config: _config,
      pageWidth: size.width,
      pageHeight: size.height,
    );

    if (opened.offsetsFinal) {
      // spine 兜底书：worker 已完成旧整体解析并提交缓存（opened 处理器
      // 已落库并结束构建会话），走常规读取路径显示目标章。
      LogHelper.info('[Reader] EPUB spine 兜底解析完成，加载目标章');
      setState(() {
        _isLoading = false;
      });
      await _loadChapterContent();
      return;
    }

    // TOC 快路径：目标章文本已就绪。修复既有首屏错位问题——显示
    // 恢复进度指向的章节而不是固定第一章。
    final targetIndex = opened.targetChapterIndex.clamp(
      0,
      _chapters.length - 1,
    );
    _currentChapterIndex = targetIndex;
    final previewContent = _prepareChapterContent(
      opened.previewText!,
      _chapterTitle(targetIndex),
    );
    await _loadEpubInlineImages(previewContent);
    if (!mounted) return;
    final pages = _pageProvider.paginate(
      content: previewContent,
      chapterIndex: targetIndex,
      chapterTitle: _chapters[targetIndex].title,
    );
    if (pages.isEmpty) {
      throw StateError('EPUB目标章预览未生成可显示页面');
    }
    final desiredRestoredPage =
        _config.rememberPosition && targetIndex == _restoredChapterIndex
        ? _restoredChapterPos
        : 0;
    final previewState = _EpubPreviewState(
      revision: ++_epubPreviewRevision,
      buildGeneration: _epubBuildGeneration,
      chapterIndex: targetIndex,
      chapterLoadGeneration: _chapterLoadGeneration,
      restoredPageWasClamped: desiredRestoredPage >= pages.length,
    );
    if (mounted) {
      setState(() {
        _currentContent = previewContent;
        _pages = pages;
        _currentPageIndex = _getRestoredPageIndex().clamp(0, pages.length - 1);
        _isLoading = false;
        _activeEpubPreview = previewState;
      });
    }
    LogHelper.info(
      '[Reader] EPUB 首屏就绪: 章节=$targetIndex, '
      '整书后台构建中 (${_chapters.length} 章)',
    );
    _countPageWords();
    if (_completedEpubBuildGeneration == previewState.buildGeneration) {
      unawaited(_completeEpubPreview(previewState));
    }
  }

  /// 启动 worker isolate 并等待首屏消息。失败抛出，由 `_initReader`
  /// 的既有错误界面兜底。
  Future<EpubOpenedMessage> _startEpubOpenWorker() async {
    // 同书重复构建治理：旧 worker 仍在构建时协作取消，等待其退出后
    // 接管。取消在 worker 章节边界生效；5s 超时 kill 兜底（kill 会把
    // worker 的 ZIP 读句柄与 .building 句柄残留到进程退出——已实证的
    // 残差，只作为协作取消未及时生效的最后手段）。
    final previous = _activeEpubBuilds[widget.book.bookUrl];
    if (previous != null && !previous.doneCompleter.isCompleted) {
      LogHelper.info('[Reader] 检测到同书构建仍在进行：协作取消旧构建 (${widget.book.bookUrl})');
      final previousPort = previous.controlPort;
      if (previousPort != null) {
        previousPort.send(const ['cancel']);
      }
      Timer(const Duration(seconds: 5), () {
        if (!previous.doneCompleter.isCompleted) {
          LogHelper.warning(
            '[Reader] 同书旧构建取消超时，kill 兜底 (${widget.book.bookUrl})',
          );
          previous.isolate?.kill(priority: Isolate.immediate);
        }
      });
      await previous.doneCompleter.future;
    }

    // 同书缓存文件互斥：worker 流式提交与外部整书构建（失败回退的
    // compute parse、ensureCache 自身 parse）写同一 <缓存>.building，
    // 并发写会互相损坏。spawn 前等待该书全部在途构建结束；构建失败
    // 不阻断（worker 会重建缓存）。
    while (true) {
      final inFlight = EpubParser.inFlightBuildsFor(widget.book.bookUrl);
      if (inFlight.isEmpty) break;
      LogHelper.info(
        '[Reader] 同书外部构建进行中：等待完成后再启动 worker '
        '(${widget.book.bookUrl}, ${inFlight.length} 项)',
      );
      for (final build in inFlight) {
        try {
          await build;
        } catch (e) {
          LogHelper.warning('[Reader] 同书外部构建失败，worker 将重建', error: e);
        }
      }
    }

    final generation = ++_epubBuildGeneration;
    _completedEpubBuildGeneration = -1;
    final completer = Completer<EpubOpenedMessage>();
    final doneCompleter = Completer<void>();
    _epubBuildDoneCompleter = doneCompleter;
    _epubBuildDone = doneCompleter.future;
    EpubParser.registerExternalBuild(widget.book.bookUrl, doneCompleter.future);

    final replyPort = ReceivePort();
    _epubBuildPort = replyPort;
    final request = EpubOpenRequest(
      replyPort: replyPort.sendPort,
      bookUrl: widget.book.bookUrl,
      filePath: widget.book.bookUrl.replaceFirst(AppConstants.localScheme, ''),
      projectRoot: PathUtils.projectRoot,
      privateStorage: PathUtils.isUsingPrivateStorage,
      targetChapterIndex: _currentChapterIndex,
    );
    // spawn 前同步注册句柄：同书第二个页面从检查到本页注册之间没有
    // await 空窗，不会并发 spawn 出第二个 worker（同书互斥的前提）。
    final handle = _EpubBuildHandle(doneCompleter: doneCompleter);
    _activeEpubBuilds[widget.book.bookUrl] = handle;
    final Isolate isolate;
    try {
      isolate = await Isolate.spawn(
        epubOpenWorkerMain,
        request,
        // Worker payloads and the implicit exit signal must share a port:
        // ordering across separate SendPorts is not guaranteed.
        onExit: replyPort.sendPort,
        errorsAreFatal: true,
      );
    } catch (e, stackTrace) {
      replyPort.close();
      EpubParser.unregisterExternalBuild(
        widget.book.bookUrl,
        doneCompleter.future,
      );
      if (identical(_activeEpubBuilds[widget.book.bookUrl], handle)) {
        _activeEpubBuilds.remove(widget.book.bookUrl);
      }
      LogHelper.error(
        '[Reader] EPUB worker 启动失败',
        error: e,
        stackTrace: stackTrace,
      );
      // spawn 失败也必须释放等待者（ensureCache 的外部构建等待循环、
      // 搜索/脚注的 done 等待）：以正常完成释放，等待者随后按各自回退
      // 路径继续（ensureCache 落到主 isolate parse 兜底）。
      if (!doneCompleter.isCompleted) doneCompleter.complete();
      rethrow;
    }
    handle.isolate = isolate;
    _epubBuildIsolate = isolate;

    bool finished = false;
    bool completionMessageReceived = false;
    void finishBuild() {
      if (finished) return;
      finished = true;
      EpubParser.unregisterExternalBuild(
        widget.book.bookUrl,
        doneCompleter.future,
      );
      if (identical(_activeEpubBuilds[widget.book.bookUrl], handle)) {
        _activeEpubBuilds.remove(widget.book.bookUrl);
      }
      if (!doneCompleter.isCompleted) doneCompleter.complete();
      _stopEpubBuildWorker();
    }

    _epubBuildFinish = finishBuild;

    replyPort.listen((message) {
      if (message == null) {
        if (generation == _epubBuildGeneration &&
            !finished &&
            !completionMessageReceived) {
          // 同端口上的前序 payload 已先处理；null 才表示 worker 退出，
          // 而此前没有收到终态消息。
          _handleEpubBuildFailed('worker 提前退出');
          if (!completer.isCompleted) {
            completer.completeError(StateError('EPUB 构建失败: worker 提前退出'));
          }
        } else {
          replyPort.close();
        }
        return;
      }
      if (generation != _epubBuildGeneration) return;
      if (message is SendPort) {
        _epubWorkerControlPort = message;
        handle.controlPort = message;
        return;
      }
      if (message is EpubOpenedMessage) {
        if (message.offsetsFinal) {
          // spine 兜底：opened 即构建结束（缓存已在 worker 提交）。
          completionMessageReceived = true;
          _epubBuildActive = false;
          if (!completer.isCompleted) completer.complete(message);
          unawaited(_handleEpubBuildCompleted(message.chapters, generation));
        } else {
          _epubBuildActive = true;
          if (!completer.isCompleted) completer.complete(message);
        }
        return;
      }
      if (message is EpubChapterTextMessage) {
        _epubChapterRequests
            .remove(message.chapterIndex)
            ?.complete(message.text);
        return;
      }
      if (message is EpubCompletedMessage) {
        completionMessageReceived = true;
        unawaited(_handleEpubBuildCompleted(message.chapters, generation));
        return;
      }
      if (message is EpubCancelledMessage) {
        // 同书新构建已接管：只做取消清理，不注册 compute 失败回退
        // （回退会造成与接管方重复的整书解析）。
        LogHelper.info('[Reader] EPUB 构建被同书新构建协作取消');
        _epubBuildActive = false;
        for (final pending in _epubChapterRequests.values) {
          if (!pending.isCompleted) pending.completeError(StateError('构建已取消'));
        }
        _epubChapterRequests.clear();
        _epubBuildFinish?.call();
        return;
      }
      if (message is EpubFailedMessage) {
        _handleEpubBuildFailed(message.error);
        // 首屏消息尚未送达（如打开即损坏）：必须以失败完成打开 future，
        // 否则 initState 的 await 永久挂起、阅读页停在加载态。
        if (!completer.isCompleted) {
          completer.completeError(StateError('EPUB 构建失败: ${message.error}'));
        }
        return;
      }
    });

    return completer.future;
  }

  /// 整书构建完成：先刷新正式章节目录与数据库，再释放等待者——
  /// 顺序保证 ensureCache/搜索/脚注的等待者看到的是真实偏移。
  Future<void> _handleEpubBuildCompleted(
    List<EpubChapterRecord> records,
    int generation,
  ) async {
    final done = _epubBuildDoneCompleter;
    final alreadyDone = done?.isCompleted ?? true;
    final chapters = records
        .map(
          (record) => ChapterInfo(
            title: record.title,
            startByte: record.startIndex,
            endByte: record.endIndex,
            isVolume: record.isVolume,
            level: record.level,
            parentId: record.parentId,
          ),
        )
        .toList();
    if (!alreadyDone) {
      try {
        await _readerService.saveChaptersToDb(widget.book.bookUrl, chapters);
      } catch (e) {
        LogHelper.warning('[Reader] EPUB 章节目录落库失败', error: e);
      }
    }
    if (mounted) {
      setState(() {
        _chapters = chapters;
      });
    } else {
      _chapters = chapters;
    }
    LogHelper.info('[Reader] EPUB 整书构建完成: ${chapters.length} 章');
    // 构建完成后启动字数预载：首开期间 _chapters 是占位偏移（-1），
    // 旧路径的字数预载在首开上从未真正启动（审计确认的真实缺口），
    // 这里补上正式偏移就绪后的第一次预载。
    _startWordCountPreload();
    if (!alreadyDone) {
      _epubBuildFinish?.call();
    }
    _epubBuildActive = false;
    _completedEpubBuildGeneration = generation;
    final preview = _activeEpubPreview;
    if (preview != null && preview.buildGeneration == generation) {
      await _completeEpubPreview(preview);
    }
  }

  bool _ownsEpubPreview(_EpubPreviewState preview) =>
      mounted &&
      identical(_activeEpubPreview, preview) &&
      preview.revision == _epubPreviewRevision &&
      preview.buildGeneration == _completedEpubBuildGeneration &&
      preview.chapterLoadGeneration == _chapterLoadGeneration &&
      _currentChapterIndex == preview.chapterIndex &&
      _pages.isNotEmpty &&
      _pages.first.chapterIndex == preview.chapterIndex;

  Future<void> _completeEpubPreview(_EpubPreviewState preview) async {
    if (!_ownsEpubPreview(preview) ||
        preview.chapterIndex < 0 ||
        preview.chapterIndex >= _chapters.length) {
      return;
    }

    try {
      await widget.beforeEpubPreviewCompletionForTesting?.call();
      if (!_ownsEpubPreview(preview)) return;

      final index = preview.chapterIndex;
      final rawContent = await _readerService.readChapterContent(
        widget.book,
        _chapters[index],
        encoding: TextEncodingType.utf8,
        silent: true,
      );
      if (!_ownsEpubPreview(preview)) return;

      final content = _prepareChapterContent(rawContent, _chapterTitle(index));
      await _loadEpubInlineImages(content);
      if (!_ownsEpubPreview(preview)) return;

      // ReadPage's MediaQuery may lag a debounced window resize. Reuse the
      // latest applied layout so completion cannot restore stale page
      // geometry after the preview was reflowed.
      final size = Size(_lastPageWidth, _lastPageHeight);
      final pageProvider = page.PageProvider(
        config: _config,
        pageWidth: size.width,
        pageHeight: size.height,
      );
      final pages = pageProvider.paginate(
        content: content,
        chapterIndex: index,
        chapterTitle: _chapterTitle(index),
      );
      if (pages.isEmpty || !_ownsEpubPreview(preview)) return;

      final movedWithinPreview =
          _chapterPagePositions.containsKey(index) ||
          _chapterStartOffsets.containsKey(index);
      final restoreSavedOrdinal =
          preview.restoredPageWasClamped &&
          !movedWithinPreview &&
          preview.requestedOffset == null;
      final anchorOffset = preview.requestedOffset ?? _currentPageStartOffset();
      setState(() {
        _currentContent = content;
        _pageProvider = pageProvider;
        _lastPageWidth = size.width;
        _lastPageHeight = size.height;
        _pages = pages;
        _currentPageIndex = restoreSavedOrdinal
            ? _restoredChapterPos.clamp(0, pages.length - 1)
            : _pageIndexForOffset(anchorOffset, pages);
        _activeEpubPreview = null;
        _wordCounts.record(
          index,
          ChapterWordCountController.countWords(
            content,
            isEpub: _isLocalEpubBook,
          ),
        );
        _updateBookmarkState();
      });
      _countPageWords();
      LogHelper.info('[Reader] EPUB目标章预览已补全: 章节=$index, pages=${pages.length}');
    } catch (e, stackTrace) {
      if (_ownsEpubPreview(preview)) {
        _activeEpubPreview = null;
        LogHelper.warning(
          '[Reader] EPUB目标章预览补全失败，保留首屏内容',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }

  void _invalidateEpubPreview() {
    if (_activeEpubPreview == null) return;
    _epubPreviewRevision++;
    _activeEpubPreview = null;
  }

  /// 构建失败：注册一次性 compute 回退构建并释放当前等待者。
  /// ensureCache 的等待循环会跟随新注册，不会落到 UI isolate 重解析。
  void _handleEpubBuildFailed(String error) {
    LogHelper.warning('[Reader] EPUB 后台构建失败: $error');
    _epubBuildActive = false;
    for (final pending in _epubChapterRequests.values) {
      if (!pending.isCompleted) pending.completeError(StateError(error));
    }
    _epubChapterRequests.clear();
    final filePath = widget.book.bookUrl.replaceFirst(
      AppConstants.localScheme,
      '',
    );
    final fallback = compute(_epubFullBuildInIsolate, [
      filePath,
      PathUtils.projectRoot,
      PathUtils.isUsingPrivateStorage,
    ]);
    EpubParser.registerExternalBuild(widget.book.bookUrl, fallback);
    _epubBuildFinish?.call();
  }

  /// 关闭消息端口并清理请求状态。worker 本身不 kill：正常路径已自行退出，
  /// 提前退出路径也已结束；kill 仅在 isolate 异常存活时兜底。
  void _stopEpubBuildWorker() {
    _epubBuildActive = false;
    _epubWorkerControlPort = null;
    for (final pending in _epubChapterRequests.values) {
      if (!pending.isCompleted) pending.completeError(StateError('构建已结束'));
    }
    _epubChapterRequests.clear();
    _epubBuildPort?.close();
    _epubBuildPort = null;
    _epubBuildIsolate?.kill(priority: Isolate.immediate);
    _epubBuildIsolate = null;
  }

  /// 构建期间向 worker 请求章节文本；构建不在进行中或请求失败返回 null，
  /// 调用方回退常规读取路径。
  Future<String?> _requestEpubBuildChapter(int chapterIndex) async {
    final port = _epubWorkerControlPort;
    if (!_epubBuildActive || port == null) return null;
    final existing = _epubChapterRequests[chapterIndex];
    if (existing != null) {
      try {
        return await existing.future;
      } catch (_) {
        return null;
      }
    }
    final completer = Completer<String>();
    _epubChapterRequests[chapterIndex] = completer;
    port.send(['need', chapterIndex]);
    try {
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  Future<void> _backgroundScanChapters() async {
    final bookmarkProvider = context.read<BookmarkProvider>();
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
      await ruleDao.ensureBuiltinRulesUpToDate(widget.book.bookUrl);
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
        chapters = await CloseDiagnostics.observe(
          'txt_full_worker',
          compute(_fullScanInIsolate, args),
        );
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
      if (chapters.every((c) => c.isFallback)) {
        LogHelper.warning(
          '[Reader] 章节规则未命中任何行，目录为等长兜底切分（${chapters.length} 段临时章节），请检查章节规则',
        );
      }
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

      // 书签与目录原子保存成功后才发布新索引。失败时保留整个旧会话状态。
      await _readerService.saveChaptersToDb(widget.book.bookUrl, chapters);
      if (!mounted || !identical(_chapters, oldChapters)) return;
      await bookmarkProvider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (!mounted || !identical(_chapters, oldChapters)) return;
      _bookmarkCtl.replaceAll(List.of(bookmarkProvider.bookmarks));

      // 前插前言等目录变化会移动索引；页内记忆只能随同一字节范围迁移。
      // 边界已经变化的章节不复用旧位置，避免套用另一段正文的偏移。
      if (_pages.isNotEmpty) {
        _chapterPagePositions[_currentChapterIndex] = _currentPageIndex;
        final startOffset = _currentPageStartOffset();
        if (startOffset != null) {
          _chapterStartOffsets[_currentChapterIndex] = startOffset;
        }
      }
      final newIndexByStart = {
        for (var i = 0; i < chapters.length; i++) chapters[i].startByte: i,
      };
      void remapPositions(Map<int, int> positions) {
        final remapped = <int, int>{};
        for (final entry in positions.entries) {
          if (entry.key < 0 || entry.key >= oldChapters.length) continue;
          final old = oldChapters[entry.key];
          final newIndex = newIndexByStart[old.startByte];
          if (newIndex != null &&
              chapters[newIndex].endByte == old.endByte &&
              chapters[newIndex].isVolume == old.isVolume) {
            remapped[newIndex] = entry.value;
          }
        }
        positions
          ..clear()
          ..addAll(remapped);
      }

      remapPositions(_chapterStartOffsets);
      remapPositions(_chapterPagePositions);
      // 相邻章正文预览以索引为键，不能让旧索引命中新目录中的其他章节。
      _boundaryPreviewPages.clear();
      _boundaryPreviewTasks.clear();
      _boundaryPreviewGeneration++;

      // 取消正在进行的字数预加载（避免竞态条件）
      CloseDiagnostics.event('word_count_cancel_requested');
      _wordCounts.cancelPreload();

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

      // 无条件清空所有缓存（规则切换/编码切换可能导致章节边界变化）
      // 等待数据库缓存清除完成
      await _wordCounts.clear(
        bookUrl: widget.book.bookUrl,
        cacheDao: _cacheDao,
      );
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

      // 启动新的字数预加载（preload 内部会重置取消状态）
      _startWordCountPreload();

      // 调试日志：确认最终状态
      LogHelper.debug(
        '[Reader] 规则切换完成: 当前索引=$_currentChapterIndex, 章节列表=${chapters.length} 章, 缓存字数=${_wordCounts.counts.length} 章',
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
    BookChapterListService.clearCache(widget.book.bookUrl, cacheDao: _cacheDao);
    _onlineChapters = await BookChapterListService.getChapterList(
      source: source,
      book: widget.book,
      cacheDao: _cacheDao,
      forceRefresh: true,
      onSourceVariablesStored: _persistSourceVariables,
    );
    if (!mounted) return;
    // This replacement came from the ordinary source, so its indices are no
    // longer proven to be Android chapter coordinates.
    _webServiceDirectoryReady = false;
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
      _wordCounts.record(
        _currentChapterIndex,
        ChapterWordCountController.countWords(
          cleanedContent,
          isEpub: _isLocalEpubBook,
        ),
      );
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
        _countPageWords();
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
    bool goToLastPage = false,
    bool syncAfterLoad = false,
    VoidCallback? onLoaded,
  }) async {
    // 在首个await前撤销冷开预览归属，避免迟到worker在正文加载
    // generation递增前重新分页并抢回当前页面。
    _invalidateEpubPreview();
    // Reserve ownership before yielding: an older queued load must not become
    // the latest request merely because its first await completed later.
    final loadGeneration = ++_chapterLoadGeneration;
    final chapterIndex = _currentChapterIndex;
    bool isLoadActive() =>
        mounted &&
        !_exitReaderInProgress &&
        loadGeneration == _chapterLoadGeneration &&
        chapterIndex == _currentChapterIndex;
    _freezeReaderDisplay();
    // 确保在下一帧执行，避免布局冲突
    await Future.delayed(Duration.zero);
    if (!isLoadActive()) return;
    _preloader.cancelPendingPreloads();
    _preloadStartTimer?.cancel();

    final chapterTitle = chapterIndex >= 0 && chapterIndex < _chapterCount
        ? (_onlineChapters != null
              ? _onlineChapters![chapterIndex].title
              : _chapters[chapterIndex].title)
        : '越界';
    Logger.info(
      '[ReaderOpen] chapterIndex=$_currentChapterIndex title="$chapterTitle" fromSearch=$fromSearch forceRefresh=$forceRefresh',
      tag: 'Reader',
    );

    if (chapterIndex < 0 || chapterIndex >= _chapterCount) {
      Logger.warning('章节索引越界: $_currentChapterIndex', tag: 'Reader');
      setState(() {
        _isLoading = false;
        _pages = [];
        _currentPageIndex = 0;
        _clearReaderDisplaySnapshot();
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _chapterLoadError = null;
      _loadingMessage = '正在加载第 ${_currentChapterIndex + 1} 章...';
    });

    try {
      _cancelPendingReflow();
      _currentContent = '';
      await widget.beforeChapterContentLoadForTesting?.call(chapterIndex);
      if (!mounted || !isLoadActive()) return;
      final chapterTitle = _chapterTitle(chapterIndex);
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

      final pageProvider = page.PageProvider(
        config: _config,
        pageWidth: size.width,
        pageHeight: size.height,
      );
      _pageProvider = pageProvider;

      // 当前章
      String content;
      if (_onlineChapters != null && chapterIndex < _onlineChapters!.length) {
        // A bound Web Service's namespace is authoritative for this book.
        // Ordinary preloader memory belongs to the source URL namespace and
        // must not shadow the phone's chapter body.
        final onlineChapter = _onlineChapters![chapterIndex];
        if (_webServiceBinding != null) {
          content =
              await _loadWebServiceChapterContent(
                chapter: onlineChapter,
                forceRefresh: forceRefresh,
              ) ??
              '';
        } else {
          final cached = forceRefresh
              ? null
              : _preloader.getCachedContent(onlineChapter);
          content =
              cached ??
              await _loadWebServiceChapterContent(
                chapter: onlineChapter,
                forceRefresh: forceRefresh,
              ) ??
              '';
        }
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
                  nextChapterUrl: _onlineNextChapterUrl(chapterIndex),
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
      } else {
        // 本地书籍：使用 LocalBookReaderService
        if (chapterIndex < _chapters.length) {
          final chapter = _chapters[chapterIndex];
          // EPUB 阶段化构建期间，正式缓存尚未提交：优先向 worker 按需
          // 请求章文本；构建已结束或请求失败时回退常规读取路径。
          if (_isLocalEpubBook) {
            content =
                await _requestEpubBuildChapter(chapterIndex) ??
                await _readerService.readChapterContent(
                  widget.book,
                  chapter,
                  encoding: encoding,
                );
          } else {
            content = await _readerService.readChapterContent(
              widget.book,
              chapter,
              encoding: encoding,
            );
          }
        } else {
          content = '';
        }
      }
      if (!isLoadActive()) return;
      final cleanedContent = _prepareChapterContent(content, chapterTitle);

      _currentContent = cleanedContent;

      await _loadEpubInlineImages(cleanedContent, isActive: isLoadActive);
      if (!isLoadActive()) return;

      // 计算并缓存章节字数
      _wordCounts.record(
        chapterIndex,
        ChapterWordCountController.countWords(
          cleanedContent,
          isEpub: _isLocalEpubBook,
        ),
      );

      // 加载背景图片
      await _loadBackgroundImage(forceRefresh: forceRefresh);
      if (!isLoadActive()) return;

      // 首次加载时获取书签
      if (!_bookmarkCtl.hasLoaded) {
        _bookmarkCtl.markLoaded();
        if (!mounted) return;
        final provider = context.read<BookmarkProvider>();
        await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
        if (!isLoadActive()) return;
        _bookmarkCtl.replaceAll(provider.bookmarks);
      }

      // 空内容章节：不自动跳转，直接显示（用户可手动翻页）
      if (cleanedContent.trim().isEmpty && _chapterCount > 1) {
        LogHelper.warning(
          '[Reader] 章节内容为空: index=$_currentChapterIndex, title=$chapterTitle',
        );
        // 不修改 _currentChapterIndex，不递归调用，直接显示空内容
      }

      final pages = pageProvider.paginate(
        content: cleanedContent,
        chapterIndex: chapterIndex,
        chapterTitle: chapterTitle,
      );

      if (isLoadActive()) {
        setState(() {
          _currentChapterIndex = chapterIndex;
          _pages = pages;
          _webServiceVisibleContentReady = content.trim().isNotEmpty;
          // 优先处理书签跳转：Controller 只交还落点，页码仍由这里写
          final hadPendingJump = _bookmarkCtl.hasPendingJump;
          final jumpTarget = _bookmarkCtl.takeJumpTarget(_currentChapterIndex);
          if (pages.isEmpty) {
            _currentPageIndex = 0;
          } else if (goToLastPage) {
            _currentPageIndex = pages.length - 1;
          } else if (jumpTarget != null) {
            if (jumpTarget.offset != null) {
              _currentPageIndex = _pageIndexForOffset(jumpTarget.offset, pages);
            } else {
              _currentPageIndex = (jumpTarget.percentage! * _pages.length)
                  .round()
                  .clamp(0, _pages.length - 1);
            }
          } else if (!hadPendingJump) {
            // 有 pending 但落点为空（章节不匹配）时保持页码不动，与抽取前一致
            _currentPageIndex = _getRestoredPageIndex().clamp(
              0,
              _pages.length - 1,
            );
          }
          _isLoading = false;
          _clearReaderDisplaySnapshot();
          _updateBookmarkState();
        });
      }

      if (isLoadActive() && _webServiceVisibleContentReady) {
        await _applyPendingWebServiceRestore(
          loadGeneration: loadGeneration,
          displayChapterIndex: chapterIndex,
          pages: pages,
        );
        if (!isLoadActive()) return;
      }

      _countPageWords();

      // 预加载后续章节（仅在线书源生效）
      _triggerPreload();
      _preloadPreviousScrollBoundary();

      // TTS 自动切章：当前章朗读完成后自动启动下一章。
      // 两个条件的顺序不能换：正文为空时不取用意图，留着等下一次加载——
      // 这是抽取前的行为（原来的 if 也是先判标志、正文为空就不清标志）。
      if (_currentContent.isNotEmpty && _ttsTracker.takeAutoStartRequest()) {
        // 简短延迟让 UI 完成渲染再启动 TTS
        Future.delayed(const Duration(milliseconds: 100), () {
          if (isLoadActive()) {
            _startTts();
          }
        });
      }
      // 过期或失败的加载也会结束 Future，只允许成功发布的当前章回调定位。
      if (isLoadActive()) onLoaded?.call();
      if (isLoadActive() && syncAfterLoad) {
        _scheduleWebServiceProgressObservation(chapterChanged: true);
      }
    } catch (e) {
      LogHelper.error('[Reader] 加载内容失败', error: e);
      if (isLoadActive()) {
        setState(() {
          _chapterLoadError = '章节加载失败';
          _currentContent = '';
          _pages = [];
          _currentPageIndex = 0;
          _isLoading = false;
          _clearReaderDisplaySnapshot();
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

  /// 启动章节字数预加载（仅本地书籍，走 caches 表持久化）。
  ///
  /// 不 await：它是后台任务，逐批让出 UI 线程，见 ChapterWordCountController。
  void _startWordCountPreload() {
    // 串行结束上一轮；编码提交前可取消并等待，避免旧字数在失效后回写。
    final previous = _wordCountPreload;
    final generation = ++_wordCountPreloadGeneration;
    _wordCounts.cancelPreload();
    final directory = _chapters;
    final charset = _currentCharset;
    final allRules = context.read<ReplaceRuleProvider>().allEnabledRules;
    final bodyRules = _enabledBodyReplaceRules();
    final preload = () async {
      await previous;
      final identity = await ChapterWordCountController.localCacheIdentity(
        widget.book,
        allRules,
        directory,
        charset: charset,
      );
      if (!mounted ||
          generation != _wordCountPreloadGeneration ||
          !identical(_chapters, directory) ||
          _currentCharset != charset ||
          identity == null) {
        return;
      }
      await _wordCounts.preload(
        bookUrl: widget.book.bookUrl,
        chapters: directory,
        cacheDao: _cacheDao,
        isEpub: _isLocalEpubBook,
        cacheScope: identity.scope,
        isContentCurrent: identity.isCurrent,
        readContent: (chapter) async {
          final content = await _readerService.readChapterContent(
            widget.book,
            chapter,
            encoding: _encodingFromCharset(charset),
            silent: true,
          );
          if (!mounted || generation != _wordCountPreloadGeneration) {
            return null;
          }
          return _prepareChapterContent(
            content,
            ContentProcessor.applyReplaceRules(
              content: chapter.title,
              rules: allRules,
              targetScopeType: ContentProcessor.scopeTitle,
              bookName: widget.book.name,
              bookOrigin: widget.book.origin,
              bookSourceUrl: _replaceRuleSourceUrl,
            ),
            bodyRules: bodyRules,
          );
        },
      );
    }();
    _wordCountPreload = preload;
    CloseDiagnostics.observe('word_count_preload', preload);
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

  /// 保留合法扩展字符；孤立代理及旧私用区/替换符策略由共享入口处理。
  String _sanitizeText(String text) => TextSanitizer.readerText(text);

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
    bool forceRefresh = false,
  }) async {
    final binding = _webServiceBinding;
    final server = _webServiceServer;
    final reader = _webServiceReader;
    if (binding == null ||
        !_webServiceDirectoryReady ||
        server == null ||
        server.isEmpty ||
        reader == null) {
      if (!forceRefresh && _cacheDao != null) {
        final cached = await _cacheDao!.getCacheValue(
          BookContentService.contentCacheKey(widget.book.bookUrl, chapter.url),
        );
        if (cached != null && cached.isNotEmpty) return cached;
      }
      return null;
    }

    final serviceCacheKey = WebServiceReaderService.contentCacheKey(
      bookUrl: widget.book.bookUrl,
      chapterUrl: chapter.url,
      serverUrl: binding.serverUrl,
      remoteBookUrl: binding.remoteBookUrl,
      remoteChapterIndex: chapter.remoteChapterIndex,
    );
    if (!forceRefresh && _cacheDao != null) {
      final cached = await _cacheDao!.getCacheValue(serviceCacheKey);
      if (cached != null && cached.isNotEmpty) {
        LogHelper.debug('[Reader] 命中 Web Service 命名空间正文缓存: ${chapter.title}');
        return cached;
      }
    }

    try {
      final content = await reader.fetchContent(
        serverUrl: server,
        book: widget.book,
        chapter: chapter,
        binding: binding,
      );
      if (content == null || content.trim().isEmpty) return null;
      if (_cacheDao != null) {
        await _cacheDao!.saveCache(
          serviceCacheKey,
          content,
          0,
          bookUrl: widget.book.bookUrl,
          kind: 'webServiceContent',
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
      return _loadWebServiceChapterContent(chapter: chapter);
    };
  }

  RemoteChapterContentLoader? _webServiceRemotePreloadLoader() {
    if (_webServiceBinding == null) return null;
    return (_, chapter, _, _) =>
        _loadWebServiceChapterContent(chapter: chapter);
  }

  void _configureWebServicePreloader(WebServiceBookBinding binding) {
    if (!identical(_webServiceBinding, binding)) return;
    _preloader.configure(
      source: _activeSource,
      book: widget.book,
      cacheDao: _cacheDao,
      preloadCount: _config.preloadCount,
      remoteContentLoader: _webServiceRemotePreloadLoader(),
      contentCacheKey: (chapter) => WebServiceReaderService.contentCacheKey(
        bookUrl: widget.book.bookUrl,
        chapterUrl: chapter.url,
        serverUrl: binding.serverUrl,
        remoteBookUrl: binding.remoteBookUrl,
        remoteChapterIndex: chapter.remoteChapterIndex,
      ),
      onSourceVariablesStored: _persistSourceVariables,
    );
  }

  void _installWebServiceProgressSync(WebServiceBookBinding binding) {
    _webServiceProgressRegistration?.unregister();
    _webServiceProgressSync?.dispose();
    final service = _webServiceReader!;
    final controller = WebServiceProgressSyncController(
      send: (progress) =>
          service.saveRemoteBookProgress(binding: binding, progress: progress),
    );
    _webServiceProgressSync = controller;
    _webServiceProgressRegistration =
        WindowUtils.registerWebServiceProgressSync(
          capture: _prepareReaderExit,
          flush: (timeout) => controller.flush(timeout: timeout),
        );
  }

  void _captureFinalWebServiceProgress() {
    if (!_webServiceUserNavigated ||
        !_webServiceDirectoryReady ||
        _webServiceBinding == null ||
        _webServiceProgressSync == null) {
      return;
    }
    if (_chapterDisplaySnapshot == null && _hasReadyReaderPage) {
      _freezeReaderDisplay();
    }
    final snapshot = _chapterDisplaySnapshot;
    if (snapshot == null) return;
    final remoteIndex = snapshot.remoteChapterIndex;
    final charOffset = snapshot.remoteCharOffset;
    if (remoteIndex == null || charOffset == null) return;
    _webServiceProgressSync!.observe(
      WebServiceBookProgress(
        chapterIndex: remoteIndex,
        charPos: charOffset,
        chapterTitle: snapshot.remoteChapterTitle ?? '',
        durChapterTime: DateTime.now().millisecondsSinceEpoch,
      ),
      chapterChanged: true,
    );
  }

  void _observeWebServiceProgress({bool chapterChanged = false}) {
    final progress = _captureWebServiceProgress();
    final controller = _webServiceProgressSync;
    if (progress == null || controller == null) return;
    _webServiceUserNavigated = true;
    controller.observe(progress, chapterChanged: chapterChanged);
  }

  WebServiceBookProgress? _captureWebServiceProgress() {
    if (_webServiceInitialRestoreActive ||
        !_webServiceDirectoryReady ||
        !_webServiceVisibleContentReady ||
        !_hasReadyReaderPage ||
        _webServiceBinding == null ||
        _onlineChapters == null) {
      return null;
    }
    final chapter = _onlineChapters![_currentChapterIndex];
    if (chapter.isVolume) return null;
    return WebServiceBookProgress(
      chapterIndex: chapter.remoteChapterIndex,
      charPos: _currentPageStartOffset() ?? 0,
      chapterTitle: chapter.title,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void _scheduleWebServiceProgressObservation({bool chapterChanged = false}) {
    // Capture all coordinates now, before yielding. The callback may only hand
    // this immutable observation to the same controller after its page renders.
    final progress = _captureWebServiceProgress();
    final controller = _webServiceProgressSync;
    if (progress == null || controller == null) return;
    _webServiceUserNavigated = true;
    final generation = _chapterLoadGeneration;
    final chapterIndex = _currentChapterIndex;
    final pageIndex = _currentPageIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_hasReadyReaderPage ||
          generation != _chapterLoadGeneration ||
          chapterIndex != _currentChapterIndex ||
          pageIndex != _currentPageIndex ||
          !identical(controller, _webServiceProgressSync)) {
        return;
      }
      controller.observe(progress, chapterChanged: chapterChanged);
    });
  }

  int? _displayChapterIndexForRemote(
    List<BookChapter> chapters,
    int remoteChapterIndex,
    String chapterTitle,
  ) {
    final exact = chapters.indexWhere(
      (chapter) =>
          !chapter.isVolume && chapter.remoteChapterIndex == remoteChapterIndex,
    );
    if (exact >= 0) return exact;
    if (chapterTitle.isNotEmpty) {
      final titleMatch = chapters.indexWhere(
        (chapter) => !chapter.isVolume && chapter.title == chapterTitle,
      );
      if (titleMatch >= 0) return titleMatch;
    }
    return null;
  }

  bool _adoptInitialWebServiceProgress({
    required WebServiceBookBinding binding,
    required List<BookChapter> chapters,
    required WebServiceBookProgress? remoteProgress,
  }) {
    if (_webServiceRemoteProbeCompleted || !mounted) return false;
    _webServiceRemoteProbeCompleted = true;
    _webServiceInitialRestoreActive = true;

    final candidates = <WebServiceBookProgress>[];
    final pending = binding.pendingRemoteProgress;
    if (pending != null &&
        pending.isValid &&
        (pending.durChapterTime > _restoredChapterTime ||
            (pending.durChapterTime == _restoredChapterTime &&
                pending.chapterIndex == _restoredChapterIndex &&
                _restoredChapterPos == 0))) {
      candidates.add(pending);
    }
    if (remoteProgress != null &&
        remoteProgress.isValid &&
        remoteProgress.durChapterTime > _restoredChapterTime) {
      candidates.add(remoteProgress);
    }
    candidates.sort((a, b) => a.durChapterTime.compareTo(b.durChapterTime));
    if (candidates.isEmpty) {
      // An imported pending snapshot older than the desktop position is stale.
      // Keep it until the local page has loaded successfully, then consume it
      // without applying its character offset.
      if (pending != null &&
          _currentChapterIndex >= 0 &&
          _currentChapterIndex < chapters.length) {
        _pendingWebServiceRestore = _WebServiceCharacterRestore(
          binding: binding,
          progress: pending,
          displayChapterIndex: _currentChapterIndex,
          consumePending: true,
          applyOffset: false,
        );
      }
      _webServiceInitialRestoreActive = false;
      return false;
    }

    final selected = candidates.last;
    final displayIndex = _displayChapterIndexForRemote(
      chapters,
      selected.chapterIndex,
      selected.chapterTitle,
    );
    if (displayIndex == null) {
      _webServiceInitialRestoreActive = false;
      return false;
    }

    _pendingWebServiceRestore = _WebServiceCharacterRestore(
      binding: binding,
      progress: selected,
      displayChapterIndex: displayIndex,
      consumePending: pending != null,
      applyOffset: true,
    );
    _currentChapterIndex = displayIndex;
    _restoredChapterIndex = displayIndex;
    _restoredChapterPos = 0;
    _restoredChapterTime = selected.durChapterTime;
    _restoredChapterTitle = chapters[displayIndex].title;
    _webServiceInitialRestoreActive = false;
    return true;
  }

  Future<void> _applyPendingWebServiceRestore({
    required int loadGeneration,
    required int displayChapterIndex,
    required List<TextPage> pages,
  }) async {
    final restore = _pendingWebServiceRestore;
    final binding = _webServiceBinding;
    final cacheDao = _cacheDao;
    if (restore == null ||
        !mounted ||
        _exitReaderInProgress ||
        binding == null ||
        cacheDao == null ||
        displayChapterIndex != restore.displayChapterIndex ||
        displayChapterIndex != _currentChapterIndex ||
        _chapterLoadGeneration != loadGeneration ||
        pages.isEmpty) {
      return;
    }
    final expectedBinding = restore.binding;
    final restoreGeneration = ++_webServiceRestoreGeneration;
    final pageIndex = restore.applyOffset
        ? _pageIndexForOffset(restore.progress.charPos, pages)
        : _currentPageIndex.clamp(0, pages.length - 1);
    if (!mounted ||
        _chapterLoadGeneration != loadGeneration ||
        _webServiceRestoreGeneration != restoreGeneration ||
        !identical(_webServiceBinding, expectedBinding) ||
        !identical(_pendingWebServiceRestore, restore)) {
      return;
    }
    if (_currentPageIndex != pageIndex) {
      setState(() => _currentPageIndex = pageIndex);
    }
    _chapterPagePositions[displayChapterIndex] = pageIndex;
    if (pages[pageIndex].startOffset >= 0) {
      _chapterStartOffsets[displayChapterIndex] = pages[pageIndex].startOffset;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          _exitReaderInProgress ||
          _chapterLoadGeneration != loadGeneration ||
          _webServiceRestoreGeneration != restoreGeneration ||
          !identical(_webServiceBinding, expectedBinding) ||
          _currentChapterIndex != displayChapterIndex ||
          _pages.isEmpty ||
          _currentPageIndex != pageIndex ||
          !identical(_pendingWebServiceRestore, restore)) {
        return;
      }
      if (restore.applyOffset) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('已同步手机端进度'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      if (!restore.consumePending) {
        _pendingWebServiceRestore = null;
        return;
      }
      final consumed =
          await WebServiceReaderService.consumePendingRemoteProgress(
            cacheDao,
            bookUrl: widget.book.bookUrl,
            expectedBinding: expectedBinding,
          );
      if (consumed &&
          mounted &&
          _webServiceRestoreGeneration == restoreGeneration &&
          identical(_webServiceBinding, expectedBinding) &&
          identical(_pendingWebServiceRestore, restore)) {
        _pendingWebServiceRestore = null;
      }
    });
  }

  Future<String> _readChapterContentForPreview(int chapterIndex) async {
    if (_onlineChapters != null && chapterIndex < _onlineChapters!.length) {
      final source = _activeSource;
      final onlineChapter = _onlineChapters![chapterIndex];
      if (_webServiceBinding == null) {
        final cached = _preloader.getCachedContent(onlineChapter);
        if (cached != null && cached.isNotEmpty) return cached;
      }
      final webServiceContent = await _loadWebServiceChapterContent(
        chapter: onlineChapter,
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
      // EPUB 阶段化构建期间与正文路径同样经 worker 取章文本（边界预览、
      // 字数预载共用此入口），避免读到占位偏移。
      if (_isLocalEpubBook) {
        return await _requestEpubBuildChapter(chapterIndex) ??
            _readerService.readChapterContent(
              widget.book,
              _chapters[chapterIndex],
              encoding: _encodingFromCharset(_currentCharset),
              silent: true,
            );
      }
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
      _config.fontFamily,
      _config.lineHeight,
      _config.paragraphSpacing,
      _config.indentSource.name,
      _config.lineHeightSource.name,
      _config.paragraphSpacingSource.name,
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
    bool isActive() =>
        mounted &&
        generation == _boundaryPreviewGeneration &&
        _boundaryPreviewChapters().contains(chapterIndex) &&
        cacheKey == _boundaryPreviewKey(chapterIndex, size);
    if (!isActive()) return const [];
    final cleanedContent = _prepareChapterContent(
      content,
      title,
      bodyRules: bodyRules,
    );
    final paths = EpubImageMarker.extract(
      cleanedContent,
    ).map((m) => m.path).toSet();
    _boundaryPreviewImagePaths[cacheKey] = paths;
    try {
      final imageGeneration = _epubImageLoadGeneration;
      await _loadEpubInlineImages(
        cleanedContent,
        retainExisting: true,
        isActive: isActive,
      );
      // A normal chapter load can supersede image decoding while the preview
      // is still in the navigation window. Do not cache pages without its images.
      if (!isActive() || imageGeneration != _epubImageLoadGeneration) {
        return const [];
      }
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
        _boundaryPreviewPages.removeWhere(
          (key, value) =>
              key != cacheKey && value.pages.first.chapterIndex == chapterIndex,
        );
        _boundaryPreviewPages[cacheKey] = _BoundaryPreview(
          content: cleanedContent,
          pages: pages,
        );
      }
      return pages;
    } finally {
      if (identical(_boundaryPreviewImagePaths[cacheKey], paths)) {
        _boundaryPreviewImagePaths.remove(cacheKey);
      }
      _schedulePreviewTrim();
    }
  }

  // ReadView can show the current page and two boundary chapters each way.
  // Keep those owners until the new frame has replaced any outgoing painter.
  Set<int> _boundaryPreviewChapters() {
    final keep = <int>{_currentChapterIndex};
    var previous = _currentChapterIndex;
    var next = _currentChapterIndex;
    for (var i = 0; i < 2; i++) {
      final p = _findPreviousChapterIndex(previous);
      if (p != null) {
        keep.add(p);
        previous = p;
      }
      final n = _findNextChapterIndex(next);
      if (n != null) {
        keep.add(n);
        next = n;
      }
    }
    return keep;
  }

  void _schedulePreviewTrim() {
    if (!mounted || _previewTrimScheduled) return;
    _previewTrimScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _previewTrimScheduled = false;
      if (mounted) _trimBoundaryPreviews();
    });
  }

  void _trimBoundaryPreviews() {
    final keep = _boundaryPreviewChapters();
    _boundaryPreviewPages.removeWhere(
      (_, value) => !keep.contains(value.pages.first.chapterIndex),
    );
    final paths = <String>{
      ...EpubImageMarker.extract(_currentContent).map((m) => m.path),
      for (final preview in _boundaryPreviewPages.values)
        ...EpubImageMarker.extract(preview.content).map((m) => m.path),
      for (final pending in _boundaryPreviewImagePaths.values) ...pending,
      for (final p in _pages)
        for (final line in p.lines) ...[
          ?line.imagePath,
          for (final c in line.chars) ?c.inlineImage?.path,
        ],
    };
    for (final path in _epubInlineImages.keys.toList()) {
      if (!paths.contains(path)) {
        _retireReaderImage(_epubInlineImages.remove(path));
      }
    }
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
    if (!_hasReadyReaderPage) return null;
    final generation = _chapterLoadGeneration;
    if (_currentPageIndex < _pages.length - 1) {
      return _pages[_currentPageIndex + 1];
    }
    final targetIndex = _nextChapterTargetIndex();
    if (targetIndex == null) return null;
    final pages = await _loadBoundaryPreviewPages(targetIndex);
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
    return pages.isEmpty ? null : pages.first;
  }

  Future<TextPage?> _resolvePreviousBoundaryPage() async {
    if (!_hasReadyReaderPage) return null;
    final generation = _chapterLoadGeneration;
    if (_currentPageIndex > 0) {
      return _pages[_currentPageIndex - 1];
    }
    final targetIndex = _findPreviousChapterIndex(_currentChapterIndex);
    if (targetIndex == null) return null;
    final pages = await _loadBoundaryPreviewPages(targetIndex);
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
    return pages.isEmpty ? null : pages.last;
  }

  Future<TextPage?> _resolveNextSecondaryBoundaryPage() async {
    if (!_hasReadyReaderPage) return null;
    final generation = _chapterLoadGeneration;
    if (_currentPageIndex < _pages.length - 2) {
      return _pages[_currentPageIndex + 2];
    }
    final nextIndex = _nextChapterTargetIndex();
    if (nextIndex == null) return null;
    final nextPages = await _loadBoundaryPreviewPages(nextIndex);
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
    if (_currentPageIndex == _pages.length - 2) {
      return nextPages.isEmpty ? null : nextPages.first;
    }
    if (nextPages.length > 1) return nextPages[1];
    final afterNextIndex = _findNextChapterIndex(nextIndex);
    if (afterNextIndex == null) return null;
    final afterNextPages = await _loadBoundaryPreviewPages(afterNextIndex);
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
    return afterNextPages.isEmpty ? null : afterNextPages.first;
  }

  Future<TextPage?> _resolvePreviousSecondaryBoundaryPage() async {
    if (!_hasReadyReaderPage) return null;
    final generation = _chapterLoadGeneration;
    if (_currentPageIndex > 1) {
      return _pages[_currentPageIndex - 2];
    }
    final previousIndex = _findPreviousChapterIndex(_currentChapterIndex);
    if (previousIndex == null) return null;
    final previousPages = await _loadBoundaryPreviewPages(previousIndex);
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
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
    if (!_hasReadyReaderPage || generation != _chapterLoadGeneration) {
      return null;
    }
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
    _schedulePreviewTrim();
    final source = _activeSource;
    if (source == null && _webServiceBinding == null) return;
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
      if (_webServiceBinding != null) {
        _configureWebServicePreloader(_webServiceBinding!);
      } else if (source != null) {
        _preloader.configure(
          source: source,
          book: widget.book,
          cacheDao: _cacheDao,
          preloadCount: _config.preloadCount,
          contentLoader: _webServicePreloadLoader(),
          onSourceVariablesStored: _persistSourceVariables,
        );
      }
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

  /// 现算一份当前位置快照给 BookmarkController 用。
  ///
  /// 没有有效章节时返回 null，调用方按「当前页无书签」处理。
  ReaderPagePosition? _currentPagePosition() {
    if (_chapterCount == 0 || _currentChapterIndex >= _chapterCount) {
      return null;
    }
    final hasPage = _currentPageIndex >= 0 && _currentPageIndex < _pages.length;
    return ReaderPagePosition(
      chapterName: _chapterTitle(_currentChapterIndex),
      chapters: _bookmarkCtl.bookmarks.isEmpty ? null : _bookmarkLookup,
      chapterIndex: _currentChapterIndex,
      pageIndex: _currentPageIndex,
      pageStartOffset: hasPage ? _pages[_currentPageIndex].startOffset : null,
      nextPageStartOffset: hasPage && _currentPageIndex < _pages.length - 1
          ? _pages[_currentPageIndex + 1].startOffset
          : null,
    );
  }

  /// 轻量分页：仅用当前内容重新排版（不读磁盘），用于设置预览
  void _repaginateForPreview() {
    if (_readerLoadBlocksInput) return;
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
    if (_readerLoadBlocksInput ||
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
      if (_readerLoadBlocksInput ||
          _currentContent.isEmpty ||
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
  int _progressSaveEpoch = 0;

  /// 保存当前页码到会话记录和数据库（串行化，避免并发写入竞态）
  Future<void> _saveCurrentPosition({
    bool observeWebService = false,
    bool chapterChanged = false,
  }) async {
    if (_isEncodingTocScanning || !_hasReadyReaderPage) return;
    if (_webServiceBinding != null &&
        _webServiceDirectoryReady &&
        !_webServiceVisibleContentReady) {
      return;
    }
    if (observeWebService) {
      _observeWebServiceProgress(chapterChanged: chapterChanged);
    }
    final saveEpoch = _progressSaveEpoch;
    final chapterIndex = _currentChapterIndex;
    final pageIndex = _currentPageIndex;
    final title = _onlineChapters != null
        ? _onlineChapters![chapterIndex].title
        : _chapters[chapterIndex].title;
    final preview = _activeEpubPreview;
    if (preview?.chapterIndex == _currentChapterIndex) {
      preview!.requestedOffset = null;
    }
    _chapterPagePositions[chapterIndex] = pageIndex;
    final startOffset = _currentPageStartOffset();
    if (startOffset != null) {
      _chapterStartOffsets[chapterIndex] = startOffset;
    }

    // 等待上一次保存完成后再执行，确保写入顺序与调用顺序一致
    final previous = _pendingSave;
    final completer = Completer<void>();
    _pendingSave = completer.future;
    if (previous != null) await previous;

    // 在 dispose 中调用时 context 可能已失效
    if (!mounted || saveEpoch != _progressSaveEpoch) {
      completer.complete();
      return;
    }

    try {
      final bookDao = BookDao(_db);
      await bookDao.updateBookProgress(
        widget.book.bookUrl,
        chapterIndex,
        pageIndex,
        title,
      );
      if (!mounted || saveEpoch != _progressSaveEpoch) return;
      // 同步更新书架 Provider 中的内存 Book 对象，确保返回时位置正确
      try {
        _bookshelfProvider.updateBookProgress(
          widget.book.bookUrl,
          chapterIndex,
          pageIndex,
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
  ///
  /// 纯计算、不自己 setState——调用方都是在自己的 setState 里连着页码一起改的，
  /// 保持同帧，否则会闪出一帧「页码已变、书签图标还是旧的」。
  void _updateBookmarkState() {
    _bookmarkCtl.refreshCurrentPageState(_currentPagePosition());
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
    // 章节与页码使用初始化时选定的同一持久化来源。
    if (_currentChapterIndex == _restoredChapterIndex) {
      return _restoredChapterPos.clamp(0, _pages.length - 1);
    }
    return 0;
  }

  Future<void> _nextPage() async {
    if (!_hasReadyReaderPage) return;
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
      _saveCurrentPosition(observeWebService: true);
    } else {
      await _nextChapter(
        useBoundaryPreview: _config.flipStyle == PageFlipStyle.scroll,
      );
    }
  }

  Future<void> _previousPage() async {
    if (!_hasReadyReaderPage) return;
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
      _saveCurrentPosition(observeWebService: true);
    } else {
      await _previousChapter(
        goToLastPage: true,
        useBoundaryPreview: _config.flipStyle == PageFlipStyle.scroll,
      );
    }
  }

  void _jumpToPageByProgress(double value) {
    if (!_hasReadyReaderPage) return;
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
    _saveCurrentPosition(observeWebService: true);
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
    if (_isChapterTransitioning || _readerLoadBlocksInput) return;
    LogHelper.debug(
      '[Reader] 下一章: 当前=$_currentChapterIndex, 总数=$_chapterCount',
    );
    final targetIndex = _nextChapterTargetIndex(consumeBackgroundScan: true);
    if (targetIndex == null) return;
    _webServiceUserNavigated = true;

    _invalidateEpubPreview();
    final navigationGeneration = ++_chapterNavigationGeneration;
    final sourceChapter = _currentChapterIndex;
    final sourceLoadGeneration = _chapterLoadGeneration;
    bool isNavigationActive() =>
        mounted &&
        navigationGeneration == _chapterNavigationGeneration &&
        sourceChapter == _currentChapterIndex &&
        sourceLoadGeneration == _chapterLoadGeneration;
    _isChapterTransitioning = true;
    try {
      _BoundaryPreview? preview;
      if (useBoundaryPreview) {
        preview = _cachedBoundaryPreview(targetIndex);
        if (preview == null) {
          await _loadBoundaryPreviewPages(targetIndex);
          if (!isNavigationActive()) return;
          preview = _cachedBoundaryPreview(targetIndex);
        }
      }
      if (!isNavigationActive()) return;

      await _saveCurrentPosition();
      if (!isNavigationActive()) return;
      if (preview != null) {
        setState(() {
          _currentChapterIndex = targetIndex;
          _currentContent = preview!.content;
          _pages = preview.pages;
          _webServiceVisibleContentReady = true;
          _currentPageIndex = 0;
          _isLoading = false;
          _updateBookmarkState();
        });
        _triggerPreload();
        _countPageWords();
        _observeWebServiceProgress(chapterChanged: true);
        return;
      }

      setState(() {
        _freezeReaderDisplay();
        _currentChapterIndex = targetIndex;
        _isLoading = true;
      });
      await _loadChapterContent(syncAfterLoad: true);
    } finally {
      if (navigationGeneration == _chapterNavigationGeneration) {
        _isChapterTransitioning = false;
      }
    }
  }

  Future<void> _previousChapter({
    bool goToLastPage = false,
    bool useBoundaryPreview = false,
  }) async {
    if (_isChapterTransitioning || _readerLoadBlocksInput) return;
    final prevIdx = _findPreviousChapterIndex(_currentChapterIndex);
    if (prevIdx == null) return;
    _webServiceUserNavigated = true;

    _invalidateEpubPreview();
    final navigationGeneration = ++_chapterNavigationGeneration;
    final sourceChapter = _currentChapterIndex;
    final sourceLoadGeneration = _chapterLoadGeneration;
    bool isNavigationActive() =>
        mounted &&
        navigationGeneration == _chapterNavigationGeneration &&
        sourceChapter == _currentChapterIndex &&
        sourceLoadGeneration == _chapterLoadGeneration;
    _isChapterTransitioning = true;
    try {
      _BoundaryPreview? preview;
      if (useBoundaryPreview) {
        preview = _cachedBoundaryPreview(prevIdx);
        if (preview == null) {
          await _loadBoundaryPreviewPages(prevIdx);
          if (!isNavigationActive()) return;
          preview = _cachedBoundaryPreview(prevIdx);
        }
      }
      if (!isNavigationActive()) return;

      await _saveCurrentPosition();
      if (!isNavigationActive()) return;
      if (preview != null) {
        setState(() {
          _currentChapterIndex = prevIdx;
          _currentContent = preview!.content;
          _pages = preview.pages;
          _webServiceVisibleContentReady = true;
          _currentPageIndex = goToLastPage ? _pages.length - 1 : 0;
          _isLoading = false;
          _updateBookmarkState();
        });
        _triggerPreload();
        _countPageWords();
        _observeWebServiceProgress(chapterChanged: true);
        return;
      }

      setState(() {
        _freezeReaderDisplay();
        _currentChapterIndex = prevIdx;
        _isLoading = true;
      });
      await _loadChapterContent(
        goToLastPage: goToLastPage,
        syncAfterLoad: true,
      );
    } finally {
      if (navigationGeneration == _chapterNavigationGeneration) {
        _isChapterTransitioning = false;
      }
    }
  }

  void _toggleMenu() {
    if (_readerLoadBlocksInput) return;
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
        _requestKeyboardPageTurn(forward: true);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.pageUp:
        _requestKeyboardPageTurn(forward: false);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.space:
        _requestKeyboardPageTurn(forward: true);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.escape:
        // 全屏优先于退出阅读：全屏时按 Esc 是「退出全屏」而不是「退出这本书」，
        // 否则全屏下想回到窗口模式只能靠再按一次 F11，不符合习惯。
        if (_fullScreen.isFullScreen) {
          unawaited(_fullScreen.toggle());
          return KeyEventResult.handled;
        } else if (_showMenu) {
          _hideMenu();
          return KeyEventResult.handled;
        } else {
          unawaited(_exitReader());
          return KeyEventResult.handled;
        }

      case LogicalKeyboardKey.f11:
        unawaited(_fullScreen.toggle());
        return KeyEventResult.handled;

      default:
        break;
    }

    return KeyEventResult.ignored;
  }

  void _requestKeyboardPageTurn({required bool forward}) {
    if (_config.flipStyle == PageFlipStyle.simulation &&
        !_showMenu &&
        !_readerLoadBlocksInput &&
        _hasReadyReaderPage) {
      _simulationTurnRequests.value = SimulationTurnRequest(
        forward: forward,
        serial: ++_simulationTurnSerial,
      );
      return;
    }
    if (forward) {
      unawaited(_nextPage());
    } else {
      unawaited(_previousPage());
    }
  }

  @override
  Widget build(BuildContext context) {
    final moon = MoonThemeTokens.maybeOf(context) != null;
    final displayConfig =
        _chapterDisplaySnapshot?.displayConfig ??
        (moon ? _moonDisplayConfig() : _config);
    final revealNavigationScene = _showNavigationPanel && moon;
    final revealSettingsScene = _settingsOverlayKey != null;
    final chromeLayout = moon && _showMenu ? readerChromeLayout(context) : null;
    final revealOverlayScene =
        revealNavigationScene || revealSettingsScene || chromeLayout != null;
    return MoonReaderWindowBinding(
      style: moon
          ? (
              ink:
                  _displaySceneImage?.endsWith('/moon_lake.png') != true &&
                      MoonSceneScope.needsTextBackingOf(context)
                  ? ReaderColors.defaultText
                  : Colors.white,
              rawScene: true,
            )
          : null,
      child: Focus(
        focusNode: _focusNode,
        onKeyEvent: _handleKeyEvent,
        autofocus: true,
        child: PopScope(
          canPop: _allowReaderPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_exitReader());
          },
          child: Scaffold(
            backgroundColor:
                revealOverlayScene || displayConfig.useAppBackground
                ? Colors.transparent
                : displayConfig.effectiveBackgroundColor,
            body: LayoutBuilder(
              builder: (context, constraints) {
                final overlayKey = _settingsOverlayKey;
                if (overlayKey != null) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _syncSettingsClip(overlayKey),
                  );
                }
                // 确保布局完成后再渲染内容
                if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
                  return const SizedBox.shrink();
                }
                _scheduleReflow(
                  Size(constraints.maxWidth, constraints.maxHeight),
                );
                return AbsorbPointer(
                  key: const ValueKey('reader-chapter-loading-input-blocker'),
                  absorbing: _readerLoadBlocksInput,
                  child: GestureDetector(
                    onTap: _toggleMenu,
                    behavior: HitTestBehavior.translucent,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Reveal the shared scene beneath Moon overlays. Only paint
                        // is excluded: the full-sized ReadView stays mounted.
                        ClipPath(
                          key: _readerForegroundKey,
                          clipper: _ReaderForegroundClipper(
                            left: revealNavigationScene
                                ? _navigationDrawerWidth(
                                    MediaQuery.sizeOf(context).width,
                                  )
                                : 0,
                            settings: _settingsOverlayRect,
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipPath(
                                key: const ValueKey(
                                  'reader-toolbar-paper-clip',
                                ),
                                clipper: _ReaderForegroundClipper(
                                  left: 0,
                                  top: chromeLayout?.topHeight ?? 0,
                                  bottom:
                                      chromeLayout?.bottomHeightFor(
                                        playing:
                                            _ttsProvider.isPlaying ||
                                            _ttsProvider.isPaused,
                                      ) ??
                                      0,
                                  side:
                                      chromeLayout != null &&
                                          !_showNavigationPanel
                                      ? Rect.fromLTWH(
                                          0,
                                          MediaQuery.sizeOf(context).height *
                                                  ReaderChromeLayout
                                                      .sideCenterFraction -
                                              chromeLayout.sideHeight / 2,
                                          chromeLayout.sideWidth,
                                          chromeLayout.sideHeight,
                                        )
                                      : null,
                                ),
                                child: ColoredBox(
                                  color: displayConfig.effectiveBackgroundColor,
                                  // 透明 Scaffold 只用于露出控件下的共享场景。
                                  // 正文保留 bb5729e 的 Scaffold 底色合成，尤其是半透明纸色。
                                  child: ColoredBox(
                                    color:
                                        revealOverlayScene &&
                                            !displayConfig.useAppBackground
                                        ? displayConfig.effectiveBackgroundColor
                                        : Colors.transparent,
                                    child: _buildReadView(displayConfig),
                                  ),
                                ),
                              ),
                              if (_showMenu) _buildTopBar(),
                              if (_showMenu && !_showNavigationPanel)
                                _buildLeftNavButton(),
                              if (_isProcessingRules) _buildProcessingOverlay(),
                              _buildBottomArea(),
                              if (_pages.isNotEmpty && !_isLoading)
                                _buildProgressText(),
                            ],
                          ),
                        ),
                        // 导航面板覆盖层（从左侧滑出）
                        if (_showNavigationPanel) _buildNavigationOverlay(),
                        // 搜索模式浮层
                        if (_currentSearchKeyword.isNotEmpty)
                          ClipPath(
                            clipper: _ReaderForegroundClipper(
                              left: 0,
                              settings: _settingsOverlayRect,
                            ),
                            child: Stack(children: [_buildSearchModeBar()]),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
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

  bool get _readerLoadBlocksInput =>
      _exitReaderInProgress || _isLoading || _chapterDisplaySnapshot != null;

  bool get _hasReadyReaderPage =>
      !_readerLoadBlocksInput &&
      _currentChapterIndex >= 0 &&
      _currentChapterIndex < _chapterCount &&
      _currentPageIndex >= 0 &&
      _currentPageIndex < _pages.length &&
      _pages[_currentPageIndex].chapterIndex == _currentChapterIndex;

  void _freezeReaderDisplay() {
    if (!_readerImagesDisposed) _readerTurnInvalidations.value++;
    if (!_hasReadyReaderPage) return;
    final displayConfig = MoonThemeTokens.maybeOf(context) != null
        ? _moonDisplayConfig()
        : _config;
    final onlineChapter =
        _webServiceBinding != null &&
            _webServiceDirectoryReady &&
            _webServiceVisibleContentReady &&
            _onlineChapters != null &&
            _currentChapterIndex < _onlineChapters!.length
        ? _onlineChapters![_currentChapterIndex]
        : null;
    final visiblePage = _pages[_currentPageIndex];
    _chapterDisplaySnapshot = _ReaderDisplaySnapshot(
      pages: List.unmodifiable(_pages),
      chapterIndex: _currentChapterIndex,
      pageIndex: _currentPageIndex,
      remoteChapterIndex: onlineChapter == null || onlineChapter.isVolume
          ? null
          : onlineChapter.remoteChapterIndex,
      remoteCharOffset: onlineChapter == null || onlineChapter.isVolume
          ? null
          : visiblePage.startOffset,
      remoteChapterTitle: onlineChapter?.title,
      displayConfig: displayConfig,
      view: _createReadView(
        displayConfig,
        inlineImages: Map.unmodifiable(_epubInlineImages),
      ),
    );
  }

  void _clearReaderDisplaySnapshot() {
    _chapterDisplaySnapshot = null;
    _scheduleReaderImageRelease();
  }

  ReadConfig _readViewDisplayConfig(ReadConfig displayConfig) =>
      _bgImage == null &&
          _config.backgroundColor == Colors.transparent &&
          displayConfig.backgroundImagePath != null
      ? displayConfig.copyWith(
          backgroundColor: _config.showNightModeColors
              ? const Color(0xFF19365D)
              : const Color(0xFFF7FAFC),
        )
      : displayConfig;

  Widget _buildReadView(ReadConfig displayConfig) {
    final snapshot = _chapterDisplaySnapshot;
    final waiting = _readerLoadBlocksInput;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (snapshot != null)
          snapshot.view
        else if (!_isLoading && _pages.isNotEmpty)
          _createReadView(displayConfig)
        else
          CustomPaint(
            // Use the exact same background painter and resolved config as a
            // normal page; placeholders introduce no second palette or blend.
            painter: TextPagePainter(
              page: const TextPage(lines: [], pageIndex: 0, chapterIndex: 0),
              config: _readViewDisplayConfig(displayConfig),
              backgroundImage: displayConfig.backgroundImagePath == null
                  ? null
                  : _bgImage,
              drawContent: false,
            ),
            child: _isLoading
                ? const SizedBox.expand()
                : _buildReaderPlaceholder(),
          ),
        if (waiting)
          Center(
            key: const ValueKey('reader-chapter-loading'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  _loadingMessage,
                  style: TextStyle(color: displayConfig.effectiveTextColor),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildReaderPlaceholder() {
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
            Text(
              _chapterLoadError ?? '章节内容为空',
              style: const TextStyle(color: Colors.grey),
            ),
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

    return const SizedBox.shrink();
  }

  ReadView _createReadView(
    ReadConfig displayConfig, {
    Map<String, ui.Image>? inlineImages,
  }) {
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
      config: _readViewDisplayConfig(displayConfig),
      backgroundImage: displayConfig.backgroundImagePath == null
          ? null
          : _bgImage,
      inlineImages: inlineImages ?? _epubInlineImages,
      onNextPage: _nextPage,
      onPreviousPage: _previousPage,
      simulationTurnRequests: _simulationTurnRequests,
      turnInvalidations: _readerTurnInvalidations,
      onToggleMenu: _toggleMenu,
      onUserInteraction: _pausePreloadingForInteraction,
      onLinkTap: _handleEpubLinkTap,
      epubLinkHighlight: _epubLinkHighlight,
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
        if (_readerLoadBlocksInput) return;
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
    _wordCountPreloadGeneration++;
    _wordCounts.invalidate();
    await _loadChapterContent();
    if (mounted && _onlineChapters == null) _startWordCountPreload();
  }

  Future<void> _handleEpubLinkTap(String target) async {
    if (!_hasReadyReaderPage || !_isLocalEpubBook) return;
    final request = ++_epubLinkRequest;
    final sourceChapter = _currentChapterIndex;
    final sourcePage = _currentPageIndex;
    final sourceLoadGeneration = _chapterLoadGeneration;
    _clearEpubLinkHighlight();
    bool isSourceActive() =>
        mounted &&
        request == _epubLinkRequest &&
        sourceChapter == _currentChapterIndex &&
        sourcePage == _currentPageIndex &&
        sourceLoadGeneration == _chapterLoadGeneration;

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
      await _jumpToEpubAnchorPage(targetPage, target);
      return;
    }

    final targetPath = target.substring(0, separator);
    final fragmentId = target.substring(separator + 1);
    final marker = EpubAnchorMarker.encode(
      fragmentId,
      documentPath: targetPath,
    );
    // 阶段化构建期间脚注/跨章引用依赖完整缓存与真实偏移：等待整书构建
    // 完成（等待者被释放前 _chapters 已刷新为真实偏移），不返回误导结果。
    if (_isLocalEpubBook && _epubBuildActive && _epubBuildDone != null) {
      await _epubBuildDone;
      if (!isSourceActive()) return;
    }
    final targetChapterIndex = await _readerService.findEpubAnchorChapter(
      widget.book,
      _chapters,
      marker,
    );
    if (!isSourceActive()) return;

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
      if (!isSourceActive()) return;
      setState(() {
        _freezeReaderDisplay();
        _currentChapterIndex = targetChapterIndex;
        _currentPageIndex = 0;
        _isLoading = true;
      });
      await _loadChapterContent();
      if (!mounted ||
          request != _epubLinkRequest ||
          _currentChapterIndex != targetChapterIndex ||
          _isLoading) {
        return;
      }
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
    await _jumpToEpubAnchorPage(loadedTargetPage, target);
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

  void _clearEpubLinkHighlight() {
    _epubLinkHighlightTimer?.cancel();
    _epubLinkHighlightTimer = null;
    _epubLinkHighlight.value = null;
  }

  Future<void> _jumpToEpubAnchorPage(int pageIndex, String target) async {
    if (!mounted ||
        !_hasReadyReaderPage ||
        pageIndex < 0 ||
        pageIndex >= _pages.length) {
      return;
    }
    final pages = _pages;
    final request = _epubLinkRequest;
    final sourceChapter = _currentChapterIndex;
    final sourceLoadGeneration = _chapterLoadGeneration;
    final sourcePage = _currentPageIndex;
    final lineIndex = pages[pageIndex].anchorLineForTarget(target);
    String? listItemId;
    if (lineIndex != null &&
        pages[pageIndex].lines[lineIndex].listItem != null) {
      try {
        listItemId = await EpubParser().listItemForAnchor(
          File(widget.book.bookUrl.replaceFirst(AppConstants.localScheme, '')),
          target,
        );
      } catch (e) {
        LogHelper.warning('[EPUB] 无法核实引用列表范围，保留段落反馈', error: e);
      }
    }
    if (!mounted ||
        !_hasReadyReaderPage ||
        sourceChapter != _currentChapterIndex ||
        sourceLoadGeneration != _chapterLoadGeneration ||
        request != _epubLinkRequest ||
        !identical(_pages, pages) ||
        sourcePage != _currentPageIndex) {
      return;
    }
    setState(() {
      _pages = TextPage.withReferenceHighlight(
        pages,
        target,
        listItemId: listItemId,
      );
      _currentPageIndex = pageIndex;
      _updateBookmarkState();
    });
    // 只有既有定位流程确认成功才反馈；到期只重绘正文，不重建整个阅读页。
    if (_pages[pageIndex].anchorLineForTarget(target) != null) {
      _epubLinkHighlight.value = target;
      _epubLinkHighlightTimer = Timer(
        const Duration(seconds: 2),
        _clearEpubLinkHighlight,
      );
    }
    _countPageWords();
    unawaited(_saveCurrentPosition());
  }

  Widget _buildTopBar() {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: ReaderTopToolbar(
          bookName: widget.book.name,
          chapterTitle: _chapterCount > 0
              ? _chapterTitle(_currentChapterIndex)
              : '',
          bookmarked: _bookmarkCtl.isCurrentPageBookmarked,
          onBack: () => unawaited(_exitReader()),
          onDirectory: _openNavigationPanel,
          onBookmark: _addBookmark,
          onMore: _showMoreMenu,
          onRefresh: widget.source != null ? _refreshCurrentChapter : null,
          onCache: widget.source != null ? _showBatchCacheDialog : null,
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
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
          color: colors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back, color: colors.onSurface),
              tooltip: '返回书架',
              onPressed: () => unawaited(_exitReader()),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.book.name,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.source != null) ...[
              IconButton(
                icon: Icon(Icons.refresh, color: colors.onSurface),
                tooltip: '刷新正文',
                onPressed: _refreshCurrentChapter,
              ),
              IconButton(
                icon: Icon(Icons.download, color: colors.onSurface),
                tooltip: '批量缓存',
                onPressed: _showBatchCacheDialog,
              ),
            ],
            IconButton(
              icon: Icon(
                _bookmarkCtl.isCurrentPageBookmarked
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                color: colors.onSurface,
              ),
              tooltip: _bookmarkCtl.isCurrentPageBookmarked ? '取消书签' : '添加书签',
              onPressed: _addBookmark,
            ),
            // 朗读与听书悬浮窗的开关在底部菜单（对齐上游把「朗读」放在底部的
            // 做法）。顶栏只保留刷新、缓存、书签这些偶尔用一次的操作。
            IconButton(
              icon: Icon(Icons.more_vert, color: colors.onSurface),
              tooltip: '更多',
              onPressed: _showMoreMenu,
            ),
          ],
        ),
      ),
    );
  }

  /// 屏幕底部区域：朗读控制条叠在底部菜单之上，两者纵向堆叠而非互相遮挡。
  ///
  /// 原先它们各自 `Positioned(bottom: 0)`，控制条在 Stack 里排在后面，于是
  /// 朗读时打开菜单，控制条会盖住整行底部按钮——包括用来收起它自己的那个开关。
  Widget _buildBottomArea() {
    if (!_showMenu && !_showTtsControlBar) return const SizedBox.shrink();
    if (MoonThemeTokens.maybeOf(context) != null) {
      final layout = readerChromeLayout(context);
      return Positioned(
        key: const ValueKey('reader-bottom-area'),
        bottom: _showMenu ? 0 : (layout.compact ? 24 : 40),
        left: 0,
        right: 0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_showTtsControlBar) ...[
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: layout.compact ? 20 : 24,
                ),
                child: TtsControlBar(
                  onShowMoonSettings: _showTtsSettingsPanel,
                  onHide: () {
                    if (mounted) setState(() => _showTtsControlBar = false);
                  },
                ),
              ),
              if (_showMenu) SizedBox(height: layout.compact ? 10 : 12),
            ],
            if (_showMenu)
              Consumer<TtsProvider>(
                builder: (context, tts, _) {
                  final isPlaying =
                      tts.state == TtsState.playing ||
                      tts.state == TtsState.paused;
                  return ValueListenableBuilder<bool>(
                    valueListenable: LyricsOverlayService.visibilityListenable,
                    builder: (context, overlayVisible, _) =>
                        ReaderBottomToolbar(
                          page: _pages.isEmpty ? 0 : _currentPageIndex + 1,
                          totalPages: _pages.length,
                          chapterTitle: _chapterCount > 0
                              ? _chapterTitle(_currentChapterIndex)
                              : '',
                          playing: isPlaying,
                          controlBarVisible: _showTtsControlBar,
                          overlayVisible: overlayVisible,
                          onProgress: _jumpToPageByProgress,
                          onPrevious: _previousChapter,
                          onNext: _nextChapter,
                          onDirectory: _openNavigationPanel,
                          onInfo: _goToBookInfo,
                          onSearch: () {
                            _navSearchKeyword = '';
                            setState(() {
                              _showNavigationPanel = true;
                              _navInitialTab = 2;
                            });
                          },
                          onTts: isPlaying ? _stopTts : _startTts,
                          onControlBar: () => setState(
                            () => _showTtsControlBar = !_showTtsControlBar,
                          ),
                          onOverlay: _toggleLyricsOverlay,
                          onSettings: _showSettingsPanel,
                        ),
                  );
                },
              ),
          ],
        ),
      );
    }
    return Positioned(
      // 加载时右下角进度文字会移除；同为 Positioned 的无 key 子节点会
      // 被 Stack 按位置错配，销毁正在按下的菜单按钮并把点击交给外层。
      key: const ValueKey('reader-bottom-area'),
      bottom: 0,
      left: 0,
      right: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_showTtsControlBar)
            TtsControlBar(
              onHide: () {
                if (!mounted) return;
                setState(() => _showTtsControlBar = false);
              },
            ),
          if (_showMenu) _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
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
                style: TextStyle(color: colors.onSurface, fontSize: 12),
              ),
              Expanded(
                child: Slider(
                  value: _pages.isEmpty
                      ? 0
                      : (_currentPageIndex + 1) / _pages.length,
                  activeColor: colors.primary,
                  inactiveColor: colors.outlineVariant,
                  onChanged: _jumpToPageByProgress,
                ),
              ),
              Text(
                '${_pages.length}',
                style: TextStyle(color: colors.onSurface, fontSize: 12),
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
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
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
          _buildBottomActionRow(),
        ],
      ),
    );
  }

  /// 底部图标行。
  ///
  /// 平时六个按钮；朗读中在「停止」后面插入「控制条」开关，共七个。所有按钮都
  /// 是 Row 的直接子节点，spaceEvenly 才能均匀分布——若把某两个包进内层 Row，
  /// 它们会被当成一个槽位，朗读时间距就会歪。
  Widget _buildBottomActionRow() {
    return Consumer<TtsProvider>(
      builder: (context, tts, _) {
        final isPlaying =
            tts.state == TtsState.playing || tts.state == TtsState.paused;
        return Row(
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
            _buildBottomButton(
              icon: isPlaying ? Icons.volume_up : Icons.volume_up_outlined,
              label: isPlaying ? '停止' : '朗读',
              isActive: isPlaying,
              onPressed: isPlaying ? _stopTts : _startTts,
            ),
            // 控制条自己带收起按钮，但收起后重新打开的入口原先只在「更多」菜单
            // 里，很难找到。它只在朗读时有意义，所以不常驻。
            if (isPlaying)
              _buildBottomButton(
                icon: _showTtsControlBar
                    ? Icons.visibility
                    : Icons.visibility_outlined,
                label: '控制条',
                isActive: _showTtsControlBar,
                onPressed: () =>
                    setState(() => _showTtsControlBar = !_showTtsControlBar),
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
        );
      },
    );
  }

  /// 左侧中间"☰" 按钮，菜单显示时出现
  Widget _buildLeftNavButton() {
    final moon = MoonThemeTokens.maybeOf(context);
    if (moon != null) {
      final layout = readerChromeLayout(context);
      return Positioned(
        left: ReaderChromeLayout.sideLeft,
        top:
            MediaQuery.sizeOf(context).height *
                ReaderChromeLayout.sideCenterFraction -
            layout.sideHeight / 2,
        child: ReaderSideEntry(onPressed: _openNavigationPanel),
      );
    }
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      child: Center(
        child: GestureDetector(
          onTap: _openNavigationPanel,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 6),
            decoration: BoxDecoration(
              color: moon?.surface ?? Colors.black54,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: Icon(
              Icons.arrow_forward_ios,
              color: moon?.ink ?? Colors.white,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }

  /// 左侧导航覆盖层；Moon 只在目录面板内承托，不压暗露出的正文。
  double _navigationDrawerWidth(double screenWidth) =>
      MoonThemeTokens.maybeOf(context) != null
      ? ReaderNavigationLayout.widthForViewport(screenWidth)
      : (screenWidth * .82)
            .clamp(280.0, 420.0)
            .clamp(0.0, screenWidth)
            .toDouble();

  Widget _buildNavigationOverlay() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth = _navigationDrawerWidth(screenWidth);

    return Container(
      key: const ValueKey('reader-navigation-overlay'),
      color: MoonThemeTokens.maybeOf(context) != null
          ? Colors.transparent
          : Colors.black26,
      child: Row(
        children: [
          SizedBox(
            width: drawerWidth,
            child: ReaderDrawer(
              key: _drawerKey,
              chapters: _onlineChapters ?? _chapters,
              isScanningChapters:
                  _onlineChapters == null &&
                  (_needsBackgroundScan ||
                      _isProcessingRules ||
                      _isEncodingTocScanning),
              currentChapterIndex: _currentChapterIndex,
              bookmarks: _bookmarkCtl.bookmarks,
              book: widget.book,
              chapterWordCounts: _wordCounts.counts,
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
                if (_exitReaderInProgress) return;
                _webServiceUserNavigated = true;
                _saveCurrentPosition();
                final navigationGeneration = ++_chapterNavigationGeneration;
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
                  if (!mounted ||
                      navigationGeneration != _chapterNavigationGeneration) {
                    return;
                  }
                  setState(() {
                    _freezeReaderDisplay();
                    _showNavigationPanel = false;
                    _currentChapterIndex = targetIndex;
                    _currentPageIndex = 0;
                    _isLoading = true;
                    _isChapterTransitioning = false;
                  });
                  _loadChapterContent(syncAfterLoad: true);
                });
              },
              onBookmarkTap: _jumpToBookmark,
              onBookmarkDelete: (int id) async {
                final provider = context.read<BookmarkProvider>();
                await provider.deleteBookmark(id);
                if (!mounted) return;
                await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
                if (!mounted) return;
                setState(() {
                  _bookmarkCtl.replaceAll(provider.bookmarks);
                  _updateBookmarkState();
                });
              },
              onSearchIncremental:
                  (keyword, onBatch, onDone, isCancelled) async {
                    _searchJumpRequest++;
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

  /// 在渲染帧结束后采集最终显示页，避免搜索／上一章末页的中间落点被计入。
  void _countPageWords() {
    if (_sessionPageScheduled) return;
    _sessionPageScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sessionPageScheduled = false;
      if (!mounted ||
          _isLoading ||
          _currentContent.trim().isEmpty ||
          _currentPageIndex < 0 ||
          _currentPageIndex >= _pages.length) {
        return;
      }
      final currentPage = _pages[_currentPageIndex];
      if (currentPage.chapterIndex != _currentChapterIndex ||
          currentPage.isEmpty) {
        return;
      }
      _updateSessionActivity();
      _session.start(
        db: _db,
        bookUrl: widget.book.bookUrl,
        bookName: widget.book.name,
      );
      if (_statsContentSource != _currentContent) {
        _statsContentSource = _currentContent;
        _statsDisplayText = page.displayTextForSearch(_currentContent);
      }
      final Object chapterKey;
      if (_onlineChapters != null) {
        chapterKey = ('online', _onlineChapters![_currentChapterIndex].url);
      } else if (_isLocalEpubBook) {
        // EPUB worker占位偏移随后会改变，目录顺序保持稳定。
        chapterKey = ('epub', _currentChapterIndex);
      } else {
        // TXT补全目录可能前插章节，源起点比章索引稳定。
        chapterKey = ('txt', _chapters[_currentChapterIndex].startByte);
      }
      var titleOffset = 0;
      for (final sourcePage in _pages.take(_currentPageIndex + 1)) {
        for (final line in sourcePage.lines) {
          if (line.isTitle && !line.isEpubStyled) {
            if (identical(sourcePage, currentPage)) {
              _session.addPageText(
                line.plainText,
                chapterKey: (chapterKey, 'title'),
                startOffset: titleOffset,
              );
            }
            titleOffset += line.plainText.length;
            continue;
          }
          if (!identical(sourcePage, currentPage) || line.isImage) continue;
          final start = line.startOffset.clamp(0, _statsDisplayText.length);
          var length = line.chars.fold(
            0,
            (sum, char) => sum + char.char.length,
          );
          // 自动缩进是排版生成的两个全角空格，不占源正文坐标。
          if (line.plainText.startsWith('　　') &&
              !_statsDisplayText.startsWith('　　', start)) {
            length -= 2;
          }
          final end = (start + length).clamp(start, _statsDisplayText.length);
          _session.addPageText(
            _statsDisplayText.substring(start, end),
            chapterKey: chapterKey,
            startOffset: start,
          );
        }
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Widget _buildBottomButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    // 朗读和听书悬浮窗是开关，激活时整个按钮（图标 + 文字）变蓝，
    // 和它们原先在顶栏时的高亮方式保持一致。
    bool isActive = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = isActive ? colors.primary : colors.onSurface;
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
        foregroundColor: Theme.of(context).colorScheme.onSurface,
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
          if (trailingIcon) ...[const SizedBox(width: 4), Icon(icon, size: 16)],
        ],
      ),
    );
  }

  void _addBookmark() async {
    if (_chapterCount == 0 || _currentChapterIndex >= _chapterCount) return;
    final chapterUrl = _chapterUrl(_currentChapterIndex);
    if (_bookmarkLookup.indexForUrl(chapterUrl) != _currentChapterIndex) return;

    final provider = context.read<BookmarkProvider>();
    final chapterName = _chapterTitle(_currentChapterIndex);

    // 查找当前页是否已有书签
    final position = _currentPagePosition();
    final existing = position == null
        ? null
        : _bookmarkCtl.bookmarkOnCurrentPage(position);

    if (existing != null) {
      // 已有 → 删除
      await provider.deleteBookmark(existing.id);
      if (!mounted) return;
      await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (mounted) {
        setState(() {
          _bookmarkCtl.replaceAll(provider.bookmarks);
          _updateBookmarkState();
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
          chapterUrl: chapterUrl,
          pageIndex: _currentPageIndex,
          pagePos: 'offset:${_currentPageStartOffset() ?? 0}',
          content: preview,
        ),
      );
      if (!mounted) return;
      await provider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (mounted) {
        setState(() {
          _bookmarkCtl.replaceAll(provider.bookmarks);
          _updateBookmarkState();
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
    if (_readerLoadBlocksInput) return;
    final chapterIndex = _bookmarkLookup.resolve(bookmark);
    if (chapterIndex == null) {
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
    _webServiceUserNavigated = true;
    setState(() {
      _freezeReaderDisplay();
      _currentChapterIndex = chapterIndex;
      _isLoading = true;
      _bookmarkCtl.requestJump(chapterIndex: chapterIndex, bookmark: bookmark);
    });
    _loadChapterContent(syncAfterLoad: true);
  }

  /// 显示导航面板（同时隐藏菜单）
  void _openNavigationPanel() {
    if (_readerLoadBlocksInput) return;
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
    if (_isEncodingTocScanning || !_hasReadyReaderPage) return;
    LogHelper.info(
      '[Reader][TTS] start button pressed: chapter=$_currentChapterIndex, page=$_currentPageIndex, pages=${_pages.length}',
    );
    if (!_showTtsControlBar && mounted) {
      setState(() => _showTtsControlBar = true);
    }
    unawaited(_startTtsSafely());
  }

  Future<void> _startTtsSafely() async {
    if (!mounted || _isEncodingTocScanning || !_hasReadyReaderPage) return;
    final loadGeneration = _chapterLoadGeneration;
    final chapterIndex = _currentChapterIndex;
    final directory = _chapters;
    final charset = _currentCharset;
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
      _ttsTracker.beginFrom(_currentPageStartOffset());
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
      if (!mounted ||
          _isEncodingTocScanning ||
          !_hasReadyReaderPage ||
          loadGeneration != _chapterLoadGeneration ||
          chapterIndex != _currentChapterIndex ||
          !identical(_chapters, directory) ||
          _currentCharset != charset) {
        return;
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
    _updateSessionActivity();
    final tts = _ttsProvider;
    final overlayVisible = LyricsOverlayService.isVisible;

    _maybeShowTtsFailure(tts);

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

    if (tts.state == TtsState.stopped &&
        tts.ttsCompletedNaturally &&
        _hasReadyReaderPage) {
      final loadGeneration = _chapterLoadGeneration;
      final chapterIndex = _currentChapterIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_hasReadyReaderPage ||
            loadGeneration != _chapterLoadGeneration ||
            chapterIndex != _currentChapterIndex) {
          return;
        }
        final nextIndex = _findNextChapterIndex(_currentChapterIndex);
        if (nextIndex != null) {
          _ttsTracker.requestAutoStartAfterChapterLoad();
          _nextChapter();
        }
      });
    }
  }

  /// 朗读失败时给用户一句能看懂的话，而不是「点了没声音也没提示」。
  ///
  /// 用 post-frame 排队：`notifyListeners()` 可能发生在 build 期间，直接弹
  /// SnackBar 会打断当前帧。同一条失败只提示一次（比对失败序号）。
  void _maybeShowTtsFailure(TtsProvider tts) {
    final failure = tts.lastFailure;
    if (failure == null || failure.serial == _shownTtsFailureSerial) return;
    _shownTtsFailureSerial = failure.serial;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(failure.message),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: '知道了',
              onPressed: messenger.hideCurrentSnackBar,
            ),
          ),
        );
    });
  }

  /// 正文跟随朗读位置翻页。
  ///
  /// 换算交给 [TtsPageTracker]，写 `_currentPageIndex` 留在这里——那个字段归
  /// 阅读页所有，Controller 只返回目标页码。
  void _syncReaderPageWithTts(TtsProvider tts) {
    if (!_hasReadyReaderPage) return;
    final sentenceIndex = tts.currentSentenceIndex;
    final targetPage = _ttsTracker.pageForCurrentSentence(
      pages: _pages,
      sentences: tts.sentences,
      currentSentenceIndex: sentenceIndex,
      currentPageIndex: _currentPageIndex,
      resolveStartPage: (offset) => _pageIndexForOffset(offset),
    );
    if (targetPage == null) return;

    LogHelper.debug(
      '[Reader][TTS] 正文跟随: sentence=$sentenceIndex page=$_currentPageIndex->$targetPage',
    );
    setState(() {
      _currentPageIndex = targetPage;
      _updateBookmarkState();
    });
    _countPageWords();
    unawaited(_saveCurrentPosition(observeWebService: true));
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

  /// 同一路径复用已解码图片或在途任务；显式刷新仍可重新读取文件。
  Future<void> _loadBackgroundImage({bool forceRefresh = false}) {
    final path = _config.backgroundImagePath;
    if (path == null || path.isEmpty) {
      _backgroundImageLoadGeneration++;
      _loadedBackgroundImagePath = null;
      _loadingBackgroundImagePath = null;
      _backgroundImageLoadTask = null;
      _replaceBackgroundImage(null);
      return Future.value();
    }
    if (!forceRefresh) {
      if (_loadingBackgroundImagePath == path &&
          _backgroundImageLoadTask != null) {
        return _backgroundImageLoadTask!;
      }
      if (_loadedBackgroundImagePath == path && _bgImage != null) {
        // A path change may still have an older decode in flight.
        _backgroundImageLoadGeneration++;
        _loadingBackgroundImagePath = null;
        _backgroundImageLoadTask = null;
        return Future.value();
      }
    }
    final generation = ++_backgroundImageLoadGeneration;
    _loadingBackgroundImagePath = path;
    final task = _decodeBackgroundImage(path, generation).whenComplete(() {
      if (generation == _backgroundImageLoadGeneration) {
        _loadingBackgroundImagePath = null;
        _backgroundImageLoadTask = null;
      }
    });
    _backgroundImageLoadTask = task;
    return task;
  }

  Future<void> _decodeBackgroundImage(String path, int generation) async {
    try {
      final bytes = await readReaderBackgroundBytes(path);
      if (!mounted || generation != _backgroundImageLoadGeneration) return;
      if (bytes == null) {
        _loadedBackgroundImagePath = null;
        _replaceBackgroundImage(null);
        return;
      }
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: isBundledReaderBackground(path) ? 1600 : null,
      );
      final ui.Image image;
      try {
        image = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      if (!mounted || generation != _backgroundImageLoadGeneration) {
        image.dispose();
        return;
      }
      _loadedBackgroundImagePath = path;
      _replaceBackgroundImage(image);
    } catch (e) {
      LogHelper.warning('[Reader] 加载背景失败', error: e);
      if (mounted && generation == _backgroundImageLoadGeneration) {
        _loadedBackgroundImagePath = null;
        _replaceBackgroundImage(null);
      }
    }
  }

  void _replaceBackgroundImage(ui.Image? image) {
    if (!mounted || _readerImagesDisposed) {
      image?.dispose();
      return;
    }
    final previous = _bgImage;
    if (identical(previous, image)) return;
    setState(() => _bgImage = image);
    _retireReaderImage(previous);
  }

  void _retireReaderImage(ui.Image? image) {
    if (image == null) return;
    _retiredReaderImages.add(image);
    _scheduleReaderImageRelease();
  }

  /// Old painters can still hold the outgoing image until the replacement
  /// frame is painted. A frozen chapter additionally owns its copied image map.
  void _scheduleReaderImageRelease() {
    if (_readerImagesDisposed ||
        _readerImageReleaseScheduled ||
        _retiredReaderImages.isEmpty) {
      return;
    }
    _readerImageReleaseScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readerImageReleaseScheduled = false;
      if (!mounted || _readerImagesDisposed) return;
      final snapshot = _chapterDisplaySnapshot;
      final retained = Set<ui.Image>.identity()
        ..addAll(_epubInlineImages.values)
        ..addAll(snapshot?.view.inlineImages.values ?? const []);
      final background = _bgImage;
      final frozenBackground = snapshot?.view.backgroundImage;
      if (background != null) retained.add(background);
      if (frozenBackground != null) retained.add(frozenBackground);
      for (final image in _retiredReaderImages.toList()) {
        if (!retained.contains(image)) {
          _retiredReaderImages.remove(image);
          image.dispose();
        }
      }
    });
  }

  void _disposeReaderImages() {
    _readerImagesDisposed = true;
    _backgroundImageLoadGeneration++;
    _epubImageLoadGeneration++;
    final snapshot = _chapterDisplaySnapshot;
    final images = Set<ui.Image>.identity()
      ..addAll(_retiredReaderImages)
      ..addAll(_epubInlineImages.values)
      ..addAll(snapshot?.view.inlineImages.values ?? const []);
    final background = _bgImage;
    final frozenBackground = snapshot?.view.backgroundImage;
    if (background != null) images.add(background);
    if (frozenBackground != null) images.add(frozenBackground);
    _chapterDisplaySnapshot = null;
    _bgImage = null;
    _epubInlineImages.clear();
    _retiredReaderImages.clear();
    for (final image in images) {
      image.dispose();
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
    bool Function()? isActive,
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
      if (isActive?.call() == false) break;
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
            generation != _epubImageLoadGeneration ||
            isActive?.call() == false) {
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
        generation != _epubImageLoadGeneration ||
        isActive?.call() == false) {
      for (final image in loaded.values) {
        image.dispose();
      }
      return;
    }

    if (!retainExisting) {
      final keep = _boundaryPreviewChapters();
      requiredPaths.addAll({
        for (final preview in _boundaryPreviewPages.values)
          if (keep.contains(preview.pages.first.chapterIndex))
            ...EpubImageMarker.extract(preview.content).map((m) => m.path),
        for (final pending in _boundaryPreviewImagePaths.values) ...pending,
      });
      final stalePaths = _epubInlineImages.keys
          .where((path) => !requiredPaths.contains(path))
          .toList();
      for (final path in stalePaths) {
        _retireReaderImage(_epubInlineImages.remove(path));
      }
    }
    for (final entry in loaded.entries) {
      if (_epubInlineImages.containsKey(entry.key)) {
        entry.value.dispose();
      } else {
        _epubInlineImages[entry.key] = entry.value;
      }
    }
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
      _retireReaderImage(image);
    }
    _epubInlineImages.clear();
  }

  Future<void> _switchTxtEncoding(String newCharset) async {
    if (_isEncodingTocScanning ||
        _isProcessingRules ||
        (_needsBackgroundScan && !_backgroundScanCompleted)) {
      return;
    }
    if (_ttsProvider.isPlaying ||
        _ttsProvider.isPaused ||
        _ttsProvider.isPreparing) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先停止朗读再切换编码')));
      return;
    }
    final oldChapters = _chapters;
    final oldCharset = _currentCharset;
    final oldIndex = _currentChapterIndex;
    final oldPage = _currentPageIndex;
    final bookmarkProvider = context.read<BookmarkProvider>();
    bool isActive() =>
        mounted &&
        identical(_chapters, oldChapters) &&
        _currentCharset == oldCharset &&
        _currentChapterIndex == oldIndex &&
        _currentPageIndex == oldPage;
    var committed = false;
    var cancelledWordCount = false;
    setState(() {
      _isLoading = true;
      _isEncodingTocScanning = true;
      _loadingMessage = '正在重新扫描章节...';
    });
    try {
      final file = File(
        widget.book.bookUrl.replaceFirst(AppConstants.localScheme, ''),
      );
      final beforeScan = await file.stat();
      if (beforeScan.type != FileSystemEntityType.file ||
          beforeScan.size == 0) {
        throw StateError('TXT文件不存在或为空');
      }
      final ruleDao = BookTocRuleDao(_db);
      await ruleDao.ensureBuiltinRulesUpToDate(widget.book.bookUrl);
      final rules = await ruleDao.getEnabledRulesForBook(widget.book.bookUrl);
      final patterns = rules
          .map((r) => r.rule ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      final args = [widget.book.bookUrl, patterns, newCharset];
      final freshChapters = widget.useIsolate
          ? await compute(_fullScanInIsolate, args)
          : await _fullScanInIsolate(args);
      if (!isActive()) return;
      final afterScan = await file.stat();
      if (afterScan.type != FileSystemEntityType.file ||
          afterScan.size != beforeScan.size ||
          afterScan.modified != beforeScan.modified ||
          afterScan.changed != beforeScan.changed) {
        throw StateError('扫描期间文件已变化，请重试');
      }
      if (!freshChapters.any((c) => !c.isVolume && c.endByte > c.startByte)) {
        throw StateError('新目录没有可读内容');
      }

      // 等待旧字数写入和既有进度队列结束，再进入原子提交。
      cancelledWordCount = true;
      _wordCountPreloadGeneration++;
      _wordCounts.cancelPreload();
      await _wordCountPreload;
      await _pendingSave;
      await ProgressWriteQueue.flush();
      if (!isActive()) return;
      _encodingCommitInFlight = true;
      final relocated = await _readerService.saveChaptersAndCharsetToDb(
        widget.book.bookUrl,
        freshChapters,
        charset: newCharset,
        currentChapterIndex: oldIndex,
        isActive: isActive,
        scannedFileStat: beforeScan,
      );
      committed = true;
      if (mounted) {
        // SQL提交后立即发布同一目录和页0，退出保存也只会写新坐标。
        setState(() {
          _currentCharset = newCharset.isEmpty ? null : newCharset;
          // 旧读任务可能仍在释放IO；新会话不再共享其自动检测状态。
          _readerService = LocalBookReaderService(_db);
          _chapters = freshChapters;
          _currentChapterIndex = relocated;
          _currentPageIndex = 0;
          _pages = [];
          _currentContent = '';
          _chapterLoadGeneration++;
          _chapterStartOffsets
            ..clear()
            ..[relocated] = 0;
          _chapterPagePositions
            ..clear()
            ..[relocated] = 0;
          _boundaryPreviewPages.clear();
          _boundaryPreviewTasks.clear();
          _boundaryPreviewGeneration++;
          _bookmarkCtl.takeJumpTarget(oldIndex);
          _searchSession = null;
          _currentSearchKeyword = '';
          _navSearchKeyword = '';
          _showNavigationPanel = false;
          _searchHighlightVersion++;
          _needsBackgroundScan = false;
          _backgroundScanCompleted = true;
          _quickScanStartByte = 0;
        });
      }
      // JSON与SQL不是同一事务；即使COMMIT尾部关闭也要移除旧临时坐标。
      await _bookshelfProvider.tempProgress.clear(widget.book.bookUrl);
      await _bookshelfProvider.tempProgress.persistNow();
      if (!mounted) return;
      // DB失效已在事务内完成；此处只清内存，不再吞SQL失败。
      await _wordCounts.clear(bookUrl: widget.book.bookUrl);
      await _bookshelfProvider.refreshBooks();
      if (!mounted) return;
      await bookmarkProvider.loadBookmarksByBookUrl(widget.book.bookUrl);
      if (!mounted) return;
      _bookmarkCtl.replaceAll(List.of(bookmarkProvider.bookmarks));
      await _loadChapterContent();
      if (mounted) _startWordCountPreload();
    } catch (e) {
      LogHelper.error(
        committed ? '[Reader] 编码已保存，刷新失败' : '[Reader] 编码切换失败',
        error: e,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              committed ? '编码已保存，刷新失败，请重新打开书籍：$e' : '编码切换失败，已保留原状态：$e',
            ),
          ),
        );
      }
    } finally {
      _encodingCommitInFlight = false;
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isEncodingTocScanning = false;
        });
        if (!committed &&
            cancelledWordCount &&
            identical(_chapters, oldChapters)) {
          _startWordCountPreload();
        }
      }
    }
  }

  void _showEncodingSelector() {
    const encodings = [
      'UTF-8',
      'UTF-16LE',
      'UTF-16BE',
      'GBK',
      'GB18030',
      'Latin1',
      '自动检测',
    ];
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
                  await _switchTxtEncoding(enc == '自动检测' ? '' : enc);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 日夜切换只更新绘制色彩。不得重载章节或重建分页／恢复阅读位置。
  void _toggleReaderNightMode() {
    final provider = _readConfigProvider;
    final newValue = !provider.isNightMode;
    unawaited(provider.setNightMode(newValue));
    _applyReaderConfig(_config.copyWith(showNightModeColors: newValue));
  }

  void _showMoreMenu() {
    if (MoonThemeTokens.maybeOf(context) != null) {
      unawaited(
        showReaderOverflowMenu(context, [
          ReaderOverflowAction(
            '听书悬浮窗',
            AppIcons.readerOverlay,
            _toggleLyricsOverlay,
            selected: LyricsOverlayService.visibilityListenable.value,
          ),
          ReaderOverflowAction(
            '编码选择',
            AppIcons.wordCount,
            _showEncodingSelector,
          ),
          if (widget.source != null)
            ReaderOverflowAction(
              '重新解析正文',
              AppIcons.refresh,
              _reparseCurrentChapter,
            ),
          ReaderOverflowAction(
            context.read<ReadConfigProvider>().isNightMode
                ? '正文日间模式'
                : '正文夜间模式',
            AppIcons.darkMode,
            _toggleReaderNightMode,
          ),
          ReaderOverflowAction('书签列表', AppIcons.bookmark, () {
            _openNavigationPanel();
            setState(() => _navInitialTab = 1);
          }),
          ReaderOverflowAction('朗读设置', AppIcons.tts, () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TtsEnginePage()),
            );
          }),
          if (_canRunCurrentChapterPayAction)
            ReaderOverflowAction(
              '购买章节',
              AppIcons.unlock,
              _runCurrentChapterPayAction,
            ),
          ReaderOverflowAction('章节规则', AppIcons.chapterRules, () {
            Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (_) => BookTocRuleSettingsPage(
                  bookUrl: widget.book.bookUrl,
                  bookName: widget.book.name,
                ),
              ),
            ).then((result) async {
              if (mounted && result == true) await _backgroundScanChapters();
            });
          }),
          ReaderOverflowAction(
            '复制分享信息',
            AppIcons.restoreWindow,
            _copyShareInfo,
          ),
        ]),
      );
      return;
    }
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
                      ? '正文日间模式'
                      : '正文夜间模式',
                ),
                onTap: () {
                  Navigator.pop(context);
                  _toggleReaderNightMode();
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark),
                title: Text(
                  '书签列表',
                  style: TextStyle(
                    color: _bookmarkCtl.bookmarks.isNotEmpty
                        ? Theme.of(context).primaryColor
                        : null,
                  ),
                ),
                trailing: _bookmarkCtl.bookmarks.isNotEmpty
                    ? Text(
                        '${_bookmarkCtl.bookmarks.length}',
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
              // 「显示朗读控制条」已移到底部菜单，朗读中才出现。埋在这里的话，
              // 用控制条自带的收起按钮关掉之后就很难再找回来。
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

    // EPUB 构建期间章节偏移为占位（-1）：快照按占位偏移读取会产生
    // RangeError 与假结果。等待整书构建完成（与脚注跳转的等待一致），
    // 等待者被释放前 _chapters 已刷新为真实偏移。
    if (!isOnline &&
        _isLocalEpubBook &&
        _epubBuildActive &&
        _epubBuildDone != null) {
      LogHelper.info('[Reader] EPUB 构建期间搜索：等待整书构建完成', tag: tag);
      await _epubBuildDone;
      if (isCancelled()) {
        onDone();
        return;
      }
    }

    LogHelper.info(
      '开始: keyword="$keyword", ${isOnline ? "在线" : "本地"}, 章节数=$chapterCount',
      tag: tag,
    );

    var totalHits = 0;
    var skippedChapters = 0;
    var cacheHits = 0;
    var networkFetches = 0;

    // 只在本次查询中持有一份 EPUB 原文；不缓存清洗结果或搜索命中。
    EpubSearchSnapshot? epubSnapshot;
    var epubSnapshotAttempted = false;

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
          if (isOnline && _webServiceBinding != null) {
            // Bound books may have no native source. Search the same scoped
            // body and fallback path as visible reading and boundary previews.
            content = await _readChapterContentForPreview(i);
            if (isCancelled()) {
              onDone();
              return;
            }
          } else if (isOnline) {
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
            if (_isLocalEpubBook && !epubSnapshotAttempted) {
              epubSnapshotAttempted = true;
              epubSnapshot = await _readerService.createEpubSearchSnapshot(
                widget.book,
              );
              if (isCancelled()) {
                onDone();
                return;
              }
            }
            content = epubSnapshot != null
                ? epubSnapshot.readChapter(_chapters[i])
                : await _readerService.readChapterContent(
                    widget.book,
                    _chapters[i],
                    encoding: _encodingFromCharset(_currentCharset),
                    silent: true,
                  );
            if (epubSnapshot != null) {
              // 快照读章不再等待 IO，每章让事件循环处理取消、输入和绘制。
              await Future<void>.delayed(Duration.zero);
            }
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
          final cleaned = _prepareChapterContent(content, _chapterTitle(i));
          // 所有格式的分页都会解析样式标记。搜索复用同一份可见文本，
          // 并保留换行及首尾空白占用的UTF-16位置，不另压缩段落坐标。
          final searchableContent = page.displayTextForSearch(cleaned);
          // 保持既有短章筛选依据；统一坐标不额外排除带样式的短正文。
          final lengthFilterContent = _isLocalEpubBook
              ? searchableContent
              : cleaned;
          if (lengthFilterContent.trim().length < 10) {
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
    if (_exitReaderInProgress) return;
    _webServiceUserNavigated = true;
    final chapterChanged = hit.chapterIndex != _currentChapterIndex;
    final keyword = _currentSearchKeyword;
    final request = ++_searchJumpRequest;
    final session = _searchSession;
    Logger.info(
      '[SearchJump] keyword="$keyword" ch=${hit.chapterIndex} offset=${hit.startOffset} current=$_currentChapterIndex',
      tag: 'Search',
    );

    // 设置当前激活的搜索命中（用于单命中高亮和计数显示）
    session?.indexOf(hit);
    final activeHit = session?.activeHit;
    setState(() {
      _searchHighlightVersion++;
    });

    void navigateIfCurrent() {
      if (!mounted ||
          request != _searchJumpRequest ||
          !identical(session, _searchSession) ||
          !identical(activeHit, session?.activeHit) ||
          keyword != _currentSearchKeyword ||
          hit.chapterIndex != _currentChapterIndex ||
          _isLoading ||
          _pages.isEmpty ||
          _pages.first.chapterIndex != hit.chapterIndex) {
        return;
      }
      final displayOffset = _displayOffsetForContentOffset(hit.startOffset);
      _navigateToOffset(displayOffset, restorationOffset: hit.startOffset);
      unawaited(
        _saveCurrentPosition(
          observeWebService: true,
          chapterChanged: chapterChanged,
        ),
      );
      setState(() {
        _searchHighlightVersion++;
      });
    }

    if (hit.chapterIndex != _currentChapterIndex ||
        _isLoading ||
        _pages.isEmpty ||
        _pages.first.chapterIndex != hit.chapterIndex) {
      // 加载中章索引已更新、正文和分页却可能仍属旧章，不能走同步定位。
      if (!_isLoading &&
          _pages.isNotEmpty &&
          _pages.first.chapterIndex == _currentChapterIndex) {
        _saveCurrentPosition();
      }
      setState(() {
        _freezeReaderDisplay();
        _currentChapterIndex = hit.chapterIndex;
        _currentPageIndex = 0;
        _isLoading = true;
      });
      _loadChapterContent(fromSearch: true, onLoaded: navigateIfCurrent);
    } else {
      navigateIfCurrent();
    }
  }

  int _displayOffsetForContentOffset(int contentOffset) {
    // 搜索与分页共用可见文本坐标；分页虽不绘制空白，仍保留其源偏移。
    return contentOffset.clamp(0, _currentContent.length).toInt();
  }

  void _navigateToOffset(int charOffset, {int? restorationOffset}) {
    if (_pages.isEmpty) return;

    final preview = _activeEpubPreview;
    if (preview?.chapterIndex == _currentChapterIndex) {
      preview!.requestedOffset = restorationOffset ?? charOffset;
    }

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
    _countPageWords();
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

  void _syncSettingsClip(GlobalKey overlayKey) {
    if (!mounted || !identical(_settingsOverlayKey, overlayKey)) return;
    final overlay = overlayKey.currentContext?.findRenderObject();
    final foreground = _readerForegroundKey.currentContext?.findRenderObject();
    if (overlay is! RenderBox || foreground is! RenderBox) return;
    final rect = Rect.fromPoints(
      foreground.globalToLocal(overlay.localToGlobal(Offset.zero)),
      foreground.globalToLocal(
        overlay.localToGlobal(overlay.size.bottomRight(Offset.zero)),
      ),
    );
    if (_settingsOverlayRect != rect) {
      setState(() => _settingsOverlayRect = rect);
    }
  }

  Future<void> _showTtsSettingsPanel(
    BuildContext anchor,
    TtsProvider provider,
  ) async {
    final overlayKey = GlobalKey();
    setState(() => _settingsOverlayKey = overlayKey);
    try {
      await showMoonTtsSettings(
        anchor,
        provider,
        surfaceKey: overlayKey,
        onLayout: () => _syncSettingsClip(overlayKey),
      );
    } finally {
      if (mounted && identical(_settingsOverlayKey, overlayKey)) {
        setState(() {
          _settingsOverlayKey = null;
          _settingsOverlayRect = null;
        });
      }
    }
  }

  Future<void> _showSettingsPanel() async {
    _saveCurrentPosition();
    // 保存面板打开时的原始配置，用于判断是否需要重新分页
    final originalConfig = _config;
    ReadConfig? lastPreviewedConfig;
    final configProvider = context.read<ReadConfigProvider>();
    final moon = MoonThemeTokens.maybeOf(context) != null;
    final overlayKey = moon ? GlobalKey() : null;
    if (moon) setState(() => _settingsOverlayKey = overlayKey);
    Widget panelBuilder(BuildContext context) => _SettingsPanel(
      surfaceKey: overlayKey,
      onLayout: overlayKey == null ? null : () => _syncSettingsClip(overlayKey),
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
        if (originalConfig.preloadCount != newConfig.preloadCount) {
          if (_webServiceBinding case final binding?) {
            _configureWebServicePreloader(binding);
          } else if (source != null) {
            _preloader.configure(
              source: source,
              book: widget.book,
              cacheDao: _cacheDao,
              preloadCount: newConfig.preloadCount,
              contentLoader: _webServicePreloadLoader(),
              onSourceVariablesStored: _persistSourceVariables,
            );
          }
        }
      },
    );
    try {
      if (moon) {
        await showGeneralDialog<void>(
          context: context,
          barrierLabel: '关闭阅读设置',
          barrierDismissible: true,
          barrierColor: Colors.transparent,
          transitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => panelBuilder(context),
        );
      } else {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          builder: panelBuilder,
        );
      }
    } finally {
      if (mounted && overlayKey != null) {
        setState(() {
          _settingsOverlayKey = null;
          _settingsOverlayRect = null;
        });
      }
    }
  }

  bool _requiresRepagination(ReadConfig oldConfig, ReadConfig newConfig) {
    return oldConfig.fontSize != newConfig.fontSize ||
        oldConfig.indentSource != newConfig.indentSource ||
        oldConfig.lineHeightSource != newConfig.lineHeightSource ||
        oldConfig.paragraphSpacingSource != newConfig.paragraphSpacingSource ||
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

@visibleForTesting
Widget readerSettingsPanelForTest({
  required ReadConfig config,
  required ValueChanged<ReadConfig> onPreview,
  ValueChanged<ReadConfig>? onSaved,
}) => _SettingsPanel(
  config: config,
  onConfigPreview: onPreview,
  onConfigSaved: onSaved,
);

/// Only the covered paint region changes; pagination and hit testing on the
/// exposed paper keep the full original viewport.
class _ReaderForegroundClipper extends CustomClipper<Path> {
  const _ReaderForegroundClipper({
    required this.left,
    this.settings,
    this.top = 0,
    this.bottom = 0,
    this.side,
  });
  final double left, top, bottom;
  final Rect? settings, side;

  @override
  Path getClip(Size size) {
    var paper = Path()
      ..addRect(Rect.fromLTRB(left, top, size.width, size.height - bottom));
    if (side != null) {
      paper = Path.combine(
        PathOperation.difference,
        paper,
        Path()..addRect(side!),
      );
    }
    if (settings == null) return paper;
    return Path.combine(
      PathOperation.difference,
      paper,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          settings!,
          const Radius.circular(ReaderThemeSettingsLayout.radius),
        ),
      ),
    );
  }

  @override
  bool shouldReclip(_ReaderForegroundClipper oldClipper) =>
      left != oldClipper.left ||
      settings != oldClipper.settings ||
      top != oldClipper.top ||
      bottom != oldClipper.bottom ||
      side != oldClipper.side;
}

class _SettingsPanel extends StatelessWidget {
  final ReadConfig config;
  final Function(ReadConfig) onConfigPreview;
  final Function(ReadConfig)? onConfigSaved;
  final GlobalKey? surfaceKey;
  final VoidCallback? onLayout;

  const _SettingsPanel({
    required this.config,
    required this.onConfigPreview,
    this.onConfigSaved,
    this.surfaceKey,
    this.onLayout,
  });

  @override
  Widget build(BuildContext context) => _SettingsBody(
    config: config,
    onConfigPreview: onConfigPreview,
    onConfigSaved: onConfigSaved,
    surfaceKey: surfaceKey,
    onLayout: onLayout,
  );
}

class _SettingsBody extends StatefulWidget {
  const _SettingsBody({
    required this.config,
    required this.onConfigPreview,
    this.onConfigSaved,
    this.surfaceKey,
    this.onLayout,
  });
  final ReadConfig config;
  final Function(ReadConfig) onConfigPreview;
  final Function(ReadConfig)? onConfigSaved;
  final GlobalKey? surfaceKey;
  final VoidCallback? onLayout;
  @override
  State<_SettingsBody> createState() => _SettingsPanelState();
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

class _SettingsPanelState extends State<_SettingsBody> {
  void _setThemeState(VoidCallback action) => setState(action);
  late ParagraphStyleSource _indentSource;
  late ParagraphStyleSource _lineHeightSource;
  late ParagraphStyleSource _paragraphSpacingSource;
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
  bool? _useThemeBackground;
  late PageFlipStyle _flipStyle;
  late ProgressDisplay _progressDisplay;
  late bool _enableTextStyles;
  late bool _fontBold;
  late bool _fontItalic;
  late int _preloadCount;
  Timer? _previewDebounceTimer;
  ReadConfig? _pendingPreviewConfig;
  bool _didSyncInitialImagePreset = false;
  List<String>? _moonImageCandidates;
  Future<List<String>>? _moonImagesFuture;
  final _moonThemeScrollController = ScrollController(keepScrollOffset: false);

  static const Duration _previewDebounceDuration = Duration(milliseconds: 140);

  @override
  void initState() {
    super.initState();
    _fontSize = widget.config.fontSize;
    _indentSource = widget.config.indentSource;
    _lineHeightSource = widget.config.lineHeightSource;
    _paragraphSpacingSource = widget.config.paragraphSpacingSource;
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
    _useThemeBackground = widget.config.useThemeBackground;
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
    _moonThemeScrollController.dispose();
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
      indentSource: _indentSource,
      lineHeightSource: _lineHeightSource,
      paragraphSpacingSource: _paragraphSpacingSource,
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
      useThemeBackground: _useThemeBackground,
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
    return _backgroundImageOpacity.clamp(
      _backgroundImagePath == null ? 0.0 : .25,
      1.0,
    );
  }

  void _setBackgroundColor(Color color) {
    _useThemeBackground = false;
    final wasColorless = _backgroundColor.a == 0;
    _backgroundColor = color;
    if (color == Colors.transparent && _backgroundImagePath != null) {
      _backgroundImageOpacity = 1.0;
    } else if (_backgroundImagePath != null && wasColorless) {
      _backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity;
    }
  }

  void _setBackgroundImagePath(String? path) {
    _useThemeBackground = false;
    _backgroundImagePath = path;
    if (path != null && _backgroundColor == Colors.transparent) {
      _backgroundImageOpacity = 1.0;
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
      _useThemeBackground = false;
      _fontSize = themed.fontSize;
      _indentSource = themed.indentSource;
      _lineHeightSource = themed.lineHeightSource;
      _paragraphSpacingSource = themed.paragraphSpacingSource;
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
      if (_backgroundImagePath != null) {
        _backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity;
      }
    });
    _notifyPreview();
  }

  Future<void> _pickBackgroundImage() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'webp'],
    );
    final path = picked?.path;
    if (!mounted || path == null || path.trim().isEmpty) return;
    await context.read<ReadConfigProvider>().addBackgroundImagePreset(path);
    if (!mounted) return;
    setState(() => _setBackgroundImagePath(path));
    _notifyPreview();
  }

  @override
  Widget build(BuildContext context) => _buildMoonSettings();
}
