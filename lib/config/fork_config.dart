import 'package:flutter/foundation.dart';

/// Only the Android fork is distributed through these releases.
abstract final class ForkConfig {
  static const repository = 'mashirozx/BeeCount';
  static const github = 'https://github.com/$repository';
  static const releases = '$github/releases';
  static const latest =
      'https://api.github.com/repos/$repository/releases/latest';
  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static final _timestamp = RegExp(
    r'^(\d{4})\.(\d{2})\.(\d{2})-(\d{2})\.(\d{2})\.(\d{2})$',
  );

  // The fixed-width Shanghai timestamp sorts chronologically. Reject dates
  // that DateTime would silently roll over, such as 2026.02.29.
  static bool validVersion(String value) {
    final m = _timestamp.firstMatch(value);
    if (m == null) return false;
    final parts = [for (int i = 1; i <= 6; i++) int.parse(m[i]!)];
    final [y, month, day, h, min, s] = parts;
    final date = DateTime.utc(y, month, day, h, min, s);
    return y >= 1970 &&
        listEquals(parts, [
          date.year,
          date.month,
          date.day,
          date.hour,
          date.minute,
          date.second
        ]);
  }

  static bool newer(String candidate, String installed) =>
      validVersion(candidate) &&
      validVersion(installed) &&
      candidate.compareTo(installed) > 0;

  static String apkUrl(String version) =>
      '$releases/download/$version/beecount-$version.apk';

  static String? downloadVersion(String url) {
    final segments = Uri.tryParse(url)?.pathSegments;
    if (segments == null || segments.length < 2) return null;
    final version = segments[segments.length - 2];
    return validVersion(version) && url == apkUrl(version) ? version : null;
  }
}
