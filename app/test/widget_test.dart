import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gol_be_gol/core/theme.dart';
import 'package:gol_be_gol/data/models.dart';
import 'package:gol_be_gol/data/store.dart';
import 'package:gol_be_gol/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _match = Match(
  id: 'm1',
  leagueId: 'l1',
  leagueName: 'Premier League',
  leagueNameFa: 'لیگ برتر انگلیس',
  home: TeamRef(id: 't1', name: 'Fulham', nameFa: 'فولام'),
  away: TeamRef(id: 't2', name: 'Arsenal FC', nameFa: 'آرسنال'),
  homeScore: 1,
  awayScore: 2,
  status: MatchStatus.live,
  minute: '56',
);

Future<Widget> _wrap(Widget child, {required String lang}) async {
  SharedPreferences.setMockInitialValues({'lang': lang});
  final state = await AppState.load();
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: golTheme(dark: true),
      locale: Locale(lang),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('match card in Persian is RTL with Persian digits', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _wrap(const MatchCard(match: _match), lang: 'fa'),
    );
    await tester.pump();
    expect(find.text('آرسنال'), findsOneWidget);
    expect(find.text('۱ - ۲'), findsOneWidget);
    final direction = Directionality.of(tester.element(find.byType(MatchCard)));
    expect(direction, TextDirection.rtl);
  });

  testWidgets('match card in English is LTR', (tester) async {
    await tester.pumpWidget(
      await _wrap(const MatchCard(match: _match), lang: 'en'),
    );
    await tester.pump();
    expect(find.text('Arsenal FC'), findsOneWidget);
    expect(find.text('1 - 2'), findsOneWidget);
    final direction = Directionality.of(tester.element(find.byType(MatchCard)));
    expect(direction, TextDirection.ltr);
  });

  testWidgets('spoiler-free hides score until tapped', (tester) async {
    SharedPreferences.setMockInitialValues({'lang': 'en', 'spoilerFree': true});
    final state = await AppState.load();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: golTheme(dark: true),
          locale: const Locale('en'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: state,
              builder: (_, _) => const MatchCard(match: _match),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('1 - 2'), findsNothing);
    expect(find.text('Score hidden'), findsOneWidget);
    await tester.tap(find.text('Score hidden'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 - 2'), findsOneWidget);
  });

  testWidgets('skeleton and empty state render', (tester) async {
    await tester.pumpWidget(
      await _wrap(const SkeletonList(count: 3), lang: 'fa'),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Card), findsWidgets);

    await tester.pumpWidget(
      await _wrap(
        const EmptyState(
          icon: Icons.sports_soccer_outlined,
          title: 'برای این روز بازی‌ای نیست',
          hint: 'یک روز دیگر را انتخاب کن',
        ),
        lang: 'fa',
      ),
    );
    await tester.pump();
    expect(find.text('برای این روز بازی‌ای نیست'), findsOneWidget);
  });

  testWidgets('standings table renders rows', (tester) async {
    const rows = [
      StandingRow(
        position: 1,
        team: TeamRef(id: 't2', name: 'Arsenal FC', nameFa: 'آرسنال'),
        played: 17,
        won: 11,
        drawn: 5,
        lost: 1,
        gf: 29,
        ga: 15,
        gd: 14,
        points: 38,
      ),
    ];
    await tester.pumpWidget(
      await _wrap(const StandingsTable(rows: rows), lang: 'fa'),
    );
    await tester.pump();
    expect(find.text('آرسنال'), findsOneWidget);
    expect(find.text('۳۸'), findsOneWidget);
  });
}
