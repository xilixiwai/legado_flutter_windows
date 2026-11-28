import 'package:flutter/material.dart';

import 'moon_theme.dart';
import 'optical_business.dart';

/// Shared visual adapters for existing discovery and detail flows.
///
/// Optical keeps its established V1 treatment. Moon uses the same production
/// routes with local glass surfaces over the single app background. Every
/// other profile receives the existing widget and color unchanged.
abstract final class BusinessVisual {
  static MoonThemeTokens? moon(BuildContext context) =>
      MoonThemeTokens.maybeOf(context);

  static bool active(BuildContext context) =>
      moon(context) != null || OpticalBusiness.active(context);

  static Color muted(BuildContext context, Color fallback) =>
      moon(context)?.muted ?? OpticalBusiness.muted(context, fallback);

  static Color accent(BuildContext context, Color fallback) =>
      moon(context)?.accent ?? OpticalBusiness.accent(context, fallback);

  static Color wash(BuildContext context, Color fallback) {
    final tokens = moon(context);
    if (tokens == null) return OpticalBusiness.wash(context, fallback);
    return MoonSceneScope.needsTextBackingOf(context)
        ? tokens.textScrim
        : tokens.panel;
  }

  static Color edge(BuildContext context, Color fallback) =>
      moon(context)?.edge ?? OpticalBusiness.edge(context, fallback);

  static Color warning(BuildContext context, Color fallback) =>
      moon(context) != null
      ? Theme.of(context).colorScheme.tertiary
      : OpticalBusiness.warning(context, fallback);

  static Color danger(BuildContext context, Color fallback) =>
      moon(context) == null
      ? OpticalBusiness.danger(context, fallback)
      : Theme.of(context).colorScheme.error;

  static Color dangerWash(BuildContext context, Color fallback) =>
      moon(context) == null
      ? OpticalBusiness.dangerWash(context, fallback)
      : Theme.of(context).colorScheme.errorContainer;

  static Widget page({
    required Widget child,
    bool backdrop = false,
    Key? key,
  }) => _BusinessVisualPage(backdrop: backdrop, key: key, child: child);

  static Widget card({
    required Widget child,
    EdgeInsetsGeometry? margin,
    Clip? clipBehavior,
    Key? key,
  }) => _BusinessVisualCard(
    margin: margin,
    clipBehavior: clipBehavior,
    key: key,
    child: child,
  );

  static Widget panel({
    required Widget child,
    EdgeInsetsGeometry? margin,
    Key? key,
  }) => _BusinessVisualPanel(margin: margin, key: key, child: child);
}

class _BusinessVisualPage extends StatelessWidget {
  const _BusinessVisualPage({
    required this.child,
    required this.backdrop,
    super.key,
  });

  final Widget child;
  final bool backdrop;

  @override
  Widget build(BuildContext context) {
    if (BusinessVisual.moon(context) != null ||
        OpticalBusiness.active(context)) {
      return child;
    }
    return OpticalBusinessPage(backdrop: backdrop, child: child);
  }
}

class _BusinessVisualCard extends StatelessWidget {
  const _BusinessVisualCard({
    required this.child,
    this.margin,
    this.clipBehavior,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? margin;
  final Clip? clipBehavior;

  @override
  Widget build(BuildContext context) {
    final tokens = BusinessVisual.moon(context);
    if (tokens == null) {
      return OpticalBusinessCard(
        margin: margin,
        clipBehavior: clipBehavior,
        child: child,
      );
    }

    final radius = MoonThemeTokens.panelRadius;
    final fill = MoonSceneScope.needsTextBackingOf(context)
        ? tokens.textScrim
        : tokens.panel;
    return Padding(
      padding: margin ?? const EdgeInsets.all(4),
      child: MoonGlassPanel(
        radius: radius,
        shadow: false,
        fill: fill,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: clipBehavior ?? Clip.none,
          child: child,
        ),
      ),
    );
  }
}

class _BusinessVisualPanel extends StatelessWidget {
  const _BusinessVisualPanel({required this.child, this.margin, super.key});

  final Widget child;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final tokens = BusinessVisual.moon(context);
    if (tokens == null) return child;

    final fill = MoonSceneScope.needsTextBackingOf(context)
        ? tokens.textScrim
        : tokens.panel;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: MoonGlassPanel(
        padding: const EdgeInsets.all(16),
        radius: MoonThemeTokens.panelRadius,
        shadow: false,
        fill: fill,
        child: child,
      ),
    );
  }
}
