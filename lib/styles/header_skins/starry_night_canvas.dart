import 'package:flutter/painting.dart';

const _assetRoot = 'assets/starry_night';
const starryNightStillAsset = '$_assetRoot/still.webp';
const starryNightShaderAssets = [
  '$_assetRoot/background.webp',
  '$_assetRoot/wind.png',
  '$_assetRoot/light.png',
  '$_assetRoot/sweep.png',
  '$_assetRoot/moon-mask.png',
  '$_assetRoot/tree.webp',
];

const starryNightCanvasWidth = 960.0;
const starryNightCanvasHeight = 1076.0;
const _originalHeight = 760.0;
const _extraSkyHeight = starryNightCanvasHeight - _originalHeight;

/// Full page and trial show the complete painting plus the extended sky.
/// The editor starts from the original painting before fitting the window.
Rect starryNightSourceRect({required bool compact}) => compact
    ? const Rect.fromLTWH(0, _extraSkyHeight / starryNightCanvasHeight, 1,
        _originalHeight / starryNightCanvasHeight)
    : const Rect.fromLTWH(0, 0, 1, 1);

/// The ledger fills the shared preview window. Full-page art stays uncropped.
/// Both the shader and its still fallback use the same normalized source rect.
({Size size, Rect source}) starryNightLayout(Size available,
    {required bool compact}) {
  final scene = starryNightSourceRect(compact: compact);
  const canvas = Size(starryNightCanvasWidth, starryNightCanvasHeight);
  final fit = applyBoxFit(compact ? BoxFit.cover : BoxFit.contain,
      Size(canvas.width, compact ? _originalHeight : canvas.height), available);
  final crop =
      Size(fit.source.width / canvas.width, fit.source.height / canvas.height);
  return (
    size: fit.destination,
    source: Alignment.center.inscribe(crop, scene)
  );
}
