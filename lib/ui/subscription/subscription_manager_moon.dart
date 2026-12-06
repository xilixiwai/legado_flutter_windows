import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/database/app_database.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// Approved management layout; persistence and navigation stay in the page.
class MoonSubscriptionManager extends StatefulWidget {
  const MoonSubscriptionManager({
    required this.sources,
    required this.loading,
    required this.refreshing,
    required this.error,
    required this.onAdd,
    required this.onImport,
    required this.onRefreshAll,
    required this.onClear,
    required this.onRetry,
    required this.onOpen,
    required this.onSourceAction,
    this.onOpenMainMenu,
    this.dialogBounds,
    super.key,
  });

  final List<SubscriptionSource> sources;
  final bool loading, refreshing;
  final String? error;
  final VoidCallback onAdd, onImport, onRefreshAll, onClear, onRetry;
  final ValueChanged<SubscriptionSource> onOpen;
  final void Function(String, SubscriptionSource) onSourceAction;
  final VoidCallback? onOpenMainMenu;
  final Rect? dialogBounds;

  @override
  State<MoonSubscriptionManager> createState() =>
      _MoonSubscriptionManagerState();
}

class _MoonSubscriptionManagerState extends State<MoonSubscriptionManager> {
  final _stackKey = GlobalKey();
  SubscriptionSource? _menuSource;
  Rect? _menuBounds;
  Size? _viewport;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewport = MediaQuery.sizeOf(context);
    if (_viewport != viewport) {
      _menuSource = null;
      _menuBounds = null;
      _viewport = viewport;
    }
  }

  void _closeMenu() => setState(() {
    _menuSource = null;
    _menuBounds = null;
  });

  void _openMenu(SubscriptionSource source, GlobalKey anchor) {
    final box = _stackKey.currentContext!.findRenderObject()! as RenderBox;
    final button = anchor.currentContext!.findRenderObject()! as RenderBox;
    final position = box.globalToLocal(button.localToGlobal(Offset.zero));
    final scale = MediaQuery.textScalerOf(context).scale(18) / 18;
    final height = 4.0 * math.max(44.0, 44.0 * scale) + 14;
    final width = math.max(144.0, 144.0 * scale);
    final left = (position.dx + button.size.width - width)
        .clamp(8.0, math.max(8.0, box.size.width - width - 8))
        .toDouble();
    final below = position.dy + button.size.height + 6;
    final top =
        (below + height <= box.size.height - 8
                ? below
                : position.dy - height - 6)
            .clamp(8.0, math.max(8.0, box.size.height - height - 8))
            .toDouble();
    setState(() {
      _menuSource = source;
      _menuBounds = Rect.fromLTWH(left, top, width, height);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = MoonSubscriptionColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(20) / 20;
          final narrow = constraints.maxWidth < 1040 * scale;
          final inset = constraints.maxWidth < 700 ? 20.0 : 32.0;
          final rowHeight = narrow ? 136.0 * scale : 80.0;
          final desiredHeight = widget.sources.isEmpty
              ? 400.0
              : (narrow ? 0.0 : 62.0) + widget.sources.length * rowHeight;
          final panelHeight = math.min(
            desiredHeight,
            math.max(240.0, constraints.maxHeight - 300),
          );
          Rect? dialogCutout;
          if (widget.dialogBounds != null && _stackKey.currentContext != null) {
            final box =
                _stackKey.currentContext!.findRenderObject()! as RenderBox;
            dialogCutout = widget.dialogBounds!.shift(
              -box.localToGlobal(Offset.zero),
            );
          }
          return Stack(
            key: _stackKey,
            children: [
              Positioned.fill(
                child: ClipPath(
                  clipper: _SubscriptionForegroundClipper([
                    if (_menuBounds != null) (_menuBounds!, 15),
                    if (dialogCutout != null) (dialogCutout, 22),
                  ]),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(inset, 34, inset, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MoonSceneTextBacking(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.onOpenMainMenu != null) ...[
                                IconButton(
                                  tooltip: '主菜单',
                                  onPressed: widget.onOpenMainMenu,
                                  icon: Icon(AppIcons.menu, color: colors.ink),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Text(
                                '订阅源',
                                style: TextStyle(
                                  fontSize: 42,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1,
                                  color: colors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        MoonSceneTextBacking(
                          child: Text(
                            '添加和管理你的内容订阅源，获取更多优质内容。',
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.6,
                              color: colors.secondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 50),
                        _toolbar(colors, narrow),
                        const SizedBox(height: 30),
                        SizedBox(
                          height: panelHeight,
                          child: _panel(colors, narrow, rowHeight),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_menuSource != null && _menuBounds != null) ...[
                Positioned.fill(
                  child: ModalBarrier(
                    color: Colors.transparent,
                    dismissible: true,
                    onDismiss: _closeMenu,
                    semanticsLabel: '关闭订阅源操作菜单',
                  ),
                ),
                Positioned.fromRect(rect: _menuBounds!, child: _menu(colors)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _toolbar(MoonSubscriptionColors c, bool narrow) {
    final add = _button(c, '添加订阅源', AppIcons.add, widget.onAdd, primary: true);
    final import = _button(c, 'JSON导入', AppIcons.download, widget.onImport);
    final refresh = _button(
      c,
      widget.refreshing ? '正在刷新…' : '刷新全部',
      AppIcons.refresh,
      widget.loading ||
              widget.refreshing ||
              !widget.sources.any((source) => source.enabled)
          ? null
          : widget.onRefreshAll,
    );
    final clear = _button(
      c,
      '清空所有',
      AppIcons.delete,
      widget.sources.isEmpty || widget.refreshing || widget.loading
          ? null
          : widget.onClear,
    );
    return narrow
        ? Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [add, import, refresh, clear],
          )
        : Row(
            children: [
              add,
              const SizedBox(width: 16),
              import,
              const Spacer(),
              refresh,
              const SizedBox(width: 16),
              clear,
            ],
          );
  }

  Widget _button(
    MoonSubscriptionColors c,
    String text,
    IconData icon,
    VoidCallback? onPressed, {
    bool primary = false,
  }) => MoonSceneTextBacking(
    palette: c.palette,
    padding: EdgeInsets.zero,
    radius: 14,
    child: TextButton.icon(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 54)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        ),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 20)),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? c.secondary.withValues(alpha: .65)
              : c.ink,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? c.list
              : primary
              ? c.selected
              : c.idle,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered) ? c.hover : null,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.focused)
                ? c.focus
                : primary
                ? c.selectedEdge
                : c.edge,
            width: states.contains(WidgetState.focused) ? 2 : 1,
          ),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      icon: Icon(icon, size: 25),
      label: Text(text),
    ),
  );

  Widget _panel(MoonSubscriptionColors c, bool narrow, double rowHeight) =>
      MoonSceneTextBacking(
        palette: c.palette,
        padding: EdgeInsets.zero,
        radius: 20,
        align: false,
        child: DecoratedBox(
          key: const ValueKey('subscription-moon-table'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: c.surface,
            ),
            border: Border.all(color: c.edge),
            borderRadius: BorderRadius.circular(20),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              children: [
                if (!narrow)
                  Container(
                    height: 62,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.line)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 288, child: _header('名称', c)),
                        Expanded(child: _header('地址', c)),
                        SizedBox(width: 244, child: _header('最近更新时间', c)),
                        const SizedBox(width: 58),
                      ],
                    ),
                  ),
                if (widget.loading && widget.sources.isNotEmpty)
                  LinearProgressIndicator(
                    color: c.ink,
                    backgroundColor: c.idle,
                    minHeight: 2,
                  ),
                Expanded(
                  child: widget.sources.isEmpty
                      ? _empty(c)
                      : Material(
                          type: MaterialType.transparency,
                          child: ListView.builder(
                            itemCount: widget.sources.length,
                            itemExtent: rowHeight,
                            itemBuilder: (context, index) =>
                                _row(widget.sources[index], index, c, narrow),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _header(String text, MoonSubscriptionColors c) => Text(
    text,
    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: c.ink),
  );

  Widget _empty(MoonSubscriptionColors c) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.loading)
            CircularProgressIndicator(color: c.ink)
          else
            Icon(
              widget.error == null ? AppIcons.subscriptions : AppIcons.warning,
              size: 42,
              color: c.secondary,
            ),
          const SizedBox(height: 18),
          Text(
            widget.loading ? '正在加载订阅源…' : widget.error ?? '暂无订阅源',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, color: c.secondary),
          ),
          if (!widget.loading) ...[
            const SizedBox(height: 24),
            _button(
              c,
              widget.error == null ? '添加订阅源' : '重试',
              widget.error == null ? AppIcons.add : AppIcons.refresh,
              widget.error == null ? widget.onAdd : widget.onRetry,
              primary: true,
            ),
          ],
        ],
      ),
    ),
  );

  Widget _row(
    SubscriptionSource source,
    int index,
    MoonSubscriptionColors c,
    bool narrow,
  ) {
    final anchor = GlobalKey();
    final name = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: source.enabled ? c.icon : c.disabledIcon,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            AppIcons.subscriptions,
            size: 29,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Text(
            source.sourceName,
            style: TextStyle(
              fontSize: 19,
              color: source.enabled ? c.ink : c.secondary,
            ),
            maxLines: narrow ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final url = Tooltip(
      message: source.sourceUrl,
      child: Text(
        source.sourceUrl,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 18,
          color: source.enabled ? c.ink : c.secondary,
        ),
      ),
    );
    final updated = Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _formatTime(source.lastUpdateTime),
          style: TextStyle(fontSize: 17, color: c.secondary),
        ),
        if (!source.enabled)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: c.idle,
              border: Border.all(color: c.line),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '已禁用',
              style: TextStyle(fontSize: 13, color: c.secondary),
            ),
          ),
      ],
    );
    final more = SizedBox(
      width: 42,
      height: 40,
      child: IconButton(
        key: anchor,
        tooltip: '${source.sourceName}的更多操作',
        onPressed: () => _openMenu(source, anchor),
        style: IconButton.styleFrom(
          foregroundColor: c.ink,
          backgroundColor: c.idle,
          hoverColor: c.hover,
          focusColor: c.hover,
          side: BorderSide(color: c.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        icon: const Icon(AppIcons.readerMore, size: 24),
      ),
    );
    return InkWell(
      key: ValueKey('subscription-row-${source.sourceUrl}'),
      hoverColor: c.list,
      focusColor: c.hover,
      onTap: () => widget.onOpen(source),
      onLongPress: () => _openMenu(source, anchor),
      onSecondaryTap: () => _openMenu(source, anchor),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: index == 0 ? null : Border(top: BorderSide(color: c.line)),
        ),
        child: narrow
            ? Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          name,
                          const SizedBox(height: 6),
                          url,
                          const SizedBox(height: 6),
                          updated,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  more,
                ],
              )
            : Row(
                children: [
                  SizedBox(
                    width: 288,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: name,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 22),
                      child: url,
                    ),
                  ),
                  SizedBox(width: 244, child: updated),
                  SizedBox(
                    width: 58,
                    child: Align(alignment: Alignment.centerRight, child: more),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _menu(MoonSubscriptionColors c) {
    final source = _menuSource!;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _closeMenu},
      child: FocusScope(
        autofocus: true,
        child: Semantics(
          container: true,
          label: '${source.sourceName}操作',
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: c.menu,
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.menuEdge),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Column(
                  children: [
                    for (final (action, label, icon) in [
                      ('edit', '编辑', AppIcons.editSource),
                      ('refresh', '刷新', AppIcons.refresh),
                      (
                        'toggle',
                        source.enabled ? '禁用' : '启用',
                        AppIcons.toggleSource,
                      ),
                      ('delete', '删除', AppIcons.delete),
                    ])
                      Expanded(
                        child: TextButton(
                          autofocus: action == 'edit',
                          onPressed: action == 'refresh' && widget.refreshing
                              ? null
                              : () {
                                  _closeMenu();
                                  widget.onSourceAction(action, source);
                                },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white54,
                            overlayColor: c.hover,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(icon, size: 21),
                              const SizedBox(width: 14),
                              Text(label, style: const TextStyle(fontSize: 18)),
                            ],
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

  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '—';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
  }
}

class _SubscriptionForegroundClipper extends CustomClipper<Path> {
  const _SubscriptionForegroundClipper(this.holes);
  final List<(Rect, double)> holes;

  @override
  Path getClip(Size size) {
    var path = Path()..addRect(Offset.zero & size);
    for (final (rect, radius) in holes) {
      path = Path.combine(
        PathOperation.difference,
        path,
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_SubscriptionForegroundClipper oldClipper) =>
      oldClipper.holes.length != holes.length ||
      !Iterable.generate(
        holes.length,
        (i) => holes[i] == oldClipper.holes[i],
      ).every((same) => same);
}
