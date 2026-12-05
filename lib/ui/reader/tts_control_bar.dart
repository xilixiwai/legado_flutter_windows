import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/moon_theme.dart';
import 'tts_settings_dialog.dart';
import '../../providers/tts_provider.dart'
    show TtsProvider, TtsState, TtsEngineMode;

class TtsControlBar extends StatelessWidget {
  final VoidCallback onHide;
  final Future<void> Function(BuildContext, TtsProvider)? onShowMoonSettings;

  const TtsControlBar({
    super.key,
    required this.onHide,
    this.onShowMoonSettings,
  });

  @override
  Widget build(BuildContext context) {
    final moon = MoonThemeTokens.maybeOf(context);
    return Consumer<TtsProvider>(
      builder: (context, provider, child) {
        if (provider.state == TtsState.stopped) {
          return const SizedBox.shrink();
        }

        if (moon != null) {
          if (provider.sentences.isEmpty && !provider.isPreparing) {
            return const SizedBox.shrink();
          }
          return _MoonTtsControls(
            provider: provider,
            onHide: onHide,
            onSettings: () => _showSettings(context, provider),
          );
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: moon?.surface ?? Colors.black87,
            boxShadow: [
              BoxShadow(
                color: moon?.shadow ?? Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildProgressBar(context, provider),
              const SizedBox(height: 8),
              _buildControls(context, provider),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(BuildContext context, TtsProvider provider) {
    final moon = MoonThemeTokens.maybeOf(context);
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
          style: TextStyle(color: moon?.muted ?? Colors.white70, fontSize: 12),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: moon?.edge ?? Colors.white24,
            valueColor: AlwaysStoppedAnimation<Color>(
              moon?.accent ??
                  (provider.isPreparing ? Colors.orange : Colors.blue),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, TtsProvider provider) {
    final isPreparing = provider.isPreparing;
    final ink = MoonThemeTokens.maybeOf(context)?.ink ?? Colors.white;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          icon: Icon(Icons.skip_previous, color: ink),
          onPressed: isPreparing ? null : provider.skipPrevious,
          tooltip: '上一句',
        ),
        IconButton(
          icon: Icon(
            provider.isPlaying ? Icons.pause : Icons.play_arrow,
            color: ink,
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
          icon: Icon(Icons.skip_next, color: ink),
          onPressed: isPreparing ? null : provider.skipNext,
          tooltip: '下一句',
        ),
        IconButton(
          icon: Icon(
            isPreparing ? Icons.hourglass_empty : Icons.stop,
            color: ink,
          ),
          onPressed: () => provider.cancelOrStop(isPreparing: isPreparing),
          tooltip: isPreparing ? '取消合成' : '停止',
        ),
        IconButton(
          icon: Icon(Icons.settings, color: ink),
          onPressed: isPreparing
              ? null
              : () => _showSettings(context, provider),
          tooltip: '设置',
        ),
        IconButton(
          icon: Icon(Icons.keyboard_arrow_down, color: ink),
          onPressed: onHide,
          tooltip: '隐藏控制条',
        ),
      ],
    );
  }

  void _showSettings(BuildContext context, TtsProvider provider) {
    if (MoonThemeTokens.maybeOf(context) != null) {
      (onShowMoonSettings ?? showMoonTtsSettings)(context, provider);
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (context) => _TtsSettingsSheet(provider: provider),
    );
  }
}

/// 展示层只读取既有 Provider；进度没有手势，不增加跳句／合成行为。
class _MoonTtsControls extends StatelessWidget {
  const _MoonTtsControls({
    required this.provider,
    required this.onHide,
    required this.onSettings,
  });

  final TtsProvider provider;
  final VoidCallback onHide, onSettings;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(1);
    final layout = ReaderTtsLayout(media.size.width / scale);
    final preparing = provider.isPreparing;
    final total = provider.sentences.length;
    final current = total == 0
        ? 0
        : (provider.currentSentenceIndex + 1).clamp(0, total);
    final buttons = <Widget>[
      _TtsButton(
        label: '上一句',
        icon: AppIcons.readerSkipPrevious,
        layout: layout,
        onPressed: preparing ? null : provider.skipPrevious,
      ),
      _TtsButton(
        label: provider.isPlaying ? '暂停' : '继续朗读',
        icon: provider.isPlaying ? AppIcons.readerPause : AppIcons.play,
        primary: true,
        layout: layout,
        onPressed: preparing
            ? null
            : () {
                if (provider.isPlaying) {
                  provider.pause();
                } else if (provider.isPaused) {
                  provider.resume();
                }
              },
      ),
      _TtsButton(
        label: '下一句',
        icon: AppIcons.readerSkipNext,
        layout: layout,
        onPressed: preparing ? null : provider.skipNext,
      ),
      _TtsButton(
        label: preparing ? '取消合成' : '停止',
        icon: preparing ? AppIcons.readerPreparing : AppIcons.readerStop,
        layout: layout,
        onPressed: () => provider.cancelOrStop(isPreparing: preparing),
      ),
      _TtsButton(
        label: '设置',
        icon: AppIcons.settings,
        layout: layout,
        onPressed: preparing ? null : onSettings,
      ),
      _TtsButton(
        label: '隐藏',
        tooltip: '隐藏控制条',
        icon: AppIcons.readerHideTts,
        layout: layout,
        onPressed: onHide,
      ),
    ];
    Widget actionRow(List<Widget> actions) => Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) SizedBox(width: layout.actionGap),
          Expanded(child: actions[i]),
        ],
      ],
    );

    return SizedBox(
      height: layout.height,
      child: DecoratedBox(
        key: const ValueKey('reader-tts-surface'),
        decoration: BoxDecoration(
          gradient: MoonReaderSettingsColors.of(context).gradient,
          borderRadius: BorderRadius.circular(ReaderChromeLayout.panelRadius),
          border: Border.all(color: ReaderChromeColors.edge),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(ReaderChromeLayout.panelRadius),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            // HTML border-box: 边框另占 1px，不侵入内边距。
            padding: EdgeInsets.fromLTRB(
              layout.horizontalPadding + 1,
              layout.topPadding + 1,
              layout.horizontalPadding + 1,
              layout.bottomPadding + 1,
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                fontFamily: 'Microsoft YaHei',
                fontSize: layout.fontSize,
                color: MoonReaderSettingsColors.of(context).ink,
                height: 1.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: layout.progressHeight,
                    child: Row(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: scale > 1 ? 0 : layout.labelWidth,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!layout.wrapActions) ...[
                                Icon(
                                  AppIcons.read,
                                  size: layout.iconSize,
                                  color: MoonReaderSettingsColors.of(
                                    context,
                                  ).ink,
                                ),
                                SizedBox(width: layout.progressIconGap),
                              ],
                              Text(
                                '${preparing ? "合成中" : "朗读"} $current/$total',
                                maxLines: 1,
                                style: preparing
                                    ? TextStyle(
                                        color: MoonReaderSettingsColors.of(
                                          context,
                                        ).secondary,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: layout.progressGap),
                        Expanded(
                          child: _TtsProgress(
                            current: current,
                            total: total,
                            preparing: preparing,
                          ),
                        ),
                        SizedBox(width: layout.progressGap),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: scale > 1 ? 0 : layout.currentWidth,
                          ),
                          child: Text(
                            '当前句：$current / $total',
                            maxLines: 1,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: layout.rowGap),
                  Expanded(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: ReaderChromeColors.pillEdge),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(top: layout.actionPadding + 1),
                        child: layout.wrapActions
                            ? Column(
                                children: [
                                  Expanded(
                                    child: actionRow(buttons.sublist(0, 3)),
                                  ),
                                  SizedBox(height: layout.actionGap),
                                  Expanded(
                                    child: actionRow(buttons.sublist(3)),
                                  ),
                                ],
                              )
                            : actionRow(buttons),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TtsProgress extends StatelessWidget {
  const _TtsProgress({
    required this.current,
    required this.total,
    required this.preparing,
  });
  final int current, total;
  final bool preparing;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '句子朗读进度，只读',
    value: '$current / $total',
    child: SizedBox(
      key: const ValueKey('reader-tts-progress'),
      height: ReaderTtsLayout.thumbSize,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final filled = total == 0
              ? 0.0
              : constraints.maxWidth * current / total;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: ReaderTtsLayout.trackHeight,
                decoration: BoxDecoration(
                  color: ReaderChromeColors.track,
                  borderRadius: BorderRadius.circular(
                    ReaderTtsLayout.trackHeight,
                  ),
                ),
              ),
              if (!preparing) ...[
                Container(
                  key: const ValueKey('reader-tts-progress-fill'),
                  width: filled,
                  height: ReaderTtsLayout.trackHeight,
                  decoration: BoxDecoration(
                    color: ReaderChromeColors.progress,
                    borderRadius: BorderRadius.circular(
                      ReaderTtsLayout.trackHeight,
                    ),
                  ),
                ),
                Positioned(
                  left: filled - ReaderTtsLayout.thumbSize / 2,
                  child: Container(
                    key: const ValueKey('reader-tts-progress-thumb'),
                    width: ReaderTtsLayout.thumbSize,
                    height: ReaderTtsLayout.thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: MoonReaderSettingsColors.of(context).ink,
                      border: Border.all(
                        color: ReaderChromeColors.thumbRing,
                        width: ReaderTtsLayout.thumbBorder,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _TtsButton extends StatelessWidget {
  const _TtsButton({
    required this.label,
    required this.icon,
    required this.layout,
    required this.onPressed,
    this.primary = false,
    this.tooltip,
  });
  final String label;
  final String? tooltip;
  final IconData icon;
  final ReaderTtsLayout layout;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? label,
    child: SizedBox(
      height: layout.buttonHeight,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          animationDuration: Duration.zero,
          splashFactory: NoSplash.splashFactory,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: const WidgetStatePropertyAll(Size.zero),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: layout.buttonPadding),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? MoonReaderSettingsColors.of(
                    context,
                  ).secondary.withValues(alpha: .48)
                : MoonReaderSettingsColors.of(context).ink,
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return ReaderChromeColors.disabled;
            }
            if (states.contains(WidgetState.pressed)) {
              return ReaderChromeColors.pressed;
            }
            final active =
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused);
            if (primary) {
              return active
                  ? ReaderChromeColors.switchOn
                  : ReaderChromeColors.selected;
            }
            return active ? ReaderChromeColors.hover : ReaderChromeColors.pill;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? ReaderChromeColors.ttsDisabledEdge
                  : primary
                  ? ReaderChromeColors.selectedEdge
                  : states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.focused)
                  ? ReaderChromeColors.edge
                  : ReaderChromeColors.pillEdge,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(layout.buttonRadius),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            TextStyle(
              fontFamily: 'Microsoft YaHei',
              fontSize: layout.fontSize,
              fontWeight: FontWeight.w400,
              height: 1.25,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: primary ? layout.primaryIconSize : layout.iconSize,
              semanticLabel: primary ? label : null,
            ),
            if (!primary) ...[
              SizedBox(width: layout.iconGap),
              Text(label, maxLines: 1),
            ],
          ],
        ),
      ),
    ),
  );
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
              items: [
                AppDropdownMenuItem(
                  value: TtsEngineMode.local,
                  child: Text('系统语音'),
                ),
                AppDropdownMenuItem(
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
            .map((name) => AppDropdownMenuItem(value: name, child: Text(name)))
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
