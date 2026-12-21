part of '../header_skins.dart';

class _StarryTab extends StatelessWidget {
  const _StarryTab({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: dark ? const Color(0xff0c1629) : Colors.white),
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: dark ? .245 : .13),
                Colors.transparent,
                Colors.transparent,
                Colors.white.withValues(alpha: dark ? .245 : .13),
              ],
              stops: const [0, .27, .63, 1],
            ).createShader(rect),
            child: Image.asset('assets/starry_night/header.webp',
                fit: BoxFit.cover, cacheWidth: 720),
          ),
          _AnimTabShell(painterFor: (clock) => _StarryTabPainter(clock, dark)),
        ]),
      );
}

class _StarryTabPainter extends CustomPainter {
  _StarryTabPainter(this.clock, this.dark) : super(repaint: clock);
  final Animation<double> clock;
  final bool dark;

  static const stars = [
    (12, 31, 1.25),
    (22, 14, .65),
    (67, 39, 1.12),
    (79, 24, .68),
    (135, 16, .6),
    (222, 40, .94),
    (270, 13, .8),
    (283, 25, 1.4),
    (302, 43, .7),
    (344, 19, 1.18),
    (338, 37, .62),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var i = 0; i < stars.length; i++) {
      final (x, y, radius) = stars[i];
      final center = Offset(x * size.width / 358, y * size.height / 58);
      final pulse = .5 + .5 * math.sin(clock.value * 6 * math.pi + i * 2.43);
      final color = i % 3 == 0
          ? (dark ? const Color(0xffaacff9) : const Color(0xff365388))
          : (dark ? const Color(0xffffdb82) : const Color(0xff967023));
      final alpha = (.32 + .66 * pulse) * (dark ? 1 : .62);
      canvas.drawCircle(
          center, radius, paint..color = color.withValues(alpha: alpha));
      if (radius > 1) {
        paint.color = color.withValues(alpha: alpha * .56 * pulse);
        canvas.drawOval(
            Rect.fromCenter(center: center, width: radius, height: radius * 6),
            paint);
        canvas.drawOval(
            Rect.fromCenter(center: center, width: radius * 6, height: radius),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarryTabPainter old) =>
      old.dark != dark || old.clock != clock;
}
