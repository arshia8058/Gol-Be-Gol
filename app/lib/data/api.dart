import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/format.dart';
import 'models.dart';

/// Backend base URL. The GOAL API key lives only on the Worker, never here.
const apiBase = 'https://golbegol-api.hsdoebc.workers.dev';

class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status});
  final String code;
  final String message;
  final int? status;
  bool get isNotFound => status == 404 || code == 'not_found';
  @override
  String toString() => 'ApiException($code): $message';
}

/// Thin client for the normalized backend. Every call has a timeout and one
/// automatic retry on transient failures (weak-internet friendly).
class Api {
  Api({http.Client? client, this.base = apiBase, DateTime Function()? now})
    : _client = client ?? http.Client(),
      _now = now ?? DateTime.now;

  final http.Client _client;
  final String base;
  final DateTime Function() _now;

  // In-memory cache for advanced match data, keyed by date+teams+status so
  // a status change (live -> finished) refetches. In-flight requests are
  // shared so the four advanced tabs trigger one network call.
  final Map<String, ({AdvancedMatch data, DateTime at})> _advancedCache = {};
  final Map<String, Future<AdvancedMatch>> _advancedInFlight = {};

  static const _timeout = Duration(seconds: 15);

  Future<Map<String, dynamic>> _get(String path, {bool retry = true}) async {
    final uri = Uri.parse('$base$path');
    try {
      final res = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);
      return _decode(res);
    } on ApiException {
      rethrow;
    } catch (e) {
      if (retry) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        return _get(path, retry: false);
      }
      throw ApiException('network', '$e');
    }
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      body = decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    } catch (_) {
      throw ApiException(
        'bad_json',
        'Invalid response',
        status: res.statusCode,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || body['error'] is Map) {
      final err = body['error'] is Map
          ? Map<String, dynamic>.from(body['error'] as Map)
          : const <String, dynamic>{};
      throw ApiException(
        '${err['code'] ?? 'http_${res.statusCode}'}',
        '${err['message'] ?? 'Request failed'}',
        status: res.statusCode,
      );
    }
    return body;
  }

  Future<bool> health() async {
    final j = await _get('/v1/health', retry: false);
    return j['ok'] == true;
  }

  /// Fixtures for a calendar date (yyyy-MM-dd), grouped by league.
  Future<List<LeagueGroup>> fixtures(DateTime date) async {
    final j = await _get('/v1/fixtures?date=${dateKey(date)}');
    return [
      for (final g in (j['leagues'] as List? ?? const []))
        if (g is Map) LeagueGroup.fromJson(Map<String, dynamic>.from(g)),
    ];
  }

  Future<List<Match>> live() async {
    final j = await _get('/v1/live');
    return [
      for (final m in (j['matches'] as List? ?? const []))
        if (m is Map) Match.fromJson(Map<String, dynamic>.from(m)),
    ];
  }

  Future<List<LeagueRef>> leagues() async {
    final j = await _get('/v1/leagues');
    return [
      for (final l in (j['leagues'] as List? ?? const []))
        if (l is Map) LeagueRef.fromJson(Map<String, dynamic>.from(l)),
    ];
  }

  Future<List<StandingRow>> standings(String leagueId) async {
    final j = await _get(
      '/v1/standings?leagueId=${Uri.encodeQueryComponent(leagueId)}',
    );
    return [
      for (final r in (j['rows'] as List? ?? const []))
        if (r is Map) StandingRow.fromJson(Map<String, dynamic>.from(r)),
    ];
  }

  Future<MatchDetail> match(String id) async {
    final j = await _get('/v1/match?id=${Uri.encodeQueryComponent(id)}');
    return MatchDetail.fromJson(j);
  }

  Future<SearchResults> search(String q) async {
    final j = await _get('/v1/search?q=${Uri.encodeQueryComponent(q)}');
    return SearchResults.fromJson(j);
  }

  /// Newer endpoint; callers fall back to standings/fixtures on 404.
  Future<LeagueDetail> league(String id) async {
    final j = await _get('/v1/league?id=${Uri.encodeQueryComponent(id)}');
    return LeagueDetail.fromJson(j);
  }

  /// Newer endpoint; callers show a graceful empty state on 404.
  Future<TeamDetail> team(String id) async {
    final j = await _get('/v1/team?id=${Uri.encodeQueryComponent(id)}');
    return TeamDetail.fromJson(j);
  }

  /// Player detail (v2 endpoint; statistics may be null).
  Future<PlayerDetail> player(String id) async {
    final j = await _get('/v1/player?id=${Uri.encodeQueryComponent(id)}');
    return PlayerDetail.fromJson(j);
  }

  /// News feed; [topic] e.g. 'transfers'. Source is attributed by backend.
  Future<NewsFeed> news({String? topic}) async {
    final q = topic == null || topic.isEmpty
        ? ''
        : '?topic=${Uri.encodeQueryComponent(topic)}';
    final j = await _get('/v1/news$q');
    return NewsFeed.fromJson(j);
  }

  /// Fantasy player pool for a league (virtual prices).
  Future<FantasyPool> fantasyPool(String leagueId) async {
    final j = await _get(
      '/v1/fantasy/pool?leagueId=${Uri.encodeQueryComponent(leagueId)}',
    );
    return FantasyPool.fromJson(j);
  }

  /// Advanced match data (shot map / momentum / ratings / heatmap) from
  /// BSD + PitchAPI via the backend. Matched by kickoff date (UTC) and the
  /// English team names. Cached in memory: live 60s, finished long (but
  /// only 20 min while the post-match heatmap is still missing, since it
  /// can appear hours after full time), scheduled 5 min. [force] bypasses
  /// the cache (pull-to-refresh / retry). Display-only data: it must never
  /// feed fantasy scoring.
  Future<AdvancedMatch> matchAdvanced({
    required DateTime? kickoffUtc,
    required String homeName,
    required String awayName,
    required MatchStatus status,
    bool force = false,
  }) {
    final date = dateKey((kickoffUtc ?? _now()).toUtc());
    final key =
        '$date|${homeName.toLowerCase()}|'
        '${awayName.toLowerCase()}|${status.name}';
    if (!force) {
      final hit = _advancedCache[key];
      if (hit != null &&
          _now().difference(hit.at) < _advancedTtl(status, hit.data)) {
        return Future.value(hit.data);
      }
      final pending = _advancedInFlight[key];
      if (pending != null) return pending;
    }
    final future = () async {
      final j = await _get(
        '/v1/match/advanced?date=$date'
        '&home=${Uri.encodeQueryComponent(homeName)}'
        '&away=${Uri.encodeQueryComponent(awayName)}'
        '&status=${status.name}',
      );
      final data = AdvancedMatch.fromJson(j);
      _advancedCache[key] = (data: data, at: _now());
      return data;
    }();
    _advancedInFlight[key] = future;
    return future.whenComplete(() {
      if (identical(_advancedInFlight[key], future)) {
        _advancedInFlight.remove(key);
      }
    });
  }

  Duration _advancedTtl(MatchStatus status, AdvancedMatch data) =>
      switch (status) {
        MatchStatus.live || MatchStatus.halftime => const Duration(seconds: 60),
        MatchStatus.finished =>
          data.heatmap == null
              ? const Duration(minutes: 20)
              : const Duration(hours: 6),
        MatchStatus.scheduled => const Duration(minutes: 5),
        _ => const Duration(minutes: 2),
      };

  /// Drops cached advanced data (tests / manual refresh paths).
  void clearAdvancedCache() {
    _advancedCache.clear();
    _advancedInFlight.clear();
  }

  /// Short-lived token for the optional live WebSocket.
  Future<({String token, int expiresIn})> wsToken() async {
    final uri = Uri.parse('$base/v1/ws-token');
    final res = await _client
        .post(uri, headers: {'Accept': 'application/json'})
        .timeout(_timeout);
    final j = _decode(res);
    return (
      token: '${j['token'] ?? ''}',
      expiresIn: (j['expiresIn'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Shared instance used by the UI.
final api = Api();
