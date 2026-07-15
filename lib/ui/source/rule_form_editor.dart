import 'dart:convert';
import 'package:flutter/material.dart';

/// 规则字段定义
class RuleFieldDef {
  final String key; // JSON key
  final String label; // 显示名称
  final String? hint; // 占位提示
  final bool multiline; // 是否多行

  const RuleFieldDef({
    required this.key,
    required this.label,
    this.hint,
    this.multiline = false,
  });
}

/// 通用规则表单编辑器
/// 将 JSON 字符串解析为独立的输入字段，保存时重新序列化为 JSON
class RuleFormEditor extends StatefulWidget {
  final String title;
  final String jsonString; // 初始 JSON 字符串
  final List<RuleFieldDef> fields; // 字段定义
  final ValueChanged<String> onChanged; // JSON 变化回调
  final VoidCallback? onTest; // 调试按钮回调

  const RuleFormEditor({
    super.key,
    required this.title,
    required this.jsonString,
    required this.fields,
    required this.onChanged,
    this.onTest,
  });

  @override
  State<RuleFormEditor> createState() => _RuleFormEditorState();
}

class _RuleFormEditorState extends State<RuleFormEditor> {
  late Map<String, TextEditingController> _controllers;
  late Map<String, FocusNode> _focusNodes;
  late TextEditingController _jsonController;
  final Map<String, dynamic> _extraFields = {};
  bool _showJson = false; // 是否显示原始 JSON
  bool _hasValidJson = true;
  String _lastEmittedJson = '';
  String? _jsonError;
  String? _pendingExternalJson;

  @override
  void initState() {
    super.initState();
    _controllers = {};
    _focusNodes = {};
    _jsonController = TextEditingController();
    _loadJson(widget.jsonString);
  }

  void _loadJson(String jsonStr) {
    _lastEmittedJson = jsonStr;
    _jsonController.text = _formatJson(jsonStr);
    final isJsonObject = _applyJsonToForm(jsonStr);
    _showJson = jsonStr.trim().isNotEmpty && !isJsonObject;
  }

  bool _applyJsonToForm(String jsonStr) {
    final data = _decodeJsonObject(jsonStr);
    if (data == null) {
      _hasValidJson = jsonStr.trim().isEmpty;
      for (final field in widget.fields) {
        _ensureFieldState(field);
      }
      return _hasValidJson;
    }

    _hasValidJson = true;
    _extraFields
      ..clear()
      ..addEntries(
        data.entries.where(
          (entry) => !widget.fields.any((field) => field.key == entry.key),
        ),
      );

    for (final field in widget.fields) {
      final value = data[field.key]?.toString() ?? '';
      _ensureFieldState(field, value: value);
      _controllers[field.key]!.text = value;
    }
    return true;
  }

  void _ensureFieldState(RuleFieldDef field, {String? value}) {
    _controllers.putIfAbsent(
      field.key,
      () => TextEditingController(text: value),
    );
    _focusNodes.putIfAbsent(field.key, () {
      final node = FocusNode();
      node.addListener(_handleFocusChanged);
      return node;
    });
  }

  bool get _hasFocusedFormField =>
      _focusNodes.values.any((node) => node.hasFocus);

  void _handleFocusChanged() {
    if (_hasFocusedFormField || _pendingExternalJson == null || !mounted) {
      return;
    }
    final externalJson = _pendingExternalJson!;
    _pendingExternalJson = null;
    setState(() => _loadJson(externalJson));
  }

  Map<String, dynamic>? _decodeJsonObject(String jsonStr) {
    if (jsonStr.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  @override
  void didUpdateWidget(RuleFormEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jsonString != widget.jsonString &&
        widget.jsonString != _lastEmittedJson) {
      if (_hasFocusedFormField) {
        _pendingExternalJson = widget.jsonString;
        return;
      }
      _loadJson(widget.jsonString);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _jsonController.dispose();
    super.dispose();
  }

  String _buildJson() {
    final data = Map<String, dynamic>.from(_extraFields);
    for (final field in widget.fields) {
      final value = _controllers[field.key]?.text.trim() ?? '';
      if (value.isNotEmpty) {
        data[field.key] = value;
      } else {
        data.remove(field.key);
      }
    }
    if (data.isEmpty) return '';
    return jsonEncode(data);
  }

  void _notifyChange() {
    final json = _buildJson();
    _lastEmittedJson = json;
    widget.onChanged(json);
  }

  void _handleJsonChanged(String value) {
    _lastEmittedJson = value;
    _jsonError = null;
    widget.onChanged(value);
  }

  void _switchEditorMode(bool showJson) {
    if (showJson) {
      if (_hasValidJson) {
        _jsonController.text = _formatJson(_buildJson());
      }
      setState(() {
        _showJson = true;
        _jsonError = null;
      });
      return;
    }

    if (!_applyJsonToForm(_jsonController.text)) {
      setState(() {
        _showJson = true;
        _jsonError = 'JSON 格式无效，请修正后再切换到表单编辑';
      });
      return;
    }

    _lastEmittedJson = _jsonController.text;
    widget.onChanged(_jsonController.text);
    setState(() {
      _showJson = false;
      _jsonError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        initiallyExpanded: true,
        title: Row(
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const Spacer(),
            // JSON/表单切换
            SizedBox(
              height: 28,
              child: ToggleButtons(
                isSelected: [!_showJson, _showJson],
                borderRadius: BorderRadius.circular(4),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 28),
                onPressed: (i) {
                  _switchEditorMode(i == 1);
                },
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('表单', style: TextStyle(fontSize: 11)),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('JSON', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
            if (widget.onTest != null) ...[
              const SizedBox(width: 8),
              SizedBox(
                height: 28,
                child: TextButton.icon(
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('调试', style: TextStyle(fontSize: 11)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: widget.onTest,
                ),
              ),
            ],
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _showJson ? _buildJsonEditor() : _buildFormFields(),
          ),
        ],
      ),
    );
  }

  Widget _buildFormFields() {
    return Column(
      children: widget.fields.map((field) {
        final controller = _controllers[field.key]!;
        final focusNode = _focusNodes[field.key]!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                field.label,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: field.multiline ? 4 : 1,
                maxLines: field.multiline ? 6 : 1,
                scrollPadding: const EdgeInsets.only(bottom: 80),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: InputDecoration(
                  hintText: field.hint,
                  border: const OutlineInputBorder(),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                onChanged: (_) => _notifyChange(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildJsonEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _jsonController,
          maxLines: 8,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.all(10),
          ),
          onChanged: _handleJsonChanged,
        ),
        if (_jsonError != null) ...[
          const SizedBox(height: 8),
          Text(
            _jsonError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  String _formatJson(String jsonStr) {
    if (jsonStr.isEmpty) return '';
    try {
      final obj = jsonDecode(jsonStr);
      return const JsonEncoder.withIndent('  ').convert(obj);
    } catch (_) {
      return jsonStr;
    }
  }
}

// === 搜索规则字段定义 ===
const searchRuleFields = [
  RuleFieldDef(
    key: 'bookList',
    label: '结果列表',
    hint: r'$.data.list 或 //div[@class="book"]',
  ),
  RuleFieldDef(key: 'name', label: '书名', hint: r'$.title'),
  RuleFieldDef(key: 'author', label: '作者', hint: r'$.author'),
  RuleFieldDef(key: 'bookUrl', label: '详情页', hint: r'$.detailUrl'),
  RuleFieldDef(key: 'coverUrl', label: '封面', hint: r'$.cover'),
  RuleFieldDef(key: 'intro', label: '简介', hint: r'$.description'),
  RuleFieldDef(key: 'kind', label: '分类', hint: r'$.category'),
  RuleFieldDef(key: 'wordCount', label: '字数', hint: r'$.wordCount'),
  RuleFieldDef(key: 'lastChapter', label: '最新章节', hint: r'$.lastChapter'),
  RuleFieldDef(key: 'tocUrl', label: '目录页', hint: r'$.tocUrl'),
  RuleFieldDef(key: 'tag', label: '标签', hint: r'$.tag'),
  RuleFieldDef(key: 'bookSourceUrl', label: '指定书源', hint: r'$.bookSourceUrl'),
];

// === 发现规则字段定义 ===
const exploreRuleFields = [
  RuleFieldDef(
    key: 'bookList',
    label: '结果列表',
    hint: r'$.data.list 或 //div[@class="book"]',
  ),
  RuleFieldDef(key: 'name', label: '书名', hint: r'$.title'),
  RuleFieldDef(key: 'author', label: '作者', hint: r'$.author'),
  RuleFieldDef(key: 'bookUrl', label: '详情页', hint: r'$.detailUrl'),
  RuleFieldDef(key: 'coverUrl', label: '封面', hint: r'$.cover'),
  RuleFieldDef(key: 'intro', label: '简介', hint: r'$.description'),
  RuleFieldDef(key: 'kind', label: '分类', hint: r'$.category'),
  RuleFieldDef(key: 'wordCount', label: '字数', hint: r'$.wordCount'),
  RuleFieldDef(key: 'lastChapter', label: '最新章节', hint: r'$.lastChapter'),
  RuleFieldDef(key: 'tag', label: '标签', hint: r'$.tag'),
];

// === 目录规则字段定义 ===
const tocRuleFields = [
  RuleFieldDef(
    key: 'chapterList',
    label: '章节列表',
    hint: r'$.chapters 或 //ul[@id="list"]/li',
  ),
  RuleFieldDef(key: 'chapterName', label: '章节名', hint: r'$.name 或 //a/text()'),
  RuleFieldDef(key: 'chapterUrl', label: '章节链接', hint: r'$.url 或 //a/@href'),
  RuleFieldDef(key: 'nextTocUrl', label: '下一页', hint: r'$.nextPage'),
  RuleFieldDef(key: 'updateTime', label: '更新时间', hint: r'$.updateTime'),
  RuleFieldDef(key: 'wordCount', label: '字数', hint: r'$.wordCount'),
  RuleFieldDef(key: 'tag', label: '标签', hint: r'$.tag'),
  RuleFieldDef(key: 'isVolume', label: '卷标题判断', hint: r'@js: ...'),
  RuleFieldDef(key: 'isVip', label: 'VIP 判断', hint: r'@js: ...'),
  RuleFieldDef(key: 'isPay', label: '付费判断', hint: r'@js: ...'),
  RuleFieldDef(
    key: 'preUpdateJs',
    label: '目录预处理 JS',
    hint: r'@js: ...',
    multiline: true,
  ),
  RuleFieldDef(
    key: 'formatJs',
    label: '目录格式化 JS',
    hint: r'@js: ...',
    multiline: true,
  ),
];

// === 正文规则字段定义 ===
const contentRuleFields = [
  RuleFieldDef(
    key: 'content',
    label: '正文',
    hint: r'$.html 或 //div[@id="content"]',
    multiline: true,
  ),
  RuleFieldDef(key: 'title', label: '标题', hint: r'$.title'),
  RuleFieldDef(key: 'nextContentUrl', label: '下一页', hint: r'$.nextUrl'),
  RuleFieldDef(
    key: 'replaceRegex',
    label: '替换规则',
    hint: r'正则替换',
    multiline: true,
  ),
  RuleFieldDef(key: 'image', label: '图片规则', hint: r'$.image'),
  RuleFieldDef(key: 'imageStyle', label: '图片样式', hint: r'width:100%'),
  RuleFieldDef(key: 'imageDecode', label: '图片解码', hint: r'@js: ...'),
  RuleFieldDef(key: 'payAction', label: '付费操作', hint: r'@js: ...'),
  RuleFieldDef(key: 'sourceRegex', label: '源码替换规则', hint: r'正则替换'),
  RuleFieldDef(
    key: 'webJs',
    label: '网页 JS',
    hint: r'@js: ...',
    multiline: true,
  ),
];

// === 书籍详情规则字段定义 ===
const bookInfoRuleFields = [
  RuleFieldDef(key: 'name', label: '书名', hint: r'$.name'),
  RuleFieldDef(key: 'author', label: '作者', hint: r'$.author'),
  RuleFieldDef(key: 'coverUrl', label: '封面', hint: r'$.cover'),
  RuleFieldDef(key: 'intro', label: '简介', hint: r'$.intro', multiline: true),
  RuleFieldDef(key: 'kind', label: '分类', hint: r'$.category'),
  RuleFieldDef(key: 'wordCount', label: '字数', hint: r'$.wordCount'),
  RuleFieldDef(key: 'latestChapter', label: '最新章节', hint: r'$.latestChapter'),
  RuleFieldDef(key: 'tocUrl', label: '目录页', hint: r'$.tocUrl'),
  RuleFieldDef(key: 'tag', label: '标签', hint: r'$.tag'),
  RuleFieldDef(key: 'canUpdate', label: '可更新判断', hint: r'@js: ...'),
];
