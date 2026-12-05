import 'package:flutter/material.dart';

import '../theme/moon_theme.dart';
import '../theme/optical_business.dart';

/// Adapt only this page's existing form roles, leaving other profiles intact.
abstract final class SubscriptionDialogStyle {
  static bool _moon(BuildContext context) =>
      MoonThemeTokens.maybeOf(context) != null;
  static Color edge(BuildContext context, Color fallback) => _moon(context)
      ? MoonSubscriptionColors.of(context).line
      : OpticalBusiness.edge(context, fallback);
  static Color muted(BuildContext context, Color fallback) => _moon(context)
      ? MoonSubscriptionColors.of(context).secondary
      : OpticalBusiness.muted(context, fallback);
  static Color accent(BuildContext context, Color fallback) => _moon(context)
      ? MoonSubscriptionColors.of(context).ink
      : OpticalBusiness.accent(context, fallback);
  static Color wash(BuildContext context, Color fallback) => _moon(context)
      ? MoonSubscriptionColors.of(context).idle
      : OpticalBusiness.wash(context, fallback);
  static Color? dropdownColor(BuildContext context) => _moon(context)
      ? MoonThemeTokens.of(context).menuSurface
      : OpticalBusiness.dropdownColor(context);
  static BorderRadius? dropdownRadius(BuildContext context) => _moon(context)
      ? BorderRadius.circular(12)
      : OpticalBusiness.dropdownRadius(context);
  static int dropdownElevation(BuildContext context) =>
      _moon(context) ? 0 : OpticalBusiness.dropdownElevation(context);
}

/// Bounds are reported after layout so the manager can omit covered foreground.
class MoonSubscriptionDialogScope extends InheritedWidget {
  const MoonSubscriptionDialogScope({
    required this.onBoundsChanged,
    required super.child,
    super.key,
  });
  final ValueChanged<Rect> onBoundsChanged;

  @override
  bool updateShouldNotify(MoonSubscriptionDialogScope oldWidget) =>
      onBoundsChanged != oldWidget.onBoundsChanged;
}

class SubscriptionDialog extends StatelessWidget {
  const SubscriptionDialog({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MoonThemeTokens.maybeOf(context) == null) return Dialog(child: child);
    final c = MoonSubscriptionColors.of(context);
    final theme = Theme.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c.edge),
    );
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
        iconTheme: IconThemeData(color: c.ink),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: c.idle,
          labelStyle: TextStyle(color: c.secondary),
          hintStyle: TextStyle(color: c.secondary),
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: c.focus, width: 2),
          ),
          border: border,
        ),
        tabBarTheme: theme.tabBarTheme.copyWith(
          labelColor: c.ink,
          unselectedLabelColor: c.secondary,
          indicatorColor: c.selectedEdge,
        ),
      ),
      child: Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: _MeasuredGlass(
          colors: c,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: c.ink),
            child: IconTheme(
              data: IconThemeData(color: c.ink),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _MeasuredGlass extends StatefulWidget {
  const _MeasuredGlass({required this.colors, required this.child});
  final MoonSubscriptionColors colors;
  final Widget child;

  @override
  State<_MeasuredGlass> createState() => _MeasuredGlassState();
}

class _MeasuredGlassState extends State<_MeasuredGlass> {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final callback = context
          .dependOnInheritedWidgetOfExactType<MoonSubscriptionDialogScope>()
          ?.onBoundsChanged;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final box = context.findRenderObject()! as RenderBox;
        callback?.call(box.localToGlobal(Offset.zero) & box.size);
      });
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.colors.surface,
          ),
          border: Border.all(color: widget.colors.edge),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: widget.child,
        ),
      );
    },
  );
}

/// Keep the existing destructive-action wording and callbacks.
class SubscriptionConfirmationDialog extends StatelessWidget {
  const SubscriptionConfirmationDialog({
    required this.title,
    required this.content,
    required this.actions,
    super.key,
  });
  final Widget title, content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (MoonThemeTokens.maybeOf(context) == null) {
      return AlertDialog(title: title, content: content, actions: actions);
    }
    return SubscriptionDialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DefaultTextStyle.merge(
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                ),
                child: title,
              ),
              const SizedBox(height: 24),
              DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 19, height: 1.8),
                child: content,
              ),
              const SizedBox(height: 28),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 12,
                overflowSpacing: 8,
                children: actions,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
