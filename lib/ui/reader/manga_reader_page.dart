import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/dao/cache_dao.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';
import '../../model/book_content.dart';
import '../../model/dio_helper.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/chapter_provider.dart';
import '../../providers/read_config_provider.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';
import '../../utils/window_utils.dart';

/// 漫画翻页模式
enum MangaPageMode {
  /// 垂直滚动模式（默认）
  verticalScroll,

  /// 水平翻页模式
  horizontalPage,
}

/// 漫画阅读器页面
class MangaReaderPage extends StatefulWidget {
  final Book book;
  final BookSource? source;
  final int initialChapterIndex;
  final int initialPageIndex;

  const MangaReaderPage({
    super.key,
    required this.book,
    this.source,
    this.initialChapterIndex = 0,
    this.initialPageIndex = 0,
  });

  @override
  State<MangaReaderPage> createState() => _MangaReaderPageState();
}

class _MangaReaderPageState extends State<MangaReaderPage> {
  // 翻页模式
  MangaPageMode _pageMode = MangaPageMode.verticalScroll;

  // 页面控制器
  PageController? _horizontalPageController;
  ScrollController? _verticalScrollController;

  // 章节/页面状态
  late int _currentChapterIndex;
  late int _currentPageIndex;
  List<BookChapter> _chapters = [];
  List<String> _imageUrls = [];
  bool _isLoading = true;
  String? _errorMessage;

  // 预加载数量（从配置读取）
  int _preloadCount = MangaDefaults.preloadCount;

  // 防抖相关
  Timer? _debounceTimer;
  Timer? _viewportReanchorTimer;
  bool _isDisposed = false;

  /// 据本页所知，窗口是否处于全屏。见 `_toggleFullscreen` 的注释。
  bool _enteredFullScreen = false;
  double _lastViewportWidth = 0;

  static const Duration _viewportReanchorDelay = Duration(milliseconds: 140);

  // 章节图片缓存
  final Map<int, List<String>> _chapterImageCache = {};
  final Set<int> _preloadingChapterIndices = {};
  final Map<String, Uint8List> _decodedImageCache = {};
  final Map<String, Future<Uint8List?>> _decodedImageFutureCache = {};
  static const int _maxDecodedImageCacheEntries = 24;

  // 菜单显示状态
  bool _showMenu = false;

  static const double _minImageScale = 0.5;
  static const double _maxImageScale = 5.0;
  static const double _imageScaleStep = 0.25;
  double _imageScale = 1.0;

  // 自动翻页
  bool _autoPageEnabled = false;
  Timer? _autoPageTimer;
  int _autoPageInterval = MangaDefaults.autoPageInterval;

  // 焦点节点（用于键盘事件）
  final FocusNode _focusNode = FocusNode();
  final TextEditingController _pageInputController = TextEditingController();
  final FocusNode _pageInputFocusNode = FocusNode();
  bool _isEditingPage = false;

  // 读取配置
  late ReadConfigProvider _readConfig;
  late BookshelfProvider _bookshelfProvider;
  CacheDao? _cacheDao;
  Timer? _progressSaveTimer;

  // 章节加载代数（用于取消过期的预加载请求）
  int _chapterLoadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _currentChapterIndex = widget.initialChapterIndex;
    _currentPageIndex = widget.initialPageIndex;

    // 初始化配置
    _readConfig = context.read<ReadConfigProvider>();
    _bookshelfProvider = context.read<BookshelfProvider>();
    _cacheDao = CacheDao(context.read<AppDatabase>());
    _loadConfigFromProvider();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initChapters();
    });
  }

  void _loadConfigFromProvider() {
    try {
      _pageMode = _readConfig.mangaPageMode == 0
          ? MangaPageMode.verticalScroll
          : MangaPageMode.horizontalPage;
      _preloadCount = _readConfig.mangaPreloadCount;
      _autoPageInterval = _readConfig.mangaAutoPageInterval;
    } catch (e) {
      LogHelper.warning('[漫画阅读器] 读取配置失败，使用默认值: $e');
      // 使用默认值
      _pageMode = MangaPageMode.verticalScroll;
      _preloadCount = MangaDefaults.preloadCount;
      _autoPageInterval = MangaDefaults.autoPageInterval;
    }

    // 初始化对应的控制器
    _initControllers();
  }

  void _initControllers() {
    final oldHorizontal = _horizontalPageController;
    final oldVertical = _verticalScrollController;
    _horizontalPageController = null;
    _verticalScrollController = null;

    if (_pageMode == MangaPageMode.horizontalPage) {
      _horizontalPageController = PageController(
        initialPage: _currentPageIndex,
      );
    } else {
      _verticalScrollController = ScrollController()
        ..addListener(_handleVerticalScrollChanged);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _disposeController(oldHorizontal);
      _disposeController(oldVertical, listener: _handleVerticalScrollChanged);
    });
  }

  @override
  void dispose() {
    _saveProgressSync();
    _isDisposed = true;
    // 不管走哪条路退出（Esc / 返回 / 关窗 / 被替换），窗口都要还原。
    // 靠 dispose 必然执行来保证，而不是靠在每个退出点各写一次。
    if (_enteredFullScreen) {
      _enteredFullScreen = false;
      unawaited(WindowUtils.exitFullScreen());
    }
    _debounceTimer?.cancel();
    _viewportReanchorTimer?.cancel();
    _autoPageTimer?.cancel();
    _progressSaveTimer?.cancel();
    final oldHorizontal = _horizontalPageController;
    final oldVertical = _verticalScrollController;
    _horizontalPageController = null;
    _verticalScrollController = null;
    _disposeController(oldHorizontal);
    _disposeController(oldVertical, listener: _handleVerticalScrollChanged);
    _pageInputController.dispose();
    _pageInputFocusNode.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _disposeController(
    ScrollController? controller, {
    VoidCallback? listener,
  }) {
    if (controller == null) return;
    try {
      if (listener != null) {
        controller.removeListener(listener);
      }
      controller.dispose();
    } catch (e) {
      LogHelper.debug('[漫画阅读器] 控制器已释放，跳过重复释放: $e');
    }
  }

  // ==================== 章节加载 ====================

  void _scheduleProgressSave() {
    if (_isDisposed || _chapters.isEmpty) return;
    _progressSaveTimer?.cancel();
    _progressSaveTimer = Timer(const Duration(milliseconds: 500), () {
      if (!_isDisposed) _saveProgressSync();
    });
  }

  void _saveProgressSync() {
    if (_chapters.isEmpty) return;
    final chapterIndex = _currentChapterIndex.clamp(0, _chapters.length - 1);
    final pageIndex = _imageUrls.isEmpty
        ? _currentPageIndex
        : _currentPageIndex.clamp(0, _imageUrls.length - 1);
    final title = _chapters[chapterIndex].title;

    try {
      _bookshelfProvider.updateBookProgressSync(
        widget.book.bookUrl,
        chapterIndex,
        pageIndex,
        title,
      );
      LogHelper.info(
        '[MangaReader] 保存进度: 章节=$chapterIndex, 页=$pageIndex, 标题=$title',
      );
    } catch (e) {
      LogHelper.warning('[MangaReader] 保存进度失败', error: e);
    }
  }

  Future<void> _initChapters() async {
    if (_isDisposed) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final chapterProvider = context.read<ChapterProvider>();
      await chapterProvider.loadChapters(
        book: widget.book,
        source: widget.source,
      );

      if (_isDisposed) return;

      _chapters = chapterProvider.chapters;

      if (_chapters.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = '没有章节';
        });
        return;
      }

      _currentChapterIndex = _currentChapterIndex.clamp(
        0,
        _chapters.length - 1,
      );
      await _loadChapterImages(
        _currentChapterIndex,
        initialPage: _currentPageIndex,
      );
    } catch (e) {
      LogHelper.error('[漫画阅读器] 初始化失败', error: e);
      if (!_isDisposed) {
        setState(() {
          _isLoading = false;
          _errorMessage = '加载失败: $e';
        });
      }
    }
  }

  Future<void> _loadChapterImages(
    int chapterIndex, {
    bool forceRefresh = false,
    int? initialPage,
  }) async {
    if (_isDisposed) return;
    if (chapterIndex < 0 || chapterIndex >= _chapters.length) return;

    // 递增代数，取消之前的预加载请求
    final generation = ++_chapterLoadGeneration;

    // 检查缓存
    if (_chapterImageCache.containsKey(chapterIndex)) {
      if (!forceRefresh) {
        _updateState(
          chapterIndex,
          _chapterImageCache[chapterIndex]!,
          initialPage: initialPage,
        );
        return;
      }
      _chapterImageCache.remove(chapterIndex);
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final chapter = _chapters[chapterIndex];

      // 如果章节已有缓存的图片 URL
      if (chapter.imageUrls.isNotEmpty && !forceRefresh) {
        _chapterImageCache[chapterIndex] = chapter.imageUrls;
        _updateState(chapterIndex, chapter.imageUrls, initialPage: initialPage);
        return;
      }

      // 从网络获取图片 URL
      if (widget.source != null) {
        final imageUrls =
            await BookContentService.getChapterImages(
              source: widget.source!,
              book: widget.book,
              chapter: chapter,
              cacheDao: _cacheDao,
              forceRefresh: forceRefresh,
            ).timeout(
              Duration(seconds: MangaDefaults.imageLoadTimeout),
              onTimeout: () {
                LogHelper.warning('[漫画阅读器] 获取图片超时');
                return <String>[];
              },
            );

        // 检查是否已切换章节
        if (_isDisposed || generation != _chapterLoadGeneration) return;

        if (imageUrls.isEmpty) {
          setState(() {
            _isLoading = false;
            _errorMessage = '该章节没有图片或加载失败';
          });
          return;
        }

        _chapterImageCache[chapterIndex] = imageUrls;
        _chapters[chapterIndex] = chapter.copyWith(imageUrls: imageUrls);
        _updateState(chapterIndex, imageUrls, initialPage: initialPage);
      }
    } catch (e) {
      LogHelper.error('[漫画阅读器] 加载章节图片失败', error: e);
      if (!_isDisposed && generation == _chapterLoadGeneration) {
        setState(() {
          _isLoading = false;
          _errorMessage = '加载图片失败: $e';
        });
      }
    }
  }

  void _updateState(
    int chapterIndex,
    List<String> imageUrls, {
    int? initialPage,
  }) {
    if (_isDisposed) return;
    final targetPage = imageUrls.isEmpty
        ? 0
        : (initialPage ?? 0).clamp(0, imageUrls.length - 1);

    setState(() {
      _imageUrls = imageUrls;
      _currentChapterIndex = chapterIndex;
      _currentPageIndex = targetPage;
      _isLoading = false;
      _errorMessage = null;
      _isEditingPage = false;
    });
    _scheduleProgressSave();

    // 等图片列表重建完成后再定位，避免刷新时控制器尚未挂载导致回到第一页。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed || !mounted || _imageUrls.isEmpty) return;
      final latestTarget = targetPage.clamp(0, _imageUrls.length - 1);
      _jumpToImagePage(latestTarget, animated: false);
    });

    // 预加载相邻章节
    _preloadAdjacentChapters();
    _preloadImagesAroundCurrentPage(_currentPageIndex);
  }

  // ==================== 翻页逻辑 ====================

  void _onPageChanged(int index) {
    if (_isDisposed) return;

    setState(() {
      _currentPageIndex = index;
    });
    _scheduleProgressSave();

    // 防抖处理：延迟预加载
    _debounceTimer?.cancel();
    _debounceTimer = Timer(
      Duration(milliseconds: MangaDefaults.debounceDuration),
      () {
        if (!_isDisposed) {
          _preloadImagesAroundCurrentPage(index);
        }
      },
    );
  }

  void _goToNextPage() {
    if (_pageMode == MangaPageMode.horizontalPage) {
      if (_currentPageIndex < _imageUrls.length - 1) {
        _horizontalPageController?.nextPage(
          duration: Duration(milliseconds: MangaDefaults.pageAnimationDuration),
          curve: Curves.easeInOut,
        );
      } else {
        _goToNextChapter();
      }
    } else {
      if (_currentPageIndex < _imageUrls.length - 1) {
        _jumpToImagePage(_currentPageIndex + 1);
      } else {
        _goToNextChapter();
      }
    }
  }

  void _goToPreviousPage() {
    if (_pageMode == MangaPageMode.horizontalPage) {
      if (_currentPageIndex > 0) {
        _horizontalPageController?.previousPage(
          duration: Duration(milliseconds: MangaDefaults.pageAnimationDuration),
          curve: Curves.easeInOut,
        );
      } else {
        _goToPreviousChapter();
      }
    } else {
      if (_currentPageIndex > 0) {
        _jumpToImagePage(_currentPageIndex - 1);
      } else {
        _goToPreviousChapter();
      }
    }
  }

  void _jumpToImagePage(int page, {bool animated = true}) {
    if (_imageUrls.isEmpty) return;
    final targetPage = page.clamp(0, _imageUrls.length - 1);

    if (_pageMode == MangaPageMode.horizontalPage) {
      if (_horizontalPageController?.hasClients == true) {
        if (animated) {
          _horizontalPageController!.animateToPage(
            targetPage,
            duration: Duration(
              milliseconds: MangaDefaults.pageAnimationDuration,
            ),
            curve: Curves.easeInOut,
          );
        } else {
          _horizontalPageController!.jumpToPage(targetPage);
        }
      }
    } else if (_verticalScrollController?.hasClients == true) {
      final viewportWidth = MediaQuery.sizeOf(context).width;
      final itemHeight = viewportWidth / MangaDefaults.imageAspectRatio + 4;
      final targetOffset = (itemHeight * targetPage).clamp(
        0.0,
        _verticalScrollController!.position.maxScrollExtent,
      );
      if (animated) {
        _verticalScrollController!.animateTo(
          targetOffset,
          duration: Duration(milliseconds: MangaDefaults.pageAnimationDuration),
          curve: Curves.easeInOut,
        );
      } else {
        _verticalScrollController!.jumpTo(targetOffset);
      }
    }

    setState(() {
      _currentPageIndex = targetPage;
      _isEditingPage = false;
    });
    _scheduleProgressSave();
    _preloadImagesAroundCurrentPage(targetPage);
  }

  void _goToNextChapter() {
    if (_currentChapterIndex < _chapters.length - 1) {
      _loadChapterImages(_currentChapterIndex + 1);
    } else {
      _showSnackBar('已经是最后一章');
    }
  }

  void _goToPreviousChapter() {
    if (_currentChapterIndex > 0) {
      _loadChapterImages(_currentChapterIndex - 1).then((_) {
        if (!_isDisposed && _imageUrls.isNotEmpty) {
          if (_pageMode == MangaPageMode.horizontalPage) {
            _horizontalPageController?.jumpToPage(_imageUrls.length - 1);
          } else {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!_isDisposed) {
                _jumpToImagePage(_imageUrls.length - 1);
              }
            });
          }
          setState(() {
            _currentPageIndex = _imageUrls.length - 1;
          });
          _scheduleProgressSave();
        }
      });
    } else {
      _showSnackBar('已经是第一章');
    }
  }

  // ==================== 自动翻页 ====================

  bool get _canGoPreviousPageOrChapter {
    if (_imageUrls.isEmpty) return _currentChapterIndex > 0;
    if (_pageMode == MangaPageMode.horizontalPage) {
      return _currentPageIndex > 0 || _currentChapterIndex > 0;
    }
    final offset = _verticalScrollController?.hasClients == true
        ? _verticalScrollController!.offset
        : 0.0;
    return _currentPageIndex > 0 || offset > 10 || _currentChapterIndex > 0;
  }

  bool get _canGoNextPageOrChapter {
    if (_imageUrls.isEmpty) return _currentChapterIndex < _chapters.length - 1;
    if (_pageMode == MangaPageMode.horizontalPage) {
      return _currentPageIndex < _imageUrls.length - 1 ||
          _currentChapterIndex < _chapters.length - 1;
    }
    final position = _verticalScrollController?.hasClients == true
        ? _verticalScrollController!.position
        : null;
    return _currentPageIndex < _imageUrls.length - 1 ||
        (position != null && position.pixels < position.maxScrollExtent - 10) ||
        _currentChapterIndex < _chapters.length - 1;
  }

  void _toggleAutoPage() {
    setState(() {
      _autoPageEnabled = !_autoPageEnabled;
    });

    if (_autoPageEnabled) {
      _startAutoPageTimer();
      _showSnackBar('自动翻页已开启 ($_autoPageInterval秒)');
    } else {
      _autoPageTimer?.cancel();
      _showSnackBar('自动翻页已关闭');
    }
  }

  void _startAutoPageTimer() {
    _autoPageTimer?.cancel();
    _autoPageTimer = Timer.periodic(
      Duration(seconds: _autoPageInterval),
      (_) => _goToNextPage(),
    );
  }

  // ==================== 键盘事件 ====================

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    try {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowRight:
        case LogicalKeyboardKey.pageDown:
          _goToNextPage();
          return KeyEventResult.handled;

        case LogicalKeyboardKey.arrowLeft:
        case LogicalKeyboardKey.pageUp:
          _goToPreviousPage();
          return KeyEventResult.handled;

        case LogicalKeyboardKey.arrowDown:
          if (_pageMode == MangaPageMode.verticalScroll) {
            _scrollVertical(MangaDefaults.verticalScrollStep);
          } else {
            _goToNextPage();
          }
          return KeyEventResult.handled;

        case LogicalKeyboardKey.arrowUp:
          if (_pageMode == MangaPageMode.verticalScroll) {
            _scrollVertical(-MangaDefaults.verticalScrollStep);
          } else {
            _goToPreviousPage();
          }
          return KeyEventResult.handled;

        case LogicalKeyboardKey.space:
          _goToNextPage();
          return KeyEventResult.handled;

        case LogicalKeyboardKey.escape:
          // 全屏优先于退出页面：全屏时按 Esc 是「退出全屏」而不是「退出这本书」，
          // 否则全屏下想回到窗口模式只能靠再按一次 F11，不符合习惯。
          if (_enteredFullScreen) {
            unawaited(_toggleFullscreen());
          } else if (_showMenu) {
            _toggleMenu();
          } else {
            Navigator.pop(context);
          }
          return KeyEventResult.handled;

        case LogicalKeyboardKey.f11:
          unawaited(_toggleFullscreen());
          return KeyEventResult.handled;

        default:
          break;
      }
    } catch (e) {
      LogHelper.warning('[漫画阅读器] 键盘事件处理异常: $e');
    }

    return KeyEventResult.ignored;
  }

  void _scrollVertical(double delta) {
    if (_verticalScrollController != null &&
        _verticalScrollController!.hasClients) {
      final target = (_verticalScrollController!.offset + delta).clamp(
        0.0,
        _verticalScrollController!.position.maxScrollExtent,
      );
      _verticalScrollController!.animateTo(
        target,
        duration: Duration(milliseconds: MangaDefaults.verticalScrollDuration),
        curve: Curves.easeOut,
      );
    }
  }

  // ==================== 鼠标滚轮 ====================

  void _setImageScale(double value) {
    final nextScale = value.clamp(_minImageScale, _maxImageScale).toDouble();
    if ((nextScale - _imageScale).abs() < 0.01) return;

    setState(() {
      _imageScale = nextScale;
    });
  }

  void _adjustImageScale(double delta) {
    _setImageScale(_imageScale + delta);
  }

  void _handleVerticalScrollChanged() {
    if (_isDisposed ||
        _pageMode != MangaPageMode.verticalScroll ||
        _verticalScrollController == null ||
        !_verticalScrollController!.hasClients ||
        _imageUrls.isEmpty) {
      return;
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final itemHeight = viewportWidth / MangaDefaults.imageAspectRatio + 4;
    if (itemHeight <= 0) return;

    final nextIndex = (_verticalScrollController!.offset / itemHeight)
        .round()
        .clamp(0, _imageUrls.length - 1);
    if (nextIndex == _currentPageIndex) return;

    setState(() {
      _currentPageIndex = nextIndex;
    });
    _scheduleProgressSave();

    _debounceTimer?.cancel();
    _debounceTimer = Timer(
      Duration(milliseconds: MangaDefaults.debounceDuration),
      () {
        if (!_isDisposed) {
          _preloadImagesAroundCurrentPage(nextIndex);
        }
      },
    );
  }

  /// 垂直模式的图片项高度依赖窗口宽度；缩放完成后按当前页重新定位。
  void _scheduleViewportReanchor(double viewportWidth) {
    if (!viewportWidth.isFinite || viewportWidth <= 0) return;
    if ((viewportWidth - _lastViewportWidth).abs() < 0.5) return;

    _lastViewportWidth = viewportWidth;
    if (_pageMode != MangaPageMode.verticalScroll || _imageUrls.isEmpty) {
      return;
    }

    _viewportReanchorTimer?.cancel();
    _viewportReanchorTimer = Timer(_viewportReanchorDelay, () {
      if (_isDisposed ||
          !mounted ||
          _pageMode != MangaPageMode.verticalScroll ||
          _imageUrls.isEmpty ||
          _verticalScrollController?.hasClients != true) {
        return;
      }

      final targetPage = _currentPageIndex.clamp(0, _imageUrls.length - 1);
      final itemHeight = viewportWidth / MangaDefaults.imageAspectRatio + 4;
      final controller = _verticalScrollController!;
      controller.jumpTo(
        (itemHeight * targetPage).clamp(
          0.0,
          controller.position.maxScrollExtent,
        ),
      );
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final delta = event.scrollDelta.dy;
      if (_pageMode == MangaPageMode.verticalScroll) {
        _scrollVertical(delta);
        return;
      }
      if (delta > 0) {
        _goToNextPage();
      } else if (delta < 0) {
        _goToPreviousPage();
      }
    }
  }

  // ==================== 菜单 ====================

  void _toggleMenu() {
    setState(() {
      _showMenu = !_showMenu;
    });
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
    );
  }

  void _showMangaPreloadDialog() {
    var count = _preloadCount.clamp(0, 20).toInt();

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('\u6f2b\u753b\u9884\u52a0\u8f7d'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                count == 0
                    ? '\u5173\u95ed\u9875\u5185\u9884\u52a0\u8f7d'
                    : '\u5f53\u524d\u9875\u524d\u540e\u5404 $count \u9875\u56fe\u7247',
              ),
              Slider(
                value: count.toDouble(),
                min: 0,
                max: 20,
                divisions: 20,
                label: '$count',
                onChanged: (value) {
                  setDialogState(() => count = value.round());
                },
              ),
              const Text(
                '\u8be5\u8bbe\u7f6e\u53ea\u5f71\u54cd\u6f2b\u753b\u56fe\u7247\u9884\u52a0\u8f7d\u3002',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('\u53d6\u6d88'),
            ),
            TextButton(
              onPressed: () async {
                await _readConfig.setMangaPreloadCount(count);
                if (_isDisposed) return;
                setState(() {
                  _preloadCount = count;
                });
                _preloadImagesAroundCurrentPage(_currentPageIndex);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                _showSnackBar(
                  count == 0
                      ? '\u5df2\u5173\u95ed\u6f2b\u753b\u9875\u5185\u9884\u52a0\u8f7d'
                      : '\u6f2b\u753b\u9884\u52a0\u8f7d\uff1a\u524d\u540e\u5404 $count \u9875',
                );
              },
              child: const Text('\u786e\u5b9a'),
            ),
          ],
        ),
      ),
    );
  }

  /// F11 切换全屏。
  ///
  /// `_enteredFullScreen` 记的是「据本页所知，窗口现在是否处于全屏」，
  /// 由 [WindowUtils.toggleFullScreen] 的返回值维护——那个返回值是切换后窗口的
  /// **真实状态**，切换失败时给的是原状态，所以这个标志不会和窗口脱节。
  ///
  /// 退出全屏也走这个方法而不是单独写一个 `_exitFullscreen`：标志的更新只留一处，
  /// 少一个能写错的地方。
  Future<void> _toggleFullscreen() async {
    final nowFullScreen = await WindowUtils.toggleFullScreen();
    if (_isDisposed) {
      // 切换途中页面被销毁：dispose 已经跑过、不会再还原，这里补上。
      if (nowFullScreen) unawaited(WindowUtils.exitFullScreen());
      return;
    }
    _enteredFullScreen = nowFullScreen;
  }

  // ==================== 预加载 ====================

  Future<void> _refreshCurrentChapter() async {
    if (_isDisposed ||
        _currentChapterIndex < 0 ||
        _currentChapterIndex >= _chapters.length) {
      return;
    }

    for (final url in _imageUrls) {
      final encodedUrl = _encodeImageUrl(url);
      if (_hasImageDecode) {
        _decodedImageCache.remove(encodedUrl);
        _decodedImageFutureCache.remove(encodedUrl);
      } else {
        await CachedNetworkImageProvider(
          encodedUrl,
          headers: _getHeadersForUrl(encodedUrl),
        ).evict();
      }
    }

    await _loadChapterImages(
      _currentChapterIndex,
      forceRefresh: true,
      initialPage: _currentPageIndex,
    );
  }

  void _preloadImagesAroundCurrentPage(int currentIndex) {
    if (_imageUrls.isEmpty || !mounted) return;
    if (_hasImageDecode) return;

    final start = (currentIndex - _preloadCount).clamp(
      0,
      _imageUrls.length - 1,
    );
    final end = (currentIndex + _preloadCount).clamp(0, _imageUrls.length - 1);

    for (int i = start; i <= end; i++) {
      if (i != currentIndex && i < _imageUrls.length) {
        final encodedUrl = _encodeImageUrl(_imageUrls[i]);
        precacheImage(
          CachedNetworkImageProvider(
            encodedUrl,
            headers: _getHeadersForUrl(encodedUrl),
          ),
          context,
        ).catchError((_) {});
      }
    }

    // 如果接近章节末尾，预加载下一章
    if (currentIndex >= _imageUrls.length - 2) {
      _preloadNextChapter();
    }

    // 如果接近章节开头，预加载上一章
    if (currentIndex <= 1) {
      _preloadPreviousChapter();
    }
  }

  void _preloadAdjacentChapters() {
    _preloadNextChapter();
    _preloadPreviousChapter();
  }

  Future<void> _preloadNextChapter() async {
    await _preloadChapterImages(_currentChapterIndex + 1, label: '下一章');
  }

  Future<void> _preloadPreviousChapter() async {
    await _preloadChapterImages(_currentChapterIndex - 1, label: '上一章');
  }

  Future<void> _preloadChapterImages(
    int chapterIndex, {
    required String label,
  }) async {
    if (chapterIndex < 0 || chapterIndex >= _chapters.length) return;
    if (_chapterImageCache.containsKey(chapterIndex) ||
        !_preloadingChapterIndices.add(chapterIndex)) {
      return;
    }

    final generation = _chapterLoadGeneration;
    final chapter = _chapters[chapterIndex];
    try {
      if (chapter.imageUrls.isNotEmpty) {
        _chapterImageCache[chapterIndex] = chapter.imageUrls;
        return;
      }
      if (widget.source == null) return;

      final imageUrls = await BookContentService.getChapterImages(
        source: widget.source!,
        book: widget.book,
        chapter: chapter,
        cacheDao: _cacheDao,
      ).timeout(Duration(seconds: MangaDefaults.preloadTimeout));

      if (imageUrls.isNotEmpty &&
          !_isDisposed &&
          generation == _chapterLoadGeneration) {
        _chapterImageCache[chapterIndex] = imageUrls;
        setState(() {
          _chapters[chapterIndex] = chapter.copyWith(imageUrls: imageUrls);
        });
      }
    } catch (e) {
      LogHelper.debug('[漫画阅读器] 预加载$label失败: $e');
    } finally {
      _preloadingChapterIndices.remove(chapterIndex);
    }
  }

  // ==================== 配置切换 ====================

  void _switchPageMode(MangaPageMode mode) {
    if (mode == _pageMode) return;

    // 保存当前页码
    final savedPage = _currentPageIndex;

    setState(() {
      _pageMode = mode;
    });

    // 更新配置
    _readConfig.setMangaPageMode(mode == MangaPageMode.verticalScroll ? 0 : 1);

    // 重新初始化控制器
    _initControllers();

    // 跳转到之前的页码
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      if (mode == MangaPageMode.horizontalPage &&
          _horizontalPageController != null &&
          _horizontalPageController!.hasClients) {
        _horizontalPageController!.jumpToPage(savedPage);
      } else if (mode == MangaPageMode.verticalScroll &&
          _verticalScrollController != null &&
          _verticalScrollController!.hasClients &&
          _imageUrls.isNotEmpty) {
        final viewportWidth = MediaQuery.sizeOf(context).width;
        final itemHeight = viewportWidth / MangaDefaults.imageAspectRatio + 4;
        _verticalScrollController!.jumpTo(
          (itemHeight * savedPage).clamp(
            0.0,
            _verticalScrollController!.position.maxScrollExtent,
          ),
        );
      }
    });

    _showSnackBar(
      mode == MangaPageMode.verticalScroll ? '已切换到垂直滚动模式' : '已切换到水平翻页模式',
    );
  }

  // ==================== 构建 UI ====================

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      autofocus: true,
      child: Listener(
        onPointerSignal: _handlePointerSignal,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: LayoutBuilder(
            builder: (context, constraints) {
              _scheduleViewportReanchor(constraints.maxWidth);
              return Stack(
                children: [
                  // 主内容区域
                  _buildBody(),
                  // 顶部菜单
                  if (_showMenu) _buildTopBar(),
                  if (_showMenu && !_isLoading && _errorMessage == null)
                    _buildZoomRail(),
                  // 底部菜单
                  if (_showMenu) _buildBottomBar(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    if (_chapters.isEmpty || _currentChapterIndex >= _chapters.length) {
      return const SizedBox.shrink();
    }

    final chapter = _chapters[_currentChapterIndex];

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
        color: Colors.black87,
        child: Row(
          children: [
            // 返回按钮
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            // 章节标题
            Expanded(
              child: Text(
                TextSanitizer.displayText(chapter.title),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // 章节切换按钮
            IconButton(
              icon: const Icon(Icons.chevron_left, color: Colors.white),
              tooltip: '上一页',
              onPressed: _canGoPreviousPageOrChapter ? _goToPreviousPage : null,
            ),
            _buildPageIndicator(),
            IconButton(
              icon: const Icon(Icons.chevron_right, color: Colors.white),
              tooltip: '下一页',
              onPressed: _canGoNextPageOrChapter ? _goToNextPage : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageIndicator() {
    final total = _imageUrls.length;
    if (total <= 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          '0 / 0',
          style: TextStyle(color: Colors.white, fontSize: 14),
        ),
      );
    }

    if (_isEditingPage) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 48,
              height: 32,
              child: TextField(
                controller: _pageInputController,
                focusNode: _pageInputFocusNode,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.go,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 7,
                  ),
                  filled: true,
                  fillColor: Colors.white12,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.white38),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.white),
                  ),
                ),
                onSubmitted: (_) => _submitPageInput(),
              ),
            ),
            Text(
              ' / $total',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: _startPageInput,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          '${_currentPageIndex + 1} / $total',
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildZoomRail() {
    final availableHeight = MediaQuery.sizeOf(context).height;
    final railHeight = (availableHeight / 3).clamp(180.0, 280.0).toDouble();

    return Positioned.fill(
      child: SafeArea(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Container(
              width: 48,
              height: railHeight,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                children: [
                  IconButton(
                    tooltip: '放大',
                    icon: const Icon(Icons.add, color: Colors.white),
                    onPressed: _imageScale >= _maxImageScale
                        ? null
                        : () => _adjustImageScale(_imageScaleStep),
                  ),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                          overlayColor: Colors.white24,
                        ),
                        child: Slider(
                          value: _imageScale,
                          min: _minImageScale,
                          max: _maxImageScale,
                          divisions: 18,
                          onChanged: _setImageScale,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '缩小',
                    icon: const Icon(Icons.remove, color: Colors.white),
                    onPressed: _imageScale <= _minImageScale
                        ? null
                        : () => _adjustImageScale(-_imageScaleStep),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _startPageInput() {
    if (_imageUrls.isEmpty) return;
    setState(() {
      _isEditingPage = true;
      _pageInputController.text = '${_currentPageIndex + 1}';
      _pageInputController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _pageInputController.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) _pageInputFocusNode.requestFocus();
    });
  }

  void _submitPageInput() {
    final input = int.tryParse(_pageInputController.text.trim());
    if (input == null || _imageUrls.isEmpty) {
      setState(() => _isEditingPage = false);
      return;
    }
    final targetPage = (input - 1).clamp(0, _imageUrls.length - 1);
    _jumpToImagePage(targetPage);
  }

  Widget _buildBottomBar() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.black87,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 进度条
            if (_imageUrls.isNotEmpty)
              Slider(
                value: _currentPageIndex.toDouble(),
                min: 0,
                max: (_imageUrls.length - 1).toDouble(),
                onChanged: (value) {
                  final page = value.round();
                  _jumpToImagePage(page);
                },
              ),
            // 控制按钮行
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // 翻页模式切换
                _buildMenuButton(
                  icon: _pageMode == MangaPageMode.verticalScroll
                      ? Icons.view_agenda
                      : Icons.view_carousel,
                  label: _pageMode == MangaPageMode.verticalScroll
                      ? '垂直'
                      : '水平',
                  onTap: () {
                    _switchPageMode(
                      _pageMode == MangaPageMode.verticalScroll
                          ? MangaPageMode.horizontalPage
                          : MangaPageMode.verticalScroll,
                    );
                  },
                ),
                // 自动翻页
                _buildMenuButton(
                  icon: _autoPageEnabled ? Icons.timer : Icons.timer_off,
                  label: _autoPageEnabled ? '自动开' : '自动关',
                  onTap: _toggleAutoPage,
                ),
                _buildMenuButton(
                  icon: Icons.downloading,
                  label: '预载',
                  onTap: _showMangaPreloadDialog,
                ),
                // 上一章
                _buildMenuButton(
                  icon: Icons.chevron_left,
                  label: '上一页',
                  onTap: _canGoPreviousPageOrChapter ? _goToPreviousPage : null,
                ),
                _buildMenuButton(
                  icon: Icons.refresh,
                  label: '刷新',
                  onTap: _refreshCurrentChapter,
                ),
                // 下一页
                _buildMenuButton(
                  icon: Icons.chevron_right,
                  label: '下一页',
                  onTap: _canGoNextPageOrChapter ? _goToNextPage : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuButton({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: onTap != null ? Colors.white : Colors.white38,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: onTap != null ? Colors.white : Colors.white38,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('加载中...', style: TextStyle(color: Colors.white54)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.white54),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _loadChapterImages(_currentChapterIndex),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    if (_imageUrls.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.image_not_supported,
              size: 64,
              color: Colors.white54,
            ),
            const SizedBox(height: 16),
            const Text('该章节没有图片', style: TextStyle(color: Colors.white54)),
            const SizedBox(height: 16),
            if (_currentChapterIndex < _chapters.length - 1)
              ElevatedButton(
                onPressed: _goToNextChapter,
                child: const Text('下一章'),
              ),
          ],
        ),
      );
    }

    // 根据翻页模式构建不同的视图
    if (_pageMode == MangaPageMode.verticalScroll) {
      return _buildVerticalScrollView();
    } else {
      return _buildHorizontalPageView();
    }
  }

  /// 垂直滚动模式
  Widget _buildVerticalScrollView() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: _handleTapRegion,
      child: ScrollbarTheme(
        data: ScrollbarThemeData(
          thumbColor: WidgetStateProperty.all(Colors.white70),
          trackColor: WidgetStateProperty.all(Colors.white24),
          trackBorderColor: WidgetStateProperty.all(Colors.white12),
          thickness: WidgetStateProperty.all(10),
          radius: const Radius.circular(6),
        ),
        child: Scrollbar(
          controller: _verticalScrollController,
          thumbVisibility: true,
          trackVisibility: true,
          interactive: true,
          child: ListView.builder(
            controller: _verticalScrollController,
            itemCount: _imageUrls.length,
            itemBuilder: (context, index) {
              if (index >= _imageUrls.length) return const SizedBox.shrink();
              return _buildVerticalImageItem(_imageUrls[index], index);
            },
          ),
        ),
      ),
    );
  }

  /// 水平翻页模式
  Widget _buildHorizontalPageView() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: _handleTapRegion,
      child: PageView.builder(
        controller: _horizontalPageController,
        itemCount: _imageUrls.length,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, index) {
          if (index >= _imageUrls.length) return const SizedBox.shrink();
          return _buildImagePage(_imageUrls[index]);
        },
      ),
    );
  }

  /// 处理点击区域
  void _handleTapRegion(TapUpDetails details) {
    final screenWidth = MediaQuery.of(context).size.width;
    final tapX = details.globalPosition.dx;

    // 点击中间区域显示/隐藏菜单
    if (tapX > screenWidth * MangaDefaults.leftTapArea &&
        tapX < screenWidth * MangaDefaults.rightTapArea) {
      _toggleMenu();
    }
    // 点击左侧区域 -> 上一页
    else if (tapX < screenWidth * MangaDefaults.leftTapArea) {
      _goToPreviousPage();
    }
    // 点击右侧区域 -> 下一页
    else {
      _goToNextPage();
    }
  }

  /// 垂直滚动模式的图片项（固定宽高比）
  Widget _buildVerticalImageItem(String imageUrl, int index) {
    final encodedUrl = _encodeImageUrl(imageUrl);

    return AspectRatio(
      aspectRatio: MangaDefaults.imageAspectRatio,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        child: ClipRect(
          child: Transform.scale(
            scale: _imageScale,
            alignment: Alignment.center,
            child: _hasImageDecode
                ? _buildDecodedImage(encodedUrl, brokenIconSize: 48)
                : CachedNetworkImage(
                    imageUrl: encodedUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const Center(
                      child: CircularProgressIndicator(color: Colors.white54),
                    ),
                    errorWidget: (context, url, error) {
                      LogHelper.warning('[漫画阅读器] 图片加载失败: $url, error: $error');
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.broken_image,
                              size: 48,
                              color: Colors.white54,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '图片加载失败',
                              style: TextStyle(color: Colors.white54),
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: () => _retryImage(encodedUrl),
                              child: const Text('重试'),
                            ),
                          ],
                        ),
                      );
                    },
                    httpHeaders: _getHeadersForUrl(encodedUrl),
                  ),
          ),
        ),
      ),
    );
  }

  /// 水平翻页模式的图片页
  Widget _buildImagePage(String imageUrl) {
    final encodedUrl = _encodeImageUrl(imageUrl);

    return ClipRect(
      child: Transform.scale(
        scale: _imageScale,
        alignment: Alignment.center,
        child: Center(
          child: _hasImageDecode
              ? _buildDecodedImage(encodedUrl, brokenIconSize: 64)
              : CachedNetworkImage(
                  imageUrl: encodedUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Colors.white54),
                  ),
                  errorWidget: (context, url, error) {
                    LogHelper.warning('[漫画阅读器] 图片加载失败: $url, error: $error');
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.broken_image,
                            size: 64,
                            color: Colors.white54,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '图片加载失败',
                            style: TextStyle(color: Colors.white54),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: () => _retryImage(encodedUrl),
                            child: const Text('重试'),
                          ),
                        ],
                      ),
                    );
                  },
                  httpHeaders: _getHeadersForUrl(encodedUrl),
                ),
        ),
      ),
    );
  }

  /// 编码图片 URL 中的特殊字符
  bool get _hasImageDecode =>
      (widget.source?.contentRule?.imageDecode ?? '').trim().isNotEmpty;

  Widget _buildDecodedImage(
    String encodedUrl, {
    required double brokenIconSize,
  }) {
    return FutureBuilder<Uint8List?>(
      future: _loadDecodedImage(encodedUrl),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white54),
          );
        }
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty || snapshot.hasError) {
          LogHelper.warning(
            '[漫画阅读器] imageDecode 图片加载失败: $encodedUrl, error=${snapshot.error}',
          );
          return _buildImageError(encodedUrl, brokenIconSize);
        }
        return Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) {
            LogHelper.warning(
              '[漫画阅读器] imageDecode 图片渲染失败: $encodedUrl',
              error: error,
              stackTrace: stackTrace,
            );
            return _buildImageError(encodedUrl, brokenIconSize);
          },
        );
      },
    );
  }

  Widget _buildImageError(String encodedUrl, double brokenIconSize) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image, size: brokenIconSize, color: Colors.white54),
          const SizedBox(height: 8),
          const Text('图片加载失败', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () => _retryImage(encodedUrl),
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Future<void> _retryImage(String encodedUrl) async {
    if (_hasImageDecode) {
      _decodedImageCache.remove(encodedUrl);
      _decodedImageFutureCache.remove(encodedUrl);
    } else {
      await CachedNetworkImageProvider(
        encodedUrl,
        headers: _getHeadersForUrl(encodedUrl),
      ).evict();
    }

    if (!_isDisposed && mounted) {
      setState(() {});
    }
  }

  Future<Uint8List?> _loadDecodedImage(String encodedUrl) {
    final cached = _decodedImageCache.remove(encodedUrl);
    if (cached != null) {
      _decodedImageCache[encodedUrl] = cached;
      return Future.value(cached);
    }

    final inFlight = _decodedImageFutureCache[encodedUrl];
    if (inFlight != null) return inFlight;

    final request = _fetchDecodedImage(encodedUrl);
    _decodedImageFutureCache[encodedUrl] = request;
    unawaited(
      request.whenComplete(() {
        if (identical(_decodedImageFutureCache[encodedUrl], request)) {
          _decodedImageFutureCache.remove(encodedUrl);
        }
      }),
    );
    return request;
  }

  Future<Uint8List?> _fetchDecodedImage(String encodedUrl) async {
    try {
      final dio = DioHelper.create();
      final response = await dio.get<List<int>>(
        encodedUrl,
        options: Options(
          responseType: ResponseType.bytes,
          headers: _getHeadersForUrl(encodedUrl),
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;

      final decoded = BookContentService.decodeImageBytes(
        source: widget.source,
        book: widget.book,
        imageUrl: encodedUrl,
        bytes: Uint8List.fromList(data),
      );
      if (decoded == null || decoded.isEmpty) return null;

      _cacheDecodedImage(encodedUrl, decoded);
      return decoded;
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[漫画阅读器] imageDecode 图片请求失败: $encodedUrl',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  void _cacheDecodedImage(String encodedUrl, Uint8List decoded) {
    _decodedImageCache.remove(encodedUrl);
    _decodedImageCache[encodedUrl] = decoded;
    while (_decodedImageCache.length > _maxDecodedImageCacheEntries) {
      _decodedImageCache.remove(_decodedImageCache.keys.first);
    }
  }

  String _encodeImageUrl(String url) {
    if (url.isEmpty) return url;
    if (url.startsWith('data:')) return url;

    try {
      final uri = Uri.parse(url);
      if (uri.hasScheme) {
        return uri.toString();
      }
      return url;
    } catch (e) {
      LogHelper.warning('[漫画阅读器] URL 编码失败: $url, error: $e');
      return url;
    }
  }

  /// 根据 URL 获取请求头
  Map<String, String> _getHeadersForUrl(String url) {
    final headers = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    };

    try {
      final uri = Uri.parse(url);
      headers['Referer'] = '${uri.scheme}://${uri.host}/';
    } catch (_) {}

    return headers;
  }
}
