import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../reader/page_entities/read_config.dart';

/// A colorless theme image uses the shared scene, never a pale watermark base.
ReadConfig moonReaderDisplayConfig(
  ReadConfig config, {
  String sceneImage = 'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
  bool lightScene = false,
}) {
  final colorless = config.backgroundColor.a == 0;
  final sharedScene =
      colorless &&
      (config.backgroundImagePath == null ||
          config.backgroundImagePath == sceneImage);
  final themeBackground =
      config.useThemeBackground ??
      ((sharedScene && config.backgroundImagePath != null) ||
          (config.backgroundImagePath == null &&
              config.backgroundColor == ReaderColors.beige));
  // An explicit/legacy colorless scene must not bypass the night backing just
  // because its old image opacity was 25% or its source flag is false.
  if (config.showNightModeColors && (themeBackground || sharedScene)) {
    // Reading settings alone own clarity. No white layer is mixed into a
    // colorless night scene; 100% exposes the original without dimming.
    final dim = (1 - config.effectiveBackgroundImageOpacity) * .24;
    return config.copyWith(
      showNightModeColors: false,
      textColor: ReaderColors.nightText,
      backgroundColor: Colors.black.withValues(alpha: dim),
      backgroundImagePath: null,
      backgroundImageOpacity: 1,
      useAppBackground: true,
    );
  }
  if (config.showNightModeColors && config.backgroundImagePath != null) {
    return config.copyWith(
      showNightModeColors: false,
      textColor: config.effectiveTextColor,
      backgroundColor: config.effectiveBackgroundColor,
      backgroundImageOpacity: config.effectiveBackgroundImageOpacity,
    );
  }
  if (!themeBackground) {
    if (sharedScene) {
      return config.copyWith(
        textColor: lightScene && !sceneImage.endsWith('/moon_lake.png')
            ? ReaderColors.defaultText
            : ReaderColors.nightText,
        backgroundColor: Colors.black.withValues(
          alpha: (1 - config.effectiveBackgroundImageOpacity) * .16,
        ),
        backgroundImagePath: null,
        backgroundImageOpacity: 1,
        useAppBackground: true,
      );
    }
    if (colorless && config.backgroundImagePath != null) {
      return config.copyWith(backgroundColor: const Color(0xFFF7FAFC));
    }
    return config;
  }
  if (config.effectiveTextColor.computeLuminance() > .5) return config;
  return config.copyWith(
    backgroundColor: const Color(0xFFF7FAFC),
    backgroundImagePath: null,
    backgroundImageOpacity: 0,
  );
}

/// Only presentation state crosses the Navigator/caption boundary.
typedef MoonReaderWindowStyle = ({Color ink, bool rawScene});

class MoonReaderWindowController extends ValueNotifier<MoonReaderWindowStyle?> {
  MoonReaderWindowController() : super(null);
  bool active = true;
  @override
  void dispose() {
    active = false;
    super.dispose();
  }
}

class MoonReaderWindowScope extends InheritedWidget {
  const MoonReaderWindowScope({
    required this.style,
    required super.child,
    super.key,
  });
  final MoonReaderWindowController style;

  static MoonReaderWindowController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MoonReaderWindowScope>()
      ?.style;

  @override
  bool updateShouldNotify(MoonReaderWindowScope oldWidget) =>
      style != oldWidget.style;
}

/// Attach for the reader's lifetime; page turns do not publish style updates.
class MoonReaderWindowBinding extends StatefulWidget {
  const MoonReaderWindowBinding({
    required this.style,
    required this.child,
    super.key,
  });
  final MoonReaderWindowStyle? style;
  final Widget child;
  @override
  State<MoonReaderWindowBinding> createState() =>
      _MoonReaderWindowBindingState();
}

class _MoonReaderWindowBindingState extends State<MoonReaderWindowBinding> {
  MoonReaderWindowController? _target;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _target = MoonReaderWindowScope.maybeOf(context);
    _publish();
  }

  @override
  void didUpdateWidget(MoonReaderWindowBinding oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _publish();
  }

  void _publish() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _target?.value = widget.style;
    });
  }

  @override
  void dispose() {
    final target = _target;
    final previous = widget.style;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((target?.active ?? false) && target?.value == previous) {
        target?.value = null;
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
