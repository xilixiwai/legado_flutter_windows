import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../theme/optical_business.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:dio/dio.dart';
import '../../providers/book_source_provider.dart';
import '../../data/entities/book_source.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../data/database/app_database.dart' hide BookSource;
import '../../utils/logger.dart';
import '../../utils/source_import_link_resolver.dart';
import '../../utils/text_sanitizer.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import 'book_source_edit_page.dart';
import 'book_source_login_page.dart';
import 'book_source_manager_moon.dart';

class BookSourcePage extends StatefulWidget {
  const BookSourcePage({
    this.onOpenMainMenu,
    this.showMainMenuButton = true,
    super.key,
  });

  final VoidCallback? onOpenMainMenu;
  final bool showMainMenuButton;

  @override
  State<BookSourcePage> createState() => _BookSourcePageState();
}

class _BookSourcePageState extends State<BookSourcePage> {
  final _searchController = TextEditingController();
  final Set<String> _selectedUrls = {};
  bool _isMultiSelectMode = false;
  int? _moonSourceTypeFilter;
  int _moonPage = 0;
  int _moonPageSize = 20;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return MoonBookSourceManagerPage(
        searchController: _searchController,
        sourceTypeFilter: _moonSourceTypeFilter,
        page: _moonPage,
        pageSize: _moonPageSize,
        isMultiSelectMode: _isMultiSelectMode,
        selectedUrls: _selectedUrls,
        onSearchChanged: (value) {
          context.read<BookSourceProvider>().setSearchQuery(value);
          setState(() => _moonPage = 0);
        },
        onClearSearch: () {
          _searchController.clear();
          context.read<BookSourceProvider>().setSearchQuery('');
          setState(() => _moonPage = 0);
        },
        onClearFilters: _clearMoonFilters,
        onSourceTypeChanged: (value) => setState(() {
          _moonSourceTypeFilter = value;
          _moonPage = 0;
        }),
        onEnabledFilterChanged: (value) {
          context.read<BookSourceProvider>().setFilterEnabled(value);
          setState(() => _moonPage = 0);
        },
        onGroupFilterChanged: (value) {
          context.read<BookSourceProvider>().setFilterGroup(value);
          setState(() => _moonPage = 0);
        },
        onPageChanged: (value) => setState(() => _moonPage = value),
        onPageSizeChanged: (value) => setState(() {
          _moonPageSize = value;
          _moonPage = 0;
        }),
        onMenuAction: _handleMenuAction,
        onSourceAction: _handleSourceAction,
        onToggleEnabled: _toggleEnabled,
        onToggleSelection: _toggleSelection,
        onSelectSource: _selectSourceFromMoon,
        onSelectAll: _selectAllForMoon,
        onDeleteSelected: _deleteSelected,
        onEnableSelected: _enableSelected,
        onEnableAll: (enabled) =>
            context.read<BookSourceProvider>().enableAll(enabled),
        onDisableAll: () => context.read<BookSourceProvider>().enableAll(false),
        onCancelSelection: _cancelMultiSelect,
        onEnterMultiSelect: () => setState(() => _isMultiSelectMode = true),
      );
    }

    final showMainMenuButton =
        widget.showMainMenuButton && widget.onOpenMainMenu != null;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: !showMainMenuButton
            ? null
            : IconButton(
                icon: const Icon(AppIcons.menu),
                tooltip: '主菜单',
                onPressed: widget.onOpenMainMenu,
              ),
        title: _isMultiSelectMode
            ? Text('已选择 ${_selectedUrls.length} 项')
            : const Text('书源管理'),
        actions: [
          if (_isMultiSelectMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all),
              tooltip: '全选',
              onPressed: _selectAll,
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: '删除选中',
              onPressed: _deleteSelected,
            ),
            IconButton(
              icon: const Icon(Icons.check_box),
              tooltip: '启用选中',
              onPressed: _enableSelected,
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: '取消多选',
              onPressed: () => setState(() {
                _isMultiSelectMode = false;
                _selectedUrls.clear();
              }),
            ),
          ] else ...[
            PopupMenuButton<String>(
              tooltip: '更多操作',
              onSelected: _handleMenuAction,
              itemBuilder: (context) => appPopupMenuEntries([
                const PopupMenuItem(value: 'add', child: Text('添加书源')),
                const PopupMenuItem(value: 'import', child: Text('导入书源')),
                const PopupMenuItem(value: 'export_all', child: Text('导出全部')),
                const PopupMenuItem(value: 'enable_all', child: Text('全部启用')),
                const PopupMenuItem(value: 'disable_all', child: Text('全部禁用')),
                const PopupMenuItem(value: 'multi_select', child: Text('多选模式')),
              ]),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          OpticalBusinessPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [_buildSearchBar(), _buildFilterBar()],
            ),
          ),
          Expanded(
            child: OpticalBusinessPanel(
              margin: const EdgeInsets.all(8),
              child: _buildSourceList(),
            ),
          ),
        ],
      ),
    );
  }

  void _clearMoonFilters() {
    _searchController.clear();
    final provider = context.read<BookSourceProvider>();
    provider
      ..setSearchQuery('')
      ..setFilterEnabled(null)
      ..setFilterGroup(null);
    setState(() {
      _moonSourceTypeFilter = null;
      _moonPage = 0;
    });
  }

  void _cancelMultiSelect() {
    setState(() {
      _isMultiSelectMode = false;
      _selectedUrls.clear();
    });
  }

  void _selectSourceFromMoon(String url) {
    setState(() {
      if (!_isMultiSelectMode) {
        _isMultiSelectMode = true;
        _selectedUrls.add(url);
      } else if (!_selectedUrls.add(url)) {
        _selectedUrls.remove(url);
        if (_selectedUrls.isEmpty) _isMultiSelectMode = false;
      }
    });
  }

  void _selectAllForMoon() {
    final filter = _moonSourceTypeFilter;
    final sources = context
        .read<BookSourceProvider>()
        .sources
        .where((source) {
          if (filter == null) return true;
          if (filter == -1) {
            return source.bookSourceType < 0 || source.bookSourceType > 3;
          }
          return source.bookSourceType == filter;
        })
        .toList(growable: false);
    setState(() {
      _isMultiSelectMode = true;
      final allSelected =
          sources.isNotEmpty &&
          sources.every(
            (source) => _selectedUrls.contains(source.bookSourceUrl),
          );
      if (allSelected) {
        _selectedUrls.removeAll(sources.map((source) => source.bookSourceUrl));
      } else {
        _selectedUrls.addAll(sources.map((source) => source.bookSourceUrl));
      }
    });
  }

  Widget _buildSearchBar() {
    final optical = OpticalBusiness.active(context);
    final field = TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: '搜索书源...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _searchController.clear();
                  context.read<BookSourceProvider>().setSearchQuery('');
                },
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: optical
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
            : null,
        isDense: optical ? true : null,
      ),
      onChanged: (value) {
        context.read<BookSourceProvider>().setSearchQuery(value);
        setState(() {});
      },
    );
    return OpticalBusinessSearchBar(
      field: field,
      legacy: Padding(padding: const EdgeInsets.all(8.0), child: field),
    );
  }

  Widget _buildFilterBar() {
    return Consumer<BookSourceProvider>(
      builder: (context, provider, child) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              FilterChip(
                label: const Text('全部'),
                selected: provider.filterEnabled == null,
                onSelected: (_) => provider.setFilterEnabled(null),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('已启用'),
                selected: provider.filterEnabled == true,
                onSelected: (_) => provider.setFilterEnabled(true),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('已禁用'),
                selected: provider.filterEnabled == false,
                onSelected: (_) => provider.setFilterEnabled(false),
              ),
              const SizedBox(width: 16),
              ...provider.getGroups().map(
                (group) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(group),
                    selected: provider.filterGroup == group,
                    onSelected: (_) => provider.setFilterGroup(
                      provider.filterGroup == group ? null : group,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSourceList() {
    return Consumer<BookSourceProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.sources.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.library_books,
                  size: 64,
                  color: OpticalBusiness.muted(context, Colors.grey),
                ),
                const SizedBox(height: 16),
                Text(
                  '暂无书源',
                  style: TextStyle(
                    color: OpticalBusiness.muted(context, Colors.grey),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _handleMenuAction('import'),
                  child: const Text('导入书源'),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: provider.sources.length,
          itemBuilder: (context, index) {
            final source = provider.sources[index];
            return _buildSourceItem(source);
          },
        );
      },
    );
  }

  Widget _buildSourceItem(BookSource source) {
    final isSelected = _selectedUrls.contains(source.bookSourceUrl);
    final sourceName = TextSanitizer.wellFormedUtf16(source.bookSourceName);
    final sourceUrl = TextSanitizer.wellFormedUtf16(source.bookSourceUrl);
    final sourceGroup = TextSanitizer.wellFormedUtf16OrNull(
      source.bookSourceGroup,
    );

    return ListTile(
      leading: _isMultiSelectMode
          ? Checkbox(
              value: isSelected,
              onChanged: (value) => _toggleSelection(source.bookSourceUrl),
            )
          : CircleAvatar(
              backgroundColor: source.enabled
                  ? OpticalBusiness.accent(context, Colors.green)
                  : OpticalBusiness.muted(context, Colors.grey),
              child: Text(
                sourceName.isNotEmpty
                    ? String.fromCharCodes([sourceName.runes.first])
                    : '?',
                style: TextStyle(
                  color: OpticalBusiness.onAccent(context, Colors.white),
                ),
              ),
            ),
      title: Text(sourceName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sourceUrl,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          if (sourceGroup != null && sourceGroup.isNotEmpty)
            Text(
              sourceGroup,
              style: TextStyle(
                fontSize: 11,
                color: OpticalBusiness.muted(context, Colors.grey[600]!),
              ),
            ),
        ],
      ),
      trailing: _isMultiSelectMode
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: source.enabled,
                  onChanged: (value) => _toggleEnabled(source, value),
                ),
                PopupMenuButton<String>(
                  tooltip: '更多操作',
                  onSelected: (action) => _handleSourceAction(action, source),
                  itemBuilder: (context) => appPopupMenuEntries([
                    const PopupMenuItem(value: 'edit', child: Text('编辑')),
                    if (source.loginUrl != null && source.loginUrl!.isNotEmpty)
                      const PopupMenuItem(value: 'login', child: Text('登录')),
                    const PopupMenuItem(value: 'export', child: Text('导出')),
                    const PopupMenuItem(value: 'delete', child: Text('删除')),
                  ]),
                ),
              ],
            ),
      onTap: _isMultiSelectMode
          ? () => _toggleSelection(source.bookSourceUrl)
          : () => _editSource(source),
      onLongPress: () {
        if (!_isMultiSelectMode) {
          setState(() {
            _isMultiSelectMode = true;
            _selectedUrls.add(source.bookSourceUrl);
          });
        }
      },
    );
  }

  void _toggleSelection(String url) {
    setState(() {
      if (_selectedUrls.contains(url)) {
        _selectedUrls.remove(url);
        if (_selectedUrls.isEmpty) {
          _isMultiSelectMode = false;
        }
      } else {
        _selectedUrls.add(url);
      }
    });
  }

  void _selectAll() {
    final provider = context.read<BookSourceProvider>();
    setState(() {
      if (_selectedUrls.length == provider.sources.length) {
        _selectedUrls.clear();
      } else {
        _selectedUrls.addAll(provider.sources.map((s) => s.bookSourceUrl));
      }
    });
  }

  void _toggleEnabled(BookSource source, bool enabled) {
    context.read<BookSourceProvider>().toggleEnabled(
      source.bookSourceUrl,
      enabled,
    );
  }

  Future<void> _editSource(BookSource source) async {
    await Navigator.push(
      context,
      _sourceEditRoute(source: source),
    );
    if (!mounted) return;
    context.read<BookSourceProvider>().loadSources();
  }

  Route<void> _sourceEditRoute({BookSource? source}) {
    final page = OpticalBusinessPage(
      backdrop: true,
      child: BookSourceEditPage(source: source),
    );
    if (MoonThemeTokens.maybeOf(context) != null) {
      // The default Windows zoom transition paints a ColorScheme.surface scrim
      // over transparent pages. Keep the shared scene stable when opening the
      // editor instead of flashing that extra dark layer.
      return PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => page,
      );
    }
    return MaterialPageRoute<void>(builder: (_) => page);
  }

  void _loginSource(BookSource source) {
    final db = context.read<AppDatabase>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookSourceLoginPage(
          source: source,
          cookieDao: CookieDao(db),
          cacheDao: CacheDao(db),
        ),
      ),
    );
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'add':
        _addSource();
        break;
      case 'import':
        _importSources();
        break;
      case 'export_all':
        _exportSources();
        break;
      case 'enable_all':
        context.read<BookSourceProvider>().enableAll(true);
        break;
      case 'disable_all':
        context.read<BookSourceProvider>().enableAll(false);
        break;
      case 'multi_select':
        setState(() => _isMultiSelectMode = true);
        break;
    }
  }

  void _handleSourceAction(String action, BookSource source) {
    switch (action) {
      case 'edit':
        _editSource(source);
        break;
      case 'login':
        _loginSource(source);
        break;
      case 'export':
        _exportSingleSource(source);
        break;
      case 'delete':
        _deleteSource(source);
        break;
    }
  }

  Future<void> _addSource() async {
    await Navigator.push<void>(context, _sourceEditRoute());
    if (!mounted) return;
    context.read<BookSourceProvider>().loadSources();
  }

  void _importSources() {
    final controller = TextEditingController();
    var isUrlMode = false;
    var selectedFileName = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('导入书源'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ChoiceChip(
                    label: const Text(
                      '粘贴 JSON',
                      style: TextStyle(fontSize: 12),
                    ),
                    selected: !isUrlMode,
                    onSelected: (_) => setDialogState(() => isUrlMode = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('网络导入', style: TextStyle(fontSize: 12)),
                    selected: isUrlMode,
                    onSelected: (_) => setDialogState(() => isUrlMode = true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: isUrlMode ? 2 : 10,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: isUrlMode
                      ? 'https://example.com/booksource.json\n或 yuedu://booksource/importonline?src=...'
                      : '[{"bookSourceUrl": "...", "bookSourceName": "..."}]',
                ),
              ),
              if (selectedFileName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '已选择：$selectedFileName',
                      style: Theme.of(ctx).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                final jsonStr = await _pickBookSourceJsonFile();
                if (jsonStr == null || !ctx.mounted) return;
                controller.text = jsonStr.content;
                setDialogState(() {
                  isUrlMode = false;
                  selectedFileName = jsonStr.name;
                });
              },
              icon: const Icon(AppIcons.fileImport),
              label: const Text('选择 JSON 文件'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                final input = controller.text.trim();
                if (input.isEmpty) return;
                final jsonStr = isUrlMode
                    ? await _fetchJsonFromUrl(ctx, input)
                    : input;
                if (jsonStr.isEmpty || !mounted || !ctx.mounted) return;
                await _importJsonString(jsonStr, ctx);
              },
              child: const Text('导入'),
            ),
          ],
        ),
      ),
    );
  }

  Future<({String name, String content})?> _pickBookSourceJsonFile() async {
    try {
      // file_picker 12 起 withData 已废弃，改用 readAsBytes() 按需读取。
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (file == null) return null;

      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      return (
        name: file.name,
        content: content.replaceFirst(RegExp(r'^\uFEFF'), ''),
      );
    } catch (e, stackTrace) {
      LogHelper.error('读取书源 JSON 文件失败', error: e, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('读取 JSON 文件失败：$e')));
      }
      return null;
    }
  }

  Future<void> _importJsonString(
    String jsonStr,
    BuildContext dialogContext,
  ) async {
    try {
      final count = await context.read<BookSourceProvider>().importFromJson(
        jsonStr,
      );
      if (!mounted) return;
      if (dialogContext.mounted) Navigator.of(dialogContext).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('成功导入 $count 个书源')));
    } catch (e, stackTrace) {
      LogHelper.error('导入书源 JSON 失败', error: e, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入失败：$e')));
      }
    }
  }

  Future<String> _fetchJsonFromUrl(BuildContext context, String url) async {
    try {
      final importUrl = SourceImportLinkResolver.resolveBookSourceUrl(url);
      if (importUrl == null || importUrl.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('无法解析导入链接')));
        }
        return '';
      }

      final dio = Dio();
      final response = await dio.get(importUrl);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is String) return data;
        return jsonEncode(data);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载失败: HTTP ${response.statusCode}')),
        );
      }
      return '';
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('下载失败: $e')));
      }
      return '';
    }
  }

  void _exportSources() async {
    final provider = context.read<BookSourceProvider>();
    final json = provider.exportToJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出书源'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('共 ${provider.sources.length} 个书源'),
            const SizedBox(height: 8),
            const Text('JSON 已复制到剪贴板'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _exportSingleSource(BookSource source) async {
    final json = context.read<BookSourceProvider>().exportToJson(
      urls: [source.bookSourceUrl],
    );
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出书源'),
        content: Text('已复制 "${source.bookSourceName}" 的 JSON'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _deleteSource(BookSource source) async {
    // 查询受影响的书籍数量
    final db = context.read<AppDatabase>();
    final rows = await db
        .customSelect(
          'SELECT COUNT(*) as cnt FROM books WHERE origin = ?',
          variables: [Variable.withString(source.bookSourceUrl)],
        )
        .get();
    final bookCount = rows.first.read<int>('cnt');

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书源'),
        content: Text(
          bookCount > 0
              ? '确定删除 "${source.bookSourceName}"？\n\n该书源下有 $bookCount 本书籍，删除后这些书将无法获取在线内容。'
              : '确定删除 "${source.bookSourceName}"？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<BookSourceProvider>().deleteSource(
                source.bookSourceUrl,
              );
            },
            child: Text(
              '删除',
              style: TextStyle(
                color: OpticalBusiness.danger(context, Colors.red),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _deleteSelected() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书源'),
        content: Text('确定删除选中的 ${_selectedUrls.length} 个书源？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await context.read<BookSourceProvider>().deleteSelected(
                _selectedUrls.toList(),
              );
              if (!mounted) return;
              setState(() {
                _selectedUrls.clear();
                _isMultiSelectMode = false;
              });
            },
            child: Text(
              '删除',
              style: TextStyle(
                color: OpticalBusiness.danger(context, Colors.red),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _enableSelected() async {
    final provider = context.read<BookSourceProvider>();
    await Future.wait(
      _selectedUrls.map((url) => provider.toggleEnabled(url, true)),
    );
    if (!mounted) return;
    setState(() {
      _selectedUrls.clear();
      _isMultiSelectMode = false;
    });
  }
}
