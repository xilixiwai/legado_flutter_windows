import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/chapter_provider.dart';
import '../../data/entities/book.dart';
import '../book_info/chapter_list_page.dart';
import '../reader/read_page.dart';

class BookshelfPage extends StatefulWidget {
  const BookshelfPage({super.key});

  @override
  State<BookshelfPage> createState() => _BookshelfPageState();
}

class _BookshelfPageState extends State<BookshelfPage> {
  @override
  Widget build(BuildContext context) {
    return Consumer<BookshelfProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.books.isEmpty) {
          return _buildEmptyView();
        }

        return _buildBookList(provider);
      },
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.library_books, size: 80, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            '书架空空如也',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          const Text(
            '点击右上角 + 按钮导入本地书籍',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildBookList(BookshelfProvider provider) {
    if (provider.viewMode == BookshelfView.grid) {
      return GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: provider.gridColumnCount,
          childAspectRatio: 0.7,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: provider.books.length,
        itemBuilder: (context, index) {
          return _buildBookGridItem(provider.books[index]);
        },
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: provider.books.length,
      itemBuilder: (context, index) {
        return _buildBookListItem(provider.books[index]);
      },
    );
  }

  Widget _buildBookListItem(Book book) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
      child: ListTile(
        leading: _buildBookCover(book),
        title: Text(
          book.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              book.author.isNotEmpty ? book.author : '未知作者',
              style: TextStyle(color: Colors.grey[600]),
            ),
            if (book.latestChapterTitle != null)
              Text(
                '最新: ${book.latestChapterTitle}',
                style: TextStyle(color: Colors.blue[600], fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            if (book.durChapterTitle != null)
              Text(
                '读到: ${book.durChapterTitle}',
                style: TextStyle(color: Colors.green[600], fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '更多选项',
          onSelected: (action) => _handleBookAction(action, book),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'info', child: Text('详情')),
            const PopupMenuItem(value: 'chapters', child: Text('目录')),
            const PopupMenuItem(value: 'delete', child: Text('删除')),
          ],
        ),
        onTap: () => _openBook(book),
      ),
    );
  }

  Widget _buildBookCover(Book book) {
    return Container(
      width: 45,
      height: 65,
      decoration: BoxDecoration(
        color: Colors.blue[100],
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Text(
          book.name.isNotEmpty ? book.name[0] : '?',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.blue[700],
          ),
        ),
      ),
    );
  }

  Widget _buildBookGridItem(Book book) {
    return Card(
      child: InkWell(
        onTap: () => _openBook(book),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: _buildBookCover(book),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (book.author.isNotEmpty)
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey[600], fontSize: 11),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openBook(Book book) {
    // 在线书籍自动查找对应的书源
    dynamic source;
    if (book.origin != 'local' && book.origin != 'loc_book') {
      final sourceProvider = context.read<BookSourceProvider>();
      source = sourceProvider.sources
          .where((s) => s.bookSourceUrl == book.origin)
          .firstOrNull;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReadPage(
          book: book,
          source: source,
        ),
      ),
    );
  }

  void _handleBookAction(String action, Book book) {
    switch (action) {
      case 'info':
        _showBookInfo(book);
        break;
      case 'chapters':
        _showChapters(book);
        break;
      case 'delete':
        _confirmDelete(book);
        break;
    }
  }

  void _showBookInfo(Book book) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(book.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInfoRow('作者', book.author.isNotEmpty ? book.author : '未知'),
              _buildInfoRow('来源', book.originName),
              if (book.kind != null) _buildInfoRow('类型', book.kind!),
              if (book.wordCount != null) _buildInfoRow('字数', book.wordCount!),
              if (book.latestChapterTitle != null)
                _buildInfoRow('最新章节', book.latestChapterTitle!),
              if (book.intro != null) ...[
                const SizedBox(height: 8),
                const Text('简介:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(book.intro!, style: const TextStyle(fontSize: 12)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text('$label:', style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _showChapters(Book book) {
    if (book.origin == 'local' || book.origin == 'loc_book') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('本地书籍暂不支持目录查看')),
      );
      return;
    }

    final sourceProvider = context.read<BookSourceProvider>();
    final source = sourceProvider.sources
        .where((s) => s.bookSourceUrl == book.origin)
        .firstOrNull;
    if (source == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未找到对应书源，无法加载目录')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterListPage(
          book: book,
          source: source,
          currentChapterIndex: book.durChapterIndex,
        ),
      ),
    );
  }

  void _confirmDelete(Book book) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书籍'),
        content: Text('确定删除《${book.name}》？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<BookshelfProvider>().deleteBook(book.bookUrl);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

}
