import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'compare_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Player page: photo/initials, info, team, season stats and rating from
/// GET /v1/player. Falls back to the search/squad data we already have
/// (with an honest note) when the endpoint has nothing yet. The per-match
/// chart renders only from real per-match statistics.
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.player});
  final PlayerRef player;
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  PlayerDetail? _detail;
  bool _loading = true;
  bool _unavailable = false;

  PlayerRef get _player => _detail?.player ?? widget.player;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.player.id.isEmpty) {
      setState(() {
        _loading = false;
        _unavailable = true;
      });
      return;
    }
    try {
      final detail = await api.player(widget.player.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _unavailable = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final player = _player;
    final stats = _detail?.statistics;
    final fav = app.isFavPlayer(player.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(player.display(app.fa)),
        actions: [
          IconButton(
            tooltip: s.favPlayer,
            icon: Icon(
              fav ? Icons.star_rounded : Icons.star_border_rounded,
              color: fav ? GColors.amber : null,
            ),
            onPressed: player.id.isEmpty
                ? null
                : () => app.toggleFavPlayer(player),
          ),
        ],
      ),
      body: _loading
          ? const SkeletonList(count: 4)
          : RefreshIndicator(
              color: context.accentFill,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Appear(child: _header(context, player, stats)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ComparePage(initialPlayer: player),
                            ),
                          ),
                          icon: const Icon(Icons.compare_arrows_rounded),
                          label: Text(s.compare),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: player.id.isEmpty
                              ? null
                              : () => app.toggleFavPlayer(player),
                          icon: Icon(
                            fav
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                          ),
                          label: Text(fav ? s.following : s.follow),
                        ),
                      ),
                    ],
                  ),
                  SectionTitle(title: s.seasonStats),
                  if (stats == null || stats.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          s.noPlayerStats,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.muted),
                        ),
                      ),
                    )
                  else
                    _statsGrid(context, stats),
                  if (stats != null &&
                      stats.perMatch.any((m) => m.rating != null)) ...[
                    SectionTitle(title: s.perMatch),
                    _perMatchChart(context, stats),
                  ],
                  if (_unavailable) ...[
                    const SizedBox(height: 16),
                    Text(
                      s.noDataHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _header(
    BuildContext context,
    PlayerRef player,
    PlayerStatistics? stats,
  ) {
    final app = context.app;
    final s = app.s;
    final team = _detail?.team;
    final meta = <(IconData, String)>[
      if (player.position != null)
        (Icons.sports_soccer_rounded, '${s.position}: ${player.position}'),
      if (player.nationality != null)
        (Icons.public_rounded, '${s.nationality}: ${player.nationality}'),
      if (player.age != null)
        (Icons.cake_outlined, '${s.age}: ${digits(player.age, fa: app.fa)}'),
      if (player.number != null)
        (
          Icons.tag_rounded,
          '${s.shirtNumber}: ${digits(player.number, fa: app.fa)}',
        ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Hero(
              tag: 'player-${player.id}',
              child: PlayerAvatar(
                name: player.display(app.fa),
                image: player.image,
                size: 96,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              player.display(app.fa),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            if (player.name != player.display(app.fa))
              Text(player.name, style: TextStyle(color: context.muted)),
            if (stats?.rating != null || player.rating != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${s.rating} ',
                    style: TextStyle(fontSize: 12.5, color: context.muted),
                  ),
                  RatingBadge(rating: stats?.rating ?? player.rating!),
                ],
              ),
            ],
            if (team != null && team.id.isNotEmpty) ...[
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => TeamPage(team: team))),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: context.greenSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TeamAvatar(team: team, size: 24, fa: app.fa),
                      const SizedBox(width: 8),
                      Text(
                        team.display(app.fa),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ] else if (player.teamDisplay(app.fa) != null) ...[
              const SizedBox(height: 10),
              Text(
                player.teamDisplay(app.fa)!,
                style: TextStyle(color: context.muted),
              ),
            ],
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final (icon, text) in meta)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 15, color: context.accentText),
                        const SizedBox(width: 5),
                        Text(text, style: const TextStyle(fontSize: 12.5)),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statsGrid(BuildContext context, PlayerStatistics stats) {
    final app = context.app;
    final s = app.s;
    final items = <(String, String)>[
      if (stats.rating != null)
        (s.rating, digits(stats.rating!.toStringAsFixed(2), fa: app.fa)),
      if (stats.appearances != null)
        (s.appearances, digits(stats.appearances, fa: app.fa)),
      if (stats.minutes != null) (s.minutes, digits(stats.minutes, fa: app.fa)),
      if (stats.goals != null) (s.goals, digits(stats.goals, fa: app.fa)),
      if (stats.assists != null) (s.assists, digits(stats.assists, fa: app.fa)),
      if (stats.cleanSheets != null)
        (s.cleanSheets, digits(stats.cleanSheets, fa: app.fa)),
      if (stats.saves != null) (s.saves, digits(stats.saves, fa: app.fa)),
      if (stats.shots != null) (s.shots, digits(stats.shots, fa: app.fa)),
      if (stats.keyPasses != null)
        (s.keyPasses, digits(stats.keyPasses, fa: app.fa)),
      if (stats.tackles != null) (s.tackles, digits(stats.tackles, fa: app.fa)),
      if (stats.yellowCards != null)
        (s.yellowCards, digits(stats.yellowCards, fa: app.fa)),
      if (stats.redCards != null)
        (s.redCards, digits(stats.redCards, fa: app.fa)),
      for (final e in stats.extra.entries) (e.key, digits(e.value, fa: app.fa)),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.25,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => Appear(
        index: i,
        child: Card(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                items[i].$2,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: context.accentText,
                ),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  items[i].$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bar chart of real per-match ratings (only when the backend sent them).
  Widget _perMatchChart(BuildContext context, PlayerStatistics stats) {
    final app = context.app;
    final points = stats.perMatch.where((m) => m.rating != null).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: SizedBox(
          height: 130,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final point in points)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        digits(point.rating!.toStringAsFixed(1), fa: app.fa),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: (point.rating! / 10).clamp(0.05, 1),
                        ),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => Container(
                          width: 18,
                          height: 78 * value,
                          decoration: BoxDecoration(
                            color: context.accentFill,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        point.label ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9.5, color: context.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
