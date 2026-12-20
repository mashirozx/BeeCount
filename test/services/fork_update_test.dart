import 'dart:io';
import 'package:beecount/utils/app_version.dart';

import 'package:beecount/config/fork_config.dart';
import 'package:beecount/services/update/update_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const version = '2026.09.01-12.30.00';
  test('only newer valid fork timestamps can trigger upgrades', () {
    const versions = [
      '2024.02.29-23.59.59',
      '2025.12.31-23.59.59',
      '2026.01.01-00.00.00',
      '2026.08.31-23.59.59',
      '2026.09.01-12.29.59',
      version
    ];
    for (var i = 1; i < versions.length; i++) {
      expect(isNewerForkVersion(versions[i], versions[i - 1]), isTrue);
      expect(isNewerForkVersion(versions[i - 1], versions[i]), isFalse);
    }
    for (final invalid in [
      'v4.1.1',
      '4.1.1',
      'v$version',
      '2027.02.29-00.00.00',
      '2026.10.01-24.00.00',
      '2027.1.1-00.00.00',
      '$version-beta.1'
    ]) {
      expect(isNewerForkVersion(invalid, version), isFalse);
      expect(isNewerForkVersion(version, invalid), isFalse);
    }
    expect(isNewerForkVersion(version, version), isFalse);
  });

  test('cache and downloader use the same exact release asset', () {
    final url = ForkConfig.apkUrl(version);
    expect(ForkConfig.downloadVersion(url), version);
    for (final invalid in [
      '$url.sha256',
      url.replaceFirst('mashirozx', 'TNT-Likely'),
      url.replaceFirst(version, '2026.09.02-12.30.00'),
      url.replaceFirst('.apk', '-universal.apk')
    ]) {
      expect(ForkConfig.downloadVersion(invalid), isNull);
    }
  });

  test('changed APK bytes fail the release digest check', () async {
    final dir = await Directory.systemTemp.createTemp('beecount-apk');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/sample.apk').writeAsString('abc');
    const digest =
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
    expect(await UpdateCache.matchesDigest(file, digest), isTrue);
    await file.writeAsString('abcd');
    expect(await UpdateCache.matchesDigest(file, digest), isFalse);
  });
}
