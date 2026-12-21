import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// One adjustable parameter in the shared artwork editor.
class ArtworkSlider {
  const ArtworkSlider(this.key, this.label, this.min, this.max, this.initial,
      this.divisions, this.format);

  final String key;
  final String Function(AppLocalizations) label;
  final double min, max, initial;
  final int divisions;
  final String Function(double) format;

  double normalize(Object? value) => value is num && value.isFinite
      ? value.clamp(min, max).toDouble()
      : initial;
}

/// Optional settings for a skin. Rendering stays in the individual theme.
class ArtworkSettings {
  const ArtworkSettings(
      {required this.preview,
      this.sliders = const [],
      this.defaultFps,
      this.defaultTransparency = .55,
      this.darkSurface,
      this.darkAccent});

  final Widget Function(bool dark, ArtworkValues values) preview;
  final List<ArtworkSlider> sliders;
  final int? defaultFps;
  final double defaultTransparency;
  final Color? darkSurface, darkAccent;

  ArtworkValues decode(Map<String, Object?> data) {
    final fps = data['fps'];
    final alpha = data['transparency'];
    return ArtworkValues(
      transparency: alpha is num && alpha.isFinite
          ? alpha.clamp(0, 1).toDouble()
          : defaultTransparency,
      fps: fps is int && fps > 0 ? fps : defaultFps,
      parameters: Map.unmodifiable({
        for (final slider in sliders)
          slider.key: slider.normalize(data[slider.key]),
      }),
    );
  }
}

class ArtworkValues {
  const ArtworkValues(
      {required this.transparency, this.fps, this.parameters = const {}});
  final double transparency;
  final int? fps;
  final Map<String, double> parameters;

  int effectiveFps(List<int> rates) =>
      rates.lastWhere((rate) => rate <= (fps ?? 15), orElse: () => rates.first);

  ArtworkValues copyWith(
          {double? transparency, int? fps, String? key, double? value}) =>
      ArtworkValues(
          transparency: transparency ?? this.transparency,
          fps: fps ?? this.fps,
          parameters: key == null
              ? parameters
              : Map.unmodifiable({...parameters, key: value!}));

  Map<String, Object?> toJson() =>
      {...parameters, 'fps': fps, 'transparency': transparency};
}
