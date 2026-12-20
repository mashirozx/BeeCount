import 'dart:convert';
import 'dart:typed_data';
import 'package:beecount/pages/main/mine/widgets/mine_avatar.dart';
import 'package:beecount/pages/shared/branding/bee_artwork.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

final _photo = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='));

void main() {
  for (final size in [const Size(398, 844), const Size(320, 568)]) {
    for (final scale in [1.0, 1.4]) {
      for (final dark in [false, true]) {
        for (final photo in [false, true]) {
          testWidgets('A轻量顶部 ${size.width} $scale dark=$dark photo=$photo',
              (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(MaterialApp(
                theme: beeTheme(
                    brightness: dark ? Brightness.dark : Brightness.light,
                    accent: photo
                        ? const Color(0xff28a399)
                        : const Color(0xfffacb16)),
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!),
                home: Scaffold(
                    body: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 17),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              BeeProfile(
                                  nickname: '认真记录每一天的小满和非常长的昵称',
                                  greeting: '早上好',
                                  subtitle: '简单记录，安心生活',
                                  avatar: photo
                                      ? Image.memory(_photo, fit: BoxFit.cover)
                                      : const MineDefaultAvatar(),
                                  onEdit: () {},
                                  onTap: () {}),
                              const SizedBox(height: 12),
                              BeeLedgerBalance(
                                  ledger: '认真生活的每一天与旅行的美元账本',
                                  amount: '12,860.50',
                                  prefix: 'US\$',
                                  currencyLabel: 'USD',
                                  balanceLabel: '当前余额',
                                  stats: '',
                                  days: '268',
                                  count: '1,268',
                                  daysLabel: '天',
                                  countLabel: '笔',
                                  privacyLabel: '隐藏金额',
                                  onLedgerTap: () {},
                                  onCountTap: () {},
                                  onPrivacyTap: () {})
                            ])))));
            await tester.pumpAndSettle();
            final profile = find.byType(BeeProfile);
            final avatar = find.descendant(
                of: profile,
                matching: find.byWidgetPredicate((widget) =>
                    widget is SizedBox &&
                    widget.key == const ValueKey('profile-avatar')));
            expect(avatar, findsOneWidget);
            expect(tester.getSize(avatar), const Size(48, 48));
            expect(
                find.descendant(of: avatar, matching: find.byType(Container)),
                findsNothing,
                reason: '玻璃底已合入深色素材，头像和照片均不叠加圆形遮罩');
            if (photo) {
              final image =
                  find.descendant(of: avatar, matching: find.byType(Image));
              expect(tester.getSize(image), const Size(48, 48));
              expect(tester.widget<Image>(image).fit, BoxFit.cover);
              expect(
                  find.descendant(of: avatar, matching: find.byType(ClipOval)),
                  findsOneWidget);
              expect(
                  find.descendant(of: avatar, matching: find.byType(ClipRRect)),
                  findsNothing);
            } else {
              final logo = tester.widget<Image>(
                  find.descendant(of: avatar, matching: find.byType(Image)));
              expect(logo.image, dark ? BeeIcon.darkLogo : BeeIcon.lightLogo);
              expect(logo.fit, BoxFit.contain);
              expect(
                  find.descendant(of: avatar, matching: find.byType(BeeIcon)),
                  findsOneWidget);
            }
            final total =
                tester.getBottomLeft(find.byType(BeeLedgerBalance)).dy -
                    tester.getTopLeft(profile).dy;
            expect(total, lessThan(scale == 1 ? 175 : 210));
            expect(find.text('USD'), findsOneWidget);
            expect(find.text('268'), findsOneWidget);
            expect(find.text('1,268'), findsOneWidget);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          });
        }
      }
    }
  }

  testWidgets('Android 首页和关于页的品牌图随主题切换，保留父布局尺寸', (tester) async {
    for (final dark in [false, true, false]) {
      await tester.pumpWidget(MaterialApp(
          theme:
              beeTheme(brightness: dark ? Brightness.dark : Brightness.light),
          home: const Scaffold(
              body: Row(children: [
            SizedBox(
                width: 26,
                height: 32,
                child: BeeIcon(color: Colors.amber, size: 28)),
            SizedBox.square(
                dimension: 64, child: BeeIcon(color: Colors.amber, size: 80)),
          ]))));
      await tester.pumpAndSettle();
      final images = find.descendant(
          of: find.byType(BeeIcon), matching: find.byType(Image));
      expect(images, findsNWidgets(2));
      expect(tester.getSize(images.first), const Size(26, 32));
      expect(tester.getSize(images.last), const Size(64, 64));
      for (final image in tester.widgetList<Image>(images)) {
        expect((image.image as AssetImage).assetName,
            dark ? 'assets/icon/bee_dark.png' : 'assets/icon/bee_light.png');
        expect(image.fit, BoxFit.contain);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('iOS 保留原有 SVG 和深色圆形衬底', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: beeTheme(brightness: Brightness.dark),
        home: const Scaffold(body: MineDefaultAvatar())));
    await tester.pumpAndSettle();
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect((svg.bytesLoader as SvgAssetLoader).assetName, 'assets/bee.svg');
    expect(
        find.descendant(
            of: find.byType(BeeIcon), matching: find.byType(Container)),
        findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
