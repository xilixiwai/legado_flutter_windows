import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import 'subscription_moon_dialog.dart';
import 'package:flutter/services.dart';
import '../../model/subscription/subscription_parser.dart';

/// JSON 导入订阅源对话框
class AddSubscriptionDialog extends StatefulWidget {
  final Future<void> Function(List<SubscriptionSourceConfig> configs)
  onImportJson;

  const AddSubscriptionDialog({super.key, required this.onImportJson});

  @override
  State<AddSubscriptionDialog> createState() => _AddSubscriptionDialogState();
}

class _AddSubscriptionDialogState extends State<AddSubscriptionDialog> {
  final _jsonController = TextEditingController();
  bool _isImporting = false;
  List<SubscriptionSourceConfig>? _parsedConfigs;

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SubscriptionDialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: SubscriptionDialogStyle.edge(
                      context,
                      Colors.grey[200]!,
                    ),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.code, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '从 JSON 导入订阅源',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // 内容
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
                        hintText:
                            '[\n  {\n    "sourceName": "源仓库",\n    "sourceUrl": "http://example.com",\n    ...\n  }\n]',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.paste),
                          tooltip: '从剪贴板粘贴',
                          onPressed: () async {
                            final data = await Clipboard.getData(
                              Clipboard.kTextPlain,
                            );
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
                          color: SubscriptionDialogStyle.wash(
                            context,
                            Colors.green[50]!,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: SubscriptionDialogStyle.edge(
                              context,
                              Colors.green[200]!,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: SubscriptionDialogStyle.accent(
                                context,
                                Colors.green[600]!,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '解析成功：${_parsedConfigs!.length} 个订阅源',
                              style: TextStyle(
                                color: SubscriptionDialogStyle.accent(
                                  context,
                                  Colors.green[700]!,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // 预览列表
                      ...(_parsedConfigs!
                          .take(5)
                          .map(
                            (config) => Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.rss_feed, size: 20),
                                  title: Text(
                                    config.sourceName,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    config.sourceUrl,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ),
                          )),
                      if (_parsedConfigs!.length > 5)
                        Text(
                          '... 还有 ${_parsedConfigs!.length - 5} 个',
                          style: TextStyle(
                            color: SubscriptionDialogStyle.muted(
                              context,
                              Colors.grey[500]!,
                            ),
                            fontSize: 12,
                          ),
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
                border: Border(
                  top: BorderSide(
                    color: SubscriptionDialogStyle.edge(
                      context,
                      Colors.grey[200]!,
                    ),
                  ),
                ),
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
                      onPressed:
                          (_parsedConfigs == null ||
                              _parsedConfigs!.isEmpty ||
                              _isImporting)
                          ? null
                          : _handleJsonImport,
                      child: _isImporting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text('导入 (${_parsedConfigs?.length ?? 0})'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
          SnackBar(
            content: Text('未解析到订阅源，请检查 JSON 格式'),
            backgroundColor: BusinessVisual.warning(context, Colors.orange),
          ),
        );
      }
    } catch (e) {
      setState(() => _parsedConfigs = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('JSON 解析失败: $e'),
            backgroundColor: BusinessVisual.danger(context, Colors.red),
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
          SnackBar(
            content: Text('导入失败: $e'),
            backgroundColor: BusinessVisual.danger(context, Colors.red),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }
}
