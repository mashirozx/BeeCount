import 'package:beecount_ui/beecount_ui.dart' show BeePageMaterial;

import '../../l10n/app_localizations.dart';

/// Card material capabilities. The global material still owns the blur.
class SkinMaterialSpec {
  const SkinMaterialSpec({
    this.perSkinDefaultTransparency,
    this.allowFullyTransparent = false,
    this.transparencyDivisions,
  });

  final double? perSkinDefaultTransparency;
  final bool allowFullyTransparent;
  final int? transparencyDivisions;

  bool get usesPerSkinTransparency => perSkinDefaultTransparency != null;
  double get maxTransparency => usesPerSkinTransparency && allowFullyTransparent
      ? 1.0
      : 1 - BeePageMaterial.minOpacity;
}

/// A numeric effect control declared by an individual skin.
class SkinEffectSliderSpec {
  const SkinEffectSliderSpec(this.key, this.label, this.min, this.max,
      this.initial, this.divisions, this.format,
      {this.legacyKey});

  final String key;
  // A former shared setting can seed multiple controls. Only write new keys.
  final String? legacyKey;
  double read(Map<String, Object?> effects) => normalize(
      effects[key] ?? (legacyKey == null ? null : effects[legacyKey]));
  final String Function(AppLocalizations) label;
  final double min, max, initial;
  final int divisions;
  final String Function(double) format;

  double normalize(Object? value) => value is num && value.isFinite
      ? value.clamp(min, max).toDouble()
      : initial;
}

class SkinPreferenceSpec {
  const SkinPreferenceSpec({
    this.material = const SkinMaterialSpec(),
    this.defaultFps,
    this.effectSliders = const [],
  });

  final SkinMaterialSpec material;
  final int? defaultFps;
  final List<SkinEffectSliderSpec> effectSliders;

  bool get hasLocalPreferences =>
      material.usesPerSkinTransparency ||
      defaultFps != null ||
      effectSliders.isNotEmpty;

  SkinPreferences get defaults => decode(const {});

  SkinPreferences decode(Map<String, Object?> json) {
    final transparency = _section(json['material'])['cardTransparency'];
    final fps = _section(json['motion'])['preferredFps'];
    final effects = _section(json['effects']);
    return SkinPreferences(
      cardTransparency: _normalizeTransparency(transparency),
      scene: SkinScenePreferences(
        preferredFps: _normalizeFps(fps),
        effects: _normalizeEffects(effects),
      ),
    );
  }

  Map<String, Object?> encode(SkinPreferences value) => {
        if (material.usesPerSkinTransparency)
          'material': {
            'cardTransparency': _normalizeTransparency(value.cardTransparency),
          },
        if (defaultFps != null)
          'motion': {'preferredFps': _normalizeFps(value.scene.preferredFps)},
        if (effectSliders.isNotEmpty)
          'effects': _normalizeEffects(value.scene.effects),
      };

  double? _normalizeTransparency(Object? value) {
    final fallback = material.perSkinDefaultTransparency;
    if (fallback == null) return null;
    return (value is num && value.isFinite ? value : fallback)
        .clamp(0.0, material.maxTransparency)
        .toDouble();
  }

  int? _normalizeFps(Object? value) => defaultFps == null
      ? null
      : value is int && value > 0
          ? value
          : defaultFps;

  Map<String, double> _normalizeEffects(Map<String, Object?> effects) => {
        for (final slider in effectSliders) slider.key: slider.read(effects),
      };

  static Map<String, Object?> _section(Object? value) =>
      value is Map<String, Object?> ? value : const {};
}

class SkinPreferences {
  const SkinPreferences({this.cardTransparency, required this.scene});

  /// Null means this skin uses the shared card transparency.
  final double? cardTransparency;
  final SkinScenePreferences scene;
}

/// The subset used by a scene, which deliberately has no card material.
class SkinScenePreferences {
  SkinScenePreferences(
      {this.preferredFps, Map<String, double> effects = const {}})
      : effects = Map.unmodifiable(effects);

  final int? preferredFps;
  final Map<String, double> effects;

  SkinScenePreferences withFps(int fps) =>
      SkinScenePreferences(preferredFps: fps, effects: effects);

  SkinScenePreferences withEffect(String key, double value) =>
      SkinScenePreferences(
        preferredFps: preferredFps,
        effects: {...effects, key: value},
      );
}
