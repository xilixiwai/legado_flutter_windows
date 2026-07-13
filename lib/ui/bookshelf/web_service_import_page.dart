import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:provider/provider.dart';

import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../model/web_service_import_service.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../utils/logger.dart';

class WebServiceImportPage extends StatefulWidget {
  const WebServiceImportPage({super.key});

  @override
  State<WebServiceImportPage> createState() => _WebServiceImportPageState();
}

class _WebServiceImportPageState extends State<WebServiceImportPage> {
  final _serverController = TextEditingController();
  WebServiceSnapshot? _snapshot;
  Set<String> _selectedSourceUrls = {};
  Set<int> _selectedBookIndexes = {};
  Map<int, String> _sourceOverrides = {};
  bool _loading = false;
  bool _importing = false;
  String? _error;

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = WebServiceImportService(context.read<AppDatabase>());
      final snapshot = await service.fetchSnapshot(_serverController.text);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _selectedSourceUrls = snapshot.sources
            .map((source) => source.bookSourceUrl)
            .toSet();
        _selectedBookIndexes = {
          for (var index = 0; index < snapshot.books.length; index++)
            if (!WebServiceImportService.isLocalBook(snapshot.books[index]))
              index,
        };
        _sourceOverrides = {};
      });
    } catch (e, st) {
      LogHelper.error('读取 Web Service 失败', error: e, stackTrace: st);
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<BookSource> _availableSources(WebServiceSnapshot snapshot) {
    final result = <String, BookSource>{
      for (final source in context.read<BookSourceProvider>().allSources)
        source.bookSourceUrl: source,
    };
    for (final source in snapshot.sources) {
      if (_selectedSourceUrls.contains(source.bookSourceUrl)) {
        result[source.bookSourceUrl] = source;
      }
    }
    return result.values.toList();
  }

  Future<void> _import() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final database = context.read<AppDatabase>();
    setState(() => _importing = true);
    try {
      final sourceProvider = context.read<BookSourceProvider>();
      final bookshelfProvider = context.read<BookshelfProvider>();
      final selectedSources = snapshot.sources
          .where((source) => _selectedSourceUrls.contains(source.bookSourceUrl))
          .toList();
      final selectedBooks = <Book>[
        for (var index = 0; index < snapshot.books.length; index++)
          if (_selectedBookIndexes.contains(index)) snapshot.books[index],
      ];
      final sourceOverrides = <String, String>{
        for (final entry in _sourceOverrides.entries)
          snapshot.books[entry.key].bookUrl: entry.value,
      };

      final sourceCount = await sourceProvider.importSources(selectedSources);
      final service = WebServiceImportService(database);
      final result = await service.importBooks(
        selectedBooks,
        sourceProvider.allSources,
        sourceOverrides: sourceOverrides,
      );
      await bookshelfProvider.refreshBooks();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '书源写入 $sourceCount；书籍新增 ${result.imported}、合并 ${result.merged}、未匹配 ${result.unmatched}',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e, st) {
      LogHelper.error('导入 Web Service 数据失败', error: e, stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Scaffold(
      appBar: AppBar(title: const Text('导入 Web Service 数据')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _serverController,
                    enabled: !_loading && !_importing,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Web Service 地址',
                      hintText: 'http://192.168.5.2:1122',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _loading ? null : _load(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _loading || _importing ? null : _load,
                  tooltip: '读取',
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                ),
              ],
            ),
          ),
          if (snapshot == null)
            const Expanded(child: Center(child: Text('输入地址后读取书源、书架和阅读进度')))
          else
            Expanded(child: _buildSnapshot(snapshot)),
        ],
      ),
      bottomNavigationBar: snapshot == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _importing ? null : _import,
                icon: _importing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download),
                label: Text(
                  _importing
                      ? '正在导入'
                      : '导入 ${_selectedSourceUrls.length} 个书源、${_selectedBookIndexes.length} 本书',
                ),
              ),
            ),
    );
  }

  Widget _buildSnapshot(WebServiceSnapshot snapshot) {
    final sources = _availableSources(snapshot);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            '读取到 ${snapshot.sources.length} 个书源、${snapshot.books.length} 本书；本地文件 ${snapshot.localBookCount} 本将跳过',
          ),
        ),
        if (snapshot.skippedSourceCount > 0 || snapshot.skippedBookCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '忽略无效记录：书源 ${snapshot.skippedSourceCount}，书籍 ${snapshot.skippedBookCount}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const Divider(),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('书源', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        for (final source in snapshot.sources)
          CheckboxListTile(
            value: _selectedSourceUrls.contains(source.bookSourceUrl),
            onChanged: _importing
                ? null
                : (selected) {
                    setState(() {
                      if (selected ?? false) {
                        _selectedSourceUrls.add(source.bookSourceUrl);
                      } else {
                        _selectedSourceUrls.remove(source.bookSourceUrl);
                      }
                    });
                  },
            title: Text(
              source.bookSourceName.isEmpty
                  ? source.bookSourceUrl
                  : source.bookSourceName,
            ),
            subtitle: Text(
              source.bookSourceUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        const Divider(),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('在线书籍', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        for (var index = 0; index < snapshot.books.length; index++)
          _buildBookTile(index, snapshot.books[index], sources),
      ],
    );
  }

  Widget _buildBookTile(int index, Book book, List<BookSource> sources) {
    final local = WebServiceImportService.isLocalBook(book);
    final override = _sourceOverrides[index];
    final overrideSource = override == null
        ? null
        : sources
              .where((source) => source.bookSourceUrl == override)
              .firstOrNull;
    final match = local
        ? null
        : overrideSource == null
        ? WebServiceImportService.matchBook(book, sources)
        : WebServiceBookMatch(
            WebServiceSourceMatchKind.exact,
            source: overrideSource,
          );
    final matchText = local
        ? 'Android 本地文件，Windows 无法读取'
        : match!.isResolved
        ? '匹配书源：${match.source!.bookSourceName.isEmpty ? match.source!.bookSourceUrl : match.source!.bookSourceName}'
        : match.kind == WebServiceSourceMatchKind.ambiguous
        ? '多个候选书源，导入后保留原来源'
        : '未匹配书源，导入后等待同 host 书源';
    return CheckboxListTile(
      value: _selectedBookIndexes.contains(index),
      onChanged: local || _importing
          ? null
          : (selected) {
              setState(() {
                if (selected ?? false) {
                  _selectedBookIndexes.add(index);
                } else {
                  _selectedBookIndexes.remove(index);
                }
              });
            },
      title: Text(book.name.isEmpty ? book.bookUrl : book.name),
      subtitle: Text(
        '${book.author.isEmpty ? '未知作者' : book.author}\n$matchText',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      controlAffinity: ListTileControlAffinity.leading,
      secondary: !local &&
              (match!.kind == WebServiceSourceMatchKind.ambiguous ||
                  override != null)
          ? IconButton(
              tooltip: '选择书源',
              icon: const Icon(Icons.tune),
              onPressed: _importing
                  ? null
                  : () => _chooseSource(index, book, sources),
            )
          : null,
    );
  }

  Future<void> _chooseSource(
    int index,
    Book book,
    List<BookSource> sources,
  ) async {
    final candidates = WebServiceImportService.ambiguousCandidates(
      book,
      sources,
    );
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('选择匹配书源'),
        children: [
          for (final source in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, source.bookSourceUrl),
              child: Text(
                source.bookSourceName.isEmpty
                    ? source.bookSourceUrl
                    : '${source.bookSourceName}\n${source.bookSourceUrl}',
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('保持未匹配'),
          ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (selected.isEmpty) {
        _sourceOverrides.remove(index);
      } else {
        _sourceOverrides[index] = selected;
        _selectedSourceUrls.add(selected);
      }
    });
  }
}
