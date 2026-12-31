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

double? _d(Object? v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}'.replaceAll(',', '.'));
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
    'logo': logo,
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
    this.form = const [],
    this.zone,
  });
  final int position;
  final TeamRef team;
  final int played, won, drawn, lost, gf, ga, gd, points;

  /// Recent results, e.g. ['W','D','L'] (only when the backend sends them).
  final List<String> form;

  /// Zone label from the backend, e.g. 'champions' | 'relegation'.
  final String? zone;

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
    form: _form(j['form']),
    zone: _sn(j['zone']),
  );

  static List<String> _form(Object? v) {
    if (v is List) {
      return [
        for (final e in v)
          if ('$e'.trim().isNotEmpty) '$e'.trim().toUpperCase(),
      ];
    }
    if (v is String && v.trim().isNotEmpty) {
      return v
          .split(RegExp(r'[\s,/-]+'))
          .where((e) => e.isNotEmpty)
          .map((e) => e.toUpperCase())
          .toList();
    }
    return const [];
  }
}

class MatchEvent {
  const MatchEvent({
    this.minute,
    required this.type,
    this.side,
    required this.title,
    this.detail,
    this.playerId,
    this.cardType,
  });

  /// goal | card | sub (anything else renders generically)
  final String type;
  final String? minute;

  /// home | away
  final String? side;
  final String title;
  final String? detail;
  final String? playerId;

  /// 'red' | 'yellow' when known (from a field or the detail text).
  final String? cardType;

  bool get isRedCard =>
      cardType == 'red' ||
      type == 'red_card' ||
      type == 'redcard' ||
      (detail?.contains('قرمز') ?? false) ||
      (detail?.toLowerCase().contains('red card') ?? false);
  bool get isYellowCard =>
      !isRedCard &&
      (cardType == 'yellow' ||
          (detail?.contains('زرد') ?? false) ||
          (detail?.toLowerCase().contains('yellow') ?? false));

  factory MatchEvent.fromJson(Map<String, dynamic> j) => MatchEvent(
    minute: _sn(j['minute']),
    type: _s(j['type']),
    side: _sn(j['side']),
    title: _s(j['title'] ?? j['playerName'] ?? j['player']),
    detail: _sn(j['detail']),
    playerId:
        _sn(j['playerId']) ??
        (j['player'] is Map ? _sn(_map(j['player'])['id']) : null),
    cardType: _sn(j['cardType']) ?? _sn(j['card']),
  );
}

class LineupPlayer {
  const LineupPlayer({
    required this.name,
    this.nameFa,
    this.number,
    this.position,
    this.id,
    this.image,
    this.rating,
  });
  final String name;
  final String? nameFa;
  final int? number;
  final String? position;
  final String? id;
  final String? image;
  final double? rating;

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;

  factory LineupPlayer.fromJson(Map<String, dynamic> j) => LineupPlayer(
    name: _s(j['name']),
    nameFa: _sn(j['nameFa']),
    number: _i(j['number']),
    position: _sn(j['position']),
    id: _sn(j['id']),
    image: _sn(j['image']) ?? _sn(j['photo']) ?? _sn(j['imageUrl']),
    rating: _d(j['rating']),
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
    this.homeCoach,
    this.awayCoach,
  });
  final String? homeFormation;
  final String? awayFormation;
  final String? homeCoach;
  final String? awayCoach;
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
    homeCoach: _coach(j['homeCoach'] ?? j['coachHome']),
    awayCoach: _coach(j['awayCoach'] ?? j['coachAway']),
  );

  static String? _coach(Object? v) => v is Map ? _sn(_map(v)['name']) : _sn(v);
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
    this.commentary = const [],
    this.homeCoach,
    this.awayCoach,
  });
  final Match match;
  final List<MatchEvent> events;
  final Lineups lineups;
  final List<MatchStat> stats;
  final List<Match> h2h;
  final String? venue;
  final String? referee;
  final List<CommentaryItem> commentary;
  final String? homeCoach;
  final String? awayCoach;

  MatchDetail copyWith({Match? match}) => MatchDetail(
    match: match ?? this.match,
    events: events,
    lineups: lineups,
    stats: stats,
    h2h: h2h,
    venue: venue,
    referee: referee,
    commentary: commentary,
    homeCoach: homeCoach,
    awayCoach: awayCoach,
  );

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
      commentary: [
        for (final c in _maps(j['commentary'])) CommentaryItem.fromJson(c),
      ],
      homeCoach:
          Lineups._coach(j['homeCoach']) ??
          Lineups.fromJson(_map(j['lineups'])).homeCoach,
      awayCoach:
          Lineups._coach(j['awayCoach']) ??
          Lineups.fromJson(_map(j['lineups'])).awayCoach,
    );
  }
}

class TopScorer {
  const TopScorer({
    required this.playerId,
    required this.playerName,
    this.playerNameFa,
    this.image,
    this.rating,
    this.team,
    this.goals = 0,
    this.assists = 0,
  });
  final String playerId;
  final String playerName;
  final String? playerNameFa;
  final String? image;
  final double? rating;
  final TeamRef? team;
  final int goals;
  final int assists;

  String display(bool fa) =>
      (fa && playerNameFa != null && playerNameFa!.isNotEmpty)
      ? playerNameFa!
      : playerName;

  factory TopScorer.fromJson(Map<String, dynamic> j) {
    final p = _map(j['player']);
    return TopScorer(
      playerId: _s(p['id'] ?? j['playerId']),
      playerName: _s(p['name'] ?? j['playerName'] ?? j['name']),
      playerNameFa: _sn(p['nameFa'] ?? j['playerNameFa'] ?? j['nameFa']),
      image: _sn(p['image'] ?? j['image'] ?? j['photo']),
      rating: _d(j['rating'] ?? p['rating']),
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
    this.nameFa,
    this.position,
    this.number,
    this.age,
    this.nationality,
    this.image,
    this.rating,
  });
  final String id;
  final String name;
  final String? nameFa;
  final String? position;
  final int? number;
  final int? age;
  final String? nationality;
  final String? image;
  final double? rating;

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;

  factory SquadPlayer.fromJson(Map<String, dynamic> j) => SquadPlayer(
    id: _s(j['id']),
    name: _s(j['name']),
    nameFa: _sn(j['nameFa']),
    position: _sn(j['position']),
    number: _i(j['number']),
    age: _i(j['age']),
    nationality: _sn(j['nationality']),
    image: _sn(j['image']) ?? _sn(j['photo']) ?? _sn(j['imageUrl']),
    rating: _d(j['rating']),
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
    this.coach,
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
  final String? coach;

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
      coach: Lineups._coach(j['coach'] ?? t['coach']),
    );
  }
}

class PlayerRef {
  const PlayerRef({
    required this.id,
    required this.name,
    this.nameFa,
    this.image,
    this.teamId,
    this.teamName,
    this.teamNameFa,
    this.position,
    this.nationality,
    this.number,
    this.age,
    this.rating,
  });
  final String id;
  final String name;
  final String? nameFa;
  final String? image;
  final String? teamId;
  final String? teamName;
  final String? teamNameFa;
  final String? position;
  final String? nationality;
  final int? number;
  final int? age;
  final double? rating;

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;
  String? teamDisplay(bool fa) =>
      (fa && teamNameFa != null && teamNameFa!.isNotEmpty)
      ? teamNameFa
      : teamName;

  factory PlayerRef.fromJson(Map<String, dynamic> j) {
    final team = _map(j['team']);
    return PlayerRef(
      id: _s(j['id']),
      name: _s(j['name']),
      nameFa: _sn(j['nameFa']),
      image: _sn(j['image']) ?? _sn(j['photo']) ?? _sn(j['imageUrl']),
      teamId: _sn(j['teamId']) ?? _sn(team['id']),
      teamName: _sn(j['teamName']) ?? _sn(team['name']) ?? _sn(j['team']),
      teamNameFa: _sn(j['teamNameFa']) ?? _sn(team['nameFa']),
      position: _sn(j['position']),
      nationality: _sn(j['nationality']),
      number: _i(j['number']),
      age: _i(j['age']),
      rating: _d(j['rating']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'nameFa': nameFa,
    'image': image,
    'team': {'id': teamId, 'name': teamName, 'nameFa': teamNameFa},
    'position': position,
    'nationality': nationality,
    'number': number,
    'age': age,
    'rating': rating,
  };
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

// ---------------------------------------------------------------------------
// v2 models: player detail, news, fantasy pool, commentary.
// All new backend fields are optional; parsing never throws.
// ---------------------------------------------------------------------------

class CommentaryItem {
  const CommentaryItem({this.time, required this.text});
  final String? time;
  final String text;

  factory CommentaryItem.fromJson(Map<String, dynamic> j) => CommentaryItem(
    time: _sn(j['time']) ?? _sn(j['minute']),
    text: _s(j['text'] ?? j['commentary'] ?? j['description']),
  );
}

/// One per-match data point, only present if the backend sends real
/// per-match statistics. Never synthesized on the client.
class PlayerMatchPoint {
  const PlayerMatchPoint({this.label, this.rating, this.goals, this.assists});
  final String? label;
  final double? rating;
  final int? goals;
  final int? assists;

  factory PlayerMatchPoint.fromJson(Map<String, dynamic> j) => PlayerMatchPoint(
    label: _sn(j['label']) ?? _sn(j['opponent']) ?? _sn(j['date']),
    rating: _d(j['rating']),
    goals: _i(j['goals']),
    assists: _i(j['assists']),
  );
}

class PlayerStatistics {
  const PlayerStatistics({
    this.rating,
    this.goals,
    this.assists,
    this.minutes,
    this.appearances,
    this.yellowCards,
    this.redCards,
    this.cleanSheets,
    this.saves,
    this.shots,
    this.keyPasses,
    this.tackles,
    this.extra = const {},
    this.perMatch = const [],
  });
  final double? rating;
  final int? goals;
  final int? assists;
  final int? minutes;
  final int? appearances;
  final int? yellowCards;
  final int? redCards;
  final int? cleanSheets;
  final int? saves;
  final int? shots;
  final int? keyPasses;
  final int? tackles;

  /// Any other numeric stats the backend sent (label -> value).
  final Map<String, num> extra;
  final List<PlayerMatchPoint> perMatch;

  bool get isEmpty =>
      rating == null &&
      goals == null &&
      assists == null &&
      minutes == null &&
      appearances == null &&
      extra.isEmpty;

  factory PlayerStatistics.fromJson(Map<String, dynamic> j) {
    const known = {
      'rating',
      'goals',
      'assists',
      'minutes',
      'appearances',
      'apps',
      'yellowCards',
      'redCards',
      'cleanSheets',
      'saves',
      'shots',
      'keyPasses',
      'tackles',
      'perMatch',
      'matches',
    };
    final extra = <String, num>{};
    j.forEach((k, v) {
      if (!known.contains(k) && v is num) extra[k] = v;
    });
    return PlayerStatistics(
      rating: _d(j['rating']),
      goals: _i(j['goals']),
      assists: _i(j['assists']),
      minutes: _i(j['minutes']),
      appearances: _i(j['appearances'] ?? j['apps']),
      yellowCards: _i(j['yellowCards']),
      redCards: _i(j['redCards']),
      cleanSheets: _i(j['cleanSheets']),
      saves: _i(j['saves']),
      shots: _i(j['shots']),
      keyPasses: _i(j['keyPasses']),
      tackles: _i(j['tackles']),
      extra: extra,
      perMatch: [
        for (final m in _maps(j['perMatch'] ?? j['matches']))
          PlayerMatchPoint.fromJson(m),
      ],
    );
  }
}

class PlayerDetail {
  const PlayerDetail({required this.player, this.team, this.statistics});
  final PlayerRef player;
  final TeamRef? team;
  final PlayerStatistics? statistics;

  factory PlayerDetail.fromJson(Map<String, dynamic> j) {
    final p = _map(j['player']);
    final statsRaw = j['statistics'] ?? j['stats'];
    return PlayerDetail(
      player: PlayerRef.fromJson(p.isEmpty ? j : p),
      team: (p['team'] is Map || j['team'] is Map)
          ? TeamRef.fromJson(_map(p['team'] ?? j['team']))
          : null,
      statistics: statsRaw is Map
          ? PlayerStatistics.fromJson(Map<String, dynamic>.from(statsRaw))
          : null,
    );
  }
}

class NewsItem {
  const NewsItem({
    required this.title,
    this.description,
    this.link,
    this.publishedAt,
    this.source,
    this.image,
  });
  final String title;
  final String? description;
  final String? link;
  final DateTime? publishedAt;
  final String? source;
  final String? image;

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
    title: _s(j['title']),
    description: _sn(j['description']) ?? _sn(j['summary']),
    link: _sn(j['link']) ?? _sn(j['url']),
    publishedAt: DateTime.tryParse(_s(j['publishedAt'] ?? j['published'])),
    source: _sn(j['source']),
    image: _sn(j['image']) ?? _sn(j['imageUrl']),
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'link': link,
    'publishedAt': publishedAt?.toIso8601String(),
    'source': source,
    'image': image,
  };
}

class NewsFeed {
  const NewsFeed({this.items = const [], this.attribution});
  final List<NewsItem> items;
  final String? attribution;

  factory NewsFeed.fromJson(Map<String, dynamic> j) => NewsFeed(
    items: [
      for (final i in _maps(j['items'] ?? j['news']))
        if (_s(i['title']).isNotEmpty) NewsItem.fromJson(i),
    ],
    attribution: _sn(j['attribution']) ?? _sn(j['source']),
  );

  Map<String, dynamic> toJson() => {
    'items': [for (final i in items) i.toJson()],
    'attribution': attribution,
  };
}

class FantasyPlayer {
  const FantasyPlayer({
    required this.id,
    required this.name,
    this.nameFa,
    this.image,
    this.teamId,
    this.teamName,
    this.teamNameFa,
    required this.position,
    required this.price,
    this.rating,
    this.goals,
    this.assists,
  });
  final String id;
  final String name;
  final String? nameFa;
  final String? image;
  final String? teamId;
  final String? teamName;
  final String? teamNameFa;

  /// Raw position label from the backend; normalized in fantasy logic.
  final String position;

  /// Virtual price (not real money).
  final double price;
  final double? rating;
  final int? goals;
  final int? assists;

  String display(bool fa) =>
      (fa && nameFa != null && nameFa!.isNotEmpty) ? nameFa! : name;
  String? teamDisplay(bool fa) =>
      (fa && teamNameFa != null && teamNameFa!.isNotEmpty)
      ? teamNameFa
      : teamName;

  factory FantasyPlayer.fromJson(Map<String, dynamic> j) {
    final team = _map(j['team']);
    return FantasyPlayer(
      id: _s(j['id']),
      name: _s(j['name']),
      nameFa: _sn(j['nameFa']),
      image: _sn(j['image']) ?? _sn(j['photo']),
      teamId: _sn(j['teamId']) ?? _sn(team['id']),
      teamName: _sn(j['teamName']) ?? _sn(team['name']) ?? _sn(j['team']),
      teamNameFa: _sn(team['nameFa']),
      position: _s(j['position']),
      price: _d(j['price']) ?? 0,
      rating: _d(j['rating']),
      goals: _i(j['goals']),
      assists: _i(j['assists']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'nameFa': nameFa,
    'image': image,
    'team': {'id': teamId, 'name': teamName, 'nameFa': teamNameFa},
    'position': position,
    'price': price,
    'rating': rating,
    'goals': goals,
    'assists': assists,
  };
}

class FantasyPool {
  const FantasyPool({this.players = const [], this.priceFormula});
  final List<FantasyPlayer> players;
  final String? priceFormula;

  factory FantasyPool.fromJson(Map<String, dynamic> j) {
    final meta = _map(j['meta']);
    return FantasyPool(
      players: [
        for (final p in _maps(j['players']))
          if (_s(p['id']).isNotEmpty) FantasyPlayer.fromJson(p),
      ],
      priceFormula: _sn(meta['priceFormula']) ?? _sn(j['priceFormula']),
    );
  }
}

extension SearchResultsJson on SearchResults {
  Map<String, dynamic> toJson() => {
    'leagues': [for (final l in leagues) l.toJson()],
    'teams': [for (final t in teams) t.toJson()],
    'players': [for (final p in players) p.toJson()],
  };
}

// ---------------------------------------------------------------------------
// v2.1 models: advanced match data (BSD + PitchAPI via backend
// GET /v1/match/advanced). Display-only: this data must never feed fantasy
// scoring (PitchAPI terms). Parsing is tolerant; missing pieces stay empty.
// ---------------------------------------------------------------------------

/// Normalizes a side label to 'home' / 'away' (null when unknown).
String? _side(Object? v) {
  final s = '${v ?? ''}'.trim().toLowerCase();
  if (s == 'home' || s == 'h') return 'home';
  if (s == 'away' || s == 'a') return 'away';
  return null;
}

bool _b(Object? v) => v == true || v == 1 || '$v'.toLowerCase() == 'true';

class AdvancedShot {
  const AdvancedShot({
    this.minute,
    required this.side,
    this.player,
    required this.x,
    required this.y,
    this.xg,
    this.xgot,
    this.outcome,
  });

  final int? minute;

  /// 'home' | 'away'
  final String side;
  final String? player;

  /// Attacking-normalized coordinates, 0..100: x toward the attacked goal,
  /// y across the pitch (0 = top as sent by the backend).
  final double x;
  final double y;
  final double? xg;
  final double? xgot;

  /// Raw outcome label, e.g. goal | saved | blocked | off_target.
  final String? outcome;

  bool get isHome => side == 'home';
  bool get isGoal {
    final o = (outcome ?? '').toLowerCase();
    return o == 'goal' || o == 'scored' || o.contains('goal');
  }

  bool get isOnTarget {
    final o = (outcome ?? '').toLowerCase();
    return isGoal ||
        o.contains('saved') ||
        o.contains('on_target') ||
        o.contains('on target') ||
        o == 'ontarget';
  }

  factory AdvancedShot.fromJson(Map<String, dynamic> j) => AdvancedShot(
    minute: _i(j['minute']),
    side: _side(j['side']) ?? 'home',
    player: _sn(j['player']) ?? _sn(_map(j['player'])['name']),
    x: (_d(j['x']) ?? 0).clamp(0, 100).toDouble(),
    y: (_d(j['y']) ?? 50).clamp(0, 100).toDouble(),
    xg: _d(j['xg']),
    xgot: _d(j['xgot'] ?? j['xGOT']),
    outcome: _sn(j['outcome']) ?? _sn(j['result']),
  );
}

class MomentumPoint {
  const MomentumPoint({required this.minute, required this.value});
  final int minute;

  /// Signed momentum: positive = home pressure, negative = away pressure.
  final double value;

  factory MomentumPoint.fromJson(Map<String, dynamic> j) =>
      MomentumPoint(minute: _i(j['minute']) ?? 0, value: _d(j['value']) ?? 0);
}

class PlayerRating {
  const PlayerRating({
    required this.player,
    required this.side,
    this.rating,
    this.minutes,
  });
  final String player;

  /// 'home' | 'away'
  final String side;
  final double? rating;
  final int? minutes;

  bool get isHome => side == 'home';

  factory PlayerRating.fromJson(Map<String, dynamic> j) => PlayerRating(
    player: _sn(j['player']) ?? _sn(_map(j['player'])['name']) ?? '',
    side: _side(j['side']) ?? 'home',
    rating: _d(j['rating']),
    minutes: _i(j['minutes']),
  );
}

class HeatCell {
  const HeatCell({required this.x, required this.y, required this.value});

  /// Cell position as sent: normally a column/row index within the grid,
  /// but a 0..100 normalized position is also accepted (see [col]/[row]).
  final double x;
  final double y;
  final double value;

  int col(int cols) => _index(x, cols);
  int row(int rows) => _index(y, rows);

  static int _index(double v, int count) {
    if (count <= 1) return 0;
    // Values beyond the grid size are treated as 0..100 normalized.
    final idx = v > count - 1 ? (v / 100 * count).floor() : v.round();
    return idx.clamp(0, count - 1);
  }

  factory HeatCell.fromJson(Map<String, dynamic> j) => HeatCell(
    x: _d(j['x']) ?? 0,
    y: _d(j['y']) ?? 0,
    value: _d(j['value'] ?? j['count'] ?? j['intensity']) ?? 0,
  );
}

class PlayerHeatmap {
  const PlayerHeatmap({
    required this.player,
    required this.side,
    this.cells = const [],
  });
  final String player;

  /// 'home' | 'away'
  final String side;
  final List<HeatCell> cells;

  bool get isHome => side == 'home';

  factory PlayerHeatmap.fromJson(Map<String, dynamic> j) => PlayerHeatmap(
    player: _sn(j['player']) ?? _sn(_map(j['player'])['name']) ?? '',
    side: _side(j['side']) ?? 'home',
    cells: [for (final c in _maps(j['cells'])) HeatCell.fromJson(c)],
  );
}

/// Team/player touch heatmap. Cells run own-goal left -> attacked-goal
/// right for each side. Post-match data only (may land hours after FT).
class HeatmapData {
  const HeatmapData({
    this.source,
    this.cols = 16,
    this.rows = 12,
    this.home = const [],
    this.away = const [],
    this.players = const [],
  });
  final String? source;
  final int cols;
  final int rows;
  final List<HeatCell> home;
  final List<HeatCell> away;
  final List<PlayerHeatmap> players;

  bool get isEmpty => home.isEmpty && away.isEmpty && players.isEmpty;

  List<HeatCell> cellsFor(String side) => side == 'away' ? away : home;
  List<PlayerHeatmap> playersFor(String side) =>
      players.where((p) => p.side == side && p.cells.isNotEmpty).toList();

  factory HeatmapData.fromJson(Map<String, dynamic> j) => HeatmapData(
    source: _sn(j['source']),
    cols: (_i(j['cols']) ?? 16).clamp(1, 64),
    rows: (_i(j['rows']) ?? 12).clamp(1, 64),
    home: [for (final c in _maps(j['home'])) HeatCell.fromJson(c)],
    away: [for (final c in _maps(j['away'])) HeatCell.fromJson(c)],
    players: [
      for (final p in _maps(j['players']))
        if ((_sn(p['player']) ?? '').isNotEmpty) PlayerHeatmap.fromJson(p),
    ],
  );
}

/// Why advanced data is missing, classified from the backend `reason`
/// string (unknown reasons degrade to [unknown]; flags decide the rest).
enum AdvancedReason {
  notConfigured,
  noMatch,
  unsupportedLeague,
  notFinished,
  unknown,
}

AdvancedReason advancedReasonFrom(String? raw) {
  final r = (raw ?? '').toLowerCase();
  if (r.isEmpty) return AdvancedReason.unknown;
  if (r.contains('config') || r.contains('not_connected')) {
    return AdvancedReason.notConfigured;
  }
  if (r.contains('unsupported') || r.contains('league')) {
    return AdvancedReason.unsupportedLeague;
  }
  if (r.contains('not_finished') ||
      r.contains('not finished') ||
      r.contains('after_match') ||
      r.contains('pending')) {
    return AdvancedReason.notFinished;
  }
  if (r.contains('no_match') ||
      r.contains('not_found') ||
      r.contains('unmatched') ||
      r.contains('no match')) {
    return AdvancedReason.noMatch;
  }
  return AdvancedReason.unknown;
}

/// Response of GET /v1/match/advanced (BSD live shot map/momentum/ratings +
/// PitchAPI post-match heatmap, merged by the backend).
class AdvancedMatch {
  const AdvancedMatch({
    this.configuredBsd = false,
    this.configuredPitchapi = false,
    this.matchedBsd = false,
    this.matchedPitchapi = false,
    this.reason,
    this.shots = const [],
    this.momentum = const [],
    this.ratings = const [],
    this.heatmap,
    this.xgHome,
    this.xgAway,
    this.sourcesUsed = const [],
  });

  final bool configuredBsd;
  final bool configuredPitchapi;
  final bool matchedBsd;
  final bool matchedPitchapi;
  final String? reason;
  final List<AdvancedShot> shots;
  final List<MomentumPoint> momentum;
  final List<PlayerRating> ratings;
  final HeatmapData? heatmap;
  final double? xgHome;
  final double? xgAway;
  final List<String> sourcesUsed;

  bool get anyConfigured => configuredBsd || configuredPitchapi;
  bool get anyMatched => matchedBsd || matchedPitchapi;
  AdvancedReason get reasonKind => advancedReasonFrom(reason);

  /// Team xG total: backend value when sent, else the sum of shot xG
  /// (same real data, just added up). Null when neither exists.
  double? xgFor(String side) {
    final sent = side == 'away' ? xgAway : xgHome;
    if (sent != null) return sent;
    final sideShots = shots.where((s) => s.side == side && s.xg != null);
    if (sideShots.isEmpty) return null;
    return sideShots.fold<double>(0, (a, s) => a + s.xg!);
  }

  factory AdvancedMatch.fromJson(Map<String, dynamic> j) {
    final configured = _map(j['configured']);
    final matched = _map(j['matched']);
    final xg = _map(j['xg']);
    final heat = j['heatmap'];
    return AdvancedMatch(
      configuredBsd: _b(configured['bsd']),
      configuredPitchapi: _b(configured['pitchapi']),
      matchedBsd: _b(matched['bsd']),
      matchedPitchapi: _b(matched['pitchapi']),
      reason: _sn(j['reason']),
      shots: [for (final s in _maps(j['shots'])) AdvancedShot.fromJson(s)],
      momentum: [
        for (final m in _maps(j['momentum'])) MomentumPoint.fromJson(m),
      ]..sort((a, b) => a.minute.compareTo(b.minute)),
      ratings: [
        for (final r in _maps(j['ratings']))
          if ((_sn(r['player']) ?? '').isNotEmpty) PlayerRating.fromJson(r),
      ],
      heatmap: heat is Map
          ? HeatmapData.fromJson(Map<String, dynamic>.from(heat))
          : null,
      xgHome: _d(xg['home']),
      xgAway: _d(xg['away']),
      sourcesUsed: [
        for (final s in (j['sourcesUsed'] as List? ?? const []))
          if ('$s'.trim().isNotEmpty) '$s'.trim(),
      ],
    );
  }
}
