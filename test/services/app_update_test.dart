import 'dart:convert';

import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_reminders.dart';
import 'package:beecount/pages/main/mine_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/budget_providers.dart';
import 'package:beecount/providers/github_star_provider.dart';
import 'package:beecount/services/polls/voxpop_activity_store.dart';
import 'package:beecount/services/polls/voxpop_poll_service.dart';
import 'package:beecount/services/update/app_update_manifest.dart';
import 'package:beecount/services/update/app_update_service.dart';
import 'package:beecount/services/update/update_checker.dart';
import 'package:beecount/utils/app_version.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount/config/fork_config.dart';
import 'package:beecount/services/update/update_result.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _release = '${ForkConfig.releases}/download';
final _digest = 'a' * 64;
Map<String, dynamic> _manifestJson({String version = '2026.12.21-01.02.02'}) =>
    {
      'version': version,
      'sha256': _digest,
      'notes': '修复内置计算器问题',
    };

class _FakeClient {
  _FakeClient({this.result});
  AppUpdateManifest? result;
  bool throwError = false;
  int calls = 0;
  Future<UpdateResult> call() async {
    calls++;
    if (throwError) throw Exception('offline');
    final m = result;
    if (m == null) return UpdateResult.checkFailed('offline');
    return UpdateResult(
        hasUpdate: true,
        version: m.version,
        downloadUrl: ForkConfig.apkUrl(m.version),
        apkSha256: m.apkSha256,
        releaseNotes: m.notes);
  }
}

class _FakePollClient extends VoxPopPollClient {
  _FakePollClient(this.polls) : super(baseUrl: 'https://voxpop.test');

  final List<VoxPopPoll> polls;

  @override
  Future<VoxPopPollFeed> fetchActivePolls({
    required String channel,
    required String lang,
    VoxPopActivityBatch? activity,
  }) async =>
      VoxPopPollFeed(polls);
}

void main() {
  final now = DateTime.utc(2026, 12, 19, 12, 0);
  final poll = VoxPopPoll(
    id: 'universal_exp',
    title: 'BeeCount 使用体验打分与意见征集',
    url: 'https://voxpop.beejz.com/p/universal_exp',
  );

  group('app version helpers', () {
    test('delegates to the shared comparison and keeps v/dev- prefixes', () {
      int? compare(String a, String b) =>
          UpdateChecker.compareVersionNames(a, b);
      expect(compare('4.1.2', 'v4.1.1'), greaterThan(0));
      expect(compare('4.1.2', 'dev-4.1.2'), 0);
      expect(compare('manual-abc1234', '4.1.1'), isNull);
      expect(
          compareAppVersionNames('4.1.0-beta.2', '4.1.0-beta.10'), lessThan(0));
      expect(normalizeAppVersion('v4.1.1'), '4.1.1');
      expect(normalizeAppVersion('dev-0.0.1'), '0.0.1');
    });
  });

  group('Fork release', () {
    test(
        'uses Shanghai timestamps even with leading zeroes, never mixed SemVer',
        () {
      expect(
          compareAppVersionNames('2026.12.21-01.02.03', '2026.12.20-23.59.59'),
          greaterThan(0));
      expect(compareAppVersionNames('2026.12.21-13.22.33', '4.2.0'), isNull);
      expect(
          compareAppVersionNames('2026.02.29-13.22.33', '2026.02.28-12.22.33'),
          isNull);
    });
    test(
        'only accepts matching Fork APK with digest and restores verified cache',
        () {
      const v = '2026.12.21-01.02.02';
      AppUpdateManifest? read(String url, String? digest) =>
          AppUpdateManifest.fromRelease(UpdateResult(
              hasUpdate: true,
              version: v,
              downloadUrl: url,
              apkSha256: digest,
              releaseNotes: '## 更新内容\n- 修复记账\n- 调整间距\n## 构建信息'));
      final url = ForkConfig.apkUrl(v);
      for (final bad in [
        '$url.sha256',
        url.replaceFirst('mashirozx', 'TNT-Likely'),
        url.replaceFirst('https', 'http'),
        url.replaceFirst(v, '4.1.2')
      ]) {
        expect(read(bad, _digest), isNull);
      }
      for (final digest in [null, '', 'abc', 'z' * 64]) {
        expect(read(url, digest), isNull);
      }
      final release = read(url, _digest)!;
      expect(release.summary, '修复记账');
      expect(release.notes, contains('调整间距'));
      final m =
          AppUpdateManifest.tryParse(jsonDecode(jsonEncode(release.toJson())))!;
      expect(m.apkSha256, _digest);
      expect(m.apkFor(['x86_64']), isNull);
      expect(m.apkFor(['arm64-v8a']).toString(), url);
      for (final invalid in [
        null,
        {},
        {'version': v, 'apk': {}},
        {..._manifestJson(), 'version': '4.1.2'},
        {..._manifestJson(), 'sha256': null}
      ]) {
        expect(AppUpdateManifest.tryParse(invalid), isNull);
      }
    });
    test(
        'manual joins automatic check, bypasses cooldown and clears stale offer',
        () async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      final response = Completer<UpdateResult>();
      final notifier = AppUpdateNotifier(
          client: () {
            calls++;
            return calls == 1
                ? response.future
                : Future.value(UpdateResult.alreadyLatest('current'));
          },
          installedVersion: () async => '2026.12.21-01.02.01',
          clock: () => now);
      addTearDown(notifier.dispose);
      final request = notifier.refreshIfEligible();
      await Future<void>.delayed(Duration.zero);
      final manual = notifier.checkNow();
      await Future<void>.delayed(Duration.zero);
      response.complete(await _FakeClient(
          result: AppUpdateManifest.tryParse(_manifestJson()))());
      await request;
      expect((await manual).hasUpdate, isTrue);
      expect(calls, 1);
      expect(notifier.state.available?.apkSha256, _digest);
      await notifier.refreshIfEligible();
      expect(calls, 1);
      await notifier.checkNow();
      expect(calls, 2);
      expect(notifier.state.available, isNull);
    });
  });

  group('AppUpdateStore', () {
    test('throttles by the last attempt and keeps snooze per version',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = AppUpdateStore(prefs);
      expect(store.shouldCheck(now), isTrue);
      await store.recordCheck(now);
      expect(store.shouldCheck(now.add(const Duration(hours: 5))), isFalse);
      expect(store.shouldCheck(now.add(const Duration(hours: 6))), isTrue);

      final until = now.add(AppUpdateStore.snoozeFor);
      await store.writeSnooze('2026.12.21-01.02.02', until);
      expect(
          store
              .readSnoozedUntil('2026.12.21-01.02.02')
              ?.isAtSameMomentAs(until),
          isTrue);
      // A leftover snooze never applies to another version or corrupt data.
      expect(store.readSnoozedUntil('2026.12.21-01.02.03'), isNull);
      await prefs.setString(AppUpdateStore.snoozeKey, '{broken');
      expect(store.readSnoozedUntil('2026.12.21-01.02.02'), isNull);
    });
  });

  group('AppUpdateNotifier', () {
    AppUpdateNotifier build(_FakeClient client, {DateTime Function()? clock}) =>
        AppUpdateNotifier(
          client: client.call,
          supportedAbis: () async => ['arm64-v8a'],
          installedVersion: () async => '2026.12.21-01.02.01',
          clock: clock ?? () => now,
        );

    test('a disabled build never reads or requests anything', () async {
      SharedPreferences.setMockInitialValues({});
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = AppUpdateNotifier(client: client.call, enabled: false);
      addTearDown(notifier.dispose);

      await notifier.loadCached();
      await notifier.refreshIfEligible();
      expect(client.calls, 0);
      expect(notifier.state.loaded, isTrue);
      expect(notifier.state.available, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().where((key) => key.startsWith('app_update')),
          isEmpty);
    });

    test('stores a newer release and offers it until it is snoozed', () async {
      SharedPreferences.setMockInitialValues({});
      var current = now;
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = build(client, clock: () => current);
      addTearDown(notifier.dispose);

      await notifier.refreshIfEligible();
      expect(client.calls, 1);
      final state = notifier.state;
      expect(state.loaded, isTrue);
      expect(state.available?.version, '2026.12.21-01.02.02');
      expect(
        state.downloadUrl.toString(),
        '$_release/2026.12.21-01.02.02/beecount-2026.12.21-01.02.02.apk',
      );
      final offer = state.offer(current)!;
      expect(offer.notes, '修复内置计算器问题');
      expect(
        state.offer(current)?.manifest.apkSha256,
        _digest,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
          jsonDecode(prefs.getString(AppUpdateStore.availableKey)!)['version'],
          '2026.12.21-01.02.02');

      // Close the reminder: hidden for 7 days for this version only.
      await notifier.snooze();
      expect(notifier.state.shouldRemind(current), isFalse);
      expect(notifier.state.available?.version, '2026.12.21-01.02.02');
      expect(notifier.state.shouldRemind(current.add(const Duration(days: 6))),
          isFalse);
      expect(notifier.state.shouldRemind(current.add(const Duration(days: 7))),
          isTrue);

      // A fresh notifier restores both the cached release and the snooze offline.
      final restarted = build(_FakeClient());
      addTearDown(restarted.dispose);
      await restarted.loadCached();
      expect(restarted.state.loaded, isTrue);
      expect(restarted.state.available?.version, '2026.12.21-01.02.02');
      expect(restarted.state.shouldRemind(current), isFalse);

      // A newer release resets the snooze of the previous version.
      client.result = AppUpdateManifest.tryParse(
          _manifestJson(version: '2026.12.21-01.02.03'));
      current = current.add(const Duration(hours: 7));
      await notifier.refreshIfEligible();
      expect(notifier.state.available?.version, '2026.12.21-01.02.03');
      expect(notifier.state.shouldRemind(current), isTrue);
    });

    test('keeps the snooze of a version that returns after a newer one',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = build(client);
      addTearDown(notifier.dispose);

      await notifier.refreshIfEligible(force: true);
      await notifier.snooze();
      expect(notifier.state.shouldRemind(now), isFalse);

      // A newer release replaces the snoozed one and is shown at once.
      client.result = AppUpdateManifest.tryParse(
          _manifestJson(version: '2026.12.21-01.02.03'));
      await notifier.refreshIfEligible(force: true);
      expect(notifier.state.available?.version, '2026.12.21-01.02.03');
      expect(notifier.state.shouldRemind(now), isTrue);

      // The manifest rolls back to 2026.12.21-01.02.02: its earlier snooze applies again...
      client.result = AppUpdateManifest.tryParse(_manifestJson());
      await notifier.refreshIfEligible(force: true);
      expect(notifier.state.available?.version, '2026.12.21-01.02.02');
      expect(notifier.state.shouldRemind(now), isFalse);
      // ...until the seven days are over.
      expect(notifier.state.shouldRemind(now.add(AppUpdateStore.snoozeFor)),
          isTrue);

      // Another version that was never snoozed is still shown.
      client.result = AppUpdateManifest.tryParse(
          _manifestJson(version: '2026.12.21-01.02.04'));
      await notifier.refreshIfEligible(force: true);
      expect(notifier.state.available?.version, '2026.12.21-01.02.04');
      expect(notifier.state.shouldRemind(now), isTrue);
    });

    test('throttles to one attempt per 6 hours and counts failures', () async {
      SharedPreferences.setMockInitialValues({});
      var current = now;
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = build(client, clock: () => current);
      addTearDown(notifier.dispose);

      await notifier.refreshIfEligible();
      expect(client.calls, 1);

      // Back to foreground a few minutes later: no second request.
      current = current.add(const Duration(minutes: 10));
      await notifier.refreshIfEligible();
      expect(client.calls, 1);

      // Offline after the interval: silent, keeps the cached release, and the
      // failed attempt is throttled too.
      current = current.add(const Duration(hours: 6));
      client.throwError = true;
      await notifier.refreshIfEligible();
      expect(client.calls, 2);
      expect(notifier.state.available?.version, '2026.12.21-01.02.02');
      await notifier.refreshIfEligible();
      expect(client.calls, 2);

      // An unusable manifest is ignored rather than clearing the reminder.
      current = current.add(const Duration(hours: 6));
      client.throwError = false;
      client.result = null;
      await notifier.refreshIfEligible();
      expect(notifier.state.available?.version, '2026.12.21-01.02.02');
    });

    test('clears the reminder once the installed version catches up', () async {
      SharedPreferences.setMockInitialValues({
        AppUpdateStore.availableKey: jsonEncode(AppUpdateManifest.tryParse(
                _manifestJson(version: '2026.12.21-01.02.00'))!
            .toJson()),
        AppUpdateStore.lastCheckKey: now.millisecondsSinceEpoch -
            const Duration(hours: 1).inMilliseconds,
      });
      final client = _FakeClient();
      final notifier = AppUpdateNotifier(
        client: client.call,
        supportedAbis: () async => ['arm64-v8a'],
        installedVersion: () async => '2026.12.21-01.02.01',
        clock: () => now,
      );
      addTearDown(notifier.dispose);

      // The cached release is older than the installed app: no reminder, and
      // no network request is needed to hide it.
      await notifier.loadCached();
      expect(notifier.state.available, isNull);
      await notifier.refreshIfEligible();
      expect(client.calls, 0);

      // An equal version clears a previously stored release as well.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppUpdateStore.availableKey,
          jsonEncode(AppUpdateManifest.tryParse(_manifestJson())!.toJson()));
      client.result = AppUpdateManifest.tryParse(
          _manifestJson(version: '2026.12.21-01.02.01'));
      await notifier.refreshIfEligible(force: true);
      expect(notifier.state.available, isNull);
      expect(prefs.getString(AppUpdateStore.availableKey), isNull);
    });

    test('does not remind when no package matches the device', () async {
      SharedPreferences.setMockInitialValues({});
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = AppUpdateNotifier(
        client: client.call,
        supportedAbis: () async => ['x86_64'],
        installedVersion: () async => '2026.12.21-01.02.01',
        clock: () => now,
      );
      addTearDown(notifier.dispose);

      await notifier.refreshIfEligible();
      expect(notifier.state.available, isNull);
      expect(notifier.state.shouldRemind(now), isFalse);
    });
  });

  group('Reminder UI (HomeReminders & MinePage)', () {
    Widget wrapApp(
      Widget child, {
      required List<Override> overrides,
      Locale locale = const Locale('zh'),
      Key? scopeKey,
    }) {
      return ProviderScope(
        key: scopeKey,
        overrides: overrides,
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: beeTheme(),
          home: Scaffold(body: child),
        ),
      );
    }

    AppUpdateNotifier updateNotifier(_FakeClient client) => AppUpdateNotifier(
          client: client.call,
          supportedAbis: () async => ['arm64-v8a'],
          installedVersion: () async => '2026.12.21-01.02.01',
          clock: () => now,
        );

    testWidgets(
        'HomeReminders shows the update banner instead of the poll banner, '
        'and hides it for 7 days on dismiss', (tester) async {
      SharedPreferences.setMockInitialValues({
        HomeReminderPolicy.budgetKey: true,
      });
      final client =
          _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson()));
      final notifier = updateNotifier(client);
      await notifier.refreshIfEligible();
      final pollNotifier = VoxPopPollNotifier(
        client: _FakePollClient([poll]),
        channel: 'apk',
        clock: () => now,
      );
      await pollNotifier.refreshIfNeeded(
          locale: const Locale('zh'), force: true);

      AppUpdateOffer? tapped;
      await tester.pumpWidget(wrapApp(
        HomeReminders(
          now: now,
          onMonthly: (_) {},
          onAnnual: (_) {},
          onBudget: () {},
          onPoll: (_) => fail('poll banner must yield to the update banner'),
          onUpdate: (offer) => tapped = offer,
        ),
        overrides: [
          appUpdateStateProvider.overrideWith((_) => notifier),
          voxPopPollStateProvider.overrideWith((_) => pollNotifier),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
      ));
      await tester.pumpAndSettle();

      final banner = find.byKey(const ValueKey('home-update-banner'));
      expect(banner, findsOneWidget);
      expect(find.text('发现新版本 2026.12.21-01.02.02'), findsOneWidget);
      expect(find.text('修复内置计算器问题'), findsOneWidget);
      expect(find.text('去更新'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-poll-banner-universal_exp')),
          findsNothing);
      // The summary is capped at one line with an ellipsis; the title is not.
      final summary = tester.widget<Text>(find.text('修复内置计算器问题'));
      expect(summary.maxLines, 1);
      expect(summary.overflow, TextOverflow.ellipsis);
      final title = tester.widget<Text>(find.text('发现新版本 2026.12.21-01.02.02'));
      expect(title.maxLines, isNull);

      await tester.tap(find.text('去更新'));
      await tester.pump();
      expect(tapped?.manifest.version, '2026.12.21-01.02.02');
      expect(
        tapped?.downloadUrl.toString(),
        '$_release/2026.12.21-01.02.02/beecount-2026.12.21-01.02.02.apk',
      );
      expect(tapped?.notes, '修复内置计算器问题');

      final closeTooltip = MaterialLocalizations.of(
        tester.element(find.byType(HomeReminders)),
      ).closeButtonTooltip;
      await tester.tap(
          find.descendant(of: banner, matching: find.byTooltip(closeTooltip)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-update-banner')), findsNothing);

      final prefs = await SharedPreferences.getInstance();
      final snooze = jsonDecode(prefs.getString(AppUpdateStore.snoozeKey)!);
      expect(snooze['version'], '2026.12.21-01.02.02');
      expect(
        DateTime.fromMillisecondsSinceEpoch(snooze['until'] as int,
            isUtc: true),
        now.add(AppUpdateStore.snoozeFor),
      );
      // Once the update banner is gone the poll banner takes its slot back.
      expect(find.byKey(const ValueKey('home-poll-banner-universal_exp')),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('update summary stays on one line on a narrow screen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        HomeReminderPolicy.budgetKey: true,
      });
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      const summary = '修复内置计算器切换运算符归零的问题，并支持按账本和时间范围导出账单，另有多项体验优化';
      final notifier = updateNotifier(_FakeClient(
        result: AppUpdateManifest.tryParse({
          ..._manifestJson(),
          'notes': summary,
        }),
      ));
      await notifier.refreshIfEligible();

      await tester.pumpWidget(wrapApp(
        HomeReminders(
          now: now,
          onMonthly: (_) {},
          onAnnual: (_) {},
          onBudget: () {},
          onUpdate: (_) {},
        ),
        overrides: [
          appUpdateStateProvider.overrideWith((_) => notifier),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
      ));
      await tester.pumpAndSettle();

      RenderParagraph paragraph(String text) =>
          tester.renderObject<RenderParagraph>(find.descendant(
              of: find.text(text), matching: find.byType(RichText)));
      int lines(RenderParagraph p, String text) => p
          .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length))
          .map((box) => box.top)
          .toSet()
          .length;
      // A long summary is ellipsized on one line instead of wrapping.
      expect(lines(paragraph(summary), summary), 1);
      expect(paragraph(summary).didExceedMaxLines, isTrue);
      // The title is not capped and keeps its full text.
      final title = paragraph('发现新版本 2026.12.21-01.02.02');
      expect(title.didExceedMaxLines, isFalse);
      expect(
          tester.widget<Text>(find.text('发现新版本 2026.12.21-01.02.02')).maxLines,
          isNull);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'HomeReminders restores a cached update before any network request',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        HomeReminderPolicy.budgetKey: true,
        AppUpdateStore.availableKey:
            jsonEncode(AppUpdateManifest.tryParse(_manifestJson())!.toJson()),
      });
      final client = _FakeClient();
      final notifier = updateNotifier(client);
      await notifier.loadCached();
      expect(client.calls, 0);

      await tester.pumpWidget(wrapApp(
        HomeReminders(
          now: now,
          onMonthly: (_) {},
          onAnnual: (_) {},
          onBudget: () {},
          onUpdate: (_) {},
        ),
        overrides: [
          appUpdateStateProvider.overrideWith((_) => notifier),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
      ));
      // HomeReminders restores its local policy one frame after mounting; the
      // cached update banner arrives in that same frame, not after a network
      // round trip.
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('home-update-banner')), findsOneWidget);
      expect(find.text('发现新版本 2026.12.21-01.02.02'), findsOneWidget);
      expect(client.calls, 0);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-update-banner')), findsOneWidget);

      // A cached release that is not newer than the installed app is dropped
      // without waiting for a network check.
      SharedPreferences.setMockInitialValues({
        HomeReminderPolicy.budgetKey: true,
        AppUpdateStore.availableKey: jsonEncode(AppUpdateManifest.tryParse(
                _manifestJson(version: '2026.12.21-01.02.00'))!
            .toJson()),
      });
      final current = updateNotifier(_FakeClient());
      await current.loadCached();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppUpdateStore.availableKey), isNull);
      await tester.pumpWidget(wrapApp(
        HomeReminders(
          now: now,
          onMonthly: (_) {},
          onAnnual: (_) {},
          onBudget: () {},
          onUpdate: (_) {},
        ),
        scopeKey: const ValueKey('home-update-current'),
        overrides: [
          appUpdateStateProvider.overrideWith((_) => current),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-update-banner')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('MinePage marks About only while an update is available',
        (tester) async {
      for (final (locale, pill) in [
        (const Locale('zh'), '新版本 2026.12.21-01.02.02'),
        (const Locale('zh', 'TW'), '新版本 2026.12.21-01.02.02'),
        (const Locale('en'), 'New 2026.12.21-01.02.02'),
      ]) {
        SharedPreferences.setMockInitialValues({});
        final notifier = updateNotifier(
            _FakeClient(result: AppUpdateManifest.tryParse(_manifestJson())));
        await notifier.refreshIfEligible();
        await notifier.snooze();

        await tester.pumpWidget(wrapApp(
          const MinePage(),
          locale: locale,
          scopeKey:
              ValueKey('mine-${locale.languageCode}-${locale.countryCode}'),
          overrides: [
            appUpdateStateProvider.overrideWith((_) => notifier),
            githubStarCountProvider.overrideWith((_) async => 100),
          ],
        ));
        await tester.pumpAndSettle();

        final marker = find.byKey(const ValueKey('mine-about-update'));
        await tester.scrollUntilVisible(marker, 150, maxScrolls: 40);
        expect(marker, findsOneWidget);
        expect(find.text(pill), findsOneWidget);
        // The reminder is snoozed, yet the quiet entry stays available.
        expect(notifier.state.shouldRemind(now), isFalse);
      }

      SharedPreferences.setMockInitialValues({});
      final none = updateNotifier(_FakeClient());
      await none.loadCached();
      await tester.pumpWidget(wrapApp(
        const MinePage(),
        scopeKey: const ValueKey('mine-no-update'),
        overrides: [
          appUpdateStateProvider.overrideWith((_) => none),
          githubStarCountProvider.overrideWith((_) async => 100),
        ],
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mine-about-update')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
