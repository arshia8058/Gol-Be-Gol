import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'match_page.dart';
import 'player_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// League page: standings, upcoming/past fixtures, top scorers, follow.
/// Uses GET /v1/league when available; falls back to /v1/standings plus
/// today's fixtures for this league so it works on the older backend too.
class LeaguePage extends StatefulWidget {
  const LeaguePage({super.key, required this.league});
  final LeagueRef league;
  @override
  State<LeaguePage> createState() => _LeaguePageState();
}

class _LeaguePageState extends State<LeaguePage> {
  LeagueDetail? _detail;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final detail = await api.league(widget.league.id);
      if (!mounted) return;
      setState(() {
        _detail = LeagueDetail(
          league: detail.league.id.isEmpty ? widget.league : detail.league,
          standings: detail.standings,
          fixturesPast: detail.fixturesPast,
          fixturesUpcoming: detail.fixturesUpcoming,
          topScorers: detail.topScorers,
        );
        _loading = false;
      });
    } catch (_) {
      // Fallback path for backends without /v1/league yet.
      try {
        final standings = await api.standings(widget.league.id);
        var upcoming = const <Match>[];
        var past = const <Match>[];
        try {
          final today = DateTime.now();
          final groups = await Future.wait([
            api.fixtures(today),
            api.fixtures(today.add(const Duration(days: 1))),
            api.fixtures(today.subtract(const Duration(days: 1))),
          ]);
          List<Match> pick(List<LeagueGroup> gs) => [
            for (final g in gs)
              if (g.league.id == widget.league.id) ...g.matches,
          ];
          final todayMatches = pick(groups[0]);
          upcoming = [
            ...todayMatches.where((m) => !m.isFinished),
            ...pick(groups[1]),
          ];
          past = [
            ...todayMatches.where((m) => m.isFinished),
            ...pick(groups[2]),
          ];
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _detail = LeagueDetail(
            league: widget.league,
            standings: standings,
            fixturesPast: past,
            fixturesUpcoming: upcoming,
          );
          _loading = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final league = _detail?.league ?? widget.league;
    final fav = app.isFavLeague(league.id);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                league.display(app.fa),
                style: const TextStyle(fontSize: 17, height: 1.15),
              ),
              if (league.country != null)
                Text(
                  league.country!,
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: fav ? context.surface2 : GColors.green,
                  foregroundColor: fav ? context.accentText : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                onPressed: () => app.toggleFavLeague(league),
                icon: Icon(
                  fav ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 17,
                ),
                label: Text(fav ? s.following : s.follow),
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: context.accentText,
            unselectedLabelColor: context.muted,
            indicatorColor: GColors.green,
            tabs: [
              Tab(text: s.table),
              Tab(text: s.upcoming),
              Tab(text: s.past),
              Tab(text: s.topScorers),
            ],
          ),
        ),
        body: _loading
            ? const SkeletonList()
            : _error
            ? EmptyState(
                icon: Icons.cloud_off_rounded,
                title: s.loadError,
                hint: s.loadErrorHint,
                actionLabel: s.retry,
                onAction: _load,
              )
            : TabBarView(
                children: [
                  _standingsTab(context),
                  _matchesTab(context, _detail!.fixturesUpcoming),
                  _matchesTab(context, _detail!.fixturesPast),
                  _scorersTab(context),
                ],
              ),
      ),
    );
  }

  Widget _standingsTab(BuildContext context) {
    return RefreshIndicator(
      color: GColors.green,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StandingsTable(
            rows: _detail!.standings,
            onTeamTap: (team) => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => TeamPage(team: team))),
          ),
        ],
      ),
    );
  }

  Widget _matchesTab(BuildContext context, List<Match> matches) {
    final app = context.app;
    if (matches.isEmpty) {
      return EmptyState(
        icon: Icons.sports_soccer_outlined,
        title: app.s.noMatches,
        hint: app.s.noDataHint,
      );
    }
    final sorted = [...matches]
      ..sort(
        (a, b) => (a.kickoffUtc ?? DateTime.now()).compareTo(
          b.kickoffUtc ?? DateTime.now(),
        ),
      );
    return RefreshIndicator(
      color: GColors.green,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final m in sorted) ...[
            if (m.kickoffUtc != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                child: Text(
                  displayDate(
                    inTz(m.kickoffUtc!, app.tz),
                    fa: app.fa,
                    jalali: app.jalali,
                    withWeekday: true,
                  ),
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
              ),
            MatchCard(
              match: m,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => MatchPage(match: m))),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _scorersTab(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final scorers = _detail!.topScorers;
    if (scorers.isEmpty) {
      return EmptyState(
        icon: Icons.emoji_events_outlined,
        title: s.noData,
        hint: s.noDataHint,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 30, child: Text('#')),
                    Expanded(
                      child: Text(
                        s.players,
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        s.goals,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        s.assists,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              for (var i = 0; i < scorers.length; i++) ...[
                InkWell(
                  onTap: scorers[i].playerId.isEmpty
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlayerPage(
                              player: PlayerRef(
                                id: scorers[i].playerId,
                                name: scorers[i].display(app.fa),
                                nameFa: scorers[i].playerNameFa,
                                image: scorers[i].image,
                                rating: scorers[i].rating,
                                teamId: scorers[i].team?.id,
                                teamName: scorers[i].team?.name,
                                teamNameFa: scorers[i].team?.nameFa,
                              ),
                            ),
                          ),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text(
                            digits(i + 1, fa: app.fa),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        PlayerAvatar(
                          name: scorers[i].display(app.fa),
                          image: scorers[i].image,
                          size: 34,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scorers[i].display(app.fa),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (scorers[i].team != null)
                                Text(
                                  scorers[i].team!.display(app.fa),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: context.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            digits(scorers[i].goals, fa: app.fa),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            digits(scorers[i].assists, fa: app.fa),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i != scorers.length - 1)
                  const Divider(indent: 14, endIndent: 14),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
