import 'package:flutter/material.dart';
import '../../model/text_search_service.dart';
import '../../utils/text_sanitizer.dart';

/// 正文搜索结果底部弹窗（支持增量搜索）
class TextSearchSheet extends StatefulWidget {
  final String initialKeyword;

  /// 增量搜索回调：每搜完一批章节，调用 onBatch 传入新结果
  /// 当所有章节搜索完成时，调用 onDone
  /// isCancelled 返回 true 时应立即停止搜索
  final Future<void> Function(
    String keyword,
    Function(List<SearchHit> batch) onBatch,
    VoidCallback onDone,
    bool Function() isCancelled,
  )?
  onSearchIncremental;
  final Function(SearchHit hit) onJumpToHit;
  final Function()? onClose;

  const TextSearchSheet({
    super.key,
    required this.initialKeyword,
    this.onSearchIncremental,
    required this.onJumpToHit,
    this.onClose,
  });

  @override
  State<TextSearchSheet> createState() => _TextSearchSheetState();
}

class _TextSearchSheetState extends State<TextSearchSheet> {
  static const int _displayBatchSize = 200;

  late TextEditingController _controller;
  final List<SearchHit> _allResults = [];
  final List<SearchHit> _displayResults = [];
  int _currentIndex = -1;
  bool _isSearching = false;
  bool _searchDone = true;
  bool _cancelled = false;
  int _searchGeneration = 0;
  String _lastSearchKeyword = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialKeyword);
    if (widget.initialKeyword.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _doSearch();
      });
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    _searchGeneration++;
    _controller.dispose();
    super.dispose();
  }

  void _doSearch() {
    final keyword = _controller.text.trim();
    if (keyword.isEmpty) {
      _searchGeneration++;
      _lastSearchKeyword = '';
      setState(() {
        _allResults.clear();
        _displayResults.clear();
        _currentIndex = -1;
        _isSearching = false;
        _searchDone = true;
      });
      return;
    }

    if (widget.onSearchIncremental == null) return;

    // 重置状态
    _cancelled = false;
    final generation = ++_searchGeneration;
    _lastSearchKeyword = keyword;
    setState(() {
      _allResults.clear();
      _displayResults.clear();
      _currentIndex = -1;
      _isSearching = true;
      _searchDone = false;
    });

    // 启动增量搜索
    widget.onSearchIncremental!(
      keyword,
      // onBatch: 每搜完一批章节，追加结果
      (batch) {
        if (!mounted || _cancelled || generation != _searchGeneration) {
          return;
        }
        _allResults.addAll(batch);

        // 追加显示结果（如果当前显示数量未达上限）
        if (_displayResults.length < _displayBatchSize) {
          final remaining = _displayBatchSize - _displayResults.length;
          _displayResults.addAll(batch.take(remaining));
        }

        setState(() {
          if (_currentIndex < 0 && _displayResults.isNotEmpty) {
            _currentIndex = 0;
            widget.onJumpToHit(_displayResults[0]);
          }
        });
      },
      // onDone: 全部搜索完成
      () {
        if (!mounted || generation != _searchGeneration) return;
        setState(() {
          _isSearching = false;
          _searchDone = true;
        });
      },
      // isCancelled: 返回取消标志
      () => _cancelled || generation != _searchGeneration,
    );
  }

  void _loadMoreDisplay() {
    final currentLen = _displayResults.length;
    final nextLen = (currentLen + _displayBatchSize).clamp(
      0,
      _allResults.length,
    );
    setState(() {
      _displayResults.addAll(_allResults.getRange(currentLen, nextLen));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.5,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: Column(
          children: [
            _buildSearchBar(),
            _buildStatusBar(),
            Expanded(child: _buildResultList()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '搜索全文...',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                isDense: true,
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _controller.clear();
                          _cancelled = true;
                          _searchGeneration++;
                          _lastSearchKeyword = '';
                          setState(() {
                            _allResults.clear();
                            _displayResults.clear();
                            _currentIndex = -1;
                            _isSearching = false;
                            _searchDone = true;
                          });
                        },
                      )
                    : null,
              ),
              onSubmitted: (_) => _doSearch(),
              onChanged: (value) {
                final keyword = value.trim();
                if (keyword != _lastSearchKeyword &&
                    (_isSearching || _allResults.isNotEmpty)) {
                  _cancelled = true;
                  _searchGeneration++;
                  _lastSearchKeyword = '';
                  setState(() {
                    _allResults.clear();
                    _displayResults.clear();
                    _currentIndex = -1;
                    _isSearching = false;
                    _searchDone = true;
                  });
                } else {
                  setState(() {});
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: '搜索',
            onPressed: _doSearch,
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: '关闭',
            onPressed: () {
              widget.onClose?.call();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: Colors.grey[50],
      child: Row(
        children: [
          Text(
            _isSearching
                ? '搜索中... ${_allResults.length} 个结果'
                : _allResults.isEmpty
                ? (_searchDone ? '无结果' : '输入关键词搜索')
                : '共 ${_allResults.length} 个结果',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          if (_displayResults.isNotEmpty) ...[
            Text(
              '  第 ${_currentIndex + 1} / ${_displayResults.length} 个',
              style: TextStyle(
                fontSize: 12,
                color: Colors.blue[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (_isSearching) ...[
            const SizedBox(width: 8),
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            ),
          ],
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up, size: 20),
            tooltip: '上一个',
            onPressed: _currentIndex > 0 ? _goToPrevious : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, size: 20),
            tooltip: '下一个',
            onPressed:
                _displayResults.isNotEmpty &&
                    _currentIndex < _displayResults.length - 1
                ? _goToNext
                : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  Widget _buildResultList() {
    if (_displayResults.isEmpty) {
      return Center(
        child: Text(
          _isSearching ? '正在搜索全文...' : '输入关键词搜索',
          style: TextStyle(color: Colors.grey[400]),
        ),
      );
    }

    return ListView.builder(
      itemCount:
          _displayResults.length +
          (_displayResults.length < _allResults.length ? 1 : 0),
      itemBuilder: (context, index) {
        // 加载更多
        if (index == _displayResults.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: _isSearching
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '搜索中... 已显示 ${_displayResults.length} / ${_allResults.length}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    )
                  : TextButton.icon(
                      icon: const Icon(Icons.expand_more, size: 18),
                      label: Text(
                        '加载更多 (已显示 ${_displayResults.length} / ${_allResults.length})',
                      ),
                      onPressed: _loadMoreDisplay,
                    ),
            ),
          );
        }

        final hit = _displayResults[index];
        final isCurrent = index == _currentIndex;
        final keyword = _controller.text;

        return ListTile(
          tileColor: isCurrent ? Colors.blue[50] : null,
          dense: true,
          leading: CircleAvatar(
            radius: 14,
            backgroundColor: isCurrent ? Colors.blue : Colors.grey[300],
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 10,
                color: isCurrent ? Colors.white : Colors.grey[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            TextSanitizer.displayText(hit.chapterTitle),
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[500],
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: _buildHighlightedPreview(
            _previewForHit(hit, keyword),
            keyword,
          ),
          onTap: () {
            setState(() => _currentIndex = index);
            widget.onJumpToHit(hit);
          },
        );
      },
    );
  }

  void _goToPrevious() {
    if (_displayResults.isEmpty || _currentIndex <= 0) return;
    setState(() => _currentIndex--);
    widget.onJumpToHit(_displayResults[_currentIndex]);
  }

  void _goToNext() {
    if (_displayResults.isEmpty ||
        _currentIndex >= _displayResults.length - 1) {
      return;
    }
    setState(() => _currentIndex++);
    widget.onJumpToHit(_displayResults[_currentIndex]);
  }

  String _previewForHit(SearchHit hit, String keyword) {
    final safeKeyword = TextSanitizer.displayText(keyword);
    final preview = TextSanitizer.displayText(hit.contextPreview);
    final title = TextSanitizer.displayText(hit.chapterTitle);
    if (safeKeyword.isEmpty) {
      return preview;
    }

    final lowerKeyword = safeKeyword.toLowerCase();
    if (preview.toLowerCase().contains(lowerKeyword)) {
      return preview;
    }
    if (title.toLowerCase().contains(lowerKeyword)) {
      return '$title\n$preview';
    }
    return preview;
  }

  Widget _buildHighlightedPreview(String context, String keyword) {
    final safeContext = TextSanitizer.displayText(context);
    final safeKeyword = TextSanitizer.displayText(keyword);
    if (safeKeyword.isEmpty) {
      return Text(safeContext, maxLines: 2, overflow: TextOverflow.ellipsis);
    }

    final spans = <TextSpan>[];
    final lowerContext = safeContext.toLowerCase();
    final lowerKeyword = safeKeyword.toLowerCase();
    var lastEnd = 0;

    var searchStart = 0;
    while (true) {
      final idx = lowerContext.indexOf(lowerKeyword, searchStart);
      if (idx == -1) break;

      if (idx > lastEnd) {
        spans.add(TextSpan(text: safeContext.substring(lastEnd, idx)));
      }
      spans.add(
        TextSpan(
          text: safeContext.substring(idx, idx + safeKeyword.length),
          style: const TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      lastEnd = idx + safeKeyword.length;
      searchStart = lastEnd;
    }

    if (lastEnd < safeContext.length) {
      spans.add(TextSpan(text: safeContext.substring(lastEnd)));
    }

    return RichText(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: const TextStyle(
          fontSize: 12,
          color: Colors.black87,
          height: 1.4,
        ),
        children: spans.isEmpty ? [TextSpan(text: safeContext)] : spans,
      ),
    );
  }
}
