import 'dart:convert';

import 'package:beecount/providers/skin_preferences_provider.dart';
import 'package:beecount/styles/header_skins/skin_preferences.dart';
import 'package:beecount/styles/header_skins/starry_night.dart';
import 'package:beecount/styles/header_skins/starry_night_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = 'skin.preferences.$starryLiveId';
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('材质与帧率独立声明，只编码启用的选项', () {
    const material = SkinPreferenceSpec(
      material: SkinMaterialSpec(perSkinDefaultTransparency: .65),
    );
    expect(material.encode(material.defaults), {
      'material': {'cardTransparency': .65},
    });
    expect(material.defaults.scene.preferredFps, isNull);
    expect(
        material.decode({
          'material': {'cardTransparency': 1},
        }).cardTransparency,
        .9);
    expect(
        material.decode({
          'material': {'cardTransparency': double.nan},
        }).cardTransparency,
        .65);
    const motion = SkinPreferenceSpec(defaultFps: 30);
    expect(motion.encode(motion.defaults), {
      'motion': {'preferredFps': 30},
    });
    expect(motion.defaults.cardTransparency, isNull);
    expect(const SkinMaterialSpec(allowFullyTransparent: true).maxTransparency,
        .9);
  });

  test('场景草稿不可变，并且不会改写原来的选项', () {
    final input = {'speed': 1.0};
    final original = SkinScenePreferences(effects: input);
    input['speed'] = .3;
    expect(original.effects['speed'], 1);
    expect(original.withEffect('speed', 1.5).effects['speed'], 1.5);
    expect(original.withFps(120).preferredFps, 120);
    expect(original.effects['speed'], 1);
    expect(original.preferredFps, isNull);
    expect(() => original.effects['speed'] = 2, throwsUnsupportedError);
  });

  Map<String, double> migrated(double speed, double glow) => {
        'flowSpeed': speed,
        'twinkleSpeed': speed,
        'motion': 1,
        'windSpeed': .3,
        'starBrightness': glow,
        'moonBrightness': glow,
        'lampBrightness': glow,
      };

  test('新键优先于旧版共用参数，零值不丢失，分别限制范围', () {
    final prefs = starryPreferenceSpec.decode({
      'effects': {
        'speed': .7,
        'glow': 1.6,
        'twinkleSpeed': 3,
        'windSpeed': 0,
        'motion': 2,
        'starBrightness': 0,
        'moonBrightness': 1.9,
      }
    });
    expect(prefs.scene.effects, {
      ...migrated(.7, 1.6),
      'twinkleSpeed': 2,
      'motion': 1.5,
      'windSpeed': 0,
      'starBrightness': 0,
      'moonBrightness': 1.7
    });
    expect(starryPreferenceSpec.encode(prefs)['effects'], prefs.scene.effects);
  });

  test('首次只加载默认，保存后按新结构恢复且不串皮肤', () async {
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer();
    final reopened = ProviderContainer();
    addTearDown(c.dispose);
    addTearDown(reopened.dispose);
    final starry = skinPreferencesProvider(starryLiveId);
    final other = skinPreferencesProvider('test-other-skin');
    final controller = c.read(starry.notifier);
    controller.load(prefs, starryPreferenceSpec);
    expect(c.read(starry)!.cardTransparency, .55);
    expect(c.read(starry)!.scene.preferredFps, 15);
    expect(c.read(starry)!.scene.effects, migrated(1, 1));
    expect(prefs.getKeys(), isEmpty);
    const empty = SkinPreferenceSpec();
    await c.read(other.notifier).save(empty, empty.defaults);
    expect(prefs.getKeys(), isEmpty);
    await c.read(other.notifier).save(starryPreferenceSpec,
        SkinPreferences(cardTransparency: 1, scene: SkinScenePreferences()));
    await controller.save(
        starryPreferenceSpec,
        SkinPreferences(
          cardTransparency: 0,
          scene: SkinScenePreferences(
            preferredFps: 120,
            effects: {'speed': 1.5, 'glow': .8, 'disabled-option': 5},
          ),
        ));
    expect(jsonDecode(prefs.getString(key)!), {
      'material': {'cardTransparency': 0.0},
      'motion': {'preferredFps': 120},
      'effects': migrated(1.5, .8),
    });
    reopened.read(starry.notifier).load(prefs, starryPreferenceSpec);
    reopened.read(other.notifier).load(prefs, starryPreferenceSpec);
    expect(reopened.read(starry)!.cardTransparency, 0);
    expect(reopened.read(starry)!.scene.preferredFps, 120);
    expect(reopened.read(starry)!.scene.effects, migrated(1.5, .8));
    expect(reopened.read(other)!.cardTransparency, 1);
    expect(reopened.read(other)!.scene.preferredFps, 15);
    await prefs.remove(key);
    reopened.read(starry.notifier).load(prefs, starryPreferenceSpec);
    expect(reopened.read(starry)!.cardTransparency, .55);
  });

  test('风速默认与渲染回退为 30%，已持久化的明确数值不迁移', () async {
    expect(resolveStarryScene(SkinScenePreferences()).effects.windSpeed, .3);
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final provider = skinPreferencesProvider(starryLiveId);
    for (final wind in [0.0, 1.0, 1.35]) {
      final stored = jsonEncode({
        'effects': {'windSpeed': wind},
      });
      await prefs.setString(key, stored);
      c.read(provider.notifier).load(prefs, starryPreferenceSpec);
      final scene = c.read(provider)!.scene;
      expect(scene.effects['windSpeed'], wind);
      expect(resolveStarryScene(scene).effects.windSpeed, wind);
      expect(prefs.getString(key), stored);
    }
  });

  test('损坏数据安全回退，可用的分组不受影响', () async {
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final provider = skinPreferencesProvider(starryLiveId);
    final controller = c.read(provider.notifier);
    for (final raw in ['{', '[]', 'true']) {
      await prefs.setString(key, raw);
      controller.load(prefs, starryPreferenceSpec);
      expect(c.read(provider)!.cardTransparency, .55);
      expect(c.read(provider)!.scene.preferredFps, 15);
    }
    await prefs.setInt(key, 17);
    controller.load(prefs, starryPreferenceSpec);
    expect(c.read(provider)!.cardTransparency, .55);
    await prefs.setString(key, '''
{"material":{"cardTransparency":1.4},"motion":{"preferredFps":"bad"},
 "effects":{"speed":3,"glow":-1}}
''');
    controller.load(prefs, starryPreferenceSpec);
    var settings = c.read(provider)!;
    expect(settings.cardTransparency, 1);
    expect(settings.scene.preferredFps, 15);
    expect(settings.scene.effects, migrated(2, 0));
    await prefs.setString(key, '''
{"material":[],"motion":{"preferredFps":80},"effects":{"glow":1.6}}
''');
    controller.load(prefs, starryPreferenceSpec);
    settings = c.read(provider)!;
    expect(settings.cardTransparency, .55);
    expect(settings.scene.preferredFps, 80);
    expect(settings.scene.effects, migrated(1, 1.6));
  });
}
