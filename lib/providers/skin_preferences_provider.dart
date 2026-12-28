import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../styles/header_skins/skin_preferences.dart';

String _skinPreferencesKey(String skinId) => 'skin.preferences.$skinId';

final skinPreferencesProvider = StateNotifierProvider.family<
    SkinPreferencesController, SkinPreferences?, String>(
  (ref, skinId) => SkinPreferencesController(skinId),
);

class SkinPreferencesController extends StateNotifier<SkinPreferences?> {
  SkinPreferencesController(String skinId)
      : _key = _skinPreferencesKey(skinId),
        super(null);

  final String _key;

  void load(SharedPreferences prefs, SkinPreferenceSpec spec) {
    final raw = prefs.get(_key);
    Map<String, Object?> data = const {};
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) data = decoded;
      } on FormatException {
        // Corrupt preferences fall back to this skin's defaults.
      }
    }
    state = spec.decode(data);
  }

  Future<void> save(SkinPreferenceSpec spec, SkinPreferences next) async {
    if (!spec.hasLocalPreferences) return;
    final data = spec.encode(next);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, jsonEncode(data))) {
      throw StateError('Unable to persist skin preferences');
    }
    if (mounted) state = spec.decode(data);
  }
}
