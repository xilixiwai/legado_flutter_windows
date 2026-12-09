import 'dart:io';
import '../theme/business_visual.dart';

import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/book_detail_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/chapter_provider.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/dao/book_dao.dart';
import '../../data/dao/book_chapter_dao.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/replace_rule_dao.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../data/entities/replace_rule.dart' as entity;
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import '../../utils/source_type_utils.dart';
import '../../utils/text_sanitizer.dart';
import '../../model/local_book/txt_parser.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../model/temp_progress_manager.dart';
import '../../model/web_file_download_service.dart';
import '../../model/web_service_book_binding.dart';
import '../../model/web_service_reader_service.dart';
import '../reader/read_page.dart';
import '../reader/chapter_word_count_controller.dart';
import '../reader/manga_reader_page.dart';
import '../reader/video_player_page.dart';
import '../search/search_page.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/source_decoded_image.dart';
import 'chapter_list_page.dart';

class BookInfoPage extends StatelessWidget {
  final SearchBook? searchBook;
  final BookSource? source;
  final String? bookUrl;

  const BookInfoPage({super.key, this.searchBook, this.source, this.bookUrl});

  @override
  Widget build(BuildContext context) => BusinessVisual.page(
    backdrop: true,
    child: _BookInfoBody(
      searchBook: searchBook,
      source: source,
      bookUrl: bookUrl,
    ),
  );
}

class _BookInfoBody extends StatefulWidget {
  const _BookInfoBody({this.searchBook, this.source, this.bookUrl});
  final SearchBook? searchBook;
  final BookSource? source;
  final String? bookUrl;
  @override
  State<_BookInfoBody> createState() => _BookInfoPageState();
}

class _BookInfoPageState extends State<_BookInfoBody> {
  late final TempProgressManager _tempProgress;
  Book? _dbBook; // 从数据库读取的书籍（包含阅读进度）
  _LocalBookStats? _localBookStats;
  String? _loadingLocalStatsBookUrl;
  bool _isDownloadingWebFile = false;
  CancelToken? _downloadCancelToken;
  String? _serviceBoundBookUrl;

  @override
  void dispose() {
    _downloadCancelToken?.cancel('已离开书籍详情');
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _tempProgress = context.read<BookshelfProvider>().tempProgress;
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

    // 2. 读取本机已保存的阅读进度
    await _applyProgressFromStores(url);

    // 3. 继续加载详情页规则（获取最新简介、最新章节等信息）
    // 必须等待完成，避免 loadBookInfo 的网络请求覆盖阅读进度
    await _loadBookInfo();

    // 4. 预加载章节列表（门禁：确保进入目录页时数据已 ready）
    _preloadChapters();
    if (!mounted) return;
    _ensureLocalBookStats(context.read<BookDetailProvider>().book ?? _dbBook);
  }

  /// 从阅读器返回后只刷新阅读进度。
  /// 详情页字段（简介、最新章节等）刚进页面时已经抓过，重复请求既慢又白费流量，
  /// 因此这里不再调用 _loadBookInfo()。
  Future<void> _refreshAfterReader() async {
    final url = widget.bookUrl ?? widget.searchBook?.bookUrl;
    if (url == null) return;
    await _applyProgressFromStores(url);
    if (!mounted) return;
    _ensureLocalBookStats(context.read<BookDetailProvider>().book ?? _dbBook);
  }

  /// 读取阅读进度：书架书籍取数据库，非书架书籍取内存临时进度。
  Future<void> _applyProgressFromStores(String url) async {
    try {
      final db = context.read<AppDatabase>();
      final bookDao = BookDao(db);
      final dbBook = await bookDao.getBookByUrl(url);
      if (!mounted) return;

      if (dbBook != null) {
        // 数据库中有 → 使用数据库数据（包含阅读进度）
        // 将数据库 Book 转换为实体 Book
        final book = _fromDbModel(dbBook);
        LogHelper.info(
          '[BookInfoPage] 从数据库读取书籍: ${book.name}, durChapterIndex=${book.durChapterIndex}',
        );
        setState(() => _dbBook = book);

        // 同时更新 BookDetailProvider 的数据
        context.read<BookDetailProvider>().setBook(book);
        return;
      }

      LogHelper.info('[BookInfoPage] 数据库中无此书，检查临时进度');

      // 数据库中没有，检查是否有临时进度
      final tempProgress = _tempProgress.getProgress(url);
      if (tempProgress == null) return;
      final tempIndex = tempProgress['chapterIndex'] as int? ?? 0;
      final tempPos = tempProgress['chapterPos'] as int? ?? 0;
      final tempTitle = tempProgress['chapterTitle'] as String?;
      LogHelper.info('[BookInfoPage] 使用临时进度: 章节=$tempIndex, 页=$tempPos');

      // 创建带临时进度的 Book 对象
      final provider = context.read<BookDetailProvider>();
      final current = provider.book;
      if (current == null) return;
      final bookWithProgress = current.copyWith(
        durChapterIndex: tempIndex,
        durChapterPos: tempPos,
        durChapterTitle: tempTitle,
      );
      setState(() => _dbBook = bookWithProgress);
      provider.setBook(bookWithProgress);
    } catch (e) {
      LogHelper.error('[BookInfoPage] 从数据库读取书籍失败', error: e);
    }
  }

  /// 预加载章节列表（不阻塞 UI，确保目录页数据 ready）
  Future<void> _preloadChapters() async {
    // 必须先判断 mounted：调用方在 await 网络请求之后才触发本方法，
    // 若用户此时已退出详情页，读取 context 会直接抛异常。
    if (!mounted) {
      LogHelper.warning('[目录预加载] !mounted, 跳过');
      return;
    }
    final book = context.read<BookDetailProvider>().book ?? _dbBook;
    if (book == null) {
      LogHelper.warning('[目录预加载] book==null, 跳过');
      return;
    }
    if (SourceTypeUtils.isWebFileBook(book)) return;

    final binding = await WebServiceReaderService.getBinding(
      CacheDao(context.read<AppDatabase>()),
      book.bookUrl,
    );
    if (!mounted) return;
    if (binding != null && _serviceBoundBookUrl != book.bookUrl) {
      setState(() => _serviceBoundBookUrl = book.bookUrl);
    }

    final chapterProvider = context.read<ChapterProvider>();
    final state = chapterProvider.getState(book.bookUrl);
    final chapterCount = state.chapters?.length ?? 0;
    LogHelper.info(
      '[目录预加载] bookUrl=${book.bookUrl}, origin=${book.origin}, source=${widget.source?.bookSourceUrl ?? "null"}, state=${state.state}, count=$chapterCount, error=${state.error ?? "无"}',
    );
    if (SourceTypeUtils.isVideoBook(book: book, source: widget.source)) {
      LogHelper.info('[目录预加载] 视频源仅加载目录，不预加载视频正文');
    }

    if (state.state == ChapterLoadState.loading) {
      LogHelper.info('[目录预加载] 目录正在加载中，跳过重复请求');
      return;
    }
    if (state.isReady && binding == null) {
      LogHelper.info('[目录预加载] 目录已可用，跳过: count=$chapterCount');
      return;
    }
    if (state.state == ChapterLoadState.failed) {
      LogHelper.info('[目录预加载] 目录上次加载失败，等待用户手动重试: error=${state.error ?? "无"}');
      return;
    }

    final forceRefresh =
        state.state == ChapterLoadState.success && chapterCount == 0;

    LogHelper.info('[目录预加载] 开始加载章节: forceRefresh=$forceRefresh');
    await chapterProvider.loadChapters(
      book: book,
      source: widget.source,
      forceRefresh: forceRefresh,
    );
    final newState = chapterProvider.getState(book.bookUrl);
    LogHelper.info(
      '[目录预加载] 完成: state=${newState.state}, count=${newState.chapters?.length ?? 0}, error=${newState.error ?? "无"}',
    );
  }

  bool _isLocalBook(Book book) {
    return book.bookUrl.startsWith(AppConstants.localScheme) ||
        book.origin == AppConstants.localOrigin ||
        book.origin == AppConstants.localBookOrigin;
  }

  bool _hasWebServiceBinding(Book book) =>
      book.origin == WebServiceBookBinding.localOrigin ||
      _serviceBoundBookUrl == book.bookUrl;

  void _ensureLocalBookStats(Book? book) {
    if (book == null || !_isLocalBook(book)) {
      if (_localBookStats != null && mounted) {
        setState(() {
          _localBookStats = null;
          _loadingLocalStatsBookUrl = null;
        });
      }
      return;
    }

    if (_localBookStats?.bookUrl == book.bookUrl ||
        _loadingLocalStatsBookUrl == book.bookUrl) {
      return;
    }

    setState(() {
      _localBookStats = null;
      _loadingLocalStatsBookUrl = book.bookUrl;
    });

    _loadLocalBookStats(book).then((stats) {
      if (!mounted || _loadingLocalStatsBookUrl != book.bookUrl) return;
      setState(() {
        _localBookStats = stats;
        _loadingLocalStatsBookUrl = null;
      });
    });
  }

  Future<_LocalBookStats> _loadLocalBookStats(Book book) async {
    final filePath = book.bookUrl.replaceFirst(AppConstants.localScheme, '');
    final file = File(filePath);
    if (!await file.exists()) {
      return _LocalBookStats(
        bookUrl: book.bookUrl,
        filePath: filePath,
        exists: false,
      );
    }

    final fileSize = await file.length();
    final cachedWordStats = await _loadCachedLocalWordStats(book);
    final estimatedWordCount = cachedWordStats?.isComplete == true
        ? cachedWordStats!.totalWordCount
        : await _estimateLocalWordCount(book, file, fileSize);
    return _LocalBookStats(
      bookUrl: book.bookUrl,
      filePath: filePath,
      exists: true,
      fileSizeBytes: fileSize,
      estimatedWordCount: estimatedWordCount,
      wordCountIsAccurate: cachedWordStats?.isComplete == true,
      countedChapters: cachedWordStats?.countedChapters,
      totalChapters: cachedWordStats?.totalChapters,
    );
  }

  Future<_CachedWordStats?> _loadCachedLocalWordStats(Book book) async {
    try {
      final bookUrl = book.bookUrl;
      final db = context.read<AppDatabase>();
      final chapterDao = BookChapterDao(db);
      final cacheDao = CacheDao(db);
      final chapters = await chapterDao.getChaptersByBookUrl(bookUrl);
      final effectiveChapters = chapters
          .where((chapter) => chapter.isVolume != true)
          .toList();
      if (effectiveChapters.isEmpty) return null;
      final rules = await ReplaceRuleDao(db).getAllReplaceRules();
      final identity = await ChapterWordCountController.localCacheIdentity(
        book,
        [
          for (final rule in rules)
            if (rule.isEnabled) entity.ReplaceRule.fromJson(rule.toJson()),
        ],
        [
          for (final chapter in chapters)
            ChapterInfo(
              title: chapter.title,
              startByte: chapter.start ?? 0,
              endByte: chapter.end ?? 0,
              isVolume: chapter.isVolume,
            ),
        ],
        charset: book.charset,
      );
      if (identity == null || identity.scope == null) return null;

      var total = 0;
      var counted = 0;
      for (final chapter in effectiveChapters) {
        final value = await cacheDao.getCacheValue(
          'wordcount_${bookUrl}_${chapter.index}',
        );
        final wordCount = ChapterWordCountController.decodeCachedCount(
          value,
          scope: identity.scope!,
        );
        if (wordCount == null || wordCount <= 0) continue;
        total += wordCount;
        counted++;
      }

      if (!await identity.isCurrent()) return null;
      return _CachedWordStats(
        totalWordCount: total,
        countedChapters: counted,
        totalChapters: effectiveChapters.length,
      );
    } catch (e) {
      LogHelper.warning('[BookInfoPage] 读取本地章节字数缓存失败', error: e);
      return null;
    }
  }

  Future<int?> _estimateLocalWordCount(
    Book book,
    File file,
    int fileSize,
  ) async {
    if (fileSize <= 0) return 0;

    final lowerPath = file.path.toLowerCase();
    if (lowerPath.endsWith('.epub')) {
      final cacheFile = File(PathUtils.getEpubCachePath(book.bookUrl));
      if (await cacheFile.exists()) {
        final text = await cacheFile.readAsString();
        return _countReadableChars(text);
      }
      return (fileSize / 2.8).round();
    }

    const sampleLimit = 2 * 1024 * 1024;
    final sampleSize = fileSize < sampleLimit ? fileSize : sampleLimit;
    if (sampleSize <= 0) return 0;

    final raf = await file.open(mode: FileMode.read);
    List<int> bytes;
    try {
      bytes = await raf.read(sampleSize);
    } finally {
      await raf.close();
    }
    if (bytes.isEmpty) return 0;

    final encoding = TxtParser.detectEncoding(bytes);
    final text = encoding.decode(bytes);
    final count = _countReadableChars(text);
    if (bytes.length >= fileSize) return count;
    return (count * fileSize / bytes.length).round();
  }

  int _countReadableChars(String text) {
    if (text.isEmpty) return 0;
    var count = 0;
    final plainText = text.replaceAll(RegExp(r'<[^>]*>'), '');
    for (final rune in plainText.runes) {
      if ((rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x3400 && rune <= 0x4DBF) ||
          (rune >= 0xF900 && rune <= 0xFAFF) ||
          (rune >= 0x3040 && rune <= 0x30FF) ||
          (rune >= 0xAC00 && rune <= 0xD7AF) ||
          (rune >= 0x30 && rune <= 0x39) ||
          (rune >= 0x41 && rune <= 0x5A) ||
          (rune >= 0x61 && rune <= 0x7A)) {
        count++;
      }
    }
    return count;
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    const units = ['KB', 'MB', 'GB', 'TB'];
    var value = bytes / 1024.0;
    var unitIndex = 0;
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex++;
    }
    final digits = value >= 100
        ? 0
        : value >= 10
        ? 1
        : 2;
    return '${value.toStringAsFixed(digits)} ${units[unitIndex]}';
  }

  String _formatWordCount(int count) {
    if (count >= 10000) {
      final value = count / 10000.0;
      final digits = value >= 100
          ? 0
          : value >= 10
          ? 1
          : 2;
      return '${value.toStringAsFixed(digits)}万字';
    }
    return '$count字';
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
    if (SourceTypeUtils.isWebFileBook(book) ||
        source?.bookSourceType == SourceTypeUtils.bookSourceTypeFile) {
      return;
    }
    if (source == null && !_hasWebServiceBinding(book)) {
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
    } else if (widget.bookUrl != null &&
        widget.source?.bookSourceType == SourceTypeUtils.bookSourceTypeFile) {
      await context.read<BookDetailProvider>().loadBookInfoFromUrl(
        bookUrl: widget.bookUrl!,
        source: widget.source!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<BookDetailProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.book == null) {
            return Center(
              child: BusinessVisual.panel(
                child: const CircularProgressIndicator(),
              ),
            );
          }

          if (provider.errorMessage != null && provider.book == null) {
            return Center(
              child: BusinessVisual.panel(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      AppIcons.warning,
                      size: 64,
                      color: BusinessVisual.danger(context, Colors.red),
                    ),
                    const SizedBox(height: 16),
                    Text(TextSanitizer.displayText(provider.errorMessage)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadBookInfo,
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            );
          }

          final book = provider.book;
          if (book == null) {
            return Center(
              child: BusinessVisual.panel(child: const Text('无法加载书籍信息')),
            );
          }

          return _buildBookInfo(book, provider);
        },
      ),
    );
  }

  Widget _buildBookInfo(Book book, BookDetailProvider provider) {
    final layout = AppTheme.layoutOf(context);
    if (_isLocalBook(book) &&
        _localBookStats?.bookUrl != book.bookUrl &&
        _loadingLocalStatsBookUrl != book.bookUrl) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureLocalBookStats(book);
      });
    }

    return CustomScrollView(
      slivers: [
        _buildAppBar(book, provider, layout),
        SliverToBoxAdapter(child: _buildBookDetails(book, layout)),
        SliverToBoxAdapter(child: _buildActionButtons(book, provider, layout)),
        SliverToBoxAdapter(child: _buildBookIntro(book, layout)),
        SliverToBoxAdapter(child: _buildSourceInfo(book, provider, layout)),
      ],
    );
  }

  Widget _buildAppBar(
    Book book,
    BookDetailProvider provider,
    AppLayoutTokens layout,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final expandedHeight = layout.dense ? 252.0 : 300.0;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const foreground = Colors.white;
        return SliverAppBar(
          expandedHeight: expandedHeight,
          pinned: true,
          leading: IconButton(
            icon: Icon(AppIcons.back, color: foreground),
            tooltip: '返回',
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            PopupMenuButton<String>(
              icon: Icon(AppIcons.more, color: foreground),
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
              itemBuilder: (context) => appPopupMenuEntries([
                const PopupMenuItem(
                  value: 'refresh_info',
                  child: ListTile(
                    leading: Icon(AppIcons.info),
                    title: Text('刷新书籍信息'),
                    dense: true,
                  ),
                ),
                if (!SourceTypeUtils.isWebFileBook(book))
                  const PopupMenuItem(
                    value: 'refresh_toc',
                    child: ListTile(
                      leading: Icon(AppIcons.chapters),
                      title: Text('刷新章节目录'),
                      dense: true,
                    ),
                  ),
                if (!SourceTypeUtils.isWebFileBook(book))
                  const PopupMenuItem(
                    value: 'refresh_all',
                    child: ListTile(
                      leading: Icon(AppIcons.refresh),
                      title: Text('全部刷新'),
                      dense: true,
                    ),
                  ),
              ]),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                if (book.coverUrl != null && book.coverUrl!.isNotEmpty)
                  SourceDecodedImage(
                    imageUrl: book.coverUrl!,
                    book: book,
                    source: widget.source ?? provider.source,
                    fit: BoxFit.cover,
                    placeholder: (_) => _buildPlaceholderCover(context),
                    errorWidget: (_, _) => _buildPlaceholderCover(context),
                  )
                else
                  _buildPlaceholderCover(context),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        colorScheme.scrim.withValues(alpha: 0.7),
                      ],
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
                      _buildOnlineSearchLink(
                        keyword: book.name,
                        tooltip: '点击按书名在线搜索',
                        style: TextStyle(
                          color: foreground,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildOnlineSearchLink(
                        keyword: book.author,
                        tooltip: '点击按作者在线搜索',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOnlineSearchLink({
    required String keyword,
    required String tooltip,
    required TextStyle style,
  }) {
    final displayKeyword = TextSanitizer.displayText(keyword).trim();
    if (displayKeyword.isEmpty) return const SizedBox.shrink();

    return Material(
      type: MaterialType.transparency,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => _openOnlineSearch(displayKeyword),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            child: Text(displayKeyword, style: style),
          ),
        ),
      ),
    );
  }

  void _openOnlineSearch(String keyword) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OnlineBookSearchPage(initialKeyword: keyword),
      ),
    );
  }

  Widget _buildPlaceholderCover(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      color:
          BusinessVisual.moon(context)?.fallback ??
          colorScheme.surfaceContainerHighest,
      child: Icon(
        AppIcons.book,
        size: 80,
        color: BusinessVisual.muted(context, colorScheme.onSurfaceVariant),
      ),
    );
  }

  Widget _buildBookDetails(Book book, AppLayoutTokens layout) {
    return Padding(
      padding: EdgeInsets.all(layout.pagePadding),
      child: BusinessVisual.panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: layout.bookGridGap,
              runSpacing: layout.bookGridGap,
              children: [
                if (TextSanitizer.hasDisplayText(book.kind))
                  _buildChip(
                    TextSanitizer.displayText(book.kind),
                    AppIcons.category,
                  ),
                if (!(_isLocalBook(book) &&
                        _localBookStats?.bookUrl == book.bookUrl &&
                        _localBookStats!.exists &&
                        _localBookStats!.estimatedWordCount != null) &&
                    TextSanitizer.hasDisplayText(book.wordCount))
                  _buildChip(
                    TextSanitizer.displayText(book.wordCount),
                    AppIcons.wordCount,
                  ),
                if (_isLocalBook(book) &&
                    _localBookStats?.bookUrl == book.bookUrl &&
                    _localBookStats!.exists &&
                    _localBookStats!.fileSizeBytes != null)
                  _buildChip(
                    _formatFileSize(_localBookStats!.fileSizeBytes!),
                    AppIcons.storage,
                  ),
                if (_isLocalBook(book) &&
                    _localBookStats?.bookUrl == book.bookUrl &&
                    _localBookStats!.exists &&
                    _localBookStats!.estimatedWordCount != null)
                  _buildChip(
                    '${_localBookStats!.wordCountIsAccurate ? '' : '约'}${_formatWordCount(_localBookStats!.estimatedWordCount!)}',
                    AppIcons.calculation,
                  ),
                _buildChip(
                  TextSanitizer.displayText(book.originName),
                  AppIcons.sources,
                ),
              ],
            ),
            SizedBox(height: layout.dense ? 12 : 16),
            _buildLocalBookStatsSection(book),
            if (book.latestChapterTitle != null &&
                book.latestChapterTitle!.isNotEmpty)
              ListTile(
                leading: const Icon(AppIcons.latest),
                title: const Text('最新章节'),
                subtitle: Text(
                  TextSanitizer.displayText(book.latestChapterTitle),
                ),
                dense: true,
              ),
            if (book.durChapterTitle != null &&
                book.durChapterTitle!.isNotEmpty)
              ListTile(
                leading: const Icon(AppIcons.bookmark),
                title: const Text('阅读进度'),
                subtitle: Text(TextSanitizer.displayText(book.durChapterTitle)),
                dense: true,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalBookStatsSection(Book book) {
    if (!_isLocalBook(book)) return const SizedBox.shrink();

    final isLoading = _loadingLocalStatsBookUrl == book.bookUrl;
    final stats = _localBookStats?.bookUrl == book.bookUrl
        ? _localBookStats
        : null;

    if (isLoading && stats == null) {
      return const ListTile(
        leading: Icon(AppIcons.waiting),
        title: Text('本地文件'),
        subtitle: Text('正在统计文件大小和预计字数...'),
        dense: true,
      );
    }

    if (stats == null) return const SizedBox.shrink();

    if (!stats.exists) {
      return ListTile(
        leading: const Icon(AppIcons.warning),
        title: const Text('本地文件'),
        subtitle: Text('文件不存在：${stats.filePath}'),
        dense: true,
      );
    }

    return Column(
      children: [
        if (stats.fileSizeBytes != null)
          ListTile(
            leading: const Icon(AppIcons.storage),
            title: const Text('文件大小'),
            subtitle: Text(_formatFileSize(stats.fileSizeBytes!)),
            dense: true,
          ),
        ListTile(
          leading: const Icon(AppIcons.file),
          title: const Text('文件路径'),
          subtitle: Text(
            stats.filePath,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          dense: true,
        ),
      ],
    );
  }

  Widget _buildChip(String label, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      backgroundColor: BusinessVisual.wash(
        context,
        colorScheme.secondaryContainer,
      ),
      side: BorderSide(
        color: BusinessVisual.edge(context, colorScheme.outlineVariant),
      ),
    );
  }

  Widget _buildActionButtons(
    Book book,
    BookDetailProvider provider,
    AppLayoutTokens layout,
  ) {
    final source = widget.source ?? provider.source;
    if (SourceTypeUtils.isWebFileBook(book)) {
      final count = book.downloadUrls?.length ?? 0;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: layout.pagePadding),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isDownloadingWebFile
                ? null
                : () => _showWebFileDownloadOptions(
                    book,
                    provider.source ?? source,
                  ),
            icon: _isDownloadingWebFile
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(AppIcons.download),
            label: Text(
              _isDownloadingWebFile
                  ? '正在下载'
                  : count == 0
                  ? '没有可用下载链接'
                  : '选择文件下载（$count）',
              overflow: TextOverflow.ellipsis,
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      );
    }
    final canLoadToc =
        _hasWebServiceBinding(book) ||
        book.tocUrl.isNotEmpty ||
        (source != null && !_isLocalBook(book));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: layout.pagePadding),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _startReading(provider),
              icon: const Icon(AppIcons.play),
              label: const Text('开始阅读', overflow: TextOverflow.ellipsis),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 目录按钮
          if (canLoadToc)
            Expanded(
              child: Consumer<ChapterProvider>(
                builder: (context, chapterProvider, child) {
                  final state = chapterProvider.getState(book.bookUrl);
                  final count = state.chapters?.length ?? 0;
                  final (icon, label) = switch (state.state) {
                    ChapterLoadState.loading => (AppIcons.waiting, '目录加载中'),
                    ChapterLoadState.success when count > 0 => (
                      AppIcons.chapters,
                      '目录 $count章',
                    ),
                    ChapterLoadState.success => (AppIcons.warning, '目录 0章'),
                    ChapterLoadState.failed => (AppIcons.warning, '目录失败'),
                    ChapterLoadState.idle => (AppIcons.chapters, '目录'),
                  };
                  return OutlinedButton.icon(
                    onPressed: () => _showChapterList(book),
                    icon: Icon(icon),
                    label: Text(label, overflow: TextOverflow.ellipsis),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _toggleBookshelf(provider),
              icon: Icon(
                provider.isInBookshelf
                    ? AppIcons.bookmarked
                    : AppIcons.bookmark,
              ),
              label: Text(
                provider.isInBookshelf ? '已在书架' : '加入书架',
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showWebFileDownloadOptions(
    Book book,
    BookSource? source,
  ) async {
    final urls = book.downloadUrls ?? const <String>[];
    if (source == null) {
      _showWebFileMessage('找不到书源，无法下载');
      return;
    }
    if (urls.isEmpty) {
      _showWebFileMessage('书源没有返回可用的文件下载链接');
      return;
    }

    final selectedUrl = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('选择下载文件'),
        content: SizedBox(
          width: 440,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: urls.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final url = urls[index];
              return ListTile(
                leading: const Icon(AppIcons.file),
                title: Text(
                  WebFileDownloadService.candidateLabel(url, book),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(dialogContext, url),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (selectedUrl == null || !mounted) return;
    await _downloadWebFile(book: book, source: source, url: selectedUrl);
  }

  Future<void> _downloadWebFile({
    required Book book,
    required BookSource source,
    required String url,
  }) async {
    setState(() => _isDownloadingWebFile = true);
    final token = CancelToken();
    _downloadCancelToken = token;
    try {
      final downloaded = await const WebFileDownloadService().download(
        url: url,
        book: book,
        source: source,
        cancelToken: token,
      );
      if (!mounted || token.isCancelled) return;
      final savedUri = await FilePicker.saveFile(
        dialogTitle: '保存书源文件',
        fileName: downloaded.fileName,
        bytes: downloaded.bytes,
        mimeType: downloaded.contentType ?? 'application/octet-stream',
        type: FileType.any,
      );
      if (savedUri == null || !mounted) return;

      if (WebFileDownloadService.isImportableBookFile(downloaded.fileName)) {
        if (!WebFileDownloadService.isImportableBookFile(
          savedUri.toFilePath(),
        )) {
          _showWebFileMessage('文件已保存；文件名需使用 .txt 或 .epub 后缀才能导入书架');
          return;
        }
        final imported = await context.read<BookshelfProvider>().importFromFile(
          File(savedUri.toFilePath()),
        );
        if (imported == null) {
          _showWebFileMessage('文件已保存，但未能导入本地书架');
        } else {
          _showWebFileMessage('下载完成，已加入本地书架');
        }
      } else {
        _showWebFileMessage('文件已保存：${downloaded.fileName}');
      }
    } catch (error) {
      if (mounted) _showWebFileMessage('下载失败：$error');
    } finally {
      if (identical(_downloadCancelToken, token)) _downloadCancelToken = null;
      if (mounted) setState(() => _isDownloadingWebFile = false);
    }
  }

  void _showWebFileMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildBookIntro(Book book, AppLayoutTokens layout) {
    final intro = TextSanitizer.displayText(book.intro);
    if (intro.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.all(layout.pagePadding),
      child: BusinessVisual.panel(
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
      ),
    );
  }

  Widget _buildSourceInfo(
    Book book,
    BookDetailProvider provider,
    AppLayoutTokens layout,
  ) {
    return Padding(
      padding: EdgeInsets.all(layout.pagePadding),
      child: BusinessVisual.card(
        child: Padding(
          padding: EdgeInsets.all(layout.dense ? 12 : AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '书源信息',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(AppIcons.sources),
                title: Text(TextSanitizer.displayText(book.originName)),
                subtitle: Text(TextSanitizer.displayText(book.origin)),
                dense: true,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showChangeSourceDialog(provider),
                  icon: const Icon(AppIcons.changeSource),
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

    final source = provider.source ?? widget.source;

    // 根据书籍类型选择阅读器
    final isVideo = SourceTypeUtils.isVideoBook(
      book: bookToUse,
      source: source,
    );
    final isManga = SourceTypeUtils.isMangaBook(bookToUse, source);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isVideo
            ? VideoPlayerPage(
                book: bookToUse!,
                source: source,
                initialChapterIndex: bookToUse.durChapterIndex,
              )
            : isManga
            ? MangaReaderPage(
                book: bookToUse!,
                source: source,
                initialChapterIndex: bookToUse.durChapterIndex,
                initialPageIndex: bookToUse.durChapterPos,
              )
            : ReadPage(book: bookToUse!, source: source),
      ),
    ).then((_) {
      // 从正文页返回后，只刷新阅读进度，不重复请求详情页
      if (mounted) {
        _refreshAfterReader();
      }
    });
  }

  void _showChapterList(Book book) async {
    final source = widget.source ?? context.read<BookDetailProvider>().source;
    final canLoadToc =
        _hasWebServiceBinding(book) ||
        book.tocUrl.isNotEmpty ||
        (source != null && !_isLocalBook(book));
    if (!canLoadToc) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有找到目录链接')));
      return;
    }

    // ===== 目录访问门禁 =====
    final chapterProvider = context.read<ChapterProvider>();
    var state = chapterProvider.getState(book.bookUrl);
    LogHelper.info(
      '[目录门禁] state=${state.state} ready=${state.isReady} count=${state.chapters?.length ?? 0} error=${state.error ?? "无"}',
    );

    if (state.state == ChapterLoadState.idle) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在获取目录...')));
      await chapterProvider.loadChapters(book: book, source: source);
      if (!mounted) return;
      state = chapterProvider.getState(book.bookUrl);
    }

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
        await chapterProvider.retryChapters(book: book, source: source);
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
        state = newState;
        // 重试成功 → 继续打开目录
      } else {
        return;
      }
    }

    if (!mounted) return;

    if (state.state == ChapterLoadState.success &&
        (state.chapters == null || state.chapters!.isEmpty)) {
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('目录为空'),
          content: const Text('目录页面已获取成功，但没有解析到章节。可能是目录规则不兼容，是否重新获取一次？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('重新获取'),
            ),
          ],
        ),
      );
      if (retry == true && mounted) {
        await chapterProvider.refreshChapters(book: book, source: source);
        if (!mounted) return;
        state = chapterProvider.getState(book.bookUrl);
      } else {
        return;
      }
    }

    if (!state.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('目录还没有可用章节'),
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
          source: source,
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
          source: source,
          chapter: selectedChapter,
        );
        final isManga = SourceTypeUtils.isMangaBook(bookToUse, source);

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => isVideo
                ? VideoPlayerPage(
                    book: bookToUse,
                    source: source,
                    initialChapterIndex: chapterIndex,
                  )
                : isManga
                ? MangaReaderPage(
                    book: bookToUse,
                    source: source,
                    initialChapterIndex: chapterIndex,
                    initialPageIndex: chapterIndex == bookToUse.durChapterIndex
                        ? bookToUse.durChapterPos
                        : 0,
                  )
                : ReadPage(
                    book: bookToUse,
                    source: source,
                    initialChapterIndex: chapterIndex,
                  ),
          ),
        ).then((_) {
          // 从正文页返回后，只刷新阅读进度，不重复请求详情页
          if (mounted) {
            _refreshAfterReader();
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
        final tempProgress = _tempProgress.getProgress(bookUrl);
        if (tempProgress != null) {
          final db = context.read<AppDatabase>();
          final bookDao = BookDao(db);
          await bookDao.updateBookProgress(
            bookUrl,
            tempProgress['chapterIndex'] as int? ?? 0,
            tempProgress['chapterPos'] as int? ?? 0,
            tempProgress['chapterTitle'] as String?,
          );
          if (!mounted) return;
          await _tempProgress.clear(bookUrl);
          if (!mounted) return;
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

class _LocalBookStats {
  final String bookUrl;
  final String filePath;
  final bool exists;
  final int? fileSizeBytes;
  final int? estimatedWordCount;
  final bool wordCountIsAccurate;
  final int? countedChapters;
  final int? totalChapters;

  const _LocalBookStats({
    required this.bookUrl,
    required this.filePath,
    required this.exists,
    this.fileSizeBytes,
    this.estimatedWordCount,
    this.wordCountIsAccurate = false,
    this.countedChapters,
    this.totalChapters,
  });
}

class _CachedWordStats {
  final int totalWordCount;
  final int countedChapters;
  final int totalChapters;

  const _CachedWordStats({
    required this.totalWordCount,
    required this.countedChapters,
    required this.totalChapters,
  });

  bool get isComplete => totalChapters > 0 && countedChapters >= totalChapters;
}
