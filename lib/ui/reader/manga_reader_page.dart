import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';
import '../../model/book_content.dart';
import '../../model/book_chapter_list.dart';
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
  bool _isLoadingImages = false;
  String? _errorMessage;

  // 缩放相关
  double _scale = 1.0;
  double _previousScale = 1.0;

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
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initChapters() async {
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

      _chapters = chapterProvider.chapters;

      if (_chapters.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = '没有章节';
        });
        return;
      }

      // 确保索引有效
      if (_currentChapterIndex >= _chapters.length) {
        _currentChapterIndex = _chapters.length - 1;
      }

      // 加载当前章节的图片
      await _loadChapterImages(_currentChapterIndex);
    } catch (e) {
      LogHelper.error('[漫画阅读器] 初始化失败', error: e);
      setState(() {
        _isLoading = false;
        _errorMessage = '加载失败: $e';
      });
    }
  }

  Future<void> _loadChapterImages(int chapterIndex) async {
    if (chapterIndex < 0 || chapterIndex >= _chapters.length) return;

    setState(() {
      _isLoadingImages = true;
    });

    try {
      final chapter = _chapters[chapterIndex];

      // 如果章节已有缓存的图片 URL
      if (chapter.imageUrls.isNotEmpty) {
        setState(() {
          _imageUrls = chapter.imageUrls;
          _currentChapterIndex = chapterIndex;
          _currentPageIndex = 0;
          _isLoadingImages = false;
          _isLoading = false;
        });
        _pageController.jumpToPage(0);
        return;
      }

      // 从网络获取图片 URL
      if (widget.source != null) {
        final imageUrls = await BookContentService.getChapterImages(
          source: widget.source!,
          book: widget.book,
          chapter: chapter,
        );

        setState(() {
          _imageUrls = imageUrls;
          _currentChapterIndex = chapterIndex;
          _currentPageIndex = 0;
          _isLoadingImages = false;
          _isLoading = false;
        });
        _pageController.jumpToPage(0);
      }
    } catch (e) {
      LogHelper.error('[漫画阅读器] 加载章节图片失败', error: e);
      setState(() {
        _isLoadingImages = false;
        _errorMessage = '加载图片失败: $e';
      });
    }
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentPageIndex = index;
    });

    // 自动加载下一章
    if (index >= _imageUrls.length - 2) {
      _preloadNextChapter();
    }
  }

  Future<void> _preloadNextChapter() async {
    final nextIndex = _currentChapterIndex + 1;
    if (nextIndex >= _chapters.length) return;

    final nextChapter = _chapters[nextIndex];
    if (nextChapter.imageUrls.isNotEmpty) return; // 已有缓存

    try {
      if (widget.source != null) {
        final imageUrls = await BookContentService.getChapterImages(
          source: widget.source!,
          book: widget.book,
          chapter: nextChapter,
        );

        // 更新章节的图片 URL
        if (imageUrls.isNotEmpty) {
          setState(() {
            _chapters[nextIndex] = nextChapter.copyWith(imageUrls: imageUrls);
          });
        }
      }
    } catch (e) {
      LogHelper.warning('[漫画阅读器] 预加载下一章失败: $e');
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
    }
  }

  void _goToPreviousChapter() {
    if (_currentChapterIndex > 0) {
      _loadChapterImages(_currentChapterIndex - 1);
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
    if (_chapters.isEmpty) return AppBar();

    final chapter = _chapters[_currentChapterIndex];
    return AppBar(
      backgroundColor: Colors.black87,
      title: Text(
        chapter.title,
        style: const TextStyle(fontSize: 14),
      ),
      actions: [
        // 页码指示
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '${_currentPageIndex + 1} / ${_imageUrls.length}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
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
      return const Center(
        child: Text(
          '没有图片',
          style: TextStyle(color: Colors.white54),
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
          return _buildImagePage(_imageUrls[index]);
        },
      ),
    );
  }

  Widget _buildImagePage(String imageUrl) {
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 5.0,
      child: Center(
        child: CachedNetworkImage(
          imageUrl: imageUrl,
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
                      // 重新加载
                      setState(() {});
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            );
          },
          httpHeaders: const {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            'Referer': '',
          },
        ),
      ),
    );
  }
}
