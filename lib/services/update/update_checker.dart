import '../../config/fork_config.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../github/github_token_store.dart';
import '../system/logger_service.dart';
import 'update_result.dart';

/// 更新检查管理类
class UpdateChecker {
  UpdateChecker._();

  static final Dio _dio = Dio();
  static const String latestReleaseApiUrl = ForkConfig.latest;

  /// 清理 release notes，移除 commit hash 和链接
  static String _cleanReleaseNotes(String body) {
    if (body.isEmpty) return body;

    logger.info('UpdateChecker', '====== 原始 release notes ======');
    logger.info('UpdateChecker', body);
    logger.info('UpdateChecker', '====== 开始清理 ======');

    final lines = body.split('\n');
    final cleanedLines = <String>[];

    for (var line in lines) {
      logger.info('UpdateChecker', '处理行: "$line"');

      // 跳过包含 "Full Changelog" 的行
      if (line.contains('Full Changelog')) {
        logger.info('UpdateChecker', '  -> 跳过: 包含 Full Changelog');
        continue;
      }

      // 移除 commit hash 和链接部分：匹配 ([hash](url)) 格式
      // 使用正则表达式匹配 ([任意字符](任意字符)) 的模式
      final regex =
          RegExp(r'\s*\(\[[a-f0-9]{7}\]\(https://github\.com/[^\)]+\)\)');
      if (regex.hasMatch(line)) {
        line = line.replaceAll(regex, '');
        logger.info('UpdateChecker', '  -> 移除 commit 链接后: "$line"');
      }

      // 跳过空行
      if (line.trim().isEmpty) {
        logger.info('UpdateChecker', '  -> 跳过: 空行');
        continue;
      }

      logger.info('UpdateChecker', '  -> 保留');
      cleanedLines.add(line);
    }

    final result = cleanedLines.join('\n').trim();
    logger.info('UpdateChecker', '====== 清理后的 release notes ======');
    logger.info('UpdateChecker', result);
    logger.info('UpdateChecker', '====== 清理完成 ======');

    return result;
  }

  /// 生成随机User-Agent，避免被GitHub限制
  static String _generateRandomUserAgent() {
    final userAgents = [
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36',
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36',
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.0.0 Safari/537.36',
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15',
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/119.0',
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:109.0) Gecko/20100101 Firefox/119.0',
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36 Edg/119.0.0.0',
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36',
      'Mozilla/5.0 (X11; Ubuntu; Linux x86_64; rv:109.0) Gecko/20100101 Firefox/119.0',
    ];

    // 使用时间戳作为随机种子，确保每次调用都可能不同
    final random = (DateTime.now().millisecondsSinceEpoch % userAgents.length);
    final selectedUA = userAgents[random];

    logger.info(
        'UpdateChecker', '使用User-Agent: ${selectedUA.substring(0, 50)}...');
    return selectedUA;
  }

  /// 检查更新信息
  static Future<UpdateResult> checkUpdate({
    Dio? dio,
    String? tokenOverride,
    Future<String> Function()? currentVersionOverride,
  }) async {
    try {
      // 获取当前版本信息
      final currentVersion = currentVersionOverride != null
          ? _normalizeVersion(await currentVersionOverride())
          : _normalizeVersion((await _getAppInfo()).version);

      logger.info('UpdateChecker', '当前版本: $currentVersion');

      final client = dio ?? _dio;
      if (dio == null) {
        // 配置Dio超时
        client.options.connectTimeout = const Duration(seconds: 30);
        client.options.receiveTimeout = const Duration(minutes: 2);
        client.options.sendTimeout = const Duration(minutes: 2);
      }

      // 读取本机保存的 GitHub Token（失效标记为 true 时直接走匿名，不浪费一次 401）
      String? activeToken = tokenOverride?.trim();
      if (activeToken == null) {
        final markedInvalid = await GitHubTokenStore.isTokenMarkedInvalid();
        if (!markedInvalid) {
          activeToken = await GitHubTokenStore.getToken();
        }
      }
      if (activeToken != null && activeToken.isEmpty) {
        activeToken = null;
      }

      // 获取最新 release 信息 - 添加重试机制与 401 降级、403/429 限流识别
      logger.info('UpdateChecker',
          '开始请求GitHub API (${activeToken != null ? "已配置Token" : "匿名"})...');
      Response? resp;
      int attempts = 0;
      const maxAttempts = 3;
      bool retriedAfterUnauthorized = false;

      while (attempts < maxAttempts) {
        attempts++;
        try {
          logger.info('UpdateChecker', '尝试第$attempts次请求GitHub API...');
          final headers = GitHubTokenStore.buildHeaders(
            token: activeToken,
            userAgent: _generateRandomUserAgent(),
          );
          resp = await client.get(
            latestReleaseApiUrl,
            options: Options(
              headers: headers,
              validateStatus: (status) => status != null && status < 500,
            ),
          );

          final rateLimit =
              GitHubTokenStore.parseRateLimitHeaders(resp.headers.map);
          if (rateLimit != null && activeToken != null) {
            unawaited(GitHubTokenStore.updateCachedRateLimit(rateLimit));
          }

          if (resp.statusCode == 200) {
            logger.info('UpdateChecker', 'GitHub API请求成功');
            break;
          }

          // Token 失效（HTTP 401）：标记失效并立刻降级为匿名重试一次
          if (resp.statusCode == 401 &&
              activeToken != null &&
              !retriedAfterUnauthorized) {
            logger.warning(
                'UpdateChecker', 'GitHub Token 已失效 (HTTP 401)，自动降级为匿名检查');
            await GitHubTokenStore.markTokenInvalid(true);
            activeToken = null;
            retriedAfterUnauthorized = true;
            attempts--; // 不消耗正常重试次数
            continue;
          }

          // 命中速率限制（403 remaining==0 或 429）：立刻返回限流提示，不再无意义重试
          if (_isRateLimitedResponse(resp)) {
            logger.warning('UpdateChecker',
                'GitHub API 触发速率限制 (HTTP ${resp.statusCode})');
            return _checkPublicRelease(client, currentVersion);
          }

          logger.warning(
              'UpdateChecker', '第$attempts次请求返回错误状态码: ${resp.statusCode}');
          if (attempts == maxAttempts) {
            break;
          }
          await Future.delayed(const Duration(seconds: 1));
        } on DioException catch (e) {
          final status = e.response?.statusCode;
          if (status == 401 &&
              activeToken != null &&
              !retriedAfterUnauthorized) {
            logger.warning(
                'UpdateChecker', 'GitHub Token 鉴权失败 (401)，降级为匿名检查');
            await GitHubTokenStore.markTokenInvalid(true);
            activeToken = null;
            retriedAfterUnauthorized = true;
            attempts--;
            continue;
          }
          if (e.response != null && _isRateLimitedResponse(e.response!)) {
            return _checkPublicRelease(client, currentVersion);
          }
          logger.error('UpdateChecker', '第$attempts次请求失败', e);
          if (attempts == maxAttempts) {
            rethrow;
          }
          await Future.delayed(const Duration(seconds: 1));
        } catch (e) {
          logger.error('UpdateChecker', '第$attempts次请求失败', e);
          if (attempts == maxAttempts) {
            rethrow;
          }
          await Future.delayed(const Duration(seconds: 1));
        }
      }

      logger.info('UpdateChecker', 'GitHub API响应状态码: ${resp?.statusCode}');
      if (resp != null && resp.statusCode == 200) {
        final data = resp.data;
        final latestVersion = data['tag_name'] as String;
        if (ForkConfig.newer(latestVersion, currentVersion)) {
          final apkUrl = ForkConfig.apkUrl(latestVersion);
          for (final asset in (data['assets'] as List).whereType<Map>()) {
            if (asset['name'] != 'beecount-$latestVersion.apk' ||
                asset['browser_download_url'] != apkUrl) {
              continue;
            }
            // GitHub supplies the digest independently of the download mirror.
            final digest = asset['digest'];
            if (digest is! String ||
                !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)) {
              continue;
            }
            return UpdateResult(
              hasUpdate: true,
              version: latestVersion,
              downloadUrl: apkUrl,
              apkSha256: digest.substring(7),
              releaseNotes: _cleanReleaseNotes(data['body'] ?? ''),
            );
          }
          return UpdateResult(message: '__UPDATE_NO_APK_FOUND__');
        }
        return UpdateResult(message: '__UPDATE_ALREADY_LATEST_SIMPLE__');
      } else {
        final statusCode = resp?.statusCode ?? 'unknown';
        final responseData = resp?.data ?? 'no response';
        logger.error('UpdateChecker',
            'GitHub API请求失败: HTTP $statusCode, 响应: $responseData');
        return UpdateResult(
          hasUpdate: false,
          message: '__UPDATE_CHECK_HTTP_FAILED__:$statusCode',
        );
      }
    } catch (e) {
      logger.error('UpdateChecker', '检查更新异常', e);
      return UpdateResult(
        hasUpdate: false,
        message: '__UPDATE_CHECK_EXCEPTION__:$e',
      );
    }
  }

  /// Public GitHub Releases remain available when the API quota is exhausted.
  /// Never forward API credentials or follow an arbitrary tag redirect.
  static Future<UpdateResult> _checkPublicRelease(
      Dio client, String installed) async {
    final limited = UpdateResult(message: '__UPDATE_CHECK_RATE_LIMITED__');
    try {
      const prefix = '${ForkConfig.releases}/tag/';
      final response = await client.get<String>(
        '${ForkConfig.releases}/latest',
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (code) => code == 302,
        ),
      );
      final location = response.headers.value('location');
      if (location == null || !location.startsWith(prefix)) return limited;
      final version = location.substring(prefix.length);
      if (!ForkConfig.validVersion(version)) return limited;
      if (!ForkConfig.newer(version, installed)) {
        return UpdateResult(message: '__UPDATE_ALREADY_LATEST_SIMPLE__');
      }
      final url = ForkConfig.apkUrl(version);
      final checksum = await client.get<String>('$url.sha256',
          options: Options(responseType: ResponseType.plain));
      final fields = checksum.data?.trim().split(RegExp(r'\s+'));
      if (fields == null || fields.length != 2 ||
          fields.last != 'beecount-$version.apk' ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(fields.first)) {
        return limited;
      }
      return UpdateResult(
        hasUpdate: true,
        version: version,
        downloadUrl: url,
        apkSha256: fields.first,
      );
    } on Exception {
      return limited;
    }
  }

  static bool _isRateLimitedResponse(Response resp) {
    final code = resp.statusCode;
    if (code == 429) return true;
    if (code != 403) return false;
    final rl = GitHubTokenStore.parseRateLimitHeaders(resp.headers.map);
    if (rl != null && rl.remaining == 0) return true;
    final body = resp.data?.toString().toLowerCase() ?? '';
    return body.contains('rate limit');
  }

  // 辅助方法
  static Future<AppInfo> _getAppInfo() async {
    final p = await PackageInfo.fromPlatform();
    final commit = const String.fromEnvironment('GIT_COMMIT');
    final buildTime = const String.fromEnvironment('BUILD_TIME');
    final ciVersion = const String.fromEnvironment('CI_VERSION');

    final version = ciVersion.isNotEmpty ? ciVersion : 'dev-${p.version}';

    return AppInfo(version, p.buildNumber,
        commit: commit.isEmpty ? null : commit,
        buildTime: buildTime.isEmpty ? null : buildTime);
  }

  static String _normalizeVersion(String version) {
    String normalized = version;
    if (normalized.startsWith('v')) {
      normalized = normalized.substring(1);
    }
    if (normalized.startsWith('dev-')) {
      normalized = normalized.substring(4);
    }
    return normalized;
  }

  /// SemVer precedence, with the existing v/dev- prefixes and short numeric
  /// legacy versions retained. Invalid names never become update candidates.
  @visibleForTesting
  static int? compareVersionNames(String candidate, String installed) {
    ({List<int> core, List<String> pre})? parse(String raw) {
      final match =
          RegExp(r'^(0|[1-9][0-9]*)(?:\.(0|[1-9][0-9]*))?(?:\.(0|[1-9][0-9]*))?'
                  r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
                  r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$')
              .firstMatch(_normalizeVersion(raw));
      if (match == null) return null;
      final core = [for (var i = 1; i <= 3; i++) int.tryParse(match[i] ?? '0')];
      if (core.contains(null)) return null;
      final pre = match[4]?.split('.') ?? <String>[];
      for (final id in pre) {
        if (RegExp(r'^[0-9]+$').hasMatch(id) &&
            id.length > 1 &&
            id.startsWith('0')) {
          return null;
        }
      }
      return (core: core.cast<int>(), pre: pre);
    }

    final left = parse(candidate), right = parse(installed);
    if (left == null || right == null) return null;
    for (var i = 0; i < 3; i++) {
      final order = left.core[i].compareTo(right.core[i]);
      if (order != 0) return order;
    }
    if (left.pre.isEmpty || right.pre.isEmpty) {
      return left.pre.isEmpty == right.pre.isEmpty
          ? 0
          : left.pre.isEmpty
              ? 1
              : -1;
    }
    for (var i = 0; i < left.pre.length && i < right.pre.length; i++) {
      final a = left.pre[i], b = right.pre[i];
      final aNumeric = RegExp(r'^[0-9]+$').hasMatch(a);
      final bNumeric = RegExp(r'^[0-9]+$').hasMatch(b);
      final order = aNumeric && bNumeric
          ? a.length == b.length
              ? a.compareTo(b)
              : a.length.compareTo(b.length)
          : aNumeric != bNumeric
              ? aNumeric
                  ? -1
                  : 1
              : a.compareTo(b);
      if (order != 0) return order;
    }
    return left.pre.length.compareTo(right.pre.length);
  }
}
