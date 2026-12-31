import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/store.dart';
import 'league_page.dart';
import 'match_page.dart';
import 'player_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Favorite teams/leagues and matches marked for notifications.
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final empty =
        app.favTeams.isEmpty &&
        app.favLeagues.isEmpty &&
        app.favPlayers.isEmpty &&
        app.notifyMatches.isEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(s.favorites)),
      body: empty
          ? EmptyState(
              icon: Icons.star_border_rounded,
              title: s.favEmpty,
              hint: s.favEmptyHint,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (app.notifyMatches.isNotEmpty) ...[
                  SectionTitle(title: s.favNotify),
                  for (final m in app.notifyMatches) ...[
                    MatchCard(
                      match: m,
                      showLeague: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => MatchPage(match: m)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                if (app.favTeams.isNotEmpty) ...[
                  SectionTitle(title: s.favTeams),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < app.favTeams.length; i++) ...[
                          ListTile(
                            leading: TeamAvatar(
                              team: app.favTeams[i],
                              fa: app.fa,
                            ),
                            title: Text(
                              app.favTeams[i].display(app.fa),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: s.remove,
                              icon: const Icon(
                                Icons.star_rounded,
                                color: GColors.amber,
                              ),
                              onPressed: () =>
                                  app.toggleFavTeam(app.favTeams[i]),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TeamPage(team: app.favTeams[i]),
                              ),
                            ),
                          ),
                          if (i != app.favTeams.length - 1)
                            const Divider(indent: 16, endIndent: 16),
                        ],
                      ],
                    ),
                  ),
                ],
                if (app.favPlayers.isNotEmpty) ...[
                  SectionTitle(title: s.favPlayers),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < app.favPlayers.length; i++) ...[
                          ListTile(
                            leading: PlayerAvatar(
                              name: app.favPlayers[i].display(app.fa),
                              image: app.favPlayers[i].image,
                            ),
                            title: Text(
                              app.favPlayers[i].display(app.fa),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle:
                                app.favPlayers[i].teamDisplay(app.fa) == null
                                ? null
                                : Text(app.favPlayers[i].teamDisplay(app.fa)!),
                            trailing: IconButton(
                              tooltip: s.remove,
                              icon: const Icon(
                                Icons.star_rounded,
                                color: GColors.amber,
                              ),
                              onPressed: () =>
                                  app.toggleFavPlayer(app.favPlayers[i]),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    PlayerPage(player: app.favPlayers[i]),
                              ),
                            ),
                          ),
                          if (i != app.favPlayers.length - 1)
                            const Divider(indent: 16, endIndent: 16),
                        ],
                      ],
                    ),
                  ),
                ],
                if (app.favLeagues.isNotEmpty) ...[
                  SectionTitle(title: s.favLeagues),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < app.favLeagues.length; i++) ...[
                          ListTile(
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: context.greenSoft,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.emoji_events_outlined,
                                color: context.accentText,
                              ),
                            ),
                            title: Text(
                              app.favLeagues[i].display(app.fa),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: app.favLeagues[i].country == null
                                ? null
                                : Text(app.favLeagues[i].country!),
                            trailing: IconButton(
                              tooltip: s.remove,
                              icon: const Icon(
                                Icons.star_rounded,
                                color: GColors.amber,
                              ),
                              onPressed: () =>
                                  app.toggleFavLeague(app.favLeagues[i]),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    LeaguePage(league: app.favLeagues[i]),
                              ),
                            ),
                          ),
                          if (i != app.favLeagues.length - 1)
                            const Divider(indent: 16, endIndent: 16),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
