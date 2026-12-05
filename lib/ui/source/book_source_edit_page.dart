import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../theme/optical_business.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../analyzer/analyze_rule.dart';
import '../../analyzer/source_js_library.dart';
import '../../analyzer/analyze_by_jsoup.dart';
import '../../analyzer/analyze_by_xpath.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/rule/book_info_rule.dart';
import '../../data/entities/rule/explore_rule.dart';
import '../../data/entities/rule/toc_rule.dart';
import '../../data/entities/rule/content_rule.dart';
import '../../model/dio_helper.dart';
import '../../model/web_book.dart';
import '../../providers/book_source_provider.dart';
import '../../utils/logger.dart';
import '../../utils/source_request_headers.dart';
import '../../utils/text_sanitizer.dart';
import '../../utils/url_utils.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import 'rule_form_editor.dart';

class BookSourceEditPage extends StatefulWidget {
  final BookSource? source;
  final String? importJson; // 导入的 JSON 字符串（批量导入时使用）

  const BookSourceEditPage({super.key, this.source, this.importJson});

  @override
  State<BookSourceEditPage> createState() => _BookSourceEditPageState();
}

class _BookSourceEditPageState extends State<BookSourceEditPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _urlController;
  late TextEditingController _nameController;
  late TextEditingController _groupController;
  late TextEditingController _commentController;
  late TextEditingController _headerController;
  late TextEditingController _loginUrlController;
  late TextEditingController _charsetController;
  late TextEditingController _searchUrlController;
  late TextEditingController _exploreUrlController;
  late TextEditingController _ruleSearchController;
  late TextEditingController _ruleBookInfoController;
  late TextEditingController _ruleTocController;
  late TextEditingController _ruleContentController;
  late TextEditingController _ruleExploreController;

  bool _enabled = true;
  bool _enabledExplore = true;
  int _bookSourceType = 0;
  String _testResult = '';

  late TextEditingController _testHtmlController;
  late TextEditingController _testRuleController;
  String? _jsLib;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);

    final source = widget.source;
    _jsLib = source?.jsLib;
    _urlController = TextEditingController(
      text: _safeText(source?.bookSourceUrl),
    );
    _nameController = TextEditingController(
      text: _safeText(source?.bookSourceName),
    );
    _groupController = TextEditingController(
      text: _safeText(source?.bookSourceGroup),
    );
    _commentController = TextEditingController(
      text: _safeText(source?.bookSourceComment),
    );
    _headerController = TextEditingController(text: _safeText(source?.header));
    _loginUrlController = TextEditingController(
      text: _safeText(source?.loginUrl),
    );
    _charsetController = TextEditingController(
      text: _safeText(source?.charset, fallback: 'UTF-8'),
    );
    _searchUrlController = TextEditingController(
      text: _safeText(source?.searchUrl),
    );
    _exploreUrlController = TextEditingController(
      text: _safeText(source?.exploreUrl),
    );
    _ruleSearchController = TextEditingController(
      text: _safeText(source?.ruleSearch),
    );
    _ruleBookInfoController = TextEditingController(
      text: _safeText(source?.ruleBookInfo),
    );
    _ruleTocController = TextEditingController(
      text: _safeText(source?.ruleToc),
    );
    _ruleContentController = TextEditingController(
      text: _safeText(source?.ruleContent),
    );
    _ruleExploreController = TextEditingController(
      text: _safeText(source?.ruleExplore),
    );

    _testHtmlController = TextEditingController();
    _testRuleController = TextEditingController();

    _enabled = source?.enabled ?? true;
    _enabledExplore = source?.enabledExplore ?? true;
    _bookSourceType = _normalizeBookSourceType(source?.bookSourceType);

    // 如果有导入的 JSON，解析并填充表单
    if (widget.importJson != null && widget.importJson!.isNotEmpty) {
      _fillFromImportJson(widget.importJson!);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlController.dispose();
    _nameController.dispose();
    _groupController.dispose();
    _commentController.dispose();
    _headerController.dispose();
    _loginUrlController.dispose();
    _charsetController.dispose();
    _searchUrlController.dispose();
    _exploreUrlController.dispose();
    _ruleSearchController.dispose();
    _ruleBookInfoController.dispose();
    _ruleTocController.dispose();
    _ruleContentController.dispose();
    _ruleExploreController.dispose();
    _testHtmlController.dispose();
    _testRuleController.dispose();
    super.dispose();
  }

  void _fillFromImportJson(String jsonStr) {
    try {
      // 支持单个对象或数组
      final decoded = jsonDecode(jsonStr);
      Map<String, dynamic> data;
      if (decoded is List) {
        if (decoded.isEmpty) {
          _showImportError('JSON 数组为空');
          return;
        }
        data = decoded.first as Map<String, dynamic>;
      } else if (decoded is Map) {
        data = decoded as Map<String, dynamic>;
      } else {
        _showImportError('无效的 JSON 格式，需要对象或数组');
        return;
      }

      // 校验关键字段
      final warnings = <String>[];
      if (!data.containsKey('bookSourceUrl') ||
          (data['bookSourceUrl']?.toString().trim().isEmpty ?? true)) {
        warnings.add('缺少 bookSourceUrl（书源地址）');
      }
      if (!data.containsKey('bookSourceName') ||
          (data['bookSourceName']?.toString().trim().isEmpty ?? true)) {
        warnings.add('缺少 bookSourceName（书源名称）');
      }

      // 基本信息字段
      final library = data['jsLib'];
      _jsLib = library == null
          ? null
          : library is String
          ? library
          : jsonEncode(library);
      _urlController.text = _safeText(data['bookSourceUrl']);
      _nameController.text = _safeText(data['bookSourceName']);
      _groupController.text = _safeText(data['bookSourceGroup']);
      _commentController.text = _safeText(data['bookSourceComment']);
      _headerController.text = _safeText(data['header']);
      _loginUrlController.text = _safeText(data['loginUrl']);
      _charsetController.text = _safeText(data['charset'], fallback: 'UTF-8');
      _searchUrlController.text = _safeText(data['searchUrl']);
      _exploreUrlController.text = _safeText(data['exploreUrl']);

      // 布尔和数字字段
      _enabled = data['enabled'] ?? true;
      _enabledExplore = data['enabledExplore'] ?? true;
      _bookSourceType = _normalizeBookSourceType(data['bookSourceType']);

      // 规则字段：支持嵌套对象或字符串
      // 如果 ruleSearch 不存在，但顶层有 author/wordCount/kind/lastChapter 等字段，自动构建 ruleSearch
      String ruleSearchStr = _extractRule(data, 'ruleSearch');
      if (ruleSearchStr.isEmpty) {
        final searchRule = <String, dynamic>{};
        if (data.containsKey('author')) {
          searchRule['author'] = data['author'];
        }
        if (data.containsKey('wordCount')) {
          searchRule['wordCount'] = data['wordCount'];
        }
        if (data.containsKey('kind')) {
          searchRule['kind'] = data['kind'];
        }
        if (data.containsKey('lastChapter')) {
          searchRule['lastChapter'] = data['lastChapter'];
        }
        if (data.containsKey('bookList')) {
          searchRule['bookList'] = data['bookList'];
        }
        if (data.containsKey('name')) {
          searchRule['name'] = data['name'];
        }
        if (data.containsKey('bookUrl')) {
          searchRule['bookUrl'] = data['bookUrl'];
        }
        if (data.containsKey('coverUrl')) {
          searchRule['coverUrl'] = data['coverUrl'];
        }
        if (data.containsKey('intro')) {
          searchRule['intro'] = data['intro'];
        }
        if (data.containsKey('tag')) {
          searchRule['tag'] = data['tag'];
        }
        if (data.containsKey('tocUrl')) {
          searchRule['tocUrl'] = data['tocUrl'];
        }
        if (searchRule.isNotEmpty) {
          ruleSearchStr = jsonEncode(searchRule);
        }
      }
      _ruleSearchController.text = TextSanitizer.wellFormedUtf16(ruleSearchStr);
      _ruleBookInfoController.text = TextSanitizer.wellFormedUtf16(
        _extractRule(data, 'ruleBookInfo'),
      );
      _ruleTocController.text = TextSanitizer.wellFormedUtf16(
        _extractRule(data, 'ruleToc'),
      );
      _ruleContentController.text = TextSanitizer.wellFormedUtf16(
        _extractRule(data, 'ruleContent'),
      );
      _ruleExploreController.text = TextSanitizer.wellFormedUtf16(
        _extractRule(data, 'ruleExplore'),
      );

      LogHelper.info('[导入] 解析书源 JSON 成功: ${_nameController.text}');

      // 显示警告
      if (warnings.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('导入成功，但有以下问题：\n${warnings.join('\n')}'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      LogHelper.error('[导入] 解析书源 JSON 失败', error: e);
      _showImportError('JSON 解析失败: $e');
    }
  }

  void _showImportError(String message) {
    LogHelper.warning('[导入] $message');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: OpticalBusiness.danger(context, Colors.red[700]!),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  int _normalizeBookSourceType(Object? value) {
    final type = value is num
        ? value.toInt()
        : int.tryParse(value?.toString() ?? '');
    if (type == 1 || type == 2 || type == 3) return type!;
    return 0;
  }

  String _safeText(Object? value, {String fallback = ''}) {
    if (value == null) return fallback;
    return TextSanitizer.wellFormedUtf16(value.toString());
  }

  /// 提取规则字段（支持嵌套对象或 JSON 字符串）
  String _extractRule(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value == null) return '';
    if (value is String) return value;
    if (value is Map) return jsonEncode(value);
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.source != null;
    if (MoonThemeTokens.maybeOf(context) != null) {
      return _buildMoonEditor(isEditing);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '编辑书源' : '添加书源'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: OpticalBusiness.accent(
                  context,
                  Colors.blue[700]!,
                ),
                foregroundColor: OpticalBusiness.onAccent(
                  context,
                  Colors.white,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                '保存',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true, // 允许标签滚动
          tabs: const [
            Tab(text: '基本信息'),
            Tab(text: '搜索规则'),
            Tab(text: '详情规则'),
            Tab(text: '目录正文'),
            Tab(text: '诊断'),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildBasicInfoTab(),
            _buildSearchTab(),
            _buildBookInfoTab(),
            _buildTocContentTab(),
            _buildDiagnosticTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildMoonEditor(bool isEditing) {
    final colors = MoonBookSourceEditColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 10, 24, 20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 980;
            return _buildMoonEditorContent(
              colors,
              compact: compact,
              isEditing: isEditing,
            );
          },
        ),
      ),
    );
  }

  Widget _buildMoonEditorContent(
    MoonBookSourceEditColors colors, {
    required bool compact,
    required bool isEditing,
  }) {
    final sections = [
      ('基本信息', AppIcons.sources),
      ('搜索规则', AppIcons.search),
      ('详情规则', AppIcons.info),
      ('目录正文', AppIcons.chapters),
      ('诊断', AppIcons.tools),
    ];
    final title = isEditing ? '编辑书源' : '添加书源';
    return Column(
      children: [
        Container(
          height: compact ? 68 : 76,
          padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.softEdge)),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: '返回',
                style: IconButton.styleFrom(
                  foregroundColor: colors.ink,
                  backgroundColor: colors.field,
                  minimumSize: const Size.square(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: colors.softEdge),
                  ),
                ),
                icon: const Icon(AppIcons.back),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: compact ? 25 : 31,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(AppIcons.ttsCheck, size: 19),
                label: const Text('保存'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.selected,
                  foregroundColor: colors.ink,
                  minimumSize: Size(compact ? 88 : 104, 44),
                  padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
                  textStyle: TextStyle(
                    fontSize: compact ? 15 : 16,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: compact ? 58 : 62,
          child: TabBar(
            controller: _tabController,
            isScrollable: compact,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: colors.selected,
              border: Border.all(color: colors.selectedEdge),
              borderRadius: BorderRadius.circular(14),
            ),
            labelColor: colors.ink,
            unselectedLabelColor: colors.ink,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              for (var index = 0; index < sections.length; index++)
                Tab(
                  key: ValueKey('book-source-edit-tab-$index'),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(sections[index].$2, size: 21),
                      const SizedBox(width: 10),
                      Text(
                        sections[index].$1,
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: compact ? 16 : 20,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors.panel,
              ),
              border: Border.all(color: colors.softEdge),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Theme(
              data: _moonFormTheme(colors),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildBasicInfoTab(),
                    _buildSearchTab(),
                    _buildBookInfoTab(),
                    _buildTocContentTab(),
                    _buildDiagnosticTab(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  ThemeData _moonFormTheme(MoonBookSourceEditColors colors) {
    final base = Theme.of(context);
    OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: base.colorScheme.copyWith(
        primary: colors.focus,
        onSurface: colors.ink,
        onSurfaceVariant: colors.secondary,
        outline: colors.softEdge,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: colors.field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: colors.secondary),
        hintStyle: TextStyle(color: colors.secondary),
        enabledBorder: inputBorder(colors.softEdge),
        focusedBorder: inputBorder(colors.edge, width: 1.5),
        errorBorder: inputBorder(const Color(0xFFE88D9A)),
        focusedErrorBorder: inputBorder(const Color(0xFFF18B9A), width: 1.5),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: colors.field.withValues(alpha: .38),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.softEdge),
        ),
      ),
      iconTheme: base.iconTheme.copyWith(color: colors.secondary),
      dividerColor: colors.softEdge,
    );
  }

  Widget _buildMoonBasicInfoTab() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        30,
        12,
        26,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      children: [
        _buildMoonFieldRow(
          '书源URL',
          TextFormField(
            controller: _urlController,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: 'https://example.com',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return '请输入书源URL';
              final url = value.trim();
              if (!url.startsWith('http://') && !url.startsWith('https://')) {
                return 'URL 需以 http:// 或 https:// 开头';
              }
              return null;
            },
          ),
          required: true,
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '书源名称',
          TextFormField(
            controller: _nameController,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: '请输入书源名称',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return '请输入书源名称';
              if (value.trim().length > 50) return '名称不超过 50 个字符';
              return null;
            },
          ),
          required: true,
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '书源分组',
          TextFormField(
            controller: _groupController,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: '多个分组用逗号分隔',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildMoonToggleRow(),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '书源类型',
          DropdownButtonFormField<int>(
            initialValue: _bookSourceType,
            dropdownColor: MoonThemeTokens.of(context).menuSurface,
            borderRadius: BorderRadius.circular(12),
            elevation: 0,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              for (final (value, label) in [
                (0, '默认'),
                (1, '音频'),
                (2, '图片'),
                (3, '文件'),
              ])
                AppDropdownMenuItem(value: value, child: Text(label)),
            ],
            onChanged: (value) => setState(() => _bookSourceType = value ?? 0),
          ),
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '请求头',
          TextFormField(
            controller: _headerController,
            minLines: 2,
            maxLines: 3,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: 'User-Agent: ...',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '登录URL',
          TextFormField(
            controller: _loginUrlController,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: '请输入登录页面 URL',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '网页编码',
          TextFormField(
            controller: _charsetController,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: 'UTF-8 / GBK / GB2312',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildMoonFieldRow(
          '书源备注',
          TextFormField(
            controller: _commentController,
            minLines: 2,
            maxLines: 3,
            style: TextStyle(
              fontSize: 19,
              color: MoonBookSourceEditColors.of(context).ink,
            ),
            decoration: const InputDecoration(
              hintText: '请输入备注信息',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '规则测试',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '输入HTML和规则，测试解析效果',
                  style: TextStyle(
                    fontSize: 14,
                    color: MoonBookSourceEditColors.of(context).secondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _testHtmlController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'HTML内容',
                    hintText:
                        '<dd><a href="/book/1/">书名</a><span>作者</span></dd>',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _testRuleController,
                  decoration: const InputDecoration(
                    labelText: '规则 (CSS/XPath)',
                    hintText: '//dd  或  .bookname a@text',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _runRuleTest,
                      icon: const Icon(AppIcons.play, size: 18),
                      label: const Text('测试'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _runBookListTest,
                      icon: const Icon(AppIcons.listView, size: 18),
                      label: const Text('测试完整列表'),
                    ),
                  ],
                ),
                if (_testResult.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(_testResult, style: const TextStyle(fontSize: 13)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMoonFieldRow(
    String label,
    Widget control, {
    bool required = false,
  }) {
    final colors = MoonBookSourceEditColors.of(context);
    final labelWidget = RichText(
      text: TextSpan(
        style: TextStyle(
          color: colors.ink,
          fontSize: 20,
          height: 1.35,
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        ),
        children: [
          TextSpan(text: label),
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: Color(0xFFF18B9A)),
            ),
        ],
      ),
    );
    final labeledControl = Semantics(
      label: required ? '$label，必填' : label,
      child: control,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 740) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: labelWidget,
              ),
              labeledControl,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(width: 200, child: labelWidget),
            const SizedBox(width: 18),
            Expanded(child: labeledControl),
          ],
        );
      },
    );
  }

  Widget _buildMoonToggleRow() {
    final colors = MoonBookSourceEditColors.of(context);
    Widget toggle(String label, bool value, ValueChanged<bool> onChanged) =>
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(color: colors.ink, fontSize: 19)),
            const SizedBox(width: 10),
            Switch(value: value, onChanged: onChanged),
          ],
        );
    return LayoutBuilder(
      builder: (context, constraints) {
        final controls = Wrap(
          spacing: 30,
          runSpacing: 4,
          children: [
            toggle(
              '启用书源',
              _enabled,
              (value) => setState(() => _enabled = value),
            ),
            toggle(
              '启用发现',
              _enabledExplore,
              (value) => setState(() => _enabledExplore = value),
            ),
          ],
        );
        if (constraints.maxWidth < 740) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: controls,
          );
        }
        return Row(
          children: [
            const SizedBox(width: 218),
            Expanded(child: controls),
          ],
        );
      },
    );
  }

  EdgeInsets get _tabContentPadding {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return MoonThemeTokens.maybeOf(context) == null
        ? EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg + bottom,
          )
        : EdgeInsets.fromLTRB(30, 12, 24, 24 + bottom);
  }

  Widget _buildBasicInfoTab() {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return _buildMoonBasicInfoTab();
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
      ),
      children: [
        TextFormField(
          controller: _urlController,
          decoration: const InputDecoration(
            labelText: '书源URL *',
            hintText: 'https://example.com',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return '请输入书源URL';
            }
            final url = value.trim();
            if (!url.startsWith('http://') && !url.startsWith('https://')) {
              return 'URL 需以 http:// 或 https:// 开头';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: '书源名称 *',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return '请输入书源名称';
            }
            if (value.trim().length > 50) {
              return '名称不超过 50 个字符';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _groupController,
          decoration: const InputDecoration(
            labelText: '书源分组',
            hintText: '多个分组用逗号分隔',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SwitchListTile(
                title: const Text('启用书源'),
                value: _enabled,
                onChanged: (value) => setState(() => _enabled = value),
              ),
            ),
            Expanded(
              child: SwitchListTile(
                title: const Text('启用发现'),
                value: _enabledExplore,
                onChanged: (value) => setState(() => _enabledExplore = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          initialValue: _bookSourceType,
          dropdownColor: OpticalBusiness.dropdownColor(context),
          borderRadius: OpticalBusiness.dropdownRadius(context),
          elevation: OpticalBusiness.dropdownElevation(context),
          decoration: const InputDecoration(
            labelText: '书源类型',
            border: OutlineInputBorder(),
          ),
          items: [
            AppDropdownMenuItem(value: 0, child: Text('默认')),
            AppDropdownMenuItem(value: 1, child: Text('音频')),
            AppDropdownMenuItem(value: 2, child: Text('图片')),
            AppDropdownMenuItem(value: 3, child: Text('文件')),
          ],
          onChanged: (value) => setState(() => _bookSourceType = value ?? 0),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _headerController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '请求头',
            hintText: 'User-Agent: ...',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _loginUrlController,
          decoration: const InputDecoration(
            labelText: '登录URL',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _charsetController,
          decoration: const InputDecoration(
            labelText: '网页编码',
            hintText: 'UTF-8 / GBK / GB2312',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _commentController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '书源备注',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        // 规则测试
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '规则测试',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '输入HTML和规则，测试解析效果',
                  style: TextStyle(
                    fontSize: 12,
                    color: OpticalBusiness.muted(context, Colors.grey),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _testHtmlController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'HTML内容',
                    hintText:
                        '<dd><a href="/book/1/">书名</a><span>作者</span></dd>',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _testRuleController,
                  decoration: const InputDecoration(
                    labelText: '规则 (CSS/XPath)',
                    hintText: '//dd  或  .bookname a@text',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _runRuleTest,
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('测试'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _runBookListTest,
                      icon: const Icon(Icons.list, size: 18),
                      label: const Text('测试完整列表'),
                    ),
                  ],
                ),
                if (_testResult.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _testResult.startsWith('❌')
                          ? OpticalBusiness.dangerWash(context, Colors.red[50]!)
                          : OpticalBusiness.wash(context, Colors.green[50]!),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _testResult.startsWith('❌')
                            ? OpticalBusiness.danger(context, Colors.red[200]!)
                            : OpticalBusiness.edge(context, Colors.green[200]!),
                      ),
                    ),
                    child: Text(
                      _testResult,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchTab() {
    return ListView(
      padding: _tabContentPadding,
      children: [
        TextFormField(
          controller: _searchUrlController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '搜索URL',
            hintText: 'https://example.com/search?q={{key}}&page={{page}}',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        RuleFormEditor(
          title: '搜索规则',
          jsonString: _ruleSearchController.text,
          fields: searchRuleFields,
          onChanged: (json) => _ruleSearchController.text = json,
        ),
      ],
    );
  }

  Widget _buildBookInfoTab() {
    return ListView(
      padding: _tabContentPadding,
      children: [
        RuleFormEditor(
          title: '详情规则',
          jsonString: _ruleBookInfoController.text,
          fields: bookInfoRuleFields,
          onChanged: (json) => _ruleBookInfoController.text = json,
        ),
        const SizedBox(height: 12),
        RuleFormEditor(
          title: '发现规则',
          jsonString: _ruleExploreController.text,
          fields: exploreRuleFields,
          onChanged: (json) => _ruleExploreController.text = json,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _exploreUrlController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '发现URL',
            hintText: 'https://example.com/explore?page={{page}}',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildTocContentTab() {
    return ListView(
      padding: _tabContentPadding,
      children: [
        RuleFormEditor(
          title: '目录规则',
          jsonString: _ruleTocController.text,
          fields: tocRuleFields,
          onChanged: (json) => _ruleTocController.text = json,
        ),
        const SizedBox(height: 12),
        RuleFormEditor(
          title: '正文规则',
          jsonString: _ruleContentController.text,
          fields: contentRuleFields,
          onChanged: (json) => _ruleContentController.text = json,
        ),
      ],
    );
  }

  Widget _buildDiagnosticTab() {
    final url = _urlController.text.trim();
    final rules = <_RuleCheck>[
      _RuleCheck('书源地址', url, isUrl: true),
      _RuleCheck(
        '搜索规则',
        _ruleSearchController.text,
        subRule: _searchUrlController.text,
        subLabel: '搜索URL',
      ),
      _RuleCheck(
        '发现规则',
        _ruleExploreController.text,
        subRule: _exploreUrlController.text,
        subLabel: '发现URL',
      ),
      _RuleCheck('详情规则', _ruleBookInfoController.text),
      _RuleCheck('目录规则', _ruleTocController.text),
      _RuleCheck('正文规则', _ruleContentController.text),
      _RuleCheck('请求头', _headerController.text),
      _RuleCheck('编码', _charsetController.text),
    ];

    return ListView(
      padding: _tabContentPadding,
      children: [
        // 状态总览
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '规则配置状态',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...rules.map((r) => _buildRuleRow(r)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 快速测试
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '快速测试',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildTestButton('搜索测试', _testSearch),
                    _buildTestButton('发现测试', _testExplore),
                    _buildTestButton('详情测试', _testBookInfo),
                    _buildTestButton('目录测试', _testToc),
                    _buildTestButton('正文测试', _testContent),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRuleRow(_RuleCheck rule) {
    final hasValue = rule.value.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            hasValue
                ? Icons.check_circle
                : (rule.isUrl ? Icons.error : Icons.info_outline),
            size: 18,
            color: hasValue
                ? OpticalBusiness.accent(context, Colors.green)
                : (rule.isUrl
                      ? OpticalBusiness.danger(context, Colors.red)
                      : OpticalBusiness.warning(context, Colors.orange)),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 80,
            child: Text(
              rule.label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              hasValue
                  ? (rule.value.length > 60
                        ? '${rule.value.substring(0, 60)}...'
                        : rule.value)
                  : '未配置',
              style: TextStyle(
                fontSize: 12,
                color: hasValue
                    ? OpticalBusiness.muted(context, Colors.grey[700]!)
                    : OpticalBusiness.muted(context, Colors.grey[400]!),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestButton(String label, VoidCallback onPressed) {
    return OutlinedButton.icon(
      onPressed: _urlController.text.trim().isEmpty ? null : onPressed,
      icon: const Icon(Icons.play_arrow, size: 18),
      label: Text(label),
    );
  }

  void _testSearch() async {
    _showTestDialog('搜索测试', '正在搜索 "小说" ...', () async {
      try {
        final source = _buildCurrentSource();
        final results = await WebBook.searchBook(source: source, keyword: '小说');
        if (results.isEmpty) return '搜索无结果，请检查搜索URL和搜索规则';
        final buf = StringBuffer('找到 ${results.length} 个结果\n\n');
        for (var i = 0; i < results.length && i < 5; i++) {
          final b = results[i];
          buf.writeln('${i + 1}. ${b.name}');
          if (b.author.isNotEmpty) buf.writeln('   作者: ${b.author}');
          if (b.coverUrl?.isNotEmpty == true) buf.writeln('   封面: 已获取');
          buf.writeln();
        }
        return buf.toString().trim();
      } catch (e) {
        return '测试失败: $e';
      }
    });
  }

  void _testExplore() async {
    final ruleStr = _ruleExploreController.text.trim();
    if (ruleStr.isEmpty) {
      _showSimpleTestDialog('发现测试', '未配置发现规则');
      return;
    }
    final exploreRule = ExploreRule.fromJsonString(ruleStr);
    final exploreUrl = _exploreUrlController.text.trim();
    _showRuleTestDialog(
      title: '发现测试',
      urlHint: exploreUrl.isNotEmpty ? exploreUrl : _urlController.text.trim(),
      urlLabel: '测试 URL（发现页）',
      onTest: (testUrl, setState, addLog) async {
        addLog('正在请求: $testUrl');
        final html = await _fetchTestHtml(
          testUrl,
          _headerController.text.trim(),
        );
        if (html == null) {
          addLog('❌ 请求失败，请检查 URL 和网络');
          return;
        }
        addLog('✅ 请求成功，HTML 长度: ${html.length}');

        final bookListRule = exploreRule.bookList;
        if (bookListRule == null || bookListRule.isEmpty) {
          addLog('❌ 未配置 bookList 规则');
          return;
        }

        addLog('开始解析发现规则...\n');
        final sourceUrl = _urlController.text.trim();
        final rule = _testAnalyzer(sourceUrl);
        rule.setContent(html);

        final bookListElements = rule.getElementHtmlList(bookListRule);
        if (bookListElements.isEmpty) {
          addLog('❌ bookList 规则未匹配到任何元素');
          addLog('规则: $bookListRule');
          return;
        }
        addLog('匹配到 ${bookListElements.length} 本书\n');

        final showCount = bookListElements.length > 10
            ? 10
            : bookListElements.length;
        for (var i = 0; i < showCount; i++) {
          try {
            final bookRule = _testAnalyzer(sourceUrl);
            bookRule.setContent(bookListElements[i]);

            final name = exploreRule.name != null
                ? bookRule.getString(exploreRule.name!)
                : '';
            final author = exploreRule.author != null
                ? bookRule.getString(exploreRule.author!)
                : '';
            var bookUrl = exploreRule.bookUrl != null
                ? bookRule.getString(exploreRule.bookUrl!, isUrl: true)
                : '';
            bookUrl = UrlUtils.absolute(bookUrl, sourceUrl);

            addLog('${i + 1}. ${name.isNotEmpty ? name : "(无书名)"}');
            if (author.isNotEmpty) addLog('   作者: $author');
            if (bookUrl.isNotEmpty) {
              addLog(
                '   链接: ${bookUrl.length > 80 ? '${bookUrl.substring(0, 80)}...' : bookUrl}',
              );
            }

            if (exploreRule.coverUrl != null) {
              var coverUrl = bookRule.getString(exploreRule.coverUrl!);
              coverUrl = UrlUtils.absolute(coverUrl, sourceUrl);
              if (coverUrl.isNotEmpty) addLog('   封面: 已获取');
            }
          } catch (e) {
            addLog('${i + 1}. ❌ 解析出错: $e');
          }
        }
        if (bookListElements.length > 10) {
          addLog('\n... 共 ${bookListElements.length} 本书，仅显示前 10 本');
        }
      },
    );
  }

  void _testBookInfo() async {
    final ruleStr = _ruleBookInfoController.text.trim();
    if (ruleStr.isEmpty) {
      _showSimpleTestDialog('详情测试', '未配置详情规则');
      return;
    }
    final bookInfoRule = BookInfoRule.fromJsonString(ruleStr);
    final sourceUrl = _urlController.text.trim();
    _showRuleTestDialog(
      title: '详情测试',
      urlHint: sourceUrl,
      urlLabel: '测试 URL（书籍详情页）',
      onTest: (testUrl, setState, addLog) async {
        addLog('正在请求: $testUrl');
        final html = await _fetchTestHtml(
          testUrl,
          _headerController.text.trim(),
        );
        if (html == null) {
          addLog('❌ 请求失败，请检查 URL 和网络');
          return;
        }
        addLog('✅ 请求成功，HTML 长度: ${html.length}');

        // 保存完整 HTML 到临时文件
        try {
          final tempDir = Directory.systemTemp;
          final tempFile = File('${tempDir.path}\\legado_test_bookinfo.html');
          await tempFile.writeAsString(html);
          addLog('📁 完整源码已保存: ${tempFile.path}');
          addLog('   (可在文件管理器中打开查看)\n');
        } catch (e) {
          addLog('⚠️ 保存临时文件失败: $e\n');
        }

        addLog('开始解析详情规则...\n');

        final rule = _testAnalyzer(testUrl);
        rule.setContent(html);

        final fields = <String, String?>{
          '书名': bookInfoRule.name,
          '作者': bookInfoRule.author,
          '简介': bookInfoRule.intro,
          '最新章节': bookInfoRule.lastChapter,
          '封面URL': bookInfoRule.coverUrl,
          '目录URL': bookInfoRule.tocUrl,
          '分类': bookInfoRule.kind,
          '字数': bookInfoRule.wordCount,
        };

        for (final entry in fields.entries) {
          final fieldName = entry.key;
          final ruleValue = entry.value;
          if (ruleValue == null || ruleValue.isEmpty) {
            addLog('$fieldName: (未配置规则)');
          } else {
            try {
              var result = rule.getString(ruleValue);
              // 补全相对 URL
              if (fieldName == '封面URL' || fieldName == '目录URL') {
                result = UrlUtils.absolute(result, testUrl);
              }
              if (result.isEmpty) {
                addLog('$fieldName: ⚠️ 解析为空');
              } else {
                final display = result.length > 200
                    ? '${result.substring(0, 200)}...'
                    : result;
                addLog('$fieldName: $display');
              }
            } catch (e) {
              addLog('$fieldName: ❌ 解析出错: $e');
            }
          }
        }
      },
    );
  }

  void _testToc() async {
    final ruleStr = _ruleTocController.text.trim();
    if (ruleStr.isEmpty) {
      _showSimpleTestDialog('目录测试', '未配置目录规则');
      return;
    }
    final tocRule = TocRule.fromJsonString(ruleStr);
    final sourceUrl = _urlController.text.trim();
    _showRuleTestDialog(
      title: '目录测试',
      urlHint: sourceUrl,
      urlLabel: '测试 URL（目录页）',
      onTest: (testUrl, setState, addLog) async {
        addLog('正在请求: $testUrl');
        final html = await _fetchTestHtml(
          testUrl,
          _headerController.text.trim(),
        );
        if (html == null) {
          addLog('❌ 请求失败，请检查 URL 和网络');
          return;
        }
        addLog('✅ 请求成功，HTML 长度: ${html.length}');

        // 保存完整 HTML 到临时文件
        try {
          final tempDir = Directory.systemTemp;
          final tempFile = File('${tempDir.path}\\legado_test_toc.html');
          await tempFile.writeAsString(html);
          addLog('📁 完整源码已保存: ${tempFile.path}');
          addLog('   (可在文件管理器中打开查看)\n');
        } catch (e) {
          addLog('⚠️ 保存临时文件失败: $e\n');
        }

        addLog('开始解析目录规则...\n');

        final chapterListRule = tocRule.chapterList;
        if (chapterListRule == null || chapterListRule.isEmpty) {
          addLog('❌ 未配置 chapterList 规则');
          return;
        }

        final rule = _testAnalyzer(testUrl);
        rule.setContent(html);

        final chapterElements = rule.getElementHtmlList(chapterListRule);
        if (chapterElements.isEmpty) {
          addLog('❌ chapterList 规则未匹配到任何元素');
          addLog('规则: $chapterListRule');
          return;
        }
        addLog('匹配到 ${chapterElements.length} 个章节元素\n');

        final showCount = chapterElements.length > 10
            ? 10
            : chapterElements.length;
        for (var i = 0; i < showCount; i++) {
          try {
            final chapterRule = _testAnalyzer(testUrl);
            chapterRule.setContent(chapterElements[i]);

            final chapterName = tocRule.chapterName != null
                ? chapterRule.getString(tocRule.chapterName)
                : '';
            var chapterUrl = tocRule.chapterUrl != null
                ? chapterRule.getString(tocRule.chapterUrl, isUrl: true)
                : '';
            chapterUrl = UrlUtils.absolute(chapterUrl, testUrl);

            addLog(
              '${i + 1}. ${chapterName.isNotEmpty ? chapterName : "(无标题)"}',
            );
            if (chapterUrl.isNotEmpty) {
              addLog(
                '   URL: ${chapterUrl.length > 80 ? '${chapterUrl.substring(0, 80)}...' : chapterUrl}',
              );
            }
          } catch (e) {
            addLog('${i + 1}. ❌ 解析出错: $e');
          }
        }
        if (chapterElements.length > 10) {
          addLog('\n... 共 ${chapterElements.length} 章，仅显示前 10 章');
        }
      },
    );
  }

  void _testContent() async {
    final ruleStr = _ruleContentController.text.trim();
    if (ruleStr.isEmpty) {
      _showSimpleTestDialog('正文测试', '未配置正文规则');
      return;
    }
    final contentRule = ContentRule.fromJsonString(ruleStr);
    final sourceUrl = _urlController.text.trim();
    _showRuleTestDialog(
      title: '正文测试',
      urlHint: sourceUrl,
      urlLabel: '测试 URL（章节内容页）',
      onTest: (testUrl, setState, addLog) async {
        addLog('正在请求: $testUrl');
        final html = await _fetchTestHtml(
          testUrl,
          _headerController.text.trim(),
        );
        if (html == null) {
          addLog('❌ 请求失败，请检查 URL 和网络');
          return;
        }
        addLog('✅ 请求成功，HTML 长度: ${html.length}');

        // 保存完整 HTML 到临时文件
        try {
          final tempDir = Directory.systemTemp;
          final tempFile = File('${tempDir.path}\\legado_test_content.html');
          await tempFile.writeAsString(html);
          addLog('📁 完整源码已保存: ${tempFile.path}');
          addLog('   (可在文件管理器中打开查看)\n');
        } catch (e) {
          addLog('⚠️ 保存临时文件失败: $e\n');
        }

        addLog('开始解析正文规则...\n');

        final contentRuleStr = contentRule.content;
        if (contentRuleStr == null || contentRuleStr.isEmpty) {
          addLog('❌ 未配置 content 规则');
          return;
        }

        final rule = _testAnalyzer(testUrl);
        rule.setContent(html);

        var result = rule.getString(contentRuleStr);
        if (result.isEmpty) {
          addLog('❌ 正文规则未匹配到内容');
          addLog('规则: $contentRuleStr');
          return;
        }

        // 应用替换规则
        final replaceRegex = contentRule.replaceRegex;
        if (replaceRegex != null && replaceRegex.isNotEmpty) {
          try {
            final parts = replaceRegex.split('##');
            final pattern = parts[0];
            final replacement = parts.length > 1 ? parts[1] : '';
            final regex = RegExp(pattern, dotAll: true);
            result = result.replaceAll(regex, replacement);
          } catch (e) {
            addLog('⚠️ 替换规则执行失败: $replaceRegex');
          }
        }

        addLog('正文总长度: ${result.length} 字符\n');
        addLog('--- 正文预览 (前500字) ---\n');
        final preview = result.length > 500
            ? '${result.substring(0, 500)}...'
            : result;
        addLog(preview);
      },
    );
  }

  AnalyzeRule _testAnalyzer(String url) =>
      AnalyzeRule(baseUrl: url)..setSource({
        'bookSourceUrl': _safeControllerText(_urlController),
        'sourceUrl': _safeControllerText(_urlController),
        'bookSourceName': _safeControllerText(_nameController),
        'sourceName': _safeControllerText(_nameController),
        'jsLib': ?_jsLib,
      });

  BookSource _buildCurrentSource() {
    return BookSource(
      bookSourceUrl: _safeControllerText(_urlController),
      bookSourceName: _safeControllerText(_nameController),
      jsLib: _jsLib,
      header: _safeOptionalControllerText(_headerController),
      searchUrl: _safeOptionalControllerText(_searchUrlController),
      exploreUrl: _safeOptionalControllerText(_exploreUrlController),
      ruleSearch: _safeOptionalControllerText(_ruleSearchController),
      ruleBookInfo: _safeOptionalControllerText(_ruleBookInfoController),
      ruleToc: _safeOptionalControllerText(_ruleTocController),
      ruleContent: _safeOptionalControllerText(_ruleContentController),
      ruleExplore: _safeOptionalControllerText(_ruleExploreController),
      charset: _safeOptionalControllerText(_charsetController),
    );
  }

  String _safeControllerText(TextEditingController controller) {
    return TextSanitizer.wellFormedUtf16(controller.text.trim());
  }

  String? _safeOptionalControllerText(TextEditingController controller) {
    final value = _safeControllerText(controller);
    return value.isNotEmpty ? value : null;
  }

  void _runRuleTest() {
    final html = _testHtmlController.text.trim();
    final rule = _testRuleController.text.trim();
    if (html.isEmpty || rule.isEmpty) {
      setState(() => _testResult = '❌ 请输入HTML内容和规则');
      return;
    }
    try {
      final analyzer = AnalyzeByJSoup(html);
      if (rule.startsWith('//')) {
        // XPath
        final xpathAnalyzer = AnalyzeByXPath(html);
        final result = xpathAnalyzer.getStringFirst(rule);
        setState(() {
          _testResult = result.isEmpty
              ? '❌ XPath规则未匹配到结果\n规则: $rule'
              : '✅ 提取结果: $result';
        });
      } else {
        // CSS
        final result = analyzer.getStringFirst(rule);
        setState(() {
          _testResult = result.isEmpty
              ? '❌ CSS规则未匹配到结果\n规则: $rule'
              : '✅ 提取结果: $result';
        });
      }
    } catch (e) {
      setState(() => _testResult = '❌ 解析错误: $e');
    }
  }

  void _runBookListTest() {
    final html = _testHtmlController.text.trim();
    final rule = _testRuleController.text.trim();
    if (html.isEmpty || rule.isEmpty) {
      setState(() => _testResult = '❌ 请输入HTML内容和规则');
      return;
    }
    try {
      List<String> items;
      if (rule.startsWith('//')) {
        items = AnalyzeByXPath(html).getStringList(rule);
      } else {
        items = AnalyzeByJSoup(html).getStringList(rule);
      }

      if (items.isEmpty) {
        setState(() => _testResult = '❌ 列表规则未匹配到任何元素\n规则: $rule');
        return;
      }

      final buf = StringBuffer('✅ 匹配到 ${items.length} 个元素\n\n');
      for (var i = 0; i < items.length && i < 5; i++) {
        buf.writeln('--- 元素 ${i + 1} ---');
        buf.writeln(
          items[i].length > 200 ? '${items[i].substring(0, 200)}...' : items[i],
        );
        buf.writeln();
      }
      setState(() => _testResult = buf.toString().trim());
    } catch (e) {
      setState(() => _testResult = '❌ 解析错误: $e');
    }
  }

  Future<String?> _fetchTestHtml(String url, String? header) async {
    try {
      final headers = SourceRequestHeaders.defaultHtml();
      // 合并自定义请求头
      if (header != null && header.isNotEmpty) {
        for (final line in header.split('\n')) {
          final parts = line.split(':');
          if (parts.length >= 2) {
            headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
          }
        }
      }
      final dio = DioHelper.create();
      final response = await dio.get(
        url,
        options: Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      return response.data?.toString();
    } catch (e) {
      LogHelper.error('规则测试请求失败', error: e);
      return null;
    }
  }

  void _showRuleTestDialog({
    required String title,
    required String urlHint,
    required String urlLabel,
    required Future<void> Function(
      String testUrl,
      void Function(void Function()) setState,
      void Function(String) addLog,
    )
    onTest,
  }) {
    final urlController = TextEditingController(text: urlHint);
    final logLines = <String>[];
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: urlController,
                    decoration: InputDecoration(
                      labelText: urlLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 400),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: OpticalBusiness.wash(context, Colors.grey[100]!),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: OpticalBusiness.edge(
                            context,
                            Colors.grey[300]!,
                          ),
                        ),
                      ),
                      child: isLoading
                          ? const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 12),
                                Text('正在测试，请稍候...'),
                              ],
                            )
                          : logLines.isEmpty
                          ? Text(
                              '点击"开始测试"查看结果',
                              style: TextStyle(
                                color: OpticalBusiness.muted(
                                  context,
                                  Colors.grey,
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              child: Text(
                                logLines.join('\n'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (!isLoading)
                TextButton(
                  onPressed: () async {
                    final testUrl = urlController.text.trim();
                    if (testUrl.isEmpty) return;
                    setState(() {
                      isLoading = true;
                      logLines.clear();
                    });
                    try {
                      await SourceJsLibrary.run(
                        sourceKey: _safeControllerText(_urlController),
                        jsLib: _jsLib,
                        action: () => onTest(testUrl, setState, (msg) {
                          logLines.add(msg);
                          setState(() {});
                        }),
                      );
                    } catch (e) {
                      logLines.add('❌ 测试异常: $e');
                    }
                    if (ctx.mounted) {
                      setState(() => isLoading = false);
                    }
                  },
                  child: const Text('开始测试'),
                ),
              if (logLines.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.copy, size: 20),
                  tooltip: '复制结果',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: logLines.join('\n')));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('已复制到剪贴板'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showSimpleTestDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  void _showTestDialog(
    String title,
    String subtitle,
    Future<String> Function() testFn,
  ) {
    String? result;
    bool isLoading = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          if (isLoading && result == null) {
            testFn().then((value) {
              if (ctx.mounted) {
                setState(() {
                  result = value;
                  isLoading = false;
                });
              }
            });
          }
          return AlertDialog(
            title: Text(title),
            content: isLoading
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(subtitle),
                    ],
                  )
                : Text(
                    result ?? '无结果',
                    style: TextStyle(
                      fontSize: 13,
                      color: (result ?? '').startsWith('测试失败')
                          ? OpticalBusiness.danger(context, Colors.red)
                          : OpticalBusiness.muted(context, Colors.grey[800]!),
                    ),
                  ),
            actions: [
              if (!isLoading && result != null)
                IconButton(
                  icon: const Icon(Icons.copy, size: 20),
                  tooltip: '复制结果',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: result!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('已复制到剪贴板'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final newUrl = _safeControllerText(_urlController);
    final newName = _safeControllerText(_nameController);

    BookSource source;
    if (widget.source != null) {
      // 编辑模式：保留原 source 中不在表单里的字段
      final orig = widget.source!;
      source = orig.copyWith(
        bookSourceUrl: newUrl,
        bookSourceName: newName,
        jsLib: _jsLib,
        bookSourceGroup: _safeOptionalControllerText(_groupController),
        bookSourceComment: _safeOptionalControllerText(_commentController),
        header: _safeOptionalControllerText(_headerController),
        loginUrl: _safeOptionalControllerText(_loginUrlController),
        charset: _safeOptionalControllerText(_charsetController),
        searchUrl: _safeOptionalControllerText(_searchUrlController),
        exploreUrl: _safeOptionalControllerText(_exploreUrlController),
        ruleSearch: _safeOptionalControllerText(_ruleSearchController),
        ruleBookInfo: _safeOptionalControllerText(_ruleBookInfoController),
        ruleToc: _safeOptionalControllerText(_ruleTocController),
        ruleContent: _safeOptionalControllerText(_ruleContentController),
        ruleExplore: _safeOptionalControllerText(_ruleExploreController),
        enabled: _enabled,
        enabledExplore: _enabledExplore,
        bookSourceType: _bookSourceType,
        lastUpdateTime: DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      source = BookSource(
        bookSourceUrl: newUrl,
        bookSourceName: newName,
        jsLib: _jsLib,
        bookSourceGroup: _safeOptionalControllerText(_groupController),
        bookSourceComment: _safeOptionalControllerText(_commentController),
        header: _safeOptionalControllerText(_headerController),
        loginUrl: _safeOptionalControllerText(_loginUrlController),
        charset: _safeOptionalControllerText(_charsetController),
        searchUrl: _safeOptionalControllerText(_searchUrlController),
        exploreUrl: _safeOptionalControllerText(_exploreUrlController),
        ruleSearch: _safeOptionalControllerText(_ruleSearchController),
        ruleBookInfo: _safeOptionalControllerText(_ruleBookInfoController),
        ruleToc: _safeOptionalControllerText(_ruleTocController),
        ruleContent: _safeOptionalControllerText(_ruleContentController),
        ruleExplore: _safeOptionalControllerText(_ruleExploreController),
        enabled: _enabled,
        enabledExplore: _enabledExplore,
        bookSourceType: _bookSourceType,
        lastUpdateTime: DateTime.now().millisecondsSinceEpoch,
      );
    }

    final provider = context.read<BookSourceProvider>();

    try {
      if (widget.source != null) {
        final oldUrl = widget.source!.bookSourceUrl;
        await provider.updateSource(source, oldUrl: oldUrl);
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('书源已更新')));
      } else {
        await provider.addSource(source);
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('书源已添加')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('操作失败: $e')));
    }
  }
}

class _RuleCheck {
  final String label;
  final String value;
  final bool isUrl;
  final String? subRule;
  final String? subLabel;

  _RuleCheck(
    this.label,
    this.value, {
    this.isUrl = false,
    this.subRule,
    this.subLabel,
  });
}
