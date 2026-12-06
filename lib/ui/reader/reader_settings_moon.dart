part of 'read_page.dart';

/// Moon-only presentation; configuration, preview and saving stay in the panel.
extension _MoonThemeSettings on _SettingsPanelState {
  String _fileLabel(String path) {
    final segments = Uri.file(path).pathSegments;
    return segments.isEmpty ? '图片' : segments.last;
  }

  Widget _buildMoonSettings() => LayoutBuilder(
    builder: (context, constraints) {
      final layout = ReaderThemeSettingsLayout(
        constraints.maxWidth.clamp(0, ReaderThemeSettingsLayout.maxWidth),
      );
      final colors = MoonReaderSettingsColors.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLayout?.call();
      });
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            layout.inset,
            0,
            layout.inset,
            layout.bottom + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (constraints.maxWidth * .82).clamp(
                  0,
                  ReaderThemeSettingsLayout.maxWidth,
                ),
                maxHeight: math.min(
                  constraints.maxHeight * .72,
                  (constraints.maxHeight - layout.heightReserve).clamp(
                    100,
                    ReaderThemeSettingsLayout.maxHeight,
                  ),
                ),
              ),
              child: _MoonSettingsGeometry(
                onLayout: widget.onLayout,
                child: DecoratedBox(
                  key: widget.surfaceKey,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      ReaderThemeSettingsLayout.radius,
                    ),
                    border: Border.all(color: colors.edge),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors.surface,
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: BorderRadius.circular(
                      ReaderThemeSettingsLayout.radius,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: colors.ink),
                      child: IconTheme(
                        data: IconThemeData(color: colors.ink, size: 25),
                        child: DefaultTabController(
                          length: 3,
                          child: Builder(
                            builder: (context) {
                              final tabs = DefaultTabController.of(context);
                              return Column(
                                key: const ValueKey(
                                  'moon-reader-settings-panel',
                                ),
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: layout.headerHeight,
                                    ),
                                    child: Padding(
                                      padding: layout.narrow
                                          ? const EdgeInsets.fromLTRB(
                                              14,
                                              2,
                                              12,
                                              2,
                                            )
                                          : EdgeInsets.fromLTRB(16, 6, 12, 4),
                                      child: Row(
                                        children: [
                                          Icon(AppIcons.readingTools, size: 24),
                                          SizedBox(
                                            width: layout.narrow ? 10 : 14,
                                          ),
                                          Expanded(
                                            child: Text(
                                              '阅读设置',
                                              style: TextStyle(
                                                fontSize: layout.titleSize,
                                                height: 1.3,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          IconButton(
                                            tooltip: '关闭',
                                            constraints:
                                                const BoxConstraints.tightFor(
                                                  width:
                                                      ReaderThemeSettingsLayout
                                                          .closeSize,
                                                  height:
                                                      ReaderThemeSettingsLayout
                                                          .closeSize,
                                                ),
                                            style: IconButton.styleFrom(
                                              foregroundColor: colors.ink,
                                              hoverColor:
                                                  MoonReaderSettingsColors
                                                      .hover,
                                              focusColor:
                                                  MoonReaderSettingsColors
                                                      .hover,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            icon: const Icon(
                                              AppIcons.close,
                                              size: 24,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  DecoratedBox(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color:
                                              MoonReaderSettingsColors.tabLine,
                                        ),
                                      ),
                                    ),
                                    child: TabBar(
                                      isScrollable: !layout.narrow,
                                      tabAlignment: layout.narrow
                                          ? TabAlignment.fill
                                          : TabAlignment.center,
                                      dividerColor: Colors.transparent,
                                      labelColor: colors.ink,
                                      unselectedLabelColor: colors.secondary,
                                      indicatorColor: colors.progress,
                                      indicatorSize: TabBarIndicatorSize.tab,
                                      labelStyle: TextStyle(
                                        fontSize: layout.tabSize,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      labelPadding: EdgeInsets.symmetric(
                                        horizontal: layout.narrow ? 10 : 16,
                                      ),
                                      tabs: [
                                        for (final item in [
                                          (AppIcons.appearance, '主题'),
                                          (AppIcons.wordCount, '排版'),
                                          (AppIcons.settings, '更多'),
                                        ])
                                          Tab(
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                minWidth: layout.narrow
                                                    ? 0
                                                    : (layout.compact
                                                          ? 100
                                                          : 120),
                                                minHeight: 44,
                                              ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(item.$1, size: 21),
                                                  SizedBox(
                                                    width: layout.narrow
                                                        ? 7
                                                        : 10,
                                                  ),
                                                  Text(item.$2),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: AnimatedBuilder(
                                      animation: tabs,
                                      builder: (_, _) => switch (tabs.index) {
                                        0 => _buildMoonThemeTab(layout, colors),
                                        1 => _buildMoonTypographyTab(),
                                        _ => _buildMoonBehaviorTab(context),
                                      },
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _moonSectionTitle(
    String title,
    IconData icon,
    ReaderThemeSettingsLayout layout,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(fontSize: layout.sectionSize, height: 1.4),
        ),
      ],
    ),
  );

  Widget _moonGroup(Widget child, ReaderThemeSettingsLayout layout) =>
      Container(
        padding: layout.groupPadding,
        decoration: BoxDecoration(
          color: MoonReaderSettingsColors.group,
          borderRadius: BorderRadius.circular(
            ReaderThemeSettingsLayout.groupRadius,
          ),
          border: Border.all(color: MoonReaderSettingsColors.line),
        ),
        child: child,
      );

  Widget _buildMoonTypographyTab() => LayoutBuilder(
    builder: (context, constraints) {
      final layout = ReaderThemeSettingsLayout(
        MediaQuery.sizeOf(context).width,
      );
      final colors = MoonReaderSettingsColors.of(context);
      final textScale = MediaQuery.textScalerOf(context).scale(16);
      final columns = constraints.maxWidth >= 900 && textScale <= 20;
      final left = _moonGroup(
        Column(
          children: [
            _moonTypographySlider(
              keyName: 'font-size',
              label: '字号',
              icon: AppIcons.wordCount,
              value: _fontSize,
              min: AppFontSize.readerMin,
              max: AppFontSize.readerMax,
              divisions: 20,
              display: (value) => value.round().toString(),
              onChanged: (value) => _fontSize = value,
              colors: colors,
            ),
            _moonTypographySlider(
              keyName: 'line-height',
              label: '行距',
              icon: Icons.format_line_spacing,
              value: _lineHeight,
              min: 1,
              max: 3,
              divisions: 20,
              onChanged: (value) {
                _lineHeight = value;
                _lineHeightSource = ParagraphStyleSource.user;
              },
              onChangeEnd: true,
              colors: colors,
            ),
            _moonTypographySlider(
              keyName: 'paragraph-spacing',
              label: '段距',
              icon: Icons.segment,
              value: _paragraphSpacing,
              min: 0,
              max: 2,
              divisions: 20,
              onChanged: (value) {
                _paragraphSpacing = value;
                _paragraphSpacingSource = ParagraphStyleSource.user;
              },
              onChangeEnd: true,
              colors: colors,
            ),
            _moonTypographySlider(
              keyName: 'letter-spacing',
              label: '字距',
              icon: Icons.space_bar,
              value: _letterSpacing,
              min: -.5,
              max: 2,
              divisions: 25,
              onChanged: (value) => _letterSpacing = value,
              colors: colors,
              last: true,
            ),
          ],
        ),
        layout,
      );
      final right = _moonGroup(
        Column(
          children: [
            _moonTypographySlider(
              keyName: 'horizontal-padding',
              label: '水平边距',
              icon: Icons.swap_horiz,
              value: _pagePaddingHorizontal,
              min: 5,
              max: 60,
              divisions: 11,
              display: (value) => value.round().toString(),
              onChanged: (value) => _pagePaddingHorizontal = value,
              colors: colors,
            ),
            _moonTypographySlider(
              keyName: 'vertical-padding',
              label: '垂直边距',
              icon: Icons.swap_vert,
              value: _pagePaddingVertical,
              min: 10,
              max: 100,
              divisions: 9,
              display: (value) => value.round().toString(),
              onChanged: (value) => _pagePaddingVertical = value,
              colors: colors,
            ),
            _moonTypographySwitch(
              keyName: 'indent',
              label: '首行缩进',
              icon: Icons.format_indent_increase,
              value: _enableIndent,
              onChanged: (value) {
                _enableIndent = value;
                _indentSource = ParagraphStyleSource.user;
              },
              colors: colors,
            ),
            _moonTypographySwitch(
              keyName: 'justify',
              label: '两端对齐',
              icon: Icons.format_align_justify,
              value: _enableJustify,
              onChanged: (value) => _enableJustify = value,
              colors: colors,
              last: true,
            ),
          ],
        ),
        layout,
      );

      return SingleChildScrollView(
        padding: layout.contentPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (columns)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 18),
                  Expanded(child: right),
                ],
              )
            else ...[
              left,
              const SizedBox(height: 14),
              right,
            ],
            const SizedBox(height: 18),
            _moonGroup(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _moonTypographySectionTitle(
                    '样式来源',
                    AppIcons.appearance,
                    colors,
                  ),
                  const SizedBox(height: 8),
                  _moonTypographySourceRow(
                    keyName: 'indent',
                    label: '首行缩进样式来源',
                    value: _indentSource,
                    colors: colors,
                    onChanged: (value) => _indentSource = value,
                    narrow: constraints.maxWidth < 720 || textScale > 20,
                  ),
                  const SizedBox(height: 4),
                  _moonTypographySourceRow(
                    keyName: 'spacing',
                    label: '行距、段距样式来源',
                    value: _lineHeightSource == _paragraphSpacingSource
                        ? _lineHeightSource
                        : null,
                    colors: colors,
                    onChanged: (value) {
                      // The UI groups the controls; the saved provenance stays
                      // independent until the user explicitly chooses a value.
                      _lineHeightSource = value;
                      _paragraphSpacingSource = value;
                    },
                    narrow: constraints.maxWidth < 720 || textScale > 20,
                  ),
                ],
              ),
              layout,
            ),
            const SizedBox(height: 14),
            _moonGroup(
              Column(
                children: [
                  _moonTypographySwitch(
                    keyName: 'font-styles',
                    label: '保留字体样式',
                    icon: Icons.text_format,
                    value: _enableTextStyles,
                    onChanged: (value) => _enableTextStyles = value,
                    colors: colors,
                  ),
                  _moonTypographySwitch(
                    keyName: 'bold',
                    label: '粗体',
                    icon: Icons.format_bold,
                    value: _fontBold,
                    onChanged: (value) => _fontBold = value,
                    colors: colors,
                  ),
                  _moonTypographySwitch(
                    keyName: 'italic',
                    label: '斜体',
                    icon: Icons.format_italic,
                    value: _fontItalic,
                    onChanged: (value) => _fontItalic = value,
                    colors: colors,
                    last: true,
                  ),
                ],
              ),
              layout,
            ),
          ],
        ),
      );
    },
  );

  Widget _buildMoonBehaviorTab(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = ReaderThemeSettingsLayout(
        MediaQuery.sizeOf(context).width,
      );
      final colors = MoonReaderSettingsColors.of(context);
      final provider = context.watch<ReadConfigProvider>();
      final textScale = MediaQuery.textScalerOf(context).scale(16);
      final narrow = constraints.maxWidth <= 720 || textScale > 20;

      Widget sectionTitle(String title, IconData icon) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          children: [
            Icon(icon, size: 25, color: colors.ink),
            const SizedBox(width: 10),
            Text(
              title,
              style: TextStyle(fontSize: layout.sectionSize, height: 1.4),
            ),
          ],
        ),
      );

      Widget preloadSlider() => SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: ReaderThemeSettingsLayout.trackHeight,
          activeTrackColor: colors.progress,
          inactiveTrackColor: colors.track,
          thumbColor: colors.progress,
          thumbShape: const _MoonOpacityThumb(),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          tickMarkShape: SliderTickMarkShape.noTickMark,
          showValueIndicator: ShowValueIndicator.never,
        ),
        child: Slider(
          key: const ValueKey('reader-more-preload-slider'),
          value: _preloadCount.clamp(0, 10).toDouble(),
          min: 0,
          max: 10,
          divisions: 10,
          label: '$_preloadCount章',
          onChanged: (value) {
            _setThemeState(() => _preloadCount = value.round());
            _notifyPreview(debounce: true);
          },
        ),
      );

      final positionAndScope = _moonGroup(
        Column(
          children: [
            _MoonMoreSwitchRow(
              keyName: 'remember-position',
              key: const ValueKey('reader-more-row-remember-position'),
              label: '记住阅读位置',
              icon: AppIcons.bookmark,
              value: _rememberPosition,
              colors: colors,
              textSize: layout.sectionSize,
              onChanged: (value) {
                _setThemeState(() => _rememberPosition = value);
                _notifyPreview();
              },
            ),
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 14),
              height: 1,
              color: MoonReaderSettingsColors.line,
            ),
            _MoonMoreSwitchRow(
              keyName: 'global-config',
              key: const ValueKey('reader-more-row-global-config'),
              label: '使用全局配置',
              subtitle: '关闭后保存为当前书籍配置',
              icon: AppIcons.settings,
              value: provider.useGlobalConfig,
              colors: colors,
              textSize: layout.sectionSize,
              subtitleSize: layout.narrow ? 15 : 17,
              onChanged: (value) {
                if (provider.useGlobalConfig != value) {
                  unawaited(provider.toggleUseGlobalConfig());
                }
              },
            ),
          ],
        ),
        layout,
      );

      final preload = _moonGroup(
        narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(AppIcons.waiting, size: 25, color: colors.ink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '预加载',
                          style: TextStyle(
                            fontSize: layout.sectionSize,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Text(
                        '$_preloadCount章',
                        style: TextStyle(
                          fontSize: layout.sectionSize,
                          height: 1.4,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  preloadSlider(),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '（0–10章）',
                      style: TextStyle(
                        fontSize: layout.narrow ? 15 : 17,
                        color: colors.secondary,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  SizedBox(
                    width: layout.compact ? 145 : 160,
                    child: Row(
                      children: [
                        Icon(AppIcons.waiting, size: 25, color: colors.ink),
                        const SizedBox(width: 10),
                        Text(
                          '预加载',
                          style: TextStyle(
                            fontSize: layout.sectionSize,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: layout.compact ? 16 : 24),
                  Expanded(child: preloadSlider()),
                  SizedBox(
                    width: layout.compact ? 64 : 80,
                    child: Text(
                      '$_preloadCount章',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: layout.sectionSize,
                        height: 1.4,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  SizedBox(width: layout.compact ? 16 : 24),
                  SizedBox(
                    width: layout.compact ? 100 : 116,
                    child: Text(
                      '（0–10章）',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: layout.narrow ? 15 : 17,
                        color: colors.secondary,
                      ),
                    ),
                  ),
                ],
              ),
        layout,
      );

      final progress = _moonGroup(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionTitle('进度显示', AppIcons.readingStats),
            _MoonMoreChoiceGroup<ProgressDisplay>(
              groupLabel: '进度显示',
              groupId: 'progress',
              value: _progressDisplay,
              options: const [
                _MoonMoreChoice(
                  id: 'page-number',
                  label: '页码',
                  value: ProgressDisplay.pageNumber,
                ),
                _MoonMoreChoice(
                  id: 'percentage',
                  label: '百分比',
                  value: ProgressDisplay.percentage,
                ),
              ],
              radio: true,
              expandOptions: false,
              maxColumns: 2,
              minColumnWidth: 120,
              optionPadding: 22,
              textSize: layout.sectionSize,
              onChanged: (value) {
                _setThemeState(() => _progressDisplay = value);
                _notifyPreview();
              },
            ),
          ],
        ),
        layout,
      );

      final flip = _moonGroup(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionTitle('翻页动画', AppIcons.play),
            _MoonMoreChoiceGroup<PageFlipStyle>(
              groupLabel: '翻页动画',
              groupId: 'flip',
              value: _flipStyle,
              options: const [
                _MoonMoreChoice(
                  id: 'cover',
                  label: '覆盖',
                  value: PageFlipStyle.cover,
                ),
                _MoonMoreChoice(
                  id: 'slide',
                  label: '滑动',
                  value: PageFlipStyle.slide,
                ),
                _MoonMoreChoice(
                  id: 'simulation',
                  label: '仿真',
                  value: PageFlipStyle.simulation,
                ),
                _MoonMoreChoice(
                  id: 'scroll',
                  label: '滚动',
                  value: PageFlipStyle.scroll,
                ),
                _MoonMoreChoice(
                  id: 'none',
                  label: '无',
                  value: PageFlipStyle.none,
                ),
              ],
              radio: false,
              expandOptions: true,
              maxColumns: 5,
              minColumnWidth: 140,
              optionPadding: 8,
              textSize: layout.sectionSize,
              onChanged: (value) {
                _setThemeState(() => _flipStyle = value);
                _notifyPreview();
              },
            ),
          ],
        ),
        layout,
      );

      return ScrollConfiguration(
        behavior: const _ReaderSettingsScrollBehavior(),
        child: SingleChildScrollView(
          padding: layout.contentPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              positionAndScope,
              const SizedBox(height: 16),
              preload,
              const SizedBox(height: 16),
              progress,
              const SizedBox(height: 16),
              flip,
            ],
          ),
        ),
      );
    },
  );

  Widget _moonTypographySectionTitle(
    String title,
    IconData icon,
    MoonReaderSettingsColors colors,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 22, color: colors.ink),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(fontSize: 18, height: 1.4)),
      ],
    ),
  );

  Widget _moonTypographySlider({
    required String keyName,
    required String label,
    required IconData icon,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    required MoonReaderSettingsColors colors,
    String Function(double value)? display,
    bool onChangeEnd = false,
    bool last = false,
  }) {
    final valueText = display?.call(value) ?? _formatTypographyValue(value);
    final layout = ReaderThemeSettingsLayout(MediaQuery.sizeOf(context).width);
    return Container(
      key: ValueKey('reader-typography-slider-$keyName'),
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(
                bottom: BorderSide(color: MoonReaderSettingsColors.line),
              ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: layout.narrow ? 128 : 138,
            child: Row(
              children: [
                Icon(icon, size: 22, color: colors.ink),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                activeTrackColor: colors.progress,
                inactiveTrackColor: colors.track,
                thumbColor: colors.progress,
                thumbShape: const _MoonTypographySliderThumb(),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                tickMarkShape: SliderTickMarkShape.noTickMark,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                key: ValueKey('reader-typography-control-$keyName'),
                value: value.clamp(min, max),
                min: min,
                max: max,
                divisions: divisions,
                label: valueText,
                onChanged: (next) {
                  _setThemeState(() => onChanged(next));
                  _notifyPreview(debounce: true);
                },
                onChangeEnd: onChangeEnd
                    ? (next) {
                        _setThemeState(() => onChanged(next));
                        _notifyPreview();
                      }
                    : null,
              ),
            ),
          ),
          SizedBox(
            width: 42,
            child: Text(
              valueText,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 15, height: 1.35, color: colors.ink),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTypographyValue(double value) {
    final rounded = value.roundToDouble();
    return value == rounded
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }

  Widget _moonTypographySwitch({
    required String keyName,
    required String label,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    required MoonReaderSettingsColors colors,
    bool last = false,
  }) => Container(
    key: ValueKey('reader-typography-switch-$keyName'),
    constraints: const BoxConstraints(minHeight: 52),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(
              bottom: BorderSide(color: MoonReaderSettingsColors.line),
            ),
    ),
    child: Row(
      children: [
        Icon(icon, size: 22, color: colors.ink),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        Switch(
          key: ValueKey('reader-typography-control-$keyName'),
          value: value,
          onChanged: (next) {
            _setThemeState(() => onChanged(next));
            _notifyPreview();
          },
        ),
      ],
    ),
  );

  Widget _moonTypographySourceRow({
    required String keyName,
    required String label,
    required ParagraphStyleSource? value,
    required MoonReaderSettingsColors colors,
    required ValueChanged<ParagraphStyleSource> onChanged,
    required bool narrow,
  }) {
    const sources = [
      ParagraphStyleSource.user,
      ParagraphStyleSource.automatic,
      ParagraphStyleSource.legacyUnknown,
    ];
    const labels = {
      ParagraphStyleSource.user: '使用用户阅读设置',
      ParagraphStyleSource.automatic: '使用原书段落样式',
      ParagraphStyleSource.legacyUnknown: '历史未知（保持原设置）',
    };
    final textStyle = DefaultTextStyle.of(context).style;
    final dropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0x2EEBF4FF),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0x61DCEBFF)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<ParagraphStyleSource>(
          key: ValueKey('paragraph-source-$keyName'),
          value: value,
          hint: Text('分别设置', style: TextStyle(color: colors.ink)),
          isExpanded: true,
          isDense: true,
          iconEnabledColor: colors.ink,
          dropdownColor: MoonThemeTokens.of(context).menuSurface,
          borderRadius: BorderRadius.circular(11),
          style: TextStyle(
            color: colors.ink,
            fontSize: 15,
            fontFamily: textStyle.fontFamily,
            fontFamilyFallback: textStyle.fontFamilyFallback,
          ),
          selectedItemBuilder: (context) => [
            for (final source in sources)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  labels[source]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 15,
                    fontFamily: textStyle.fontFamily,
                    fontFamilyFallback: textStyle.fontFamilyFallback,
                  ),
                ),
              ),
          ],
          items: [
            for (final source in sources)
              AppDropdownMenuItem(
                value: source,
                child: Text(
                  labels[source]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontFamily: textStyle.fontFamily,
                    fontFamilyFallback: textStyle.fontFamilyFallback,
                  ),
                ),
              ),
          ],
          onChanged: (next) {
            if (next == null) return;
            _setThemeState(() => onChanged(next));
            _notifyPreview();
          },
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label, style: const TextStyle(fontSize: 15, height: 1.4)),
                const SizedBox(height: 7),
                dropdown,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 15, height: 1.4),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(flex: 2, child: dropdown),
              ],
            ),
    );
  }

  Widget _buildMoonThemeTab(
    ReaderThemeSettingsLayout layout,
    MoonReaderSettingsColors colors,
  ) {
    final provider = context.watch<ReadConfigProvider>();
    final sceneImage =
        provider.appBackground.userImagePath ??
        provider.appBackgroundCatalog
            .background(provider.appBackground.backgroundId)
            .asset;
    final preview = moonReaderDisplayConfig(
      _buildConfig(),
      sceneImage: sceneImage,
      lightScene: MoonSceneScope.needsTextBackingOf(context),
    );
    final imageCandidates = <String>{
      if (_backgroundImagePath case final String path
          when path.trim().isNotEmpty)
        path,
      ...provider.backgroundImagePresets,
    }.toList();
    if (!listEquals(_moonImageCandidates, imageCandidates)) {
      _moonImageCandidates = imageCandidates;
      _moonImagesFuture = _availableMoonImages(imageCandidates);
    }
    final presets = _MoonSettingsStrip(
      gap: 8,
      children: [
        for (final preset in ReadThemePreset.presets)
          _MoonChoiceData(
            label: preset.name,
            key: ValueKey('moon-reader-preset-${preset.id}'),
            selected:
                _backgroundColor == preset.backgroundColor &&
                _textColor == preset.textColor,
            width: layout.presetWidth,
            minHeight: ReaderThemeSettingsLayout.presetHeight,
            radius: ReaderThemeSettingsLayout.presetRadius,
            fill: preset.backgroundColor,
            onTap: () => _applyThemePreset(preset),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 24, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '阅读主题',
                      style: TextStyle(
                        color: preset.textColor,
                        fontSize: 18,
                        fontFamily: 'KaiTi',
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    preset.name,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: preset.textColor,
                      fontSize: 14,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    final swatches = <Color, String>{
      Colors.transparent: '无色',
      ReaderColors.beige: '米黄',
      ReaderColors.white: '纯白',
      ReaderColors.lightGreen: '浅绿',
      ReaderColors.lightBlue: '浅蓝',
      ReaderColors.lightOrange: '浅橙',
      ReaderColors.lightPurple: '浅紫',
      const Color(0xFFF6EEDC): '纸张',
      const Color(0xFF1F2329): '深色',
    };
    final colorSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _moonSectionTitle('背景颜色', AppIcons.readerBackgroundColor, layout),
        _MoonSettingsStrip(
          gap: layout.colorGap,
          children: [
            for (final entry in swatches.entries)
              _MoonChoiceData(
                label: entry.value,
                key: ValueKey('moon-reader-color-${entry.value}'),
                selected: _backgroundColor == entry.key,
                width: ReaderThemeSettingsLayout.swatchSlot,
                minHeight: 0,
                radius: 0,
                plain: true,
                onTap: () {
                  _setThemeState(() => _setBackgroundColor(entry.key));
                  _notifyPreview();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: ReaderThemeSettingsLayout.swatchSize,
                      height: ReaderThemeSettingsLayout.swatchSize,
                      decoration: BoxDecoration(
                        color: entry.key,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _backgroundColor == entry.key
                              ? colors.selectedEdge
                              : colors.edge,
                          width: _backgroundColor == entry.key ? 2 : 1,
                        ),
                      ),
                      child: entry.key == Colors.transparent
                          ? const Icon(AppIcons.readerNoBackground, size: 24)
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.value,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.secondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
    final images = FutureBuilder<List<String>>(
      future: _moonImagesFuture,
      builder: (context, snapshot) {
        final imagePaths = snapshot.data ?? const <String>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _moonSectionTitle('背景图片', AppIcons.imageBook, layout),
            _MoonSettingsStrip(
              gap: 8,
              children: [
                _moonImageChoice(
                  '无图',
                  null,
                  () {
                    _setThemeState(() => _setBackgroundImagePath(null));
                    _notifyPreview();
                  },
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(AppIcons.readerNoBackground, size: 27),
                      SizedBox(height: 4),
                      Text('无图', style: TextStyle(fontSize: 16)),
                    ],
                  ),
                ),
                for (final path in imagePaths)
                  _moonImageChoice(
                    _fileLabel(path),
                    path,
                    () async {
                      await context
                          .read<ReadConfigProvider>()
                          .addBackgroundImagePreset(path);
                      if (!mounted) return;
                      _setThemeState(() => _setBackgroundImagePath(path));
                      _notifyPreview();
                    },
                    child: _MoonImageSample(
                      path: path,
                      label: _fileLabel(path),
                    ),
                  ),
                _MoonChoiceData(
                  key: const ValueKey('moon-reader-image-add'),
                  label: '添加背景图片',
                  dashed: true,
                  selected: false,
                  width: ReaderThemeSettingsLayout.imageWidth,
                  minHeight: ReaderThemeSettingsLayout.imageHeight,
                  radius: ReaderThemeSettingsLayout.imageRadius,
                  onTap: _pickBackgroundImage,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppIcons.add, size: 24),
                        SizedBox(height: 3),
                        Text('添加', style: TextStyle(fontSize: 14)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (imagePaths.isEmpty)
              Text(
                '可保存多个图片预设',
                style: TextStyle(color: colors.secondary, fontSize: 14),
              ),
          ],
        );
      },
    );
    return SingleChildScrollView(
      key: const ValueKey('moon-reader-theme-scroll'),
      controller: _moonThemeScrollController,
      primary: false,
      padding: layout.contentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _moonGroup(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _moonSectionTitle('样式预设', AppIcons.appearance, layout),
                presets,
              ],
            ),
            layout,
          ),
          const SizedBox(height: 8),
          _moonGroup(
            layout.compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      colorSection,
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(
                          height: 1,
                          color: MoonReaderSettingsColors.line,
                        ),
                      ),
                      images,
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 42,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 26),
                            child: colorSection,
                          ),
                        ),
                        const VerticalDivider(
                          width: 1,
                          color: MoonReaderSettingsColors.line,
                        ),
                        const SizedBox(width: 28),
                        Expanded(flex: 58, child: images),
                      ],
                    ),
                  ),
            layout,
          ),
          const SizedBox(height: 8),
          _moonBackgroundPreview(preview),
          if (_backgroundImagePath != null || preview.useAppBackground) ...[
            const SizedBox(height: 8),
            _MoonOpacityRow(
              value: _backgroundImageOpacity,
              max: ReaderDefaults.backgroundImageMaxOpacity,
              layout: layout,
              onChanged: (v) {
                _setThemeState(() {
                  _useThemeBackground = false;
                  if (preview.useAppBackground) {
                    _backgroundColor = Colors.transparent;
                    _backgroundImagePath = sceneImage;
                  }
                  _backgroundImageOpacity = v;
                });
                _notifyPreview();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _moonBackgroundPreview(ReadConfig display) {
    final shared = display.useAppBackground;
    final path = display.backgroundImagePath;
    final provider = context.read<ReadConfigProvider>();
    return ClipRRect(
      key: const ValueKey('moon-reader-background-preview'),
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        children: [
          Positioned.fill(
            child: shared
                ? AppBackgroundImage(
                    config: provider.appBackground,
                    catalog: provider.appBackgroundCatalog,
                    daylight: true,
                  )
                : ColoredBox(
                    color: display.effectiveBackgroundColor,
                    child: path == null
                        ? null
                        : Opacity(
                            opacity: display.effectiveBackgroundImageOpacity,
                            child: Image(
                              image: readerBackgroundImageProvider(path),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                  ),
          ),
          if (shared)
            Positioned.fill(child: ColoredBox(color: display.backgroundColor)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              '${widget.config.showNightModeColors ? '夜间' : '日间'}效果预览\n月映山海，翻页之间皆是清光。',
              style: TextStyle(
                color: display.effectiveTextColor,
                fontSize: 14,
                height: 1.5,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _MoonChoiceData _moonImageChoice(
    String label,
    String? path,
    VoidCallback onTap, {
    required Widget child,
  }) => _MoonChoiceData(
    key: ValueKey('moon-reader-image-${path ?? 'none'}'),
    label: label,
    selected: _backgroundImagePath == path,
    width: ReaderThemeSettingsLayout.imageWidth,
    minHeight: ReaderThemeSettingsLayout.imageHeight,
    radius: ReaderThemeSettingsLayout.imageRadius,
    onTap: onTap,
    child: child,
  );

  Future<List<String>> _availableMoonImages(List<String> paths) async {
    final assets = paths.any(isBundledReaderBackground)
        ? (await AssetManifest.loadFromAssetBundle(
            rootBundle,
          )).listAssets().toSet()
        : const <String>{};
    final available = <String>[];
    for (final path in paths) {
      if (isBundledReaderBackground(path)) {
        if (assets.contains(path)) available.add(path);
      } else {
        try {
          if (await File(path).exists()) available.add(path);
        } on FileSystemException {
          // Hide inaccessible presets here without deleting user preferences.
        }
      }
    }
    return available;
  }
}

class _MoonMoreSwitchRow extends StatelessWidget {
  const _MoonMoreSwitchRow({
    required this.keyName,
    required this.label,
    required this.icon,
    required this.value,
    required this.colors,
    required this.textSize,
    required this.onChanged,
    this.subtitle,
    this.subtitleSize = 17,
    super.key,
  });

  final String keyName;
  final String label;
  final String? subtitle;
  final IconData icon;
  final bool value;
  final MoonReaderSettingsColors colors;
  final double textSize;
  final double subtitleSize;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    key: key,
    constraints: const BoxConstraints(minHeight: 62),
    child: Row(
      children: [
        Icon(icon, size: 25, color: colors.ink),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: textSize, height: 1.4)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: subtitleSize,
                    height: 1.4,
                    color: colors.secondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 24),
        _MoonMoreSwitch(
          key: ValueKey('reader-more-toggle-$keyName'),
          label: label,
          hint: subtitle,
          value: value,
          colors: colors,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

class _MoonMoreSwitch extends StatefulWidget {
  const _MoonMoreSwitch({
    required this.label,
    required this.value,
    required this.colors,
    required this.onChanged,
    this.hint,
    super.key,
  });

  final String label;
  final String? hint;
  final bool value;
  final MoonReaderSettingsColors colors;
  final ValueChanged<bool> onChanged;

  @override
  State<_MoonMoreSwitch> createState() => _MoonMoreSwitchState();
}

class _MoonMoreSwitchState extends State<_MoonMoreSwitch> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final fill = widget.value
        ? (_hovered
              ? MoonReaderSettingsColors.selectedHover
              : MoonReaderSettingsColors.selected)
        : (_hovered
              ? MoonReaderSettingsColors.hover
              : MoonReaderSettingsColors.idle);
    final edge = widget.value || _hovered
        ? widget.colors.selectedEdge
        : widget.colors.edge;
    return Semantics(
      label: widget.label,
      hint: widget.hint,
      toggled: widget.value,
      onTap: () => widget.onChanged(!widget.value),
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onHover: (value) {
              if (_hovered != value) setState(() => _hovered = value);
            },
            onFocusChange: (value) {
              if (_focused != value) setState(() => _focused = value);
            },
            onTap: () => widget.onChanged(!widget.value),
            child: CustomPaint(
              foregroundPainter: _MoonSettingsOutline(
                18,
                _focused,
                false,
                widget.colors.selectedEdge,
              ),
              child: Container(
                width: 66,
                height: 36,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: edge),
                ),
                child: Align(
                  alignment: widget.value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: const SizedBox.square(
                    dimension: 26,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoonMoreChoice<T> {
  const _MoonMoreChoice({
    required this.id,
    required this.label,
    required this.value,
  });

  final String id;
  final String label;
  final T value;
}

class _MoonMoreChoiceGroup<T> extends StatefulWidget {
  const _MoonMoreChoiceGroup({
    required this.groupLabel,
    required this.groupId,
    required this.value,
    required this.options,
    required this.radio,
    required this.expandOptions,
    required this.maxColumns,
    required this.minColumnWidth,
    required this.optionPadding,
    required this.textSize,
    required this.onChanged,
  });

  final String groupLabel;
  final String groupId;
  final T value;
  final List<_MoonMoreChoice<T>> options;
  final bool radio;
  final bool expandOptions;
  final int maxColumns;
  final double minColumnWidth;
  final double optionPadding;
  final double textSize;
  final ValueChanged<T> onChanged;

  @override
  State<_MoonMoreChoiceGroup<T>> createState() =>
      _MoonMoreChoiceGroupState<T>();
}

class _MoonMoreChoiceGroupState<T> extends State<_MoonMoreChoiceGroup<T>> {
  late final List<FocusNode> _focusNodes = List.generate(
    widget.options.length,
    (_) => FocusNode(),
  );
  final Set<int> _hovered = {};
  int _focusedIndex = -1;

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final colors = MoonReaderSettingsColors.of(context);
      final availableWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : widget.minColumnWidth * widget.maxColumns;
      final columns = widget.expandOptions
          ? ((availableWidth + 12) / (widget.minColumnWidth + 12))
                .floor()
                .clamp(1, widget.maxColumns)
          : 1;
      final optionWidth = widget.expandOptions
          ? (availableWidth - 12 * (columns - 1)) / columns
          : null;

      return Semantics(
        container: true,
        label: widget.groupLabel,
        child: Focus(
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final index = _focusNodes.indexWhere((node) => node.hasFocus);
            if (index < 0) return KeyEventResult.ignored;
            final key = event.logicalKey;
            final target = key == LogicalKeyboardKey.home
                ? 0
                : key == LogicalKeyboardKey.end
                ? widget.options.length - 1
                : key == LogicalKeyboardKey.arrowRight ||
                      key == LogicalKeyboardKey.arrowDown
                ? (index + 1) % widget.options.length
                : key == LogicalKeyboardKey.arrowLeft ||
                      key == LogicalKeyboardKey.arrowUp
                ? (index + widget.options.length - 1) % widget.options.length
                : -1;
            if (target < 0) return KeyEventResult.ignored;
            _focusNodes[target].requestFocus();
            widget.onChanged(widget.options[target].value);
            return KeyEventResult.handled;
          },
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var index = 0; index < widget.options.length; index++)
                _buildOption(
                  index,
                  widget.options[index],
                  optionWidth,
                  availableWidth,
                  colors,
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _buildOption(
    int index,
    _MoonMoreChoice<T> option,
    double? width,
    double availableWidth,
    MoonReaderSettingsColors colors,
  ) {
    final selected = widget.value == option.value;
    final hovered = _hovered.contains(index);
    final fill = selected
        ? (hovered
              ? MoonReaderSettingsColors.selectedHover
              : MoonReaderSettingsColors.selected)
        : (hovered
              ? MoonReaderSettingsColors.hover
              : MoonReaderSettingsColors.idle);
    final edge = selected || hovered ? colors.selectedEdge : colors.edge;
    final optionKey = ValueKey(
      'reader-more-option-${widget.groupId}-${option.id}',
    );
    final mark = widget.radio
        ? Container(
            width: 23,
            height: 23,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? MoonReaderSettingsColors.check : null,
              border: Border.all(
                color: selected ? colors.progress : colors.edge,
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: selected
                ? Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          )
        : SizedBox(
            width: 18,
            height: 18,
            child: selected
                ? Icon(AppIcons.ttsCheck, size: 18, color: colors.ink)
                : null,
          );

    return Semantics(
      key: optionKey,
      label: option.label,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: () => widget.onChanged(option.value),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: widget.expandOptions ? width! : widget.minColumnWidth,
            maxWidth: availableWidth,
            minHeight: 52,
          ),
          child: SizedBox(
            width: width,
            child: CustomPaint(
              foregroundPainter: _MoonSettingsOutline(
                14,
                _focusedIndex == index,
                false,
                colors.selectedEdge,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: edge),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    focusNode: _focusNodes[index],
                    borderRadius: BorderRadius.circular(14),
                    hoverColor: Colors.transparent,
                    focusColor: Colors.transparent,
                    onHover: (value) {
                      if (value) {
                        _hovered.add(index);
                      } else {
                        _hovered.remove(index);
                      }
                      setState(() {});
                    },
                    onFocusChange: (value) =>
                        setState(() => _focusedIndex = value ? index : -1),
                    onTap: () => widget.onChanged(option.value),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.optionPadding,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          mark,
                          SizedBox(width: widget.radio ? 10 : 8),
                          Flexible(
                            child: Text(
                              option.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colors.ink,
                                fontSize: widget.textSize,
                                height: 1.35,
                                fontWeight: selected ? FontWeight.w600 : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoonSettingsGeometry extends StatelessWidget {
  const _MoonSettingsGeometry({required this.onLayout, required this.child});
  final VoidCallback? onLayout;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => onLayout?.call());
          return false;
        },
        child: SizeChangedLayoutNotifier(child: child),
      );
}

class _MoonChoiceData {
  const _MoonChoiceData({
    required this.key,
    required this.label,
    required this.selected,
    required this.width,
    required this.minHeight,
    required this.radius,
    required this.onTap,
    required this.child,
    this.fill,
    this.plain = false,
    this.dashed = false,
  });
  final Key key;
  final String label;
  final bool selected, plain, dashed;
  final double width, minHeight, radius;
  final Color? fill;
  final VoidCallback onTap;
  final Widget child;
}

/// Arrow/Home/End selection follows the approved radio strips and scrolls focus.
class _MoonSettingsStrip extends StatefulWidget {
  const _MoonSettingsStrip({required this.children, required this.gap});
  final List<_MoonChoiceData> children;
  final double gap;
  @override
  State<_MoonSettingsStrip> createState() => _MoonSettingsStripState();
}

class _MoonSettingsStripState extends State<_MoonSettingsStrip> {
  final Map<Key, FocusNode> _nodes = {};
  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent) return KeyEventResult.ignored;
      final items = widget.children;
      final index = items.indexWhere(
        (item) => _nodes[item.key]?.hasFocus ?? false,
      );
      if (index < 0) return KeyEventResult.ignored;
      final key = event.logicalKey;
      final target = key == LogicalKeyboardKey.home
          ? 0
          : key == LogicalKeyboardKey.end
          ? items.length - 1
          : key == LogicalKeyboardKey.arrowRight
          ? (index + 1) % items.length
          : key == LogicalKeyboardKey.arrowLeft
          ? (index + items.length - 1) % items.length
          : -1;
      if (target < 0) return KeyEventResult.ignored;
      _nodes[items[target].key]!.requestFocus();
      items[target].onTap();
      return KeyEventResult.handled;
    },
    child: ScrollConfiguration(
      behavior: const _ReaderSettingsScrollBehavior(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < widget.children.length; i++) ...[
              if (i > 0) SizedBox(width: widget.gap),
              _MoonSettingsChoice(
                key: widget.children[i].key,
                data: widget.children[i],
                focusNode: _nodes.putIfAbsent(
                  widget.children[i].key,
                  FocusNode.new,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _MoonSettingsChoice extends StatefulWidget {
  const _MoonSettingsChoice({
    required this.data,
    required this.focusNode,
    super.key,
  });
  final _MoonChoiceData data;
  final FocusNode focusNode;
  @override
  State<_MoonSettingsChoice> createState() => _MoonSettingsChoiceState();
}

class _MoonSettingsChoiceState extends State<_MoonSettingsChoice> {
  bool hovered = false, focused = false;
  @override
  Widget build(BuildContext context) {
    final d = widget.data, colors = MoonReaderSettingsColors.of(context);
    return Semantics(
      label: d.label,
      selected: d.selected,
      button: true,
      child: SizedBox(
        width: d.width,
        child: CustomPaint(
          foregroundPainter: _MoonSettingsOutline(
            d.plain ? 24 : d.radius,
            focused,
            d.selected && !d.plain,
            colors.selectedEdge,
            dashed: d.dashed,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: d.plain
                  ? Colors.transparent
                  : d.fill ??
                        (d.selected
                            ? (hovered
                                  ? MoonReaderSettingsColors.selectedHover
                                  : MoonReaderSettingsColors.selected)
                            : (hovered
                                  ? MoonReaderSettingsColors.hover
                                  : MoonReaderSettingsColors.idle)),
              borderRadius: BorderRadius.circular(d.radius),
              border: d.plain || d.dashed
                  ? null
                  : Border.all(
                      color: d.selected || hovered
                          ? colors.selectedEdge
                          : colors.edge,
                    ),
            ),
            child: InkWell(
              focusNode: widget.focusNode,
              borderRadius: BorderRadius.circular(d.radius),
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              onHover: (value) => setState(() => hovered = value),
              onFocusChange: (value) {
                setState(() => focused = value);
                if (value) {
                  // Keep focus visible inside this horizontal strip without
                  // scrolling the settings page past its initial preset title.
                  Scrollable.maybeOf(
                    context,
                    axis: Axis.horizontal,
                  )?.position.ensureVisible(
                    context.findRenderObject()!,
                    alignment: .5,
                  );
                }
              },
              onTap: d.onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: d.minHeight),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ExcludeSemantics(child: d.child),
                    if (d.selected && !d.plain)
                      Positioned(
                        top: d.child is _MoonImageSample ? 8 : null,
                        bottom: d.child is _MoonImageSample ? null : 8,
                        right: 8,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: MoonReaderSettingsColors.check,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xD6DEEDFF)),
                          ),
                          child: const Icon(
                            AppIcons.ttsCheck,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoonSettingsOutline extends CustomPainter {
  const _MoonSettingsOutline(
    this.radius,
    this.focused,
    this.selected,
    this.edge, {
    this.dashed = false,
  });
  final double radius;
  final bool focused, selected;
  final Color edge;
  final bool dashed;
  @override
  void paint(Canvas canvas, Size size) {
    if (dashed) {
      final path = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            (Offset.zero & size).deflate(.5),
            Radius.circular(radius),
          ),
        );
      final paint = Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final metric in path.computeMetrics()) {
        for (double offset = 0; offset < metric.length; offset += 8) {
          canvas.drawPath(
            metric.extractPath(offset, (offset + 4).clamp(0, metric.length)),
            paint,
          );
        }
      }
    }
    if (!focused && !selected) return;
    final offset = focused ? 3.0 : 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(offset),
        Radius.circular(radius + offset),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = focused ? 2 : 1
        ..color = focused ? MoonReaderSettingsColors.focus : edge,
    );
  }

  @override
  bool shouldRepaint(_MoonSettingsOutline old) =>
      radius != old.radius ||
      focused != old.focused ||
      selected != old.selected ||
      dashed != old.dashed ||
      edge != old.edge;
}

class _MoonImageSample extends StatelessWidget {
  const _MoonImageSample({required this.path, required this.label});
  final String path, label;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ReaderThemeSettingsLayout.imageRadius),
    child: SizedBox(
      height:
          ReaderThemeSettingsLayout.imageHeight *
          (MediaQuery.textScalerOf(context).scale(12) / 12).clamp(
            1.0,
            double.infinity,
          ),
      width: double.infinity,
      child: Image(
        image: ResizeImage(
          readerBackgroundImageProvider(path),
          width: 256,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Padding(
          padding: EdgeInsets.all(4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(AppIcons.readerImageFailure, size: 20),
              SizedBox(height: 4),
              Text('图片加载失败', style: TextStyle(fontSize: 12, height: 1.2)),
            ],
          ),
        ),
        frameBuilder: (context, child, frame, sync) => Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (frame != null || sync)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: MoonReaderSettingsColors.imageLabel,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _MoonOpacityRow extends StatefulWidget {
  const _MoonOpacityRow({
    required this.value,
    required this.max,
    required this.onChanged,
    required this.layout,
  });
  final double value, max;
  final ValueChanged<double> onChanged;
  final ReaderThemeSettingsLayout layout;
  @override
  State<_MoonOpacityRow> createState() => _MoonOpacityRowState();
}

class _MoonOpacityRowState extends State<_MoonOpacityRow> {
  late final TextEditingController _controller = TextEditingController(
    text: _percent.toString(),
  );
  late final FocusNode _focus = FocusNode()..addListener(_focusChanged);
  int get _percent =>
      (widget.value * 100).round().clamp(25, (widget.max * 100).round());
  void _focusChanged() {
    if (!_focus.hasFocus) _commit();
  }

  void _commit() {
    final value = (int.tryParse(_controller.text) ?? _percent).clamp(
      25,
      (widget.max * 100).round(),
    );
    _controller.text = value.toString();
    if (value != _percent) {
      widget.onChanged(value / 100);
    }
  }

  @override
  void didUpdateWidget(_MoonOpacityRow old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value || old.max != widget.max) {
      _controller.text = _percent.toString();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = MoonReaderSettingsColors.of(context), layout = widget.layout;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(AppIcons.imageBook, size: 25),
        const SizedBox(width: 10),
        Text('图片透明', style: TextStyle(fontSize: layout.compact ? 18 : 20)),
      ],
    );
    final input = SizedBox(
      width: 78,
      child: TextField(
        key: const ValueKey('backgroundImageOpacityInput'),
        controller: _controller,
        focusNode: _focus,
        textAlign: TextAlign.right,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        style: TextStyle(fontSize: layout.compact ? 18 : 20, color: colors.ink),
        decoration: InputDecoration(
          isDense: true,
          suffixText: '%',
          suffixStyle: TextStyle(color: colors.ink),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 8,
          ),
          enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.transparent),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: MoonReaderSettingsColors.focus),
            borderRadius: BorderRadius.circular(6),
          ),
          fillColor: Colors.transparent,
          filled: true,
        ),
        onChanged: (text) {
          final n = int.tryParse(text);
          if (n != null && n >= 25 && n <= widget.max * 100) {
            widget.onChanged(n / 100);
          }
        },
        onSubmitted: (_) {
          _commit();
          _focus.unfocus();
        },
      ),
    );
    final slider = Semantics(
      label: '图片透明',
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: ReaderThemeSettingsLayout.trackHeight,
          activeTrackColor: colors.progress,
          inactiveTrackColor: colors.track,
          thumbShape: const _MoonOpacityThumb(),
          overlayShape: SliderComponentShape.noOverlay,
          tickMarkShape: SliderTickMarkShape.noTickMark,
          showValueIndicator: ShowValueIndicator.never,
        ),
        child: Slider(
          value: _percent / 100,
          min: .25,
          max: widget.max,
          divisions: (widget.max * 100).round() - 25,
          onChanged: (value) => widget.onChanged((value * 100).round() / 100),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: layout.narrow
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(child: label),
                        input,
                      ],
                    ),
                    slider,
                  ],
                )
              : Row(
                  children: [
                    label,
                    SizedBox(width: layout.compact ? 16 : 28),
                    Expanded(child: slider),
                    SizedBox(width: layout.compact ? 16 : 28),
                    input,
                  ],
                ),
        ),
        Padding(
          padding: EdgeInsets.only(
            left: layout.narrow
                ? 0
                : layout.compact
                ? 146
                : 166,
          ),
          child: Text(
            '25%–100% · 数值越大，越接近原图；上方预览与正文同步。',
            style: TextStyle(fontSize: 12, color: colors.secondary),
          ),
        ),
      ],
    );
  }
}

class _MoonOpacityThumb extends SliderComponentShape {
  const _MoonOpacityThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(ReaderThemeSettingsLayout.thumbSize);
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
    context.canvas.drawCircle(
      center,
      ReaderThemeSettingsLayout.thumbSize / 2,
      Paint()..color = MoonReaderSettingsColors.thumbRing,
    );
    context.canvas.drawCircle(
      center,
      ReaderThemeSettingsLayout.thumbSize / 2 -
          ReaderThemeSettingsLayout.thumbRing,
      Paint()..color = Colors.white,
    );
  }
}

class _MoonTypographySliderThumb extends SliderComponentShape {
  const _MoonTypographySliderThumb();
  static const double _size = 17;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(_size);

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
    final canvas = context.canvas;
    final color = sliderTheme.thumbColor ?? MoonReaderSettingsColors.thumbRing;
    canvas.drawCircle(
      center,
      10.5,
      Paint()..color = color.withValues(alpha: .28),
    );
    canvas.drawCircle(center, _size / 2, Paint()..color = Colors.white);
    canvas.drawCircle(center, _size / 2 - 3, Paint()..color = color);
  }
}
