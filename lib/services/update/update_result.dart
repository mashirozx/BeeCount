/// 更新结果相关的类和枚举
class UpdateResult {
  final bool hasUpdate;
  final bool success;
  final String? message;
  final String? filePath;
  final String? version;
  final String? downloadUrl;
  final String? apkSha256;
  final String? releaseNotes;
  final UpdateResultType? type;

  UpdateResult({
    this.hasUpdate = false,
    this.success = false,
    this.message,
    this.filePath,
    this.version,
    this.downloadUrl,
    this.apkSha256,
    this.releaseNotes,
    this.type,
  });

  factory UpdateResult.downloadSuccess(String filePath) => UpdateResult(
        success: true,
        filePath: filePath,
        type: UpdateResultType.downloadSuccess,
      );

  factory UpdateResult.alreadyLatest(String version) => UpdateResult(
        success: true,
        message: '__UPDATE_ALREADY_LATEST__:$version',
        type: UpdateResultType.alreadyLatest,
      );

  factory UpdateResult.userCancelled() => UpdateResult(
        success: false,
        message: '__UPDATE_USER_CANCELLED__',
        type: UpdateResultType.userCancelled,
      );

  factory UpdateResult.permissionDenied() => UpdateResult(
        success: false,
        message: '__UPDATE_PERMISSION_DENIED__',
        type: UpdateResultType.permissionDenied,
      );

  factory UpdateResult.downloadFailed(String error) => UpdateResult(
        success: false,
        message: '__UPDATE_DOWNLOAD_FAILED__:$error',
        type: UpdateResultType.downloadFailed,
      );

  factory UpdateResult.installFailed(String error) => UpdateResult(
        success: false,
        message: '__UPDATE_INSTALL_FAILED__:$error',
        type: UpdateResultType.installFailed,
      );

  factory UpdateResult.checkFailed(String error) => UpdateResult(
        success: false,
        message: '__UPDATE_CHECK_FAILED__:$error',
        type: UpdateResultType.checkFailed,
      );
}

enum UpdateResultType {
  downloadSuccess,
  alreadyLatest,
  userCancelled,
  permissionDenied,
  downloadFailed,
  installFailed,
  checkFailed,
}

/// 应用信息类
class AppInfo {
  final String version;
  final String buildNumber;
  final String? commit;
  final String? buildTime;

  const AppInfo(this.version, this.buildNumber, {this.commit, this.buildTime});
}