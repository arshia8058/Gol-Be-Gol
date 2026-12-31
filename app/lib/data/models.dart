// Data models mirroring the Gol-Be-Gol backend contract. Parsing is
// defensive: unknown/missing fields never throw, they degrade to null/empty.

String _s(Object? v) => v?.toString() ?? '';
String? _sn(Object? v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int? _i(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}');
}

List<Map<String, dynamic>> _maps(Object? v) {
  if (v is! List) return const [];
  return [
    for (final e in v)
      if (e is Map) Map<String, dynamic>.from(e),
  ];
}

Map<String, dynamic> _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : const {};

enum MatchStatus {
  scheduled,
  live,
  halftime,
  finished,
  postponed,
  cancelled,
  unknown,
}

MatchStatus statusFrom(String? raw) => switch (raw) {
  'scheduled' => MatchStatus.scheduled,
  'live' => MatchStatus.live,
  'halftime' => MatchStatus.halftime,
  'finished' => MatchStatus.finished,
  'postponed' => MatchStatus.postponed,
  'cancelled' => MatchStatus.cancelled,
  _ => MatchStatus.unknown,
};

class TeamRef {
  const TeamRef({required this.id, required this.name, this.nameFa, this.logo});
  final String id;
  final String name;
  final String? nameFa;
  final String? logo;

  factory TeamRef.fromJson(Map<String, dynamic> j) => TeamRef(
    id: _s(j['id']),
    name: _s(j['name']),
    nameFa: _sn(j['nameFa']),
    logo: _sn(j['logo']) ?? _sn(j['logoUrl']) ?? _sn(j['crest']),
  );

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'nameFa': nameFa,
    'logo': logo,
  };
}

class LeagueRef {
  const LeagueRef({
    required this.id,
    required this.name,
    this.nameFa,
    this.country,
    this.key,
    this.logo,
  });
  final String id;
  final String name;
  final String? nameFa;
  final String? country;
  final String? key;
  final String? logo;

  factory LeagueRef.fromJson(Map<String, dynamic> j) => LeagueRef(
    id: _s(j['id']),
    name: _s(j['name']),
    nameFa: _sn(j['nameFa']),
    country: _sn(j['country']),
    key: _sn(j['key']),
    logo: _sn(j['logo']) ?? _sn(j['logoUrl']),
  );

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'nameFa': nameFa,
    'country': country,
    'key': key,
  };
}

class Match {
  const Match({
    required this.id,
    required this.leagueId,
    required this.leagueName,
    this.leagueNameFa,
    this.country,
    required this.home,
    required this.away,
    this.homeScore,
    this.awayScore,
    required this.status,
    this.minute,
    this.period,
    this.kickoffUtc,
  });

  final String id;
  final String leagueId;
  final String leagueName;
  final String? leagueNameFa;
  final String? country;
  final TeamRef home;
  final TeamRef away;
  final int? homeScore;
  final int? awayScore;
  final MatchStatus status;

  /// Raw minute string from the API, e.g. "56" or "45+2".
  final String? minute;
  final String? period;
  final DateTime? kickoffUtc;

  bool get isLive =>
      status == MatchStatus.live || status == MatchStatus.halftime;
  bool get isFinished => status == MatchStatus.finished;
  bool get hasScore => homeScore != null && awayScore != null;

  String leagueDisplay(bool fa) =>
      (fa && leagueNameFa != null && leagueNameFa!.isNotEmpty)
      ? leagueNameFa!
      : leagueName;

  factory Match.fromJson(Map<String, dynamic> j) => Match(
    id: _s(j['id']),
    leagueId: _s(j['leagueId']),
    leagueName: _s(j['leagueName']),
    leagueNameFa: _sn(j['leagueNameFa']),
    country: _sn(j['country']),
    home: TeamRef.fromJson(_map(j['home'])),
    away: TeamRef.fromJson(_map(j['away'])),
    homeScore: _i(j['homeScore']),
    awayScore: _i(j['awayScore']),
    status: statusFrom(_sn(j['status'])),
    minute: _sn(j['minute']),
    period: _sn(j['period']),
    kickoffUtc: DateTime.tryParse(_s(j['kickoffUtc']))?.toUtc(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'leagueId': leagueId,
    'leagueName': leagueName,
    'leagueNameFa': leagueNameFa,
    'country': country,
    'home': home.toJson(),
    'away': away.toJson(),
    'homeScore': homeScore,
    'awayScore': awayScore,
    'status': status.name,
    'minute': minute,
    'period': period,
    'kickoffUtc': kickoffUtc?.toIso8601String(),
  };
}

class LeagueGroup {
  const LeagueGroup({required this.league, required this.matches});
  final LeagueRef league;
  final List<Match> matches;

  factory LeagueGroup.fromJson(Map<String, dynamic> j) => LeagueGroup(
    league: LeagueRef.fromJson(j),
    matches: [for (final m in _maps(j['matches'])) Match.fromJson(m)],
  );
}

class StandingRow {
  const StandingRow({
    required this.position,
    required this.team,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.gf,
    required this.ga,
    required this.gd,
    required this.points,
  });
  final int position;
  final TeamRef team;
  final int played, won, drawn, lost, gf, ga, gd, points;

  factory StandingRow.fromJson(Map<String, dynamic> j) => StandingRow(
    position: _i(j['position']) ?? 0,
    team: TeamRef.fromJson(_map(j['team'])),
    played: _i(j['played']) ?? 0,
    won: _i(j['won']) ?? 0,
    drawn: _i(j['drawn']) ?? 0,
    lost: _i(j['lost']) ?? 0,
    gf: _i(j['gf']) ?? 0,
    ga: _i(j['ga']) ?? 0,
    gd: _i(j['gd']) ?? ((_i(j['gf']) ?? 0) - (_i(j['ga']) ?? 0)),
    points: _i(j['points']) ?? 0,
  );
}

class MatchEvent {
  const MatchEvent({
    this.minute,
    required this.type,
    this.side,
    required this.title,
    this.detail,
  });

  /// goal | card | sub (anything else renders generically)
  final String type;
  final String? minute;

  /// home | away
  final String? side;
  final String title;
  final String? detail;

  factory MatchEvent.fromJson(Map<String, dynamic> j) => MatchEvent(
    minute: _sn(j['minute']),
    type: _s(j['type']),
    side: _sn(j['side']),
    title: _s(j['title']),
    detail: _sn(j['detail']),
  );
}

class LineupPlayer {
  const LineupPlayer({required this.name, this.number, this.position, this.id});
  final String name;
  final int? number;
  final String? position;
  final String? id;

  factory LineupPlayer.fromJson(Map<String, dynamic> j) => LineupPlayer(
    name: _s(j['name']),
    number: _i(j['number']),
    position: _sn(j['position']),
    id: _sn(j['id']),
  );
}

class Lineups {
  const Lineups({
    this.homeFormation,
    this.awayFormation,
    this.home = const [],
    this.away = const [],
    this.homeSubs = const [],
    this.awaySubs = const [],
  });
  final String? homeFormation;
  final String? awayFormation;
  final List<LineupPlayer> home;
  final List<LineupPlayer> away;
  final List<LineupPlayer> homeSubs;
  final List<LineupPlayer> awaySubs;

  bool get isEmpty => home.isEmpty && away.isEmpty;

  factory Lineups.fromJson(Map<String, dynamic> j) => Lineups(
    homeFormation: _sn(j['homeFormation']),
    awayFormation: _sn(j['awayFormation']),
    home: [for (final p in _maps(j['home'])) LineupPlayer.fromJson(p)],
    away: [for (final p in _maps(j['away'])) LineupPlayer.fromJson(p)],
    homeSubs: [for (final p in _maps(j['homeSubs'])) LineupPlayer.fromJson(p)],
    awaySubs: [for (final p in _maps(j['awaySubs'])) LineupPlayer.fromJson(p)],
  );
}

class MatchStat {
  const MatchStat({
    required this.label,
    this.labelFa,
    required this.home,
    required this.away,
  });
  final String label;
  final String? labelFa;
  final String home;
  final String away;

  String display(bool fa) =>
      (fa && labelFa != null && labelFa!.isNotEmpty) ? labelFa! : label;

  /// Numeric value for the comparison bar (strips % and other suffixes).
  double get homeNum =>
      double.tryParse(home.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
  double get awayNum =>
      double.tryParse(away.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

  factory MatchStat.fromJson(Map<String, dynamic> j) => MatchStat(
    label: _s(j['label']),
    labelFa: _sn(j['labelFa']),
    home: _s(j['home']),
    away: _s(j['away']),
  );
}

class MatchDetail {
  const MatchDetail({
    required this.match,
    this.events = const [],
    this.lineups = const Lineups(),
    this.stats = const [],
    this.h2h = const [],
    this.venue,
    this.referee,
  });
  final Match match;
  final List<MatchEvent> events;
  final Lineups lineups;
  final List<MatchStat> stats;
  final List<Match> h2h;
  final String? venue;
  final String? referee;

  factory MatchDetail.fromJson(Map<String, dynamic> j) {
    final m = _map(j['match']);
    return MatchDetail(
      match: Match.fromJson(m),
      events: [for (final e in _maps(j['events'])) MatchEvent.fromJson(e)],
      lineups: Lineups.fromJson(_map(j['lineups'])),
      stats: [for (final s in _maps(j['stats'])) MatchStat.fromJson(s)],
      h2h: [for (final h in _maps(j['h2h'])) Match.fromJson(h)],
      venue: _sn(j['venue']) ?? _sn(m['venue']),
      referee: _sn(j['referee']) ?? _sn(m['referee']),
    );
  }
}

class TopScorer {
  const TopScorer({
    required this.playerId,
    required this.playerName,
    this.team,
    this.goals = 0,
    this.assists = 0,
  });
  final String playerId;
  final String playerName;
  final TeamRef? team;
  final int goals;
  final int assists;

  factory TopScorer.fromJson(Map<String, dynamic> j) {
    final p = _map(j['player']);
    return TopScorer(
      playerId: _s(p['id'] ?? j['playerId']),
      playerName: _s(p['name'] ?? j['playerName'] ?? j['name']),
      team: j['team'] is Map ? TeamRef.fromJson(_map(j['team'])) : null,
      goals: _i(j['goals']) ?? 0,
      assists: _i(j['assists']) ?? 0,
    );
  }
}

class LeagueDetail {
  const LeagueDetail({
    required this.league,
    this.standings = const [],
    this.fixturesPast = const [],
    this.fixturesUpcoming = const [],
    this.topScorers = const [],
  });
  final LeagueRef league;
  final List<StandingRow> standings;
  final List<Match> fixturesPast;
  final List<Match> fixturesUpcoming;
  final List<TopScorer> topScorers;

  factory LeagueDetail.fromJson(Map<String, dynamic> j) {
    List<Match> matches(Object? v) {
      // Accept either a flat match list or league groups.
      final out = <Match>[];
      for (final e in _maps(v)) {
        if (e['matches'] is List) {
          out.addAll([for (final m in _maps(e['matches'])) Match.fromJson(m)]);
        } else {
          out.add(Match.fromJson(e));
        }
      }
      return out;
    }

    final standingsRaw = j['standings'];
    final rows = standingsRaw is Map
        ? _maps(standingsRaw['rows'])
        : _maps(standingsRaw);
    return LeagueDetail(
      league: LeagueRef.fromJson(_map(j['league'])),
      standings: [for (final r in rows) StandingRow.fromJson(r)],
      fixturesPast: matches(j['fixturesPast'] ?? j['past'] ?? j['results']),
      fixturesUpcoming: matches(
        j['fixturesUpcoming'] ?? j['upcoming'] ?? j['fixtures'],
      ),
      topScorers: [
        for (final t in _maps(j['topScorers'])) TopScorer.fromJson(t),
      ],
    );
  }
}

class SquadPlayer {
  const SquadPlayer({
    required this.id,
    required this.name,
    this.position,
    this.number,
    this.age,
    this.nationality,
  });
  final String id;
  final String name;
  final String? position;
  final int? number;
  final int? age;
  final String? nationality;

  factory SquadPlayer.fromJson(Map<String, dynamic> j) => SquadPlayer(
    id: _s(j['id']),
    name: _s(j['name']),
    position: _sn(j['position']),
    number: _i(j['number']),
    age: _i(j['age']),
    nationality: _sn(j['nationality']),
  );
}

class TeamDetail {
  const TeamDetail({
    required this.team,
    this.country,
    this.founded,
    this.venue,
    this.players = const [],
    this.fixtures = const [],
    this.results = const [],
    this.stats = const {},
  });
  final TeamRef team;
  final String? country;
  final int? founded;
  final String? venue;
  final List<SquadPlayer> players;
  final List<Match> fixtures;
  final List<Match> results;

  /// Free-form performance stats (label -> value), rendered only if present.
  final Map<String, String> stats;

  factory TeamDetail.fromJson(Map<String, dynamic> j) {
    final t = _map(j['team']);
    List<Match> matches(Object? v) => [
      for (final m in _maps(v)) Match.fromJson(m),
    ];
    final stats = <String, String>{};
    final rawStats = j['stats'];
    if (rawStats is Map) {
      rawStats.forEach((k, v) {
        if (v is num || v is String) stats['$k'] = '$v';
      });
    } else if (rawStats is List) {
      for (final s in _maps(rawStats)) {
        final label = _sn(s['labelFa']) ?? _sn(s['label']);
        final value = _sn(s['value']) ?? _sn(s['home']);
        if (label != null && value != null) stats[label] = value;
      }
    }
    return TeamDetail(
      team: TeamRef.fromJson(t),
      country: _sn(t['country']) ?? _sn(j['country']),
      founded: _i(t['founded']) ?? _i(j['founded']),
      venue: _sn(t['venue']) ?? _sn(j['venue']),
      players: [
        for (final p in _maps(j['players'] ?? j['squad']))
          SquadPlayer.fromJson(p),
      ],
      fixtures: matches(
        j['fixtures'] ?? j['fixturesUpcoming'] ?? j['upcoming'],
      ),
      results: matches(j['results'] ?? j['fixturesPast'] ?? j['past']),
      stats: stats,
    );
  }
}

class PlayerRef {
  const PlayerRef({
    required this.id,
    required this.name,
    this.teamName,
    this.position,
    this.nationality,
  });
  final String id;
  final String name;
  final String? teamName;
  final String? position;
  final String? nationality;

  factory PlayerRef.fromJson(Map<String, dynamic> j) => PlayerRef(
    id: _s(j['id']),
    name: _s(j['name']),
    teamName:
        _sn(j['teamName']) ??
        (j['team'] is Map ? _sn(_map(j['team'])['name']) : _sn(j['team'])),
    position: _sn(j['position']),
    nationality: _sn(j['nationality']),
  );
}

class SearchResults {
  const SearchResults({
    this.leagues = const [],
    this.teams = const [],
    this.players = const [],
  });
  final List<LeagueRef> leagues;
  final List<TeamRef> teams;
  final List<PlayerRef> players;

  bool get isEmpty => leagues.isEmpty && teams.isEmpty && players.isEmpty;

  factory SearchResults.fromJson(Map<String, dynamic> j) => SearchResults(
    leagues: [for (final l in _maps(j['leagues'])) LeagueRef.fromJson(l)],
    teams: [for (final t in _maps(j['teams'])) TeamRef.fromJson(t)],
    players: [for (final p in _maps(j['players'])) PlayerRef.fromJson(p)],
  );
}
