import 'package:flutter/foundation.dart';

/// Application decoration, independent of book typography and paper presets.
@immutable
class UiAppearance {
  const UiAppearance({this.panelOpacity = defaultPanelOpacity});

  static const defaultPanelOpacity = .26;
  static const minPanelOpacity = .16;
  static const maxPanelOpacity = .44;

  final double panelOpacity;

  static double _bounded(
    Object? value,
    double fallback,
    double min,
    double max,
  ) => value is num && value.isFinite
      ? value.toDouble().clamp(min, max)
      : fallback;

  factory UiAppearance.fromJson(Map<String, dynamic> json) => UiAppearance(
    panelOpacity: _bounded(
      json['panelOpacity'],
      defaultPanelOpacity,
      minPanelOpacity,
      maxPanelOpacity,
    ),
  );

  UiAppearance copyWith({double? panelOpacity}) => UiAppearance.fromJson({
    'panelOpacity': panelOpacity ?? this.panelOpacity,
  });

  Map<String, double> toJson() => {'panelOpacity': panelOpacity};
}
