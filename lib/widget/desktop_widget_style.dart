import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local preferences only. The launcher icon has its own settings and renderer.
typedef WidgetMaterial = ({double opacity, double frost});
const defaultWidgetMaterial = (opacity: 1.0, frost: 0.0);
final widgetMaterialProvider =
    StateProvider<WidgetMaterial>((_) => defaultWidgetMaterial);
final widgetDynamicColorProvider = StateProvider<bool>((_) => false);

void restoreWidgetStyle(Ref ref, SharedPreferences prefs) {
  const alpha = 'widget.cardOpacity',
      blur = 'widget.cardFrost',
      dynamicKey = 'widget.wallpaperColor';
  ref.read(widgetMaterialProvider.notifier).state = (
    opacity: (prefs.getDouble(alpha) ?? 1.0).clamp(.1, 1.0),
    frost: (prefs.getDouble(blur) ?? 0.0).clamp(0.0, 16.0)
  );
  ref.read(widgetDynamicColorProvider.notifier).state =
      prefs.getBool(dynamicKey) ?? false;
  ref.listen(widgetDynamicColorProvider,
      (_, value) => prefs.setBool(dynamicKey, value));
  ref.listen(widgetMaterialProvider, (_, value) {
    prefs.setDouble(alpha, value.opacity);
    prefs.setDouble(blur, value.frost);
  });
}

final wallpaperAccentProvider = StreamProvider.autoDispose<Color?>((_) =>
    const EventChannel('beecount/widgetWallpaper')
        .receiveBroadcastStream()
        .map((value) => value is int ? Color(value) : null));

/// The Android provider resolves this chroma key at display time. This lets
/// cached faces change accent with the wallpaper without starting Flutter.
const widgetAccentKey = Color(0xffff00ff);

class WidgetMaterialScope extends InheritedWidget {
  const WidgetMaterialScope(
      {super.key, required this.material, required super.child});
  final WidgetMaterial material;
  static WidgetMaterial of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<WidgetMaterialScope>()
          ?.material ??
      defaultWidgetMaterial;
  @override
  bool updateShouldNotify(WidgetMaterialScope oldWidget) =>
      material != oldWidget.material;
}

/// Painted behind content, never over text. RemoteViews cannot blur the host.
class WidgetFrostPainter extends CustomPainter {
  const WidgetFrostPainter(this.surface, this.strength);
  final Color surface;
  final double strength;
  static final _grain = _makeGrain();
  static Float32List _makeGrain() {
    final rnd = math.Random(42);
    return Float32List.fromList(
        List.generate(4096, (_) => rnd.nextDouble() * 64));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final k = strength / 16;
    final paint = Paint()
      ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            for (final a in [.83, .38, .75]) surface.withValues(alpha: a * k)
          ]).createShader(rect);
    canvas.drawRect(rect, paint);
    paint
      ..shader = null
      ..strokeWidth = .65
      ..color = Colors.white.withValues(alpha: .15 * k);
    for (double x = 0; x < size.width; x += 64) {
      for (double y = 0; y < size.height; y += 64) {
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRawPoints(ui.PointMode.points, _grain, paint);
        canvas.restore();
      }
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .6 * k);
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(.5), const Radius.circular(21.5)),
        paint);
  }

  @override
  bool shouldRepaint(WidgetFrostPainter oldDelegate) =>
      oldDelegate.surface != surface || oldDelegate.strength != strength;
}
