import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/skin_frame_rate_provider.dart';
import '../../providers/skin_preferences_provider.dart';
import 'skin_frame_pacing.dart';
import 'skin_preferences.dart';
import 'starry_night_canvas.dart';
import 'starry_night_renderer.dart';
import 'starry_night_settings.dart';

const starryLiveId = 'starry_night_live';

class StarryNight extends ConsumerStatefulWidget {
  const StarryNight({
    super.key,
    required this.dark,
    this.previewScene,
    this.fullPreview = false,
  });

  final bool dark;
  final SkinScenePreferences? previewScene;
  final bool fullPreview;

  @override
  ConsumerState<StarryNight> createState() => _StarryNightState();
}

class _StarryNightState extends ConsumerState<StarryNight> {
  // Retain phase even when reduced motion or an offstage route releases the
  // ticker and shader. Resuming never integrates the time spent paused.
  final _clock = StarryMotionClock();

  @override
  Widget build(BuildContext context) {
    final draft = widget.previewScene;
    final input = draft != null
        ? resolveStarryScene(draft)
        : ref.watch(skinPreferencesProvider(starryLiveId).select(
            (p) => resolveStarryScene(
                p?.scene ?? starryPreferenceSpec.defaults.scene),
          ));
    final active =
        TickerMode.of(context) && !MediaQuery.disableAnimationsOf(context);
    final shader = active ? ref.watch(starryShaderResourcesProvider) : null;
    final resources = shader?.asData?.value;
    final compact = draft != null && !widget.fullPreview;
    final dark = widget.dark;
    final base = dark ? const Color(0xff101f39) : const Color(0xffe9eff7);
    final fps = resources == null
        ? null
        : resolveSkinFps(input.preferredFps, watchSkinFrameRates(context, ref));
    return LayoutBuilder(builder: (context, box) {
      final (:size, :source) = starryNightLayout(box.biggest, compact: compact);
      if (size.isEmpty) return const SizedBox.shrink();
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              base,
              compact
                  ? base
                  : dark
                      ? const Color(0xff0c1629)
                      : const Color(0xffeff2f8),
            ],
            stops: const [.45, 1],
          ),
        ),
        child: Align(
          alignment: compact ? Alignment.center : Alignment.topCenter,
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
                alignment: Alignment.topLeft,
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: resources == null
                        ? StarryNightStill(sourceRect: source)
                        : StarryNightRenderer(
                            resources: resources,
                            effectiveFps: fps!,
                            effects: input.effects,
                            sourceRect: source,
                            clock: _clock,
                          ),
                  ),
                  DecoratedBox(
                      decoration:
                          BoxDecoration(gradient: _shade(compact: compact))),
                  if (compact && shader?.hasError == true)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: ColoredBox(
                        color: base,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Text(
                              AppLocalizations.of(context).starryStillFallback,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall),
                        ),
                      ),
                    ),
                ]),
          ),
        ),
      );
    });
  }

  LinearGradient _shade({required bool compact}) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: compact
            ? (widget.dark ? const [0, .45, 1] : const [0, .48, 1])
            : (widget.dark
                ? const [0, .25, .47, .70, 1]
                : const [0, .25, .49, .70, 1]),
        colors: compact
            ? (widget.dark
                ? const [
                    Color(0x4d070f22),
                    Colors.transparent,
                    Color(0x4d070f22)
                  ]
                : const [
                    Color(0xe0eff5ff),
                    Color(0x26d4e0f2),
                    Color(0xbfe1edff)
                  ])
            : widget.dark
                ? const [
                    Color(0x96061227),
                    Color(0x4d0b1b39),
                    Color(0x110c1b3b),
                    Color(0x380c1b37),
                    Color(0xff101f39),
                  ]
                : const [
                    Color(0xdfdfe9f6),
                    Color(0xa3dee9f5),
                    Color(0x33d0def7),
                    Color(0x61e3ebf9),
                    Color(0xffe9eff7),
                  ],
      );
}

/// The still fallback shares the shader's exact source UVs.
/// The ledger crop is applied to the image, never to the preview widget.
class StarryNightStill extends StatelessWidget {
  const StarryNightStill({
    super.key,
    required this.sourceRect,
  });

  final Rect sourceRect;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      starryNightStillAsset,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    if (sourceRect == starryNightSourceRect(compact: false)) return image;
    return LayoutBuilder(builder: (_, box) {
      final width = box.maxWidth / sourceRect.width;
      final height = box.maxHeight / sourceRect.height;
      return ClipRect(
        child: Stack(
            alignment: Alignment.topLeft,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -sourceRect.left * width,
                top: -sourceRect.top * height,
                width: width,
                height: height,
                child: image,
              ),
            ]),
      );
    });
  }
}
