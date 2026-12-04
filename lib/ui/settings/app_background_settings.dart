import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/read_config_provider.dart';
import '../theme/app_background.dart';
import '../theme/app_background_config.dart';
import '../theme/app_theme.dart';
import '../theme/moon_theme.dart';
import '../theme/app_icons.dart';

class AppBackgroundSettingsPage extends StatefulWidget {
  const AppBackgroundSettingsPage({super.key});

  @override
  State<AppBackgroundSettingsPage> createState() =>
      _AppBackgroundSettingsPageState();
}

class _AppBackgroundSettingsPageState extends State<AppBackgroundSettingsPage> {
  double? _pendingDim;
  bool _saving = false;

  Future<void> _useMoonTheme() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<ReadConfigProvider>().setAppVisualProfile(
        AppVisualProfile.moonHiddenSea,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('外观设置未能保存，请重试')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save(AppBackgroundConfig config) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<ReadConfigProvider>().setAppBackground(config);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('背景设置未能保存，请重试')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseImage() async {
    try {
      await _pickImage();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法打开图片选择器，请稍后重试')));
      }
    }
  }

  Future<void> _pickImage() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp'],
      dialogTitle: '选择应用背景图片',
    );
    if (!mounted || picked?.path == null) return;
    // Keep the selected file in place. The app stores its path, never edits it.
    final path = picked!.path!;
    if (!await File(path).exists()) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('图片文件已不存在，请重新选择')));
      }
      return;
    }
    if (!mounted) return;
    final provider = context.read<ReadConfigProvider>();
    await _save(provider.appBackground.copyWith(userImagePath: path));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReadConfigProvider>();
    final config = provider.appBackground;
    final catalog = provider.appBackgroundCatalog;
    final moon = provider.appVisualProfile == AppVisualProfile.moonHiddenSea;
    final preview = config.copyWith(dim: _pendingDim ?? config.dim);
    final colors = Theme.of(context).colorScheme;
    final moonColors = MoonThemeTokens.maybeOf(context);
    final layout = AppTheme.layoutOf(context);
    // The shared scene includes the window caption, not just this page's body.
    final windowAspect = MediaQuery.sizeOf(context).aspectRatio;
    Widget panel(Widget child) => moon
        ? MoonGlassPanel(padding: const EdgeInsets.all(20), child: child)
        : Card(
            child: Padding(padding: const EdgeInsets.all(20), child: child),
          );

    return Scaffold(
      backgroundColor: moonColors == null ? null : Colors.transparent,
      appBar: AppBar(title: const Text('应用背景')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: EdgeInsets.all(layout.pagePadding),
            children: [
              Text(
                '让山海成为统一的阅读风景',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '切入「月隐山海」时，会把当前图片带入全局阅读背景；之后两处可分别调整。'
                '已有单书设置和正文夜间模式保留。自选图片保留在原位置；'
                '应用背景图片失效时显示默认山水背景。',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              if (!moon) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('背景设置在「月隐山海」主题下生效。')),
                    TextButton(
                      onPressed: _saving ? null : _useMoonTheme,
                      child: const Text('使用月隐山海'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '背景预览',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.center,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 320 * windowAspect,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            layout.controlRadius,
                          ),
                          child: AspectRatio(
                            aspectRatio: windowAspect,
                            child: AppBackgroundImage(
                              key: const ValueKey('app-background-preview'),
                              config: preview,
                              catalog: catalog,
                              showFallbackNotice: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '按当前窗口比例预览',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final entry in catalog.backgrounds)
                          SizedBox(
                            width: 188,
                            child: Semantics(
                              selected:
                                  config.userImagePath == null &&
                                  config.backgroundId == entry.id,
                              button: true,
                              child: InkWell(
                                key: ValueKey('app-background-${entry.id}'),
                                borderRadius: BorderRadius.circular(12),
                                onTap: _saving
                                    ? null
                                    : () => _save(
                                        config.copyWith(
                                          backgroundId: entry.id,
                                          userImagePath: null,
                                        ),
                                      ),
                                child: Column(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color:
                                              config.userImagePath == null &&
                                                  config.backgroundId ==
                                                      entry.id
                                              ? colors.primary
                                              : colors.outlineVariant,
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.all(3),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: AppBackgroundImage(
                                            config: catalog.defaults.copyWith(
                                              backgroundId: entry.id,
                                              dim: 0,
                                            ),
                                            catalog: catalog,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(entry.name),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        SizedBox(
                          width: 188,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _saving ? null : _chooseImage,
                                icon: const Icon(AppIcons.imageAdd),
                                label: const Text('选择本地图片'),
                              ),
                              if (config.userImagePath != null) ...[
                                Text(
                                  config.userImagePath!
                                      .split(RegExp(r'[/\\]'))
                                      .last,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                TextButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _save(
                                          config.copyWith(userImagePath: null),
                                        ),
                                  child: const Text('移除自选背景'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '显示方式',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final fit in AppBackgroundFit.values)
                          ChoiceChip(
                            label: Text(fit.label),
                            selected: config.fit == fit,
                            onSelected: _saving
                                ? null
                                : (_) => _save(config.copyWith(fit: fit)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(switch (config.fit) {
                      AppBackgroundFit.cover => '等比铺满窗口，不留边；超出边缘的画面会被裁切。',
                      AppBackgroundFit.contain => '完整保留图片，不裁切；窗口比例不同时会留边。',
                      AppBackgroundFit.fill => '填满窗口，不留边；图片可能被拉伸变形。',
                    }, style: TextStyle(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Text(
                          '背景明暗',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        Text(
                          preview.dim == 0
                              ? '原始亮度'
                              : preview.dim > 0
                              ? '暗化 ${(preview.dim * 100).round()}%'
                              : '提亮 ${(-preview.dim * 100).round()}%',
                        ),
                      ],
                    ),
                    Slider(
                      key: const ValueKey('app-background-dim'),
                      min: -.3,
                      max: .7,
                      divisions: 20,
                      value: preview.dim,
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _pendingDim = value),
                      onChangeEnd: (value) async {
                        await _save(config.copyWith(dim: value));
                        if (mounted) setState(() => _pendingDim = null);
                      },
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [Text('更明亮'), Text('更深沉')],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _save(catalog.defaults),
                        icon: const Icon(AppIcons.reset),
                        label: const Text('恢复默认背景设置'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
