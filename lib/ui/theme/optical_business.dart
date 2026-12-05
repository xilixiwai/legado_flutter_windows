import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import 'app_theme.dart';
import 'liquid_study_backdrop.dart';
import 'liquid_study_material.dart';
import 'moon_theme.dart';

/// Scoped to the three main business sections and their own routes/dialogs.
/// The bookshelf and all four existing profiles keep their original themes.
class OpticalBusinessPage extends StatelessWidget {
  const OpticalBusinessPage({
    super.key,
    required this.child,
    this.backdrop = false,
  });
  final Widget child;
  final bool backdrop;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final c = base.extension<LiquidStudyColors>();
    return CustomPaint(
      painter: c != null && backdrop ? LiquidStudyBackdropPainter(c) : null,
      child: Theme(data: c == null ? base : _theme(base, c), child: child),
    );
  }

  static ThemeData _theme(ThemeData base, LiquidStudyColors c) {
    Color foreground(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled)
        ? c.muted.withValues(alpha: .55)
        : c.ink;
    Color? wash(Set<WidgetState> states) {
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused)) {
        return c.ink.withValues(alpha: .10);
      }
      return states.contains(WidgetState.hovered)
          ? c.ink.withValues(alpha: .08)
          : null;
    }

    final overlay = WidgetStateProperty.resolveWith(wash);
    final ink = WidgetStateProperty.resolveWith(foreground);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(LiquidStudyLayout.controlRadius),
      borderSide: BorderSide(color: c.dark ? c.rimLight : c.track, width: .8),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LiquidStudyLayout.cardRadius),
      side: BorderSide(color: c.rimLight, width: .85),
    );
    final plainButton = ButtonStyle(
      foregroundColor: ink,
      overlayColor: overlay,
    );
    return base.copyWith(
      extensions: [
        ...base.extensions.values.where((e) => e is! _BusinessScope),
        const _BusinessScope(),
      ],
      scaffoldBackgroundColor: Colors.transparent,
      hoverColor: c.ink.withValues(alpha: .04),
      focusColor: c.ink.withValues(alpha: .12),
      highlightColor: c.ink.withValues(alpha: .12),
      dividerColor: c.track,
      iconTheme: base.iconTheme.copyWith(color: c.muted),
      primaryIconTheme: base.primaryIconTheme.copyWith(color: c.ink),
      cardTheme: base.cardTheme.copyWith(
        color: c.information,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: shape,
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontSize: 25,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: c.ink,
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: c.businessFieldFill,
        labelStyle: TextStyle(color: c.muted),
        hintStyle: TextStyle(color: c.muted),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: c.track),
        ),
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: base.textButtonTheme.style?.merge(plainButton) ?? plainButton,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            base.outlinedButtonTheme.style?.merge(plainButton) ?? plainButton,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: base.iconButtonTheme.style?.merge(plainButton) ?? plainButton,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: (base.elevatedButtonTheme.style ?? const ButtonStyle()).merge(
          plainButton.copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled) ? c.track : c.information,
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: (base.filledButtonTheme.style ?? const ButtonStyle()).merge(
          ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled) ? c.track : c.accent,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled) ? c.muted : c.onAccent,
            ),
            overlayColor: WidgetStateProperty.resolveWith(
              (s) =>
                  s.contains(WidgetState.hovered) ||
                      s.contains(WidgetState.pressed)
                  ? c.onAccent.withValues(alpha: .10)
                  : null,
            ),
          ),
        ),
      ),
      listTileTheme: base.listTileTheme.copyWith(
        textColor: c.ink,
        iconColor: c.muted,
        selectedColor: c.accent,
        selectedTileColor: c.selected,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: c.information,
        selectedColor: c.selected,
        secondarySelectedColor: c.selected,
        disabledColor: c.track,
        side: BorderSide(color: c.rimLight, width: .8),
        labelStyle: base.textTheme.labelLarge?.copyWith(color: c.ink),
        secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(
          color: c.accent,
        ),
      ),
      switchTheme: base.switchTheme.copyWith(
        overlayColor: overlay,
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? c.track
              : s.contains(WidgetState.selected)
              ? c.accent
              : c.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.selected : c.track,
        ),
        trackOutlineColor: WidgetStatePropertyAll(c.muted),
      ),
      checkboxTheme: base.checkboxTheme.copyWith(
        overlayColor: overlay,
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? c.accent : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(c.onAccent),
        side: BorderSide(color: c.muted),
      ),
      radioTheme: base.radioTheme.copyWith(
        overlayColor: overlay,
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.muted,
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: base.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(
        color: base.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        textStyle: base.textTheme.bodyMedium?.copyWith(color: c.ink),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: base.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: c.selected,
        foregroundColor: c.ink,
      ),
    );
  }
}

class _BusinessScope extends ThemeExtension<_BusinessScope> {
  const _BusinessScope();
  @override
  _BusinessScope copyWith() => this;
  @override
  _BusinessScope lerp(covariant _BusinessScope? other, double t) => this;
}

/// Conditional replacements keep each legacy literal as its exact fallback.
abstract final class OpticalBusiness {
  static bool active(BuildContext context) =>
      Theme.of(context).extension<LiquidStudyColors>() != null &&
      Theme.of(context).extension<_BusinessScope>() != null;
  static Color muted(BuildContext context, Color legacy) =>
      MoonThemeTokens.maybeOf(context)?.muted ??
      (active(context) ? LiquidStudyColors.of(context).muted : legacy);
  static Color accent(BuildContext context, Color legacy) =>
      MoonThemeTokens.maybeOf(context)?.accent ??
      (active(context) ? LiquidStudyColors.of(context).accent : legacy);
  static Color wash(BuildContext context, Color legacy) =>
      MoonThemeTokens.maybeOf(context)?.panel ??
      (active(context) ? LiquidStudyColors.of(context).information : legacy);
  static Color edge(BuildContext context, Color legacy) =>
      MoonThemeTokens.maybeOf(context)?.edge ??
      (active(context) ? LiquidStudyColors.of(context).track : legacy);
  static Color danger(BuildContext context, Color legacy) =>
      active(context) || MoonThemeTokens.maybeOf(context) != null
      ? Theme.of(context).colorScheme.error
      : legacy;
  static Color warning(BuildContext context, Color legacy) =>
      active(context) || MoonThemeTokens.maybeOf(context) != null
      ? Theme.of(context).colorScheme.tertiary
      : legacy;
  static Color dangerWash(BuildContext context, Color legacy) =>
      active(context) || MoonThemeTokens.maybeOf(context) != null
      ? Theme.of(context).colorScheme.errorContainer
      : legacy;
  static Color onAccent(BuildContext context, Color legacy) =>
      MoonThemeTokens.maybeOf(context)?.onAccent ??
      (active(context) ? LiquidStudyColors.of(context).onAccent : legacy);

  // DropdownButtonFormField creates its own route, not a PopupMenu route.
  // Only the light optical menu needs the raised business surface; preserve
  // the approved dark menu and every legacy default.
  static bool _lightMenu(BuildContext context) =>
      active(context) && Theme.of(context).brightness == Brightness.light;
  static Color? dropdownColor(BuildContext context) =>
      MoonThemeTokens.maybeOf(context) != null
      ? MoonThemeTokens.of(context).menuSurface
      : (_lightMenu(context) ? Theme.of(context).popupMenuTheme.color : null);
  static BorderRadius? dropdownRadius(BuildContext context) =>
      _lightMenu(context)
      ? BorderRadius.circular(LiquidStudyLayout.controlRadius)
      : null;
  static int dropdownElevation(BuildContext context) =>
      _lightMenu(context) ? 4 : 8;
}

/// Matches the discovery and source search boundaries without fixed widths.
/// The caller keeps the original legacy row and its original interactions.
class OpticalBusinessSearchBar extends StatelessWidget {
  const OpticalBusinessSearchBar({
    super.key,
    required this.field,
    required this.legacy,
    this.bottom = 8,
  });
  final Widget field;
  final Widget legacy;
  final double bottom;
  @override
  Widget build(BuildContext context) => !OpticalBusiness.active(context)
      ? legacy
      : Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            bottom,
          ),
          child: field,
        );
}

/// A single shared V1 rim and fill. No blur or additional animation is used.
/// Dense management rows remain flat inside one panel rather than per-row glass.
class OpticalBusinessPanel extends StatelessWidget {
  const OpticalBusinessPanel({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
  });
  final Widget child;
  final EdgeInsetsGeometry margin;
  @override
  Widget build(BuildContext context) => !OpticalBusiness.active(context)
      ? child
      : Padding(
          padding: margin,
          child: LiquidStudyGlass(
            radius: LiquidStudyLayout.cardRadius,
            shadow: false,
            child: Material(type: MaterialType.transparency, child: child),
          ),
        );
}

class OpticalBusinessCard extends StatelessWidget {
  const OpticalBusinessCard({
    super.key,
    required this.child,
    this.margin,
    this.clipBehavior,
  });
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final Clip? clipBehavior;
  @override
  Widget build(BuildContext context) {
    if (!OpticalBusiness.active(context)) {
      return Card(margin: margin, clipBehavior: clipBehavior, child: child);
    }
    return Padding(
      padding: margin ?? const EdgeInsets.all(4),
      child: LiquidStudyGlass(
        radius: LiquidStudyLayout.cardRadius,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(LiquidStudyLayout.cardRadius),
          clipBehavior: clipBehavior ?? Clip.none,
          child: child,
        ),
      ),
    );
  }
}
