import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../model/online_tts_service.dart';
import '../../providers/tts_provider.dart';

class TtsEnginePage extends StatefulWidget {
  const TtsEnginePage({super.key});

  @override
  State<TtsEnginePage> createState() => _TtsEnginePageState();
}

class _TtsEnginePageState extends State<TtsEnginePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('朗读设置'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _addEngine,
            tooltip: '添加在线引擎',
          ),
        ],
      ),
      body: ListView(
        children: [
          // ===== 本地系统语音 =====
          _buildSectionHeader('本地系统语音', Icons.volume_up),
          _buildLocalVoicesSection(),
          const Divider(height: 1),
          // ===== 本地高质引擎（新增） =====
          _buildLocalHqSection(),
          const Divider(height: 1),
          // ===== 在线引擎 =====
          _buildSectionHeader('在线 TTS 引擎', Icons.cloud),
          _buildOnlineEnginesSection(),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocalVoicesSection() {
    final tts = context.watch<TtsProvider>();
    final voices = tts.availableVoices;

    if (voices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      children: voices.map((voice) {
        final name = voice['name']?.toString() ?? '未知';
        final locale = voice['locale']?.toString() ?? '';
        final isSelected = tts.selectedVoice?['name'] == name;
        final label = locale.isNotEmpty ? '$name ($locale)' : name;

        return ListTile(
          leading: Icon(
            Icons.record_voice_over,
            color: isSelected ? Theme.of(context).primaryColor : null,
          ),
          title: Text(
            label,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : null,
              color: isSelected ? Theme.of(context).primaryColor : null,
            ),
          ),
          trailing: isSelected
              ? Icon(Icons.check, color: Theme.of(context).primaryColor)
              : null,
          onTap: () => tts.setVoice(voice),
        );
      }).toList(),
    );
  }

  Widget _buildLocalHqSection() {
    final tts = context.watch<TtsProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('本地高质引擎 (sherpa_onnx)', Icons.speed),
        ListTile(
          leading: const Icon(Icons.folder),
          title: const Text('模型目录'),
          subtitle: Text(
            tts.offlineHqModelPath ?? '未配置',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.folder_open),
          onTap: _pickModelDirectory,
        ),
        if (tts.offlineHqReady) ...[
          const ListTile(
            leading: Icon(Icons.check_circle, color: Colors.green),
            title: Text('模型已就绪'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text('说话人 SID: '),
                SizedBox(
                  width: 100,
                  child: TextField(
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    controller: TextEditingController(
                      text: tts.selectedOfflineSid.toString(),
                    ),
                    onSubmitted: (value) {
                      final sid = int.tryParse(value);
                      if (sid != null) {
                        tts.selectedOfflineSid = sid;
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '从 GitHub Releases 下载 Kokoro 模型，\n'
            '解压后选择目录，需包含 model.onnx / voices.bin / tokens.txt / lexicons / dict / espeak-ng-data',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Future<void> _pickModelDirectory() async {
    final tts = context.read<TtsProvider>();
    final controller = TextEditingController(
      text: tts.offlineHqModelPath ?? '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('模型目录路径'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText:
                'D:\\BigModel\\legado_windows\\TtsModel\\kokoro-multi-lang-v1_0',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      await tts.initOfflineHqTts(result);
      // 不需要 setState，Provider 的 notifyListeners 会自动刷新 UI
    }
  }

  Widget _buildOnlineEnginesSection() {
    context.watch<TtsProvider>();
    final engines = OnlineTtsService.engines;

    if (engines.isEmpty) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const Text('暂无在线 TTS 引擎', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('自定义引擎'),
                  onPressed: _addEngine,
                ),
              ],
            ),
          ),
          // Edge TTS 预设区域
          _buildEdgeTtsPresets(),
        ],
      );
    }

    return Column(
      children: [
        ...engines.map((engine) => _buildEngineItem(engine)),
        // 始终显示预设入口（折叠状态）
        _buildEdgeTtsPresets(),
      ],
    );
  }

  /// Edge TTS 预设引擎
  final List<Map<String, String>> _edgeTtsPresets = [
    {'name': 'Edge TTS - 晓晓（女）', 'voice': 'zh-CN-XiaoxiaoNeural'},
    {'name': 'Edge TTS - 云希（男）', 'voice': 'zh-CN-YunxiNeural'},
    {'name': 'Edge TTS - 云扬（男）', 'voice': 'zh-CN-YunyangNeural'},
    {'name': 'Edge TTS - 晓涵（女）', 'voice': 'zh-CN-XiaohanNeural'},
  ];

  Widget _buildEdgeTtsPresets() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const Icon(Icons.stars, size: 20, color: Colors.orange),
              const SizedBox(width: 8),
              Text(
                'Edge TTS 预设',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
        ..._edgeTtsPresets.map((preset) {
          return ListTile(
            leading: const Icon(Icons.person, color: Colors.orange),
            title: Text(preset['name']!),
            subtitle: Text(preset['voice']!),
            trailing: const Icon(Icons.add_circle_outline),
            onTap: () => _addEdgeTtsPreset(preset['name']!, preset['voice']!),
          );
        }),
        ListTile(
          leading: const Icon(Icons.hub, color: Colors.blueGrey),
          title: const Text('Edge TTS 代理预设'),
          subtitle: const Text('使用自定义 HTTP 代理地址'),
          trailing: const Icon(Icons.add_link),
          onTap: _showEdgeProxyDialog,
        ),
      ],
    );
  }

  Future<void> _addEdgeTtsPreset(
    String displayName,
    String voiceName, {
    String baseUrl = OnlineTtsService.edgeBuiltinUrl,
    String nameSuffix = '',
  }) async {
    final presets = OnlineTtsService.createEdgeTtsPresets(baseUrl);
    final targetPreset = presets.firstWhere(
      (p) => p.voice == voiceName,
      orElse: () => presets.first,
    );
    final engine = nameSuffix.isEmpty
        ? targetPreset
        : targetPreset.copyWith(name: '${targetPreset.name}$nameSuffix');
    await context.read<TtsProvider>().saveOnlineEngine(engine);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已添加 $displayName$nameSuffix')));
  }

  Future<void> _showEdgeProxyDialog() async {
    final controller = TextEditingController();
    final proxyUrl = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edge TTS 代理地址'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'HTTP 地址',
              hintText: 'https://example.com/tts/edge',
            ),
            keyboardType: TextInputType.url,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('添加'),
            ),
          ],
        );
      },
    ).whenComplete(controller.dispose);

    if (proxyUrl == null || proxyUrl.isEmpty || !mounted) return;
    final uri = Uri.tryParse(proxyUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入有效的 HTTP 地址')));
      return;
    }

    final presets = OnlineTtsService.createEdgeTtsPresets(proxyUrl);
    for (final preset in presets) {
      await context.read<TtsProvider>().saveOnlineEngine(
        preset.copyWith(name: '${preset.name}（代理）'),
      );
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已添加 Edge TTS 代理预设')));
  }

  Widget _buildEngineItem(OnlineTtsEngine engine) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.cloud)),
        title: Text(engine.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(engine.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('方法: ${engine.method}', style: const TextStyle(fontSize: 12)),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '更多操作',
          onSelected: (action) => _handleAction(action, engine),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'edit', child: Text('编辑')),
            const PopupMenuItem(value: 'delete', child: Text('删除')),
          ],
        ),
        onTap: () => _editEngine(engine),
      ),
    );
  }

  void _handleAction(String action, OnlineTtsEngine engine) {
    switch (action) {
      case 'edit':
        _editEngine(engine);
        break;
      case 'delete':
        _deleteEngine(engine);
        break;
    }
  }

  void _addEngine() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TtsEngineEditPage()),
    ).then((_) => setState(() {}));
  }

  void _editEngine(OnlineTtsEngine engine) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TtsEngineEditPage(engine: engine)),
    ).then((_) => setState(() {}));
  }

  void _deleteEngine(OnlineTtsEngine engine) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除引擎'),
        content: Text('确定删除引擎"${engine.name}"？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final tts = this.context.read<TtsProvider>();
              await tts.deleteOnlineEngine(engine.name);
              if (!mounted) return;
              setState(() {});
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class TtsEngineEditPage extends StatefulWidget {
  final OnlineTtsEngine? engine;

  const TtsEngineEditPage({super.key, this.engine});

  @override
  State<TtsEngineEditPage> createState() => _TtsEngineEditPageState();
}

class _TtsEngineEditPageState extends State<TtsEngineEditPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _urlController;
  late TextEditingController _headersController;
  late TextEditingController _bodyController;
  late TextEditingController _audioPathController;
  String _method = 'POST';

  @override
  void initState() {
    super.initState();
    final engine = widget.engine;
    _nameController = TextEditingController(text: engine?.name ?? '');
    _urlController = TextEditingController(text: engine?.url ?? '');
    _headersController = TextEditingController(
      text: engine?.headers.isNotEmpty == true
          ? engine!.headers.entries
                .map((e) => '${e.key}: ${e.value}')
                .join('\n')
          : '',
    );
    _bodyController = TextEditingController(text: engine?.bodyTemplate ?? '');
    _audioPathController = TextEditingController(text: engine?.audioPath ?? '');
    _method = engine?.method ?? 'POST';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _headersController.dispose();
    _bodyController.dispose();
    _audioPathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.engine != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '编辑引擎' : '添加引擎'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '引擎名称 *',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return '请输入引擎名称';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'API 地址 *',
                hintText: 'https://api.example.com/tts',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return '请输入 API 地址';
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                labelText: '请求方法',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'GET', child: Text('GET')),
                DropdownMenuItem(value: 'POST', child: Text('POST')),
              ],
              onChanged: (value) => setState(() => _method = value ?? 'POST'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _headersController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '请求头',
                hintText:
                    'Content-Type: application/json\nAuthorization: Bearer xxx',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _bodyController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: '请求体模板',
                hintText: '{"text": "{{text}}", "speed": {{speed}}}',
                border: OutlineInputBorder(),
                helperText: '支持 {{text}} {{speed}} {{pitch}} 变量',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _audioPathController,
              decoration: const InputDecoration(
                labelText: '音频数据路径',
                hintText: 'data.audio (JSON 响应中音频数据的路径)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, String> _parseHeaders() {
    final headers = <String, String>{};
    final lines = _headersController.text.split('\n');

    for (final line in lines) {
      final parts = line.split(':');
      if (parts.length >= 2) {
        headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
      }
    }

    return headers;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final engine = OnlineTtsEngine(
      name: _nameController.text.trim(),
      url: _urlController.text.trim(),
      protocol: widget.engine?.protocol ?? 'http',
      method: _method,
      headers: _parseHeaders(),
      bodyTemplate: _bodyController.text.trim(),
      audioPath: _audioPathController.text.trim().isNotEmpty
          ? _audioPathController.text.trim()
          : null,
      voice: widget.engine?.voice,
    );

    if (widget.engine != null) {
      final tts = context.read<TtsProvider>();
      await tts.deleteOnlineEngine(widget.engine!.name);
      await tts.saveOnlineEngine(engine);
    } else {
      await context.read<TtsProvider>().saveOnlineEngine(engine);
    }

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('引擎"${engine.name}"已保存')));
  }
}
