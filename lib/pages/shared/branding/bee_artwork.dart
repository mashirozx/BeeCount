import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../config/fork_config.dart';

class BeeIcon extends StatelessWidget {
  final Color color; // Theme color for the original SVG on other platforms.
  final double size;

  const BeeIcon({super.key, required this.color, this.size = 256});

  static const lightLogo = AssetImage('assets/icon/bee_light.png');
  static const darkLogo = AssetImage('assets/icon/bee_dark.png');

  static AssetImage get reportLogo =>
      ForkConfig.isAndroid ? lightLogo : const AssetImage('assets/logo2.png');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (ForkConfig.isAndroid) {
      // The dark asset includes its glass hexagon. Keep the transparent wings
      // and respect tighter parent slots (home: 26 × 32, about: 64 × 64).
      return Image(
        image: isDark ? darkLogo : lightLogo,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
    }

    final svg = SvgPicture.asset(
      'assets/bee.svg',
      width: size,
      height: size,
      theme: SvgTheme(
        currentColor: color, // 核心：模拟 CSS 的 currentColor
      ),
    );

    if (!isDark) return svg;

    // 暗黑模式：在蜜蜂图标后面加浅色圆形遮罩，让黑色边框可见
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 1.1,
            height: size * 1.1,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          svg,
        ],
      ),
    );
  }
}
