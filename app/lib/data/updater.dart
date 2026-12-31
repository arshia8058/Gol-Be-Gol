import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store.dart';

/// In-app updater: checks the project's GitHub Releases (including
/// prereleases), downloads the APK with progress, verifies its SHA-256
/// against the published `.sha256` asset, then hands it to the Android
/// package installer via a small platform channel (FileProvider).
///
/// Note: v1.0.0 installs have no updater, so those users install v2 once
/// manually; from v2 on, updates happen in-app.
const _releasesUrl =
    'https://api.github.com/repos/arshia8058/Gol-Be-Gol/releases?per_page=15';

class AppRelease {
  const AppRelease({
    required this.version,
    required this.tag,
    required this.name,
    required this.notes,
    required this.apkUrl,
    required this.apkName,
    this.sha256Url,
    this.sizeBytes,
  });
  final String version; // e.g. 2.0.0
  final String tag; // e.g. v2.0.0-test
  final String name;
  final String notes;
  final String apkUrl;
  final String apkName;
  final String? sha256Url;
  final int? sizeBytes;
}

/// Parses a version tag like `v2.0.0-test`, `2.0.0+2` into [2,0,0].
List<int>? parseSemver(String raw) {
  final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(raw);
  if (match == null) return null;
  return [
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  ];
}

/// -1 / 0 / 1 comparing two semver strings (unparseable sorts lowest).
int compareSemver(String a, String b) {
  final pa = parseSemver(a);
  final pb = parseSemver(b);
  if (pa == null && pb == null) return 0;
  if (pa == null) return -1;
  if (pb == null) return 1;
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
  }
  return 0;
}

bool isNewerVersion(String candidate, String current) =>
    compareSemver(candidate, current) > 0;

/// Picks the newest release (by semver) that carries an `.apk` asset from
/// a GitHub Releases API payload. Pure and unit-testable.
AppRelease? pickLatestRelease(List<dynamic> releasesJson) {
  AppRelease? best;
  for (final entry in releasesJson) {
    if (entry is! Map) continue;
    if (entry['draft'] == true) continue;
    final tag = '${entry['tag_name'] ?? ''}';
    final version = parseSemver(tag);
    if (version == null) continue;
    final assets = entry['assets'];
    if (assets is! List) continue;
    Map? apk;
    Map? sha;
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = '${asset['name'] ?? ''}';
      if (name.endsWith('.apk')) apk = asset;
      if (name.endsWith('.apk.sha256') || name.endsWith('.sha256')) {
        sha = asset;
      }
    }
    if (apk == null) continue;
    final candidate = AppRelease(
      version: version.join('.'),
      tag: tag,
      name: '${entry['name'] ?? tag}',
      notes: '${entry['body'] ?? ''}'.trim(),
      apkUrl: '${apk['browser_download_url'] ?? ''}',
      apkName: '${apk['name'] ?? 'gol-be-gol.apk'}',
      sha256Url: sha == null ? null : '${sha['browser_download_url'] ?? ''}',
      sizeBytes: (apk['size'] as num?)?.toInt(),
    );
    if (candidate.apkUrl.isEmpty) continue;
    if (best == null || compareSemver(candidate.version, best.version) > 0) {
      best = candidate;
    }
  }
  return best;
}

/// Extracts the hex digest from a `sha256sum` file body.
String? parseSha256File(String body) {
  final match = RegExp(r'\b([0-9a-fA-F]{64})\b').firstMatch(body);
  return match?.group(1)?.toLowerCase();
}

enum UpdateState {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  failed,
}

class Updater {
  Updater({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _channel = MethodChannel('gol_be_gol/installer');

  Future<String> currentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '0.0.0';
    }
  }

  /// Returns the newest release when it is newer than the installed
  /// version, null when up to date. Throws on network/parse failure.
  Future<AppRelease?> check() async {
    final res = await _client
        .get(
          Uri.parse(_releasesUrl),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw HttpException('GitHub releases: HTTP ${res.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! List) throw const FormatException('Bad releases payload');
    final latest = pickLatestRelease(decoded);
    if (latest == null) return null;
    final current = await currentVersion();
    return isNewerVersion(latest.version, current) ? latest : null;
  }

  /// Throttled launch check: at most once per [interval]. Returns a newer
  /// release or null; never throws.
  Future<AppRelease?> checkOnLaunch({
    Duration interval = const Duration(hours: 12),
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(PrefKeys.autoUpdateCheck) ?? true)) return null;
      final last = prefs.getInt(PrefKeys.lastUpdateCheck) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < interval.inMilliseconds) return null;
      await prefs.setInt(PrefKeys.lastUpdateCheck, now);
      return await check();
    } catch (_) {
      return null;
    }
  }

  /// Downloads [release]'s APK to the app documents dir, reporting
  /// progress 0..1 via [onProgress]. Supports cancellation through
  /// [cancelToken]. Verifies SHA-256 when the release publishes one;
  /// throws [UpdateVerifyException] on mismatch and deletes the file.
  Future<File> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelToken,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${release.apkName}');
    final request = http.Request('GET', Uri.parse(release.apkUrl));
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('Download: HTTP ${response.statusCode}');
    }
    final total = response.contentLength ?? release.sizeBytes ?? 0;
    var received = 0;
    final sink = file.openWrite();
    var cancelled = false;
    final sub = response.stream.listen(
      (chunk) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0) onProgress((received / total).clamp(0, 1));
      },
      onError: (Object e) {},
      cancelOnError: true,
    );
    unawaited(
      cancelToken.then((_) async {
        cancelled = true;
        await sub.cancel();
      }),
    );
    try {
      await sub.asFuture<void>();
    } finally {
      await sink.flush();
      await sink.close();
    }
    if (cancelled) {
      if (await file.exists()) await file.delete();
      throw const UpdateCancelledException();
    }
    if (total > 0 && received < total) {
      if (await file.exists()) await file.delete();
      throw const HttpException('Download incomplete');
    }

    final shaUrl = release.sha256Url;
    if (shaUrl != null && shaUrl.isNotEmpty) {
      final shaRes = await _client
          .get(Uri.parse(shaUrl))
          .timeout(const Duration(seconds: 20));
      final expected = parseSha256File(utf8.decode(shaRes.bodyBytes));
      if (expected != null) {
        final digest = await sha256.bind(file.openRead()).first;
        if (digest.toString().toLowerCase() != expected) {
          await file.delete();
          throw const UpdateVerifyException();
        }
      }
    }
    return file;
  }

  /// Hands the APK to the Android installer. Returns false when the user
  /// must first allow installs from this app (system settings opened).
  Future<bool> install(File apk) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {
        'path': apk.path,
      });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

class UpdateVerifyException implements Exception {
  const UpdateVerifyException();
  @override
  String toString() => 'SHA-256 verification failed';
}

class UpdateCancelledException implements Exception {
  const UpdateCancelledException();
  @override
  String toString() => 'Download cancelled';
}

/// Shared instance.
final updater = Updater();
