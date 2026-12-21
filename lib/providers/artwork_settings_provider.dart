import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../styles/header_skins.dart';
import '../styles/header_skins/artwork_settings.dart';

/// A repaint cap need not be a hardware display mode. For example, a 60 Hz
/// panel can display 24 fps even if it advertises just a single mode.
List<int> artworkFrameRates(double hz) {
  final limit = hz.isFinite && hz >= 1 ? hz.round() : 60;
  return [
    for (final rate in const [15, 24, 30, 60, 90])
      if (rate < limit) rate,
    limit
  ];
}

// The current refresh rate alone can be misleading on adaptive displays.
final artworkMaxRefreshRateProvider =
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

List<int> watchArtworkFrameRates(BuildContext context, WidgetRef ref) {
  final maximum = ref.watch(artworkMaxRefreshRateProvider).valueOrNull;
  return artworkFrameRates(maximum ?? View.of(context).display.refreshRate);
}

String _key(String id) => 'artwork.$id';

final artworkValuesProvider = StateProvider.family<ArtworkValues?, String>(
  (ref, id) => headerSkinById(id)?.artwork?.decode(const {}),
);

void loadArtworkSettings(Ref ref, SharedPreferences prefs) {
  for (final skin in kHeaderSkins) {
    final settings = skin.artwork;
    if (settings == null) continue;
    final raw = prefs.get(_key(skin.id));
    Map<String, Object?> data = const {};
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) data = decoded;
      } on FormatException {
        // Bad local preferences fall back to the theme defaults.
      }
    }
    ref.read(artworkValuesProvider(skin.id).notifier).state =
        settings.decode(data);
  }
}

Future<void> saveArtworkSettings(String id, ArtworkValues values) async {
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(_key(id), jsonEncode(values.toJson()))) {
    throw StateError('Unable to persist artwork settings');
  }
}
