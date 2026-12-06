import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../data/entities/rss_source.dart';
import '../../utils/text_sanitizer.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// Presentation for the approved RSS source list. The page owns all operations.
class MoonRssSourceList extends StatelessWidget {
  const MoonRssSourceList({
    required this.sources,
    required this.loading,
    required this.refreshing,
    required this.onBack,
    required this.onAdd,
    required this.onRefreshAll,
    required this.onRefresh,
    required this.onDelete,
    required this.onOpen,
    required this.onRetry,
    required this.onDismissNotice,
    this.error,
    this.notice,
    this.dialogBounds,
    this.activity = '正在刷新RSS源...',
    super.key,
  });

  final List<RssSource> sources;
  final bool loading, refreshing;
  final String? error, notice;
  final String activity;
  final Rect? dialogBounds;
  final VoidCallback onBack, onAdd, onRefreshAll, onRetry, onDismissNotice;
  final ValueChanged<RssSource> onRefresh, onDelete, onOpen;

  @override
  Widget build(BuildContext context) {
    final c = MoonRssColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(20) / 20;
          final narrow =
              constraints.maxWidth < RssSourceListLayout.compactWidth;
          final compactRow = constraints.maxWidth < 800 * scale;
          final inset = narrow
              ? RssSourceListLayout.narrowInset
              : RssSourceListLayout.inset;
          final box = context.findRenderObject() as RenderBox?;
          final cutout = dialogBounds == null || box == null || !box.hasSize
              ? null
              : dialogBounds!.shift(-box.localToGlobal(Offset.zero));
          return ClipPath(
            clipper: _RssForegroundClipper(cutout),
            child: CustomScrollView(
              key: const PageStorageKey('rss-moon-source-scroll'),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 20, inset, 28),
                  sliver: SliverToBoxAdapter(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _RssButton(
                        colors: c,
                        label: '返回',
                        icon: AppIcons.back,
                        onPressed: onBack,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
                  sliver: SliverToBoxAdapter(
                    child: _heading(
                      c,
                      constraints.maxWidth < 1100 * scale,
                      narrow,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: c.textBacking,
                      borderRadius: BorderRadius.circular(
                        RssSourceListLayout.panelRadius,
                      ),
                    ),
                    sliver: DecoratedSliver(
                      decoration: _surface(c),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 62),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 15,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: c.line),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    AppIcons.subscriptions,
                                    color: c.ink,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'RSS源列表',
                                      style: TextStyle(
                                        color: c.ink,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverList.builder(
                            itemCount: sources.length,
                            itemBuilder: (context, index) => _sourceRow(
                              c,
                              sources[index],
                              compactRow,
                              narrow,
                              index == sources.length - 1,
                            ),
                          ),
                          if (sources.isEmpty && !loading && error == null)
                            SliverToBoxAdapter(child: _empty(c)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (loading || refreshing)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 16, inset, 0),
                    sliver: SliverToBoxAdapter(
                      child: _status(
                        c,
                        label: loading ? '正在加载RSS源...' : activity,
                        leading: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            color: c.ink,
                            strokeWidth: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (error != null)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 16, inset, 0),
                    sliver: SliverToBoxAdapter(
                      child: _status(
                        c,
                        label: error!,
                        leading: Icon(AppIcons.warning, color: c.ink, size: 28),
                        action: _RssButton(
                          colors: c,
                          label: '重试',
                          onPressed: loading || refreshing ? null : onRetry,
                        ),
                      ),
                    ),
                  ),
                if (notice != null)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 18, inset, 0),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 316),
                          padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: c.notice,
                            ),
                            border: Border.all(color: c.edge),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                AppIcons.selected,
                                color: c.success,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  notice!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: onDismissNotice,
                                tooltip: '关闭成功提示',
                                icon: const Icon(
                                  AppIcons.close,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _heading(MoonRssColors c, bool stacked, bool narrow) {
    final title = MoonSceneTextBacking(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'RSS订阅',
            style: TextStyle(
              color: c.ink,
              fontSize: narrow ? 29 : 36,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '订阅你喜爱的内容源，及时获取最新文章',
            style: TextStyle(
              color: c.secondary,
              fontSize: narrow ? 16 : 18,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
    final actions = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _RssButton(
          colors: c,
          label: '刷新全部',
          icon: AppIcons.refresh,
          onPressed:
              loading || refreshing || !sources.any((source) => source.enabled)
              ? null
              : onRefreshAll,
        ),
        _RssButton(
          colors: c,
          label: '添加RSS源',
          icon: AppIcons.add,
          primary: true,
          onPressed: loading || refreshing ? null : onAdd,
        ),
      ],
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, const SizedBox(height: 18), actions],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: title),
        const SizedBox(width: 24),
        actions,
      ],
    );
  }

  Widget _sourceRow(
    MoonRssColors c,
    RssSource source,
    bool compact,
    bool narrow,
    bool last,
  ) {
    final name = TextSanitizer.displayText(source.sourceName);
    final url = TextSanitizer.displayText(source.sourceUrl);
    final details = Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: source.enabled ? c.sourceIcon : c.disabledIcon,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            AppIcons.subscriptions,
            color: Colors.white,
            size: 24,
          ),
        ),
        SizedBox(width: narrow ? 12 : 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.ink,
                  fontSize: narrow ? 18 : 20,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.secondary,
                  fontSize: narrow ? 14 : 16,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final actions = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _RssButton(
          colors: c,
          label: '刷新',
          icon: AppIcons.refresh,
          small: true,
          tooltip: '刷新$name',
          onPressed: loading || refreshing ? null : () => onRefresh(source),
        ),
        _RssButton(
          colors: c,
          label: '删除',
          icon: AppIcons.delete,
          small: true,
          tooltip: '删除$name',
          onPressed: loading || refreshing ? null : () => onDelete(source),
        ),
        IconButton(
          tooltip: '查看$name文章',
          onPressed: () => onOpen(source),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: Icon(AppIcons.forward, size: 20, color: c.ink),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 18),
      child: Container(
        decoration: BoxDecoration(
          color: c.list,
          border: last ? null : Border(bottom: BorderSide(color: c.line)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => onOpen(source),
            hoverColor: c.hover,
            focusColor: c.selected,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: RssSourceListLayout.rowHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          details,
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: actions,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: details),
                          const SizedBox(width: 18),
                          actions,
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(MoonRssColors c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
    child: Column(
      children: [
        Icon(AppIcons.file, color: c.ink, size: 30),
        const SizedBox(height: 10),
        Text('暂无订阅的RSS源', style: TextStyle(color: c.ink, fontSize: 17)),
        const SizedBox(height: 6),
        Text(
          '点击右上角的“添加RSS源”开始订阅吧',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.secondary, fontSize: 15, height: 1.5),
        ),
      ],
    ),
  );

  Widget _status(
    MoonRssColors c, {
    required String label,
    required Widget leading,
    Widget? action,
  }) => MoonSceneTextBacking(
    palette: c.palette,
    padding: EdgeInsets.zero,
    radius: RssSourceListLayout.panelRadius,
    align: false,
    child: Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: _surface(c),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 18),
          Expanded(
            child: Text(label, style: TextStyle(color: c.ink, fontSize: 17)),
          ),
          if (action != null) ...[const SizedBox(width: 12), action],
        ],
      ),
    ),
  );
}

BoxDecoration _surface(
  MoonRssColors c, {
  double radius = RssSourceListLayout.panelRadius,
  bool notice = false,
}) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: notice ? c.notice : c.surface,
  ),
  border: Border.all(color: c.edge),
  borderRadius: BorderRadius.circular(radius),
);

class _RssButton extends StatelessWidget {
  const _RssButton({
    required this.colors,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.small = false,
    this.dialog = false,
    this.tooltip,
  });
  final MoonRssColors colors;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary, small, dialog;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final style = ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? c.secondary.withValues(alpha: .55)
            : c.ink,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? (primary ? c.selectedHover : c.hover)
            : (primary ? c.selected : c.idle),
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      minimumSize: WidgetStatePropertyAll(
        Size(
          dialog ? 118 : 0,
          dialog ? 44 : (small ? 38 : RssSourceListLayout.buttonHeight),
        ),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: small ? 16 : 18, vertical: 7),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialog ? 14 : 23),
        ),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.focused)
              ? c.focus
              : (primary ? c.selectedEdge : c.edge),
          width: states.contains(WidgetState.focused) ? 2 : 1,
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: MediaQuery.sizeOf(context).width <= 700
              ? 15
              : (small ? 16 : 17),
          fontWeight: primary ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
    final button = icon == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: small ? 18 : 22),
            label: Text(label),
          );
    final backed = MoonSceneTextBacking(
      padding: EdgeInsets.zero,
      radius: dialog ? 14 : 23,
      palette: c.palette,
      child: button,
    );
    return tooltip == null ? backed : Tooltip(message: tooltip!, child: backed);
  }
}

class _RssForegroundClipper extends CustomClipper<Path> {
  const _RssForegroundClipper(this.bounds);
  final Rect? bounds;
  @override
  Path getClip(Size size) {
    final path = Path()..addRect(Offset.zero & size);
    if (bounds != null) {
      return Path.combine(
        PathOperation.difference,
        path,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            bounds!,
            const Radius.circular(RssSourceListLayout.dialogRadius),
          ),
        ),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_RssForegroundClipper oldClipper) =>
      oldClipper.bounds != bounds;
}

class MoonRssSourceInput {
  const MoonRssSourceInput(this.name, this.url);
  final String name, url;
}

class MoonRssAddDialog extends StatefulWidget {
  const MoonRssAddDialog({
    required this.existingUrls,
    required this.onBoundsChanged,
    super.key,
  });
  final Set<String> existingUrls;
  final ValueChanged<Rect> onBoundsChanged;
  @override
  State<MoonRssAddDialog> createState() => _MoonRssAddDialogState();
}

class _MoonRssAddDialogState extends State<MoonRssAddDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _url = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(
        context,
        MoonRssSourceInput(_name.text.trim(), _url.text.trim()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MoonRssColors.of(context);
    return MoonRssDialogFrame(
      onBoundsChanged: widget.onBoundsChanged,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _dialogHeading(context, c, '添加RSS源', AppIcons.add),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow =
                      constraints.maxWidth < 420 ||
                      MediaQuery.textScalerOf(context).scale(17) > 21;
                  Widget field(String label, Widget input) => narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              label,
                              style: TextStyle(color: c.ink, fontSize: 17),
                            ),
                            const SizedBox(height: 8),
                            input,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 92,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 11),
                                child: Text(
                                  label,
                                  style: TextStyle(color: c.ink, fontSize: 17),
                                ),
                              ),
                            ),
                            Expanded(child: input),
                          ],
                        );
                  InputDecoration decoration(String? hint) {
                    final error = c.palette.lightScene
                        ? const Color(0xFFA62543)
                        : const Color(0xFFFFB9C4);
                    final border = OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        RssSourceListLayout.fieldRadius,
                      ),
                      borderSide: BorderSide(color: c.edge),
                    );
                    return InputDecoration(
                      hintText: hint,
                      hintStyle: TextStyle(color: c.secondary),
                      errorStyle: TextStyle(color: error),
                      filled: true,
                      fillColor: c.field,
                      hoverColor: c.fieldHover,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: border,
                      enabledBorder: border,
                      focusedBorder: border.copyWith(
                        borderSide: BorderSide(color: c.focus, width: 2),
                      ),
                      errorBorder: border.copyWith(
                        borderSide: BorderSide(color: error),
                      ),
                      focusedErrorBorder: border.copyWith(
                        borderSide: BorderSide(color: error, width: 2),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      field(
                        '源名称',
                        TextFormField(
                          controller: _name,
                          autofocus: true,
                          style: TextStyle(color: c.ink, fontSize: 17),
                          decoration: decoration('留空使用网站名称'),
                          textInputAction: TextInputAction.next,
                        ),
                      ),
                      const SizedBox(height: 16),
                      field(
                        '源地址',
                        TextFormField(
                          controller: _url,
                          style: TextStyle(color: c.ink, fontSize: 17),
                          decoration: decoration(null),
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (value) {
                            final raw = (value ?? '').trim();
                            final uri = Uri.tryParse(raw);
                            if (uri == null ||
                                !uri.hasAuthority ||
                                uri.host.isEmpty ||
                                !const ['http', 'https'].contains(uri.scheme) ||
                                RegExp(r'\s').hasMatch(raw)) {
                              return '请输入有效的 HTTP 或 HTTPS 地址';
                            }
                            if (widget.existingUrls.contains(raw)) {
                              return '此RSS源已存在';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 12,
                overflowSpacing: 10,
                children: [
                  _RssButton(
                    colors: c,
                    label: '取消',
                    dialog: true,
                    onPressed: () => Navigator.pop(context),
                  ),
                  _RssButton(
                    colors: c,
                    label: '确定',
                    dialog: true,
                    primary: true,
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MoonRssDeleteDialog extends StatelessWidget {
  const MoonRssDeleteDialog({
    required this.source,
    required this.onBoundsChanged,
    super.key,
  });
  final RssSource source;
  final ValueChanged<Rect> onBoundsChanged;

  @override
  Widget build(BuildContext context) {
    const c = MoonRssColors(MoonReaderSettingsColors(lightScene: false));
    return MoonRssDialogFrame(
      onBoundsChanged: onBoundsChanged,
      notice: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dialogHeading(context, c, '删除RSS源', AppIcons.delete),
            const SizedBox(height: 20),
            Text(
              '确定删除“${TextSanitizer.displayText(source.sourceName)}”吗？\n已下载的文章和已读记录也会被删除。',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 22),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 12,
              overflowSpacing: 10,
              children: [
                _RssButton(
                  colors: const MoonRssColors(
                    MoonReaderSettingsColors(lightScene: false),
                  ),
                  label: '取消',
                  dialog: true,
                  onPressed: () => Navigator.pop(context, false),
                ),
                _RssButton(
                  colors: const MoonRssColors(
                    MoonReaderSettingsColors(lightScene: false),
                  ),
                  label: '删除',
                  dialog: true,
                  primary: true,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _dialogHeading(
  BuildContext context,
  MoonRssColors c,
  String title,
  IconData icon,
) => Row(
  children: [
    Icon(icon, color: c.ink, size: 23),
    const SizedBox(width: 10),
    Expanded(
      child: Text(
        title,
        style: TextStyle(
          color: c.ink,
          fontSize: 21,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    IconButton(
      tooltip: '关闭$title',
      onPressed: () => Navigator.pop(context),
      icon: Icon(AppIcons.close, color: c.ink, size: 22),
    ),
  ],
);

/// Reports the real rounded panel, so its underlying foreground can be omitted.
class MoonRssDialogFrame extends StatefulWidget {
  const MoonRssDialogFrame({
    required this.child,
    required this.onBoundsChanged,
    this.notice = false,
    super.key,
  });
  final Widget child;
  final ValueChanged<Rect> onBoundsChanged;
  final bool notice;
  @override
  State<MoonRssDialogFrame> createState() => _MoonRssDialogFrameState();
}

class _MoonRssDialogFrameState extends State<MoonRssDialogFrame> {
  final _panel = GlobalKey();
  @override
  Widget build(BuildContext context) {
    final c = MoonRssColors.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: RssSourceListLayout.dialogWidth,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final box =
                  _panel.currentContext?.findRenderObject() as RenderBox?;
              if (box != null && box.hasSize) {
                widget.onBoundsChanged(
                  box.localToGlobal(Offset.zero) & box.size,
                );
              }
            });
            return MoonSceneTextBacking(
              palette: widget.notice
                  ? const MoonReaderSettingsColors(lightScene: false)
                  : c.palette,
              padding: EdgeInsets.zero,
              radius: RssSourceListLayout.dialogRadius,
              align: false,
              child: DecoratedBox(
                key: _panel,
                decoration: _surface(
                  c,
                  radius: RssSourceListLayout.dialogRadius,
                  notice: widget.notice,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(
                    RssSourceListLayout.dialogRadius,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: widget.child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
