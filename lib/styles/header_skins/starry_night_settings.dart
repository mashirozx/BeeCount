import 'skin_preferences.dart';

String _speed(double v) => '${v.toStringAsFixed(1)}×';
String _percent(double v) => '${(v * 100).round()}%';

final _flow = SkinEffectSliderSpec(
    'flowSpeed', (l) => l.starryFlowSpeed, .3, 2, 1, 17, _speed,
    legacyKey: 'speed');
final _twinkle = SkinEffectSliderSpec(
    'twinkleSpeed', (l) => l.starryTwinkleSpeed, .3, 2, 1, 17, _speed,
    legacyKey: 'speed');
final _motion = SkinEffectSliderSpec(
    'motion', (l) => l.starryMotion, 0, 1.5, 1, 30, _percent);
final _wind = SkinEffectSliderSpec(
    'windSpeed', (l) => l.starryWind, 0, 1.5, .3, 30, _percent);
final _star = SkinEffectSliderSpec(
    'starBrightness', (l) => l.starryStarBrightness, 0, 1.7, 1, 34, _percent,
    legacyKey: 'glow');
final _moon = SkinEffectSliderSpec(
    'moonBrightness', (l) => l.starryMoonBrightness, 0, 1.7, 1, 34, _percent,
    legacyKey: 'glow');
final _lamp = SkinEffectSliderSpec(
    'lampBrightness', (l) => l.starryLampBrightness, 0, 1.7, 1, 34, _percent,
    legacyKey: 'glow');

final starryMotionSliders =
    List<SkinEffectSliderSpec>.unmodifiable([_flow, _twinkle, _motion, _wind]);
final starryLightSliders =
    List<SkinEffectSliderSpec>.unmodifiable([_star, _moon, _lamp]);
final starryPreferenceSpec = SkinPreferenceSpec(
  material: const SkinMaterialSpec(
    perSkinDefaultTransparency: .55,
    allowFullyTransparent: true,
    transparencyDivisions: 100,
  ),
  defaultFps: 15,
  effectSliders:
      List.unmodifiable([...starryMotionSliders, ...starryLightSliders]),
);

typedef StarryEffectSettings = ({
  double flowSpeed,
  double twinkleSpeed,
  double motion,
  double windSpeed,
  double starBrightness,
  double moonBrightness,
  double lampBrightness
});

({int preferredFps, StarryEffectSettings effects}) resolveStarryScene(
        SkinScenePreferences scene) =>
    (
      preferredFps: scene.preferredFps ?? starryPreferenceSpec.defaultFps!,
      effects: (
        flowSpeed: _flow.read(scene.effects),
        twinkleSpeed: _twinkle.read(scene.effects),
        motion: _motion.read(scene.effects),
        windSpeed: _wind.read(scene.effects),
        starBrightness: _star.read(scene.effects),
        moonBrightness: _moon.read(scene.effects),
        lampBrightness: _lamp.read(scene.effects),
      ),
    );
