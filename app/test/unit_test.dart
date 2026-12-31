import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gol_be_gol/core/format.dart';
import 'package:gol_be_gol/data/models.dart';
import 'package:gol_be_gol/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  group('Jalali conversion', () {
    test('known dates', () {
      // 2026-12-30 = 9 Dey 1405; 2024-03-20 = 1 Farvardin 1403.
      expect(gregorianToJalali(2026, 12, 30), const JalaliDate(1405, 10, 9));
      expect(gregorianToJalali(2024, 3, 20), const JalaliDate(1403, 1, 1));
      expect(gregorianToJalali(2025, 3, 21), const JalaliDate(1404, 1, 1));
      expect(gregorianToJalali(2023, 9, 23), const JalaliDate(1402, 7, 1));
    });

    test('display date jalali vs gregorian', () {
      final d = DateTime(2026, 12, 30);
      expect(displayDate(d, fa: true, jalali: true), '۹ دی ۱۴۰۵');
      expect(displayDate(d, fa: false, jalali: false), '30 December 2026');
      expect(shortDate(d, fa: true, jalali: true), '۹ دی');
    });
  });

  group('Persian digits', () {
    test('converts only in fa', () {
      expect(digits(1234567890, fa: true), '۱۲۳۴۵۶۷۸۹۰');
      expect(digits('56', fa: true), '۵۶');
      expect(digits(56, fa: false), '56');
      expect(two(5, fa: true), '۰۵');
    });

    test('kickoff time in Tehran', () {
      final utc = DateTime.utc(2026, 12, 30, 19, 30);
      expect(kickoffTime(utc, tz: tzById('tehran'), fa: true), '۲۳:۰۰');
      expect(kickoffTime(utc, tz: tzById('utc'), fa: false), '19:30');
      expect(kickoffTime(null, tz: tzById('tehran'), fa: false), '--:--');
    });
  });

  group('Parsing real backend payloads', () {
    test('fixtures grouped by league', () {
      final j = fixture('fixtures.json');
      final groups = [
        for (final g in j['leagues'] as List)
          LeagueGroup.fromJson(Map<String, dynamic>.from(g as Map)),
      ];
      expect(groups, isNotEmpty);
      final match = groups.first.matches.first;
      expect(match.id, isNotEmpty);
      expect(match.home.name, isNotEmpty);
      expect(match.kickoffUtc, isNotNull);
      expect(match.kickoffUtc!.isUtc, isTrue);
    });

    test('live matches', () {
      final j = fixture('live.json');
      final matches = [
        for (final m in j['matches'] as List)
          Match.fromJson(Map<String, dynamic>.from(m as Map)),
      ];
      expect(matches, isNotEmpty);
      expect(matches.first.isLive, isTrue);
      expect(matches.first.hasScore, isTrue);
    });

    test('standings rows', () {
      final j = fixture('standings.json');
      final rows = [
        for (final r in j['rows'] as List)
          StandingRow.fromJson(Map<String, dynamic>.from(r as Map)),
      ];
      expect(rows.length, greaterThan(10));
      expect(rows.first.position, 1);
      expect(rows.first.points, greaterThan(0));
      expect(rows.first.team.nameFa, isNotNull);
    });

    test('match detail: events, lineups, stats', () {
      final detail = MatchDetail.fromJson(fixture('match.json'));
      expect(detail.match.home.name, isNotEmpty);
      expect(detail.events, isNotEmpty);
      expect(detail.events.first.type, 'goal');
      expect(detail.lineups.home.length, 11);
      expect(detail.lineups.away.length, 11);
      expect(detail.lineups.homeFormation, isNotNull);
      expect(detail.stats, isNotEmpty);
      expect(detail.stats.first.homeNum, isA<double>());
    });

    test('search results', () {
      final results = SearchResults.fromJson(fixture('search.json'));
      expect(results.teams, isNotEmpty);
      expect(results.teams.first.name, contains('Arsenal'));
    });

    test('leagues list', () {
      final j = fixture('leagues.json');
      final leagues = [
        for (final l in j['leagues'] as List)
          LeagueRef.fromJson(Map<String, dynamic>.from(l as Map)),
      ];
      expect(leagues.length, 7);
      expect(leagues.first.nameFa, 'لیگ برتر خلیج فارس');
    });

    test('defensive parsing of junk', () {
      final m = Match.fromJson(const {'id': 'x'});
      expect(m.status, MatchStatus.unknown);
      expect(m.homeScore, isNull);
      expect(LeagueDetail.fromJson(const {}).standings, isEmpty);
      expect(TeamDetail.fromJson(const {}).players, isEmpty);
    });

    test('league/team new-endpoint shapes', () {
      final league = LeagueDetail.fromJson({
        'league': {
          'id': 'l1',
          'name': 'Premier League',
          'nameFa': 'لیگ برتر انگلیس',
        },
        'standings': [
          {
            'position': 1,
            'team': {'id': 't1', 'name': 'Arsenal FC'},
            'played': 17,
            'won': 11,
            'drawn': 5,
            'lost': 1,
            'gf': 29,
            'ga': 15,
            'gd': 14,
            'points': 38,
          },
        ],
        'fixturesPast': [],
        'fixturesUpcoming': [],
        'topScorers': [
          {
            'player': {'id': 'p1', 'name': 'E. Haaland'},
            'team': {'id': 't2', 'name': 'Manchester City'},
            'goals': 19,
            'assists': 4,
          },
        ],
      });
      expect(league.topScorers.first.goals, 19);
      expect(league.standings.first.points, 38);

      final team = TeamDetail.fromJson({
        'team': {
          'id': 't1',
          'name': 'Arsenal FC',
          'nameFa': 'آرسنال',
          'country': 'England',
          'founded': 1886,
          'venue': 'Emirates Stadium',
        },
        'players': [
          {
            'id': 'p1',
            'name': 'Bukayo Saka',
            'position': 'Forwards',
            'number': 7,
            'age': 25,
            'nationality': 'England',
          },
        ],
        'fixtures': [],
        'results': [],
        'stats': {'wins': 11},
      });
      expect(team.founded, 1886);
      expect(team.players.first.number, 7);
      expect(team.stats['wins'], '11');
    });
  });

  group('Store: favorites, spoiler, settings', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('favorite team/league toggle persists', () async {
      final state = await AppState.load();
      const team = TeamRef(id: 't1', name: 'Arsenal FC', nameFa: 'آرسنال');
      await state.toggleFavTeam(team);
      expect(state.isFavTeam('t1'), isTrue);
      final reloaded = await AppState.load();
      expect(reloaded.isFavTeam('t1'), isTrue);
      expect(reloaded.favTeams.first.nameFa, 'آرسنال');
      await reloaded.toggleFavTeam(team);
      expect(reloaded.isFavTeam('t1'), isFalse);
    });

    test('notify match toggle', () async {
      final state = await AppState.load();
      const match = Match(
        id: 'm1',
        leagueId: 'l1',
        leagueName: 'Premier League',
        home: TeamRef(id: 't1', name: 'A'),
        away: TeamRef(id: 't2', name: 'B'),
        status: MatchStatus.scheduled,
      );
      expect(await state.toggleNotifyMatch(match), isTrue);
      expect(state.isNotifyMatch('m1'), isTrue);
      expect(await state.toggleNotifyMatch(match), isFalse);
    });

    test('spoiler-free hides until revealed', () async {
      final state = await AppState.load();
      expect(state.scoreHidden('m1'), isFalse);
      await state.setSpoilerFree(true);
      expect(state.scoreHidden('m1'), isTrue);
      state.reveal('m1');
      expect(state.scoreHidden('m1'), isFalse);
      expect(state.scoreHidden('m2'), isTrue);
      await state.setSpoilerFree(false);
      await state.setSpoilerFree(true);
      expect(state.scoreHidden('m1'), isTrue, reason: 'reveals reset');
    });

    test('settings persist', () async {
      final state = await AppState.load();
      await state.setLang('en');
      await state.setTz('dubai');
      await state.setJalali(false);
      final reloaded = await AppState.load();
      expect(reloaded.lang, 'en');
      expect(reloaded.tzId, 'dubai');
      expect(reloaded.jalali, isFalse);
    });

    test('fixtures cache round-trip', () async {
      final cache = await FixturesCache.load();
      const group = LeagueGroup(
        league: LeagueRef(id: 'l1', name: 'Premier League'),
        matches: [
          Match(
            id: 'm1',
            leagueId: 'l1',
            leagueName: 'Premier League',
            home: TeamRef(id: 't1', name: 'A'),
            away: TeamRef(id: 't2', name: 'B'),
            homeScore: 2,
            awayScore: 1,
            status: MatchStatus.finished,
          ),
        ],
      );
      await cache.save('2026-12-30', [group]);
      final read = cache.read('2026-12-30');
      expect(read, isNotNull);
      expect(read!.groups.first.matches.first.homeScore, 2);
      expect(cache.read('2020-01-01'), isNull);
    });
  });
}
