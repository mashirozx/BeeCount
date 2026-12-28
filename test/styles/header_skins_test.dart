import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beecount/styles/header_skins.dart';
import 'package:beecount/styles/header_skins/skin_preferences.dart';

void main() {
  test('kHeaderSkins 每个 id 唯一', () {
    final ids = kHeaderSkins.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'id 不能重复:$ids');
  });

  test('静态材质、预览入口和分组不依赖彼此', () {
    final gradient = HeaderSkin(
      id: 'test-gradient',
      group: HeaderSkinGroup.gradient,
      nameOf: (_) => 'test',
      builder: (_, __) => const SizedBox(),
      preferenceSpec: const SkinPreferenceSpec(
        material: SkinMaterialSpec(perSkinDefaultTransparency: .65),
      ),
    );
    final art = HeaderSkin(
      id: 'test-art',
      group: HeaderSkinGroup.art,
      nameOf: (_) => 'test',
      builder: (_, __) => const SizedBox(),
      editorPreviewBuilder: (_, __) => const SizedBox(),
    );
    expect(gradient.preferenceSpec.hasLocalPreferences, isTrue);
    expect(gradient.preferenceSpec.defaults.cardTransparency, .65);
    expect(gradient.isAnimated, isFalse);
    expect(gradient.preferenceSpec.defaultFps, isNull);
    expect(gradient.editorPreviewBuilder, isNull);
    expect(art.editorPreviewBuilder, isNotNull);
    expect(art.preferenceSpec.hasLocalPreferences, isFalse);
  });

  // The approved static catalogue is intentionally limited to these two.
  const newSkins = ['aurora', 'mountains'];

  test('保留原皮肤并仅增加一款艺术系列星夜', () {
    expect(kHeaderSkins.where((s) => !s.isAnimated).map((s) => s.id), newSkins);
    expect(kHeaderSkins.where((s) => s.isAnimated).map((s) => s.id), [
      'anniversary',
      'anniv_cake',
      'community_woodblock_lamp',
      'community_honey_jar',
      'community_starlit_hive',
      'starry_night_live',
    ]);
  });

  testWidgets('保留的静态皮肤亮/暗两态可正常渲染', (tester) async {
    for (final id in newSkins) {
      final skin = headerSkinById(id)!;
      for (final dark in [false, true]) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 96,
              child: skin.builder(const Color(0xFF3B82F6), dark),
            ),
          ),
        ));
        expect(tester.takeException(), isNull, reason: '$id dark=$dark 渲染抛异常');
      }
    }
  });
}
