import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/read_config_provider.dart';
import 'app_background_config.dart';
import 'app_theme.dart';
import 'moon_theme.dart';
import 'moon_reader_window_scope.dart';

/// A single shared application background. Reader paper is painted above it.
class AppThemeBackdrop extends StatelessWidget {
  const AppThemeBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (enabled, config, catalog) = context
        .select<
          ReadConfigProvider,
          (bool, AppBackgroundConfig, AppBackgroundCatalog)
        >(
          (value) => (
            value.appVisualProfile == AppVisualProfile.moonHiddenSea,
            value.appBackground,
            value.appBackgroundCatalog,
          ),
        );
    Widget scene(bool daylight) => Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: enabled
              ? IgnorePointer(
                  child: RepaintBoundary(
                    child: AppBackgroundImage(
                      config: config,
                      catalog: catalog,
                      daylight: daylight,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        child,
      ],
    );
    final readerStyle = MoonReaderWindowScope.maybeOf(context);
    return readerStyle == null
        ? scene(false)
        : ValueListenableBuilder(
            valueListenable: readerStyle,
            builder: (_, style, _) => scene(style?.rawScene ?? false),
          );
  }
}

/// The same bounded decoder is used for the scene and its small settings preview.
class AppBackgroundImage extends StatelessWidget {
  const AppBackgroundImage({
    super.key,
    required this.config,
    required this.catalog,
    this.showFallbackNotice = false,
    this.daylight = false,
  });

  final AppBackgroundConfig config;
  final AppBackgroundCatalog catalog;
  final bool showFallbackNotice;
  final bool daylight;

  static const fallbackGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3C648A), Color(0xFF122C49), Color(0xFF203D60)],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      // Quantized targets avoid decoding a fresh image at every resize pixel.
      int bound(double extent, int max) =>
          ((extent * dpr / 256).ceil() * 256).clamp(256, max);
      final decodeWidth = bound(
        constraints.hasBoundedWidth ? constraints.maxWidth : 1280,
        2560,
      );
      final decodeHeight = bound(
        constraints.hasBoundedHeight ? constraints.maxHeight : 800,
        1600,
      );
      ImageProvider<Object> bounded(ImageProvider<Object> image) => ResizeImage(
        image,
        width: decodeWidth,
        height: decodeHeight,
        policy: ResizeImagePolicy.fit,
      );

      Widget assetImage(String asset) => Image(
        image: bounded(AssetImage(asset)),
        fit: config.fit.boxFit,
        // Keep the moon and pavilion in view in a tall window. This belongs to
        // the bundled composition; user images and uncropped modes stay centered.
        alignment:
            config.fit == AppBackgroundFit.cover &&
                asset ==
                    'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png'
            ? const Alignment(.3, 0)
            : Alignment.center,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.expand(),
      );
      final entry = catalog.background(config.backgroundId);
      final moon = MoonThemeTokens.maybeOf(context);
      final filePath = config.userImagePath;
      final image = filePath == null
          ? assetImage(entry.asset)
          : Image(
              image: bounded(FileImage(File(filePath))),
              fit: config.fit.boxFit,
              width: double.infinity,
              height: double.infinity,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => Stack(
                fit: StackFit.expand,
                children: [
                  assetImage(
                    catalog.background(catalog.defaults.backgroundId).asset,
                  ),
                  if (showFallbackNotice)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          '图片不可用，显示默认背景',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            );
      return DecoratedBox(
        decoration: const BoxDecoration(gradient: fallbackGradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            if (!daylight && (moon?.dark ?? false))
              const ColoredBox(color: Color(0x14203761)),
            if (!daylight && config.dim != 0)
              ColoredBox(
                color: (config.dim > 0 ? Colors.black : Colors.white)
                    .withValues(alpha: config.dim.abs().clamp(0.0, .7)),
              ),
            if (!daylight && (moon?.dark ?? false))
              // Appearance follows the user's own image/dim adjustment without
              // rewriting preferences. The settings preview shares this layer.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [Color(0x5006112B), Color(0x730B1832)],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
