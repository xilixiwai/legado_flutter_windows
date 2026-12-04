import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' hide Column;
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../providers/book_source_provider.dart';
import '../../model/book_url_migration_service.dart';
import '../../model/web_book.dart';
import '../../utils/logger.dart';

/// 批量换源页面
class BatchSourceChangePage extends StatefulWidget {
  const BatchSourceChangePage({super.key});

  @override
  State<BatchSourceChangePage> createState() => _BatchSourceChangePageState();
}

class _BatchSourceChangePageState extends State<BatchSourceChangePage> {
  List<Book> _allBooks = [];
  Map<String, List<Book>> _booksBySource = {};
  final Set<String> _selectedBookUrls = {};
  String? _targetSourceUrl;
  bool _replaceDomainOnly = false;
  bool _loading = true;
  bool _migrating = false;
  bool _cancelled = false;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBooks();
    });
  }

  @override
  void dispose() {
    _cancelled = true; // 页面销毁时中断换源
    super.dispose();
  }

  Future<void> _loadBooks() async {
    setState(() => _loading = true);
    final db = context.read<AppDatabase>();
    final rows = await db
        .customSelect(
          'SELECT book_url, toc_url, origin, origin_name, name, author FROM books WHERE origin != ? AND origin != ? ORDER BY origin, name',
          variables: [
            Variable.withString(AppConstants.localOrigin),
            Variable.withString(AppConstants.localBookOrigin),
          ],
        )
        .get();

    _allBooks = rows
        .map(
          (r) => Book(
            bookUrl: r.read<String>('book_url'),
            tocUrl: r.read<String?>('toc_url') ?? '',
            origin: r.read<String>('origin'),
            originName: r.read<String?>('origin_name') ?? '',
            name: r.read<String?>('name') ?? '',
            author: r.read<String?>('author') ?? '',
          ),
        )
        .toList();

    // 按源分组
    _booksBySource = {};
    for (final book in _allBooks) {
      _booksBySource.putIfAbsent(book.origin, () => []).add(book);
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final sources = context.watch<BookSourceProvider>().sources;

    return Scaffold(
      appBar: AppBar(
        title: const Text('批量换源'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_selectedBookUrls.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  '已选 ${_selectedBookUrls.length}',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _allBooks.isEmpty
          ? Center(
              child: Text(
                '没有在线书籍',
                style: TextStyle(
                  color:
                      (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey),
                ),
              ),
            )
          : Column(
              children: [
                // 目标源选择
                _buildTargetSourcePicker(sources),
                _buildMigrationModePicker(),
                // 状态信息
                if (_statusMessage.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: Colors.blue[50],
                    child: Text(
                      _statusMessage,
                      style: TextStyle(fontSize: 12, color: Colors.blue[700]),
                    ),
                  ),
                // 书籍列表
                Expanded(child: _buildBookList()),
                // 操作按钮
                _buildActionButtons(),
              ],
            ),
    );
  }

  Widget _buildTargetSourcePicker(List<BookSource> sources) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: (MoonThemeTokens.maybeOf(context)?.panel ?? Colors.grey[50]),
      child: Row(
        children: [
          const Text('目标书源: ', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              value: _targetSourceUrl,
              isExpanded: true,
              hint: const Text('选择目标书源'),
              items: sources
                  .map(
                    (s) => AppDropdownMenuItem(
                      value: s.bookSourceUrl,
                      child: Text(
                        s.bookSourceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _targetSourceUrl = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMigrationModePicker() {
    return SwitchListTile.adaptive(
      title: const Text('仅替换主域名，不搜索'),
      subtitle: const Text('保留书籍 URL 的路径、参数和锚点，仅替换所属书源与主域名'),
      value: _replaceDomainOnly,
      onChanged: _migrating
          ? null
          : (value) => setState(() => _replaceDomainOnly = value),
    );
  }

  Widget _buildBookList() {
    return ListView(
      children: _booksBySource.entries.map((entry) {
        final sourceUrl = entry.key;
        final books = entry.value;
        final allSelected = books.every(
          (b) => _selectedBookUrls.contains(b.bookUrl),
        );

        return ExpansionTile(
          initiallyExpanded: true,
          leading: Checkbox(
            value: allSelected,
            tristate: true,
            onChanged: (_) {
              setState(() {
                if (allSelected) {
                  for (final b in books) {
                    _selectedBookUrls.remove(b.bookUrl);
                  }
                } else {
                  for (final b in books) {
                    _selectedBookUrls.add(b.bookUrl);
                  }
                }
              });
            },
          ),
          title: Text(
            books.first.originName.isNotEmpty
                ? books.first.originName
                : sourceUrl,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          subtitle: Text(
            '${books.length} 本书',
            style: TextStyle(
              fontSize: 12,
              color:
                  (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[500]),
            ),
          ),
          children: books
              .map(
                (book) => ListTile(
                  dense: true,
                  leading: Checkbox(
                    value: _selectedBookUrls.contains(book.bookUrl),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedBookUrls.add(book.bookUrl);
                        } else {
                          _selectedBookUrls.remove(book.bookUrl);
                        }
                      });
                    },
                  ),
                  title: Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    book.author,
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          (MoonThemeTokens.maybeOf(context)?.muted ??
                          Colors.grey[500]),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      }).toList(),
    );
  }

  Widget _buildActionButtons() {
    if (_migrating) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.stop, color: Colors.red),
              label: const Text('停止换源', style: TextStyle(color: Colors.red)),
              onPressed: () => setState(() => _cancelled = true),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    if (_selectedBookUrls.length == _allBooks.length) {
                      _selectedBookUrls.clear();
                    } else {
                      _selectedBookUrls.addAll(_allBooks.map((b) => b.bookUrl));
                    }
                  });
                },
                child: Text(
                  _selectedBookUrls.length == _allBooks.length ? '取消全选' : '全选',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed:
                    _selectedBookUrls.isEmpty ||
                        _targetSourceUrl == null ||
                        _migrating
                    ? null
                    : _startMigration,
                child: _migrating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_replaceDomainOnly ? '替换主域名' : '批量换源'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startMigration() async {
    final targetSourceUrl = _targetSourceUrl!;
    final sources = context.read<BookSourceProvider>().sources;
    final targetSource = sources
        .where((s) => s.bookSourceUrl == targetSourceUrl)
        .firstOrNull;
    if (targetSource == null) return;

    setState(() {
      _migrating = true;
      _cancelled = false;
      _statusMessage = _replaceDomainOnly ? '开始替换主域名...' : '开始换源...';
    });

    final selectedBooks = _allBooks
        .where((b) => _selectedBookUrls.contains(b.bookUrl))
        .toList();
    var successCount = 0;
    var failCount = 0;

    for (var i = 0; i < selectedBooks.length; i++) {
      if (_cancelled || !mounted) break;

      final book = selectedBooks[i];
      if (mounted) {
        setState(() {
          _statusMessage = _replaceDomainOnly
              ? '正在替换 (${i + 1}/${selectedBooks.length}): ${book.name}'
              : '正在匹配 (${i + 1}/${selectedBooks.length}): ${book.name}';
        });
      }

      try {
        final db = context.read<AppDatabase>();
        if (_replaceDomainOnly) {
          await BookUrlMigrationService.migrateDomain(
            database: db,
            book: book,
            targetSource: targetSource,
          );
          successCount++;
          LogHelper.info(
            '[换源] 主域名替换成功: ${book.name} -> ${targetSource.bookSourceName}',
          );
          continue;
        }

        // 在目标源搜索同名同作者的书（网络异常时重试 1 次）
        List<dynamic> searchResults = [];
        var retryCount = 0;
        while (retryCount <= 1) {
          if (_cancelled || !mounted) break;
          try {
            searchResults = await WebBook.searchBook(
              source: targetSource,
              keyword: '${book.name} ${book.author}',
              page: 1,
            );
            break; // 成功则跳出重试循环
          } catch (e) {
            if (retryCount >= 1) rethrow; // 已重试过，抛出异常
            retryCount++;
            LogHelper.warning('[换源] 请求失败，2秒后重试: ${book.name}', error: e);
            if (mounted) {
              setState(
                () => _statusMessage =
                    '请求失败，重试中 (${i + 1}/${selectedBooks.length}): ${book.name}',
              );
            }
            await Future.delayed(const Duration(seconds: 2));
          }
        }
        if (_cancelled || !mounted) break;

        // 精确匹配：书名+作者
        final match = searchResults
            .where(
              (r) =>
                  _normalize(r.name) == _normalize(book.name) &&
                  _normalize(r.author) == _normalize(book.author),
            )
            .firstOrNull;

        // 模糊匹配：仅书名
        final fuzzyMatch =
            match ??
            searchResults
                .where((r) => _normalize(r.name) == _normalize(book.name))
                .firstOrNull;

        if (fuzzyMatch != null) {
          // 更新书籍的源信息
          await BookUrlMigrationService.migrateBook(
            database: db,
            book: book,
            targetSource: targetSource,
            newBookUrl: fuzzyMatch.bookUrl,
            newTocUrl: fuzzyMatch.tocUrl.toString(),
          );
          successCount++;
          LogHelper.info(
            '[换源] 成功: ${book.name} -> ${targetSource.bookSourceName}',
          );
        } else {
          failCount++;
          LogHelper.warning('[换源] 未匹配: ${book.name}');
        }
      } catch (e) {
        failCount++;
        LogHelper.error('[换源] 失败: ${book.name}', error: e);
      }
    }

    if (!mounted) return;
    setState(() {
      _migrating = false;
      _statusMessage = _cancelled
          ? '已停止: 成功 $successCount, 失败 $failCount, 剩余未处理'
          : '换源完成: 成功 $successCount, 失败 $failCount';
      _selectedBookUrls.clear();
    });

    // 重新加载
    if (mounted) await _loadBooks();
  }

  String _normalize(String s) {
    return s
        .replaceAll(RegExp(r'[\s\u3000]'), '')
        .replaceAll(RegExp(r'[·・\-_—《》「」『』【】\(\)（）]'), '')
        .toLowerCase();
  }
}
