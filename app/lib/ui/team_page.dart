import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/fcm.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'compare_page.dart';
import 'match_page.dart';
import 'player_page.dart';
import 'widgets.dart';

/// Team page: info, squad, fixtures/results, performance stats, follow.
/// Uses GET /v1/team; on older backends it still shows the team identity
/// and follow button with an honest "no data yet" state for the rest.
class TeamPage extends StatefulWidget {
  const TeamPage({super.key, required this.team});
  final TeamRef team;
  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  TeamDetail? _detail;
  bool _loading = true;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await api.team(widget.team.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
        _unavailable = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _unavailable = e is ApiException && e.isNotFound;
        _detail = TeamDetail(team: widget.team);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final team = _detail?.team ?? widget.team;
    final fav = app.isFavTeam(team.id);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: Text(team.display(app.fa))),
        body: _loading
            ? const SkeletonList()
            : NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(child: _header(context, team, fav)),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabBarDelegate(
                      TabBar(
                        labelColor: context.accentText,
                        unselectedLabelColor: context.muted,
                        indicatorColor: GColors.green,
                        tabs: [
                          Tab(text: s.fixtures),
                          Tab(text: s.results),
                          Tab(text: s.squad),
                        ],
                      ),
                      Theme.of(context).scaffoldBackgroundColor,
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    _matchesTab(context, _detail!.fixtures),
                    _matchesTab(context, _detail!.results),
                    _squadTab(context),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _header(BuildContext context, TeamRef team, bool fav) {
    final app = context.app;
    final s = app.s;
    final d = _detail;
    final meta = <(IconData, String)>[
      if (d?.country != null)
        (Icons.public_rounded, '${s.country}: ${d!.country}'),
      if (d?.founded != null)
        (
          Icons.cake_outlined,
          '${s.founded}: ${digits(d!.founded, fa: app.fa)}',
        ),
      if (d?.venue != null) (Icons.stadium_outlined, '${s.venue}: ${d!.venue}'),
      if (d?.coach != null)
        (Icons.person_outline_rounded, '${s.coach}: ${d!.coach}'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              TeamAvatar(team: team, size: 76, fa: app.fa),
              const SizedBox(height: 12),
              Text(
                team.display(app.fa),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (team.name != team.display(app.fa))
                Text(team.name, style: TextStyle(color: context.muted)),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    for (final (icon, text) in meta)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 15, color: context.muted),
                          const SizedBox(width: 5),
                          Text(
                            text,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: fav ? context.surface2 : GColors.green,
                      foregroundColor: fav ? context.accentText : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 11,
                      ),
                    ),
                    onPressed: () async {
                      await app.toggleFavTeam(team);
                      if (app.isFavTeam(team.id)) {
                        unawaited(Fcm.instance.subscribeTeam(team.id));
                      } else {
                        unawaited(Fcm.instance.unsubscribeTeam(team.id));
                      }
                    },
                    icon: Icon(
                      fav ? Icons.star_rounded : Icons.star_border_rounded,
                    ),
                    label: Text(fav ? s.following : s.follow),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TeamComparePage(team: team),
                      ),
                    ),
                    icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                    label: Text(s.compare),
                  ),
                ],
              ),
              if (d != null && d.stats.isNotEmpty) ...[
                const SizedBox(height: 18),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    s.performance,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final e in d.stats.entries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.greenSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              digits(e.value, fa: app.fa),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              e.key,
                              style: TextStyle(
                                fontSize: 11,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              if (_unavailable) ...[
                const SizedBox(height: 14),
                Text(
                  s.noDataHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
              ],
            ],
          ),
        ),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final m in matches) ...[
          MatchCard(
            match: m,
            showLeague: true,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => MatchPage(match: m))),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _squadTab(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final players = _detail!.players;
    if (players.isEmpty) {
      return EmptyState(
        icon: Icons.groups_outlined,
        title: s.noData,
        hint: s.noDataHint,
      );
    }
    // Group by position, keeping server order inside each group.
    final groups = <String, List<SquadPlayer>>{};
    for (final p in players) {
      groups.putIfAbsent(p.position ?? s.position, () => []).add(p);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in groups.entries) ...[
          SectionTitle(title: entry.key),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < entry.value.length; i++) ...[
                  InkWell(
                    onTap: entry.value[i].id.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PlayerPage(
                                player: PlayerRef(
                                  id: entry.value[i].id,
                                  name: entry.value[i].name,
                                  nameFa: entry.value[i].nameFa,
                                  image: entry.value[i].image,
                                  position: entry.value[i].position,
                                  nationality: entry.value[i].nationality,
                                  number: entry.value[i].number,
                                  age: entry.value[i].age,
                                  rating: entry.value[i].rating,
                                  teamId: _detail!.team.id,
                                  teamName: _detail!.team.name,
                                  teamNameFa: _detail!.team.nameFa,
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
                          PlayerAvatar(
                            name: entry.value[i].display(app.fa),
                            image: entry.value[i].image,
                            size: 38,
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 26,
                            child: Text(
                              entry.value[i].number == null
                                  ? '–'
                                  : digits(entry.value[i].number, fa: app.fa),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: context.accentText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.value[i].display(app.fa),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  [
                                    if (entry.value[i].nationality != null)
                                      entry.value[i].nationality!,
                                    if (entry.value[i].age != null)
                                      '${s.age} ${digits(entry.value[i].age, fa: app.fa)}',
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: context.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (entry.value[i].rating != null)
                            RatingBadge(rating: entry.value[i].rating!),
                        ],
                      ),
                    ),
                  ),
                  if (i != entry.value.length - 1)
                    const Divider(indent: 14, endIndent: 14),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  _TabBarDelegate(this.tabBar, this.background);
  final TabBar tabBar;
  final Color background;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: background, child: tabBar);
  }

  @override
  bool shouldRebuild(_TabBarDelegate old) =>
      old.tabBar != tabBar || old.background != background;
}
