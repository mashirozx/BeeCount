import 'dart:convert';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/widgets/quick_billing_settings_page.dart';
import 'package:beecount/widget/quick_billing_settings.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('home_widget');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? raw;
  String? receiver;
  setUp(() {
    raw = null;
    receiver = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getWidgetData') return raw;
      if (call.method == 'saveWidgetData') {
        raw = call.arguments['data'] as String;
      }
      if (call.method == 'updateWidget') {
        receiver = call.arguments['qualifiedAndroidName'] as String?;
      }
      return true;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('损坏配置、旧枚举、重复项和异常高度不会导致空白组件', () async {
    raw = 'broken';
    expect((await QuickBillingSettings.load()).height, 63);
    raw =
        '{"order":["voice","unknown","voice"],"hidden":["home","image","voice","camera"],"height":120}';
    final settings = await QuickBillingSettings.load();
    expect(settings.height, 84);
    expect(settings.visible, [
      BillingShortcut.voice,
      BillingShortcut.home,
      BillingShortcut.image,
      BillingShortcut.camera
    ]);
    raw = '{"height":0,"hidden":["image"]}';
    expect((await QuickBillingSettings.load()).height, 48);
  });
  test('旧配置沿用高度与排序，宽度缺失或无效时安全回退', () async {
    raw = '{"height":72,"order":["voice"],"hidden":["home"]}';
    final old = await QuickBillingSettings.load();
    expect(old.width, 159);
    expect(old.height, 72);
    expect(old.visible.first, BillingShortcut.voice);
    for (final pair in [(0, 128), (180, 160), ('140', 159)]) {
      raw = jsonEncode({'width': pair.$1});
      expect((await QuickBillingSettings.load()).width, pair.$2);
    }
  });
  testWidgets('两格预览在各宽高保持固定圆角，图标中心间距为原来的 92%', (t) async {
    for (final width in [128, 159, 160]) {
      for (final height in [48, 63, 84]) {
        await t.pumpWidget(MaterialApp(
            home: QuickBillingPreview(
                QuickBillingSettings(width: width, height: height))));
        await t.pumpAndSettle();
        final glass =
            find.byWidgetPredicate((w) => w is Image && w.centerSlice != null);
        final image = t.widget<Image>(glass);
        expect(t.getSize(glass), Size(width.toDouble(), height.toDouble()));
        expect(image.centerSlice, const Rect.fromLTRB(22, 22, 194, 62));
        expect((image.image as ExactAssetImage).scale, 4);
        const icons = ['bee', 'light-image', 'light-camera', 'light-voice'];
        for (final (i, name) in icons.indexed) {
          final icon = find.image(AssetImage('assets/quick_billing/$name.png'));
          expect(t.getCenter(icon).dx - t.getCenter(glass).dx,
              closeTo((i - 1.5) * width / 4 * .92, .01));
          expect(
              t.widget<Image>(icon).height, lessThanOrEqualTo(width / 4 * .99));
        }
      }
    }
  });
  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en')
  ]) {
    testWidgets('首项圆底跟随开关与顺序、保留一个入口、重置与保存 $locale', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 980);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
          child: MaterialApp(
              theme: beeTheme(),
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const QuickBillingSettingsPage())));
      await t.pumpAndSettle();
      final l = lookupAppLocalizations(locale);
      final preview = find.byType(QuickBillingPreview);
      Finder asset(String name) => find.descendant(
          of: preview,
          matching: find.image(AssetImage('assets/quick_billing/$name.png')));
      expect(asset('circle'), findsNothing);
      expect(asset('bee'), findsOneWidget);
      Future<void> toggle(int i) async {
        await t.tap(find.byType(Switch).at(i));
        await t.pumpAndSettle();
      }

      await toggle(0);
      expect(asset('circle'), findsOneWidget);
      expect(asset('white-image'), findsOneWidget);
      await toggle(1);
      expect(asset('white-camera'), findsOneWidget);
      await toggle(2);
      await toggle(3);
      expect(asset('white-voice'), findsOneWidget);
      expect(find.text(l.quickWidgetMinimum), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.tap(find.text(l.desktopIconReset));
      await t.pumpAndSettle();
      expect(asset('circle'), findsNothing);
      await toggle(0);
      t
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorder(3, 0);
      await t.pumpAndSettle();
      expect(asset('white-voice'), findsOneWidget);
      final sliders = find.byType(Slider);
      expect(find.text(l.quickWidgetWidth), findsOneWidget);
      t.widget<Slider>(sliders.first).onChanged!(128);
      t.widget<Slider>(sliders.last).onChanged!(72);
      await t.pumpAndSettle();
      expect(t.widget<QuickBillingPreview>(preview).settings.width, 128);
      await t.tap(find.text(l.quickWidgetDefault(159)));
      await t.pumpAndSettle();
      expect(t.widget<Slider>(sliders.first).value, 159);
      expect(t.widget<Slider>(sliders.last).value, 72);
      t.widget<Slider>(sliders.first).onChanged!(142);
      await t.pumpAndSettle();
      await t.tap(find.text(l.quickWidgetDefault(63)));
      await t.pumpAndSettle();
      expect(t.widget<Slider>(sliders.first).value, 142);
      expect(t.widget<Slider>(sliders.last).value, 63);
      t.widget<Slider>(sliders.last).onChanged!(72);
      await t.pumpAndSettle();
      expect(raw, isNull);
      await t.scrollUntilVisible(find.text(l.desktopIconSave), 180,
          scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(find.text(l.desktopIconSave));
      await t.pumpAndSettle();
      expect(jsonDecode(raw!)['height'], 72);
      expect((await QuickBillingSettings.load()).width, 142);
      expect(receiver, QuickBillingSettings.receiver);
      expect((await QuickBillingSettings.load()).visible, [
        BillingShortcut.voice,
        BillingShortcut.image,
        BillingShortcut.camera
      ]);
    });
  }
}
