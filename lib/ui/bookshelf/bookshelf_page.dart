import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../data/dao/book_group_dao.dart';
import '../../data/database/app_database.dart' hide Book, BookGroup;
import '../../data/entities/book.dart';
import '../../data/entities/book_group.dart';
import '../book_info/chapter_list_page.dart';
import '../reader/read_page.dart';

class BookshelfPage extends StatefulWidget {
  const BookshelfPage({super.key});

  @override
  State<BookshelfPage> createState() => _BookshelfPageState();
}

class _BookshelfPageState extends State<BookshelfPage> {
  // 多选模式状态
  bool _isSelectionMode = false;
  final Set<String> _selectedUrls = {};

  @override
  Widget build(BuildContext context) {
    return Consumer<BookshelfProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          children: [
            _buildGroupBar(provider),
            Expanded(
              child: provider.books.isEmpty
                  ? _buildEmptyView()
                  : _buildBookList(provider),
            ),
            if (_isSelectionMode) _buildSelectionInfoBar(provider),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════
  // 顶部分组标签栏
  // ═══════════════════════════════════════════════════

  Widget _buildGroupBar(BookshelfProvider provider) {
    final groups = provider.topGroups;
    final selectedId = provider.selectedGroupId;
    print('[分组栏] 渲染: ${groups.length} 个分组, 当前选中=$selectedId, 分组列表=${groups.map((g) => "${g.groupName}(${g.groupId})").toList()}');

    return Container(
      height: 44,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: groups.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final group = groups[index];
          final isSelected = selectedId == group.groupId;
          return ChoiceChip(
            label: Text(group.groupName, style: const TextStyle(fontSize: 13)),
            selected: isSelected,
            onSelected: (selected) {
              print('[分组栏] 点击: ${group.groupName}(${group.groupId}), selected=$selected, 当前选中=$selectedId, isAlreadySelected=$isSelected');
              if (!isSelected) {
                provider.selectGroup(group.groupId);
              }
            },
            avatar: Icon(_getGroupIcon(group), size: 16),
            visualDensity: VisualDensity.compact,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          );
        },
      ),
    );
  }

  IconData _getGroupIcon(BookGroup group) {
    if (group.groupId == BookGroup.idAll) return Icons.library_books;
    if (group.groupId == BookGroup.idLocal) return Icons.computer;
    if (group.groupId == BookGroup.idAudio) return Icons.headphones;
    if (group.groupId == BookGroup.idOnlineUngrouped) return Icons.cloud_outlined;
    if (group.groupId == BookGroup.idLocalUngrouped) return Icons.folder_off;
    if (group.groupId == BookGroup.idUpdateFailed) return Icons.error_outline;
    return Icons.folder;
  }

  // ═══════════════════════════════════════════════════
  // 右侧书籍列表
  // ═══════════════════════════════════════════════════

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.library_books, size: 80, color: Colors.grey),
          const SizedBox(height: 16),
          const Text('书架空空如也', style: TextStyle(fontSize: 18, color: Colors.grey)),
          const SizedBox(height: 8),
          const Text('点击右上角 + 按钮导入本地书籍', style: TextStyle(color: Colors.grey)),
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
          final book = provider.books[index];
          return _buildBookGridItem(book);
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
    final isSelected = _selectedUrls.contains(book.bookUrl);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
      color: isSelected ? Colors.blue[50] : null,
      child: ListTile(
        leading: Stack(
          children: [
            _buildBookCover(book),
            if (_isSelectionMode)
              Positioned(
                top: 0, right: 0,
                child: Icon(
                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18,
                  color: isSelected ? Colors.blue : Colors.grey,
                ),
              ),
          ],
        ),
        title: Text(book.name, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(book.author.isNotEmpty ? book.author : '未知作者',
                style: TextStyle(color: Colors.grey[600])),
            if (book.latestChapterTitle != null)
              Text('最新: ${book.latestChapterTitle}',
                  style: TextStyle(color: Colors.blue[600], fontSize: 12),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            if (book.durChapterTitle != null)
              Text('读到: ${book.durChapterTitle}',
                  style: TextStyle(color: Colors.green[600], fontSize: 12),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '更多选项',
          onSelected: (action) => _handleBookAction(action, book),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'info', child: Text('详情')),
            const PopupMenuItem(value: 'chapters', child: Text('目录')),
            const PopupMenuItem(value: 'group', child: Text('管理分组')),
            const PopupMenuItem(value: 'delete', child: Text('删除')),
          ],
        ),
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelect(book.bookUrl);
          } else {
            _openBook(book);
          }
        },
        onLongPress: () {
          if (!_isSelectionMode) {
            _showBookContextMenu(book);
          }
        },
      ),
    );
  }

  Widget _buildBookCover(Book book) {
    return Container(
      width: 45, height: 65,
      decoration: BoxDecoration(
        color: Colors.blue[100],
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Text(
          book.name.isNotEmpty ? book.name[0] : '?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue[700]),
        ),
      ),
    );
  }

  Widget _buildBookGridItem(Book book) {
    final isSelected = _selectedUrls.contains(book.bookUrl);
    return Card(
      color: isSelected ? Colors.blue[50] : null,
      child: InkWell(
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelect(book.bookUrl);
          } else {
            _openBook(book);
          }
        },
        onLongPress: () {
          if (_isSelectionMode) {
            _toggleSelect(book.bookUrl);
          } else {
            _showBookContextMenu(book);
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Column(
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
                      Text(book.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      if (book.author.isNotEmpty)
                        Text(book.author, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
            if (_isSelectionMode)
              Positioned(
                top: 4, right: 4,
                child: Icon(
                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 22,
                  color: isSelected ? Colors.blue : Colors.grey[400],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // 多选模式
  // ═══════════════════════════════════════════════════

  void _enterSelectionMode(String url) {
    setState(() {
      _isSelectionMode = true;
      _selectedUrls.add(url);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedUrls.clear();
    });
  }

  void _toggleSelect(String url) {
    setState(() {
      if (_selectedUrls.contains(url)) {
        _selectedUrls.remove(url);
        if (_selectedUrls.isEmpty) _isSelectionMode = false;
      } else {
        _selectedUrls.add(url);
      }
    });
  }

  Widget _buildSelectionInfoBar(BookshelfProvider provider) {
    final allSelected = _selectedUrls.length == provider.books.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: Colors.blue[50],
      child: Row(
        children: [
          TextButton.icon(
            icon: Icon(
              allSelected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 18,
              color: allSelected ? Colors.blue : Colors.grey[700],
            ),
            label: Text(
              allSelected ? '取消全选' : '全选',
              style: TextStyle(
                fontSize: 13,
                color: allSelected ? Colors.blue : Colors.grey[700],
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => _toggleSelectAll(provider),
          ),
          Text('已选择 ${_selectedUrls.length} 本',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.folder, size: 20),
            tooltip: '批量移动到分组',
            onPressed: () => _batchMoveToGroup(),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 20),
            tooltip: '批量删除',
            onPressed: () => _batchDelete(provider),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: '退出多选',
            onPressed: _exitSelectionMode,
          ),
        ],
      ),
    );
  }

  void _toggleSelectAll(BookshelfProvider provider) {
    setState(() {
      if (_selectedUrls.length == provider.books.length) {
        _selectedUrls.clear();
      } else {
        _selectedUrls.addAll(provider.books.map((b) => b.bookUrl));
      }
    });
  }

  Future<void> _batchMoveToGroup() async {
    final db = context.read<AppDatabase>();
    final groupDao = BookGroupDao(db);
    final userGroups = await groupDao.getUserGroups();

    if (!mounted) return;

    // 过滤掉系统分组，只显示用户自定义分组
    final customGroups = userGroups.where((g) =>
      g.groupId != BookGroup.idAll &&
      g.groupId != BookGroup.idLocal &&
      g.groupId != BookGroup.idAudio &&
      g.groupId != BookGroup.idOnlineUngrouped &&
      g.groupId != BookGroup.idLocalUngrouped &&
      g.groupId != BookGroup.idUpdateFailed
    ).toList();

    final action = await showDialog<_GroupAction>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('批量操作 ${_selectedUrls.length} 本书'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, _GroupAction.removeFromAll),
            child: Row(
              children: [
                Icon(Icons.remove_circle_outline, color: Colors.red[400], size: 20),
                const SizedBox(width: 12),
                const Text('移出所有分组', style: TextStyle(color: Colors.red)),
              ],
            ),
          ),
          if (customGroups.isNotEmpty) const Divider(),
          ...customGroups.map((group) => SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, _GroupAction.moveTo(group)),
            child: ListTile(
              leading: const Icon(Icons.folder, size: 20),
              title: Text(group.groupName),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
          )),
          if (customGroups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text('暂无自定义分组', style: TextStyle(color: Colors.grey)),
            ),
        ],
      ),
    );

    if (action == null) return;

    final count = _selectedUrls.length;
    try {
      if (action == _GroupAction.removeFromAll) {
        print('[批量操作] 移出所有分组，书籍数: $count');
        for (final url in _selectedUrls) {
          await groupDao.setBookGroups(url, []);
        }
      } else if (action.group != null) {
        print('[批量操作] 移动 $count 本书到「${action.group!.groupName}」(${action.group!.groupId})');
        for (final url in _selectedUrls) {
          await groupDao.setBookGroups(url, [action.group!.groupId]);
        }
      }
      print('[批量操作] 完成');
      final provider = context.read<BookshelfProvider>();
      await provider.refreshBooks();
      _exitSelectionMode();
      if (mounted) {
        final msg = action == _GroupAction.removeFromAll
            ? '已将 $count 本书移出所有分组'
            : '已移动 $count 本书到「${action.group!.groupName}」';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      print('[批量操作] 失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('操作失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _batchDelete(BookshelfProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('批量删除'),
        content: Text('确定删除选中的 ${_selectedUrls.length} 本书？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      for (final url in _selectedUrls.toList()) {
        await provider.deleteBook(url);
      }
      _exitSelectionMode();
    }
  }

  // ═══════════════════════════════════════════════════
  // 书籍操作
  // ═══════════════════════════════════════════════════

  void _openBook(Book book) {
    dynamic source;
    if (book.origin != 'local' && book.origin != 'loc_book') {
      final sourceProvider = context.read<BookSourceProvider>();
      source = sourceProvider.sources
          .where((s) => s.bookSourceUrl == book.origin)
          .firstOrNull;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReadPage(book: book, source: source)),
    );
  }

  void _showBookContextMenu(Book book) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('多选'),
              onTap: () { Navigator.pop(ctx); _enterSelectionMode(book.bookUrl); },
            ),
            ListTile(
              leading: const Icon(Icons.folder, color: Colors.blue),
              title: const Text('管理分组'),
              onTap: () { Navigator.pop(ctx); _showGroupManagementDialog(book); },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () { Navigator.pop(ctx); _confirmDelete(book); },
            ),
          ],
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
      case 'group':
        _showGroupManagementDialog(book);
        break;
      case 'delete':
        _confirmDelete(book);
        break;
    }
  }

  /// 管理书籍分组（多选对话框）
  Future<void> _showGroupManagementDialog(Book book) async {
    final db = context.read<AppDatabase>();
    final groupDao = BookGroupDao(db);
    final userGroups = await groupDao.getUserGroups();
    final currentIds = await groupDao.getBookGroupIds(book.bookUrl);
    final selectedIds = Set<int>.from(currentIds);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('管理分组 - ${book.name}'),
          content: SizedBox(
            width: 300, height: 400,
            child: userGroups.isEmpty
                ? const Center(child: Text('暂无自定义分组\n请先创建分组', textAlign: TextAlign.center))
                : ListView.builder(
                    itemCount: userGroups.length,
                    itemBuilder: (_, i) => CheckboxListTile(
                      title: Text(userGroups[i].groupName),
                      value: selectedIds.contains(userGroups[i].groupId),
                      onChanged: (checked) {
                        setState(() {
                          checked == true
                              ? selectedIds.add(userGroups[i].groupId)
                              : selectedIds.remove(userGroups[i].groupId);
                        });
                      },
                    ),
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            ElevatedButton(
              onPressed: () async {
                await groupDao.setBookGroups(book.bookUrl, selectedIds.toList());
                final provider = context.read<BookshelfProvider>();
                await provider.refreshBooks();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('分组已更新'), duration: Duration(seconds: 1)),
                  );
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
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
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭')),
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
          SizedBox(width: 70, child: Text('$label:', style: const TextStyle(color: Colors.grey))),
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
          book: book, source: source, currentChapterIndex: book.durChapterIndex,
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
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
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

/// 分组列表项（独立 Widget，避免父级 setState 导致全部重建）
class _GroupListTile extends StatelessWidget {
  final BookGroup group;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool showDragHandle;

  const _GroupListTile({
    super.key,
    required this.group,
    required this.isSelected,
    required this.onTap,
    this.onLongPress,
    this.showDragHandle = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      selected: isSelected,
      selectedTileColor: Colors.blue[50],
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      leading: Icon(_getIcon(), size: 20, color: isSelected ? Colors.blue : Colors.grey[600]),
      title: Text(
        group.groupName,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.blue : null,
        ),
      ),
      trailing: showDragHandle
          ? const Icon(Icons.drag_handle, size: 18, color: Colors.grey)
          : null,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }

  IconData _getIcon() {
    if (group.groupId == BookGroup.idAll) return Icons.library_books;
    if (group.groupId == BookGroup.idLocal) return Icons.computer;
    if (group.groupId == BookGroup.idAudio) return Icons.headphones;
    if (group.groupId == BookGroup.idOnlineUngrouped) return Icons.cloud_outlined;
    if (group.groupId == BookGroup.idLocalUngrouped) return Icons.folder_off;
    if (group.groupId == BookGroup.idUpdateFailed) return Icons.error_outline;
    return Icons.folder;
  }
}

/// 批量分组操作类型
class _GroupAction {
  final BookGroup? group;
  const _GroupAction._({this.group});
  static const removeFromAll = _GroupAction._();
  static _GroupAction moveTo(BookGroup group) => _GroupAction._(group: group);
}
