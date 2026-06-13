import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/book_detail_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../reader/read_page.dart';
import 'chapter_list_page.dart';

class BookInfoPage extends StatefulWidget {
  final SearchBook searchBook;
  final BookSource source;

  const BookInfoPage({
    super.key,
    required this.searchBook,
    required this.source,
  });

  @override
  State<BookInfoPage> createState() => _BookInfoPageState();
}

class _BookInfoPageState extends State<BookInfoPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadBookInfo();
    });
  }

  void _loadBookInfo() {
    context.read<BookDetailProvider>().loadBookInfo(
          searchBook: widget.searchBook,
          source: widget.source,
        );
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
                  Text(provider.errorMessage!),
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
        SliverToBoxAdapter(
          child: _buildBookDetails(book),
        ),
        SliverToBoxAdapter(
          child: _buildActionButtons(book, provider),
        ),
        SliverToBoxAdapter(
          child: _buildBookIntro(book),
        ),
        SliverToBoxAdapter(
          child: _buildSourceInfo(book, provider),
        ),
      ],
    );
  }

  Widget _buildAppBar(Book book) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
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
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.7),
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
                  Text(
                    book.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    book.author,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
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
      child: const Icon(
        Icons.book,
        size: 80,
        color: Colors.grey,
      ),
    );
  }

  Widget _buildBookDetails(Book book) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (book.kind != null && book.kind!.isNotEmpty)
                _buildChip(book.kind!, Icons.category),
              if (book.wordCount != null && book.wordCount!.isNotEmpty)
                _buildChip(book.wordCount!, Icons.text_fields),
              _buildChip(book.originName, Icons.source),
            ],
          ),
          const SizedBox(height: 16),
          if (book.latestChapterTitle != null &&
              book.latestChapterTitle!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.new_releases),
              title: const Text('最新章节'),
              subtitle: Text(book.latestChapterTitle!),
              dense: true,
            ),
          if (book.durChapterTitle != null && book.durChapterTitle!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.bookmark),
              title: const Text('阅读进度'),
              subtitle: Text(book.durChapterTitle!),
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
          if (book.tocUrl != null && book.tocUrl!.isNotEmpty)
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
    if (book.intro == null || book.intro!.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '书籍简介',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.intro!,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceInfo(Book book, BookDetailProvider provider) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '书源信息',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.source),
                title: Text(book.originName),
                subtitle: Text(book.origin),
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

  void _startReading(BookDetailProvider provider) {
    final book = provider.book;
    if (book == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReadPage(
          book: book,
          source: widget.source,
        ),
      ),
    );
  }

  void _showChapterList(Book book) {
    if (book.tocUrl == null || book.tocUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没有找到目录链接')),
      );
      return;
    }

    Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterListPage(
          book: book,
          source: widget.source,
        ),
      ),
    ).then((chapterIndex) {
      // 如果用户点击了章节，跳转到阅读器
      if (chapterIndex != null && mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReadPage(
              book: book,
              source: widget.source,
              initialChapterIndex: chapterIndex,
            ),
          ),
        );
      }
    });
  }

  Future<void> _toggleBookshelf(BookDetailProvider provider) async {
    if (provider.isInBookshelf) {
      final removed = await provider.removeFromBookshelf();
      if (removed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已从书架移除')),
        );
      }
    } else {
      final added = await provider.addToBookshelf();
      if (added && mounted) {
        // 刷新书架
        context.read<BookshelfProvider>().loadBooks();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已加入书架')),
        );
      }
    }
  }

  Future<void> _showChangeSourceDialog(BookDetailProvider provider) async {
    final sources = await provider.findAlternativeSources();

    if (!mounted) return;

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
                      title: Text(source.bookSourceName),
                      subtitle: Text(source.bookSourceUrl),
                      onTap: () {
                        Navigator.pop(context);
                        // 创建新的 SearchBook 用于新书源
                        final newSearchBook = SearchBook(
                          bookUrl: widget.searchBook.bookUrl,
                          origin: source.bookSourceUrl,
                          originName: source.bookSourceName,
                          name: widget.searchBook.name,
                          author: widget.searchBook.author,
                          coverUrl: widget.searchBook.coverUrl,
                          intro: widget.searchBook.intro,
                          kind: widget.searchBook.kind,
                        );
                        // 替换当前页面为新书源的详情页
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookInfoPage(searchBook: newSearchBook, source: source),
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
