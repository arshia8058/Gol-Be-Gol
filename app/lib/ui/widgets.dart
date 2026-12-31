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
        borderRadius: BorderRadius.circular(22),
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
              color: context.accentText,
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
                              color: _zoneColor(context, row, rows.length),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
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
                          if (row.form.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            FormChips(form: row.form),
                          ],
                        ],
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

Color _zoneColor(BuildContext context, StandingRow row, int total) {
  final zone = (row.zone ?? '').toLowerCase();
  if (zone.contains('champion') || zone.contains('promotion')) {
    return context.accentText;
  }
  if (zone.contains('europa') || zone.contains('conference')) {
    return GColors.amber;
  }
  if (zone.contains('relegat') || zone.contains('drop')) {
    return GColors.liveRed;
  }
  if (zone.isNotEmpty) return context.muted;
  // No zone data from the backend: keep the classic top-4 / bottom-3 hint.
  if (row.position <= 4) return context.accentText;
  if (row.position > total - 3) return GColors.liveRed;
  return Colors.transparent;
}

/// Recent-form chips (W/D/L) from real backend form data.
class FormChips extends StatelessWidget {
  const FormChips({super.key, required this.form});
  final List<String> form;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in form.take(5)) ...[
          Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: switch (r) {
                'W' => context.accentFill,
                'L' => GColors.liveRed,
                _ => context.surface2,
              },
              shape: BoxShape.circle,
              border: Border.all(color: context.border, width: 0.5),
            ),
            child: Text(
              app.fa
                  ? switch (r) {
                      'W' => 'ب',
                      'L' => 'خ',
                      _ => 'م',
                    }
                  : r,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: r == 'D' ? context.muted : Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 3),
        ],
      ],
    );
  }
}

/// Player photo when the backend provides one, initials avatar otherwise.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.name,
    this.image,
    this.size = 40,
  });
  final String name;
  final String? image;
  final double size;

  String get _initials {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '؟';
    if (words.length == 1) return words.first.characters.take(2).toString();
    return '${words.first.characters.first}${words.last.characters.first}';
  }

  @override
  Widget build(BuildContext context) {
    final img = image;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.greenSoft,
        shape: BoxShape.circle,
        border: Border.all(color: context.border),
      ),
      alignment: Alignment.center,
      child: (img != null && img.startsWith('http'))
          ? ClipOval(
              child: Image.network(
                img,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _text(context),
              ),
            )
          : _text(context),
    );
  }

  Widget _text(BuildContext context) => Text(
    _initials,
    style: TextStyle(
      fontSize: size * 0.34,
      fontWeight: FontWeight.w700,
      color: context.accentText,
    ),
  );
}

/// Local-profile avatar: chosen color + name initial.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final name = app.profileName.trim();
    final initial = name.isEmpty ? null : name.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color(app.profileColor),
        shape: BoxShape.circle,
        border: Border.all(color: context.border),
      ),
      alignment: Alignment.center,
      child: initial == null
          ? Icon(Icons.person_rounded, size: size * 0.55, color: Colors.white)
          : Text(
              initial,
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
    );
  }
}

/// Gentle fade/slide-in for list items (staggered by [index]).
class Appear extends StatelessWidget {
  const Appear({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + (index.clamp(0, 8) * 40)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Rating badge (only rendered when a real rating exists).
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final color = rating >= 7.5
        ? context.accentFill
        : rating >= 6.5
        ? GColors.amber
        : GColors.liveRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        digits(rating.toStringAsFixed(1), fa: app.fa),
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
