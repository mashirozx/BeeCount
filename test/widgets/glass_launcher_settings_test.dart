import 'dart:convert';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/widgets/glass_launcher_settings_page.dart';
import 'package:beecount/widget/glass_launcher_settings.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('home_widget');
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? raw;
  late List<MethodCall> calls;
  setUp(() {
    raw = null;
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'getWidgetData') return raw;
      if (call.method == 'saveWidgetData') {
        raw = call.arguments['data'] as String;
      }
      return true;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('旧配置缺失、损坏或超限时使用安全值', () async {
    expect((await GlassLauncherSettings.load()).size, 63);
    raw = '{"size":61,"text":11,"gap":3}';
    final legacy = await GlassLauncherSettings.load();
    expect([legacy.size, legacy.text, legacy.gap, legacy.offset, legacy.shadow],
        [61, 11, 3, 8, 1]);
    raw = 'broken';
    expect((await GlassLauncherSettings.load()).show, isTrue);
    raw = '{"size":99,"offset":-55,"shadow":9,"gap":-1,"text":21,"show":false}';
    final config = await GlassLauncherSettings.load();
    expect([config.offset, config.shadow], [-12, 3]);
    expect([config.size, config.text, config.gap, config.show],
        [76, 18, 0, false]);
  });
  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en')
  ]) {
    test('应用与桌面图标使用一致的本地化名称 $locale', () {
      final l = lookupAppLocalizations(locale);
      final expected = switch (locale.toLanguageTag()) {
        'zh' => '嗡嗡账',
        'zh-TW' => '嗡嗡帳',
        _ => 'Bumble Count',
      };
      for (final label in [
        l.appName,
        l.appTitle,
        l.homeAppTitle,
        l.splashAppName,
        l.desktopIconLabel
      ]) {
        expect(label, expected);
      }
      expect(l.androidWidgetStep3, contains(expected));
      expect(l.widgetPinManual, contains(expected));
    });
    testWidgets('桌面图标预览、隐藏、保存与重置 $locale', (t) async {
      t.platformDispatcher.localesTestValue = [locale];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      t.view.physicalSize = const Size(320, 650);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
          child: MaterialApp(
              theme: beeTheme(brightness: Brightness.dark),
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const DesktopWidgetSettingsPage())));
      await t.pumpAndSettle();
      final l = AppLocalizations.of(
          t.element(find.byType(DesktopWidgetSettingsPage)));
      final sliders = find.byType(Slider);
      expect(sliders, findsNWidgets(4));
      expect(t.widget<Slider>(sliders.at(1)).value, 8);
      expect(t.widget<Slider>(sliders.at(2)).value, 12);
      final imageY = t.getCenter(find.byType(Image)).dy;
      t.widget<Slider>(sliders.at(1)).onChanged!(-12);
      await t.pump();
      expect(t.getCenter(find.byType(Image)).dy, imageY - 20);
      final shadow = find.byType(SegmentedButton<int>);
      expect(t.widget<SegmentedButton<int>>(shadow).selected, {1});
      t.widget<SegmentedButton<int>>(shadow).onSelectionChanged!({3});
      await t.pump();
      for (final i in [0, 1, 2, 3]) {
        final slider = t.widget<Slider>(sliders.at(i));
        slider.onChanged!(slider.max);
        await t.pump();
      }
      expect(t.getSize(find.byType(Image)).height, lessThan(76));
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(
          find.text(
              locale.languageCode == 'zh' ? l.desktopIconLabel : l.appName),
          findsNothing);
      expect(t.widget<SegmentedButton<int>>(shadow).onSelectionChanged, isNull);
      expect(t.widget<Slider>(sliders.last).onChanged, isNull);
      expect(t.getSize(find.byType(Image)).height, 76);
      await t.drag(find.byType(ListView), const Offset(0, -450));
      await t.pumpAndSettle();
      await t.tap(find.text(l.desktopIconSave));
      await t.pumpAndSettle();
      expect(jsonDecode(raw!), {
        'size': 76,
        'text': 18,
        'gap': 16,
        'show': false,
        'offset': 16,
        'shadow': 3
      });
      expect(
          calls
              .singleWhere((c) => c.method == 'updateWidget')
              .arguments['qualifiedAndroidName'],
          'com.tntlikely.beecount.GlassLauncherWidgetProvider');
      await t.drag(find.byType(ListView), const Offset(0, 450));
      await t.pumpAndSettle();
      await t.tap(find.text(l.desktopIconReset));
      await t.pumpAndSettle();
      expect(t.widget<Slider>(sliders.first).value, 63);
      expect(
          find.text(
              locale.languageCode == 'zh' ? l.desktopIconLabel : l.appName),
          findsOneWidget);
      expect((await GlassLauncherSettings.load()).show, isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }
}
