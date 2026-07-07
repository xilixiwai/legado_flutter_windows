import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../config/app_constants.dart';
import '../../providers/book_detail_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/chapter_provider.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/dao/book_dao.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../utils/logger.dart';
import '../../utils/source_type_utils.dart';
import '../../utils/text_sanitizer.dart';
import '../../model/temp_progress_manager.dart';
import '../reader/read_page.dart';
import '../reader/manga_reader_page.dart';
import '../reader/video_player_page.dart';
import 'chapter_list_page.dart';

class BookInfoPage extends StatefulWidget {
  final SearchBook? searchBook;
  final BookSource? source;
  final String? bookUrl;

  const BookInfoPage({super.key, this.searchBook, this.source, this.bookUrl});

  @override
  State<BookInfoPage> createState() => _BookInfoPageState();
}

class _BookInfoPageState extends State<BookInfoPage> {
  Book? _dbBook; // 从数据库读取的书籍（包含阅读进度）

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadBookData();
    });
  }

  /// 优先从数据库读取书籍信息（包含阅读进度）
  /// 如果数据库中没有（如从发现页刚搜索到的书），则使用传递的数据
  Future<void> _loadBookData() async {
    // 1. 获取 bookUrl
    final url = widget.bookUrl ?? widget.searchBook?.bookUrl;
    if (url == null) {
      LogHelper.warning('[BookInfoPage] 无法获取 bookUrl');
      return;
    }

    // 2. 尝试从数据库读取
    try {
      final db = context.read<AppDatabase>();
      final bookDao = BookDao(db);
      final dbBook = await bookDao.getBookByUrl(url);

      if (dbBook != null && mounted) {
        // 数据库中有 → 使用数据库数据（包含阅读进度）
        // 将数据库 Book 转换为实体 Book
        final book = _fromDbModel(dbBook);
        LogHelper.info(
          '[BookInfoPage] 从数据库读取书籍: ${book.name}, durChapterIndex=${book.durChapterIndex}',
        );
        setState(() => _dbBook = book);

        // 同时更新 BookDetailProvider 的数据
        final provider = context.read<BookDetailProvider>();
        provider.setBook(book);
      } else {
        LogHelper.info('[BookInfoPage] 数据库中无此书，检查临时进度');

        // 数据库中没有，检查是否有临时进度
        final tempProgress = TempProgressManager().getProgress(url);
        if (tempProgress != null && mounted) {
          final tempIndex = tempProgress['chapterIndex'] as int? ?? 0;
          final tempPos = tempProgress['chapterPos'] as int? ?? 0;
          final tempTitle = tempProgress['chapterTitle'] as String?;
          LogHelper.info('[BookInfoPage] 使用临时进度: 章节=$tempIndex, 页=$tempPos');

          // 创建带临时进度的 Book 对象
          final provider = context.read<BookDetailProvider>();
          if (provider.book != null) {
            final bookWithProgress = provider.book!.copyWith(
              durChapterIndex: tempIndex,
              durChapterPos: tempPos,
              durChapterTitle: tempTitle,
            );
            setState(() => _dbBook = bookWithProgress);
            provider.setBook(bookWithProgress);
          }
        }
      }
    } catch (e) {
      LogHelper.error('[BookInfoPage] 从数据库读取书籍失败', error: e);
    }

    // 3. 继续加载详情页规则（获取最新简介、最新章节等信息）
    // 必须等待完成，避免 loadBookInfo 的网络请求覆盖阅读进度
    await _loadBookInfo();

    // 4. 预加载章节列表（门禁：确保进入目录页时数据已 ready）
    _preloadChapters();
  }

  /// 预加载章节列表（不阻塞 UI，确保目录页数据 ready）
  void _preloadChapters() async {
    final book = _dbBook ?? context.read<BookDetailProvider>().book;
    if (book == null) {
      LogHelper.warning('[目录预加载] book==null, 跳过');
      return;
    }
    if (!mounted) {
      LogHelper.warning('[目录预加载] !mounted, 跳过');
      return;
    }

    final chapterProvider = context.read<ChapterProvider>();
    final state = chapterProvider.getState(book.bookUrl);
    LogHelper.info(
      '[目录预加载] bookUrl=${book.bookUrl}, origin=${book.origin}, source=${widget.source?.bookSourceUrl ?? "null"}, state=${state.state}',
    );
    if (SourceTypeUtils.isVideoBook(book: book, source: widget.source)) {
      LogHelper.info('[目录预加载] 视频源仅加载目录，不预加载视频正文');
    }

    // 仅在 idle 状态时触发（避免重复加载）
    if (state.state != ChapterLoadState.idle) {
      LogHelper.info('[目录预加载] state=${state.state}, 不是idle, 跳过');
      return;
    }

    LogHelper.info('[目录预加载] 开始加载章节...');
    await chapterProvider.loadChapters(book: book, source: widget.source);
    final newState = chapterProvider.getState(book.bookUrl);
    LogHelper.info(
      '[目录预加载] 完成: state=${newState.state}, count=${newState.chapters?.length ?? 0}, error=${newState.error ?? "无"}',
    );
  }

  /// 刷新书籍信息（从源重新获取）
  Future<void> _refreshBook() async {
    final provider = context.read<BookDetailProvider>();
    if (provider.source == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('无书源，无法刷新'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    LogHelper.info('[BookInfoPage] 开始刷新书籍信息...');
    final changes = await provider.refreshBookInfo();

    if (!mounted) return;

    if (changes.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书籍信息无变化')));
    } else {
      final msg = changes.entries.map((e) => '${e.key}: ${e.value}').join('\n');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已更新\n$msg'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// 刷新章节目录（强制重新获取）
  Future<void> _refreshToc() async {
    final book = _dbBook ?? context.read<BookDetailProvider>().book;
    if (book == null || !mounted) return;

    final source = widget.source ?? context.read<BookDetailProvider>().source;
    if (source == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('无书源，无法刷新'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    LogHelper.info('[BookInfoPage] 开始刷新章节目录...');
    final chapterProvider = context.read<ChapterProvider>();
    final oldCount = chapterProvider.rawChapters.length;

    await chapterProvider.refreshChapters(book: book, source: source);

    if (!mounted) return;

    final newCount = chapterProvider.rawChapters.length;
    if (newCount != oldCount) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('目录已更新: $oldCount → $newCount 章')));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('目录无变化')));
    }
  }

  /// 全部刷新（书籍信息 + 章节目录）
  Future<void> _refreshAll() async {
    LogHelper.info('[BookInfoPage] 开始全部刷新...');

    // 显示进度对话框
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在同步...'),
          ],
        ),
      ),
    );

    // 先刷新书籍信息
    await _refreshBook();

    // 再刷新目录
    await _refreshToc();

    // 关闭进度对话框
    if (mounted) {
      Navigator.pop(context);
      LogHelper.info('[BookInfoPage] 全部刷新完成');
    }
  }

  /// 将数据库 Book 转换为实体 Book
  Book _fromDbModel(dynamic dbBook) {
    return Book(
      bookUrl: dbBook.bookUrl ?? '',
      tocUrl: dbBook.tocUrl ?? '',
      origin: dbBook.origin ?? AppConstants.localBookOrigin,
      originName: dbBook.originName ?? '',
      name: dbBook.name ?? '',
      author: dbBook.author ?? '',
      kind: dbBook.kind,
      customTag: dbBook.customTag,
      coverUrl: dbBook.coverUrl,
      customCoverUrl: dbBook.customCoverUrl,
      intro: dbBook.intro,
      customIntro: dbBook.customIntro,
      charset: dbBook.charset,
      type: dbBook.type ?? 0,
      group: dbBook.group ?? 0,
      latestChapterTitle: dbBook.latestChapterTitle,
      latestChapterTime: dbBook.latestChapterTime ?? 0,
      lastCheckTime: dbBook.lastCheckTime ?? 0,
      lastCheckCount: dbBook.lastCheckCount ?? 0,
      totalChapterNum: dbBook.totalChapterNum ?? 0,
      durChapterTitle: dbBook.durChapterTitle,
      durChapterIndex: dbBook.durChapterIndex ?? 0,
      durChapterPos: dbBook.durChapterPos ?? 0,
      durChapterTime: dbBook.durChapterTime ?? 0,
      wordCount: dbBook.wordCount,
      canUpdate: dbBook.canUpdate ?? true,
      order: dbBook.order ?? 0,
      originOrder: dbBook.originOrder ?? 0,
      variable: dbBook.variable,
      readConfig: dbBook.readConfig,
      syncTime: dbBook.syncTime ?? 0,
    );
  }

  Future<void> _loadBookInfo() async {
    final searchBook = widget.searchBook;
    if (searchBook != null) {
      await context.read<BookDetailProvider>().loadBookInfo(
        searchBook: searchBook,
        source: widget.source,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<BookDetailProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.book == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.errorMessage != null && provider.book == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(TextSanitizer.displayText(provider.errorMessage)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadBookInfo,
                    child: const Text('重试'),
                  ),
                ],
              ),
            );
          }

          final book = provider.book;
          if (book == null) {
            return const Center(child: Text('无法加载书籍信息'));
          }

          return _buildBookInfo(book, provider);
        },
      ),
    );
  }

  Widget _buildBookInfo(Book book, BookDetailProvider provider) {
    return CustomScrollView(
      slivers: [
        _buildAppBar(book),
        SliverToBoxAdapter(child: _buildBookDetails(book)),
        SliverToBoxAdapter(child: _buildActionButtons(book, provider)),
        SliverToBoxAdapter(child: _buildBookIntro(book)),
        SliverToBoxAdapter(child: _buildSourceInfo(book, provider)),
      ],
    );
  }

  Widget _buildAppBar(Book book) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        tooltip: '返回',
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onSelected: (value) {
            switch (value) {
              case 'refresh_info':
                _refreshBook();
                break;
              case 'refresh_toc':
                _refreshToc();
                break;
              case 'refresh_all':
                _refreshAll();
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'refresh_info',
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('刷新书籍信息'),
                dense: true,
              ),
            ),
            const PopupMenuItem(
              value: 'refresh_toc',
              child: ListTile(
                leading: Icon(Icons.list),
                title: Text('刷新章节目录'),
                dense: true,
              ),
            ),
            const PopupMenuItem(
              value: 'refresh_all',
              child: ListTile(
                leading: Icon(Icons.refresh),
                title: Text('全部刷新'),
                dense: true,
              ),
            ),
          ],
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (book.coverUrl != null && book.coverUrl!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: book.coverUrl!,
                fit: BoxFit.cover,
                errorWidget: (context, url, error) => _buildPlaceholderCover(),
              )
            else
              _buildPlaceholderCover(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withOpacity(0.7)],
                ),
              ),
            ),
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TextSanitizer.displayText(book.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    TextSanitizer.displayText(book.author),
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderCover() {
    return Container(
      color: Colors.grey[300],
      child: const Icon(Icons.book, size: 80, color: Colors.grey),
    );
  }

  Widget _buildBookDetails(Book book) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (TextSanitizer.hasDisplayText(book.kind))
                _buildChip(
                  TextSanitizer.displayText(book.kind),
                  Icons.category,
                ),
              if (TextSanitizer.hasDisplayText(book.wordCount))
                _buildChip(
                  TextSanitizer.displayText(book.wordCount),
                  Icons.text_fields,
                ),
              _buildChip(
                TextSanitizer.displayText(book.originName),
                Icons.source,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (book.latestChapterTitle != null &&
              book.latestChapterTitle!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.new_releases),
              title: const Text('最新章节'),
              subtitle: Text(
                TextSanitizer.displayText(book.latestChapterTitle),
              ),
              dense: true,
            ),
          if (book.durChapterTitle != null && book.durChapterTitle!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.bookmark),
              title: const Text('阅读进度'),
              subtitle: Text(TextSanitizer.displayText(book.durChapterTitle)),
              dense: true,
            ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, IconData icon) {
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      backgroundColor: Colors.grey[100],
    );
  }

  Widget _buildActionButtons(Book book, BookDetailProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _startReading(provider),
              icon: const Icon(Icons.play_arrow),
              label: const Text('开始阅读'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 目录按钮
          if (book.tocUrl.isNotEmpty)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showChapterList(book),
                icon: const Icon(Icons.list),
                label: const Text('目录'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _toggleBookshelf(provider),
              icon: Icon(
                provider.isInBookshelf ? Icons.bookmark : Icons.bookmark_border,
              ),
              label: Text(provider.isInBookshelf ? '已在书架' : '加入书架'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookIntro(Book book) {
    final intro = TextSanitizer.displayText(book.intro);
    if (intro.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '书籍简介',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(intro, style: const TextStyle(fontSize: 14, height: 1.5)),
        ],
      ),
    );
  }

  Widget _buildSourceInfo(Book book, BookDetailProvider provider) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '书源信息',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.source),
                title: Text(TextSanitizer.displayText(book.originName)),
                subtitle: Text(TextSanitizer.displayText(book.origin)),
                dense: true,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showChangeSourceDialog(provider),
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('换源'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startReading(BookDetailProvider provider) async {
    // 从数据库重新读取最新数据（包含最新的阅读进度）
    Book? bookToUse;

    final url = widget.bookUrl ?? widget.searchBook?.bookUrl;
    if (url != null) {
      try {
        final db = context.read<AppDatabase>();
        final bookDao = BookDao(db);
        final dbBook = await bookDao.getBookByUrl(url);
        if (dbBook != null) {
          bookToUse = _fromDbModel(dbBook);
          LogHelper.info(
            '[BookInfoPage] 从数据库读取最新数据: ${bookToUse.name}, durChapterIndex=${bookToUse.durChapterIndex}',
          );
        }
      } catch (e) {
        LogHelper.error('[BookInfoPage] 从数据库读取最新数据失败', error: e);
      }
    }

    // 如果数据库中没有，使用 provider 中的数据
    bookToUse ??= _dbBook ?? provider.book;
    if (bookToUse == null) return;

    LogHelper.info(
      '[BookInfoPage] 进入阅读器: ${bookToUse.name}, type=${bookToUse.type}, durChapterIndex=${bookToUse.durChapterIndex}, durChapterPos=${bookToUse.durChapterPos}',
    );

    if (!mounted) return;

    // 根据书籍类型选择阅读器
    final isVideo = SourceTypeUtils.isVideoBook(
      book: bookToUse,
      source: widget.source,
    );
    final isManga = SourceTypeUtils.isMangaBook(bookToUse, widget.source);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isVideo
            ? VideoPlayerPage(
                book: bookToUse!,
                source: widget.source,
                initialChapterIndex: bookToUse.durChapterIndex,
              )
            : isManga
            ? MangaReaderPage(
                book: bookToUse!,
                source: widget.source,
                initialChapterIndex: bookToUse.durChapterIndex,
                initialPageIndex: bookToUse.durChapterPos,
              )
            : ReadPage(book: bookToUse!, source: widget.source),
      ),
    ).then((_) {
      // 从正文页返回后，刷新书籍数据（阅读进度、目录等）
      if (mounted) {
        _loadBookData();
      }
    });
  }

  void _showChapterList(Book book) async {
    if (book.tocUrl.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有找到目录链接')));
      return;
    }

    // ===== 目录访问门禁 =====
    final chapterProvider = context.read<ChapterProvider>();
    final state = chapterProvider.getState(book.bookUrl);
    LogHelper.info(
      '[目录门禁] state=${state.state} ready=${state.isReady} count=${state.chapters?.length ?? 0} error=${state.error ?? "无"}',
    );

    if (state.state == ChapterLoadState.loading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('目录加载中，请稍后'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (state.state == ChapterLoadState.failed) {
      // 失败 → 提供重试选项
      if (!mounted) return;
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('目录加载失败'),
          content: Text(TextSanitizer.displayText(state.error ?? '未知错误')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('重试'),
            ),
          ],
        ),
      );
      if (retry == true && mounted) {
        await chapterProvider.retryChapters(book: book, source: widget.source);
        // 重试后重新检查门禁
        final newState = chapterProvider.getState(book.bookUrl);
        if (!newState.isReady) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('重试失败，请稍后再试'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
        // 重试成功 → 继续打开目录
      } else {
        return;
      }
    }

    if (!chapterProvider.canOpenChapterList) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('目录数据未就绪'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // 重新从数据库读取最新进度（阅读器返回后 durChapterIndex 可能已变化）
    Book bookToUse = _dbBook ?? book;
    try {
      final db = context.read<AppDatabase>();
      final bookDao = BookDao(db);
      final dbBook = await bookDao.getBookByUrl(book.bookUrl);
      if (dbBook != null && mounted) {
        bookToUse = _fromDbModel(dbBook);
        _dbBook = bookToUse;
      }
    } catch (e) {
      LogHelper.error('[BookInfoPage] 重新读取书籍进度失败', error: e);
    }

    if (!mounted) return;

    Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterListPage(
          book: bookToUse,
          source: widget.source,
          currentChapterIndex: bookToUse.durChapterIndex,
        ),
      ),
    ).then((chapterIndex) {
      // 如果用户点击了章节，跳转到阅读器
      if (chapterIndex != null && mounted) {
        // 根据书籍类型选择阅读器
        final selectedChapters = state.chapters;
        final selectedChapter =
            selectedChapters != null &&
                chapterIndex >= 0 &&
                chapterIndex < selectedChapters.length
            ? selectedChapters[chapterIndex]
            : null;
        final isVideo = SourceTypeUtils.isVideoBook(
          book: bookToUse,
          source: widget.source,
          chapter: selectedChapter,
        );
        final isManga = SourceTypeUtils.isMangaBook(bookToUse, widget.source);

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => isVideo
                ? VideoPlayerPage(
                    book: bookToUse,
                    source: widget.source,
                    initialChapterIndex: chapterIndex,
                  )
                : isManga
                ? MangaReaderPage(
                    book: bookToUse,
                    source: widget.source,
                    initialChapterIndex: chapterIndex,
                  )
                : ReadPage(
                    book: bookToUse,
                    source: widget.source,
                    initialChapterIndex: chapterIndex,
                  ),
          ),
        ).then((_) {
          // 从正文页返回后，刷新书籍数据
          if (mounted) {
            _loadBookData();
          }
        });
      }
    });
  }

  Future<void> _toggleBookshelf(BookDetailProvider provider) async {
    if (provider.isInBookshelf) {
      final removed = await provider.removeFromBookshelf();
      if (removed && mounted) {
        // 同步刷新书架
        await context.read<BookshelfProvider>().refreshBooks();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('已从书架移除')));
        }
      }
    } else {
      final added = await provider.addToBookshelf();
      if (added && mounted) {
        // 迁移临时进度到数据库
        final bookUrl = provider.book?.bookUrl ?? '';
        final tempProgress = TempProgressManager().getProgress(bookUrl);
        if (tempProgress != null) {
          final db = context.read<AppDatabase>();
          final bookDao = BookDao(db);
          await bookDao.updateBookProgress(
            bookUrl,
            tempProgress['chapterIndex'] as int? ?? 0,
            tempProgress['chapterPos'] as int? ?? 0,
            tempProgress['chapterTitle'] as String?,
          );
          TempProgressManager().clear(bookUrl);
          LogHelper.info('[BookInfoPage] 临时进度已迁移到数据库: $bookUrl');
        }

        // 同步添加到书架内存列表并刷新 UI
        if (provider.book != null) {
          context.read<BookshelfProvider>().addBookToList(provider.book!);
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已加入书架')));
      }
    }
  }

  Future<void> _showChangeSourceDialog(BookDetailProvider provider) async {
    final sources = await provider.findAlternativeSources();

    if (!mounted) return;

    // 获取当前书籍信息（优先使用数据库中的数据）
    final currentBook = _dbBook ?? provider.book;
    if (currentBook == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('换源'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: sources.isEmpty
              ? const Center(child: Text('没有找到其他书源'))
              : ListView.builder(
                  itemCount: sources.length,
                  itemBuilder: (context, index) {
                    final source = sources[index];
                    return ListTile(
                      title: Text(
                        TextSanitizer.displayText(source.bookSourceName),
                      ),
                      subtitle: Text(
                        TextSanitizer.displayText(source.bookSourceUrl),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        // 创建新的 SearchBook 用于新书源
                        final newSearchBook = SearchBook(
                          bookUrl: currentBook.bookUrl,
                          origin: source.bookSourceUrl,
                          originName: source.bookSourceName,
                          name: currentBook.name,
                          author: currentBook.author,
                          coverUrl: currentBook.coverUrl,
                          intro: currentBook.intro,
                          kind: currentBook.kind,
                        );
                        // 替换当前页面为新书源的详情页
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookInfoPage(
                              searchBook: newSearchBook,
                              source: source,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }
}
