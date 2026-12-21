import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

// Names are persisted and shared with QuickBillingWidgetProvider.
enum BillingShortcut { home, image, camera, voice }

@immutable
class QuickBillingSettings {
  const QuickBillingSettings(
      {this.width = defaultWidth,
      this.height = defaultHeight,
      this.order = BillingShortcut.values,
      this.hidden = const {}});
  static const defaultWidth = 159, minWidth = 128, maxWidth = 160;
  static const defaultHeight = 63, minHeight = 48, maxHeight = 84;
  static const receiver = 'com.tntlikely.beecount.QuickBillingWidgetProvider';
  static const _key = 'quickBilling.v1';
  final int width;
  final int height;
  final List<BillingShortcut> order;
  final Set<BillingShortcut> hidden;
  List<BillingShortcut> get visible =>
      order.where((a) => !hidden.contains(a)).toList();

  static Future<QuickBillingSettings> load() async {
    final raw = await HomeWidget.getWidgetData<String>(_key);
    const defaults = QuickBillingSettings();
    if (raw == null) return defaults;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return defaults;
      List<BillingShortcut> read(Object? values) => values is List
          ? [
              for (final name in values)
                if (name is String &&
                    BillingShortcut.values.asNameMap().containsKey(name))
                  BillingShortcut.values.byName(name)
            ]
          : [];
      final order = {...read(map['order']), ...BillingShortcut.values};
      final hidden = read(map['hidden']).toSet();
      final width = map['width'];
      final height = map['height'];
      return QuickBillingSettings(
          width: width is int ? width.clamp(minWidth, maxWidth) : defaultWidth,
          height: height is int
              ? height.clamp(minHeight, maxHeight)
              : defaultHeight,
          order: List.unmodifiable(order),
          hidden: hidden.length == order.length
              ? const {}
              : Set.unmodifiable(hidden));
    } on FormatException {
      return defaults;
    }
  }

  Future<void> save() async {
    if (visible.isEmpty) throw StateError('Empty shortcut list');
    final raw = jsonEncode({
      'width': width,
      'height': height,
      'order': order.map((e) => e.name).toList(),
      'hidden': hidden.map((e) => e.name).toList()
    });
    if (await HomeWidget.saveWidgetData<String>(_key, raw) != true ||
        await HomeWidget.updateWidget(qualifiedAndroidName: receiver) != true) {
      throw StateError('Quick billing widget update failed');
    }
  }
}

final quickBillingSettingsProvider =
    FutureProvider((ref) => QuickBillingSettings.load());
