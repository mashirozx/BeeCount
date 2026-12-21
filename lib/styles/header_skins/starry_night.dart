import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/artwork_settings_provider.dart';

import 'artwork_settings.dart';

const starryLiveId = 'starry_night_live';
final starryArtwork = ArtworkSettings(
  preview: (dark, values) => StarryNight(dark: dark, preview: values),
  defaultFps: 15,
  darkAccent: const Color(0xffffda7d),
  darkSurface: const Color(0xff192944),
  sliders: [
    ArtworkSlider('speed', (l) => l.starrySpeed, .3, 2, 1, 17,
        (v) => '${v.toStringAsFixed(1)}×'),
    ArtworkSlider('glow', (l) => l.starryGlow, 0, 1.7, 1, 34,
        (v) => '${(v * 100).round()}%'),
  ],
);

const _assets = 'assets/starry_night';
const _painting = '$_assets/painting.jpg';

// Crop about 1.5% from each edge of the canvas, without changing source
// coordinates between the still, the shader, and the extended header.
Widget _cropCanvas(Widget child) => ClipRect(
      child: FractionallySizedBox(widthFactor: 1.03, child: child),
    );

class StarryThumbnail extends StatelessWidget {
  const StarryThumbnail({super.key, required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) => _cropCanvas(Image.asset(_painting,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      cacheWidth: 480,
      color: dark ? const Color(0x30061431) : null,
      colorBlendMode: BlendMode.srcOver));
}

class StarryNight extends ConsumerWidget {
  const StarryNight({super.key, required this.dark, this.preview});
  final bool dark;
  final ArtworkValues? preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = preview ?? ref.watch(artworkValuesProvider(starryLiveId))!;
    final active =
        TickerMode.of(context) && !MediaQuery.disableAnimationsOf(context);
    final program = active ? ref.watch(_program) : null;
    final shader = program?.asData?.value;
    final fps = active
        ? settings.effectiveFps(watchArtworkFrameRates(context, ref))
        : (settings.fps ?? 15);
    final compact = preview != null;
    final base = dark ? const Color(0xff101f39) : const Color(0xffe9eff7);
    final image = _cropCanvas(RepaintBoundary(
      child: shader == null
          ? Image.asset(_painting, fit: BoxFit.fill)
          : _LivePainting(
              resources: shader, settings: settings.copyWith(fps: fps)),
    ));
    return LayoutBuilder(builder: (context, box) {
      // Keep the moon inside the first card, below the toolbar. Crop instead
      // of stretching the artwork in the short editor and on landscape pages.
      final w = box.maxWidth;
      final top = compact
          ? 0.0
          : math.min(w * .33, MediaQuery.paddingOf(context).top + 96);
      final height = compact ? box.maxHeight : math.min(w * .775, 420.0);
      final artHeight = math.max(height, w * .775);
      return Stack(fit: StackFit.expand, children: [
        if (!compact)
          Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: top + 1,
              child: _cropCanvas(
                  Image.asset('$_assets/header.webp', fit: BoxFit.fill))),
        Positioned(
            top: top,
            height: height,
            left: 0,
            right: 0,
            child: ClipRect(
                child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: artHeight,
                    maxHeight: artHeight,
                    child: image))),
        Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top + height,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: compact
                  ? const [0, .2, .56, .8, 1]
                  : [0, top / (top + height), .46, .7, 1],
              colors: dark
                  ? [
                      const Color(0xb0061227),
                      const Color(0x950b1b39),
                      const Color(0x180c1b3b),
                      const Color(0x670c1b37),
                      base
                    ]
                  : [
                      const Color(0xe6dfe9f6),
                      const Color(0xc0dee9f5),
                      const Color(0x30d0def7),
                      const Color(0x68e3ebf9),
                      base
                    ],
            )))),
        if (!compact && top + height < box.maxHeight)
          Positioned(
              top: top + height,
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  base,
                  dark ? const Color(0xff0c1629) : const Color(0xffeff2f8)
                ],
              )))),
        if (compact && program?.hasError == true)
          Align(
              alignment: Alignment.center,
              child: ColoredBox(
                  color: base,
                  child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                          AppLocalizations.of(context).starryStillFallback,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall)))),
      ]);
    });
  }
}

class _Resources {
  const _Resources(this.program, this.images);
  final ui.FragmentProgram program;
  final List<ui.Image> images;
}

final _program = FutureProvider.autoDispose<_Resources>((ref) async {
  final images = <ui.Image>[];
  var disposed = false;
  void release() {
    for (final image in images) {
      image.dispose();
    }
    images.clear();
  }

  ref.onDispose(() {
    disposed = true;
    release();
  });
  try {
    final program =
        await ui.FragmentProgram.fromAsset('shaders/starry_night.frag');
    for (final name in ['painting.jpg', 'wind.png', 'light.png', 'sweep.png']) {
      if (disposed) break;
      final bytes = await rootBundle.load('$_assets/$name');
      final codec =
          await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
      try {
        final image = (await codec.getNextFrame()).image;
        if (disposed) {
          image.dispose();
          break;
        }
        images.add(image);
      } finally {
        codec.dispose();
      }
    }
    return _Resources(program, images);
  } catch (_) {
    release();
    rethrow;
  }
});

class _LivePainting extends StatefulWidget {
  const _LivePainting({required this.resources, required this.settings});
  final _Resources resources;
  final ArtworkValues settings;
  @override
  State<_LivePainting> createState() => _LivePaintingState();
}

class _LivePaintingState extends State<_LivePainting>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker;
  late final ui.FragmentShader _shader;
  int _last = 0, _slot = -1;

  @override
  void initState() {
    super.initState();
    _shader = widget.resources.program.fragmentShader();
    widget.resources.images.asMap().forEach(_shader.setImageSampler);
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final us = elapsed.inMicroseconds, settings = widget.settings;
    // Quantize against the clock, not the last paint. For example 24 on a
    // 60 Hz display alternates between two and three refresh intervals.
    final slot = (us * settings.fps! + 500) ~/ Duration.microsecondsPerSecond;
    if (slot == _slot) return;
    _slot = slot;
    _time.value += (us - _last) *
        settings.parameters['speed']! /
        Duration.microsecondsPerSecond;
    _last = us;
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter:
          _StarryPainter(_shader, _time, widget.settings.parameters['glow']!));

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _shader.dispose();
    super.dispose();
  }
}

class _StarryPainter extends CustomPainter {
  _StarryPainter(this.shader, this.time, this.glow) : super(repaint: time);
  final ui.FragmentShader shader;
  final ValueNotifier<double> time;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time.value)
      ..setFloat(3, glow);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_StarryPainter old) =>
      old.glow != glow || old.shader != shader;
}
