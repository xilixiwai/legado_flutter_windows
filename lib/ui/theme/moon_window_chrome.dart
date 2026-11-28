import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../../utils/logger.dart';
import 'app_icons.dart';
import 'moon_theme.dart';
import 'moon_shelf_search.dart';

/// One window frame above the Navigator, including pushed and switching pages.
/// Keep the child in the same slot when switching themes or fullscreen so routes
/// and page state survive. Only the caption's blank area handles window gestures.
class MoonWindowChrome extends StatefulWidget {
  const MoonWindowChrome({
    required this.enabled,
    required this.child,
    this.shelfSearch,
    this.showShelfSearch = false,
    this.backdropBuilder,
    super.key,
  });

  final bool enabled;
  final Widget child;
  final MoonShelfSearchState? shelfSearch;
  final bool showShelfSearch;
  final Widget Function(Widget child)? backdropBuilder;

  @override
  State<MoonWindowChrome> createState() => _MoonWindowChromeState();
}

class _MoonWindowChromeState extends State<MoonWindowChrome>
    with WidgetsBindingObserver, WindowListener {
  bool _maximized = false;
  bool _fullScreen = false;
  bool _keepCaptionSearchInFullScreen = false;
  final _minimizeFocus = FocusNode(debugLabel: 'moon-window-minimize');
  final _maximizeFocus = FocusNode(debugLabel: 'moon-window-maximize');
  final _closeFocus = FocusNode(debugLabel: 'moon-window-close');

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      WidgetsBinding.instance.addObserver(this);
      windowManager.addListener(this);
      unawaited(_refreshWindowState());
    }
  }

  @override
  void didUpdateWidget(covariant MoonWindowChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showShelfSearch && !widget.showShelfSearch) {
      widget.shelfSearch?.focus.unfocus();
    }
  }

  Future<void> _refreshWindowState() async {
    try {
      final values = await Future.wait([
        windowManager.isMaximized(),
        windowManager.isFullScreen(),
      ]);
      if (mounted && (_maximized != values[0] || _fullScreen != values[1])) {
        setState(() {
          _maximized = values[0];
          _recordFullScreen(values[1]);
        });
      }
    } on MissingPluginException {
      // Widget tests and secondary windows may have no window_manager plugin.
    } catch (error) {
      LogHelper.warning('[MoonWindow] 读取窗口状态失败', error: error);
    }
  }

  @override
  void didChangeMetrics() {
    // Windows can resize into fullscreen without the plugin's enter/leave event.
    if (Platform.isWindows) unawaited(_refreshWindowState());
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  void onWindowRestore() => unawaited(_refreshWindowState());

  @override
  void onWindowEnterFullScreen() => setState(() => _recordFullScreen(true));

  @override
  void onWindowLeaveFullScreen() => setState(() => _recordFullScreen(false));

  void _recordFullScreen(bool value) {
    if (value && !_fullScreen) {
      // A covered reader owns its fullscreen session. Keep the hidden shelf's
      // search in the caption until dispose has actually restored the window;
      // popping the route must not insert an intermediate page search row.
      _keepCaptionSearchInFullScreen = !widget.showShelfSearch;
    } else if (!value) {
      _keepCaptionSearchInFullScreen = false;
    }
    _fullScreen = value;
  }

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      LogHelper.warning('[MoonWindow] 窗口操作失败', error: error);
    }
  }

  Future<void> _toggleMaximize() => _perform(() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  });

  @override
  void dispose() {
    if (Platform.isWindows) {
      WidgetsBinding.instance.removeObserver(this);
      windowManager.removeListener(this);
    }
    _minimizeFocus.dispose();
    _maximizeFocus.dispose();
    _closeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && Platform.isWindows;
    final c = MoonThemeTokens.of(context);
    final framed = enabled && !_fullScreen;
    final rounded = framed && !_maximized;
    final radius = BorderRadius.circular(rounded ? 24 : 0);
    final ownsSearch =
        enabled &&
        (!_fullScreen || _keepCaptionSearchInFullScreen) &&
        widget.shelfSearch != null;
    final inCaption = framed && ownsSearch && widget.showShelfSearch;
    final content = LayoutBuilder(
      builder: (context, constraints) {
        // This caption is above the Navigator's own Overlay. Supply one for
        // tooltips without moving controls inside any individual page route.
        return Overlay.wrap(
          child: ClipRRect(
            borderRadius: radius,
            child: _backdrop(
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: widget.backdropBuilder == null && enabled
                      ? c.fallback
                      : null,
                ),
                child: Container(
                  foregroundDecoration: framed
                      ? BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: c.edge, width: .8),
                        )
                      : null,
                  child: Column(
                    children: [
                      ExcludeFocus(
                        excluding: !framed,
                        child: Offstage(
                          offstage: !framed,
                          child: MoonGlassPanel(
                            radius: 0,
                            shadow: false,
                            showBorder: false,
                            frosted: true,
                            fill: c.shellGlass(context),
                            child: SizedBox(
                              key: const ValueKey('moon-window-caption'),
                              height: 68,
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: constraints.maxWidth >= 1060
                                        ? 184
                                        : 72,
                                    child: GestureDetector(
                                      key: const ValueKey('moon-window-drag'),
                                      behavior: HitTestBehavior.opaque,
                                      onPanStart: (_) =>
                                          _perform(windowManager.startDragging),
                                      onDoubleTap: _toggleMaximize,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              AppIcons.library,
                                              color: c.ink,
                                              size: 25,
                                            ),
                                            if (constraints.maxWidth >=
                                                1060) ...[
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  'Legado 阅读',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: c.ink,
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (inCaption)
                                    Expanded(
                                      flex: 5,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          // Hit-test behind the field: spare
                                          // caption space drags, text does not.
                                          GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onPanStart: (_) => _perform(
                                              windowManager.startDragging,
                                            ),
                                            onDoubleTap: _toggleMaximize,
                                            child: const SizedBox.expand(),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                  ),
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      maxWidth: 440,
                                                    ),
                                                child: MoonShelfSearch(
                                                  search: widget.shelfSearch!,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Expanded(
                                    child: GestureDetector(
                                      key: const ValueKey(
                                        'moon-window-drag-space',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onPanStart: (_) =>
                                          _perform(windowManager.startDragging),
                                      onDoubleTap: _toggleMaximize,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  if (inCaption) const MoonShelfActions(),
                                  _button(
                                    '最小化',
                                    AppIcons.minimizeWindow,
                                    () => _perform(windowManager.minimize),
                                    c,
                                    focusNode: _minimizeFocus,
                                  ),
                                  _button(
                                    _maximized ? '还原窗口' : '最大化',
                                    _maximized
                                        ? AppIcons.restoreWindow
                                        : AppIcons.maximizeWindow,
                                    _toggleMaximize,
                                    c,
                                    focusNode: _maximizeFocus,
                                  ),
                                  // close() emits the existing guarded close request;
                                  // never bypass progress persistence with destroy().
                                  _button(
                                    '关闭窗口',
                                    AppIcons.close,
                                    () => _perform(windowManager.close),
                                    c,
                                    focusNode: _closeFocus,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: widget.child),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    final search = widget.shelfSearch;
    // Keep wrappers mounted when window state changes so the Navigator survives.
    // Only narrow outer edges accept resize gestures, never the reading area.
    final resizable = DragToResizeArea(
      resizeEdgeSize: 6,
      enableResizeEdges: rounded
          ? const [
              ResizeEdge.top,
              ResizeEdge.left,
              ResizeEdge.right,
              ResizeEdge.bottom,
            ]
          : const [],
      child: DragToResizeArea(
        resizeEdgeSize: 16,
        enableResizeEdges: rounded
            ? const [
                ResizeEdge.topLeft,
                ResizeEdge.topRight,
                ResizeEdge.bottomLeft,
                ResizeEdge.bottomRight,
              ]
            : const [],
        child: content,
      ),
    );
    final caption = CallbackShortcuts(
      bindings: inCaption
          ? {
              const SingleActivator(
                LogicalKeyboardKey.keyF,
                control: true,
              ): () =>
                  search?.focus.requestFocus(),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  search?.onEscape?.call(),
            }
          : const {},
      child: resizable,
    );
    return search == null
        ? caption
        : MoonShelfSearchScope(
            search: search,
            inCaption: ownsSearch,
            child: caption,
          );
  }

  Widget _backdrop(Widget child) =>
      widget.backdropBuilder?.call(child) ?? child;

  Widget _button(
    String label,
    IconData icon,
    VoidCallback onPressed,
    MoonThemeTokens c, {
    required FocusNode focusNode,
  }) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon, size: 19),
    focusNode: focusNode,
    style:
        IconButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: const Size(44, 44),
          maximumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ).copyWith(
          // These controls stay mounted when a profile hides the caption. Keep the
          // inherited text style compatible across the Moon and M3 button themes.
          textStyle: const WidgetStatePropertyAll(TextStyle(inherit: false)),
        ),
  );
}
