import 'package:flutter/foundation.dart';
import '../utils/app_version.dart';

/// Only the Android fork is distributed through these releases.
abstract final class ForkConfig {
  static const repository = 'mashirozx/BeeCount';
  static const github = 'https://github.com/$repository';
  static const releases = '$github/releases';
  static const latest =
      'https://api.github.com/repos/$repository/releases/latest';
  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Keep the upstream features in source, but do not expose them in the fork.
  static bool get showProductRecommendations => false;
  static bool get showProductPolls => false;

  static String apkUrl(String version) =>
      '$releases/download/$version/beecount-$version.apk';

  static String? downloadVersion(String url) {
    final segments = Uri.tryParse(url)?.pathSegments;
    if (segments == null || segments.length < 2) return null;
    final version = segments[segments.length - 2];
    return isForkVersion(version) && url == apkUrl(version) ? version : null;
  }
}
