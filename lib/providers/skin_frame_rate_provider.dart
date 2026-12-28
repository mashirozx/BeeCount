import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../styles/header_skins/skin_frame_pacing.dart';

// The current refresh rate alone can be misleading on adaptive displays.
final skinMaxRefreshRateProvider =
    FutureProvider.autoDispose<double?>((ref) async {
  try {
    return await const MethodChannel('beecount/display')
        .invokeMethod<double>('maxRefreshRate');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
});

List<int> watchSkinFrameRates(BuildContext context, WidgetRef ref) {
  final maximum = ref.watch(skinMaxRefreshRateProvider).valueOrNull;
  return skinFrameRates(maximum ?? View.of(context).display.refreshRate);
}
