import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/dao/book_group_dao.dart';
import '../../data/database/app_database.dart' hide Book, BookGroup;
import '../../data/entities/book_group.dart';
import '../../data/entities/book.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../utils/source_url_utils.dart';
import '../../utils/source_type_utils.dart';
import '../reader/manga_reader_page.dart';
import '../reader/read_page.dart';
import '../reader/video_player_page.dart';

class GroupManagementPage extends StatefulWidget {
  const GroupManagementPage({super.key});

  @override
  State<GroupManagementPage> createState() => _GroupManagementPageState();
}

class _GroupManagementPageState extends State<GroupManagementPage> {
  List<BookGroup> _allGroups = [];
  List<BookGroup> _systemGroups = [];
  List<BookGroup> _userGroups = [];
  BookGroup? _selectedGroup;
  List<Book> _groupBooks = [];
  bool _isLoading = true;
  bool _isLoadingBooks = false;

  final Map<String, bool> _sectionExpanded = {'system': true, 'user': true};

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    final db = context.read<AppDatabase>();
    final groupDao = BookGroupDao(db);
    final groups = await groupDao.getAllGroupsSorted();
    if (mounted) {
      setState(() {
        _allGroups = groups;
        _systemGroups = groups.where((g) => g.isSystem).toList();
        _userGroups = groups.where((g) => !g.isSystem).toList();
        _isLoading = false;
      });
      if (_selectedGroup == null && groups.isNotEmpty) {
        _selectGroup(groups.first);
      }
    }
  }

  Future<void> _selectGroup(BookGroup group) async {
    setState(() {
      _selectedGroup = group;
      _isLoadingBooks = true;
    });
    final db = context.read<AppDatabase>();
    final groupDao = BookGroupDao(db);
    final urls = await groupDao.getBookUrlsInGroup(group.groupId);
    List<Book> books = [];
    if (urls.isNotEmpty) {
      // 使用原始 SQL 查询，避免 Drift Book 与实体 Book 类型冲突
      for (final url in urls) {
        final result = await db
            .customSelect(
              'SELECT * FROM books WHERE book_url = ?',
              variables: [Variable.withString(url)],
            )
            .get();
        for (final row in result) {
          books.add(
            Book(
              bookUrl: row.read<String>('book_url'),
              origin: row.read<String>('origin'),
              originName: row.read<String>('origin_name'),
              name: row.read<String>('name'),
              author: row.read<String>('author'),
              durChapterIndex: row.read<int>('dur_chapter_index'),
              durChapterTitle: row.read<String?>('dur_chapter_title'),
            ),
          );
        }
      }
    }
    if (mounted) {
      setState(() {
        _groupBooks = books;
        _isLoadingBooks = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('分组管理'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.create_new_folder),
            tooltip: '新建分组',
            onPressed: _showCreateGroupDialog,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Row(
              children: [
                // 左侧分组列表
                _buildGroupList(),
                // 右侧书籍列表
                Expanded(child: _buildBookList()),
              ],
            ),
    );
  }

  // ═══════════════════════════════════════════════════
  // 左侧分组列表
  // ═══════════════════════════════════════════════════

  Widget _buildGroupList() {
    return Container(
      width: 240,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color:
                (MoonThemeTokens.maybeOf(context)?.edge ?? Colors.grey[300]!),
          ),
        ),
      ),
      child: Column(
        children: [
          // 新建分组
          ListTile(
            dense: true,
            leading: const Icon(Icons.create_new_folder, size: 20),
            title: const Text('新建分组', style: TextStyle(fontSize: 14)),
            splashColor: Colors.transparent,
            hoverColor: Colors.transparent,
            onTap: _showCreateGroupDialog,
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              children: [
                _buildSectionHeader('系统分组', 'system', Icons.settings),
                if (_sectionExpanded['system'] ?? true)
                  ..._systemGroups.map((g) => _buildGroupTile(g)),
                _buildSectionHeader('我的分组', 'user', Icons.folder),
                if (_sectionExpanded['user'] ?? true)
                  if (_userGroups.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Text(
                        '暂无分组',
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              (MoonThemeTokens.maybeOf(context)?.muted ??
                              Colors.grey),
                        ),
                      ),
                    )
                  else
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _userGroups.length,
                      onReorderItem: _onReorder,
                      itemBuilder: (context, index) {
                        final group = _userGroups[index];
                        return _buildGroupTile(
                          group,
                          key: ValueKey(group.groupId),
                          showDrag: true,
                        );
                      },
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTile(BookGroup group, {Key? key, bool showDrag = false}) {
    final isSelected = _selectedGroup?.groupId == group.groupId;
    return ListTile(
      key: key,
      dense: true,
      selected: isSelected,
      selectedTileColor: Colors.blue[50],
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      leading: Icon(
        _getGroupIcon(group),
        size: 20,
        color: isSelected
            ? Colors.blue
            : (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[600]),
      ),
      title: Text(
        group.groupName,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.blue : null,
        ),
      ),
      trailing: group.isSystem
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopupMenuButton<String>(
                  tooltip: '分组操作',
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (value) {
                    if (value == 'rename') {
                      _showRenameDialog(group);
                    } else if (value == 'delete') {
                      _confirmDeleteGroup(group);
                    }
                  },
                  itemBuilder: (context) => appPopupMenuEntries(const [
                    PopupMenuItem(value: 'rename', child: Text('重命名')),
                    PopupMenuItem(value: 'delete', child: Text('删除')),
                  ]),
                ),
                if (showDrag)
                  Icon(
                    Icons.drag_handle,
                    size: 18,
                    color:
                        (MoonThemeTokens.maybeOf(context)?.muted ??
                        Colors.grey),
                  ),
              ],
            ),
      onTap: () => _selectGroup(group),
      onLongPress: group.isSystem ? null : () => _showGroupOptions(group),
    );
  }

  Widget _buildSectionHeader(String title, String sectionKey, IconData icon) {
    final expanded = _sectionExpanded[sectionKey] ?? true;
    return InkWell(
      onTap: () => setState(() => _sectionExpanded[sectionKey] = !expanded),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color:
                  (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[600]),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color:
                    (MoonThemeTokens.maybeOf(context)?.muted ??
                    Colors.grey[600]),
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 18,
              color:
                  (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // 右侧书籍列表
  // ═══════════════════════════════════════════════════

  Widget _buildBookList() {
    if (_selectedGroup == null) {
      return const Center(child: Text('选择一个分组'));
    }
    if (_isLoadingBooks) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_groupBooks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.library_books,
              size: 64,
              color: (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey),
            ),
            const SizedBox(height: 16),
            Text(
              '「${_selectedGroup!.groupName}」暂无书籍',
              style: TextStyle(
                color: (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        // 分组信息栏
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: (MoonThemeTokens.maybeOf(context)?.panel ?? Colors.grey[100]),
          child: Row(
            children: [
              Text(
                _selectedGroup!.groupName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_groupBooks.length} 本书',
                style: TextStyle(
                  color:
                      (MoonThemeTokens.maybeOf(context)?.muted ??
                      Colors.grey[600]),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (!_selectedGroup!.isSystem) ...[
                IconButton(
                  tooltip: '重命名分组',
                  icon: const Icon(Icons.edit),
                  onPressed: () => _showRenameDialog(_selectedGroup!),
                ),
                IconButton(
                  tooltip: '删除分组',
                  icon: const Icon(Icons.delete_outline),
                  color: Colors.red,
                  onPressed: () => _confirmDeleteGroup(_selectedGroup!),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _groupBooks.length,
            itemBuilder: (context, index) => _buildBookItem(_groupBooks[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildBookItem(Book book) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.blue[100],
          borderRadius: BorderRadius.circular(4),
        ),
        child: Center(
          child: Text(
            book.name.isNotEmpty ? book.name[0] : '?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.blue[700],
            ),
          ),
        ),
      ),
      title: Text(
        book.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        book.author.isNotEmpty ? book.author : '未知作者',
        style: TextStyle(
          color: (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[600]),
          fontSize: 12,
        ),
      ),
      onTap: () => _openBook(book),
    );
  }

  // ═══════════════════════════════════════════════════
  // 操作方法
  // ═══════════════════════════════════════════════════

  Future<void> _openBook(Book book) async {
    dynamic source;
    if (book.origin != AppConstants.localOrigin &&
        book.origin != AppConstants.localBookOrigin) {
      final sourceProvider = context.read<BookSourceProvider>();
      source = SourceUrlUtils.findByOrigin(
        sourceProvider.sources,
        book.origin,
        (s) => s.bookSourceUrl,
      );
      if (source == null) {
        await sourceProvider.loadSources();
        source = SourceUrlUtils.findByOrigin(
          sourceProvider.sources,
          book.origin,
          (s) => s.bookSourceUrl,
        );
      }
    }
    if (!mounted) return;
    final isVideo = SourceTypeUtils.isVideoBook(book: book, source: source);
    final isManga = SourceTypeUtils.isMangaBook(book, source);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isVideo
            ? VideoPlayerPage(
                book: book,
                source: source,
                initialChapterIndex: book.durChapterIndex,
              )
            : isManga
            ? MangaReaderPage(
                book: book,
                source: source,
                initialChapterIndex: book.durChapterIndex,
                initialPageIndex: book.durChapterPos,
              )
            : ReadPage(book: book, source: source),
      ),
    );
  }

  void _showCreateGroupDialog() {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建分组'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 20,
            decoration: const InputDecoration(
              hintText: '分组名称',
              counterText: '',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return '请输入分组名称';
              if (value.trim().length > 20) return '名称不能超过20个字符';
              if (_allGroups.any((g) => g.groupName == value.trim())) {
                return '分组名称已存在';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final db = context.read<AppDatabase>();
              await BookGroupDao(db).createUserGroup(controller.text.trim());
              await _loadGroups();
              await _refreshBookshelf();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  void _showGroupOptions(BookGroup group) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('重命名'),
              onTap: () {
                Navigator.pop(ctx);
                _showRenameDialog(group);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDeleteGroup(group);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showRenameDialog(BookGroup group) {
    final controller = TextEditingController(text: group.groupName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名分组'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '新名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final db = context.read<AppDatabase>();
                await BookGroupDao(db).updateBookGroupName(group.groupId, name);
                await _loadGroups();
                if (_selectedGroup?.groupId == group.groupId) {
                  setState(
                    () => _selectedGroup = _selectedGroup!.copyWith(
                      groupName: name,
                    ),
                  );
                }
                await _refreshBookshelf();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteGroup(BookGroup group) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除分组'),
        content: Text('确定删除分组「${group.groupName}」？\n分组内的书籍不会被删除，将移到「未分组」。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              try {
                final db = context.read<AppDatabase>();
                await BookGroupDao(db).deleteUserGroup(group.groupId);
                if (_selectedGroup?.groupId == group.groupId) {
                  _selectedGroup = null;
                }
                await _loadGroups();
                await _refreshBookshelf();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('分组已删除'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('删除失败: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _onReorder(int oldIndex, int newIndex) {
    // onReorderItem 已自动调整 newIndex，无需手动 newIndex--
    setState(() {
      final moved = _userGroups.removeAt(oldIndex);
      _userGroups.insert(newIndex, moved);
    });
    // 异步保存到数据库
    final db = context.read<AppDatabase>();
    final groupDao = BookGroupDao(db);
    for (int i = 0; i < _userGroups.length; i++) {
      groupDao.updateBookGroupOrder(_userGroups[i].groupId, i);
    }
    context.read<BookshelfProvider>().loadGroups();
  }

  Future<void> _refreshBookshelf() async {
    if (!mounted) return;
    await context.read<BookshelfProvider>().refreshBooks();
  }

  IconData _getGroupIcon(BookGroup group) {
    if (group.groupId == BookGroup.idAll) return Icons.library_books;
    if (group.groupId == BookGroup.idLocal) return Icons.computer;
    if (group.groupId == BookGroup.idAudio) return Icons.video_library;
    if (group.groupId == BookGroup.idOnlineUngrouped) {
      return Icons.cloud_outlined;
    }
    if (group.groupId == BookGroup.idLocalUngrouped) return Icons.folder_off;
    if (group.groupId == BookGroup.idUpdateFailed) return Icons.error_outline;
    return Icons.folder;
  }
}
