import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import '../theme/moon_theme.dart';
import 'package:provider/provider.dart';
import '../../analyzer/source_js_library.dart';
import '../../data/entities/book_source.dart' as entities;
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../providers/search_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../model/explore_url_item.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';
import '../source/book_source_login_page.dart';
import 'search_result_page.dart';
import 'explore_page.dart';

class OnlineBookSearchPage extends StatelessWidget {
  final String initialKeyword;

  const OnlineBookSearchPage({super.key, required this.initialKeyword});

  @override
  Widget build(BuildContext context) {
    final database = context.read<AppDatabase>();
    return BusinessVisual.page(
      backdrop: true,
      child: ChangeNotifierProvider(
        create: (_) => SearchProvider(database),
        child: SearchPage(initialKeyword: initialKeyword, standalone: true),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  final String initialKeyword;
  final bool standalone;

  const SearchPage({
    super.key,
    this.initialKeyword = '',
    this.standalone = false,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _searchController;
  final _focusNode = FocusNode();
  String? _expandedSourceUrl; // 当前展开的书源 URL
  final _libraryExploreItems =
      <String, ({String signature, List<ExploreUrlItem> items})>{};
  final _loadingLibraryExplore = <String>{};
  final Map<String, bool> _toggleValues = <String, bool>{};
  final Map<String, String> _selectValues = <String, String>{};

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialKeyword);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final initialKeyword = widget.initialKeyword.trim();
      if (initialKeyword.isNotEmpty) {
        _performSearch(initialKeyword);
      } else {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Consumer<SearchProvider>(
      builder: (context, provider, child) {
        // 有搜索结果时显示结果页
        if (provider.currentKeyword.isNotEmpty || provider.isSearching) {
          if (provider.isSearching && provider.searchResults.isEmpty) {
            return Center(
              child: BusinessVisual.panel(
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('搜索中...'),
                  ],
                ),
              ),
            );
          }

          return SearchResultPage(
            results: provider.searchResults,
            isLoading: provider.isSearching,
            hasMore: provider.hasMore,
            errorMessage: provider.errorMessage,
            onLoadMore: _loadMore,
            onBack: widget.standalone
                ? null
                : () {
                    provider.clearResults();
                    _searchController.clear();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _focusNode.requestFocus();
                    });
                  },
          );
        }

        // 搜索空闲时显示发现内容
        return _buildDiscoveryView(provider);
      },
    );

    if (!widget.standalone) return content;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回详情页',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('在线搜索'),
      ),
      body: content,
    );
  }

  void _loginSource(dynamic source) {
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

  void _performSearch(String keyword) {
    final normalizedKeyword = keyword.trim();
    if (normalizedKeyword.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('请先输入搜索关键词')));
      _focusNode.requestFocus();
      return;
    }

    final sourceProvider = context.read<BookSourceProvider>();
    final searchProvider = context.read<SearchProvider>();

    final allSources = sourceProvider.sources;
    final enabledSources = allSources.where((s) => s.enabled).toList();

    Logger.info(
      '搜索开始: keyword=$normalizedKeyword, 总书源=${allSources.length}, 启用=${enabledSources.length}',
      tag: 'Search',
    );

    if (enabledSources.isEmpty) {
      Logger.warning('没有启用的书源 (总书源=${allSources.length})', tag: 'Search');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有启用的书源')));
      return;
    }

    // 检查有 searchUrl 的书源数量
    final withSearchUrl = enabledSources
        .where((s) => s.searchUrl != null && s.searchUrl!.isNotEmpty)
        .toList();
    Logger.module(
      'network',
      '有searchUrl的书源=${withSearchUrl.length}',
      tag: 'Network',
    );

    searchProvider.search(sources: enabledSources, keyword: normalizedKeyword);

    _focusNode.unfocus();
  }

  void _loadMore() {
    final sourceProvider = context.read<BookSourceProvider>();
    final searchProvider = context.read<SearchProvider>();

    final enabledSources = sourceProvider.sources
        .where((s) => s.enabled)
        .toList();

    searchProvider.loadMore(sources: enabledSources);
  }

  void _clearHistory(SearchProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空搜索历史'),
        content: const Text('确定清空所有搜索历史？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              provider.clearHistory();
            },
            child: const Text('清空'),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoverySearch(SearchProvider provider) {
    final clear = IconButton(
      icon: const Icon(Icons.clear),
      onPressed: () {
        _searchController.clear();
        provider.clearResults();
        _focusNode.requestFocus();
      },
    );
    final search = FilledButton(
      onPressed: () => _performSearch(_searchController.text),
      child: const Text('搜索'),
    );
    final field = TextField(
      controller: _searchController,
      focusNode: _focusNode,
      decoration: InputDecoration(
        hintText: '输入关键词搜索书源...',
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: clear,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        isDense: true,
      ),
      onSubmitted: (value) => _performSearch(value),
    );
    return BusinessVisual.panel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(
          children: [
            Expanded(child: field),
            const SizedBox(width: 8),
            search,
          ],
        ),
      ),
    );
  }

  Widget _buildDiscoveryView(SearchProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 搜索框
        _buildDiscoverySearch(provider),

        // 搜索历史
        if (provider.searchHistory.isNotEmpty) ...[
          BusinessVisual.panel(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '搜索历史',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _clearHistory(provider),
                        child: const Text('清空'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: provider.searchHistory.map((keyword) {
                      return InputChip(
                        label: Text(keyword),
                        onPressed: () {
                          _searchController.text = keyword;
                          _performSearch(keyword);
                        },
                        onDeleted: () => provider.deleteHistoryItem(keyword),
                        deleteButtonTooltipMessage: '删除',
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],

        // 书源发现：列出启用的书源
        BusinessVisual.panel(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Icon(Icons.explore, size: 20),
                const SizedBox(width: 8),
                const Text(
                  '书源发现',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _performSearch(_searchController.text),
                  child: const Text('搜索全部书源'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Consumer<BookSourceProvider>(
            builder: (context, sourceProvider, child) {
              final sources = sourceProvider.sources
                  .where(
                    (s) =>
                        s.enabled &&
                        s.enabledExplore &&
                        s.exploreUrl != null &&
                        s.exploreUrl!.isNotEmpty,
                  )
                  .toList();
              if (sources.isEmpty) {
                return Center(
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
                            color: BusinessVisual.muted(context, Colors.grey),
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '请添加或启用支持发现的书源',
                          style: TextStyle(
                            color: BusinessVisual.muted(
                              context,
                              Colors.grey[500]!,
                            ),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              // 按书源分组
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: sources.length,
                itemBuilder: (context, index) {
                  final source = sources[index];
                  final isExpanded = _expandedSourceUrl == source.bookSourceUrl;
                  final sourceName = TextSanitizer.displayText(
                    source.bookSourceName,
                  );
                  final sourceGroup = TextSanitizer.displayText(
                    source.bookSourceGroup,
                  );
                  final hasLibrary = source.jsLib?.trim().isNotEmpty == true;
                  final cachedExplore =
                      _libraryExploreItems[source.bookSourceUrl];
                  final exploreItems = hasLibrary
                      ? (cachedExplore?.signature == _exploreSignature(source)
                            ? cachedExplore!.items
                            : const <ExploreUrlItem>[])
                      : ExploreUrlItem.parse(
                          source.exploreUrl,
                          source.bookSourceUrl,
                        );
                  final hasCategories = exploreItems.any(
                    (item) => !item.isHeader,
                  );

                  return BusinessVisual.card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: BusinessVisual.wash(
                              context,
                              Colors.blue[100]!,
                            ),
                            child: Text(
                              sourceName.isNotEmpty
                                  ? String.fromCharCode(sourceName.runes.first)
                                  : '?',
                              style: TextStyle(
                                color: BusinessVisual.accent(
                                  context,
                                  Colors.blue[700]!,
                                ),
                              ),
                            ),
                          ),
                          title: Text(
                            sourceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: sourceGroup.isNotEmpty
                              ? Text(
                                  sourceGroup,
                                  style: const TextStyle(fontSize: 12),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 登录按钮（有 loginUrl 时显示）
                              if (source.loginUrl != null &&
                                  source.loginUrl!.isNotEmpty)
                                IconButton(
                                  icon: Icon(
                                    Icons.login,
                                    size: 18,
                                    color: BusinessVisual.muted(
                                      context,
                                      Colors.grey[600]!,
                                    ),
                                  ),
                                  tooltip: '登录',
                                  onPressed: () => _loginSource(source),
                                ),
                              if (_loadingLibraryExplore.contains(
                                source.bookSourceUrl,
                              ))
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                Icon(
                                  isExpanded
                                      ? Icons.expand_less
                                      : Icons.chevron_right,
                                  color: BusinessVisual.muted(
                                    context,
                                    Colors.grey,
                                  ),
                                ),
                            ],
                          ),
                          onTap: () => _openExploreSource(
                            source,
                            isExpanded && hasCategories,
                            exploreItems,
                          ),
                        ),
                        // 展开的分类按钮
                        if (isExpanded && hasCategories)
                          _buildExploreCategories(source, exploreItems),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  String _exploreSignature(entities.BookSource source) =>
      '${source.jsLib}\u0000${source.exploreUrl}';

  Future<void> _openExploreSource(
    entities.BookSource source,
    bool isExpanded,
    List<ExploreUrlItem> items,
  ) async {
    final key = source.bookSourceUrl;
    if (_loadingLibraryExplore.contains(key)) return;
    if (!isExpanded && source.jsLib?.trim().isNotEmpty == true) {
      final signature = _exploreSignature(source);
      setState(() => _loadingLibraryExplore.add(key));
      try {
        items = await SourceJsLibrary.run(
          sourceKey: key,
          jsLib: source.jsLib,
          action: () => ExploreUrlItem.parse(
            source.exploreUrl,
            key,
            sourceInfo: source.toJson(),
          ),
        );
        if (!mounted) return;
        final stillCurrent = context.read<BookSourceProvider>().allSources.any(
          (current) =>
              current.bookSourceUrl == key &&
              _exploreSignature(current) == signature,
        );
        if (!stillCurrent) return;
        _libraryExploreItems[key] = (signature: signature, items: items);
        if (_libraryExploreItems.length > 16) {
          _libraryExploreItems.remove(_libraryExploreItems.keys.first);
        }
      } catch (error) {
        if (!mounted) return;
        LogHelper.warning('[发现] 书源共享脚本库加载失败', error: error);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('书源脚本库加载失败，请重试或检查书源')));
        return;
      } finally {
        if (mounted) setState(() => _loadingLibraryExplore.remove(key));
      }
    }
    if (!mounted) return;
    if (items.any((item) => !item.isHeader)) {
      setState(() => _expandedSourceUrl = isExpanded ? null : key);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => BusinessVisual.page(
            backdrop: true,
            child: ExplorePage(source: source),
          ),
        ),
      );
    }
  }

  Widget _buildExploreCategories(dynamic source, List<ExploreUrlItem> items) {
    // 按标题分组
    final groups = <List<ExploreUrlItem>>[];
    var current = <ExploreUrlItem>[];
    for (final item in items) {
      if (item.isHeader) {
        if (current.isNotEmpty) groups.add(current);
        current = [item];
      } else {
        current.add(item);
      }
    }
    if (current.isNotEmpty) groups.add(current);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: groups.map((group) {
          final header = group.firstWhere(
            (i) => i.isHeader,
            orElse: () => group.first,
          );
          final buttons = group.where((i) => !i.isHeader).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题独占一行
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  header.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: BusinessVisual.muted(context, Colors.grey[700]!),
                  ),
                ),
              ),
              // 按钮换行排列
              if (buttons.isNotEmpty)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 400;
                    return Wrap(
                      spacing: isNarrow ? 6 : 8,
                      runSpacing: isNarrow ? 4 : 6,
                      children: buttons.map((item) {
                        return _buildExploreItemControl(
                          source,
                          item,
                          constraints.maxWidth,
                          isNarrow,
                        );
                      }).toList(),
                    );
                  },
                ),
            ],
          );
        }).toList(),
      ),
    );
  }

  String _exploreItemKey(dynamic source, ExploreUrlItem item) {
    return '${source.bookSourceUrl}\u0000${item.type.name}\u0000${item.title}\u0000${item.url}';
  }

  void _openExploreItem(
    dynamic source,
    ExploreUrlItem item, {
    String? targetUrl,
  }) {
    final url = (targetUrl ?? item.url).trim();
    if (url.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BusinessVisual.page(
          backdrop: true,
          child: ExplorePage(
            source: source,
            title: item.title,
            exploreUrl: url,
          ),
        ),
      ),
    );
  }

  Widget _buildExploreItemControl(
    dynamic source,
    ExploreUrlItem item,
    double maxWidth,
    bool isNarrow,
  ) {
    final key = _exploreItemKey(source, item);
    final textStyle = TextStyle(fontSize: isNarrow ? 11 : 12);

    if (item.isToggle) {
      final selected = _toggleValues[key] ?? item.toggleValue ?? false;
      return FilterChip(
        label: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth * 0.4),
          child: Text(
            item.title,
            style: textStyle,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        selected: selected,
        showCheckmark: true,
        labelPadding: EdgeInsets.symmetric(
          horizontal: isNarrow ? 6 : 10,
          vertical: 0,
        ),
        visualDensity: isNarrow
            ? VisualDensity.compact
            : VisualDensity.standard,
        selectedColor: BusinessVisual.wash(context, Colors.blue[100]!),
        backgroundColor: BusinessVisual.wash(context, Colors.blue[50]!),
        onSelected: (value) {
          setState(() => _toggleValues[key] = value);
          _openExploreItem(source, item);
        },
      );
    }

    if (item.isSelect && item.options.isNotEmpty) {
      final options = <ExploreUrlOption>[];
      final seenValues = <String>{};
      for (final option in item.options) {
        final value = option.value.isEmpty ? option.label : option.value;
        if (value.isNotEmpty && seenValues.add(value)) {
          options.add(
            option.value == value
                ? option
                : ExploreUrlOption(
                    label: option.label,
                    value: value,
                    url: option.url,
                    selected: option.selected,
                  ),
          );
        }
      }
      if (options.isNotEmpty) {
        final requestedValue = _selectValues[key] ?? item.selectedValue;
        final selectedValue =
            options.any((option) => option.value == requestedValue)
            ? requestedValue
            : options.first.value;
        final width = maxWidth < 220 ? maxWidth : 220.0;
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: item.title,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 2,
              ),
              border: const OutlineInputBorder(),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedValue,
                isDense: true,
                isExpanded: true,
                items: [
                  for (final option in options)
                    AppDropdownMenuItem<String>(
                      value: option.value,
                      child: Text(
                        option.label,
                        style: textStyle,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  final option = options.firstWhere(
                    (candidate) => candidate.value == value,
                  );
                  setState(() => _selectValues[key] = value);
                  _openExploreItem(
                    source,
                    item,
                    targetUrl: option.url.isNotEmpty ? option.url : item.url,
                  );
                },
              ),
            ),
          ),
        );
      }
    }

    return ActionChip(
      label: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth * 0.4),
        child: Text(
          item.title,
          style: textStyle,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
      ),
      labelPadding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 6 : 10,
        vertical: 0,
      ),
      visualDensity: isNarrow ? VisualDensity.compact : VisualDensity.standard,
      backgroundColor: BusinessVisual.wash(context, Colors.blue[50]!),
      onPressed: () => _openExploreItem(source, item),
    );
  }
}
