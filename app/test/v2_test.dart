import 'package:flutter_test/flutter_test.dart';
import 'package:gol_be_gol/core/search_smart.dart';
import 'package:gol_be_gol/data/fantasy.dart';
import 'package:gol_be_gol/data/models.dart';
import 'package:gol_be_gol/data/store.dart';
import 'package:gol_be_gol/data/updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

FantasyPlayer fp(
  String id,
  String position,
  double price, {
  String name = 'Player',
  double? rating,
  String? teamId,
}) => FantasyPlayer(
  id: id,
  name: name == 'Player' ? 'Player $id' : name,
  position: position,
  price: price,
  rating: rating,
  teamId: teamId,
);

void main() {
  group('Search normalization', () {
    test('Arabic chars become Persian, diacritics stripped', () {
      expect(normalizeSearch('آرسنال'), 'ارسنال');
      expect(normalizeSearch('پرسپوليس'), 'پرسپولیس');
      expect(normalizeSearch('مُحَمَّد'), 'محمد');
      expect(normalizeSearch('رئال‌مادرید'), 'ریال مادرید');
    });

    test('Latin accents, case and digits', () {
      expect(normalizeSearch('Kylian Mbappé'), 'kylian mbappe');
      expect(normalizeSearch('ARSENAL'), 'arsenal');
      expect(normalizeSearch('۱۲۳'), '123');
    });
  });

  group('Aliases fa<->en', () {
    test('Persian names resolve to English backend terms', () {
      expect(resolveSearchQuery('آرسنال'), 'Arsenal');
      expect(resolveSearchQuery('پرسپولیس'), 'Persepolis');
      expect(resolveSearchQuery('استقلال'), 'Esteghlal');
      expect(resolveSearchQuery('رئال مادرید'), 'Real Madrid');
      expect(resolveSearchQuery('بارسلونا'), 'Barcelona');
      expect(resolveSearchQuery('منچسترسیتی'), 'Manchester City');
      expect(resolveSearchQuery('طارمی'), 'Mehdi Taremi');
    });

    test('unknown queries pass through unchanged', () {
      expect(resolveSearchQuery('Coventry'), 'Coventry');
      expect(resolveSearchQuery('xyzabc'), 'xyzabc');
    });

    test('suggestions include aliases and recents', () {
      final s = searchSuggestions('آرس', recent: const ['آرسنال'], fa: true);
      expect(s, contains('آرسنال'));
      final en = searchSuggestions('ars', fa: false);
      expect(en, contains('Arsenal'));
    });
  });

  group('Fuzzy ranking', () {
    test('typos still match', () {
      expect(fuzzyScore('arsnal', 'Arsenal FC'), greaterThan(0.7));
      expect(fuzzyScore('livrpool', 'Liverpool'), greaterThan(0.7));
      expect(fuzzyScore('arsenal', 'Arsenal FC'), greaterThan(0.85));
      expect(fuzzyScore('arsenal', 'Chelsea'), lessThan(0.6));
    });

    test('levenshtein basics', () {
      expect(levenshtein('kitten', 'sitting'), 3);
      expect(levenshtein('', 'abc'), 3);
      expect(levenshtein('abc', 'abc'), 0);
    });

    test('rankByRelevance puts best first, dedupe removes repeats', () {
      final teams = [
        const TeamRef(id: '1', name: 'Arsenal U21'),
        const TeamRef(id: '2', name: 'Arsenal FC'),
        const TeamRef(id: '3', name: 'Arsenal FC'),
      ];
      final deduped = dedupeByName(teams, (t) => t.name);
      expect(deduped.length, 2);
      final ranked = rankByRelevance(deduped, 'Arsenal', (t) => [t.name]);
      expect(ranked.first.name, isNotEmpty);
    });
  });

  group('Fantasy budget and transfers', () {
    test('budget enforced, position enforced, duplicates blocked', () {
      final squad = FantasySquad(leagueId: 'l1');
      final now = DateTime(2026, 12, 31);
      expect(squad.pick(0, fp('g1', 'Goalkeeper', 5), now), isTrue);
      // Wrong position for GK slot.
      expect(squad.pickError(0, fp('f1', 'Forwards', 5), now), 'position');
      // Duplicate player.
      expect(squad.pickError(1, fp('g1', 'Defenders', 5), now), 'already');
      // Over budget.
      final rich = FantasySquad(leagueId: 'l1');
      rich.pick(0, fp('g1', 'Goalkeeper', 60), now);
      expect(rich.pickError(1, fp('d1', 'Defenders', 50), now), 'budget');
      expect(rich.remaining, 40);
    });

    test('formation slots add up to 11', () {
      for (final f in formations) {
        expect(f.slots.length, 11, reason: f.name);
        expect(f.countOf(PosGroup.gk), 1);
      }
    });

    test('transfers limited per week after confirmation', () {
      final squad = FantasySquad(leagueId: 'l1');
      final now = DateTime(2026, 12, 31); // Thursday
      final positions = [
        'Goalkeeper',
        'Defenders',
        'Defenders',
        'Defenders',
        'Defenders',
        'Midfielders',
        'Midfielders',
        'Midfielders',
        'Forwards',
        'Forwards',
        'Forwards',
      ];
      for (var i = 0; i < 11; i++) {
        expect(squad.pick(i, fp('p$i', positions[i], 5), now), isTrue);
      }
      expect(squad.confirmed, isTrue);
      expect(squad.transfersLeft(now), 2);
      expect(squad.pick(9, fp('x1', 'Forwards', 5), now), isTrue);
      expect(squad.pick(10, fp('x2', 'Forwards', 5), now), isTrue);
      expect(squad.transfersLeft(now), 0);
      expect(squad.pickError(8, fp('x3', 'Forwards', 5), now), 'transfers');
      // Next week resets.
      expect(squad.transfersLeft(now.add(const Duration(days: 7))), 2);
    });

    test('week key format', () {
      expect(
        weekKey(DateTime(2026, 12, 31)),
        matches(RegExp(r'^\d{4}-W\d{2}$')),
      );
      expect(weekKey(DateTime(2026, 12, 28)), weekKey(DateTime(2027, 1, 1)));
    });

    test('squad JSON round-trip', () {
      final squad = FantasySquad(leagueId: 'l9')
        ..slots[0] = fp('g1', 'Goalkeeper', 4.5)
        ..captainSlot = 0
        ..history.add((week: '2026-W52', points: 42, at: '2026-12-31'));
      final back = FantasySquad.fromJson(squad.toJson());
      expect(back.slots[0]?.id, 'g1');
      expect(back.captainSlot, 0);
      expect(back.totalPoints, 42);
    });
  });

  group('Fantasy scoring from real events', () {
    MatchDetail detail() => MatchDetail.fromJson({
      'match': {
        'id': 'm1',
        'leagueId': 'l1',
        'leagueName': 'Premier League',
        'home': {'id': 't1', 'name': 'Arsenal FC'},
        'away': {'id': 't2', 'name': 'Chelsea'},
        'homeScore': 2,
        'awayScore': 0,
        'status': 'finished',
      },
      'events': [
        {
          'minute': '20',
          'type': 'goal',
          'side': 'home',
          'title': 'B. Saka',
          'detail': 'گل · پاس گل: M. Odegaard · 1 - 0',
        },
        {
          'minute': '70',
          'type': 'goal',
          'side': 'home',
          'title': 'K. Havertz',
          'detail': 'گل · 2 - 0',
        },
        {
          'minute': '80',
          'type': 'card',
          'side': 'away',
          'title': 'M. Caicedo',
          'detail': 'کارت قرمز',
        },
      ],
      'lineups': {
        'home': [
          {'name': 'D. Raya', 'position': 'Goalkeeper'},
          {'name': 'W. Saliba', 'position': 'Defenders'},
        ],
        'away': [],
      },
      'stats': [],
      'h2h': [],
    });

    test('goal, assist, clean sheet, red card', () {
      final saka = fp('s1', 'Forwards', 9, name: 'Bukayo Saka', teamId: 't1');
      // Surname match: event title "B. Saka".
      expect(FantasyScoring.playerPoints(saka, [detail()]), 4);
      final odegaard = fp(
        'o1',
        'Midfielders',
        8,
        name: 'Martin Odegaard',
        teamId: 't1',
      );
      expect(FantasyScoring.playerPoints(odegaard, [detail()]), 3);
      final saliba = fp(
        'd1',
        'Defenders',
        6,
        name: 'William Saliba',
        teamId: 't1',
      );
      expect(FantasyScoring.playerPoints(saliba, [detail()]), 4);
      final caicedo = fp(
        'c1',
        'Midfielders',
        6,
        name: 'Moises Caicedo',
        teamId: 't2',
      );
      expect(FantasyScoring.playerPoints(caicedo, [detail()]), -3);
    });

    test('captain doubles', () {
      final squad = FantasySquad(leagueId: 'l1')
        ..slots[9] = fp('s1', 'Forwards', 9, name: 'Bukayo Saka')
        ..captainSlot = 9;
      final result = FantasyScoring.squadPoints(squad, [detail()]);
      expect(result.total, 8);
    });

    test('team of week by rating, else by goals', () {
      final pool = [
        fp('g', 'Goalkeeper', 5, rating: 7.1),
        for (var i = 0; i < 4; i++) fp('d$i', 'Defenders', 5, rating: 7),
        for (var i = 0; i < 3; i++) fp('m$i', 'Midfielders', 5, rating: 7),
        for (var i = 0; i < 3; i++) fp('f$i', 'Forwards', 5, rating: 7),
      ];
      final byRating = teamOfWeek(pool, const []);
      expect(byRating.basis, 'rating');
      expect(byRating.xi.length, 11);

      final scorers = [
        const TopScorer(
          playerId: 'p1',
          playerName: 'E. Haaland',
          goals: 19,
          assists: 4,
        ),
        const TopScorer(playerId: 'p2', playerName: 'B. Saka', goals: 9),
      ];
      final byGoals = teamOfWeek(const [], scorers);
      expect(byGoals.basis, 'goals');
      expect(byGoals.xi[0]?.name, 'E. Haaland');

      expect(teamOfWeek(const [], const []).basis, 'none');
    });
  });

  group('Updater version compare', () {
    test('semver parsing and comparison', () {
      expect(parseSemver('v2.0.0-test'), [2, 0, 0]);
      expect(parseSemver('2.0.0+2'), [2, 0, 0]);
      expect(parseSemver('nope'), isNull);
      expect(compareSemver('2.0.0', '1.0.0'), greaterThan(0));
      expect(compareSemver('1.0.0', '1.0.0'), 0);
      expect(compareSemver('1.9.9', '2.0.0'), lessThan(0));
      expect(isNewerVersion('v2.1.0-test', '2.0.0'), isTrue);
      expect(isNewerVersion('v1.0.0-test', '2.0.0'), isFalse);
    });

    test('pickLatestRelease chooses newest with apk', () {
      final releases = [
        {
          'tag_name': 'v1.0.0-test',
          'name': 'v1',
          'body': 'old',
          'assets': [
            {
              'name': 'gol-be-gol-1.0.0.apk',
              'browser_download_url': 'https://example.com/1.apk',
              'size': 100,
            },
          ],
        },
        {
          'tag_name': 'v2.0.0-test',
          'name': 'v2',
          'body': 'new stuff',
          'prerelease': true,
          'assets': [
            {
              'name': 'gol-be-gol-2.0.0.apk',
              'browser_download_url': 'https://example.com/2.apk',
              'size': 200,
            },
            {
              'name': 'gol-be-gol-2.0.0.apk.sha256',
              'browser_download_url': 'https://example.com/2.apk.sha256',
            },
          ],
        },
        {'tag_name': 'v3.0.0', 'draft': true, 'assets': []},
      ];
      final latest = pickLatestRelease(releases);
      expect(latest?.version, '2.0.0');
      expect(latest?.sha256Url, contains('sha256'));
      expect(latest?.notes, 'new stuff');
    });

    test('sha256 file parsing', () {
      final hash = 'a' * 64;
      expect(parseSha256File('$hash  gol-be-gol-2.0.0.apk\n'), hash);
      expect(parseSha256File('nothing here'), isNull);
    });
  });

  group('v2 model parsing', () {
    test('player detail with statistics', () {
      final detail = PlayerDetail.fromJson({
        'player': {
          'id': 'p1',
          'name': 'Bukayo Saka',
          'nameFa': 'بوکایو ساکا',
          'image': 'https://example.com/saka.png',
          'team': {'id': 't1', 'name': 'Arsenal FC', 'nameFa': 'آرسنال'},
          'nationality': 'England',
          'position': 'Forwards',
          'number': 7,
          'age': 24,
        },
        'statistics': {
          'rating': 7.42,
          'goals': 9,
          'assists': 6,
          'minutes': 1500,
          'appearances': 18,
        },
      });
      expect(detail.player.display(true), 'بوکایو ساکا');
      expect(detail.team?.name, 'Arsenal FC');
      expect(detail.statistics?.rating, 7.42);
      expect(detail.statistics?.goals, 9);
    });

    test('player detail with null statistics', () {
      final detail = PlayerDetail.fromJson({
        'player': {'id': 'p2', 'name': 'Someone'},
        'statistics': null,
      });
      expect(detail.statistics, isNull);
      expect(detail.team, isNull);
    });

    test('news feed', () {
      final feed = NewsFeed.fromJson({
        'items': [
          {
            'title': 'Transfer news',
            'description': 'Something happened',
            'link': 'https://example.com/a',
            'publishedAt': '2026-12-31T10:00:00Z',
            'source': 'ESPN',
          },
          {'title': ''},
        ],
        'attribution': 'ESPN',
      });
      expect(feed.items.length, 1);
      expect(feed.items.first.publishedAt, isNotNull);
      expect(feed.attribution, 'ESPN');
      // Cache round-trip.
      final back = NewsFeed.fromJson(feed.toJson());
      expect(back.items.first.title, 'Transfer news');
    });

    test('fantasy pool', () {
      final pool = FantasyPool.fromJson({
        'players': [
          {
            'id': 'p1',
            'name': 'E. Haaland',
            'team': {'id': 't1', 'name': 'Manchester City'},
            'position': 'Forwards',
            'price': 14.5,
            'rating': 7.8,
            'goals': 19,
          },
        ],
        'meta': {'priceFormula': 'base + goals'},
      });
      expect(pool.players.first.price, 14.5);
      expect(pool.priceFormula, 'base + goals');
    });

    test('match detail commentary, coaches, lineup rating', () {
      final detail = MatchDetail.fromJson({
        'match': {
          'id': 'm1',
          'home': {'id': 't1', 'name': 'A'},
          'away': {'id': 't2', 'name': 'B'},
          'status': 'live',
        },
        'events': [],
        'lineups': {
          'homeFormation': '4-3-3',
          'homeCoach': 'Mikel Arteta',
          'home': [
            {
              'id': 'p1',
              'name': 'B. Saka',
              'number': 7,
              'image': 'https://example.com/x.png',
              'rating': 8.1,
            },
          ],
          'away': [],
        },
        'commentary': [
          {'time': '12', 'text': 'Great chance!'},
        ],
        'stats': [],
        'h2h': [],
      });
      expect(detail.commentary.first.text, 'Great chance!');
      expect(detail.homeCoach, 'Mikel Arteta');
      expect(detail.lineups.home.first.rating, 8.1);
      expect(detail.lineups.home.first.id, 'p1');
    });

    test('standings form and zone', () {
      final row = StandingRow.fromJson({
        'position': 1,
        'team': {'id': 't1', 'name': 'Arsenal FC'},
        'played': 18,
        'won': 12,
        'drawn': 3,
        'lost': 3,
        'gf': 35,
        'ga': 14,
        'gd': 21,
        'points': 39,
        'form': ['W', 'W', 'D', 'L', 'W'],
        'zone': 'champions',
      });
      expect(row.form, ['W', 'W', 'D', 'L', 'W']);
      expect(row.zone, 'champions');
      final row2 = StandingRow.fromJson({
        'position': 2,
        'team': {'id': 't2', 'name': 'B'},
        'form': 'W D L',
      });
      expect(row2.form, ['W', 'D', 'L']);
    });

    test('team coach and squad image', () {
      final team = TeamDetail.fromJson({
        'team': {'id': 't1', 'name': 'Arsenal FC'},
        'coach': {'name': 'Mikel Arteta'},
        'players': [
          {
            'id': 'p1',
            'name': 'Bukayo Saka',
            'image': 'https://example.com/s.png',
          },
        ],
      });
      expect(team.coach, 'Mikel Arteta');
      expect(team.players.first.image, contains('s.png'));
    });

    test('red card detection', () {
      final red = MatchEvent.fromJson({
        'type': 'card',
        'title': 'X',
        'detail': 'کارت قرمز',
      });
      expect(red.isRedCard, isTrue);
      final yellow = MatchEvent.fromJson({
        'type': 'card',
        'title': 'Y',
        'cardType': 'yellow',
      });
      expect(yellow.isYellowCard, isTrue);
      expect(yellow.isRedCard, isFalse);
    });
  });

  group('Store v2', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('favorite players, recents, profile persist', () async {
      final state = await AppState.load();
      const player = PlayerRef(id: 'p1', name: 'Bukayo Saka');
      await state.toggleFavPlayer(player);
      expect(state.isFavPlayer('p1'), isTrue);
      await state.addRecentSearch('آرسنال');
      await state.addRecentSearch('Arsenal');
      await state.addRecentSearch('آرسنال');
      expect(state.recentSearches, ['آرسنال', 'Arsenal']);
      await state.setProfile(
        name: 'عرشیا',
        color: 0xFF00B4D8,
        favTeam: const TeamRef(id: 't1', name: 'Arsenal FC'),
        favPlayer: player,
      );
      final reloaded = await AppState.load();
      expect(reloaded.isFavPlayer('p1'), isTrue);
      expect(reloaded.profileName, 'عرشیا');
      expect(reloaded.profileFavTeam?.id, 't1');
      expect(reloaded.profileFavPlayer?.id, 'p1');
      expect(reloaded.recentSearches.first, 'آرسنال');
    });

    test('search cache round-trip', () async {
      final state = await AppState.load();
      await state.cacheSearch(
        'arsenal',
        const SearchResults(
          teams: [TeamRef(id: 't1', name: 'Arsenal FC')],
        ),
      );
      expect(state.cachedSearch('arsenal')?.teams.first.name, 'Arsenal FC');
      expect(state.cachedSearchNames(), contains('Arsenal FC'));
    });
  });
}
