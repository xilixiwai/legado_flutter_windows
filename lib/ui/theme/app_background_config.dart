import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

enum AppBackgroundFit {
  cover('铺满裁切', BoxFit.cover),
  contain('完整显示', BoxFit.contain),
  fill('拉伸适应', BoxFit.fill);

  const AppBackgroundFit(this.label, this.boxFit);
  final String label;
  final BoxFit boxFit;

  static AppBackgroundFit parse(Object? value) =>
      values.firstWhere((fit) => fit.name == value, orElse: () => cover);
}

@immutable
class AppThemeBackground {
  const AppThemeBackground({
    required this.id,
    required this.name,
    required this.asset,
    required this.width,
    required this.height,
  });

  final String id;
  final String name;
  final String asset;
  final int width;
  final int height;
}

const _unsetImagePath = Object();

/// Application decoration only. Reader paper/background preferences remain separate.
@immutable
class AppBackgroundConfig {
  const AppBackgroundConfig({
    this.backgroundId = 'moon_lake',
    this.userImagePath,
    this.fit = AppBackgroundFit.cover,
    this.dim = .15,
  });

  final String backgroundId;
  final String? userImagePath;
  final AppBackgroundFit fit;

  /// Positive values darken; negative values add soft light.
  final double dim;

  /// Arbitrary images may contain both light and dark pixels. This requests
  /// local copy backing; it is not a measurement of the image's brightness.
  bool get requiresTextBacking => userImagePath != null || dim < 0;

  AppBackgroundConfig copyWith({
    String? backgroundId,
    Object? userImagePath = _unsetImagePath,
    AppBackgroundFit? fit,
    double? dim,
  }) => AppBackgroundConfig(
    backgroundId: backgroundId ?? this.backgroundId,
    userImagePath: identical(userImagePath, _unsetImagePath)
        ? this.userImagePath
        : userImagePath as String?,
    fit: fit ?? this.fit,
    dim: dim ?? this.dim,
  );

  Map<String, Object?> toJson() => {
    'backgroundId': backgroundId,
    'userImagePath': userImagePath,
    'fit': fit.name,
    'dim': dim,
  };

  @override
  bool operator ==(Object other) =>
      other is AppBackgroundConfig &&
      backgroundId == other.backgroundId &&
      userImagePath == other.userImagePath &&
      fit == other.fit &&
      dim == other.dim;

  @override
  int get hashCode => Object.hash(backgroundId, userImagePath, fit, dim);
}

/// One bundled manifest loaded once per process, without a theme marketplace.
@immutable
class AppBackgroundCatalog {
  const AppBackgroundCatalog({
    required this.backgrounds,
    required this.defaults,
  });

  static const manifestAsset =
      'assets/themes/moon_hidden_sea/theme_config.json';
  static const fallback = AppBackgroundCatalog(
    backgrounds: [
      AppThemeBackground(
        id: 'moon_lake',
        name: '月下山海',
        asset: 'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
        width: 2048,
        height: 1152,
      ),
    ],
    defaults: AppBackgroundConfig(),
  );

  static Future<AppBackgroundCatalog>? _bundled;
  static AppBackgroundCatalog? _loaded;

  static Future<AppBackgroundCatalog> loadBundled() async {
    final loaded = _loaded;
    if (loaded != null) return loaded;
    final catalog = await (_bundled ??= _loadBundled());
    // Retain the immutable value, not a completed Future tied to its first zone.
    _loaded = catalog;
    _bundled = null;
    return catalog;
  }

  static Future<AppBackgroundCatalog> _loadBundled() async {
    try {
      return AppBackgroundCatalog.fromJson(
        jsonDecode(await rootBundle.loadString(manifestAsset)),
      );
    } catch (_) {
      // Even a missing manifest must leave an independently usable fallback.
      return fallback;
    }
  }

  factory AppBackgroundCatalog.fromJson(Object? value) {
    if (value is! Map<String, dynamic> || value['backgrounds'] is! List) {
      throw const FormatException('Invalid theme background manifest');
    }
    final entries = <AppThemeBackground>[];
    final ids = <String>{};
    for (final item in value['backgrounds'] as List) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'];
      final name = item['name'];
      final asset = item['asset'];
      final width = item['width'];
      final height = item['height'];
      if (id is! String ||
          id.isEmpty ||
          !ids.add(id) ||
          name is! String ||
          name.isEmpty ||
          asset is! String ||
          !asset.startsWith('assets/themes/') ||
          asset.contains('..') ||
          width is! int ||
          width <= 0 ||
          height is! int ||
          height <= 0) {
        continue;
      }
      entries.add(
        AppThemeBackground(
          id: id,
          name: name,
          asset: asset,
          width: width,
          height: height,
        ),
      );
    }
    if (entries.isEmpty) {
      throw const FormatException('Theme has no usable background');
    }
    final defaultId = value['defaultBackground'];
    final defaultBackground = entries.firstWhere(
      (entry) => entry.id == defaultId,
      orElse: () => entries.first,
    );
    final dim = value['defaultDim'];
    return AppBackgroundCatalog(
      backgrounds: List.unmodifiable(entries),
      defaults: AppBackgroundConfig(
        backgroundId: defaultBackground.id,
        fit: AppBackgroundFit.parse(value['defaultFit']),
        dim: dim is num && dim.isFinite ? dim.toDouble().clamp(-.3, .7) : .15,
      ),
    );
  }

  final List<AppThemeBackground> backgrounds;
  final AppBackgroundConfig defaults;

  AppThemeBackground background(String id) => backgrounds.firstWhere(
    (entry) => entry.id == id,
    orElse: () => backgrounds.firstWhere(
      (entry) => entry.id == defaults.backgroundId,
      orElse: () => backgrounds.first,
    ),
  );

  AppBackgroundConfig normalize(AppBackgroundConfig config) {
    final path = config.userImagePath?.trim();
    return AppBackgroundConfig(
      backgroundId: background(config.backgroundId).id,
      userImagePath: path == null || path.isEmpty ? null : path,
      fit: config.fit,
      dim: config.dim.isFinite ? config.dim.clamp(-.3, .7) : defaults.dim,
    );
  }

  AppBackgroundConfig readPreference(String? saved) {
    if (saved == null) return defaults;
    try {
      final value = jsonDecode(saved);
      if (value is! Map<String, dynamic>) return defaults;
      return normalize(
        AppBackgroundConfig(
          backgroundId: value['backgroundId'] is String
              ? value['backgroundId'] as String
              : defaults.backgroundId,
          userImagePath: value['userImagePath'] is String
              ? value['userImagePath'] as String
              : null,
          fit: value['fit'] == null
              ? defaults.fit
              : AppBackgroundFit.parse(value['fit']),
          dim: value['dim'] is num
              ? (value['dim'] as num).toDouble()
              : defaults.dim,
        ),
      );
    } catch (_) {
      return defaults;
    }
  }
}
