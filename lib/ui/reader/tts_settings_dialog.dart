import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/app_constants.dart';
import '../../providers/tts_provider.dart' show TtsProvider, TtsEngineMode;
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

/// Moon 专用展示层；沿用 Provider 的参数、语音、引擎与即时生效行为。
Future<void> showMoonTtsSettings(
  BuildContext context,
  TtsProvider provider, {
  GlobalKey? surfaceKey,
  VoidCallback? onLayout,
}) {
  final controls = context.findRenderObject()! as RenderBox;
  final navigator = Navigator.of(context, rootNavigator: true);
  return showDialog<void>(
    context: context,
    barrierColor: ReaderChromeColors.ttsSettingsBarrier,
    builder: (_) => LayoutBuilder(
      builder: (context, constraints) {
        final overlay =
            navigator.overlay!.context.findRenderObject()! as RenderBox;
        // Measure the existing bar, including any reader menu below it.
        // Recompute during layout so resizing keeps the footer above the bar.
        final top = controls.localToGlobal(Offset.zero, ancestor: overlay).dy;
        return ChangeNotifierProvider<TtsProvider>.value(
          value: provider,
          child: _MoonTtsSettings(
            bottomClearance: (overlay.size.height - top).clamp(
              0,
              overlay.size.height,
            ),
            surfaceKey: surfaceKey,
            onLayout: onLayout,
          ),
        );
      },
    ),
  );
}

class _MoonTtsSettings extends StatefulWidget {
  const _MoonTtsSettings({
    required this.bottomClearance,
    this.surfaceKey,
    this.onLayout,
  });
  final double bottomClearance;
  final GlobalKey? surfaceKey;
  final VoidCallback? onLayout;
  @override
  State<_MoonTtsSettings> createState() => _MoonTtsSettingsState();
}

class _MoonTtsSettingsState extends State<_MoonTtsSettings> {
  final _bodyScroll = ScrollController();
  final _voicesScroll = ScrollController();
  final _menu = MenuController();
  final _engineFocus = FocusNode();
  final _footerInfoKey = GlobalKey();
  final _localFocus = FocusNode();
  final _onlineFocus = FocusNode();
  final _voiceFocus = <String, FocusNode>{};
  final _sliderFocus = <String, FocusNode>{
    for (final label in ['语速', '音调', '音量']) label: FocusNode(),
  };
  String? _focusedSlider;
  bool _reserveMenu = false;
  double _menuMaxHeight = ReaderTtsSettingsLayout.menuHeight;

  @override
  void dispose() {
    _bodyScroll.dispose();
    _voicesScroll.dispose();
    _engineFocus.dispose();
    _localFocus.dispose();
    _onlineFocus.dispose();
    for (final node in _voiceFocus.values) {
      node.dispose();
    }
    for (final node in _sliderFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  TextStyle _text(double size, {Color? color}) => TextStyle(
    fontFamily: 'Microsoft YaHei',
    fontSize: size,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: color ?? MoonReaderSettingsColors.of(context).ink,
  );

  ButtonStyle _buttonStyle({bool selected = false, double radius = 12}) =>
      ButtonStyle(
        foregroundColor: WidgetStatePropertyAll(
          MoonReaderSettingsColors.of(context).ink,
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return selected
                ? ReaderChromeColors.switchOn
                : ReaderChromeColors.pressed;
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return selected
                ? ReaderChromeColors.switchOn
                : ReaderChromeColors.hover;
          }
          return selected
              ? ReaderChromeColors.selected
              : ReaderChromeColors.pill;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: selected || states.contains(WidgetState.focused)
                ? ReaderChromeColors.selectedEdge
                : ReaderChromeColors.edge,
          ),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
        minimumSize: const WidgetStatePropertyAll(Size.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        animationDuration: Duration.zero,
      );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final layout = ReaderTtsSettingsLayout(
      media.size,
      media.textScaler.scale(1),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ReaderTtsSettingsLayout.radius),
      ),
      insetPadding: EdgeInsets.fromLTRB(
        layout.outerHorizontal,
        ReaderTtsSettingsLayout.titleBarHeight + layout.outerVertical,
        layout.outerHorizontal,
        widget.bottomClearance + layout.outerVertical,
      ),
      constraints: BoxConstraints(
        minWidth: 0,
        maxWidth: (media.size.width * .82).clamp(
          0,
          ReaderTtsSettingsLayout.maxWidth,
        ),
        maxHeight: (media.size.height * .72).clamp(
          0,
          ReaderTtsSettingsLayout.maxHeight,
        ),
      ),
      child: ClipRRect(
        key: widget.surfaceKey,
        borderRadius: BorderRadius.circular(ReaderTtsSettingsLayout.radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: MoonReaderToolbarColors.blurSigma,
            sigmaY: MoonReaderToolbarColors.blurSigma,
          ),
          child: Container(
            key: const ValueKey('reader-tts-settings-surface'),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: MoonReaderSettingsColors.of(context).gradient,
              borderRadius: BorderRadius.circular(
                ReaderTtsSettingsLayout.radius,
              ),
              border: Border.all(color: ReaderChromeColors.edge),
            ),
            child: DefaultTextStyle(
              style: _text(layout.labelSize),
              child: Consumer<TtsProvider>(
                builder: (context, provider, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) widget.onLayout?.call();
                  });
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(layout),
                      Flexible(
                        child: Scrollbar(
                          controller: _bodyScroll,
                          child: SingleChildScrollView(
                            key: const ValueKey('reader-tts-settings-scroll'),
                            controller: _bodyScroll,
                            padding: EdgeInsets.fromLTRB(
                              layout.horizontalPadding,
                              layout.bodyPadding,
                              layout.horizontalPadding +
                                  ReaderTtsSettingsLayout.scrollbarGutter,
                              layout.bodyPadding,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _slider(
                                  layout,
                                  '语速',
                                  AppIcons.ttsRate,
                                  provider.speechRate,
                                  0,
                                  1,
                                  provider.setSpeechRate,
                                ),
                                _slider(
                                  layout,
                                  '音调',
                                  AppIcons.ttsPitch,
                                  provider.pitch,
                                  .5,
                                  2,
                                  provider.setPitch,
                                ),
                                _slider(
                                  layout,
                                  '音量',
                                  AppIcons.tts,
                                  provider.volume,
                                  0,
                                  1,
                                  provider.setVolume,
                                ),
                                _engines(layout, provider),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _footer(layout, provider),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(ReaderTtsSettingsLayout layout) => Container(
    constraints: BoxConstraints(minHeight: layout.headerHeight),
    padding: EdgeInsets.symmetric(
      horizontal: layout.horizontalPadding,
      vertical: 4,
    ),
    decoration: const BoxDecoration(
      border: Border(
        bottom: BorderSide(color: ReaderChromeColors.ttsSettingsLine),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '朗读设置',
            style: _text(
              layout.headingSize,
            ).copyWith(height: 1.35, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 24),
        SizedBox.square(
          dimension: ReaderTtsSettingsLayout.closeSize,
          child: Tooltip(
            message: '关闭朗读设置',
            child: TextButton(
              key: const ValueKey('reader-tts-settings-close'),
              style: _buttonStyle(),
              onPressed: () => Navigator.pop(context),
              child: const Icon(AppIcons.close, size: 22),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _slider(
    ReaderTtsSettingsLayout layout,
    String label,
    IconData icon,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: layout.sliderRowHeight),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: layout.sliderLabelWidth,
          height: ReaderTtsSettingsLayout.sliderHeight,
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: MoonReaderSettingsColors.of(context).ink,
              ),
              SizedBox(width: layout.iconGap),
              Text(label, style: _text(layout.labelSize)),
            ],
          ),
        ),
        SizedBox(width: layout.sliderGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: ReaderTtsSettingsLayout.sliderHeight,
                child: Semantics(
                  label: label,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onFocusChange: (focused) => setState(() {
                      if (focused) {
                        _focusedSlider = label;
                      } else if (_focusedSlider == label) {
                        _focusedSlider = null;
                      }
                    }),
                    child: DecoratedBox(
                      key: ValueKey('reader-tts-settings-focus-$label'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _focusedSlider == label
                              ? ReaderChromeColors.selectedEdge
                              : Colors.transparent,
                        ),
                      ),
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: ReaderTtsSettingsLayout.trackHeight,
                          activeTrackColor: ReaderChromeColors.progress,
                          inactiveTrackColor: ReaderChromeColors.track,
                          thumbColor: MoonReaderSettingsColors.of(context).ink,
                          overlayColor: Colors.transparent,
                          overlayShape: SliderComponentShape.noOverlay,
                          thumbShape: const _TtsSettingsThumb(),
                          tickMarkShape: SliderTickMarkShape.noTickMark,
                          showValueIndicator: ShowValueIndicator.never,
                          trackShape: const _TtsSettingsTrack(),
                        ),
                        child: Slider(
                          key: ValueKey('reader-tts-settings-$label'),
                          focusNode: _sliderFocus[label],
                          value: value.clamp(min, max),
                          min: min,
                          max: max,
                          divisions: 20,
                          padding: const EdgeInsets.symmetric(
                            horizontal: ReaderTtsSettingsLayout.thumbSize / 2,
                          ),
                          semanticFormatterCallback: (value) =>
                              value.toStringAsFixed(2),
                          onChanged: onChanged,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                '${min.toStringAsFixed(1)} – ${max.toStringAsFixed(1)}',
                style: _text(
                  layout.smallSize,
                  color: MoonReaderSettingsColors.of(context).secondary,
                ).copyWith(height: 1.4),
              ),
            ],
          ),
        ),
        SizedBox(width: layout.sliderGap),
        SizedBox(
          width: layout.sliderValueWidth,
          height: ReaderTtsSettingsLayout.sliderHeight,
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              value.toStringAsFixed(2),
              style: _text(layout.labelSize),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _setMode(TtsProvider provider, TtsEngineMode mode) async {
    if (mode == provider.engineMode) return;
    final engines = provider.getAvailableOnlineEngines();
    if (mode == TtsEngineMode.online && engines.isEmpty) {
      await showDialog<void>(
        context: context,
        barrierColor: ReaderChromeColors.ttsSettingsAlertBarrier,
        builder: (context) => Dialog(
          constraints: const BoxConstraints(
            minWidth: ReaderTtsSettingsLayout.alertWidth,
            maxWidth: ReaderTtsSettingsLayout.alertWidth,
          ),
          insetPadding: const EdgeInsets.all(24),
          backgroundColor: MoonThemeTokens.of(context).surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              ReaderTtsSettingsLayout.alertRadius,
            ),
            side: const BorderSide(color: ReaderChromeColors.edge),
          ),
          child: Padding(
            key: const ValueKey('reader-tts-settings-unconfigured'),
            padding: const EdgeInsets.all(ReaderTtsSettingsLayout.alertPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '引擎未配置',
                  style: _text(
                    ReaderTtsSettingsLayout.alertHeadingSize,
                  ).copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                Text(
                  '请先在“朗读设置”中添加在线引擎',
                  style: _text(
                    ReaderTtsSettingsLayout.alertBodySize,
                  ).copyWith(height: 1.7),
                ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: _buttonStyle(selected: true).copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      '知道了',
                      style: _text(ReaderTtsSettingsLayout.alertBodySize),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }
    await provider.setEngineMode(
      mode,
      engineName: mode == TtsEngineMode.online ? engines.first : null,
    );
  }

  Widget _engines(ReaderTtsSettingsLayout layout, TtsProvider provider) =>
      Padding(
        padding: EdgeInsets.only(top: layout.engineTopGap),
        child: Container(
          padding: EdgeInsets.only(top: layout.engineTopPadding),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: ReaderChromeColors.ttsSettingsLine),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    AppIcons.settings,
                    size: 20,
                    color: MoonReaderSettingsColors.of(context).ink,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '朗读引擎',
                    style: _text(layout.labelSize).copyWith(height: 1.4),
                  ),
                ],
              ),
              SizedBox(height: layout.engineHeadingGap),
              Row(
                children: [
                  Expanded(
                    child: _modeButton(
                      layout,
                      provider,
                      TtsEngineMode.local,
                      '系统语音',
                      AppIcons.localBook,
                      _localFocus,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _modeButton(
                      layout,
                      provider,
                      TtsEngineMode.online,
                      '在线引擎',
                      AppIcons.onlineBook,
                      _onlineFocus,
                    ),
                  ),
                ],
              ),
              SizedBox(height: layout.modeBottomGap),
              if (provider.engineMode == TtsEngineMode.local)
                _voices(layout, provider)
              else
                _onlineEngines(layout, provider),
            ],
          ),
        ),
      );

  Widget _modeButton(
    ReaderTtsSettingsLayout layout,
    TtsProvider provider,
    TtsEngineMode mode,
    String label,
    IconData icon,
    FocusNode node,
  ) {
    final selected = provider.engineMode == mode;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
                  event.logicalKey == LogicalKeyboardKey.arrowRight)) {
            final next = mode == TtsEngineMode.local
                ? TtsEngineMode.online
                : TtsEngineMode.local;
            (next == TtsEngineMode.local ? _localFocus : _onlineFocus)
                .requestFocus();
            _setMode(provider, next);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: layout.modeHeight),
          child: TextButton(
            key: ValueKey('reader-tts-settings-mode-${mode.name}'),
            focusNode: node,
            style: _buttonStyle(selected: selected).copyWith(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
            onPressed: () => _setMode(provider, mode),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: _text(layout.labelSize).copyWith(height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(ReaderTtsSettingsLayout layout, String label) => Container(
    key: ValueKey('reader-tts-settings-$label'),
    height: layout.voiceListHeight,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: ReaderChromeColors.ttsSettingsWell,
      borderRadius: BorderRadius.circular(ReaderTtsSettingsLayout.listRadius),
      border: Border.all(color: ReaderChromeColors.edge),
    ),
    child: Text(
      label,
      style: _text(
        layout.labelSize,
        color: MoonReaderSettingsColors.of(context).secondary,
      ),
    ),
  );

  Widget _voices(ReaderTtsSettingsLayout layout, TtsProvider provider) {
    final voices = provider.availableVoices;
    if (voices.isEmpty) return _empty(layout, '加载中...');
    // 保留原弹层的首次默认选择；回调执行前复核，避免过期快照覆盖新选择。
    if (provider.selectedVoice == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            provider.engineMode != TtsEngineMode.local ||
            provider.selectedVoice != null ||
            provider.availableVoices.isEmpty) {
          return;
        }
        provider.setVoice(provider.availableVoices.first);
      });
    }
    final selected = provider.selectedVoice?['name']?.toString();
    return Container(
      key: const ValueKey('reader-tts-settings-voices'),
      height: layout.voiceListHeight,
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ReaderChromeColors.ttsSettingsWell,
        borderRadius: BorderRadius.circular(ReaderTtsSettingsLayout.listRadius),
        border: Border.all(color: ReaderChromeColors.edge),
      ),
      child: Scrollbar(
        controller: _voicesScroll,
        child: Padding(
          padding: const EdgeInsets.only(
            right: ReaderTtsSettingsLayout.scrollbarGutter,
          ),
          child: ListView.builder(
            controller: _voicesScroll,
            padding: EdgeInsets.zero,
            itemCount: voices.length,
            itemBuilder: (context, index) {
              final voice = voices[index];
              final name = voice['name']?.toString() ?? '未知';
              final locale = voice['locale']?.toString() ?? '';
              final focus = _voiceFocus.putIfAbsent(
                '$index:$name:$locale',
                FocusNode.new,
              );
              final chosen = name == selected;
              return Semantics(
                selected: chosen,
                inMutuallyExclusiveGroup: true,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (_, event) {
                    if (event is! KeyDownEvent) return KeyEventResult.ignored;
                    final direction =
                        event.logicalKey == LogicalKeyboardKey.arrowDown
                        ? 1
                        : event.logicalKey == LogicalKeyboardKey.arrowUp
                        ? -1
                        : 0;
                    if (direction == 0) return KeyEventResult.ignored;
                    final next = (index + direction).clamp(
                      0,
                      voices.length - 1,
                    );
                    provider.setVoice(voices[next]);
                    final nextVoice = voices[next];
                    final nextKey =
                        '$next:${nextVoice['name'] ?? '未知'}:${nextVoice['locale'] ?? ''}';
                    _voiceFocus[nextKey]?.requestFocus();
                    return KeyEventResult.handled;
                  },
                  child: TextButton(
                    key: ValueKey('reader-tts-settings-voice-$index'),
                    focusNode: focus,
                    style: _buttonStyle(selected: chosen, radius: 11).copyWith(
                      minimumSize: WidgetStatePropertyAll(
                        Size(0, layout.voiceHeight),
                      ),
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      side: WidgetStateProperty.resolveWith(
                        (states) => BorderSide(
                          color: chosen || states.contains(WidgetState.focused)
                              ? ReaderChromeColors.selectedEdge
                              : Colors.transparent,
                        ),
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => chosen
                            ? ReaderChromeColors.selected
                            : (states.contains(WidgetState.hovered) ||
                                  states.contains(WidgetState.focused))
                            ? ReaderChromeColors.hover
                            : Colors.transparent,
                      ),
                    ),
                    onPressed: () => provider.setVoice(voice),
                    child: Row(
                      children: [
                        const Icon(AppIcons.ttsVoice, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                name,
                                style: _text(
                                  layout.voiceSize,
                                ).copyWith(height: 1.4),
                              ),
                              if (locale.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  locale == 'zh-CN' ? '中文（简体，中国）' : locale,
                                  style: _text(
                                    layout.smallSize,
                                    color: MoonReaderSettingsColors.of(
                                      context,
                                    ).secondary,
                                  ).copyWith(height: 1.4),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (chosen) ...[
                          const SizedBox(width: 16),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: MoonReaderSettingsColors.of(context).ink,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              AppIcons.ttsCheck,
                              size: 19,
                              color: ReaderChromeColors.selected,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _onlineEngines(ReaderTtsSettingsLayout layout, TtsProvider provider) {
    final engines = provider.getAvailableOnlineEngines();
    if (engines.isEmpty) return _empty(layout, '无可用引擎');
    final current = provider.currentOnlineEngine;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: _reserveMenu
            ? (layout.modeHeight + ReaderTtsSettingsLayout.menuHeight + 36) *
                  MediaQuery.textScalerOf(context).scale(1)
            : layout.modeHeight + 28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '选择在线引擎',
            style: _text(
              layout.smallSize,
              color: MoonReaderSettingsColors.of(context).secondary,
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) => MenuAnchor(
              controller: _menu,
              childFocusNode: _engineFocus,
              consumeOutsideTap: true,
              onClose: () {
                if (mounted && _reserveMenu) {
                  setState(() => _reserveMenu = false);
                }
              },
              crossAxisUnconstrained: false,
              alignmentOffset: const Offset(0, 4),
              style: MenuStyle(
                backgroundColor: const WidgetStatePropertyAll(
                  ReaderChromeColors.ttsSettingsMenu,
                ),
                surfaceTintColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                shadowColor: const WidgetStatePropertyAll(Colors.transparent),
                elevation: const WidgetStatePropertyAll(0),
                padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
                fixedSize: WidgetStatePropertyAll(
                  Size.fromWidth(constraints.maxWidth),
                ),
                maximumSize: WidgetStatePropertyAll(
                  Size(constraints.maxWidth, _menuMaxHeight),
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: ReaderChromeColors.selectedEdge),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ReaderTtsSettingsLayout.controlRadius,
                    ),
                  ),
                ),
              ),
              menuChildren: engines
                  .map(
                    (name) => MenuItemButton(
                      key: ValueKey('reader-tts-settings-engine-$name'),
                      style: _buttonStyle(selected: name == current, radius: 8)
                          .copyWith(
                            foregroundColor: const WidgetStatePropertyAll(
                              Colors.white,
                            ),
                            minimumSize: const WidgetStatePropertyAll(
                              Size(0, ReaderTtsSettingsLayout.menuRowHeight),
                            ),
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            backgroundColor: WidgetStateProperty.resolveWith(
                              (states) => name == current
                                  ? ReaderChromeColors.selected
                                  : states.contains(WidgetState.hovered) ||
                                        states.contains(WidgetState.focused)
                                  ? ReaderChromeColors.ttsSettingsMenuHover
                                  : Colors.transparent,
                            ),
                            side: WidgetStatePropertyAll(
                              BorderSide(
                                color: name == current
                                    ? ReaderChromeColors.selectedEdge
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                      trailingIcon: name == current
                          ? const Icon(AppIcons.ttsCheck, size: 20)
                          : null,
                      onPressed: () => provider.setEngineMode(
                        TtsEngineMode.online,
                        engineName: name,
                      ),
                      child: Text(
                        name,
                        style: _text(
                          layout.smallSize,
                          color: Colors.white,
                        ).copyWith(height: 1.4),
                      ),
                    ),
                  )
                  .toList(),
              builder: (context, controller, _) => CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                      _toggleMenu(),
                },
                child: TextButton(
                  key: const ValueKey('reader-tts-settings-online-menu'),
                  focusNode: _engineFocus,
                  style: _buttonStyle().copyWith(
                    minimumSize: WidgetStatePropertyAll(
                      Size(0, layout.modeHeight),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    backgroundColor: const WidgetStatePropertyAll(
                      MoonReaderSettingsColors.dropdownField,
                    ),
                  ),
                  onPressed: _toggleMenu,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          current != null && engines.contains(current)
                              ? current
                              : '选择在线引擎',
                          style: _text(layout.voiceSize),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(AppIcons.readerExpand, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleMenu() async {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    if (_reserveMenu) return;
    // 为菜单留出滚动空间；按实际页脚位置限制高度，窄窗不越过面板底边。
    setState(() => _reserveMenu = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await Scrollable.ensureVisible(_engineFocus.context!, alignment: 0);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final field = _engineFocus.context!.findRenderObject()! as RenderBox;
    final footer =
        _footerInfoKey.currentContext!.findRenderObject()! as RenderBox;
    final room =
        footer.localToGlobal(Offset.zero).dy -
        field.localToGlobal(Offset(0, field.size.height)).dy -
        16;
    setState(
      () => _menuMaxHeight = room.clamp(
        1,
        ReaderTtsSettingsLayout.menuHeight *
            MediaQuery.textScalerOf(context).scale(1),
      ),
    );
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) _menu.open();
  }

  Widget _footer(ReaderTtsSettingsLayout layout, TtsProvider provider) {
    final String label;
    if (provider.engineMode == TtsEngineMode.local) {
      final name = provider.selectedVoice?['name']?.toString();
      label = provider.availableVoices.isEmpty
          ? '加载中...'
          : '当前选择：${name ?? provider.availableVoices.first['name'] ?? '未知'}';
    } else {
      label = provider.getAvailableOnlineEngines().isEmpty
          ? '无可用引擎'
          : '当前选择：${provider.currentOnlineEngine ?? '选择在线引擎'}';
    }
    return Container(
      key: const ValueKey('reader-tts-settings-footer'),
      constraints: const BoxConstraints(minHeight: 40),
      padding: EdgeInsets.symmetric(
        horizontal: layout.horizontalPadding,
        vertical: 8,
      ),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: ReaderChromeColors.ttsSettingsLine),
        ),
      ),
      child: Row(
        key: _footerInfoKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              AppIcons.info,
              color: MoonReaderSettingsColors.of(context).ink,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: _text(layout.smallSize))),
        ],
      ),
    );
  }
}

/// 紧凑轨道；拇指位置仍由原生 Slider 的输入与无障碍逻辑计算。
class _TtsSettingsTrack extends RoundedRectSliderTrackShape {
  const _TtsSettingsTrack();
  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    const inset = ReaderTtsSettingsLayout.thumbSize / 2;
    final track = Rect.fromLTWH(
      offset.dx - inset,
      offset.dy +
          (parentBox.size.height - ReaderTtsSettingsLayout.trackHeight) / 2,
      parentBox.size.width + inset * 2,
      ReaderTtsSettingsLayout.trackHeight,
    );
    final rounded = RRect.fromRectAndRadius(
      track,
      const Radius.circular(ReaderTtsSettingsLayout.trackHeight / 2),
    );
    context.canvas.drawRRect(
      rounded,
      Paint()..color = ReaderChromeColors.track,
    );
    context.canvas.save();
    context.canvas.clipRRect(rounded);
    context.canvas.drawRect(
      Rect.fromLTRB(
        textDirection == TextDirection.ltr ? track.left : thumbCenter.dx,
        track.top,
        textDirection == TextDirection.ltr ? thumbCenter.dx : track.right,
        track.bottom,
      ),
      Paint()..color = ReaderChromeColors.progress,
    );
    context.canvas.restore();
  }
}

/// 与批准 HTML 一致的22px圆形拇指：5px蓝环／白心，无阴影。
class _TtsSettingsThumb extends SliderComponentShape {
  const _TtsSettingsThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(ReaderTtsSettingsLayout.thumbSize);
  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    const radius = ReaderTtsSettingsLayout.thumbSize / 2;
    context.canvas.drawCircle(
      center,
      radius,
      Paint()..color = ReaderChromeColors.thumbRing,
    );
    context.canvas.drawCircle(
      center,
      radius - ReaderTtsSettingsLayout.thumbBorder,
      Paint()..color = ReaderChromeColors.ink,
    );
  }
}
