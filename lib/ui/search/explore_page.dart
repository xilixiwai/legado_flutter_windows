import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/dao/book_source_dao.dart';
import '../../data/database/app_database.dart' hide BookSource;
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../model/explore_result_paginator.dart';
import '../../model/web_book.dart';
import '../../utils/logger.dart';
import '../../utils/source_variable_utils.dart';
import '../../utils/text_sanitizer.dart';
import '../book_info/book_info_page.dart';
import '../theme/moon_theme.dart';
import '../widgets/source_decoded_image.dart';

class ExplorePage extends StatefulWidget {
  final BookSource source;
  final String? title;
  final String? exploreUrl;

  const ExplorePage({
    super.key,
    required this.source,
    this.title,
    this.exploreUrl,
  });

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final List<SearchBook> _books = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMsg = '';
  final ExplorePaginationState _pagination = ExplorePaginationState();
  int _requestGeneration = 0;
  bool _hasMore = true;
  bool _isLargeCoverView = false;
  bool _isLoadMoreScheduled = false;
  BookSource? _runtimeSource;

  BookSource get _activeSource => _runtimeSource ?? widget.source;

  @override
  void initState() {
    super.initState();
    _isLargeCoverView = widget.source.bookSourceType == 2;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBooks(page: _pagination.currentPage);
    });
  }

  Future<void> _loadBooks({required int page}) async {
    final requestGeneration = ++_requestGeneration;
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMsg = '';
    });

    try {
      final source = _activeSource;
      final results = await WebBook.exploreBooks(
        source: source,
        page: page,
        exploreUrl: widget.exploreUrl,
        onSourceVariablesStored: (variables) =>
            _persistSourceVariables(source, variables),
      );

      if (!mounted || requestGeneration != _requestGeneration) return;

      final mergedPage = ExploreResultPaginator.merge(
        page == 1 ? const <SearchBook>[] : _books,
        results,
      );
      _pagination.markLoaded(page);
      setState(() {
        _books
          ..clear()
          ..addAll(mergedPage.books);
        _hasMore = mergedPage.hasNewBooks;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      _pagination.markFailed(page);
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMsg = e.toString();
      });
    }
  }

  void _refresh() {
    _pagination.reset();
    _isLoadMoreScheduled = false;
    _loadBooks(page: _pagination.currentPage);
  }

  void _retryFailedPage() {
    _isLoadMoreScheduled = false;
    _loadBooks(page: _pagination.retryPage);
  }

  void _loadMore() {
    if (_isLoading || _hasError || !_hasMore || _isLoadMoreScheduled) return;
    final page = _pagination.nextPage;
    _isLoadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isLoadMoreScheduled = false;
      if (mounted && !_isLoading && !_hasError && _hasMore) {
        _loadBooks(page: page);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final moon = MoonThemeTokens.maybeOf(context);
    final needsTextBacking =
        moon != null && MoonSceneScope.needsTextBackingOf(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: needsTextBacking ? moon.textScrim : null,
        foregroundColor: needsTextBacking ? moon.ink : null,
        title: Text(
          TextSanitizer.displayText(
            widget.title ?? _activeSource.bookSourceName,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: _refresh,
          ),
          IconButton(
            icon: Icon(_isLargeCoverView ? Icons.view_list : Icons.view_agenda),
            tooltip: _isLargeCoverView ? '列表显示' : '大图显示',
            onPressed: () {
              setState(() => _isLargeCoverView = !_isLargeCoverView);
            },
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _books.isEmpty) {
      return Center(
        child: BusinessVisual.panel(
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('加载中...'),
            ],
          ),
        ),
      );
    }

    if (_hasError && _books.isEmpty) {
      return Center(
        child: BusinessVisual.panel(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
              const SizedBox(height: 16),
              Text(
                '加载失败',
                style: TextStyle(
                  color: BusinessVisual.muted(context, Colors.grey[600]!),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                TextSanitizer.displayText(_errorMsg),
                style: TextStyle(
                  color: BusinessVisual.muted(context, Colors.grey[500]!),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _retryFailedPage,
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    if (_books.isEmpty) {
      final source = _activeSource;
      final missingItems = <String>[];
      if (source.exploreUrl == null || source.exploreUrl!.isEmpty) {
        missingItems.add('发现URL');
      }
      if (source.effectiveExploreRule == null) {
        missingItems.add('发现规则');
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: BusinessVisual.panel(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.explore_off,
                  size: 64,
                  color: BusinessVisual.muted(context, Colors.grey),
                ),
                const SizedBox(height: 16),
                Text(
                  '暂无发现内容',
                  style: TextStyle(
                    color: BusinessVisual.muted(context, Colors.grey[600]!),
                    fontSize: 16,
                  ),
                ),
                if (missingItems.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '书源缺少以下配置：',
                    style: TextStyle(
                      color: BusinessVisual.warning(
                        context,
                        Colors.orange[700]!,
                      ),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final item in missingItems)
                    Text(
                      '• $item',
                      style: TextStyle(
                        color: BusinessVisual.muted(context, Colors.grey[500]!),
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    '请编辑书源补充发现URL和发现规则',
                    style: TextStyle(
                      color: BusinessVisual.muted(context, Colors.grey[400]!),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return _isLargeCoverView ? _buildLargeCoverView() : _buildListView();
  }

  Widget _buildListView() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _books.length + ((_hasMore || _hasError) ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _books.length) {
          if (_hasError) return _buildLoadMoreError();
          if (!_isLoading) _loadMore();
          return _buildLoadingMore();
        }
        return _buildBookItem(_books[index]);
      },
    );
  }

  Widget _buildLargeCoverView() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _books.length + ((_hasMore || _hasError) ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _books.length) {
          if (_hasError) return _buildLoadMoreError();
          if (!_isLoading) _loadMore();
          return _buildLoadingMore();
        }
        return _buildLargeCoverItem(_books[index]);
      },
    );
  }

  Widget _buildLoadingMore() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildLoadMoreError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: TextButton.icon(
          onPressed: _retryFailedPage,
          icon: const Icon(Icons.refresh),
          label: const Text('加载失败，点击重试'),
        ),
      ),
    );
  }

  Widget _buildBookItem(SearchBook book) {
    final name = TextSanitizer.displayText(book.name);
    final author = TextSanitizer.displayText(book.author);
    final kind = TextSanitizer.displayText(book.kind);
    final latestChapterTitle = TextSanitizer.displayText(
      book.latestChapterTitle,
    );

    return BusinessVisual.card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: _buildCover(book),
        title: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (author.isNotEmpty)
              Text(
                author,
                style: TextStyle(
                  color: BusinessVisual.muted(context, Colors.grey[600]!),
                  fontSize: 12,
                ),
              ),
            if (kind.isNotEmpty)
              Text(
                kind,
                style: TextStyle(
                  color: BusinessVisual.accent(context, Colors.blue[600]!),
                  fontSize: 11,
                ),
              ),
            if (latestChapterTitle.isNotEmpty)
              Text(
                '最新: $latestChapterTitle',
                style: TextStyle(
                  color: BusinessVisual.muted(context, Colors.grey[500]!),
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _onBookTap(book),
      ),
    );
  }

  Widget _buildLargeCoverItem(SearchBook book) {
    final name = TextSanitizer.displayText(book.name);
    final author = TextSanitizer.displayText(book.author);
    final kind = TextSanitizer.displayText(book.kind);
    final intro = TextSanitizer.displayText(book.intro);
    final latestChapterTitle = TextSanitizer.displayText(
      book.latestChapterTitle,
    );

    return BusinessVisual.card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _onBookTap(book),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCover(book, width: 112, height: 158),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 158,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (author.isNotEmpty)
                        Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: BusinessVisual.muted(
                              context,
                              Colors.grey[600]!,
                            ),
                            fontSize: 12,
                          ),
                        ),
                      if (kind.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          kind,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: BusinessVisual.accent(
                              context,
                              Colors.blue[600]!,
                            ),
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (latestChapterTitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '最新 $latestChapterTitle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: BusinessVisual.muted(
                              context,
                              Colors.grey[500]!,
                            ),
                            fontSize: 11,
                          ),
                        ),
                      ],
                      if (intro.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Expanded(
                          child: Text(
                            intro,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: BusinessVisual.muted(
                                context,
                                Colors.grey[600]!,
                              ),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ] else
                        const Spacer(),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Icon(
                          Icons.chevron_right,
                          color: BusinessVisual.muted(
                            context,
                            Colors.grey[400]!,
                          ),
                          size: 20,
                        ),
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

  Widget _buildCover(SearchBook book, {double width = 45, double height = 65}) {
    if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SourceDecodedImage.fromSearchBook(
          imageUrl: book.coverUrl!,
          searchBook: book,
          source: _activeSource,
          width: width,
          height: height,
          fit: BoxFit.cover,
          placeholder: (_) => _buildPlaceholder(width: width, height: height),
          errorWidget: (_, _) =>
              _buildPlaceholder(width: width, height: height),
        ),
      );
    }
    return _buildPlaceholder(width: width, height: height);
  }

  Widget _buildPlaceholder({double width = 45, double height = 65}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: BusinessVisual.wash(context, Colors.grey[200]!),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Icon(
        Icons.book,
        color: BusinessVisual.muted(context, Colors.grey[400]!),
        size: width * 0.42,
      ),
    );
  }

  void _onBookTap(SearchBook book) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookInfoPage(searchBook: book, source: _activeSource),
      ),
    );
  }

  Future<void> _persistSourceVariables(
    BookSource source,
    Map<String, String> variables,
  ) async {
    if (variables.isEmpty) return;
    try {
      final dao = BookSourceDao(context.read<AppDatabase>());
      final latest = await dao.getBookSourceByUrl(source.bookSourceUrl);
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await dao.updateBookSourceVariable(source.bookSourceUrl, merged);
      if (!mounted) return;
      setState(() {
        _runtimeSource = source.copyWith(variable: merged);
      });
      LogHelper.debug(
        '[ExplorePage] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      LogHelper.warning(
        '[ExplorePage] 持久化书源变量失败: ${source.bookSourceUrl}',
        error: e,
      );
    }
  }
}
