part of 'settings_page.dart';

extension _MoonAppSettings on _SettingsPageState {
  Widget _buildMoonSettingsPage({
    required List<Widget> readingExtras,
    required List<Widget> maintenanceSections,
  }) {
    final read = context.watch<ReadConfigProvider>();
    final shelf = context.watch<BookshelfProvider>();
    final private = context.watch<PrivacyModeProvider>().isPrivateMode;
    final colors = MoonAppSettingsColors.of(context);
    final config = read.globalConfig;
    final preset = ReadThemePreset.presets.where(
      (preset) =>
          preset.backgroundColor == config.backgroundColor &&
          preset.textColor == config.textColor,
    );
    final readTheme = preset.firstOrNull?.name ?? '自定义';
    final background = read.appBackground.userImagePath == null
        ? '跟随主题'
        : '自定义图片';
    final theme = Theme.of(context);
    final pageTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        onSurface: colors.ink,
        onSurfaceVariant: colors.secondary,
      ),
      textTheme: theme.textTheme.apply(
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
      iconTheme: IconThemeData(color: colors.ink, size: 24),
      dividerTheme: DividerThemeData(
        color: colors.line,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        textColor: colors.ink,
        iconColor: colors.ink,
        titleTextStyle: TextStyle(
          color: colors.ink,
          fontSize: AppSettingsLayout.labelSize,
        ),
        subtitleTextStyle: TextStyle(
          color: colors.secondary,
          fontSize: AppSettingsLayout.noteSize,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        textColor: colors.ink,
        collapsedTextColor: colors.ink,
        iconColor: colors.secondary,
        collapsedIconColor: colors.secondary,
      ),
    );

    return Theme(
      data: pageTheme,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth <= 760;
            final inset = narrow
                ? AppSettingsLayout.narrowInset
                : constraints.maxWidth <= 1100
                ? AppSettingsLayout.compactInset
                : AppSettingsLayout.inset;
            return SafeArea(
              child: ListView(
                key: const PageStorageKey('moon-app-settings-scroll'),
                padding: EdgeInsets.fromLTRB(inset, 12, inset, 28),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSettingsLayout.titleHeight,
                      ),
                      child: MoonSceneTextBacking(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(AppIcons.back),
                              tooltip: '返回',
                              color: colors.ink,
                              onPressed: () => Navigator.maybePop(context),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '设置',
                              style: TextStyle(
                                fontSize: narrow
                                    ? 26
                                    : AppSettingsLayout.titleSize,
                                fontWeight: FontWeight.w600,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _MoonSettingsSection(
                    title: '界面与外观',
                    icon: AppIcons.appearance,
                    children: [
                      ListTile(
                        leading: const Icon(AppIcons.appearance),
                        title: const Text('应用主题'),
                        subtitle: const Text('月隐山海'),
                      ),
                      _MoonSettingsRow(
                        label: '应用背景',
                        value: background,
                        thumbnail: _moonSettingsThumbnail(read),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AppBackgroundSettingsPage(),
                          ),
                        ),
                      ),
                      _MoonSettingsRow(
                        label: '应用外壳深色模式',
                        value: '只改变应用外壳，不影响正文夜间模式',
                        control: _MoonSettingsSwitch(
                          value: read.isAppDarkMode,
                          onChanged: (value) => _saveAppAppearance(
                            () => read.setAppDarkMode(value),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      _MoonTransparencySettings(
                        value: read.uiAppearance,
                        onChanged:
                            ({double? panelOpacity, bool reset = false}) =>
                                _saveAppAppearance(
                                  () => read.setUiAppearance(
                                    panelOpacity: panelOpacity,
                                    reset: reset,
                                  ),
                                ),
                      ),
                    ],
                  ),
                  _MoonSettingsSection(
                    title: '阅读设置',
                    icon: AppIcons.readingTools,
                    description: '正文外观可独立设置。',
                    children: [
                      _MoonSettingsRow(
                        label: '正文阅读主题',
                        value: readTheme,
                        onTap: () => _showReadThemePresetPicker(this.context),
                      ),
                      _MoonSettingsRow(
                        label: '章节识别规则',
                        value: '自定义规则',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const TxtTocRuleSettingsPage(),
                          ),
                        ),
                      ),
                      _MoonSettingsRow(
                        label: '字体大小',
                        value: '${config.fontSize.toInt()} 号',
                        onTap: () => _showFontSizeDialog(this.context),
                      ),
                      _MoonSettingsRow(
                        label: '行间距',
                        value: '${config.lineHeight.toStringAsFixed(1)} 倍',
                        onTap: () => _showLineHeightDialog(this.context),
                      ),
                      ExpansionTile(
                        key: const PageStorageKey('moon-more-reading-settings'),
                        title: const Text('更多阅读设置'),
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        shape: const Border(),
                        collapsedShape: const Border(),
                        children: readingExtras,
                      ),
                    ],
                  ),
                  _MoonSettingsSection(
                    title: '书架设置',
                    icon: AppIcons.gridView,
                    children: [
                      _MoonSettingsRow(
                        label: '书架布局',
                        value: shelf.viewMode == BookshelfView.grid
                            ? '网格模式'
                            : '列表模式',
                        onTap: () => _showLayoutPicker(this.context),
                      ),
                      _MoonSettingsRow(
                        label: '排序方式',
                        value: _getSortName(shelf.sortBy),
                        onTap: () => _showSortPicker(this.context),
                      ),
                      _MoonSettingsRow(
                        label: '网格列数',
                        value: '${shelf.gridColumnCount} 列',
                        onTap: () => _showGridColumnDialog(this.context),
                      ),
                    ],
                  ),
                  _MoonSettingsSurface(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final heading = _MoonSettingsHeading(
                            title: '数据管理',
                            icon: AppIcons.sources,
                            description:
                                '备份与管理${private ? '隐私' : '公共'}资料库。恢复将覆盖当前资料库。',
                          );
                          final actions = Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _moonDataButton('备份数据', _backupData),
                              _moonDataButton('恢复数据', _restoreData),
                              _moonDataButton(
                                '清空数据',
                                () => _showClearDataDialog(this.context),
                                danger: true,
                              ),
                            ],
                          );
                          final stacked =
                              constraints.maxWidth < 880 ||
                              MediaQuery.textScalerOf(context).scale(18) > 22.5;
                          return stacked
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    heading,
                                    const SizedBox(height: 16),
                                    actions,
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(child: heading),
                                    const SizedBox(width: 20),
                                    actions,
                                  ],
                                );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSettingsLayout.sectionGap),
                  ...maintenanceSections,
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _moonSettingsThumbnail(
    ReadConfigProvider read, {
    bool followTheme = false,
  }) => ClipRRect(
    borderRadius: BorderRadius.circular(AppSettingsLayout.thumbnailRadius),
    child: SizedBox(
      width: AppSettingsLayout.thumbnailWidth,
      height: AppSettingsLayout.thumbnailHeight,
      child: AppBackgroundImage(
        config: followTheme
            ? read.appBackgroundCatalog.defaults
            : read.appBackground,
        catalog: read.appBackgroundCatalog,
      ),
    ),
  );

  Widget _moonDataButton(
    String label,
    VoidCallback onTap, {
    bool danger = false,
  }) => Builder(
    builder: (context) => OutlinedButton(
      style: _moonSettingsButtonStyle(context, danger: danger).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        ),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 17)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSettingsLayout.buttonRadius),
          ),
        ),
      ),
      onPressed: onTap,
      child: Text(label),
    ),
  );
}

ButtonStyle _moonSettingsButtonStyle(
  BuildContext context, {
  bool danger = false,
  bool plain = false,
}) {
  final colors = MoonAppSettingsColors.of(context);
  return ButtonStyle(
    foregroundColor: WidgetStatePropertyAll(
      danger ? colors.danger : colors.secondary,
    ),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed)) {
        return danger
            ? MoonAppSettingsColors.dangerHover
            : MoonAppSettingsColors.hover;
      }
      return danger
          ? MoonAppSettingsColors.dangerFill
          : plain
          ? Colors.transparent
          : MoonAppSettingsColors.idle;
    }),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    side: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.focused)) {
        return const BorderSide(color: MoonAppSettingsColors.focus, width: 2);
      }
      return BorderSide(
        color: danger
            ? MoonAppSettingsColors.dangerEdge
            : plain && !states.contains(WidgetState.hovered)
            ? Colors.transparent
            : colors.edge,
      );
    }),
    minimumSize: const WidgetStatePropertyAll(
      Size(0, AppSettingsLayout.controlHeight),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSettingsLayout.controlRadius),
      ),
    ),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: AppSettingsLayout.labelSize),
    ),
  );
}

class _MoonSettingsSurface extends StatelessWidget {
  const _MoonSettingsSurface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = MoonAppSettingsColors.of(context);
    return MoonGlassPanel(
      radius: AppSettingsLayout.panelRadius,
      backing: colors.textBacking,
      shadow: false,
      borderWidth: 1,
      borderColor: colors.edge,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors.surface,
      ),
      child: child,
    );
  }
}

class _MoonSettingsHeading extends StatelessWidget {
  const _MoonSettingsHeading({
    required this.title,
    required this.icon,
    this.description,
  });
  final String title;
  final IconData icon;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final colors = MoonAppSettingsColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 24, color: colors.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: AppSettingsLayout.sectionSize,
                  fontWeight: FontWeight.w600,
                  color: colors.ink,
                ),
              ),
              if (description != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    description!,
                    style: TextStyle(
                      fontSize: AppSettingsLayout.noteSize,
                      color: colors.secondary,
                      height: 1.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MoonSettingsSection extends StatelessWidget {
  const _MoonSettingsSection({
    required this.title,
    required this.icon,
    required this.children,
    this.description,
  });
  final String title;
  final IconData icon;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSettingsLayout.sectionGap),
    child: _MoonSettingsSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: description == null
                  ? AppSettingsLayout.headerHeight
                  : AppSettingsLayout.descriptionHeaderHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: _MoonSettingsHeading(
                title: title,
                icon: icon,
                description: description,
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < children.length; index++) ...[
                  if (index > 0 && children[index] is _MoonSettingsRow)
                    const Divider(height: 1),
                  children[index],
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _MoonSettingsRow extends StatelessWidget {
  const _MoonSettingsRow({
    required this.label,
    this.value,
    this.onTap,
    this.thumbnail,
    this.control,
  });
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final Widget? thumbnail;
  final Widget? control;

  @override
  Widget build(BuildContext context) {
    final colors = MoonAppSettingsColors.of(context);
    final title = Text(
      label,
      style: TextStyle(
        fontSize: AppSettingsLayout.labelSize,
        color: colors.ink,
      ),
    );
    final titleContent = control != null && value != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 3),
              Text(
                value!,
                style: TextStyle(
                  color: colors.secondary,
                  fontSize: AppSettingsLayout.noteSize,
                ),
              ),
            ],
          )
        : title;
    final action =
        control ??
        Semantics(
          label: label,
          child: OutlinedButton(
            style: _moonSettingsButtonStyle(context, plain: true),
            onPressed: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (thumbnail != null) ...[
                  thumbnail!,
                  const SizedBox(width: 14),
                ],
                Flexible(child: Text(value!)),
                const SizedBox(width: 14),
                const Icon(AppIcons.forward, size: 18),
              ],
            ),
          ),
        );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: thumbnail == null
            ? AppSettingsLayout.rowHeight
            : AppSettingsLayout.appearanceRowHeight,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              constraints.maxWidth < 340 ||
              constraints.maxWidth < 520 &&
                  MediaQuery.textScalerOf(context).scale(18) > 22.5;
          return stacked
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleContent,
                      Align(alignment: Alignment.centerRight, child: action),
                    ],
                  ),
                )
              : Row(
                  children: [
                    Expanded(child: titleContent),
                    const SizedBox(width: 20),
                    Flexible(child: action),
                  ],
                );
        },
      ),
    );
  }
}

class _MoonTransparencySettings extends StatefulWidget {
  const _MoonTransparencySettings({
    required this.value,
    required this.onChanged,
  });
  final UiAppearance value;
  final void Function({double? panelOpacity, bool reset}) onChanged;

  @override
  State<_MoonTransparencySettings> createState() =>
      _MoonTransparencySettingsState();
}

class _MoonTransparencySettingsState extends State<_MoonTransparencySettings> {
  late double _previewOpacity = widget.value.panelOpacity;

  @override
  void didUpdateWidget(_MoonTransparencySettings oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A queued preference write must not roll the local drag preview backwards.
    if (_previewOpacity == oldWidget.value.panelOpacity) {
      _previewOpacity = widget.value.panelOpacity;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MoonAppSettingsColors.of(context);
    Widget slider(
      String label,
      String key,
      double current,
      double min,
      double max,
      int divisions,
      ValueChanged<double> change,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.ink,
                fontSize: AppSettingsLayout.labelSize,
              ),
            ),
            Text(
              '${(current * 100).round()}%',
              style: TextStyle(color: colors.secondary),
            ),
          ],
        ),
        Slider(
          key: ValueKey(key),
          value: current.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: '${(current * 100).round()}%',
          semanticFormatterCallback: (value) =>
              '$label ${(value * 100).round()}%',
          onChanged: change,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MoonGlassTransparencyPreview(panelOpacity: _previewOpacity),
          const SizedBox(height: 12),
          slider(
            'UI 玻璃面板透明度',
            'ui-glass-transparency-slider',
            1 - _previewOpacity,
            1 - UiAppearance.maxPanelOpacity,
            1 - UiAppearance.minPanelOpacity,
            28,
            (value) {
              setState(() => _previewOpacity = 1 - value);
              widget.onChanged(panelOpacity: _previewOpacity);
            },
          ),
          Text(
            '仅调节菜单、目录、工具栏和弹窗的玻璃通透度。正文背景请在阅读设置中调整。',
            softWrap: true,
            style: TextStyle(
              color: colors.secondary,
              fontSize: AppSettingsLayout.noteSize,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey('restore-ui-transparency'),
              onPressed: () {
                setState(
                  () => _previewOpacity = UiAppearance.defaultPanelOpacity,
                );
                widget.onChanged(reset: true);
              },
              child: const Text('恢复默认'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoonGlassTransparencyPreview extends StatelessWidget {
  const _MoonGlassTransparencyPreview({required this.panelOpacity});
  final double panelOpacity;

  @override
  Widget build(BuildContext context) {
    final read = context.read<ReadConfigProvider>();
    final colors = MoonReaderSettingsColors(
      lightScene: MoonSceneScope.needsTextBackingOf(context),
      panelOpacity: panelOpacity,
    );
    return Semantics(
      label: '玻璃面板实时预览',
      child: ClipRRect(
        key: const ValueKey('ui-glass-transparency-preview'),
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Positioned.fill(
              child: AppBackgroundImage(
                config: read.appBackground,
                catalog: read.appBackgroundCatalog,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: MoonGlassPanel(
                radius: 12,
                backing: colors.textBacking,
                shadow: false,
                frosted: true,
                gradient: LinearGradient(colors: colors.surface),
                borderColor: colors.edge,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.appearance, color: colors.ink, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '玻璃面板实时预览\n清晰文字 · 菜单与工具栏',
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoonSettingsSwitch extends StatelessWidget {
  const _MoonSettingsSwitch({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = MoonAppSettingsColors.of(context);
    return Semantics(
      label: '深色模式',
      toggled: value,
      child: OutlinedButton(
        style: _moonSettingsButtonStyle(context, plain: true),
        onPressed: () => onChanged(!value),
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: AppSettingsLayout.switchWidth,
                height: AppSettingsLayout.switchHeight,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: value
                      ? MoonAppSettingsColors.switchOn
                      : MoonAppSettingsColors.switchOff,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.edge),
                ),
                child: Align(
                  alignment: value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: AppSettingsLayout.switchThumb,
                    height: AppSettingsLayout.switchThumb,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(value ? '开启' : '关闭'),
            ],
          ),
        ),
      ),
    );
  }
}
