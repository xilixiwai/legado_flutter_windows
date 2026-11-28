import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import '../theme/optical_business.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../model/search_result_aggregator.dart';
import '../../providers/book_source_provider.dart';
import '../../utils/source_url_utils.dart';
import '../../utils/text_sanitizer.dart';
import '../book_info/book_info_page.dart';
import '../widgets/source_decoded_image.dart';

class SearchResultPage extends StatelessWidget {
  final List<SearchBook> results;
  final bool isLoading;
  final bool hasMore;
  final String? errorMessage;
  final VoidCallback? onLoadMore;
  final VoidCallback? onBack;

  const SearchResultPage({
    super.key,
    required this.results,
    this.isLoading = false,
    this.hasMore = true,
    this.errorMessage,
    this.onLoadMore,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) => BusinessVisual.page(
    backdrop: !OpticalBusiness.active(context),
    child: _SearchResultBody(
      results: results,
      isLoading: isLoading,
      hasMore: hasMore,
      errorMessage: errorMessage,
      onLoadMore: onLoadMore,
      onBack: onBack,
    ),
  );
}

class _SearchResultBody extends StatefulWidget {
  const _SearchResultBody({
    required this.results,
    this.isLoading = false,
    this.hasMore = true,
    this.errorMessage,
    this.onLoadMore,
    this.onBack,
  });
  final List<SearchBook> results;
  final bool isLoading, hasMore;
  final String? errorMessage;
  final VoidCallback? onLoadMore, onBack;
  @override
  State<_SearchResultBody> createState() => _SearchResultPageState();
}

class _SearchResultPageState extends State<_SearchResultBody> {
  final _scrollController = ScrollController();
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return; // 内容不足一屏，无需加载更多
    if (!widget.isLoading &&
        widget.hasMore &&
        _scrollController.position.pixels >= maxExtent - 200) {
      widget.onLoadMore?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildToolbar(),
        Expanded(
          child: widget.results.isEmpty && !widget.isLoading
              ? _buildEmptyState()
              : _isGridView
              ? _buildGridView()
              : _buildListView(),
        ),
      ],
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: BusinessVisual.wash(context, Colors.grey[100]!),
        border: Border(
          bottom: BorderSide(
            color: BusinessVisual.edge(context, Colors.grey[300]!),
          ),
        ),
      ),
      child: Row(
        children: [
          if (widget.onBack != null) ...[
            IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: '返回搜索',
              onPressed: widget.onBack,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            '共 ${widget.results.length} 个结果',
            style: const TextStyle(fontSize: 14),
          ),
          const Spacer(),
          IconButton(
            tooltip: _isGridView ? '切换为列表视图' : '切换为网格视图',
            icon: Icon(
              _isGridView ? Icons.view_list : Icons.grid_view,
              size: 20,
            ),
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
        ],
      ),
    );
  }

  Widget _buildListView() {
    return ListView.builder(
      controller: _scrollController,
      itemCount: widget.results.length + _footerItemCount,
      itemBuilder: (context, index) {
        if (index == widget.results.length) {
          return _buildLoadMoreFooter();
        }

        return _buildListItem(widget.results[index]);
      },
    );
  }

  Widget _buildGridView() {
    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        childAspectRatio: BookshelfGrid.aspectRatio,
        crossAxisSpacing: BookshelfGrid.spacing,
        mainAxisSpacing: BookshelfGrid.spacing,
      ),
      itemCount: widget.results.length + _footerItemCount,
      itemBuilder: (context, index) {
        if (index == widget.results.length) {
          return _buildLoadMoreFooter(compact: true);
        }

        return _buildGridItem(widget.results[index]);
      },
    );
  }

  int get _footerItemCount =>
      widget.isLoading || (!widget.hasMore && widget.results.isNotEmpty)
      ? 1
      : 0;

  Widget _buildLoadMoreFooter({bool compact = false}) {
    if (widget.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Center(
      child: BusinessVisual.panel(
        child: Padding(
          padding: EdgeInsets.all(compact ? 8 : AppSpacing.lg),
          child: Text(
            '已加载全部结果',
            style: TextStyle(
              fontSize: 12,
              color: BusinessVisual.muted(context, Colors.grey[500]!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasError = widget.errorMessage != null;
    return Center(
      child: BusinessVisual.panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasError ? Icons.error_outline : Icons.search_off,
              size: 56,
              color: BusinessVisual.muted(context, Colors.grey),
            ),
            const SizedBox(height: 12),
            Text(
              hasError ? '搜索失败' : '未找到匹配书籍',
              style: TextStyle(
                fontSize: 16,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  widget.errorMessage!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: BusinessVisual.muted(context, Colors.grey[600]!),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildListItem(SearchBook book) {
    final srcCount = SearchResultAggregator.getSourceCount(book);
    final name = TextSanitizer.displayText(book.name);
    final author = TextSanitizer.displayText(book.author);
    final kind = TextSanitizer.displayText(book.kind);
    final latestChapterTitle = TextSanitizer.displayText(
      book.latestChapterTitle,
    );
    final originName = TextSanitizer.displayText(book.originName);

    return BusinessVisual.card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: _buildCover(book, width: 50, height: 70),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (srcCount > 1)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: BusinessVisual.wash(context, Colors.blue[50]!),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: BusinessVisual.edge(context, Colors.blue[200]!),
                  ),
                ),
                child: Text(
                  '$srcCount 源',
                  style: TextStyle(
                    color: BusinessVisual.accent(context, Colors.blue[700]!),
                    fontSize: 10,
                  ),
                ),
              ),
          ],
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
            Text(
              '来源: $originName${srcCount > 1 ? ' 等$srcCount个源' : ''}',
              style: TextStyle(
                color: BusinessVisual.muted(context, Colors.grey[400]!),
                fontSize: 10,
              ),
            ),
          ],
        ),
        onTap: () => _onBookTap(book),
      ),
    );
  }

  Widget _buildGridItem(SearchBook book) {
    final name = TextSanitizer.displayText(book.name);
    final author = TextSanitizer.displayText(book.author);
    final originName = TextSanitizer.displayText(book.originName);

    return BusinessVisual.card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _onBookTap(book),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _buildCover(book, fit: BoxFit.cover)),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    author.isNotEmpty ? author : '未知作者',
                    style: TextStyle(
                      color: BusinessVisual.muted(context, Colors.grey[600]!),
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    originName,
                    style: TextStyle(
                      color: BusinessVisual.muted(context, Colors.grey[400]!),
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(
    SearchBook book, {
    double? width,
    double? height,
    BoxFit? fit,
  }) {
    if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
      final source = _findSource(book);
      return SourceDecodedImage.fromSearchBook(
        imageUrl: book.coverUrl!,
        searchBook: book,
        source: source,
        width: width,
        height: height,
        fit: fit ?? BoxFit.cover,
        placeholder: (context) =>
            _buildPlaceholder(width: width, height: height),
        errorWidget: (context, error) =>
            _buildPlaceholder(width: width, height: height),
      );
    }

    return _buildPlaceholder(width: width, height: height);
  }

  Widget _buildPlaceholder({double? width, double? height}) {
    return Container(
      width: width,
      height: height,
      color: BusinessVisual.wash(context, Colors.grey[200]!),
      child: Icon(
        Icons.book,
        size: width != null ? width * 0.5 : 24,
        color: BusinessVisual.muted(context, Colors.grey[400]!),
      ),
    );
  }

  void _onBookTap(SearchBook book) {
    final source = _findSource(book);
    if (source == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('未找到对应书源')));
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookInfoPage(searchBook: book, source: source),
      ),
    );
  }

  BookSource? _findSource(SearchBook book) {
    final sourceProvider = context.read<BookSourceProvider>();
    return SourceUrlUtils.findByOrigin(
      sourceProvider.sources,
      book.origin,
      (s) => s.bookSourceUrl,
    );
  }
}
