import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/ui_appearance.dart';

/// Moon pages share the scene behind the Navigator. The Windows Material zoom
/// transition paints a surface over it, so switch these pages in one frame.
PageRoute<T> buildMoonPageRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  if (MoonThemeTokens.maybeOf(context) == null) {
    return MaterialPageRoute<T>(builder: builder);
  }
  return PageRouteBuilder<T>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => builder(context),
  );
}

/// Application settings roles from the approved MHS-GLASS-1 HTML.
@immutable
class MoonAppSettingsColors {
  const MoonAppSettingsColors(this.palette);

  factory MoonAppSettingsColors.of(BuildContext context) =>
      MoonAppSettingsColors(MoonReaderSettingsColors.of(context));

  final MoonReaderSettingsColors palette;
  Color get ink => palette.ink;
  Color get secondary => palette.secondary;
  List<Color> get surface => palette.surface;
  Color? get textBacking => palette.textBacking;
  Color get edge => palette.edge;
  Color get line =>
      palette.lightScene ? const Color(0x385073A5) : const Color(0x38DCE8FF);
  Color get danger =>
      palette.lightScene ? const Color(0xFFA62543) : const Color(0xFFFFB9C4);
  static const idle = Color(0x3393B5FF);
  static const hover = Color(0x4D93B5FF);
  static const focus = Color(0xFFB3C9FF);
  static const dangerFill = Color(0x33B95671);
  static const dangerHover = Color(0x52B95671);
  static const dangerEdge = Color(0x8CFFAFBE);
  static const switchOn = Color(0xFF5C85ED);
  static const switchOff = Color(0x66466799);
}

/// MHS-GLASS-1 material for the approved reader theme settings surface.
/// The reader excludes covered foreground; this surface never paints a scene.
@immutable
class MoonReaderSettingsColors {
  const MoonReaderSettingsColors({
    required this.lightScene,
    this.panelOpacity = UiAppearance.defaultPanelOpacity,
  });
  factory MoonReaderSettingsColors.of(BuildContext context) =>
      MoonReaderSettingsColors(
        lightScene: MoonSceneScope.needsTextBackingOf(context),
        panelOpacity: MoonThemeTokens.of(context).panelOpacity,
      );
  final bool lightScene;
  final double panelOpacity;
  Color get menu =>
      MoonThemeTokens(dark: false, panelOpacity: panelOpacity).menuSurface;
  Color menuMaterial(Color color) => MoonThemeTokens(
    dark: false,
    panelOpacity: panelOpacity,
  ).menuMaterial(color);
  Color get ink => lightScene ? const Color(0xFF19365D) : Colors.white;
  Color get secondary =>
      lightScene ? const Color(0xFF29496F) : const Color(0xFFEDF2FF);
  // The scene flag requests backing for arbitrary images, including black
  // images at dim=0. Keep the light local foreground paired with a stable
  // substrate rather than inferring brightness from a file path or shell.
  Color? get textBacking => lightScene ? const Color(0xFFF8FAFF) : null;
  List<Color> get surface =>
      (lightScene
              ? const [Color(0x4D93B2E0), Color(0x2E85A7D6)]
              : const [Color(0x425B7CB1), Color(0x245775A6)])
          .map(
            (color) => MoonThemeTokens(
              dark: false,
              panelOpacity: panelOpacity,
            ).material(color),
          )
          .toList();
  Color get edge =>
      lightScene ? const Color(0x8C5073A5) : const Color(0xA1DCE8FF);
  Color get selectedEdge =>
      lightScene ? const Color(0xBF4068A5) : const Color(0xD6DEEDFF);
  Color get progress =>
      lightScene ? const Color(0xFF436FC5) : const Color(0xFFA7C2FF);
  Color get track =>
      lightScene ? const Color(0x52466799) : const Color(0x4DC4D6FB);
  static const group = Color(0x0F142641);
  static const line = Color(0x4DDCE8FF);
  static const tabLine = Color(0x38DCE8FF);
  static const idle = Color(0x3393B5FF);
  static const hover = Color(0x4D93B5FF);
  static const selected = Color(0x616E9DF5);
  static const selectedHover = Color(0x7A87B0FF);
  static const focus = Color(0xFFB3C9FF);
  static const check = Color(0xFF5E88EE);
  static const imageLabel = Color(0xC219365D);
  static const thumbRing = Color(0xFF85A6FF);
  // Native Material menus accept a flat fill: use the first approved menu
  // stop for readable normal/selected rows; custom menus keep both stops.
  static const menuSurface = menuTop;
  static const menuTop = Color(0xD1233959);
  static const menuBottom = Color(0xB3314C74);
  static const menuInk = Colors.white;
  static const menuEdge = Color(0xA1DCE8FF);
  static const dropdownField = Color(0x472C4C7B);
  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: surface,
  );
}

/// Shared silver-blue material; frost stays inside visible panel bounds.
abstract final class MoonReaderToolbarColors {
  static LinearGradient gradient(BuildContext context) =>
      MoonReaderSettingsColors.of(context).gradient;
  static const double blurSigma = 10;
}

/// Main-menu foreground and interactions over the shared window scene.
@immutable
class MoonMainMenuColors {
  const MoonMainMenuColors({this.lightScene = false});
  factory MoonMainMenuColors.of(BuildContext context) => MoonMainMenuColors(
    lightScene: MoonReaderSettingsColors.of(context).lightScene,
  );
  final bool lightScene;

  Color get ink => lightScene ? const Color(0xFF19365D) : Colors.white;
  Color get secondary =>
      lightScene ? const Color(0xFF29496F) : const Color(0xFFF2F6FF);
  Color get divider => const Color(0x14FFFFFF);
  Color get rowHover => const Color(0x3393B5FF);
  Color get rowBorder => const Color(0x47DCE8FF);
  static const focus = Color(0xFFB3C9FF);
}

abstract final class MoonMainMenuLayout {
  static const double minWidth = 210;
  static const double maxWidth = 240;
  static const double widthFraction = .20;
  static const double groupHeaderHeight = 40;
  static const double entryHeight = 36;

  static double widthForViewport(double width) =>
      (width * widthFraction).clamp(minWidth, maxWidth).toDouble();
}

/// MHS-GLASS-1 surfaces and interaction states for dense source management.
/// The panel remains translucent over the shared scene; bright user scenes
/// switch the foreground and edge to the approved light-scene palette.
@immutable
class MoonBookSourceManagerColors {
  const MoonBookSourceManagerColors({required this.readerPalette});

  factory MoonBookSourceManagerColors.of(BuildContext context) =>
      MoonBookSourceManagerColors(
        readerPalette: MoonReaderSettingsColors.of(context),
      );

  final MoonReaderSettingsColors readerPalette;

  bool get lightScene => readerPalette.lightScene;
  List<Color> get panel => readerPalette.surface;
  Color get ink => readerPalette.ink;
  Color get secondary => readerPalette.secondary;
  Color get edge => readerPalette.edge;
  Color get selectedEdge => readerPalette.selectedEdge;
  Color get pill =>
      lightScene ? const Color(0x2E6A91CE) : MoonReaderSettingsColors.idle;
  Color get hover =>
      lightScene ? const Color(0x455F89CD) : MoonReaderSettingsColors.hover;
  Color get selected => MoonReaderSettingsColors.selected;
  Color get field =>
      lightScene ? const Color(0x2E85A7D6) : const Color(0x472C4C7B);
  Color get header =>
      lightScene ? const Color(0x29FFFFFF) : const Color(0x1A142641);
  Color get separator => const Color(0x2EDCE8FF);
  Color get menuSurface => readerPalette.menu;
  // Match the approved compact dropdown in the reader's paragraph settings.
  Color get dropdownSurface => readerPalette.menu;
  Color get dropdownEdge => MoonReaderSettingsColors.menuEdge;
  Color get danger => const Color(0xFFFFB4BD);
  Color get focus => MoonReaderSettingsColors.focus;
}

/// MHS-GLASS-1 roles for book-source subscription and update management.
/// This remains distinct from RSS/content subscription surface semantics.
@immutable
class MoonRuleSubColors {
  const MoonRuleSubColors(this.palette);

  factory MoonRuleSubColors.of(BuildContext context) =>
      MoonRuleSubColors(MoonReaderSettingsColors.of(context));

  final MoonReaderSettingsColors palette;

  bool get lightScene => palette.lightScene;
  Color get ink => palette.ink;
  Color get secondary => palette.secondary;
  Color get edge => palette.edge;
  Color get selectedEdge => palette.selectedEdge;
  Color get focus => MoonReaderSettingsColors.focus;
  List<Color> get panel => palette.surface;
  Color get header =>
      lightScene ? const Color(0x2670A0D0) : const Color(0x26142641);
  Color get line =>
      lightScene ? const Color(0x405073A5) : const Color(0x33DCE8FF);
  Color get idle =>
      lightScene ? const Color(0x3393B2E0) : MoonReaderSettingsColors.idle;
  Color get hover =>
      lightScene ? const Color(0x4D85A7D6) : MoonReaderSettingsColors.hover;
  Color get selected => MoonReaderSettingsColors.selected;
  Color get field =>
      lightScene ? const Color(0x3385A7D6) : const Color(0x472C4C7B);
  Color get dialogEdge =>
      lightScene ? const Color(0xBD5073A5) : const Color(0xBDDCE8FF);
  List<Color> get dialog => palette.surface;
  Color get success => const Color(0xFF45C87A);
  Color get warning => const Color(0xFFFFCF83);
}

abstract final class MoonRuleSubLayout {
  static const double tableRadius = 16;
  static const double dialogRadius = 20;
  static const double controlRadius = 10;
  static const double compactBreakpoint = 720;
  static const double narrowBreakpoint = 660;
}

/// MHS-GLASS-1 colors for the book source editor workspace.
@immutable
class MoonBookSourceEditColors {
  const MoonBookSourceEditColors({required this.readerPalette});

  factory MoonBookSourceEditColors.of(BuildContext context) =>
      MoonBookSourceEditColors(
        readerPalette: MoonReaderSettingsColors.of(context),
      );

  final MoonReaderSettingsColors readerPalette;

  bool get lightScene => readerPalette.lightScene;
  Color get ink => readerPalette.ink;
  Color get secondary => readerPalette.secondary;
  List<Color> get panel => readerPalette.surface;
  Color get edge => readerPalette.edge;
  Color get selectedEdge => readerPalette.selectedEdge;
  Color get selected => MoonReaderSettingsColors.selected;
  Color get softEdge =>
      lightScene ? const Color(0x545073A5) : const Color(0x54DCE8FF);
  Color get field =>
      lightScene ? const Color(0x3385A7D6) : const Color(0x3393B5FF);
  Color get focus => MoonReaderSettingsColors.focus;
}

/// MHS-GLASS-1 roles used by the approved content subscription manager.
@immutable
class MoonSubscriptionColors {
  const MoonSubscriptionColors(this.palette);
  factory MoonSubscriptionColors.of(BuildContext context) =>
      MoonSubscriptionColors(MoonReaderSettingsColors.of(context));
  final MoonReaderSettingsColors palette;
  Color get ink => palette.ink;
  Color get secondary => palette.secondary;
  Color? get textBacking => palette.textBacking;
  Color get edge => palette.edge;
  Color get selectedEdge => palette.selectedEdge;
  List<Color> get surface => palette.surface;
  Color get idle => MoonReaderSettingsColors.idle;
  Color get hover => MoonReaderSettingsColors.hover;
  Color get selected => MoonReaderSettingsColors.selected;
  Color get focus => MoonReaderSettingsColors.focus;
  Color get list => const Color(0x1A142641);
  Color get line =>
      palette.lightScene ? const Color(0x405073A5) : const Color(0x33DCE8FF);
  Color get icon => const Color(0xFF19A5EA);
  Color get disabledIcon => const Color(0xFF9BA7B9);
  Color get menuEdge => const Color(0xA1DCE8FF);
  List<Color> get menu => [
    palette.menuMaterial(MoonReaderSettingsColors.menuTop),
    palette.menuMaterial(MoonReaderSettingsColors.menuBottom),
  ];
}

/// Approved RSS source list and dialogs; the shared scene is painted by shell.
@immutable
class MoonRssColors {
  const MoonRssColors(this.palette);
  factory MoonRssColors.of(BuildContext context) =>
      MoonRssColors(MoonReaderSettingsColors.of(context));
  final MoonReaderSettingsColors palette;
  Color get ink => palette.ink;
  Color get secondary => palette.secondary;
  Color? get textBacking => palette.textBacking;
  Color get edge => palette.edge;
  Color get selectedEdge => palette.selectedEdge;
  List<Color> get surface => palette.surface;
  Color get idle => MoonReaderSettingsColors.idle;
  Color get hover => MoonReaderSettingsColors.hover;
  Color get selected => MoonReaderSettingsColors.selected;
  Color get selectedHover => MoonReaderSettingsColors.selectedHover;
  Color get focus => MoonReaderSettingsColors.focus;
  Color get field =>
      palette.lightScene ? const Color(0x2E85A7D6) : const Color(0x472C4C7B);
  Color get fieldHover =>
      palette.lightScene ? const Color(0x4585A7D6) : const Color(0x595B85C8);
  Color get line =>
      palette.lightScene ? const Color(0x3D5073A5) : const Color(0x3DDCE8FF);
  Color get list => const Color(0x1A142641);
  Color get sourceIcon => const Color(0xFFF47735);
  Color get disabledIcon => const Color(0xFF9BA7B9);
  Color get success => const Color(0xFF43BD91);
  List<Color> get notice => [
    palette.menuMaterial(const Color(0xC23F5C92)),
    palette.menuMaterial(const Color(0xAD35507F)),
  ];
}

/// Moon RSS article surfaces and status treatments from the article preview.
@immutable
class MoonRssArticleColors extends MoonRssColors {
  const MoonRssArticleColors(super.palette);

  factory MoonRssArticleColors.of(BuildContext context) =>
      MoonRssArticleColors(MoonReaderSettingsColors.of(context));

  @override
  Color get idle => palette.lightScene ? const Color(0x29608BD2) : super.idle;
  @override
  Color get hover => palette.lightScene ? const Color(0x3D608BD2) : super.hover;
  @override
  Color get selected =>
      palette.lightScene ? const Color(0x526E9DF5) : super.selected;
  @override
  Color get selectedHover =>
      palette.lightScene ? const Color(0x6B6E9DF5) : super.selectedHover;
  @override
  Color get list => palette.lightScene ? const Color(0x29FFFFFF) : super.list;
  Color get rowBacking =>
      palette.lightScene ? Colors.transparent : const Color(0x3D142641);
  Color get toolbarBacking =>
      palette.lightScene ? idle : const Color(0x451B385E);
  Color get unread => const Color(0xFFB6DCFF);
  Color get onUnread => const Color(0xFF1A4377);
  Color get menuInk => Colors.white;
  Color get menuEdge => const Color(0xA1DCE8FF);
  Color get menuHover => MoonReaderSettingsColors.hover;
  List<Color> get menu => [
    palette.menuMaterial(MoonReaderSettingsColors.menuTop),
    palette.menuMaterial(MoonReaderSettingsColors.menuBottom),
  ];
  static const confirmInk = Color(0xFF19365D);
  static const confirmSurface = [Color(0xFFF4F7FF), Color(0xFFE6EFFE)];
  static const confirmCancel = Color(0xFFE8F0FE);
  static const confirmLine = Color(0xFFA0B7D8);
  static const confirmAction = Color(0xFF436FC5);
  static const confirmWarning = Color(0xFFFFB730);
  static const onConfirmWarning = Color(0xFF392602);
}

/// 月隐山海的共享材质。背景由应用背景层加载，正文仍使用独立阅读配置。
@immutable
class MoonThemeTokens extends ThemeExtension<MoonThemeTokens> {
  const MoonThemeTokens({
    required this.dark,
    this.lightScene = false,
    this.panelOpacity = UiAppearance.defaultPanelOpacity,
  });

  final bool dark;
  final bool lightScene;
  final double panelOpacity;
  bool get darkInk => !dark && lightScene;

  static MoonThemeTokens? maybeOf(BuildContext context) =>
      Theme.of(context).extension<MoonThemeTokens>();

  static MoonThemeTokens of(BuildContext context) =>
      maybeOf(context) ??
      MoonThemeTokens(dark: Theme.of(context).brightness == Brightness.dark);

  Color _tone(int light, int night) => Color(dark ? night : light);

  Color get ink => darkInk ? const Color(0xFF19365D) : Colors.white;
  Color get muted =>
      darkInk ? const Color(0xFF29496F) : const Color(0xFFEDF2FF);
  Color get accent =>
      darkInk ? const Color(0xFF436FC5) : const Color(0xFFA7C2FF);
  Color get onAccent => darkInk ? Colors.white : const Color(0xFF203D67);
  Color material(Color color) => color.withValues(
    alpha: (color.a * panelOpacity / UiAppearance.defaultPanelOpacity).clamp(
      .06,
      .64,
    ),
  );
  Color menuMaterial(Color color) => color.withValues(
    alpha: (color.a + (panelOpacity - UiAppearance.defaultPanelOpacity) * .4)
            .clamp(.76, .88),
  );
  Color get menuSurface => menuMaterial(MoonReaderSettingsColors.menuSurface);
  Color get surface =>
      material(darkInk ? const Color(0x4D93B2E0) : const Color(0x425B7CB1));
  Color get glass => surface;
  Color get copyTextBacking =>
      dark ? const Color(0xFF142641) : const Color(0xFFF8FAFF);
  Color get glassSelected => material(MoonReaderSettingsColors.selected);
  Color get glassField => material(const Color(0x472C4C7B));
  Color searchInk(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF19365D)
      : const Color(0xFFF5F8FF);
  Color searchMuted(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF2C4970)
      : const Color(0xFFE4ECFA);
  Color navigationInk(BuildContext context) => searchInk(context);
  Color navigationGlass(BuildContext context) => surface;
  Color get textScrim => surface;
  Color shellGlass(BuildContext context) =>
      MoonSceneScope.needsTextBackingOf(context) ? textScrim : glass;
  Color searchGlass(BuildContext context) =>
      MoonSceneScope.needsTextBackingOf(context) ? copyTextBacking : field;
  Color get panel => surface;
  Color get statsPanelTop => material(const Color(0x425B7CB1));
  Color get statsPanelBottom => material(const Color(0x245775A6));
  Color get statsPanelBorder => const Color(0xA1DCE8FF);
  Color get statsLightPanelTop => material(const Color(0x4D93B2E0));
  Color get statsLightPanelBottom => material(const Color(0x2E85A7D6));
  Color get statsLightPanelBorder => const Color(0x8C5073A5);
  Color get statsDialogTop => menuMaterial(const Color(0xC23F5C92));
  Color get statsDialogBottom => menuMaterial(const Color(0xAD35507F));
  Color get statsDialogBorder => const Color(0xA1DCE8FF);
  Color get statsButton => const Color(0x1F93B5FF);
  Color get statsBook => const Color(0x3393B5FF);
  Color get statsGrid => const Color(0x2EDCE8FF);
  Color get statsLine => const Color(0x52DCE8FF);
  Color get statsSelected => const Color(0x616E9DF5);
  Color get statsSelectedEdge => const Color(0xD6DEEDFF);
  Color get statsMenuTop => menuSurface;
  Color get statsMenuBottom =>
      menuMaterial(MoonReaderSettingsColors.menuBottom);
  Color get statsMenuHover => const Color(0x4D93B5FF);
  List<Color> get statsBar => const [Color(0xC7BED3FF), Color(0x80779EE0)];
  List<Color> get statsBarToday => const [Color(0xEBCDDFFF), Color(0xAD759EEB)];
  List<Color> get statsBarHover => const [Color(0xEBDCEAFF), Color(0xB887B0FF)];
  Color statsInk(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF19365D)
      : ink;
  Color statsMuted(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF29496F)
      : const Color(0xFFEDF2FF);
  Color statsAccent(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF436FC5)
      : accent;
  Color get edge =>
      darkInk ? const Color(0x8C5073A5) : MoonReaderSettingsColors.menuEdge;
  Color get shadow => _tone(0x4D102848, 0x66070F20);
  Color get selected => MoonReaderSettingsColors.selected;
  Color get field => glassField;
  Color get hover => MoonReaderSettingsColors.hover;
  Color get fallback => _tone(0xFF2C486D, 0xFF182C47);
  Color get highlight => _tone(0x5CF4F8FF, 0x35D6E5FF);

  static const double controlRadius = 12;
  static const double panelRadius = 18;
  static const double navigationWidth = 192;

  @override
  MoonThemeTokens copyWith({
    bool? dark,
    bool? lightScene,
    double? panelOpacity,
  }) => MoonThemeTokens(
    dark: dark ?? this.dark,
    lightScene: lightScene ?? this.lightScene,
    panelOpacity: panelOpacity ?? this.panelOpacity,
  );

  @override
  MoonThemeTokens lerp(covariant MoonThemeTokens? other, double t) =>
      other == null || t < .5 ? this : other;
}

/// Only arbitrary or brightened scenes need stronger local text backing.
/// Keep this presentation state shared by the caption, navigation and panels.
class MoonSceneScope extends StatelessWidget {
  const MoonSceneScope({
    required this.needsTextBacking,
    required this.child,
    this.panelOpacity,
    super.key,
  });

  final bool needsTextBacking;
  final Widget child;
  final double? panelOpacity;

  static bool needsTextBackingOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_MoonSceneData>()
          ?.needsTextBacking ??
      false;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final moon = base.extension<MoonThemeTokens>();
    final themed = Theme(
      data: moon == null
          ? base
          : buildMoonTheme(
              base.brightness,
              lightScene: needsTextBacking,
              panelOpacity: panelOpacity ?? moon.panelOpacity,
            ).copyWith(
              extensions: [
                ...base.extensions.values.where((e) => e is! MoonThemeTokens),
                moon.copyWith(
                  lightScene: needsTextBacking,
                  panelOpacity: panelOpacity,
                ),
              ],
            ),
      child: child,
    );
    return _MoonSceneData(needsTextBacking: needsTextBacking, child: themed);
  }
}

class _MoonSceneData extends InheritedWidget {
  const _MoonSceneData({required this.needsTextBacking, required super.child});
  final bool needsTextBacking;
  @override
  bool updateShouldNotify(_MoonSceneData oldWidget) =>
      oldWidget.needsTextBacking != needsTextBacking;
}

/// Popup items containing ListTile (including native checked items) resolve
/// colors separately from PopupMenuTheme. Keep their foreground in the menu
/// role without changing native item layout, selection or checked semantics.
List<PopupMenuEntry<T>> appPopupMenuEntries<T>(
  List<PopupMenuEntry<T>> entries,
) => [for (final entry in entries) _AppPopupMenuEntry<T>(entry: entry)];

class _AppPopupMenuEntry<T> extends PopupMenuEntry<T> {
  const _AppPopupMenuEntry({required this.entry});
  final PopupMenuEntry<T> entry;

  @override
  double get height => entry.height;
  @override
  bool represents(T? value) => entry.represents(value);
  @override
  State<_AppPopupMenuEntry<T>> createState() => _AppPopupMenuEntryState<T>();
}

class _AppPopupMenuEntryState<T> extends State<_AppPopupMenuEntry<T>> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<MoonThemeTokens>() == null) return widget.entry;
    final entry = widget.entry;
    final enabled = entry is! PopupMenuItem<T> || entry.enabled;
    final ink = enabled
        ? MoonReaderSettingsColors.menuInk
        : MoonReaderSettingsColors.menuInk.withValues(alpha: .48);
    return Theme(
      data: theme.copyWith(
        iconTheme: theme.iconTheme.copyWith(color: ink),
        listTileTheme: theme.listTileTheme.copyWith(
          textColor: ink,
          iconColor: ink,
          selectedColor: ink,
        ),
      ),
      child: widget.entry,
    );
  }
}

/// The same item is mounted inside a DropdownButton when closed and in its
/// separate route when open. Resolve foreground at that actual mount point.
/// Keeps native selection, focus, form validation and item geometry intact.
class AppDropdownMenuItem<T> extends DropdownMenuItem<T> {
  AppDropdownMenuItem({
    super.key,
    super.value,
    super.onTap,
    super.enabled,
    super.alignment,
    required Widget child,
  }) : super(child: _MoonDropdownLabel<T>(child: child));
}

class _MoonDropdownLabel<T> extends StatelessWidget {
  const _MoonDropdownLabel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final moon = MoonThemeTokens.maybeOf(context);
    if (moon == null) return child;
    final closed =
        context.findAncestorWidgetOfExactType<DropdownButton<T>>() != null;
    return IconTheme.merge(
      data: IconThemeData(
        color: closed ? moon.searchInk(context) : Colors.white,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: closed ? moon.searchInk(context) : Colors.white,
        ),
        child: child,
      ),
    );
  }
}

/// Shared fill and rim. Only the two fixed chrome regions opt into frost;
/// cards and reader content never acquire a backdrop filter through reuse.
class MoonGlassPanel extends StatelessWidget {
  const MoonGlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius,
    this.radius = MoonThemeTokens.panelRadius,
    this.selected = false,
    this.hovered = false,
    this.shadow = true,
    this.fill,
    this.gradient,
    this.backing,
    this.borderColor,
    this.borderWidth,
    this.frosted = false,
    this.showBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final double radius;
  final bool selected;
  final bool hovered;
  final bool shadow;
  final Color? fill;
  final LinearGradient? gradient;

  /// Optional stable substrate beneath the original translucent material.
  final Color? backing;
  final Color? borderColor;
  final double? borderWidth;
  final bool frosted;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final rounding = borderRadius ?? BorderRadius.circular(radius);
    final base = fill ?? (selected ? c.glassSelected : c.shellGlass(context));
    final top = Color.alphaBlend(
      c.highlight.withValues(
        alpha: frosted ? (c.dark ? .06 : .035) : (hovered ? .09 : .035),
      ),
      base,
    );
    final tint = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: rounding,
        gradient:
            gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, base],
            ),
        border: showBorder
            ? Border.all(
                color: borderColor ?? (selected ? c.accent : c.edge),
                width: borderWidth ?? (selected ? 1.2 : .8),
              )
            : null,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: c.shadow,
                  blurRadius: 24,
                  spreadRadius: -8,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: rounding,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
    // BoxDecoration ignores color when gradient is present. Paint the stable
    // substrate separately so a translucent gradient really composites on it.
    final surface = backing == null
        ? tint
        : DecoratedBox(
            decoration: BoxDecoration(color: backing, borderRadius: rounding),
            child: tint,
          );
    if (!frosted) return surface;
    // This region has its own clip; the outer window clip would filter too much.
    return ClipRRect(
      borderRadius: rounding,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: c.dark ? 12 : 4,
          sigmaY: c.dark ? 12 : 4,
        ),
        child: surface,
      ),
    );
  }
}

/// Local copy support for arbitrary or brightened scenes. Default mountain
/// scenes retain their original geometry and material, without a new layer.
class MoonSceneTextBacking extends StatelessWidget {
  const MoonSceneTextBacking({
    required this.child,
    this.padding = const EdgeInsets.all(6),
    this.radius = MoonThemeTokens.controlRadius,
    this.palette,
    this.align = true,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final MoonReaderSettingsColors? palette;
  final bool align;

  @override
  Widget build(BuildContext context) {
    final backing = (palette ?? MoonReaderSettingsColors.of(context)).textBacking;
    if (backing == null) return child;
    final supported = DecoratedBox(
      decoration: BoxDecoration(
        color: backing,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Padding(padding: padding, child: child),
    );
    return align
        ? Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: supported,
          )
        : supported;
  }
}

/// A feathered backing for copy on arbitrary images, without a large panel rim.
class MoonCopyScrim extends StatelessWidget {
  const MoonCopyScrim({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.enabled = true,
    this.fadeToScene = true,
    this.solidBacking,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool enabled;
  final bool fadeToScene;
  final Color? solidBacking;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    if (!enabled) {
      return Padding(
        padding: padding,
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            shadows: [
              Shadow(
                color: Color(0xCC102541),
                blurRadius: 5,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: child,
        ),
      );
    }
    final backing = solidBacking ?? c.textScrim;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MoonThemeTokens.panelRadius),
        color: fadeToScene ? null : backing,
        gradient: fadeToScene
            ? LinearGradient(
                colors: [backing, backing, backing.withValues(alpha: 0)],
                stops: const [0, .62, 1],
              )
            : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Transparent route content above the single application background layer.
class MoonPageSurface extends StatelessWidget {
  const MoonPageSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Padding(padding: padding, child: child),
  );
}

/// MHS-GLASS-1 defaults. Page/form foreground follows the shared scene;
/// expanded menus have their own deeper translucent surface and white ink.
ThemeData buildMoonTheme(
  Brightness brightness, {
  bool lightScene = false,
  double panelOpacity = UiAppearance.defaultPanelOpacity,
}) {
  final c = MoonThemeTokens(
    dark: brightness == Brightness.dark,
    lightScene: lightScene,
    panelOpacity: panelOpacity,
  );
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF789FD9),
        brightness: brightness,
      ).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        primaryContainer: c.selected,
        onPrimaryContainer: c.ink,
        secondary: c.accent,
        onSecondary: c.onAccent,
        secondaryContainer: c.selected,
        onSecondaryContainer: c.ink,
        tertiary: const Color(0xFFF1D9BB),
        onTertiary: const Color(0xFF3C2E22),
        tertiaryContainer: c.selected,
        onTertiaryContainer: c.ink,
        surface: c.surface,
        surfaceDim: c.surface,
        surfaceBright: c.surface,
        inverseSurface: c.menuSurface,
        onInverseSurface: Colors.white,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
        surfaceContainerLowest: c.surface,
        surfaceContainerLow: c.surface,
        surfaceContainer: c.surface,
        surfaceContainerHigh: c.panel,
        surfaceContainerHighest: c.panel,
        surfaceTint: Colors.transparent,
        outline: const Color(0xFFA6BEDF),
        outlineVariant: c.edge,
        error: c.darkInk ? const Color(0xFFA62543) : const Color(0xFFFFB9C4),
        onError: c.darkInk ? Colors.white : const Color(0xFF642B32),
        errorContainer: const Color(0x33B95671),
        onErrorContainer: c.ink,
      );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: const ['Microsoft YaHei UI', 'Microsoft YaHei'],
  );
  final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(MoonThemeTokens.controlRadius),
  );
  final panelShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(MoonThemeTokens.panelRadius),
    side: BorderSide(color: c.edge, width: .8),
  );
  final menuShape = panelShape.copyWith(
    side: const BorderSide(color: MoonReaderSettingsColors.menuEdge, width: .8),
  );
  Color foreground(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled)
      ? c.muted.withValues(alpha: .48)
      : c.ink;
  Color? overlay(Set<WidgetState> states) {
    if (states.contains(WidgetState.pressed) ||
        states.contains(WidgetState.focused)) {
      return c.accent.withValues(alpha: .20);
    }
    return states.contains(WidgetState.hovered) ? c.hover : null;
  }

  final overlayProperty = WidgetStateProperty.resolveWith(overlay);
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(40, 38)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
    shape: WidgetStatePropertyAll(shape),
    foregroundColor: WidgetStateProperty.resolveWith(foreground),
    overlayColor: overlayProperty,
    textStyle: WidgetStatePropertyAll(
      text.labelLarge!.copyWith(
        fontSize: AppFontSize.body,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  final filled = button.copyWith(
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? c.muted.withValues(alpha: .48)
          : c.onAccent,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled) ? c.field : c.accent,
    ),
    overlayColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused) ||
              states.contains(WidgetState.pressed)
          ? c.onAccent.withValues(alpha: .10)
          : null,
    ),
    elevation: const WidgetStatePropertyAll(0),
  );
  OutlineInputBorder inputBorder(Color color, [double width = .8]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(MoonThemeTokens.controlRadius),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    extensions: <ThemeExtension<dynamic>>[c],
    scaffoldBackgroundColor: Colors.transparent,
    primaryColor: c.accent,
    canvasColor: c.menuSurface,
    cardColor: c.panel,
    dividerColor: c.edge.withValues(alpha: .28),
    disabledColor: c.muted.withValues(alpha: .48),
    hoverColor: c.hover,
    focusColor: c.accent.withValues(alpha: .20),
    highlightColor: c.accent.withValues(alpha: .18),
    iconTheme: IconThemeData(color: c.muted, size: 20),
    textTheme: text.copyWith(
      titleLarge: text.titleLarge!.copyWith(
        fontSize: AppFontSize.pageTitle,
        fontWeight: FontWeight.w600,
      ),
      bodyMedium: text.bodyMedium!.copyWith(fontSize: AppFontSize.body),
      bodySmall: text.bodySmall!.copyWith(
        fontSize: AppFontSize.small,
        color: c.muted,
      ),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: Colors.transparent,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge!.copyWith(
        fontSize: AppFontSize.pageTitle,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: c.panel,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: panelShape,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.field,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle: text.bodyMedium!.copyWith(color: c.muted),
      labelStyle: text.bodyMedium!.copyWith(color: c.muted),
      prefixIconColor: c.muted,
      suffixIconColor: c.muted,
      border: inputBorder(c.edge),
      enabledBorder: inputBorder(c.edge),
      disabledBorder: inputBorder(c.edge.withValues(alpha: .25)),
      focusedBorder: inputBorder(c.accent, 1.6),
      errorBorder: inputBorder(scheme.error),
      focusedErrorBorder: inputBorder(scheme.error, 1.6),
    ),
    textButtonTheme: TextButtonThemeData(style: button),
    filledButtonTheme: FilledButtonThemeData(style: filled),
    elevatedButtonTheme: ElevatedButtonThemeData(style: filled),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        backgroundColor: WidgetStatePropertyAll(c.panel),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.focused) ? c.accent : c.edge,
            width: states.contains(WidgetState.focused) ? 1.6 : .8,
          ),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: button.copyWith(
        padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: c.panel,
      selectedColor: c.selected,
      secondarySelectedColor: c.selected,
      disabledColor: c.field,
      labelStyle: text.labelLarge!.copyWith(color: c.ink),
      secondaryLabelStyle: text.labelLarge!.copyWith(color: c.ink),
      checkmarkColor: c.ink,
      side: BorderSide(color: c.edge, width: .8),
      shape: shape,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: c.shadow,
      barrierColor: const Color(0x290A1426),
      shape: panelShape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      modalBarrierColor: const Color(0x290A1426),
      shape: panelShape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.menuSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: c.shadow,
      shape: menuShape,
      textStyle: text.bodyMedium!.copyWith(color: Colors.white),
      labelTextStyle: WidgetStatePropertyAll(
        text.bodyMedium!.copyWith(color: Colors.white),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.menuSurface),
        elevation: const WidgetStatePropertyAll(0),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(menuShape),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: text.bodyMedium,
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.menuSurface),
        elevation: const WidgetStatePropertyAll(0),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(menuShape),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(Colors.white),
        iconColor: const WidgetStatePropertyAll(Colors.white),
        overlayColor: const WidgetStatePropertyAll(
          MoonReaderSettingsColors.hover,
        ),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      selectedIconTheme: IconThemeData(color: c.ink),
      unselectedIconTheme: IconThemeData(color: c.muted),
      selectedLabelTextStyle: text.labelLarge,
      unselectedLabelTextStyle: text.labelLarge!.copyWith(color: c.muted),
      indicatorColor: c.selected,
      indicatorShape: shape,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.selected,
      iconTheme: WidgetStatePropertyAll(IconThemeData(color: c.ink)),
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
    ),
    listTileTheme: ListTileThemeData(
      textColor: c.ink,
      iconColor: c.muted,
      selectedColor: c.ink,
      selectedTileColor: c.selected,
      shape: shape,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.field,
      circularTrackColor: c.field,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: c.accent,
      thumbColor: c.ink,
      inactiveTrackColor: c.field,
      overlayColor: c.accent.withValues(alpha: .16),
      valueIndicatorColor: c.surface,
      valueIndicatorTextStyle: text.labelMedium,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? c.field
            : states.contains(WidgetState.selected)
            ? c.accent
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(c.onAccent),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.disabled)
              ? c.muted.withValues(alpha: .35)
              : c.muted,
        ),
      ),
      overlayColor: overlayProperty,
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? c.muted.withValues(alpha: .48)
            : c.accent,
      ),
      overlayColor: overlayProperty,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? c.muted.withValues(alpha: .48)
            : states.contains(WidgetState.selected)
            ? c.ink
            : c.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? c.field
            : states.contains(WidgetState.selected)
            ? const Color(0xFF607FAB)
            : c.field,
      ),
      trackOutlineColor: WidgetStatePropertyAll(c.edge),
      overlayColor: overlayProperty,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(7),
      radius: const Radius.circular(8),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.dragged) ? c.ink : c.edge,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.ink,
      selectionColor: c.accent.withValues(alpha: .30),
      selectionHandleColor: c.accent,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 600),
      decoration: BoxDecoration(
        color: c.menuSurface,
        borderRadius: BorderRadius.circular(MoonThemeTokens.controlRadius),
        border: Border.all(color: c.edge, width: .8),
      ),
      textStyle: text.bodySmall!.copyWith(color: Colors.white),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.menuSurface,
      contentTextStyle: text.bodyMedium!.copyWith(color: Colors.white),
      actionTextColor: const Color(0xFFA7C2FF),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}
