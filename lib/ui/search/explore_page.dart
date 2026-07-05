import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../model/web_book.dart';
import '../../utils/text_sanitizer.dart';
import '../book_info/book_info_page.dart';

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
  int _page = 1;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBooks();
    });
  }

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final results = await WebBook.exploreBooks(
        source: widget.source,
        page: _page,
        exploreUrl: widget.exploreUrl,
      );

      if (!mounted) return;

      setState(() {
        if (_page == 1) {
          _books.clear();
        }
        _books.addAll(results);
        _hasMore = results.isNotEmpty;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMsg = e.toString();
      });
    }
  }

  void _loadMore() {
    if (_isLoading || !_hasMore) return;
    _page++;
    _isLoading = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBooks();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          TextSanitizer.displayText(
            widget.title ?? widget.source.bookSourceName,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () {
              _page = 1;
              _loadBooks();
            },
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _books.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('加载中...'),
          ],
        ),
      );
    }

    if (_hasError && _books.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('加载失败', style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 8),
            Text(
              TextSanitizer.displayText(_errorMsg),
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                _page = 1;
                _loadBooks();
              },
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    if (_books.isEmpty) {
      final source = widget.source;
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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.explore_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                '暂无发现内容',
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
              if (missingItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '书源缺少以下配置：',
                  style: TextStyle(color: Colors.orange[700], fontSize: 13),
                ),
                const SizedBox(height: 4),
                for (final item in missingItems)
                  Text(
                    '• $item',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                const SizedBox(height: 8),
                Text(
                  '请编辑书源补充发现URL和发现规则',
                  style: TextStyle(color: Colors.grey[400], fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _books.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _books.length) {
          if (!_isLoading) _loadMore();
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return _buildBookItem(_books[index]);
      },
    );
  }

  Widget _buildBookItem(SearchBook book) {
    final name = TextSanitizer.displayText(book.name);
    final author = TextSanitizer.displayText(book.author);
    final kind = TextSanitizer.displayText(book.kind);
    final latestChapterTitle = TextSanitizer.displayText(
      book.latestChapterTitle,
    );

    return Card(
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
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            if (kind.isNotEmpty)
              Text(
                kind,
                style: TextStyle(color: Colors.blue[600], fontSize: 11),
              ),
            if (latestChapterTitle.isNotEmpty)
              Text(
                '最新: $latestChapterTitle',
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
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

  Widget _buildCover(SearchBook book) {
    if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: CachedNetworkImage(
          imageUrl: book.coverUrl!,
          width: 45,
          height: 65,
          fit: BoxFit.cover,
          errorWidget: (_, _, _) => _buildPlaceholder(),
        ),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      width: 45,
      height: 65,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(4),
      ),
      child: Icon(Icons.book, color: Colors.grey[400]),
    );
  }

  void _onBookTap(SearchBook book) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookInfoPage(searchBook: book, source: widget.source),
      ),
    );
  }
}
