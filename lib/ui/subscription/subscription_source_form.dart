import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'subscription_moon_dialog.dart';
import 'package:drift/drift.dart' hide Column;
import '../../data/database/app_database.dart';

/// 订阅源编辑/添加表单（带标签页）
class SubscriptionSourceForm extends StatefulWidget {
  final SubscriptionSource? source; // null 表示添加模式
  final void Function(SubscriptionSourcesCompanion companion) onSave;

  const SubscriptionSourceForm({
    super.key,
    this.source,
    required this.onSave,
  });

  @override
  State<SubscriptionSourceForm> createState() => _SubscriptionSourceFormState();
}

class _SubscriptionSourceFormState extends State<SubscriptionSourceForm> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  // 基本信息
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _groupController;
  late final TextEditingController _commentController;
  late final TextEditingController _headerController;
  late final TextEditingController _sortUrlController;

  // WebView 配置
  late bool _enableJs;
  late bool _enabledCookieJar;
  late bool _loadWithBaseUrl;
  late bool _singleUrl;
  late bool _cacheFirst;
  late bool _preload;
  late bool _showWebLog;
  late final TextEditingController _injectJsController;
  late final TextEditingController _jsUrlInterceptorController;
  late final TextEditingController _styleController;

  // 文章规则
  late final TextEditingController _articleListRuleController;
  late final TextEditingController _articleTitleRuleController;
  late final TextEditingController _articleDescRuleController;
  late final TextEditingController _articleContentRuleController;
  late final TextEditingController _articleUrlRuleController;
  late final TextEditingController _articleImageRuleController;
  late final TextEditingController _articleTimeRuleController;
  late final TextEditingController _articleNextPageRuleController;

  // 高级设置
  late int _articleStyle;
  late final TextEditingController _loginUrlController;
  late final TextEditingController _loginUiController;
  late final TextEditingController _loginCheckJsController;
  late final TextEditingController _coverDecodeJsController;
  late final TextEditingController _contentWhitelistController;
  late final TextEditingController _contentBlacklistController;

  bool get isEditing => widget.source != null;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    final s = widget.source;
    _nameController = TextEditingController(text: s?.sourceName ?? '');
    _urlController = TextEditingController(text: s?.sourceUrl ?? '');
    _groupController = TextEditingController(text: s?.sourceGroup ?? '');
    _commentController = TextEditingController(text: s?.sourceComment ?? '');
    _headerController = TextEditingController(text: s?.header ?? '');
    _sortUrlController = TextEditingController(text: s?.sortUrl ?? '');

    _enableJs = s?.enableJs ?? false;
    _enabledCookieJar = s?.enabledCookieJar ?? false;
    _loadWithBaseUrl = s?.loadWithBaseUrl ?? false;
    _singleUrl = s?.singleUrl ?? false;
    _cacheFirst = s?.cacheFirst ?? false;
    _preload = s?.preload ?? false;
    _showWebLog = s?.showWebLog ?? false;
    _injectJsController = TextEditingController(text: s?.injectJs ?? '');
    _jsUrlInterceptorController = TextEditingController(
      text: s?.jsUrlInterceptor ?? '',
    );
    _styleController = TextEditingController(text: s?.style ?? '');

    _articleListRuleController = TextEditingController(text: s?.articleListRule ?? '');
    _articleTitleRuleController = TextEditingController(text: s?.articleTitleRule ?? '');
    _articleDescRuleController = TextEditingController(text: s?.articleDescriptionRule ?? '');
    _articleContentRuleController = TextEditingController(text: s?.articleContentRule ?? '');
    _articleUrlRuleController = TextEditingController(text: s?.articleUrlRule ?? '');
    _articleImageRuleController = TextEditingController(text: s?.articleImageRule ?? '');
    _articleTimeRuleController = TextEditingController(text: s?.articleTimeRule ?? '');
    _articleNextPageRuleController = TextEditingController(text: s?.articleNextPageRule ?? '');

    _articleStyle = s?.articleStyle ?? 0;
    _loginUrlController = TextEditingController(text: s?.loginUrl ?? '');
    _loginUiController = TextEditingController(text: s?.loginUi ?? '');
    _loginCheckJsController = TextEditingController(text: s?.loginCheckJs ?? '');
    _coverDecodeJsController = TextEditingController(text: s?.coverDecodeJs ?? '');
    _contentWhitelistController = TextEditingController(text: s?.contentWhitelist ?? '');
    _contentBlacklistController = TextEditingController(text: s?.contentBlacklist ?? '');
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _urlController.dispose();
    _groupController.dispose();
    _commentController.dispose();
    _headerController.dispose();
    _sortUrlController.dispose();
    _injectJsController.dispose();
    _jsUrlInterceptorController.dispose();
    _styleController.dispose();
    _articleListRuleController.dispose();
    _articleTitleRuleController.dispose();
    _articleDescRuleController.dispose();
    _articleContentRuleController.dispose();
    _articleUrlRuleController.dispose();
    _articleImageRuleController.dispose();
    _articleTimeRuleController.dispose();
    _articleNextPageRuleController.dispose();
    _loginUrlController.dispose();
    _loginUiController.dispose();
    _loginCheckJsController.dispose();
    _coverDecodeJsController.dispose();
    _contentWhitelistController.dispose();
    _contentBlacklistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SubscriptionDialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MoonThemeTokens.maybeOf(context) == null ? 560 : 580,
          maxHeight: 650,
        ),
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: SubscriptionDialogStyle.edge(context, Colors.grey[200]!))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? '编辑订阅源' : '添加订阅源',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // Tab 栏
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: SubscriptionDialogStyle.edge(context, Colors.grey[200]!))),
              ),
              child: TabBar(
                isScrollable: MoonThemeTokens.maybeOf(context) != null,
                controller: _tabController,
                labelColor: SubscriptionDialogStyle.accent(context, Colors.blue),
                unselectedLabelColor: SubscriptionDialogStyle.muted(context, Colors.grey),
                indicatorColor: SubscriptionDialogStyle.accent(context, Colors.blue),
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                unselectedLabelStyle: const TextStyle(fontSize: 13),
                tabs: const [
                  Tab(text: '基本信息'),
                  Tab(text: 'WebView'),
                  Tab(text: '文章规则'),
                  Tab(text: '高级设置'),
                ],
              ),
            ),
            // Tab 内容
            Expanded(
              child: Form(
                key: _formKey,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildBasicTab(),
                    _buildWebViewTab(),
                    _buildArticleRulesTab(),
                    _buildAdvancedTab(),
                  ],
                ),
              ),
            ),
            // 底部按钮
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: SubscriptionDialogStyle.edge(context, Colors.grey[200]!))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _handleSave,
                    child: Text(isEditing ? '保存' : '添加'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========== 基本信息 ==========

  Widget _buildBasicTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTextField(_nameController, '名称 *', '例如：我的源仓库', required: true),
          const SizedBox(height: 12),
          _buildTextField(
            _urlController, 'URL *', 'https://example.com/sources.json',
            required: true, readOnly: isEditing,
            keyboardType: TextInputType.url,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return '请输入 URL';
              if (!v.startsWith('http://') && !v.startsWith('https://')) {
                return 'URL 必须以 http:// 或 https:// 开头';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildTextField(_groupController, '分组', '例如：源仓库'),
          const SizedBox(height: 12),
          _buildTextField(_commentController, '源注释', '备注信息（可选）'),
          const SizedBox(height: 12),
          _buildTextField(_sortUrlController, '排序 URL', '多源切换地址（可选）'),
          const SizedBox(height: 12),
          _buildTextField(_headerController, '自定义请求头', 'Key: Value（每行一个）', maxLines: 3),
        ],
      ),
    );
  }

  // ========== WebView 配置 ==========

  Widget _buildWebViewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionHeader('WebView 行为'),
          SwitchListTile(
            title: const Text('启用 JavaScript'),
            subtitle: const Text('动态页面需要开启'),
            value: _enableJs,
            onChanged: (v) => setState(() => _enableJs = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('启用 Cookie 管理'),
            subtitle: const Text('保持登录状态'),
            value: _enabledCookieJar,
            onChanged: (v) => setState(() => _enabledCookieJar = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('基于 BaseURL 加载'),
            subtitle: const Text('处理相对路径资源'),
            value: _loadWithBaseUrl,
            onChanged: (v) => setState(() => _loadWithBaseUrl = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('单页模式'),
            subtitle: const Text('URL 既是源地址也是文章地址'),
            value: _singleUrl,
            onChanged: (v) => setState(() => _singleUrl = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('缓存优先'),
            subtitle: const Text('优先使用缓存内容'),
            value: _cacheFirst,
            onChanged: (v) => setState(() => _cacheFirst = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('预加载'),
            subtitle: const Text('提前加载下一页内容'),
            value: _preload,
            onChanged: (v) => setState(() => _preload = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            title: const Text('显示 Web 日志'),
            subtitle: const Text('调试时显示网页日志'),
            value: _showWebLog,
            onChanged: (v) => setState(() => _showWebLog = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          _buildSectionHeader('JavaScript 注入'),
          _buildTextField(_injectJsController, '注入 JS', '页面加载后执行的 JavaScript 代码', maxLines: 5),
          const SizedBox(height: 12),
          _buildTextField(
            _jsUrlInterceptorController,
            '跳转拦截 JS',
            '变量 url，返回 true 阻止跳转',
            maxLines: 4,
          ),
          const SizedBox(height: 12),
          _buildTextField(_styleController, '样式', '自定义 CSS 样式', maxLines: 3),
        ],
      ),
    );
  }

  // ========== 文章规则 ==========

  Widget _buildArticleRulesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionHeader('列表规则'),
          _buildTextField(_articleListRuleController, '文章列表规则', 'CSS 选择器或 XPath'),
          const SizedBox(height: 12),
          _buildTextField(_articleNextPageRuleController, '下一页规则', '分页加载规则'),
          const SizedBox(height: 16),
          _buildSectionHeader('文章属性规则'),
          _buildTextField(_articleTitleRuleController, '标题规则', '文章标题提取规则'),
          const SizedBox(height: 12),
          _buildTextField(_articleDescRuleController, '描述规则', '文章摘要/描述提取规则'),
          const SizedBox(height: 12),
          _buildTextField(_articleUrlRuleController, '链接规则', '文章链接提取规则'),
          const SizedBox(height: 12),
          _buildTextField(_articleImageRuleController, '图片规则', '文章图片提取规则'),
          const SizedBox(height: 12),
          _buildTextField(_articleTimeRuleController, '时间规则', '发布时间提取规则'),
          const SizedBox(height: 16),
          _buildSectionHeader('内容规则'),
          _buildTextField(_articleContentRuleController, '正文规则', '文章正文提取规则', maxLines: 3),
        ],
      ),
    );
  }

  // ========== 高级设置 ==========

  Widget _buildAdvancedTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionHeader('登录认证'),
          _buildTextField(_loginUrlController, '登录 URL', '需要登录的网站地址'),
          const SizedBox(height: 12),
          _buildTextField(_loginUiController, '登录界面配置', '登录表单配置（JSON 格式）', maxLines: 3),
          const SizedBox(height: 12),
          _buildTextField(_loginCheckJsController, '登录状态检查 JS', '返回 true 表示已登录，false 表示需要登录', maxLines: 3),
          const SizedBox(height: 16),
          _buildSectionHeader('文章样式'),
          DropdownButtonFormField<int>(
            initialValue: _articleStyle,
            style: MoonThemeTokens.maybeOf(context) == null
                ? null : const TextStyle(color: Colors.white),
            selectedItemBuilder: MoonThemeTokens.maybeOf(context) == null
                ? null : (context) => [
                    for (final label in ['默认样式', '样式 1', '样式 2', '样式 3'])
                      Text(label, style: TextStyle(color: MoonSubscriptionColors.of(context).ink)),
                  ],
            dropdownColor: SubscriptionDialogStyle.dropdownColor(context),
            borderRadius: SubscriptionDialogStyle.dropdownRadius(context),
            elevation: SubscriptionDialogStyle.dropdownElevation(context),
            decoration: const InputDecoration(
              labelText: '文章样式',
              border: OutlineInputBorder(),
            ),
            items: [
              AppDropdownMenuItem(value: 0, child: Text('默认样式')),
              AppDropdownMenuItem(value: 1, child: Text('样式 1')),
              AppDropdownMenuItem(value: 2, child: Text('样式 2')),
              AppDropdownMenuItem(value: 3, child: Text('样式 3')),
            ],
            onChanged: (v) => setState(() => _articleStyle = v ?? 0),
          ),
          const SizedBox(height: 16),
          _buildSectionHeader('内容处理'),
          _buildTextField(_coverDecodeJsController, '封面解密 JS', '封面图片解密代码', maxLines: 3),
          const SizedBox(height: 12),
          _buildTextField(_contentWhitelistController, '内容白名单', '只保留匹配的元素（CSS 选择器）'),
          const SizedBox(height: 12),
          _buildTextField(_contentBlacklistController, '内容黑名单', '排除匹配的元素（CSS 选择器）'),
        ],
      ),
    );
  }

  // ========== 通用组件 ==========

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: SubscriptionDialogStyle.muted(context, Colors.grey[700]!),
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    String hint, {
    bool required = false,
    bool readOnly = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        filled: readOnly,
        alignLabelWithHint: maxLines > 1,
      ),
      readOnly: readOnly,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: required
          ? (validator ?? (v) => v == null || v.trim().isEmpty ? '请输入$label' : null)
          : validator,
    );
  }

  // ========== 保存 ==========

  void _handleSave() {
    if (!_formKey.currentState!.validate()) {
      // 切换到第一个有错误的 tab
      if (_nameController.text.trim().isEmpty || _urlController.text.trim().isEmpty) {
        _tabController.animateTo(0);
      }
      return;
    }

    final companion = SubscriptionSourcesCompanion(
      sourceUrl: Value(_urlController.text.trim()),
      sourceName: Value(_nameController.text.trim()),
      sourceGroup: Value(_groupController.text.trim().isEmpty ? null : _groupController.text.trim()),
      sourceComment: Value(_commentController.text.trim().isEmpty ? null : _commentController.text.trim()),
      header: Value(_headerController.text.trim().isEmpty ? null : _headerController.text.trim()),
      sortUrl: Value(_sortUrlController.text.trim().isEmpty ? null : _sortUrlController.text.trim()),
      enableJs: Value(_enableJs),
      enabledCookieJar: Value(_enabledCookieJar),
      loadWithBaseUrl: Value(_loadWithBaseUrl),
      singleUrl: Value(_singleUrl),
      cacheFirst: Value(_cacheFirst),
      preload: Value(_preload),
      showWebLog: Value(_showWebLog),
      injectJs: Value(_injectJsController.text.trim().isEmpty ? null : _injectJsController.text.trim()),
      jsUrlInterceptor: Value(_jsUrlInterceptorController.text.trim().isEmpty ? null : _jsUrlInterceptorController.text.trim()),
      style: Value(_styleController.text.trim().isEmpty ? null : _styleController.text.trim()),
      articleStyle: Value(_articleStyle),
      articleListRule: Value(_articleListRuleController.text.trim().isEmpty ? null : _articleListRuleController.text.trim()),
      articleTitleRule: Value(_articleTitleRuleController.text.trim().isEmpty ? null : _articleTitleRuleController.text.trim()),
      articleDescriptionRule: Value(_articleDescRuleController.text.trim().isEmpty ? null : _articleDescRuleController.text.trim()),
      articleContentRule: Value(_articleContentRuleController.text.trim().isEmpty ? null : _articleContentRuleController.text.trim()),
      articleUrlRule: Value(_articleUrlRuleController.text.trim().isEmpty ? null : _articleUrlRuleController.text.trim()),
      articleImageRule: Value(_articleImageRuleController.text.trim().isEmpty ? null : _articleImageRuleController.text.trim()),
      articleTimeRule: Value(_articleTimeRuleController.text.trim().isEmpty ? null : _articleTimeRuleController.text.trim()),
      articleNextPageRule: Value(_articleNextPageRuleController.text.trim().isEmpty ? null : _articleNextPageRuleController.text.trim()),
      loginUrl: Value(_loginUrlController.text.trim().isEmpty ? null : _loginUrlController.text.trim()),
      loginUi: Value(_loginUiController.text.trim().isEmpty ? null : _loginUiController.text.trim()),
      loginCheckJs: Value(_loginCheckJsController.text.trim().isEmpty ? null : _loginCheckJsController.text.trim()),
      coverDecodeJs: Value(_coverDecodeJsController.text.trim().isEmpty ? null : _coverDecodeJsController.text.trim()),
      contentWhitelist: Value(_contentWhitelistController.text.trim().isEmpty ? null : _contentWhitelistController.text.trim()),
      contentBlacklist: Value(_contentBlacklistController.text.trim().isEmpty ? null : _contentBlacklistController.text.trim()),
    );

    widget.onSave(companion);
  }
}
