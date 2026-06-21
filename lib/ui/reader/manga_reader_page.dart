import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';
import '../../model/book_content.dart';
import '../../providers/chapter_provider.dart';
import '../../utils/logger.dart';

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
  late PageController _pageController;
  late int _currentChapterIndex;
  late int _currentPageIndex;

  List<BookChapter> _chapters = [];
  List<String> _imageUrls = [];
  bool _isLoading = true;
  String? _errorMessage;

  // 预加载配置
  static const int _preloadCount = 3; // 预加载前后3页

  // 防抖相关
  Timer? _debounceTimer;
  bool _isDisposed = false;

  // 章节图片缓存
  final Map<int, List<String>> _chapterImageCache = {};

  @override
  void initState() {
    super.initState();
    _currentChapterIndex = widget.initialChapterIndex;
    _currentPageIndex = widget.initialPageIndex;
    _pageController = PageController(initialPage: _currentPageIndex);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initChapters();
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _debounceTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initChapters() async {
    if (_isDisposed) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 获取章节列表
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

      // 确保索引有效
      _currentChapterIndex = _currentChapterIndex.clamp(0, _chapters.length - 1);

      // 加载当前章节的图片
      await _loadChapterImages(_currentChapterIndex);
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

  Future<void> _loadChapterImages(int chapterIndex) async {
    if (_isDisposed) return;
    if (chapterIndex < 0 || chapterIndex >= _chapters.length) return;

    // 检查缓存
    if (_chapterImageCache.containsKey(chapterIndex)) {
      _updateState(chapterIndex, _chapterImageCache[chapterIndex]!);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final chapter = _chapters[chapterIndex];

      // 如果章节已有缓存的图片 URL
      if (chapter.imageUrls.isNotEmpty) {
        _chapterImageCache[chapterIndex] = chapter.imageUrls;
        _updateState(chapterIndex, chapter.imageUrls);
        return;
      }

      // 从网络获取图片 URL
      if (widget.source != null) {
        final imageUrls = await BookContentService.getChapterImages(
          source: widget.source!,
          book: widget.book,
          chapter: chapter,
        ).timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            LogHelper.warning('[漫画阅读器] 获取图片超时');
            return <String>[];
          },
        );

        if (_isDisposed) return;

        if (imageUrls.isEmpty) {
          setState(() {
            _isLoading = false;
            _errorMessage = '该章节没有图片或加载失败';
          });
          return;
        }

        // 缓存图片 URL
        _chapterImageCache[chapterIndex] = imageUrls;
        _updateState(chapterIndex, imageUrls);
      }
    } catch (e) {
      LogHelper.error('[漫画阅读器] 加载章节图片失败', error: e);
      if (!_isDisposed) {
        setState(() {
          _isLoading = false;
          _errorMessage = '加载图片失败: $e';
        });
      }
    }
  }

  void _updateState(int chapterIndex, List<String> imageUrls) {
    if (_isDisposed) return;

    setState(() {
      _imageUrls = imageUrls;
      _currentChapterIndex = chapterIndex;
      _currentPageIndex = 0;
      _isLoading = false;
      _errorMessage = null;
    });

    // 安全跳转到第一页
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }

    // 预加载相邻章节
    _preloadAdjacentChapters();
  }

  void _onPageChanged(int index) {
    if (_isDisposed) return;

    setState(() {
      _currentPageIndex = index;
    });

    // 防抖处理：延迟预加载，避免快速翻页时频繁请求
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_isDisposed) {
        _preloadImagesAroundCurrentPage(index);
      }
    });
  }

  /// 预加载当前页面前后的图片
  void _preloadImagesAroundCurrentPage(int currentIndex) {
    final start = (currentIndex - _preloadCount).clamp(0, _imageUrls.length - 1);
    final end = (currentIndex + _preloadCount).clamp(0, _imageUrls.length - 1);

    for (int i = start; i <= end; i++) {
      if (i != currentIndex && i < _imageUrls.length) {
        // CachedNetworkImage 会自动缓存，这里只是触发预加载
        precacheImage(
          CachedNetworkImageProvider(_imageUrls[i]),
          context,
        ).catchError((_) {}); // 忽略预加载错误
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

  /// 预加载相邻章节
  void _preloadAdjacentChapters() {
    // 预加载下一章
    _preloadNextChapter();
    // 预加载上一章
    _preloadPreviousChapter();
  }

  Future<void> _preloadNextChapter() async {
    final nextIndex = _currentChapterIndex + 1;
    if (nextIndex >= _chapters.length) return;
    if (_chapterImageCache.containsKey(nextIndex)) return;

    final nextChapter = _chapters[nextIndex];
    if (nextChapter.imageUrls.isNotEmpty) {
      _chapterImageCache[nextIndex] = nextChapter.imageUrls;
      return;
    }

    try {
      if (widget.source != null) {
        final imageUrls = await BookContentService.getChapterImages(
          source: widget.source!,
          book: widget.book,
          chapter: nextChapter,
        ).timeout(const Duration(seconds: 20));

        if (imageUrls.isNotEmpty && !_isDisposed) {
          _chapterImageCache[nextIndex] = imageUrls;
          setState(() {
            _chapters[nextIndex] = nextChapter.copyWith(imageUrls: imageUrls);
          });
        }
      }
    } catch (e) {
      LogHelper.debug('[漫画阅读器] 预加载下一章失败: $e');
    }
  }

  Future<void> _preloadPreviousChapter() async {
    final prevIndex = _currentChapterIndex - 1;
    if (prevIndex < 0) return;
    if (_chapterImageCache.containsKey(prevIndex)) return;

    final prevChapter = _chapters[prevIndex];
    if (prevChapter.imageUrls.isNotEmpty) {
      _chapterImageCache[prevIndex] = prevChapter.imageUrls;
      return;
    }

    try {
      if (widget.source != null) {
        final imageUrls = await BookContentService.getChapterImages(
          source: widget.source!,
          book: widget.book,
          chapter: prevChapter,
        ).timeout(const Duration(seconds: 20));

        if (imageUrls.isNotEmpty && !_isDisposed) {
          _chapterImageCache[prevIndex] = imageUrls;
          setState(() {
            _chapters[prevIndex] = prevChapter.copyWith(imageUrls: imageUrls);
          });
        }
      }
    } catch (e) {
      LogHelper.debug('[漫画阅读器] 预加载上一章失败: $e');
    }
  }

  void _goToNextPage() {
    if (_currentPageIndex < _imageUrls.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _goToNextChapter();
    }
  }

  void _goToPreviousPage() {
    if (_currentPageIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _goToPreviousChapter();
    }
  }

  void _goToNextChapter() {
    if (_currentChapterIndex < _chapters.length - 1) {
      _loadChapterImages(_currentChapterIndex + 1);
    } else {
      // 已经是最后一章
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已经是最后一章'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _goToPreviousChapter() {
    if (_currentChapterIndex > 0) {
      // 跳转到上一章的最后一页
      _loadChapterImages(_currentChapterIndex - 1).then((_) {
        if (!_isDisposed && _imageUrls.isNotEmpty && _pageController.hasClients) {
          _pageController.jumpToPage(_imageUrls.length - 1);
          setState(() {
            _currentPageIndex = _imageUrls.length - 1;
          });
        }
      });
    } else {
      // 已经是第一章
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已经是第一章'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    if (_chapters.isEmpty || _currentChapterIndex >= _chapters.length) {
      return AppBar(backgroundColor: Colors.black87);
    }

    final chapter = _chapters[_currentChapterIndex];
    return AppBar(
      backgroundColor: Colors.black87,
      title: Text(
        chapter.title,
        style: const TextStyle(fontSize: 14),
      ),
      actions: [
        // 章节切换按钮
        IconButton(
          icon: const Icon(Icons.skip_previous),
          tooltip: '上一章',
          onPressed: _currentChapterIndex > 0 ? _goToPreviousChapter : null,
        ),
        // 页码指示
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '${_currentPageIndex + 1} / ${_imageUrls.length}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.skip_next),
          tooltip: '下一章',
          onPressed: _currentChapterIndex < _chapters.length - 1 ? _goToNextChapter : null,
        ),
      ],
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
            const Icon(Icons.image_not_supported, size: 64, color: Colors.white54),
            const SizedBox(height: 16),
            const Text(
              '该章节没有图片',
              style: TextStyle(color: Colors.white54),
            ),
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

    return GestureDetector(
      onTapUp: (details) {
        final screenWidth = MediaQuery.of(context).size.width;
        final tapX = details.globalPosition.dx;

        // 点击左半部分 -> 上一页
        if (tapX < screenWidth * 0.3) {
          _goToPreviousPage();
        }
        // 点击右半部分 -> 下一页
        else if (tapX > screenWidth * 0.7) {
          _goToNextPage();
        }
      },
      child: PageView.builder(
        controller: _pageController,
        itemCount: _imageUrls.length,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, index) {
          if (index >= _imageUrls.length) return const SizedBox.shrink();
          return _buildImagePage(_imageUrls[index]);
        },
      ),
    );
  }

  Widget _buildImagePage(String imageUrl) {
    // 编码 URL 中的特殊字符
    final encodedUrl = _encodeImageUrl(imageUrl);

    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 5.0,
      child: Center(
        child: CachedNetworkImage(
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
                  const Icon(Icons.broken_image, size: 64, color: Colors.white54),
                  const SizedBox(height: 8),
                  const Text(
                    '图片加载失败',
                    style: TextStyle(color: Colors.white54),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {}); // 触发重建以重试
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            );
          },
          httpHeaders: _getHeadersForUrl(encodedUrl),
        ),
      ),
    );
  }

  /// 编码图片 URL 中的特殊字符
  String _encodeImageUrl(String url) {
    if (url.isEmpty) return url;

    // data: URL 不需要编码
    if (url.startsWith('data:')) return url;

    try {
      final uri = Uri.parse(url);
      // 如果 URL 已经是有效的 URI，直接返回
      if (uri.hasScheme) {
        return uri.toString();
      }
      return url;
    } catch (e) {
      // URL 解析失败，尝试手动编码
      LogHelper.warning('[漫画阅读器] URL 编码失败: $url, error: $e');
      return url;
    }
  }

  /// 根据 URL 获取请求头
  Map<String, String> _getHeadersForUrl(String url) {
    final headers = <String, String>{
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    };

    // 根据域名设置 Referer
    try {
      final uri = Uri.parse(url);
      headers['Referer'] = '${uri.scheme}://${uri.host}/';
    } catch (_) {}

    return headers;
  }
}
