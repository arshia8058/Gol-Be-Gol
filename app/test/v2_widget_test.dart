import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gol_be_gol/core/theme.dart';
import 'package:gol_be_gol/data/fantasy.dart';
import 'package:gol_be_gol/data/models.dart';
import 'package:gol_be_gol/data/store.dart';
import 'package:gol_be_gol/ui/pitch.dart';
import 'package:gol_be_gol/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Widget> _wrap(Widget child) async {
  SharedPreferences.setMockInitialValues({'lang': 'fa'});
  final state = await AppState.load();
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: golTheme(dark: true),
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('formation pitch renders slots and captain', (tester) async {
    await tester.pumpWidget(
      await _wrap(
        FormationPitch(
          formation: formationByName('4-3-3'),
          slots: const {
            0: PitchSlot(name: 'David Raya'),
            9: PitchSlot(name: 'Bukayo Saka', captain: true, badge: '۹٫۵'),
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Raya'), findsOneWidget);
    expect(find.text('Saka'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
  });

  testWidgets('standings form chips render', (tester) async {
    await tester.pumpWidget(
      await _wrap(
        const StandingsTable(
          rows: [
            StandingRow(
              position: 1,
              team: TeamRef(id: 't1', name: 'Arsenal FC', nameFa: 'آرسنال'),
              played: 18,
              won: 12,
              drawn: 3,
              lost: 3,
              gf: 35,
              ga: 14,
              gd: 21,
              points: 39,
              form: ['W', 'D', 'L'],
              zone: 'champions',
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('آرسنال'), findsOneWidget);
    expect(find.byType(FormChips), findsOneWidget);
  });

  testWidgets('player avatar falls back to initials', (tester) async {
    await tester.pumpWidget(
      await _wrap(const PlayerAvatar(name: 'Bukayo Saka', size: 48)),
    );
    await tester.pump();
    expect(find.text('BS'), findsOneWidget);
  });
}
