import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';

/// Small round team badge: logo image when the API provides one, otherwise
/// clean initials on a green-tinted disc (no heavy images on weak internet).
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({
    super.key,
    required this.team,
    this.size = 34,
    this.fa = true,
  });
  final TeamRef team;
  final double size;
  final bool fa;

  String get _initials {
    final name = team.display(fa).trim();
    if (name.isEmpty) return '؟';
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length == 1) return words.first.characters.take(2).toString();
    return '${words[0].characters.first}${words[1].characters.first}';
  }

  @override
  Widget build(BuildContext context) {
    final logo = team.logo;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.greenSoft,
        shape: BoxShape.circle,
        border: Border.all(color: context.border),
      ),
      alignment: Alignment.center,
      child: (logo != null && logo.startsWith('http'))
          ? ClipOval(
              child: Image.network(
                logo,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _initialsText(context),
              ),
            )
          : _initialsText(context),
    );
  }

  Widget _initialsText(BuildContext context) => Text(
    _initials,
    style: TextStyle(
      fontSize: size * 0.34,
      fontWeight: FontWeight.w700,
      color: context.accentText,
    ),
  );
}

/// Pulsing live dot.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.size = 8});
  final double size;
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 1.0).animate(_controller),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: GColors.liveRed,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Status text for a match: live minute, half time, kickoff time, etc.
String statusLabel(BuildContext context, Match match) {
  final app = context.app;
  final s = app.s;
  return switch (match.status) {
    MatchStatus.live =>
      match.minute != null
          ? '${digits(match.minute, fa: app.fa)}${s.minuteMark}'
          : s.stLive,
    MatchStatus.halftime => s.stHalftime,
    MatchStatus.finished => s.stFinished,
    MatchStatus.postponed => s.stPostponed,
    MatchStatus.cancelled => s.stCancelled,
    MatchStatus.scheduled => kickoffTime(
      match.kickoffUtc,
      tz: app.tz,
      fa: app.fa,
    ),
    MatchStatus.unknown => s.stUnknown,
  };
}

/// One match row card. Tapping opens detail (handled by caller); tapping a
/// hidden score reveals it in spoiler-free mode.
class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    this.onTap,
    this.showLeague = false,
  });
  final Match match;
  final VoidCallback? onTap;
  final bool showLeague;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final hidden = app.scoreHidden(match.id);
    final live = match.isLive;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showLeague)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    match.leagueDisplay(app.fa),
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: _teamSide(context, match.home, alignEnd: false),
                  ),
                  _center(context, hidden: hidden, live: live),
                  Expanded(
                    child: _teamSide(context, match.away, alignEnd: true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamSide(
    BuildContext context,
    TeamRef team, {
    required bool alignEnd,
  }) {
    final app = context.app;
    final children = [
      TeamAvatar(team: team, fa: app.fa),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          team.display(app.fa),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    ];
    return Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: alignEnd ? children.reversed.toList() : children,
    );
  }

  Widget _center(
    BuildContext context, {
    required bool hidden,
    required bool live,
  }) {
    final app = context.app;
    final showScore =
        match.hasScore &&
        match.status != MatchStatus.scheduled &&
        match.status != MatchStatus.postponed &&
        match.status != MatchStatus.cancelled;
    return SizedBox(
      width: 108,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showScore)
            GestureDetector(
              onTap: hidden ? () => app.reveal(match.id) : null,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: hidden
                    ? Container(
                        key: const ValueKey('hidden'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.surface2,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.visibility_off_outlined,
                              size: 15,
                              color: context.muted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                app.s.spoilerHidden,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: context.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Text(
                        '${digits(match.homeScore, fa: app.fa)} - ${digits(match.awayScore, fa: app.fa)}',
                        key: ValueKey('${match.homeScore}-${match.awayScore}'),
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: live ? GColors.liveRed : null,
                        ),
                      ),
              ),
            )
          else
            Text(
              kickoffTime(match.kickoffUtc, tz: app.tz, fa: app.fa),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (live) ...[const LiveDot(size: 7), const SizedBox(width: 5)],
              Flexible(
                child: Text(
                  statusLabel(context, match),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: live ? FontWeight.w700 : FontWeight.w500,
                    color: live ? GColors.liveRed : context.muted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// League group header with follow star; tap opens the league page.
class LeagueHeader extends StatelessWidget {
  const LeagueHeader({super.key, required this.league, this.onTap});
  final LeagueRef league;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final fav = app.isFavLeague(league.id);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: context.greenSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.emoji_events_outlined,
                size: 17,
                color: context.accentText,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    league.display(app.fa),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (league.country != null)
                    Text(
                      league.country!,
                      style: TextStyle(fontSize: 11.5, color: context.muted),
                    ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                fav ? Icons.star_rounded : Icons.star_border_rounded,
                color: fav ? GColors.amber : context.muted,
              ),
              onPressed: () => app.toggleFavLeague(league),
            ),
            Icon(Icons.chevron_right_rounded, color: context.muted),
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: GColors.green,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Shimmering placeholder list while loading.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 6});
  final int count;
  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final base = context.surface2;
        final color = Color.lerp(
          base,
          context.border,
          _controller.value * 0.7,
        )!;
        Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        );
        return ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: widget.count,
          itemBuilder: (_, _) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    bar(34, 34),
                    const SizedBox(width: 10),
                    bar(90, 14),
                    const Spacer(),
                    bar(56, 18),
                    const Spacer(),
                    bar(90, 14),
                    const SizedBox(width: 10),
                    bar(34, 34),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: context.greenSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: context.accentText),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: context.muted),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: GColors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                ),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standings table used on league and match pages.
class StandingsTable extends StatelessWidget {
  const StandingsTable({
    super.key,
    required this.rows,
    this.onTeamTap,
    this.highlightTeamIds = const {},
  });
  final List<StandingRow> rows;
  final void Function(TeamRef team)? onTeamTap;
  final Set<String> highlightTeamIds;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          s.noStandings,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted),
        ),
      );
    }
    Widget cell(
      String text, {
      bool bold = false,
      Color? color,
      double width = 34,
    }) => SizedBox(
      width: width,
      child: Text(
        digits(text, fa: app.fa),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: color,
        ),
      ),
    );
    return Card(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                cell('#', color: context.muted, width: 28),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.team,
                    style: TextStyle(fontSize: 12.5, color: context.muted),
                  ),
                ),
                cell(s.played, color: context.muted),
                cell(s.won, color: context.muted),
                cell(s.drawn, color: context.muted),
                cell(s.lost, color: context.muted),
                cell(s.goalDiff, color: context.muted),
                cell(s.points, bold: true, width: 42),
              ],
            ),
          ),
          const Divider(),
          for (final row in rows) ...[
            InkWell(
              onTap: onTeamTap == null ? null : () => onTeamTap!(row.team),
              child: Container(
                color: highlightTeamIds.contains(row.team.id)
                    ? context.greenSoft
                    : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 3,
                            height: 18,
                            decoration: BoxDecoration(
                              color: row.position <= 4
                                  ? GColors.green
                                  : (row.position > rows.length - 3
                                        ? GColors.liveRed
                                        : Colors.transparent),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            digits(row.position, fa: app.fa),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    TeamAvatar(team: row.team, size: 26, fa: app.fa),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        row.team.display(app.fa),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: highlightTeamIds.contains(row.team.id)
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    cell('${row.played}'),
                    cell('${row.won}'),
                    cell('${row.drawn}'),
                    cell('${row.lost}'),
                    cell(row.gd > 0 ? '+${row.gd}' : '${row.gd}'),
                    cell('${row.points}', bold: true, width: 42),
                  ],
                ),
              ),
            ),
            if (row != rows.last) const Divider(indent: 12, endIndent: 12),
          ],
        ],
      ),
    );
  }
}
