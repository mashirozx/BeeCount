import '../../config/fork_config.dart';
import '../../utils/app_version.dart';
import 'update_result.dart';

/// A Fork release always has one ARM64 APK. Reconstruct its URL locally rather
/// than persisting or trusting arbitrary links from a previous installation.
class AppUpdateManifest {
  const AppUpdateManifest._(this.version, this.apkSha256, this.notes);

  final String version;
  final String apkSha256;
  final String? notes;

  Uri? apkFor(List<String> supportedAbis) => supportedAbis.contains('arm64-v8a')
      ? Uri.parse(ForkConfig.apkUrl(version))
      : null;

  /// The workflow writes a Markdown heading, a list of commit titles and build
  /// metadata. Only the first change belongs on the banner, not the heading.
  String? get summary {
    for (final raw in (notes ?? '').split('\n')) {
      final line = raw.trim();
      if (line.startsWith('## 构建信息')) break;
      if (line.isEmpty || line.startsWith('#')) continue;
      return line.replaceFirst(RegExp(r'^[-*]\s+'), '');
    }
    return null;
  }

  static AppUpdateManifest? fromRelease(UpdateResult result) {
    if (!result.hasUpdate ||
        result.version == null ||
        result.downloadUrl != ForkConfig.apkUrl(result.version!)) {
      return null;
    }
    return tryParse({
      'version': result.version,
      'sha256': result.apkSha256,
      'notes': result.releaseNotes
    });
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'sha256': apkSha256,
        'notes': notes,
      };

  static AppUpdateManifest? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final version = raw['version'],
        digest = raw['sha256'],
        notes = raw['notes'];
    if (version is! String ||
        !isForkVersion(version) ||
        digest is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest) ||
        (notes != null && notes is! String)) {
      return null;
    }
    return AppUpdateManifest._(version, digest, notes as String?);
  }
}
