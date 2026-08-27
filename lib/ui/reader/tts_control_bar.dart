import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/tts_provider.dart'
    show TtsProvider, TtsState, TtsEngineMode;

class TtsControlBar extends StatelessWidget {
  final VoidCallback onHide;

  const TtsControlBar({super.key, required this.onHide});

  @override
  Widget build(BuildContext context) {
    return Consumer<TtsProvider>(
      builder: (context, provider, child) {
        if (provider.state == TtsState.stopped) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black87,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildProgressBar(provider),
              const SizedBox(height: 8),
              _buildControls(context, provider),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(TtsProvider provider) {
    final total = provider.sentences.isNotEmpty
        ? provider.sentences.length
        : provider.isPreparing
        ? 0
        : 1;
    final current = provider.currentSentenceIndex + 1;
    final progress = total > 0 ? current / total : 0.0;

    final label = provider.isPreparing ? '合成中' : '朗读';

    return Row(
      children: [
        Text(
          '$label $current/$total',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.white24,
            valueColor: AlwaysStoppedAnimation<Color>(
              provider.isPreparing ? Colors.orange : Colors.blue,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, TtsProvider provider) {
    final isPreparing = provider.isPreparing;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          icon: const Icon(Icons.skip_previous, color: Colors.white),
          onPressed: isPreparing ? null : provider.skipPrevious,
          tooltip: '上一句',
        ),
        IconButton(
          icon: Icon(
            provider.isPlaying ? Icons.pause : Icons.play_arrow,
            color: Colors.white,
            size: 36,
          ),
          onPressed: isPreparing
              ? null
              : () {
                  if (provider.isPlaying) {
                    provider.pause();
                  } else if (provider.isPaused) {
                    provider.resume();
                  }
                },
        ),
        IconButton(
          icon: const Icon(Icons.skip_next, color: Colors.white),
          onPressed: isPreparing ? null : provider.skipNext,
          tooltip: '下一句',
        ),
        IconButton(
          icon: Icon(
            isPreparing ? Icons.hourglass_empty : Icons.stop,
            color: Colors.white,
          ),
          onPressed: () => provider.cancelOrStop(isPreparing: isPreparing),
          tooltip: isPreparing ? '取消合成' : '停止',
        ),
        IconButton(
          icon: const Icon(Icons.settings, color: Colors.white),
          onPressed: isPreparing
              ? null
              : () => _showSettings(context, provider),
          tooltip: '设置',
        ),
        IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
          onPressed: onHide,
          tooltip: '隐藏控制条',
        ),
      ],
    );
  }

  void _showSettings(BuildContext context, TtsProvider provider) {
    showModalBottomSheet(
      context: context,
      builder: (context) => _TtsSettingsSheet(provider: provider),
    );
  }
}

class _TtsSettingsSheet extends StatefulWidget {
  final TtsProvider provider;

  const _TtsSettingsSheet({required this.provider});

  @override
  State<_TtsSettingsSheet> createState() => _TtsSettingsSheetState();
}

class _TtsSettingsSheetState extends State<_TtsSettingsSheet> {
  late double _speechRate;
  late double _pitch;
  late double _volume;

  @override
  void initState() {
    super.initState();
    _speechRate = widget.provider.speechRate;
    _pitch = widget.provider.pitch;
    _volume = widget.provider.volume;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '朗读设置',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _buildSlider(
                label: '语速',
                value: _speechRate,
                min: 0.0,
                max: 1.0,
                onChanged: (value) {
                  setState(() => _speechRate = value);
                  widget.provider.setSpeechRate(value);
                },
              ),
              const SizedBox(height: 16),
              _buildSlider(
                label: '音调',
                value: _pitch,
                min: 0.5,
                max: 2.0,
                onChanged: (value) {
                  setState(() => _pitch = value);
                  widget.provider.setPitch(value);
                },
              ),
              const SizedBox(height: 16),
              _buildSlider(
                label: '音量',
                value: _volume,
                min: 0.0,
                max: 1.0,
                onChanged: (value) {
                  setState(() => _volume = value);
                  widget.provider.setVolume(value);
                },
              ),
              const SizedBox(height: 16),
              _buildEngineSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(width: 50, child: Text(label)),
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
          width: 40,
          child: Text(value.toStringAsFixed(1), textAlign: TextAlign.right),
        ),
      ],
    );
  }

  /// 引擎下拉 + 语音列表（整合 UI）
  Widget _buildEngineSection() {
    final provider = widget.provider;
    final onlineEngines = provider.getAvailableOnlineEngines();

    return Consumer<TtsProvider>(
      builder: (context, tts, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const Text(
              '朗读引擎',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // 引擎下拉选择
            DropdownButton<TtsEngineMode>(
              value: tts.engineMode,
              isExpanded: true,
              underline: const Divider(height: 1),
              items: const [
                DropdownMenuItem(
                  value: TtsEngineMode.local,
                  child: Text('系统语音'),
                ),
                DropdownMenuItem(
                  value: TtsEngineMode.online,
                  child: Text('在线引擎'),
                ),
              ],
              onChanged: (selected) {
                if (selected == null) return;
                if (selected == TtsEngineMode.online && onlineEngines.isEmpty) {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('引擎未配置'),
                      content: const Text('请先在"朗读设置"中添加在线引擎'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('知道了'),
                        ),
                      ],
                    ),
                  );
                  return;
                }
                if (selected == TtsEngineMode.online) {
                  tts.setEngineMode(selected, engineName: onlineEngines.first);
                } else {
                  tts.setEngineMode(selected);
                }
              },
            ),
            const SizedBox(height: 8),
            // 当前引擎的语音列表
            _buildEngineVoiceList(tts),
          ],
        );
      },
    );
  }

  /// 根据引擎类型显示不同的语音选择方式
  Widget _buildEngineVoiceList(TtsProvider provider) {
    switch (provider.engineMode) {
      case TtsEngineMode.local:
        return _buildSystemVoiceList(provider);
      case TtsEngineMode.online:
        return _buildOnlineEngineDropdown(provider);
    }
  }

  /// 系统语音列表（可点击选择）
  Widget _buildSystemVoiceList(TtsProvider provider) {
    final voices = provider.availableVoices;
    if (voices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('加载中...', style: TextStyle(color: Colors.grey)),
      );
    }

    // 自动选择第一个
    if (provider.selectedVoice == null && voices.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        provider.setVoice(voices.first);
      });
    }

    final selectedName = provider.selectedVoice?['name']?.toString();

    return SizedBox(
      height: 150,
      child: ListView(
        children: voices.map((v) {
          final name = v['name']?.toString() ?? '未知';
          final locale = v['locale']?.toString() ?? '';
          final label = locale.isNotEmpty ? '$name ($locale)' : name;
          final isSelected = name == selectedName;
          return ListTile(
            dense: true,
            title: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: isSelected ? Colors.blue : null,
                fontWeight: isSelected ? FontWeight.bold : null,
              ),
            ),
            trailing: isSelected
                ? const Icon(Icons.check, size: 18, color: Colors.blue)
                : null,
            onTap: () => provider.setVoice(v),
          );
        }).toList(),
      ),
    );
  }

  /// 在线引擎下拉
  Widget _buildOnlineEngineDropdown(TtsProvider provider) {
    final onlineEngines = provider.getAvailableOnlineEngines();
    if (onlineEngines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('无可用引擎', style: TextStyle(color: Colors.grey)),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DropdownButton<String>(
        value: provider.currentOnlineEngine,
        isExpanded: true,
        underline: const Divider(height: 1),
        hint: const Text('选择在线引擎'),
        items: onlineEngines
            .map((name) => DropdownMenuItem(value: name, child: Text(name)))
            .toList(),
        onChanged: (value) {
          if (value != null) {
            provider.setEngineMode(TtsEngineMode.online, engineName: value);
          }
        },
      ),
    );
  }
}
