import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import '../core/nav.dart';
import '../ui/match_page.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/strings.dart';
import 'api.dart';
import 'models.dart';
import 'store.dart';
import 'widget_sync.dart';

/// Local notifications + honest background polling.
///
/// There is no push server for goals yet, so notifications work by periodic
/// background checks (WorkManager, minimum ~15 minutes on Android) that poll
/// the backend for the matches the user marked, compare score/status with
/// the last snapshot, and post a local notification on change. FCM topic
/// subscription is wired separately (see fcm.dart) for when Firebase is set
/// up; until then this polling is the mechanism, and the UI says so.
class Notifier {
  Notifier._();
  static final instance = Notifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (response) =>
            _openFromPayload(response.payload),
      );
      _ready = true;
      // Cold start from a notification tap.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _openFromPayload(launch!.notificationResponse?.payload);
      }
    } catch (e) {
      debugPrint('Notifier init failed: $e');
    }
  }

  /// Payload is the match JSON; opens the match page via the global
  /// navigator (retrying briefly on cold start until it is mounted).
  void _openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    Match match;
    try {
      match = Match.fromJson(
        Map<String, dynamic>.from(jsonDecode(payload) as Map),
      );
    } catch (_) {
      return;
    }
    if (match.id.isEmpty) return;
    void push(int attempt) {
      final navigator = navigatorKey.currentState;
      if (navigator != null) {
        navigator.push(
          MaterialPageRoute(builder: (_) => MatchPage(match: match)),
        );
      } else if (attempt < 20) {
        Future<void>.delayed(
          const Duration(milliseconds: 300),
          () => push(attempt + 1),
        );
      }
    }

    push(0);
  }

  Future<bool> requestPermission() async {
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await init();
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'gol_be_gol_matches',
            'گل‌به‌گل — بازی‌ها',
            channelDescription: 'Goal, kick-off, full-time and red-card alerts',
            importance: Importance.high,
            priority: Priority.high,
            color: Color(0xFF00E65C),
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('Notifier show failed: $e');
    }
  }
}

const backgroundTaskName = 'golBeGolMatchCheck';
const _uniqueName = 'gol-be-gol-match-check';

/// Registers (or cancels) the periodic background check.
Future<void> syncBackgroundWork({required bool enabled}) async {
  try {
    if (enabled) {
      await Workmanager().registerPeriodicTask(
        _uniqueName,
        backgroundTaskName,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else {
      await Workmanager().cancelByUniqueName(_uniqueName);
    }
  } catch (e) {
    debugPrint('WorkManager sync failed: $e');
  }
}

/// WorkManager entry point. Must stay top-level with the pragma.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await runBackgroundCheck();
    } catch (e) {
      debugPrint('Background check failed: $e');
    }
    return true;
  });
}

String _snapshot(Match m, {int redCards = 0}) =>
    '${m.homeScore ?? -1}-${m.awayScore ?? -1}-${m.status.name}-$redCards';

/// One polling pass: fetch marked matches, diff against snapshots, notify,
/// and refresh the home-screen widget. Also called from the foreground after
/// a manual refresh so state stays consistent.
Future<void> runBackgroundCheck() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final enabled = prefs.getBool(PrefKeys.notifEnabled) ?? true;
  final lang = prefs.getString(PrefKeys.lang) ?? 'fa';
  final s = S.of(lang);
  final fa = lang == 'fa';

  final raw = prefs.getString(PrefKeys.notifyMatches);
  final marked = <Match>[];
  if (raw != null && raw.isNotEmpty) {
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        marked.addAll([
          for (final e in list)
            if (e is Map) Match.fromJson(Map<String, dynamic>.from(e)),
        ]);
      }
    } catch (_) {}
  }

  Map<String, String> snapshots = {};
  try {
    final rawSnap = prefs.getString(PrefKeys.matchSnapshots);
    if (rawSnap != null) {
      snapshots = {
        for (final e in (jsonDecode(rawSnap) as Map).entries)
          '${e.key}': '${e.value}',
      };
    }
  } catch (_) {}

  // Live list covers most marked matches in one small request; fall back to
  // per-match detail for the rest (e.g. just finished).
  final fresh = <String, Match>{};
  try {
    for (final m in await api.live()) {
      fresh[m.id] = m;
    }
  } catch (_) {}
  // Match details for live marked matches: needed for red-card diffing.
  final redCards = <String, int>{};
  final redCardOn = prefs.getBool(PrefKeys.notifRedCard) ?? true;
  if (enabled && redCardOn) {
    for (final m in marked) {
      final live = fresh[m.id];
      if (live == null || !live.isLive) continue;
      try {
        final detail = await api.match(m.id);
        redCards[m.id] = detail.events.where((e) => e.isRedCard).length;
        fresh[m.id] = detail.match;
      } catch (_) {}
    }
  }
  for (final m in marked) {
    if (fresh.containsKey(m.id)) continue;
    // Skip matches far in the future to save data/battery.
    final kickoff = m.kickoffUtc;
    if (kickoff != null &&
        kickoff.isAfter(DateTime.now().toUtc().add(const Duration(hours: 3)))) {
      continue;
    }
    try {
      fresh[m.id] = (await api.match(m.id)).match;
    } catch (_) {}
  }

  if (enabled && marked.isNotEmpty) {
    final goalOn = prefs.getBool(PrefKeys.notifGoal) ?? true;
    final kickoffOn = prefs.getBool(PrefKeys.notifKickoff) ?? true;
    final fulltimeOn = prefs.getBool(PrefKeys.notifFulltime) ?? true;
    final redOn = prefs.getBool(PrefKeys.notifRedCard) ?? true;
    for (final old in marked) {
      final m = fresh[old.id];
      if (m == null) continue;
      final prev = snapshots[m.id];
      final now = _snapshot(m, redCards: redCards[m.id] ?? 0);
      if (prev == null || prev == now) continue;
      final parts = prev.split('-');
      final prevHome = int.tryParse(parts.first) ?? -1;
      final prevAway = parts.length > 1 ? int.tryParse(parts[1]) ?? -1 : -1;
      final prevStatus = parts.length > 2 ? parts[2] : '';
      final prevRed = parts.length > 3 ? int.tryParse(parts[3]) ?? 0 : 0;
      final payload = jsonEncode(m.toJson());
      final scoreLine =
          '${m.home.display(fa)} ${m.homeScore ?? 0} - ${m.awayScore ?? 0} ${m.away.display(fa)}';
      final id = m.id.hashCode & 0x7fffffff;

      final homeScored = (m.homeScore ?? 0) > prevHome && prevHome >= 0;
      final awayScored = (m.awayScore ?? 0) > prevAway && prevAway >= 0;
      if (redOn && (redCards[m.id] ?? 0) > prevRed && m.isLive) {
        await Notifier.instance.show(
          id: id + 1,
          title: s.redCardNotifTitle(
            '${m.home.display(fa)} - ${m.away.display(fa)}',
          ),
          body: scoreLine,
          payload: payload,
        );
      }
      if (goalOn && (homeScored || awayScored) && m.isLive) {
        final scorer = homeScored ? m.home.display(fa) : m.away.display(fa);
        await Notifier.instance.show(
          id: id,
          title: s.goalNotifTitle(scorer),
          body: scoreLine,
          payload: payload,
        );
      } else if (kickoffOn &&
          prevStatus == MatchStatus.scheduled.name &&
          m.isLive) {
        await Notifier.instance.show(
          id: id,
          title: s.kickoffNotifTitle(
            '${m.home.display(fa)} - ${m.away.display(fa)}',
          ),
          body: m.leagueDisplay(fa),
          payload: payload,
        );
      } else if (fulltimeOn &&
          prevStatus != MatchStatus.finished.name &&
          m.isFinished) {
        await Notifier.instance.show(
          id: id,
          title: s.fulltimeNotifTitle(scoreLine),
          body: m.leagueDisplay(fa),
          payload: payload,
        );
      }
    }
  }

  // Persist fresh snapshots + marked-match updates.
  for (final m in fresh.values) {
    // Keep the last known red-card count when this pass did not fetch it.
    final prevParts = (snapshots[m.id] ?? '').split('-');
    final prevRed = prevParts.length > 3 ? int.tryParse(prevParts[3]) ?? 0 : 0;
    snapshots[m.id] = _snapshot(m, redCards: redCards[m.id] ?? prevRed);
  }
  await prefs.setString(PrefKeys.matchSnapshots, jsonEncode(snapshots));
  if (marked.isNotEmpty) {
    final updated = [for (final m in marked) fresh[m.id] ?? m];
    await prefs.setString(
      PrefKeys.notifyMatches,
      jsonEncode([for (final m in updated) m.toJson()]),
    );
  }

  // Home widget: up to 3 live or next marked matches, else today's live.
  final widgetMatches = <Match>[for (final m in marked) fresh[m.id] ?? m]
    ..sort((a, b) {
      if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
      return (a.kickoffUtc ?? DateTime.now()).compareTo(
        b.kickoffUtc ?? DateTime.now(),
      );
    });
  final lines = widgetMatches.isNotEmpty
      ? widgetMatches
      : (fresh.values.where((m) => m.isLive).toList()
          ..sort((a, b) => a.leagueName.compareTo(b.leagueName)));
  await WidgetSync.update(lines.take(3).toList(), fa: fa);
}
