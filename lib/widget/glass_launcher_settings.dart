import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

// Store one snapshot so a launcher update never reads a partially saved form.
@immutable
class GlassLauncherSettings {
  const GlassLauncherSettings(
      {this.size = 63,
      this.offset = 8,
      this.shadow = 1,
      this.text = 12,
      this.gap = 3,
      this.show = true});
  final int size, text, gap, offset, shadow;
  final bool show;

  static const _key = 'glassLauncher.v1';
  static const _receiver = 'com.tntlikely.beecount.GlassLauncherWidgetProvider';

  static Future<GlassLauncherSettings> load() async {
    final raw = await HomeWidget.getWidgetData<String>(_key);
    if (raw == null) return const GlassLauncherSettings();
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return const GlassLauncherSettings();
      int value(String key, int fallback, int min, int max) {
        final v = data[key];
        return v is int ? v.clamp(min, max) : fallback;
      }

      return GlassLauncherSettings(
          size: value('size', 63, 32, 76),
          offset: value('offset', 8, -12, 16),
          shadow: value('shadow', 1, 0, 3),
          text: value('text', 12, 9, 18),
          gap: value('gap', 3, 0, 16),
          show: data['show'] != false);
    } on FormatException {
      return const GlassLauncherSettings();
    }
  }

  Future<void> save() async {
    final raw = jsonEncode({
      'size': size,
      'text': text,
      'gap': gap,
      'show': show,
      'offset': offset,
      'shadow': shadow
    });
    if (await HomeWidget.saveWidgetData<String>(_key, raw, deleteFile: false) !=
            true ||
        await HomeWidget.updateWidget(qualifiedAndroidName: _receiver) !=
            true) {
      throw StateError('Could not update launcher widget');
    }
  }
}

final glassLauncherSettingsProvider =
    FutureProvider((ref) => GlassLauncherSettings.load());
