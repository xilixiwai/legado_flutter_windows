import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../../utils/logger.dart';
import '../../config/app_constants.dart';
import 'app_icons.dart';
import 'moon_chrome.dart';
import 'moon_theme.dart';
import 'moon_shelf_search.dart';
import 'moon_reader_window_scope.dart';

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
  bool _sidebarVisible = true;
  final _readerStyle = MoonReaderWindowController();
  final _minimizeFocus = FocusNode(debugLabel: 'moon-window-minimize');
  final _maximizeFocus = FocusNode(debugLabel: 'moon-window-maximize');
  final _closeFocus = FocusNode(debugLabel: 'moon-window-close');

  @override
  void initState() {
    super.initState();
    _readerStyle.addListener(_readerStyleChanged);
    if (Platform.isWindows) {
      WidgetsBinding.instance.addObserver(this);
      windowManager.addListener(this);
      unawaited(_refreshWindowState());
    }
  }

  void _readerStyleChanged() {
    if (mounted) setState(() {});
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
    _readerStyle.removeListener(_readerStyleChanged);
    _readerStyle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && Platform.isWindows;
    final c = MoonThemeTokens.of(context);
    final reader = _readerStyle.value;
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
                          child: _captionSurface(
                            context,
                            c,
                            reader,
                            SizedBox(
                              key: const ValueKey('moon-window-caption'),
                              height: MoonWindowLayout.captionHeight,
                              child: _captionContent(
                                context,
                                c,
                                constraints.maxWidth,
                                inCaption,
                                reader?.ink,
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
    return MoonReaderWindowScope(
      style: _readerStyle,
      child: MoonSidebarScope(
        visible: _sidebarVisible,
        onToggle: _toggleSidebar,
        child: search == null
            ? caption
            : MoonShelfSearchScope(
                search: search,
                inCaption: ownsSearch,
                child: caption,
              ),
      ),
    );
  }

  Widget _captionSurface(
    BuildContext context,
    MoonThemeTokens c,
    MoonReaderWindowStyle? reader,
    Widget child,
  ) {
    if (reader != null) {
      return Material(
        key: const ValueKey('moon-reader-caption-surface'),
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: TextStyle(
            inherit: false,
            color: reader.ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
          ),
          child: child,
        ),
      );
    }
    return MoonGlassPanel(
      radius: 0,
      shadow: false,
      showBorder: false,
      frosted: true,
      fill: c.shellGlass(context),
      child: child,
    );
  }

  void _toggleSidebar() => setState(() => _sidebarVisible = !_sidebarVisible);

  Widget _captionContent(
    BuildContext context,
    MoonThemeTokens c,
    double width,
    bool inCaption,
    Color? readerInk,
  ) {
    final wide = width >= 1060 || readerInk != null;
    final ink = readerInk ?? c.ink;
    // Equal reserved sides keep the field centred on the whole window while
    // leaving room for both branding and trailing actions in narrow windows.
    final searchWidth = (width - 500).clamp(0.0, 440.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _perform(windowManager.startDragging),
          onDoubleTap: _toggleMaximize,
          child: const SizedBox.expand(),
        ),
        Row(
          children: [
            SizedBox(
              width: wide ? 184 : 56,
              child: GestureDetector(
                key: const ValueKey('moon-window-drag'),
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _perform(windowManager.startDragging),
                onDoubleTap: _toggleMaximize,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: wide ? 18 : 15),
                  child: Row(
                    children: [
                      Icon(AppIcons.library, color: ink, size: 22),
                      if (wide) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Legado 阅读',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              inherit: false,
                              color: ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            GestureDetector(
              key: const ValueKey('moon-window-drag-space'),
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => _perform(windowManager.startDragging),
              onDoubleTap: _toggleMaximize,
              child: const SizedBox(width: 16, height: double.infinity),
            ),
            if (inCaption) const MoonShelfActions(),
            _button(
              '最小化',
              AppIcons.minimizeWindow,
              () => _perform(windowManager.minimize),
              ink,
              focusNode: _minimizeFocus,
            ),
            _button(
              _maximized ? '还原窗口' : '最大化',
              _maximized ? AppIcons.restoreWindow : AppIcons.maximizeWindow,
              _toggleMaximize,
              ink,
              focusNode: _maximizeFocus,
            ),
            // close() keeps the existing progress-saving close handler.
            _button(
              '关闭窗口',
              AppIcons.close,
              () => _perform(windowManager.close),
              ink,
              focusNode: _closeFocus,
            ),
            const SizedBox(width: 6),
          ],
        ),
        if (inCaption)
          Center(
            child: SizedBox(
              width: searchWidth,
              child: MoonShelfSearch(search: widget.shelfSearch!),
            ),
          ),
      ],
    );
  }

  Widget _backdrop(Widget child) =>
      widget.backdropBuilder?.call(child) ?? child;

  Widget _button(
    String label,
    IconData icon,
    VoidCallback onPressed,
    Color ink, {
    required FocusNode focusNode,
  }) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon, size: 19),
    focusNode: focusNode,
    style:
        IconButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(44, 44),
          maximumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
