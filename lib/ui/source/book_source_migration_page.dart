import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart';
import '../../data/database/book_source_migration.dart';
import '../../providers/book_source_provider.dart';

class BookSourceMigrationPage extends StatefulWidget {
  const BookSourceMigrationPage({super.key});

  @override
  State<BookSourceMigrationPage> createState() =>
      _BookSourceMigrationPageState();
}

class _BookSourceMigrationPageState extends State<BookSourceMigrationPage> {
  final _oldUrlController = TextEditingController();
  final _newUrlController = TextEditingController();
  bool _isLoading = false;
  String? _statusMessage;
  bool _isSuccess = false;

  @override
  void dispose() {
    _oldUrlController.dispose();
    _newUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('书源 URL 迁移'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInfoCard(),
            const SizedBox(height: 24),
            _buildMigrationForm(),
            const SizedBox(height: 24),
            if (_statusMessage != null) _buildStatusCard(),
            const SizedBox(height: 24),
            _buildToolsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text(
                  '书源 URL 迁移',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              '当书源的 URL 发生变化时，可以使用此功能批量更新数据库中所有相关的记录。',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              '迁移操作将更新以下数据：',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text('• 书源表 (book_sources)'),
            const Text('• 书籍表 (books) - bookUrl, tocUrl'),
            const Text('• 章节表 (chapters) - url, bookUrl'),
            const Text('• 搜索记录表 (search_books) - origin'),
            const Text('• 缓存目录重命名'),
          ],
        ),
      ),
    );
  }

  Widget _buildMigrationForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'URL 迁移',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _oldUrlController,
              decoration: const InputDecoration(
                labelText: '旧书源 URL',
                hintText: 'https://old-source.com',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: IconButton(
                    icon: const Icon(Icons.swap_vert),
                    onPressed: _swapUrls,
                    tooltip: '交换 URL',
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _newUrlController,
              decoration: const InputDecoration(
                labelText: '新书源 URL',
                hintText: 'https://new-source.com',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _performMigration,
              icon: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.swap_horiz),
              label: Text(_isLoading ? '迁移中...' : '开始迁移'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      color: _isSuccess ? Colors.green.shade50 : Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Icon(
              _isSuccess ? Icons.check_circle : Icons.error,
              color: _isSuccess ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  color: _isSuccess
                      ? Colors.green.shade700
                      : Colors.red.shade700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '数据维护工具',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _cleanSourceConfig,
              icon: const Icon(Icons.cleaning_services),
              label: const Text('清理空配置'),
            ),
            const SizedBox(height: 8),
            Text(
              '清理书源中的空字符串配置（header、loginUrl 等）',
              style: TextStyle(
                fontSize: 12,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _fixBookSourceData,
              icon: const Icon(Icons.build),
              label: const Text('修复书源数据'),
            ),
            const SizedBox(height: 8),
            Text(
              '修复书源和书籍中的 NULL 值字段',
              style: TextStyle(
                fontSize: 12,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _swapUrls() {
    final temp = _oldUrlController.text;
    _oldUrlController.text = _newUrlController.text;
    _newUrlController.text = temp;
  }

  Future<void> _performMigration() async {
    final oldUrl = _oldUrlController.text.trim();
    final newUrl = _newUrlController.text.trim();

    if (oldUrl.isEmpty || newUrl.isEmpty) {
      setState(() {
        _statusMessage = '请输入旧 URL 和新 URL';
        _isSuccess = false;
      });
      return;
    }

    if (oldUrl == newUrl) {
      setState(() {
        _statusMessage = '旧 URL 和新 URL 相同';
        _isSuccess = false;
      });
      return;
    }

    // 确认对话框
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认迁移'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('即将执行书源 URL 迁移：'),
            const SizedBox(height: 12),
            Text(
              '旧 URL: $oldUrl',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '新 URL: $newUrl',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              '此操作将更新数据库中所有相关的记录，包括书籍、章节、搜索记录等。',
              style: TextStyle(color: Colors.orange),
            ),
            const Text('是否继续？'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认迁移'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    try {
      final db = context.read<AppDatabase>();
      final migration = BookSourceMigration(db);
      await migration.migrateBookSourceUrl(oldUrl, newUrl);
      if (!mounted) return;

      // 刷新书源列表
      context.read<BookSourceProvider>().loadSources();

      setState(() {
        _statusMessage = '迁移完成！已更新书源 URL 及所有相关数据。';
        _isSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = '迁移失败: $e';
        _isSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cleanSourceConfig() async {
    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    try {
      final db = context.read<AppDatabase>();
      final migration = BookSourceMigration(db);
      await migration.cleanSourceConfig();

      setState(() {
        _statusMessage = '清理完成！已移除空字符串配置。';
        _isSuccess = true;
      });
    } catch (e) {
      setState(() {
        _statusMessage = '清理失败: $e';
        _isSuccess = false;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fixBookSourceData() async {
    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    try {
      final db = context.read<AppDatabase>();
      final migration = BookSourceMigration(db);
      await migration.fixBookSourceData();

      setState(() {
        _statusMessage = '修复完成！已将 NULL 值替换为空字符串。';
        _isSuccess = true;
      });
    } catch (e) {
      setState(() {
        _statusMessage = '修复失败: $e';
        _isSuccess = false;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }
}
