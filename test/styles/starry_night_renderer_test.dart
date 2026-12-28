import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beecount/styles/header_skins.dart';
import 'package:beecount/styles/header_skins/skin_preferences.dart';
import 'package:beecount/styles/header_skins/starry_night.dart';
import 'package:beecount/styles/header_skins/starry_night_canvas.dart';
import 'package:beecount/styles/header_skins/starry_night_renderer.dart';
import 'package:beecount/styles/header_skins/starry_night_settings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _width = 480, _height = 538;
const _whole = Rect.fromLTWH(0, 0, _width * 1.0, _height * 1.0);

StarryEffectSettings _effects({
  double flow = 1,
  double twinkle = 1,
  double motion = 1,
  double wind = 0,
  double star = 1,
  double moon = 1,
  double lamp = 1,
}) =>
    (
      flowSpeed: flow,
      twinkleSpeed: twinkle,
      motion: motion,
      windSpeed: wind,
      starBrightness: star,
      moonBrightness: moon,
      lampBrightness: lamp,
    );

StarryMotionClock _clockAt(double seconds,
        {double flow = 1, double twinkle = 1}) =>
    StarryMotionClock()
      ..advance(seconds, flowSpeed: flow, twinkleSpeed: twinkle);

void main() {
  test('V8 整图无裁切，示例账本按窗口等比铺满，短屏整图按原比例容纳', () {
    final full = starryNightSourceRect(compact: false);
    final compact = starryNightSourceRect(compact: true);
    expect(full, const Rect.fromLTRB(0, 0, 1, 1));
    expect(compact, const Rect.fromLTWH(0, 316 / 1076, 1, 760 / 1076));
    expect(compact.bottom, closeTo(1, 1e-12));
    expect(starryNightLayout(const Size(960, 1200), compact: false),
        (size: const Size(960, 1076), source: full));
    expect(starryNightLayout(const Size(960, 760), compact: true),
        (size: const Size(960, 760), source: compact));
    for (final window in [const Size(360, 240), const Size(360, 470)]) {
      final (:size, :source) = starryNightLayout(window, compact: true);
      expect(size, window);
      expect(source.intersect(compact), source);
      expect(source.width * 960 / (source.height * 1076),
          closeTo(window.aspectRatio, 1e-9));
    }
    final short = starryNightLayout(const Size(844, 300), compact: false).size;
    expect(short.width, closeTo(300 * 960 / 1076, 1e-9));
    expect(short.height, closeTo(300, 1e-9));
  });

  test('三路 V8 时钟分别积分，跨周期连续，侧梢滞后 0.30 秒', () {
    final clock = _clockAt(19.75, flow: 2, twinkle: .5);
    expect((clock.seconds, clock.flowSeconds, clock.twinkleSeconds),
        (19.75, 19.5, 9.875));
    clock.advance(.5, flowSpeed: 1.5, twinkleSpeed: 2);
    expect((clock.seconds, clock.flowSeconds, clock.twinkleSeconds),
        (.25, .25, 10.875));
    const t = 1.5;
    final sway = starryCypressSway(t, 1);
    expect(sway.main, closeTo(63.0358099299, 1e-9));
    expect(sway.delayed, closeTo(starryCypressSway(t - .30, 1).main, 1e-9));
    expect(starryCypressSway(t + 20, 1).delayed, closeTo(sway.delayed, 1e-9));
    expect(starryCypressSway(t, 1.5).main, closeTo(1.5 * sway.main, 1e-9));
    expect(starryCypressSway(t, 0), (main: 0.0, delayed: 0.0));
  });

  testWidgets('减少动画使用同构图静态图，不加载 Shader；全屏试穿与首页同幅', (t) async {
    var loads = 0;
    final container = ProviderContainer(overrides: [
      starryShaderResourcesProvider.overrideWith((_) async {
        loads++;
        throw StateError('unexpected shader load');
      }),
    ]);
    addTearDown(container.dispose);
    Widget host(Widget child) => UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child:
                Center(child: SizedBox(width: 360, height: 470, child: child)),
          ),
        );
    final draft = SkinScenePreferences();
    final still = find.byType(StarryNightStill);
    for (final fullPreview in [false, true]) {
      await t.pumpWidget(host(StarryNight(
          dark: true, previewScene: draft, fullPreview: fullPreview)));
      expect(
          t.widget<StarryNightStill>(still).sourceRect,
          starryNightLayout(const Size(360, 470), compact: !fullPreview)
              .source);
      expect(t.getSize(still).width, 360);
      expect(t.getSize(still).height, closeTo(fullPreview ? 403.5 : 470, 1e-9));
    }
    await t.pumpWidget(host(const StarryNight(dark: true)));
    expect(t.widget<StarryNightStill>(still).sourceRect,
        starryNightSourceRect(compact: false));
    expect(t.getSize(still), const Size(360, 403.5));
    expect(find.byType(StarryNightRenderer), findsNothing);
    expect(loads, 0);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('星夜封面等比裁切，实际绘制铺满横向窗口', (t) async {
    final cover = headerSkinById(starryLiveId)!
        .builder(const Color(0xff000000), false) as Image;
    expect(cover.fit, BoxFit.cover);
    expect(cover.width, isNull);
    expect(cover.height, isNull);
    final boundary = GlobalKey();
    const frame = Size(320, 180);
    Widget host(Widget child) => Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox.fromSize(size: frame, child: child),
            ),
          ),
        );
    await t.pumpWidget(host(const SizedBox.shrink()));
    await t
        .runAsync(() => precacheImage(cover.image, boundary.currentContext!));
    await t.pumpWidget(host(cover));
    final render = t.renderObject<RenderImage>(find.byType(RawImage));
    expect(render.size, frame);
    expect(render.image, isNotNull);
    final pixels = (await t.runAsync(() async {
      final layer =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await layer.toImage();
      try {
        return (await image.toByteData())!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    }))!;
    for (final y in [1, frame.height.toInt() - 2]) {
      for (final x in [1, frame.width.toInt() ~/ 2, frame.width.toInt() - 2]) {
        expect(pixels[4 * (y * frame.width.toInt() + x) + 3], 255);
      }
    }
    expect(find.byType(StarryNightRenderer), findsNothing);
  });

  testWidgets('V8 实际 Shader：画幅、分路动效、整树与固定地景、时钟连续', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    late ProviderSubscription<AsyncValue<StarryShaderResources>> subscription;
    final (resources, transparentTree) = (await tester.runAsync(() async {
      subscription =
          container.listen(starryShaderResourcesProvider, (_, __) {});
      final resources =
          await container.read(starryShaderResourcesProvider.future);
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(const Color(0x00000000), BlendMode.src);
      final picture = recorder.endRecording();
      try {
        return (resources, await picture.toImage(1, 1));
      } finally {
        picture.dispose();
      }
    }))!;
    addTearDown(transparentTree.dispose);
    expect(resources.images.map((image) => (image.width, image.height)), [
      (1920, 2152),
      (480, 538),
      (480, 538),
      (480, 538),
      (480, 538),
      (680, 1452),
    ]);
    final withoutTree = StarryShaderResources(
        resources.program, [...resources.images.take(5), transparentTree]);
    final boundary = GlobalKey();
    Widget scene(StarryEffectSettings effects, StarryMotionClock clock,
            {int fps = 15, bool compact = false, bool showTree = true}) =>
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox(
              width: _width * 1.0,
              height: compact ? 380 : _height * 1.0,
              child: StarryNightRenderer(
                resources: showTree ? resources : withoutTree,
                effectiveFps: fps,
                effects: effects,
                sourceRect: starryNightSourceRect(compact: compact),
                clock: clock,
              ),
            ),
          ),
        );
    Future<Uint8List> readFrame() async => (await tester.runAsync(() async {
          final render = boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await render.toImage();
          try {
            return (await image.toByteData())!.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        }))!;
    Future<Uint8List> frame(
        StarryEffectSettings effects, StarryMotionClock clock,
        {bool compact = false, bool showTree = true}) async {
      await tester.pumpWidget(
          scene(effects, clock, compact: compact, showTree: showTree));
      return readFrame();
    }

    final day = _clockAt(1.5);
    final skyLight = await frame(_effects(), day);
    final compact = await frame(_effects(), day, compact: true);
    expect(
        _difference(skyLight, compact, const Rect.fromLTWH(0, 158, 480, 380),
            bRowOffset: -158),
        lessThan(.08));
    // No jump in the pigment or blank border at the old sky join.
    final seam = _difference(
        skyLight, skyLight, const Rect.fromLTWH(0, 157, 480, 1),
        bRowOffset: 1);
    final nearby = _difference(
        skyLight, skyLight, const Rect.fromLTWH(0, 148, 480, 20),
        bRowOffset: 1);
    expect(seam, lessThan(nearby * 1.55));
    for (final x in [0, _width - 1]) {
      for (final y in [0, 142, 157, 158, 170, _height - 1]) {
        final i = (y * _width + x) * 4;
        expect(skyLight[i + 3], 255);
        expect(
            skyLight[i] > 245 && skyLight[i + 1] > 245 && skyLight[i + 2] > 245,
            isFalse,
            reason: 'white border at $x,$y');
      }
    }

    const sky = Rect.fromLTRB(0, 20, 480, 130);
    const crescent = Rect.fromLTRB(385, 182, 465, 250);
    const village = Rect.fromLTRB(240, 450, 453, 537);
    final noStars = await frame(_effects(star: 0), day);
    final noMoon = await frame(_effects(moon: 0), day);
    final noLamps = await frame(_effects(lamp: 0), day);
    expect(_difference(skyLight, noStars, sky), greaterThan(.5));
    expect(_difference(skyLight, noStars, village), 0);
    expect(_difference(skyLight, noMoon, crescent), greaterThan(3));
    expect(_difference(skyLight, noMoon, sky), 0);
    expect(_difference(skyLight, noLamps, village), greaterThan(.15));
    expect(_difference(skyLight, noLamps, sky), 0);
    expect(_difference(skyLight, noLamps, crescent), 0);
    final twinkle = await frame(_effects(), _clockAt(1.5, twinkle: .55));
    expect(_difference(skyLight, twinkle, sky), greaterThan(.15));
    expect(_difference(skyLight, twinkle, crescent), greaterThan(.3));
    expect(_difference(skyLight, twinkle, village), 0);
    final flow = await frame(_effects(), _clockAt(1.5, flow: .4));
    expect(_difference(skyLight, flow, sky), greaterThan(.5));
    expect(_difference(skyLight, flow, const Rect.fromLTRB(0, 175, 480, 343)),
        greaterThan(.5));
    expect(_difference(skyLight, flow, village), 0);
    final villagePulse =
        await frame(_effects(), _clockAt(2.5, flow: .6, twinkle: .6));
    expect(_difference(skyLight, villagePulse, village), greaterThan(.08));
    expect(_difference(skyLight, villagePulse, sky), 0);
    final noDisplacement = await frame(_effects(motion: 0), day);
    expect(_difference(skyLight, noDisplacement, sky), greaterThan(.3));

    // Test each direction at the waveform's actual extrema. The alpha plate
    // is removed only for the reference, so lights and flow stay pixel-exact.
    for (final (seconds, sign) in [(8.495, 1), (18.495, -1)]) {
      final clock = _clockAt(seconds);
      final cleanSky = await frame(_effects(), clock, showTree: false);
      final pinned = await frame(_effects(), clock);
      final moving = await frame(_effects(wind: 1), clock);
      final strong = await frame(_effects(wind: 1.5), clock);
      final (fixedTip, fixedCoverage) = _tip(pinned, cleanSky);
      final (movingTip, _) = _tip(moving, cleanSky);
      final (strongTip, strongCoverage) = _tip(strong, cleanSky);
      final tipShift = sign * (movingTip - fixedTip) * 2;
      final strongShift = sign * (strongTip - fixedTip) * 2;
      expect(tipShift, inInclusiveRange(51, 72));
      expect(strongShift, greaterThan(tipShift + 17));
      expect(strongCoverage, greaterThan(fixedCoverage * .6));
      // Register the grain at independently measured V8 trunk depths. Compare
      // against the unmoved patch, rather than trusting the best global match
      // among repetitive (and now rotated) brushstrokes.
      for (final (row, signedShift) in [(320, 29), (375, 17), (410, 9)]) {
        _expectRegisteredTrunk(moving, pinned, row, sign * signedShift);
      }
      expect(_difference(pinned, moving, const Rect.fromLTRB(66, 268, 92, 296)),
          greaterThan(1),
          reason: 'the left branch moves');
      expect(_difference(pinned, strong, const Rect.fromLTRB(0, 480, 480, 538)),
          0);
      expect(_difference(pinned, strong, const Rect.fromLTRB(300, 0, 480, 480)),
          0);
    }

    final zero = await frame(_effects(wind: 1), _clockAt(0));
    final wrap = await frame(_effects(wind: 1), _clockAt(20));
    expect(_difference(zero, wrap, _whole), 0);

    final continuous = _clockAt(1.5);
    await tester.pumpWidget(scene(_effects(), continuous));
    final state = tester.state(find.byType(StarryNightRenderer));
    // A vsync can advance the clock without painting at the 15 fps cap.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final prior = continuous.seconds;
    await tester
        .pumpWidget(scene(_effects(flow: .5, twinkle: 2), continuous, fps: 24));
    expect(tester.state(find.byType(StarryNightRenderer)), same(state));
    expect(continuous.seconds, prior);
    await tester.pump(const Duration(milliseconds: 16));
    expect(continuous.seconds, closeTo(prior + .016, 1e-9));
    expect(continuous.flowSeconds, closeTo(prior + .008, 1e-9));
    expect(continuous.twinkleSeconds, closeTo(prior + .032, 1e-9));
    expect(
        container.read(starryShaderResourcesProvider).value, same(resources));
    final draft = SkinScenePreferences();
    Widget preview(bool reduced) => UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: SizedBox(
                width: 360,
                height: 285,
                child: StarryNight(dark: true, previewScene: draft),
              ),
            ),
          ),
        );
    final renderer = find.byType(StarryNightRenderer);
    await tester.pumpWidget(preview(false));
    final previewClock = tester.widget<StarryNightRenderer>(renderer).clock!;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(preview(true));
    final pausedAt = previewClock.seconds;
    expect(pausedAt, greaterThan(0));
    expect(renderer, findsNothing);
    expect(find.byType(StarryNightStill), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(preview(false));
    expect(
        tester.widget<StarryNightRenderer>(renderer).clock, same(previewClock));
    expect(previewClock.seconds, pausedAt);
    await tester.pump(const Duration(milliseconds: 50));
    expect(previewClock.seconds, closeTo(pausedAt + .05, 1e-9));
    await tester.pumpWidget(const SizedBox.shrink());
    subscription.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
  });
}

double _difference(Uint8List a, Uint8List b, Rect rect,
    {int bRowOffset = 0, int bColumnOffset = 0}) {
  var diff = 0;
  final bOffset = (bRowOffset * _width + bColumnOffset) * 4;
  for (var y = rect.top.toInt(); y < rect.bottom; y++) {
    for (var x = rect.left.toInt(); x < rect.right; x++) {
      final i = (y * _width + x) * 4;
      for (var c = 0; c < 3; c++) {
        diff += (a[i + c] - b[i + bOffset + c]).abs();
      }
    }
  }
  return diff / (rect.width * rect.height * 3);
}

(double, int) _tip(Uint8List frame, Uint8List cleanSky) {
  // Only the main tip intersects this V8 strip. Compare against the same
  // background frame to separate its silhouette from nearby sky strokes.
  var sum = 0, count = 0;
  for (var y = 182; y < 196; y++) {
    for (var x = 10; x < 185; x++) {
      final i = (y * _width + x) * 4;
      final delta = (frame[i] - cleanSky[i]).abs() +
          (frame[i + 1] - cleanSky[i + 1]).abs() +
          (frame[i + 2] - cleanSky[i + 2]).abs();
      if (delta > 35) {
        sum += x;
        count++;
      }
    }
  }
  expect(count, greaterThan(20), reason: 'the main tip must remain visible');
  return (sum / count, count);
}

void _expectRegisteredTrunk(
    Uint8List moving, Uint8List pinned, int row, int logicalShift) {
  final patch = Rect.fromLTRB(92, row.toDouble() - 8, 99, row.toDouble() + 9);
  final unregistered = _difference(pinned, moving, patch);
  final shift = (logicalShift / 2).round();
  var registered = double.infinity;
  for (var dx = shift - 1; dx <= shift + 1; dx++) {
    for (var dy = -1; dy <= 1; dy++) {
      final score =
          _difference(pinned, moving, patch, bColumnOffset: dx, bRowOffset: dy);
      if (score < registered) registered = score;
    }
  }
  expect(unregistered, greaterThan(3), reason: 'the trunk moves at row $row');
  expect(registered, lessThan(unregistered * .93),
      reason: 'the trunk moves about $logicalShift logical px at row $row');
}
