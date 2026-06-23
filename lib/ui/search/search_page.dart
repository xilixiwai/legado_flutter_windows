import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/dao/cookie_dao.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../providers/search_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../model/explore_url_item.dart';
import '../../utils/logger.dart';
import '../source/book_source_login_page.dart';
import 'search_result_page.dart';
import 'explore_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  String? _expandedSourceUrl; // 当前展开的书源 URL

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SearchProvider>(
      builder: (context, provider, child) {
        // 有搜索结果时显示结果页
        if (provider.searchResults.isNotEmpty || provider.isSearching) {
          if (provider.isSearching && provider.searchResults.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('搜索中...'),
                ],
              ),
            );
          }

          return SearchResultPage(
            results: provider.searchResults,
            isLoading: provider.isSearching,
            onLoadMore: () => _loadMore(),
          );
        }

        // 搜索空闲时显示发现内容
        return _buildDiscoveryView(provider);
      },
    );
  }

  Widget _buildHistoryOrEmpty(SearchProvider provider) {
    if (provider.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(provider.errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _performSearch(_searchController.text),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    return ListView(
      children: [
        if (provider.searchHistory.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '搜索历史',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
        const SizedBox(height: 32),
        const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('输入关键词搜索书籍', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ],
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
        ),
      ),
    );
  }

  void _performSearch(String keyword) {
    if (keyword.trim().isEmpty) return;

    final sourceProvider = context.read<BookSourceProvider>();
    final searchProvider = context.read<SearchProvider>();

    final allSources = sourceProvider.sources;
    final enabledSources = allSources
        .where((s) => s.enabled)
        .toList();

    Logger.info('搜索开始: keyword=$keyword, 总书源=${allSources.length}, 启用=${enabledSources.length}', tag: 'Search');

    if (enabledSources.isEmpty) {
      Logger.warning('没有启用的书源 (总书源=${allSources.length})', tag: 'Search');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没有启用的书源')),
      );
      return;
    }

    // 检查有 searchUrl 的书源数量
    final withSearchUrl = enabledSources.where((s) => s.searchUrl != null && s.searchUrl!.isNotEmpty).toList();
    Logger.module('network', '有searchUrl的书源=${withSearchUrl.length}', tag: 'Network');

    searchProvider.search(
      sources: enabledSources,
      keyword: keyword.trim(),
    );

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

  Widget _buildDiscoveryView(SearchProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 搜索框
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '输入关键词搜索书源...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        provider.clearResults();
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    isDense: true,
                  ),
                  onSubmitted: (value) => _performSearch(value),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _performSearch(_searchController.text),
                child: const Text('搜索'),
              ),
            ],
          ),
        ),

        // 搜索历史
        if (provider.searchHistory.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '搜索历史',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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

        // 书源发现：列出启用的书源
        Padding(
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
                child: const Text('全部书源'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Consumer<BookSourceProvider>(
            builder: (context, sourceProvider, child) {
              final sources = sourceProvider.sources
                  .where((s) => s.enabled && s.enabledExplore && s.exploreUrl != null && s.exploreUrl!.isNotEmpty)
                  .toList();
              if (sources.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.explore_off, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      const Text('暂无发现内容', style: TextStyle(color: Colors.grey, fontSize: 16)),
                      const SizedBox(height: 8),
                      Text(
                        '请添加或启用支持发现的书源',
                        style: TextStyle(color: Colors.grey[500], fontSize: 13),
                      ),
                    ],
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
                  final exploreItems = ExploreUrlItem.parse(source.exploreUrl, source.bookSourceUrl);
                  final hasCategories = exploreItems.any((item) => !item.isHeader);

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.blue[100],
                            child: Text(
                              source.bookSourceName.isNotEmpty
                                  ? source.bookSourceName[0]
                                  : '?',
                              style: TextStyle(color: Colors.blue[700]),
                            ),
                          ),
                          title: Text(
                            source.bookSourceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: source.bookSourceGroup != null
                              ? Text(source.bookSourceGroup!, style: const TextStyle(fontSize: 12))
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 登录按钮（有 loginUrl 时显示）
                              if (source.loginUrl != null && source.loginUrl!.isNotEmpty)
                                IconButton(
                                  icon: Icon(
                                    Icons.login,
                                    size: 18,
                                    color: Colors.grey[600],
                                  ),
                                  tooltip: '登录',
                                  onPressed: () => _loginSource(source),
                                ),
                              Icon(
                                isExpanded ? Icons.expand_less : Icons.chevron_right,
                                color: Colors.grey,
                              ),
                            ],
                          ),
                          onTap: () {
                            if (hasCategories) {
                              setState(() {
                                _expandedSourceUrl = isExpanded ? null : source.bookSourceUrl;
                              });
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ExplorePage(source: source),
                                ),
                              );
                            }
                          },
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
          final header = group.firstWhere((i) => i.isHeader, orElse: () => group.first);
          final buttons = group.where((i) => !i.isHeader).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题独占一行
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  header.title,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey[700]),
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
                        final label = Text(
                          item.title,
                          style: TextStyle(fontSize: isNarrow ? 11 : 12),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        );
                        return ActionChip(
                          label: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.4,
                            ),
                            child: label,
                          ),
                          labelPadding: EdgeInsets.symmetric(
                            horizontal: isNarrow ? 6 : 10,
                            vertical: 0,
                          ),
                          visualDensity: isNarrow
                              ? VisualDensity.compact
                              : VisualDensity.standard,
                          backgroundColor: Colors.blue[50],
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ExplorePage(
                                  source: source,
                                  title: item.title,
                                  exploreUrl: item.url,
                                ),
                              ),
                            );
                          },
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
}
