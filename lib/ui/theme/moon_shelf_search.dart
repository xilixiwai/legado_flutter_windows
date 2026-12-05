import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/bookshelf_provider.dart';
import '../../providers/read_config_provider.dart';
import '../../config/app_constants.dart';
import 'app_icons.dart';
import 'moon_theme.dart';

/// One editing/focus state while the shelf field moves between caption and page.
/// Owned by the app; the shelf only binds its existing Escape/selection action.
class MoonShelfSearchState {
  final controller = TextEditingController();
  final focus = FocusNode(debugLabel: 'moon-shelf-search');
  VoidCallback? onEscape;

  void dispose() {
    onEscape = null;
    controller.dispose();
    focus.dispose();
  }
}

class MoonShelfSearchScope extends InheritedWidget {
  const MoonShelfSearchScope({
    required this.search,
    required this.inCaption,
    required super.child,
    super.key,
  });

  final MoonShelfSearchState search;
  // Ownership is independent of whether a pushed route hides the caption field.
  final bool inCaption;

  static MoonShelfSearchScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MoonShelfSearchScope>();

  @override
  bool updateShouldNotify(MoonShelfSearchScope oldWidget) =>
      oldWidget.search != search || oldWidget.inCaption != inCaption;
}

/// Uses the existing shelf filter; this is not online/global search.
class MoonShelfSearch extends StatelessWidget {
  const MoonShelfSearch({required this.search, super.key});
  final MoonShelfSearchState search;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    void change(String value) =>
        context.read<BookshelfProvider>().setSearchKeyword(value.trim());
    void clear() {
      search.controller.clear();
      change('');
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            search.focus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          final escape = search.onEscape;
          if (escape == null) {
            clear();
          } else {
            escape();
          }
        },
      },
      child: ValueListenableBuilder(
        valueListenable: search.controller,
        builder: (context, value, _) => MoonGlassPanel(
          radius: 24,
          shadow: false,
          fill: c.searchGlass(context),
          child: SizedBox(
            height: MoonWindowLayout.searchHeight,
            child: TextField(
              controller: search.controller,
              focusNode: search.focus,
              textAlignVertical: TextAlignVertical.center,
              maxLines: 1,
              style: TextStyle(
                color: c.searchInk(context),
                fontSize: 14,
                height: 1.2,
              ),
              cursorColor: c.searchInk(context),
              decoration: InputDecoration(
                hintText: '搜索书名或作者…',
                hintStyle: TextStyle(
                  color: c.searchMuted(context),
                  fontSize: 14,
                  height: 1.2,
                ),
                filled: false,
                isDense: true,
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: MoonWindowLayout.searchHeight,
                  maxHeight: MoonWindowLayout.searchHeight,
                ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: MoonWindowLayout.searchHeight,
                  maxHeight: MoonWindowLayout.searchHeight,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: c.accent, width: 1.6),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 0,
                ),
                prefixIcon: Icon(
                  AppIcons.search,
                  size: 21,
                  color: c.searchMuted(context),
                ),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        icon: Icon(
                          AppIcons.close,
                          size: 18,
                          color: c.searchInk(context),
                        ),
                        onPressed: clear,
                      ),
              ),
              onChanged: change,
            ),
          ),
        ),
      ),
    );
  }
}

/// Route visibility is presentation state, independent of library/search data.
class MoonCaptionRouteObserver extends NavigatorObserver {
  MoonCaptionRouteObserver(this.onRootVisibility);
  final ValueChanged<bool> onRootVisibility;
  int _revision = 0;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    final revision = ++_revision;
    // Navigator may be laying out its initial route: notify after that frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (revision == _revision) onRootVisibility(topRoute.isFirst);
    });
  }
}

class MoonShelfActions extends StatelessWidget {
  const MoonShelfActions({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final provider = context.watch<BookshelfProvider>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '刷新书架',
          onPressed: provider.isRefreshing ? null : provider.loadBooks,
          icon: const Icon(AppIcons.refresh, size: 20),
        ),
        IconButton(
          tooltip: '切换应用深浅模式',
          onPressed: () async {
            final config = context.read<ReadConfigProvider>();
            try {
              await config.setAppDarkMode(!config.isAppDarkMode);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('外观设置未能保存，请重试')));
              }
            }
          },
          icon: Icon(
            c.dark ? AppIcons.appearance : AppIcons.darkMode,
            size: 20,
          ),
        ),
      ],
    );
  }
}
