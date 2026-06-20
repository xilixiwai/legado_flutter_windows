import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../model/subscription/subscription_parser.dart';

class AddSubscriptionDialog extends StatefulWidget {
  final Future<void> Function(String name, String url, String? group, String? header) onAdd;
  final Future<void> Function(List<SubscriptionSourceConfig> configs) onImportJson;

  const AddSubscriptionDialog({
    super.key,
    required this.onAdd,
    required this.onImportJson,
  });

  @override
  State<AddSubscriptionDialog> createState() => _AddSubscriptionDialogState();
}

class _AddSubscriptionDialogState extends State<AddSubscriptionDialog> {
  int _currentTab = 0; // 0: 手动添加, 1: JSON 导入

  // 手动添加
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();
  final _groupController = TextEditingController();
  final _headerController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isAdding = false;

  // JSON 导入
  final _jsonController = TextEditingController();
  bool _isImporting = false;
  List<SubscriptionSourceConfig>? _parsedConfigs;

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _groupController.dispose();
    _headerController.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('添加订阅源', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
                border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
              ),
              child: Row(
                children: [
                  _buildTab(0, '手动添加', Icons.edit),
                  _buildTab(1, 'JSON 导入', Icons.code),
                ],
              ),
            ),
            // 内容
            Expanded(
              child: _currentTab == 0 ? _buildManualTab() : _buildJsonTab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTab(int index, String label, IconData icon) {
    final isSelected = _currentTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _currentTab = index;
          _parsedConfigs = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? Colors.blue : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: isSelected ? Colors.blue : Colors.grey),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.blue : Colors.grey,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========== 手动添加 ==========

  Widget _buildManualTab() {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '名称 *',
                hintText: '例如：我的源仓库',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '请输入名称';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'URL *',
                hintText: 'https://example.com/sources.json',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '请输入 URL';
                }
                if (!value.startsWith('http://') && !value.startsWith('https://')) {
                  return 'URL 必须以 http:// 或 https:// 开头';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _groupController,
              decoration: const InputDecoration(
                labelText: '分组（可选）',
                hintText: '例如：源仓库',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _headerController,
              decoration: const InputDecoration(
                labelText: '自定义请求头（可选）',
                hintText: 'Key: Value（每行一个）',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isAdding ? null : _handleManualAdd,
              child: _isAdding
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('添加'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleManualAdd() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isAdding = true);

    try {
      await widget.onAdd(
        _nameController.text.trim(),
        _urlController.text.trim(),
        _groupController.text.trim().isEmpty ? null : _groupController.text.trim(),
        _headerController.text.trim().isEmpty ? null : _headerController.text.trim(),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('添加失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  // ========== JSON 导入 ==========

  Widget _buildJsonTab() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '粘贴订阅源 JSON 配置：',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _jsonController,
                  decoration: InputDecoration(
                    hintText: '[\n  {\n    "sourceName": "源仓库",\n    "sourceUrl": "http://example.com",\n    ...\n  }\n]',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste),
                      tooltip: '从剪贴板粘贴',
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          _jsonController.text = data!.text!;
                          _parseJson();
                        }
                      },
                    ),
                  ),
                  maxLines: 15,
                  onChanged: (_) => _parseJson(),
                ),
                const SizedBox(height: 12),
                if (_parsedConfigs != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green[600]),
                        const SizedBox(width: 8),
                        Text(
                          '解析成功：${_parsedConfigs!.length} 个订阅源',
                          style: TextStyle(color: Colors.green[700]),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 预览列表
                  ...(_parsedConfigs!.take(5).map((config) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.rss_feed, size: 20),
                      title: Text(config.sourceName, style: const TextStyle(fontSize: 14)),
                      subtitle: Text(config.sourceUrl, style: const TextStyle(fontSize: 12)),
                    ),
                  ))),
                  if (_parsedConfigs!.length > 5)
                    Text(
                      '... 还有 ${_parsedConfigs!.length - 5} 个',
                      style: TextStyle(color: Colors.grey[500], fontSize: 12),
                    ),
                ],
              ],
            ),
          ),
        ),
        // 底部按钮
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Colors.grey[200]!)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _parseJson,
                  child: const Text('解析'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: (_parsedConfigs == null || _parsedConfigs!.isEmpty || _isImporting)
                      ? null
                      : _handleJsonImport,
                  child: _isImporting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('导入 (${_parsedConfigs?.length ?? 0})'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _parseJson() {
    final jsonStr = _jsonController.text.trim();
    if (jsonStr.isEmpty) {
      setState(() => _parsedConfigs = null);
      return;
    }

    try {
      final configs = SubscriptionParser.parseSourceJson(jsonStr);
      setState(() => _parsedConfigs = configs.isEmpty ? null : configs);

      if (configs.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未解析到订阅源，请检查 JSON 格式'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      setState(() => _parsedConfigs = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('JSON 解析失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleJsonImport() async {
    if (_parsedConfigs == null || _parsedConfigs!.isEmpty) return;

    setState(() => _isImporting = true);

    try {
      await widget.onImportJson(_parsedConfigs!);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('成功导入 ${_parsedConfigs!.length} 个订阅源')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }
}
