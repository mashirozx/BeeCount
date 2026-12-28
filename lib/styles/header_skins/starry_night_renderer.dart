import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'skin_frame_pacing.dart';
import 'starry_night_canvas.dart';
import 'starry_night_settings.dart';

/// A program and its samplers in shader order. The loader owns the images.
class StarryShaderResources {
  StarryShaderResources(this.program, List<ui.Image> images)
      : images = List.unmodifiable(images);
  final ui.FragmentProgram program;
  final List<ui.Image> images;
}

final starryShaderResourcesProvider =
    FutureProvider.autoDispose<StarryShaderResources>((ref) async {
  final images = <ui.Image>[];
  var disposed = false;
  void release() {
    for (final image in images) {
      image.dispose();
    }
    images.clear();
  }

  void checkActive() {
    if (disposed) throw StateError('Starry Night resources were disposed');
  }

  ref.onDispose(() {
    disposed = true;
    release();
  });
  try {
    final program =
        await ui.FragmentProgram.fromAsset('shaders/starry_night.frag');
    // Sequential decode limits peak memory; all renderers share these images.
    for (final asset in starryNightShaderAssets) {
      checkActive();
      final bytes = await rootBundle.load(asset);
      checkActive();
      final codec =
          await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
      try {
        final image = (await codec.getNextFrame()).image;
        if (disposed) image.dispose();
        checkActive();
        images.add(image);
      } finally {
        codec.dispose();
      }
    }
    return StarryShaderResources(program, images);
  } catch (_) {
    release();
    rethrow;
  }
});

/// A single master clock with independently integrated V8 brush and sky phases.
/// Speed changes affect only elapsed time from then on; each phase wraps every
/// 20 s to preserve precision after long sessions.
class StarryMotionClock {
  static const period = 20.0;
  double _seconds = 0, _flowSeconds = 0, _twinkleSeconds = 0;
  double get seconds => _seconds;
  double get flowSeconds => _flowSeconds;
  double get twinkleSeconds => _twinkleSeconds;

  void advance(double delta,
      {required double flowSpeed, required double twinkleSpeed}) {
    _seconds = (_seconds + delta) % period;
    _flowSeconds = (_flowSeconds + delta * flowSpeed) % period;
    _twinkleSeconds = (_twinkleSeconds + delta * twinkleSpeed) % period;
  }
}

/// Main tip and left branch use the same loop. The wind control changes the
/// amplitude, not the period; the side tip lags by 0.30 s before shader mixing.
({double main, double delayed}) starryCypressSway(double seconds, double wind) {
  if (wind == 0) return (main: 0, delayed: 0);
  double sway(double t) {
    final phase = 2 * math.pi * t / StarryMotionClock.period;
    return 75 *
        wind *
        (.78 * math.sin(3 * phase) +
            .16 * math.sin(5 * phase + .6) +
            .06 * math.sin(7 * phase - .9));
  }

  return (main: sway(seconds), delayed: sway(seconds - .30));
}

class StarryNightRenderer extends StatefulWidget {
  const StarryNightRenderer({
    super.key,
    required this.resources,
    required this.effectiveFps,
    required this.effects,
    required this.sourceRect,
    this.clock,
  });
  final StarryShaderResources resources;
  final int effectiveFps;
  final StarryEffectSettings effects;
  final Rect sourceRect;

  /// Optional owner that preserves phase while the renderer is unmounted.
  final StarryMotionClock? clock;

  @override
  State<StarryNightRenderer> createState() => _StarryNightRendererState();
}

class _StarryNightRendererState extends State<StarryNightRenderer>
    with SingleTickerProviderStateMixin {
  final _repaint = ValueNotifier(0);
  late final Ticker _ticker;
  late ui.FragmentShader _shader;
  final _localClock = StarryMotionClock();
  final _pacer = FramePacer();
  Duration _lastTick = Duration.zero;

  StarryMotionClock get _clock => widget.clock ?? _localClock;

  @override
  void initState() {
    super.initState();
    _bindShader();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(covariant StarryNightRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resources != widget.resources) {
      _shader.dispose();
      _bindShader();
    }
  }

  void _bindShader() {
    _shader = widget.resources.program.fragmentShader();
    // Newer engines offer bilinear sampling explicitly. Keep the older
    // two-argument API usable on the Flutter version pinned in release CI.
    final Function bind = _shader.setImageSampler;
    if (bind
        case void Function(int, ui.Image, {ui.FilterQuality filterQuality})
            filtered) {
      for (final (index, image) in widget.resources.images.indexed) {
        filtered(index, image, filterQuality: ui.FilterQuality.low);
      }
    } else {
      widget.resources.images.asMap().forEach(_shader.setImageSampler);
    }
  }

  void _tick(Duration elapsed) {
    // Integrate on every vsync (even when the frame cap skips a repaint) so a
    // speed edit cannot retroactively retime all the skipped frames. As in V8,
    // cap the delta after a stall rather than jumping to catch up.
    final delta =
        (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    final effects = widget.effects;
    _clock.advance(math.min(.25, delta),
        flowSpeed: effects.flowSpeed, twinkleSpeed: effects.twinkleSpeed);
    if (delta > 0 && _pacer.shouldPaint(elapsed, fps: widget.effectiveFps)) {
      _repaint.value++;
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _StarryPainter(
            _shader, _clock, _repaint, widget.effects, widget.sourceRect),
        willChange: true,
      );

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    _shader.dispose();
    super.dispose();
  }
}

class _StarryPainter extends CustomPainter {
  _StarryPainter(this.shader, this.clock, Listenable repaint, this.effects,
      this.sourceRect)
      : _paint = Paint()..shader = shader,
        super(repaint: repaint);
  final ui.FragmentShader shader;
  final StarryMotionClock clock;
  final StarryEffectSettings effects;
  final Rect sourceRect;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final sway = starryCypressSway(clock.seconds, effects.windSpeed);
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, sourceRect.left * starryNightCanvasWidth)
      ..setFloat(3, sourceRect.top * starryNightCanvasHeight)
      ..setFloat(4, sourceRect.width * starryNightCanvasWidth)
      ..setFloat(5, sourceRect.height * starryNightCanvasHeight)
      ..setFloat(6, clock.flowSeconds)
      ..setFloat(7, clock.twinkleSeconds)
      ..setFloat(8, clock.seconds)
      ..setFloat(9, effects.starBrightness)
      ..setFloat(10, effects.moonBrightness)
      ..setFloat(11, effects.lampBrightness)
      ..setFloat(12, effects.motion)
      ..setFloat(13, sway.main)
      ..setFloat(14, sway.delayed);
    canvas.drawRect(Offset.zero & size, _paint);
  }

  @override
  bool shouldRepaint(_StarryPainter old) =>
      old.effects != effects ||
      old.clock != clock ||
      old.shader != shader ||
      old.sourceRect != sourceRect;
}
