import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gol_be_gol/core/theme.dart';
import 'package:gol_be_gol/data/api.dart';
import 'package:gol_be_gol/data/models.dart';
import 'package:gol_be_gol/data/store.dart';
import 'package:gol_be_gol/ui/advanced_tabs.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> advancedFixture() => {
  'configured': {'bsd': true, 'pitchapi': true},
  'matched': {'bsd': true, 'pitchapi': true},
  'reason': null,
  'shots': [
    {
      'minute': 23,
      'side': 'home',
      'player': 'Bukayo Saka',
      'x': 88,
      'y': 46,
      'xg': 0.42,
      'xgot': 0.71,
      'outcome': 'goal',
    },
    {
      'minute': 51,
      'side': 'away',
      'player': 'Cole Palmer',
      'x': 79,
      'y': 58,
      'xg': 0.11,
      'xgot': null,
      'outcome': 'saved',
    },
    {
      'minute': 67,
      'side': 'home',
      'player': 'Declan Rice',
      'x': 72,
      'y': 40,
      'xg': 0.05,
      'outcome': 'off_target',
    },
  ],
  'momentum': [
    {'minute': 5, 'value': 0.6},
    {'minute': 30, 'value': -0.4},
    {'minute': 70, 'value': 0.9},
    {'minute': 88, 'value': -0.2},
  ],
  'ratings': [
    {'player': 'Declan Rice', 'side': 'home', 'rating': 7.2, 'minutes': 90},
    {'player': 'Bukayo Saka', 'side': 'home', 'rating': 8.4, 'minutes': 84},
    {'player': 'Cole Palmer', 'side': 'away', 'rating': 7.9, 'minutes': 90},
  ],
  'heatmap': {
    'source': 'pitchapi',
    'cols': 16,
    'rows': 12,
    'home': [
      {'x': 12, 'y': 5, 'value': 9},
      {'x': 13, 'y': 6, 'value': 14},
      {'x': 8, 'y': 6, 'value': 4},
    ],
    'away': [
      {'x': 11, 'y': 6, 'value': 7},
      {'x': 6, 'y': 4, 'value': 3},
    ],
    'players': [
      {
        'player': 'Bukayo Saka',
        'side': 'home',
        'cells': [
          {'x': 13, 'y': 3, 'value': 11},
          {'x': 14, 'y': 4, 'value': 6},
        ],
      },
    ],
  },
  'xg': {'home': 1.85, 'away': 0.92},
  'sourcesUsed': ['bsd', 'pitchapi'],
};

Match testMatch({
  MatchStatus status = MatchStatus.finished,
  String country = 'England',
}) => Match(
  id: 'm1',
  leagueId: 'l1',
  leagueName: 'Premier League',
  country: country,
  home: const TeamRef(id: 't1', name: 'Arsenal', nameFa: 'آرسنال'),
  away: const TeamRef(id: 't2', name: 'Chelsea', nameFa: 'چلسی'),
  homeScore: 2,
  awayScore: 1,
  status: status,
  kickoffUtc: DateTime.utc(2026, 12, 30, 20),
);

Future<Widget> wrap(Widget child, {bool spoiler = false}) async {
  SharedPreferences.setMockInitialValues({
    'lang': 'en',
    'spoilerFree': spoiler,
  });
  final state = await AppState.load();
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: golTheme(dark: true),
      locale: const Locale('en'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

Widget tab(
  AdvancedSection section,
  AdvancedMatch data, {
  Match? match,
  bool spoilerHidden = false,
  VoidCallback? onReveal,
}) => AdvancedTabView(
  match: match ?? testMatch(),
  section: section,
  data: data,
  loading: false,
  error: false,
  spoilerHidden: spoilerHidden,
  onReveal: onReveal ?? () {},
  onEnsureLoaded: () {},
  onRetry: () {},
);

void main() {
  group('AdvancedMatch parsing', () {
    test('full BSD+PitchAPI payload', () {
      final data = AdvancedMatch.fromJson(advancedFixture());
      expect(data.anyConfigured, isTrue);
      expect(data.anyMatched, isTrue);
      expect(data.shots, hasLength(3));
      expect(data.shots.first.isGoal, isTrue);
      expect(data.shots.first.xg, 0.42);
      expect(data.shots[1].isOnTarget, isTrue);
      expect(data.momentum, hasLength(4));
      expect(data.ratings, hasLength(3));
      expect(data.heatmap, isNotNull);
      expect(data.heatmap!.cols, 16);
      expect(data.heatmap!.players.single.player, 'Bukayo Saka');
      expect(data.xgFor('home'), 1.85);
      expect(data.sourcesUsed, ['bsd', 'pitchapi']);
    });

    test('tolerant of junk and missing pieces', () {
      final data = AdvancedMatch.fromJson(const {
        'configured': {'bsd': true},
        'shots': 'nope',
        'heatmap': null,
        'reason': 'unsupported_league',
      });
      expect(data.configuredBsd, isTrue);
      expect(data.configuredPitchapi, isFalse);
      expect(data.anyMatched, isFalse);
      expect(data.shots, isEmpty);
      expect(data.heatmap, isNull);
      expect(data.reasonKind, AdvancedReason.unsupportedLeague);
      expect(AdvancedMatch.fromJson(const {}).anyConfigured, isFalse);
      expect(
        advancedReasonFrom('not_configured'),
        AdvancedReason.notConfigured,
      );
      expect(advancedReasonFrom('no_match_found'), AdvancedReason.noMatch);
      expect(advancedReasonFrom(null), AdvancedReason.unknown);
    });

    test('xg falls back to the sum of shot xg', () {
      final j = advancedFixture()..remove('xg');
      final data = AdvancedMatch.fromJson(j);
      expect(data.xgFor('home'), closeTo(0.47, 0.001));
      expect(data.xgFor('away'), closeTo(0.11, 0.001));
    });

    test('heat cells accept grid indices and 0..100 positions', () {
      const byIndex = HeatCell(x: 13, y: 3, value: 1);
      expect(byIndex.col(16), 13);
      expect(byIndex.row(12), 3);
      const normalized = HeatCell(x: 87, y: 50, value: 1);
      expect(normalized.col(16), 13);
      expect(normalized.row(12), 6);
    });

    test('shot offsets mirror the away side', () {
      const size = Size(400, 260);
      const home = AdvancedShot(side: 'home', x: 90, y: 50);
      const away = AdvancedShot(side: 'away', x: 90, y: 50);
      expect(shotOffset(home, size).dx, greaterThan(300));
      expect(shotOffset(away, size).dx, lessThan(100));
    });
  });

  group('Api.matchAdvanced', () {
    test('sends date/names/status and caches by TTL', () async {
      var requests = 0;
      Uri? seen;
      final client = MockClient((request) async {
        requests++;
        seen = request.url;
        return http.Response(jsonEncode(advancedFixture()), 200);
      });
      var now = DateTime.utc(2026, 12, 30, 21);
      final clientApi = Api(client: client, now: () => now);

      Future<AdvancedMatch> fetch({bool force = false}) =>
          clientApi.matchAdvanced(
            kickoffUtc: DateTime.utc(2026, 12, 30, 20),
            homeName: 'Arsenal FC',
            awayName: 'Chelsea',
            status: MatchStatus.live,
            force: force,
          );

      final data = await fetch();
      expect(data.shots, hasLength(3));
      expect(seen!.path, '/v1/match/advanced');
      expect(seen!.queryParameters['date'], '2026-12-30');
      expect(seen!.queryParameters['home'], 'Arsenal FC');
      expect(seen!.queryParameters['away'], 'Chelsea');
      expect(seen!.queryParameters['status'], 'live');
      expect(requests, 1);

      await fetch(); // within the 60s live TTL: served from cache
      expect(requests, 1);

      now = now.add(const Duration(seconds: 61));
      await fetch(); // TTL expired: refetch
      expect(requests, 2);

      await fetch(force: true); // pull-to-refresh bypasses the cache
      expect(requests, 3);
    });

    test('finished matches cache long', () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        return http.Response(jsonEncode(advancedFixture()), 200);
      });
      var now = DateTime.utc(2026, 12, 31);
      final clientApi = Api(client: client, now: () => now);
      Future<AdvancedMatch> fetch() => clientApi.matchAdvanced(
        kickoffUtc: DateTime.utc(2026, 12, 30, 20),
        homeName: 'Arsenal',
        awayName: 'Chelsea',
        status: MatchStatus.finished,
      );
      await fetch();
      now = now.add(const Duration(hours: 2));
      await fetch();
      expect(requests, 1);
    });
  });

  group('Advanced sections render', () {
    testWidgets('shot map: pitch, xG header, list, team filter', (
      tester,
    ) async {
      final data = AdvancedMatch.fromJson(advancedFixture());
      await tester.pumpWidget(await wrap(tab(AdvancedSection.shotMap, data)));
      await tester.pump();
      expect(find.byKey(const Key('shotMapPitch')), findsOneWidget);
      expect(find.text('1.85'), findsOneWidget);
      expect(find.text('0.92'), findsOneWidget);
      expect(find.text('Bukayo Saka'), findsOneWidget);
      expect(find.text('Cole Palmer'), findsOneWidget);
      expect(find.text('Goal'), findsWidgets);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Chelsea'));
      await tester.pump();
      expect(find.text('Bukayo Saka'), findsNothing);
      expect(find.text('Cole Palmer'), findsOneWidget);
    });

    testWidgets('momentum: chart and minute axis', (tester) async {
      final data = AdvancedMatch.fromJson(advancedFixture());
      await tester.pumpWidget(await wrap(tab(AdvancedSection.momentum, data)));
      await tester.pump();
      expect(find.byKey(const Key('momentumChart')), findsOneWidget);
      expect(find.text("0'"), findsOneWidget);
      expect(find.text("45'"), findsOneWidget);
      expect(find.text("90'"), findsOneWidget);
    });

    testWidgets('ratings: sorted best first with minutes', (tester) async {
      final data = AdvancedMatch.fromJson(advancedFixture());
      await tester.pumpWidget(await wrap(tab(AdvancedSection.ratings, data)));
      await tester.pump();
      final sakaY = tester.getTopLeft(find.text('Bukayo Saka')).dy;
      final palmerY = tester.getTopLeft(find.text('Cole Palmer')).dy;
      final riceY = tester.getTopLeft(find.text('Declan Rice')).dy;
      expect(sakaY, lessThan(palmerY));
      expect(palmerY, lessThan(riceY));
      expect(find.text('84 Minutes'), findsOneWidget);
    });

    testWidgets('heatmap: grid, player selector, honest post-match note', (
      tester,
    ) async {
      final data = AdvancedMatch.fromJson(advancedFixture());
      await tester.pumpWidget(await wrap(tab(AdvancedSection.heatmap, data)));
      await tester.pump();
      expect(find.byKey(const Key('heatmapPitch')), findsOneWidget);
      expect(find.textContaining('post-match data'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Bukayo Saka'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Bukayo Saka'));
      await tester.pump();
      expect(find.textContaining('Bukayo Saka · Attacking'), findsOneWidget);
    });
  });

  testWidgets('fa labels render on a narrow phone width', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': 'fa'});
    final state = await AppState.load();
    final data = AdvancedMatch.fromJson(advancedFixture());
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: golTheme(dark: true),
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  tab(AdvancedSection.shotMap, data),
                  tab(AdvancedSection.heatmap, data),
                  tab(AdvancedSection.ratings, data),
                  tab(AdvancedSection.momentum, data),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('نقشه شوت'), findsOneWidget);
    expect(find.text('هیت‌مپ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Advanced empty states', () {
    testWidgets('not configured', (tester) async {
      await tester.pumpWidget(
        await wrap(
          tab(
            AdvancedSection.shotMap,
            const AdvancedMatch(reason: 'not_configured'),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('Advanced data source not connected yet'),
        findsOneWidget,
      );
    });

    testWidgets('unsupported league (Iran)', (tester) async {
      await tester.pumpWidget(
        await wrap(
          tab(
            AdvancedSection.heatmap,
            const AdvancedMatch(
              configuredBsd: true,
              configuredPitchapi: true,
              reason: 'no_match',
            ),
            match: testMatch(country: 'Iran'),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('Advanced data is not available for this league'),
        findsOneWidget,
      );
    });

    testWidgets('heatmap before full time says after the match', (
      tester,
    ) async {
      final j = advancedFixture()..['heatmap'] = null;
      await tester.pumpWidget(
        await wrap(
          tab(
            AdvancedSection.heatmap,
            AdvancedMatch.fromJson(j),
            match: testMatch(status: MatchStatus.live),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('arrives after the match'), findsOneWidget);
    });

    testWidgets('spoiler-free hides the section behind reveal', (tester) async {
      var revealed = false;
      final data = AdvancedMatch.fromJson(advancedFixture());
      await tester.pumpWidget(
        await wrap(
          tab(
            AdvancedSection.shotMap,
            data,
            spoilerHidden: true,
            onReveal: () => revealed = true,
          ),
          spoiler: true,
        ),
      );
      await tester.pump();
      expect(find.text('Score hidden'), findsOneWidget);
      expect(find.byKey(const Key('shotMapPitch')), findsNothing);
      await tester.tap(find.text('Tap to reveal score'));
      await tester.pump();
      expect(revealed, isTrue);
    });
  });
}
