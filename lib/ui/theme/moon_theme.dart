import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../config/app_constants.dart';

/// 月隐山海的共享材质。背景由应用背景层加载，正文仍使用独立阅读配置。
@immutable
class MoonThemeTokens extends ThemeExtension<MoonThemeTokens> {
  const MoonThemeTokens({required this.dark});

  final bool dark;

  static MoonThemeTokens? maybeOf(BuildContext context) =>
      Theme.of(context).extension<MoonThemeTokens>();

  static MoonThemeTokens of(BuildContext context) =>
      maybeOf(context) ??
      MoonThemeTokens(dark: Theme.of(context).brightness == Brightness.dark);

  Color _tone(int light, int night) => Color(dark ? night : light);

  Color get ink => const Color(0xFFF5F8FF);
  Color get muted => _tone(0xFFD9E3F3, 0xFFCAD8EC);
  Color get accent => _tone(0xFFBDD2FF, 0xFFB0CCFF);
  Color get onAccent => const Color(0xFF203D67);
  Color get surface => _tone(0xFF304C70, 0xFF203550);
  // Shell glass lets the shared scene show through. Solid surface/field remain
  // separate for menus, dialogs and dense tool inputs over arbitrary images.
  Color get glass => _tone(0x185C83BD, 0x38122340);
  Color get glassSelected => _tone(0xDF1C3555, 0xE3152946);
  Color get glassField => _tone(0x665F81B6, 0x70324C74);
  Color searchInk(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF19365D)
      : const Color(0xFFF5F8FF);
  Color searchMuted(BuildContext context) =>
      !dark && MoonSceneScope.needsTextBackingOf(context)
      ? const Color(0xFF2C4970)
      : const Color(0xFFE4ECFA);
  Color navigationInk(BuildContext context) => searchInk(context);
  Color navigationGlass(BuildContext context) =>
      MoonSceneScope.needsTextBackingOf(context)
      ? _tone(0xEBBAD1F5, 0xEB284B78)
      : _tone(0x803D5F93, 0x8C3D608D);
  Color get textScrim => _tone(0xC7142D4B, 0xD1142945);
  Color shellGlass(BuildContext context) =>
      MoonSceneScope.needsTextBackingOf(context) ? textScrim : glass;
  Color searchGlass(BuildContext context) =>
      MoonSceneScope.needsTextBackingOf(context)
      ? _tone(0xEBD1E1FA, 0xE0203A5B)
      : glassField;
  Color get panel => _tone(0x406A87B2, 0x50314768);
  Color get edge => _tone(0x66E3EEFF, 0x4FBCD1F0);
  Color get shadow => _tone(0x4D102848, 0x66070F20);
  // These surfaces carry text over arbitrary user-selected images. Keep them
  // opaque enough that a bright image cannot erase the information hierarchy.
  Color get selected => _tone(0xFF203B61, 0xFF1E385C);
  Color get field => _tone(0xFF35577F, 0xFF274567);
  Color get hover => _tone(0x26ECF3FF, 0x25D6E6FF);
  Color get fallback => _tone(0xFF2C486D, 0xFF182C47);
  Color get highlight => _tone(0x5CF4F8FF, 0x35D6E5FF);

  static const double controlRadius = 12;
  static const double panelRadius = 18;
  static const double navigationWidth = 192;

  @override
  MoonThemeTokens copyWith({bool? dark}) =>
      MoonThemeTokens(dark: dark ?? this.dark);

  @override
  MoonThemeTokens lerp(covariant MoonThemeTokens? other, double t) =>
      other == null || t < .5 ? this : other;
}

/// Only arbitrary or brightened scenes need stronger local text backing.
/// Keep this presentation state shared by the caption, navigation and panels.
class MoonSceneScope extends InheritedWidget {
  const MoonSceneScope({
    required this.needsTextBacking,
    required super.child,
    super.key,
  });

  final bool needsTextBacking;

  static bool needsTextBackingOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<MoonSceneScope>()
          ?.needsTextBacking ??
      false;

  @override
  bool updateShouldNotify(MoonSceneScope oldWidget) =>
      oldWidget.needsTextBacking != needsTextBacking;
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
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: rounding,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, base],
        ),
        border: showBorder
            ? Border.all(
                color: selected ? c.accent : c.edge,
                width: selected ? 1.2 : .8,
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

/// A feathered backing for copy on arbitrary images, without a large panel rim.
class MoonCopyScrim extends StatelessWidget {
  const MoonCopyScrim({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.enabled = true,
    this.fadeToScene = true,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool enabled;
  final bool fadeToScene;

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
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MoonThemeTokens.panelRadius),
        color: fadeToScene ? null : c.textScrim,
        gradient: fadeToScene
            ? LinearGradient(
                colors: [
                  c.textScrim,
                  c.textScrim,
                  c.textScrim.withValues(alpha: 0),
                ],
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

/// Builds all Material controls from the same palette. Menus and dialogs use an
/// opaque blue surface so their text remains readable over any selected image.
ThemeData buildMoonTheme(Brightness brightness) {
  final c = MoonThemeTokens(dark: brightness == Brightness.dark);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF789FD9),
        brightness: brightness,
      ).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        primaryContainer: const Color(0xFF4E6F9D),
        onPrimaryContainer: c.ink,
        secondary: c.accent,
        onSecondary: c.onAccent,
        secondaryContainer: const Color(0xFF4C6891),
        onSecondaryContainer: c.ink,
        tertiary: const Color(0xFFF1D9BB),
        onTertiary: const Color(0xFF3C2E22),
        surface: c.surface,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
        surfaceContainerLowest: c.fallback,
        surfaceContainerLow: c.surface,
        surfaceContainer: c.surface,
        surfaceContainerHigh: const Color(0xFF38567C),
        surfaceContainerHighest: const Color(0xFF405F88),
        outline: const Color(0xFFA6BEDF),
        outlineVariant: c.edge,
        error: const Color(0xFFFFBCBC),
        onError: const Color(0xFF642B32),
        errorContainer: const Color(0xFF6A3748),
        onErrorContainer: const Color(0xFFFFE6E9),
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
    canvasColor: c.surface,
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
      elevation: 8,
      shadowColor: c.shadow,
      barrierColor: const Color(0x80101F36),
      shape: panelShape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: panelShape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: c.shadow,
      shape: panelShape,
      textStyle: text.bodyMedium,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(panelShape),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: text.bodyMedium,
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(panelShape),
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
        color: c.surface,
        borderRadius: BorderRadius.circular(MoonThemeTokens.controlRadius),
        border: Border.all(color: c.edge, width: .8),
      ),
      textStyle: text.bodySmall!.copyWith(color: c.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.surface,
      contentTextStyle: text.bodyMedium,
      actionTextColor: c.accent,
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}
