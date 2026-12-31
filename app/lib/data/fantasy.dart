import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/search_smart.dart';
import 'models.dart';
import 'store.dart';

/// Local-first fantasy logic. The squad, budget, transfers, points history
/// and private-league code all live on the device; the only server data is
/// the player pool (virtual prices) and real match events used for scoring.
/// No real money, no betting, no fake opponents.

enum PosGroup { gk, def, mid, fwd }

extension PosGroupX on PosGroup {
  String get key => name.toUpperCase();
}

/// Normalizes a backend position label into a fantasy position group.
PosGroup posGroupOf(String position) {
  final p = position.toLowerCase();
  if (p.contains('goal') || p == 'gk' || p.contains('keeper')) {
    return PosGroup.gk;
  }
  if (p.contains('defend') ||
      p == 'def' ||
      p.contains('back') ||
      p == 'cb' ||
      p == 'lb' ||
      p == 'rb') {
    return PosGroup.def;
  }
  if (p.contains('forward') ||
      p.contains('attack') ||
      p.contains('striker') ||
      p == 'fwd' ||
      p == 'st' ||
      p == 'lw' ||
      p == 'rw') {
    return PosGroup.fwd;
  }
  // Midfield and anything unknown (wingers often land here too).
  return PosGroup.mid;
}

class Formation {
  const Formation(this.name, this.def, this.mid, this.fwd);
  final String name;
  final int def;
  final int mid;
  final int fwd;

  int countOf(PosGroup g) => switch (g) {
    PosGroup.gk => 1,
    PosGroup.def => def,
    PosGroup.mid => mid,
    PosGroup.fwd => fwd,
  };

  /// Slot groups in pitch order (GK first).
  List<PosGroup> get slots => [
    PosGroup.gk,
    ...List.filled(def, PosGroup.def),
    ...List.filled(mid, PosGroup.mid),
    ...List.filled(fwd, PosGroup.fwd),
  ];
}

const formations = <Formation>[
  Formation('4-3-3', 4, 3, 3),
  Formation('4-4-2', 4, 4, 2),
  Formation('3-5-2', 3, 5, 2),
  Formation('4-2-3-1', 4, 5, 1),
  Formation('3-4-3', 3, 4, 3),
  Formation('5-3-2', 5, 3, 2),
];

Formation formationByName(String? name) => formations.firstWhere(
  (f) => f.name == name,
  orElse: () => formations.first,
);

const fantasyBudget = 100.0;
const maxTransfersPerWeek = 2;

/// ISO-like week key, e.g. 2026-W01 (Monday-based).
String weekKey(DateTime date) {
  final d = DateTime(date.year, date.month, date.day);
  final monday = d.subtract(Duration(days: d.weekday - 1));
  final thursday = monday.add(const Duration(days: 3));
  final year = thursday.year;
  final firstThursday = DateTime(
    year,
    1,
    1,
  ).add(Duration(days: (4 - DateTime(year, 1, 1).weekday) % 7));
  final week = 1 + thursday.difference(firstThursday).inDays ~/ 7;
  return '$year-W${week.toString().padLeft(2, '0')}';
}

class FantasySquad {
  FantasySquad({
    this.leagueId = '',
    this.formationName = '4-3-3',
    Map<int, FantasyPlayer>? slots,
    this.captainSlot,
    this.confirmed = false,
    this.transfersWeek = '',
    this.transfersUsed = 0,
    List<({String week, int points, String at})>? history,
  }) : slots = slots ?? {},
       history = history ?? [];

  String leagueId;
  String formationName;

  /// Slot index (0..10, pitch order) -> player.
  final Map<int, FantasyPlayer> slots;
  int? captainSlot;

  /// True after the first complete squad is saved; later swaps count as
  /// transfers (limited per week).
  bool confirmed;
  String transfersWeek;
  int transfersUsed;

  /// Points history entries (week key, points, ISO timestamp).
  final List<({String week, int points, String at})> history;

  Formation get formation => formationByName(formationName);
  double get spent => slots.values.fold(0.0, (a, p) => a + p.price);
  double get remaining => fantasyBudget - spent;
  bool get isComplete => slots.length == 11;
  int get totalPoints => history.fold(0, (a, h) => a + h.points);

  int transfersLeft(DateTime now) {
    if (!confirmed) return maxTransfersPerWeek;
    if (transfersWeek != weekKey(now)) return maxTransfersPerWeek;
    return (maxTransfersPerWeek - transfersUsed).clamp(0, maxTransfersPerWeek);
  }

  /// Why [player] cannot go into [slot], or null when the pick is legal.
  String? pickError(int slot, FantasyPlayer player, DateTime now) {
    final group = formation.slots[slot];
    if (posGroupOf(player.position) != group) return 'position';
    final existing = slots[slot];
    if (existing?.id == player.id) return 'already';
    if (slots.values.any((p) => p.id == player.id)) return 'already';
    final cost = spent - (existing?.price ?? 0) + player.price;
    if (cost > fantasyBudget + 0.001) return 'budget';
    if (confirmed && existing != null && transfersLeft(now) <= 0) {
      return 'transfers';
    }
    return null;
  }

  /// Applies a pick. Returns false when illegal (see [pickError]).
  bool pick(int slot, FantasyPlayer player, DateTime now) {
    if (pickError(slot, player, now) != null) return false;
    final existing = slots[slot];
    if (confirmed && existing != null) {
      final wk = weekKey(now);
      if (transfersWeek != wk) {
        transfersWeek = wk;
        transfersUsed = 0;
      }
      transfersUsed++;
    }
    slots[slot] = player;
    if (isComplete) confirmed = true;
    return true;
  }

  void remove(int slot) {
    slots.remove(slot);
    if (captainSlot == slot) captainSlot = null;
  }

  /// Changes formation, keeping players whose position still fits.
  /// Returns how many players were dropped because they no longer fit.
  int setFormation(String name) {
    final next = formationByName(name);
    final byGroup = <PosGroup, List<FantasyPlayer>>{};
    for (final p in slots.values) {
      byGroup.putIfAbsent(posGroupOf(p.position), () => []).add(p);
    }
    final captainId = captainSlot == null ? null : slots[captainSlot]?.id;
    slots.clear();
    captainSlot = null;
    var dropped = 0;
    final groups = next.slots;
    for (var i = 0; i < groups.length; i++) {
      final pool = byGroup[groups[i]];
      if (pool != null && pool.isNotEmpty) {
        final p = pool.removeAt(0);
        slots[i] = p;
        if (p.id == captainId) captainSlot = i;
      }
    }
    for (final pool in byGroup.values) {
      dropped += pool.length;
    }
    formationName = name;
    return dropped;
  }

  Map<String, dynamic> toJson() => {
    'leagueId': leagueId,
    'formation': formationName,
    'slots': {for (final e in slots.entries) '${e.key}': e.value.toJson()},
    'captainSlot': captainSlot,
    'confirmed': confirmed,
    'transfersWeek': transfersWeek,
    'transfersUsed': transfersUsed,
    'history': [
      for (final h in history) {'week': h.week, 'points': h.points, 'at': h.at},
    ],
  };

  factory FantasySquad.fromJson(Map<String, dynamic> j) {
    final slots = <int, FantasyPlayer>{};
    final raw = j['slots'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final i = int.tryParse('$k');
        if (i != null && v is Map) {
          slots[i] = FantasyPlayer.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    final history = <({String week, int points, String at})>[];
    final rawHistory = j['history'];
    if (rawHistory is List) {
      for (final h in rawHistory) {
        if (h is Map) {
          history.add((
            week: '${h['week'] ?? ''}',
            points: (h['points'] as num?)?.toInt() ?? 0,
            at: '${h['at'] ?? ''}',
          ));
        }
      }
    }
    return FantasySquad(
      leagueId: '${j['leagueId'] ?? ''}',
      formationName: '${j['formation'] ?? '4-3-3'}',
      slots: slots,
      captainSlot: (j['captainSlot'] as num?)?.toInt(),
      confirmed: j['confirmed'] == true,
      transfersWeek: '${j['transfersWeek'] ?? ''}',
      transfersUsed: (j['transfersUsed'] as num?)?.toInt() ?? 0,
      history: history,
    );
  }
}

/// Persistence for fantasy squads (one per league) + private league code.
class FantasyStore {
  FantasyStore(this._prefs);
  final SharedPreferences _prefs;

  static Future<FantasyStore> load() async =>
      FantasyStore(await SharedPreferences.getInstance());

  FantasySquad squad(String leagueId) {
    try {
      final raw = _prefs.getString('${PrefKeys.fantasyStatePrefix}$leagueId');
      if (raw == null) return FantasySquad(leagueId: leagueId);
      return FantasySquad.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      )..leagueId = leagueId;
    } catch (_) {
      return FantasySquad(leagueId: leagueId);
    }
  }

  Future<void> save(FantasySquad squad) => _prefs.setString(
    '${PrefKeys.fantasyStatePrefix}${squad.leagueId}',
    jsonEncode(squad.toJson()),
  );

  /// Local private-league code, generated once and kept on device.
  Future<String> leagueCode() async {
    final existing = _prefs.getString(PrefKeys.fantasyLeagueCode);
    if (existing != null && existing.isNotEmpty) return existing;
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    final code = [for (var i = 0; i < 6; i++) chars[rnd.nextInt(chars.length)]]
        .join();
    await _prefs.setString(PrefKeys.fantasyLeagueCode, code);
    return code;
  }
}

/// Scoring from real match events (documented in the UI):
/// goal FWD 4 / MID 5 / DEF,GK 6; assist 3; clean sheet for a DEF/GK who
/// was in the lineup of a finished match where their team conceded 0: 4;
/// yellow -1; red -3; captain doubles. No appearance points (minutes are
/// not in the data).
class FantasyScoring {
  static int goalPoints(PosGroup g) => switch (g) {
    PosGroup.fwd => 4,
    PosGroup.mid => 5,
    PosGroup.def || PosGroup.gk => 6,
  };

  /// Does an event title/detail refer to [player]? Matches by id when the
  /// backend provides it, else by normalized name / surname.
  static bool eventMatchesPlayer(MatchEvent e, FantasyPlayer player) {
    if (e.playerId != null && e.playerId!.isNotEmpty) {
      return e.playerId == player.id;
    }
    final title = normalizeSearch(e.title);
    final name = normalizeSearch(player.name);
    if (title.isEmpty || name.isEmpty) return false;
    if (title == name || name.contains(title) || title.contains(name)) {
      return true;
    }
    final surname = name.split(' ').last;
    final titleSurname = title.split(' ').last;
    return surname.length >= 3 && surname == titleSurname;
  }

  static bool assistMatchesPlayer(MatchEvent e, FantasyPlayer player) {
    final detail = e.detail ?? '';
    // Backend detail formats: "گل · پاس گل: Name · 1 - 0" / "Assist: Name".
    final match = RegExp(
      r'(?:پاس گل|assist)\s*[:：]\s*([^·|]+)',
      caseSensitive: false,
    ).firstMatch(detail);
    if (match == null) return false;
    final assister = normalizeSearch(match.group(1)!);
    final name = normalizeSearch(player.name);
    if (assister.isEmpty || name.isEmpty) return false;
    if (assister == name || name.contains(assister)) return true;
    final surname = name.split(' ').last;
    return surname.length >= 3 && assister.split(' ').last == surname;
  }

  /// Points for one player across [details] (finished matches).
  static int playerPoints(FantasyPlayer player, List<MatchDetail> details) {
    final group = posGroupOf(player.position);
    var points = 0;
    for (final detail in details) {
      final match = detail.match;
      for (final e in detail.events) {
        if (e.type == 'goal' && eventMatchesPlayer(e, player)) {
          points += goalPoints(group);
        }
        if (e.type == 'goal' && assistMatchesPlayer(e, player)) {
          points += 3;
        }
        if (e.type == 'card' && eventMatchesPlayer(e, player)) {
          points += e.isRedCard ? -3 : -1;
        }
      }
      // Clean sheet: DEF/GK in the lineup, team conceded none.
      if ((group == PosGroup.def || group == PosGroup.gk) &&
          match.isFinished &&
          player.teamId != null) {
        final isHome = match.home.id == player.teamId;
        final isAway = match.away.id == player.teamId;
        if (isHome || isAway) {
          final conceded = isHome ? match.awayScore : match.homeScore;
          final lineup = isHome ? detail.lineups.home : detail.lineups.away;
          final played = lineup.any(
            (p) =>
                (p.id != null && p.id == player.id) ||
                normalizeSearch(p.name).split(' ').last ==
                    normalizeSearch(player.name).split(' ').last,
          );
          if (conceded == 0 && played) points += 4;
        }
      }
    }
    return points;
  }

  /// Total squad points; captain's points count double.
  static ({int total, Map<int, int> bySlot}) squadPoints(
    FantasySquad squad,
    List<MatchDetail> details,
  ) {
    final bySlot = <int, int>{};
    var total = 0;
    for (final entry in squad.slots.entries) {
      var p = playerPoints(entry.value, details);
      if (entry.key == squad.captainSlot) p *= 2;
      bySlot[entry.key] = p;
      total += p;
    }
    return (total: total, bySlot: bySlot);
  }
}

/// Team of the week from real data only: best XI by rating when ratings
/// exist, otherwise top scorers by goals (labeled honestly by the caller).
/// Returns slot index -> player for a 4-3-3, plus the basis used.
({Map<int, FantasyPlayer> xi, String basis}) teamOfWeek(
  List<FantasyPlayer> pool,
  List<TopScorer> scorers,
) {
  final rated = pool.where((p) => p.rating != null).toList();
  if (rated.length >= 11) {
    final formation = formationByName('4-3-3');
    final byGroup = <PosGroup, List<FantasyPlayer>>{};
    for (final p in rated) {
      byGroup.putIfAbsent(posGroupOf(p.position), () => []).add(p);
    }
    for (final list in byGroup.values) {
      list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    }
    final xi = <int, FantasyPlayer>{};
    final groups = formation.slots;
    for (var i = 0; i < groups.length; i++) {
      final list = byGroup[groups[i]];
      if (list != null && list.isNotEmpty) xi[i] = list.removeAt(0);
    }
    if (xi.length == 11) return (xi: xi, basis: 'rating');
  }
  if (scorers.isNotEmpty) {
    final sorted = [...scorers]
      ..sort((a, b) {
        final byGoals = b.goals.compareTo(a.goals);
        return byGoals != 0 ? byGoals : b.assists.compareTo(a.assists);
      });
    final xi = <int, FantasyPlayer>{};
    for (var i = 0; i < sorted.length && i < 11; i++) {
      final s = sorted[i];
      xi[i] = FantasyPlayer(
        id: s.playerId,
        name: s.playerName,
        nameFa: s.playerNameFa,
        image: s.image,
        teamId: s.team?.id,
        teamName: s.team?.name,
        teamNameFa: s.team?.nameFa,
        position: '',
        price: 0,
        rating: s.rating,
        goals: s.goals,
        assists: s.assists,
      );
    }
    if (xi.isNotEmpty) return (xi: xi, basis: 'goals');
  }
  return (xi: const {}, basis: 'none');
}
