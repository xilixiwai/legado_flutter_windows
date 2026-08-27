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
          _buildSectionHeader('当前朗读设置', Icons.tune),
          _buildCurrentSettingsSection(),
          const Divider(height: 1),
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

  Widget _buildCurrentSettingsSection() {
    final tts = context.watch<TtsProvider>();
    final onlineEngines = tts.getAvailableOnlineEngines();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<TtsEngineMode>(
            key: ValueKey(tts.engineMode),
            initialValue: tts.engineMode,
            decoration: const InputDecoration(
              labelText: '默认朗读引擎',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(value: TtsEngineMode.local, child: Text('系统语音')),
              DropdownMenuItem(
                value: TtsEngineMode.localHq,
                child: Text('本地高质'),
              ),
              DropdownMenuItem(
                value: TtsEngineMode.online,
                child: Text('在线引擎'),
              ),
            ],
            onChanged: (mode) => _setEngineModeFromSettings(tts, mode),
          ),
          if (tts.engineMode == TtsEngineMode.online) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(tts.currentOnlineEngine),
              initialValue: onlineEngines.contains(tts.currentOnlineEngine)
                  ? tts.currentOnlineEngine
                  : null,
              decoration: const InputDecoration(
                labelText: '当前在线引擎',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              hint: const Text('选择在线引擎'),
              items: onlineEngines
                  .map(
                    (name) => DropdownMenuItem(value: name, child: Text(name)),
                  )
                  .toList(),
              onChanged: (name) {
                if (name != null) {
                  tts.setEngineMode(TtsEngineMode.online, engineName: name);
                }
              },
            ),
          ],
          if (tts.engineMode == TtsEngineMode.localHq &&
              !tts.offlineHqReady) ...[
            const SizedBox(height: 8),
            const Text(
              '本地高质模型未就绪，请先配置模型目录。',
              style: TextStyle(color: Colors.orange, fontSize: 12),
            ),
          ],
          const SizedBox(height: 8),
          _buildSliderRow(
            label: '语速',
            value: tts.speechRate,
            min: 0,
            max: 1,
            onChanged: tts.setSpeechRate,
          ),
          _buildSliderRow(
            label: '音调',
            value: tts.pitch,
            min: 0.5,
            max: 2,
            onChanged: tts.setPitch,
          ),
          _buildSliderRow(
            label: '音量',
            value: tts.volume,
            min: 0,
            max: 1,
            onChanged: tts.setVolume,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('试听'),
                onPressed: tts.isPreparing
                    ? null
                    : () => tts.speakText('这是一段朗读试听，用来检查当前语音、语速和音量。'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.stop),
                label: const Text('停止'),
                onPressed: tts.state == TtsState.stopped ? null : tts.stop,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(width: 44, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: 20,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(value.toStringAsFixed(1), textAlign: TextAlign.right),
        ),
      ],
    );
  }

  void _setEngineModeFromSettings(TtsProvider tts, TtsEngineMode? mode) {
    if (mode == null) return;
    if (mode == TtsEngineMode.online) {
      final engines = tts.getAvailableOnlineEngines();
      if (engines.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请先添加在线 TTS 引擎')));
        return;
      }
      tts.setEngineMode(
        mode,
        engineName: tts.currentOnlineEngine ?? engines.first,
      );
      return;
    }
    if (mode == TtsEngineMode.localHq && !tts.offlineHqReady) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先配置本地高质模型目录')));
      return;
    }
    tts.setEngineMode(mode);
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
          _buildOfflineSpeakerGrid(tts),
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

  static const List<Map<String, dynamic>> _offlineSpeakers = [
    {'sid': 45, 'name': 'xiaobei', 'gender': '女', 'style': '自然亲切'},
    {'sid': 47, 'name': 'xiaoni', 'gender': '女', 'style': '温柔'},
    {'sid': 49, 'name': 'xiaoxiao', 'gender': '女', 'style': '明亮'},
    {'sid': 51, 'name': 'yunjian', 'gender': '男', 'style': '沉稳'},
    {'sid': 52, 'name': 'yunxi', 'gender': '男', 'style': '温和'},
    {'sid': 53, 'name': 'yunxia', 'gender': '男', 'style': '厚重'},
  ];

  Widget _buildOfflineSpeakerGrid(TtsProvider tts) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('常用说话人', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _offlineSpeakers.map((speaker) {
              final sid = speaker['sid'] as int;
              final selected = sid == tts.selectedOfflineSid;
              return ChoiceChip(
                selected: selected,
                label: Text(
                  '${speaker['name']} · ${speaker['gender']} · SID $sid',
                ),
                onSelected: (_) => tts.selectedOfflineSid = sid,
              );
            }).toList(),
          ),
        ],
      ),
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
            // 提示文字对所有用户可见，不能放开发机的真实路径。
            hintText: r'例如 D:\TtsModel\kokoro-multi-lang-v1_0',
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
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text(
            '直连微软接口可能返回 403；稳定使用请优先添加代理预设。',
            style: TextStyle(fontSize: 12, color: Colors.orange),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.hub, color: Colors.blueGrey),
          title: const Text('Edge TTS 代理预设（推荐）'),
          subtitle: const Text('填写 HTTP 代理地址，兼容 readest / edge-tts 风格接口'),
          trailing: const Icon(Icons.add_link),
          onTap: _showEdgeProxyDialog,
        ),
        ..._edgeTtsPresets.map((preset) {
          return ListTile(
            leading: const Icon(Icons.person, color: Colors.orange),
            title: Text(preset['name']!),
            subtitle: Text('${preset['voice']!} · 直连可能 403'),
            trailing: const Icon(Icons.add_circle_outline),
            onTap: () => _addEdgeTtsPreset(preset['name']!, preset['voice']!),
          );
        }),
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
    final tts = context.watch<TtsProvider>();
    final isCurrent =
        tts.engineMode == TtsEngineMode.online &&
        tts.currentOnlineEngine == engine.name;
    final details = [
      '协议: ${engine.protocol}',
      '方法: ${engine.method}',
      if (engine.voice?.isNotEmpty == true) 'Voice: ${engine.voice}',
    ].join('  ·  ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isCurrent ? Colors.green.shade50 : null,
          child: Icon(
            isCurrent ? Icons.check : Icons.cloud,
            color: isCurrent ? Colors.green : null,
          ),
        ),
        title: Text(engine.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(engine.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(details, style: const TextStyle(fontSize: 12)),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '更多操作',
          onSelected: (action) => _handleAction(action, engine),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'use', child: Text('设为当前')),
            const PopupMenuItem(value: 'test', child: Text('试听')),
            const PopupMenuItem(value: 'edit', child: Text('编辑')),
            const PopupMenuItem(value: 'delete', child: Text('删除')),
          ],
        ),
        onTap: () => _setCurrentEngine(engine),
      ),
    );
  }

  void _handleAction(String action, OnlineTtsEngine engine) {
    switch (action) {
      case 'use':
        _setCurrentEngine(engine);
        break;
      case 'test':
        _testOnlineEngine(engine);
        break;
      case 'edit':
        _editEngine(engine);
        break;
      case 'delete':
        _deleteEngine(engine);
        break;
    }
  }

  void _setCurrentEngine(OnlineTtsEngine engine) {
    context.read<TtsProvider>().setEngineMode(
      TtsEngineMode.online,
      engineName: engine.name,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已切换到 ${engine.name}')));
  }

  Future<void> _testOnlineEngine(OnlineTtsEngine engine) async {
    final tts = context.read<TtsProvider>();
    await tts.setEngineMode(TtsEngineMode.online, engineName: engine.name);
    await tts.speakText('在线朗读试听，当前引擎是${engine.name}。');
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
  late TextEditingController _voiceController;
  late TextEditingController _headersController;
  late TextEditingController _bodyController;
  late TextEditingController _audioPathController;
  String _protocol = 'http';
  String _method = 'POST';

  @override
  void initState() {
    super.initState();
    final engine = widget.engine;
    _nameController = TextEditingController(text: engine?.name ?? '');
    _urlController = TextEditingController(text: engine?.url ?? '');
    _voiceController = TextEditingController(text: engine?.voice ?? '');
    _headersController = TextEditingController(
      text: engine?.headers.isNotEmpty == true
          ? engine!.headers.entries
                .map((e) => '${e.key}: ${e.value}')
                .join('\n')
          : '',
    );
    _bodyController = TextEditingController(text: engine?.bodyTemplate ?? '');
    _audioPathController = TextEditingController(text: engine?.audioPath ?? '');
    _protocol = engine?.protocol ?? 'http';
    _method = engine?.method ?? 'POST';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _voiceController.dispose();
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
            DropdownButtonFormField<String>(
              initialValue: _protocol,
              decoration: const InputDecoration(
                labelText: '协议',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'http', child: Text('HTTP / HTTPS')),
                DropdownMenuItem(value: 'edge', child: Text('内置 Edge TTS')),
              ],
              onChanged: (value) {
                setState(() {
                  _protocol = value ?? 'http';
                  if (_protocol == 'edge') {
                    _urlController.text = OnlineTtsService.edgeBuiltinUrl;
                    _method = 'GET';
                  }
                });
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
              controller: _voiceController,
              decoration: const InputDecoration(
                labelText: 'Voice / 说话人',
                hintText: 'zh-CN-YunxiNeural',
                border: OutlineInputBorder(),
                helperText: '请求体模板可使用 {{voice}} 或 {{voiceJson}}',
              ),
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
                helperText:
                    '支持 {{text}} {{textJson}} {{speed}} {{pitch}} {{voice}} {{voiceJson}}',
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
      protocol: _protocol,
      method: _method,
      headers: _parseHeaders(),
      bodyTemplate: _bodyController.text.trim(),
      audioPath: _audioPathController.text.trim().isNotEmpty
          ? _audioPathController.text.trim()
          : null,
      voice: _voiceController.text.trim().isNotEmpty
          ? _voiceController.text.trim()
          : null,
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
