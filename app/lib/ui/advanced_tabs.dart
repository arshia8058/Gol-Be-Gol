import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Advanced match sections (BSD + PitchAPI via backend): shot map,
/// momentum, player ratings and heatmap. Premium Dark identity: neon
/// green = home, amber = away, pitches always dark. Display-only data;
/// nothing here feeds fantasy scoring.
enum AdvancedSection { shotMap, momentum, ratings, heatmap }

const _pitchPad = 10.0;
const _pitchBgTop = Color(0xFF0B3D22);
const _pitchBgBottom = Color(0xFF04150B);

Color _homeColor(BuildContext context) =>
    context.isDark ? GColors.neon : GColors.greenDark;
Color _awayColor(BuildContext context) =>
    context.isDark ? GColors.amber : const Color(0xFFC77400);

/// Dot colors on the always-dark pitch.
Color _pitchSideColor(String side) =>
    side == 'away' ? GColors.amber : GColors.neon;

String _sourceLabel(String raw) => switch (raw.toLowerCase()) {
  'bsd' => 'BSD',
  'pitchapi' => 'PitchAPI',
  _ => raw,
};

/// One advanced tab. Loading/error/empty-state handling is shared; the
/// match page owns fetching (see MatchPage._loadAdvanced) and passes the
/// current snapshot in. [onEnsureLoaded] fires once when the tab first
/// builds so data loads lazily.
class AdvancedTabView extends StatefulWidget {
  const AdvancedTabView({
    super.key,
    required this.match,
    required this.section,
    required this.data,
    required this.loading,
    required this.error,
    required this.spoilerHidden,
    required this.onReveal,
    required this.onEnsureLoaded,
    required this.onRetry,
  });

  final Match match;
  final AdvancedSection section;
  final AdvancedMatch? data;
  final bool loading;
  final bool error;
  final bool spoilerHidden;
  final VoidCallback onReveal;
  final VoidCallback onEnsureLoaded;

  /// Force-refetch (retry buttons in empty/error states).
  final VoidCallback onRetry;

  @override
  State<AdvancedTabView> createState() => _AdvancedTabViewState();
}

class _AdvancedTabViewState extends State<AdvancedTabView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onEnsureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final title = switch (widget.section) {
      AdvancedSection.shotMap => s.shotMap,
      AdvancedSection.momentum => s.momentum,
      AdvancedSection.ratings => s.playerRatings,
      AdvancedSection.heatmap => s.heatmap,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: title),
        _body(context),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = widget.match;
    final data = widget.data;

    // Spoiler-free: advanced sections reveal the result (goals, ratings,
    // pressure), so they hide behind the same reveal as the score.
    if (widget.spoilerHidden) {
      return _AdvancedEmpty(
        icon: Icons.visibility_off_outlined,
        title: s.spoilerHidden,
        hint: s.advancedSpoilerHint,
        actionLabel: s.tapToReveal,
        onAction: widget.onReveal,
      );
    }
    if (data == null) {
      if (widget.error) {
        return _AdvancedEmpty(
          icon: Icons.cloud_off_rounded,
          title: s.loadError,
          hint: s.loadErrorHint,
          actionLabel: s.retry,
          onAction: widget.onRetry,
        );
      }
      return const SizedBox(height: 340, child: SkeletonList(count: 3));
    }
    if (match.status == MatchStatus.scheduled) {
      return _AdvancedEmpty(
        icon: Icons.schedule_rounded,
        title: s.advancedNotStarted,
        hint: s.advancedNotStartedHint,
      );
    }
    if (match.status == MatchStatus.postponed ||
        match.status == MatchStatus.cancelled) {
      return _AdvancedEmpty(
        icon: Icons.event_busy_outlined,
        title: s.noData,
        hint: s.noDataHint,
      );
    }
    if (!data.anyConfigured ||
        data.reasonKind == AdvancedReason.notConfigured) {
      return _AdvancedEmpty(
        icon: Icons.sensors_off_rounded,
        title: s.advancedNotConfigured,
        hint: s.advancedNotConfiguredHint,
        actionLabel: s.retry,
        onAction: widget.onRetry,
      );
    }
    if (!data.anyMatched) {
      final country = (match.country ?? '').toLowerCase();
      final unsupported =
          data.reasonKind == AdvancedReason.unsupportedLeague ||
          country.contains('iran') ||
          country.contains('ایران');
      return _AdvancedEmpty(
        icon: Icons.map_outlined,
        title: unsupported ? s.advancedUnsupportedLeague : s.advancedNoMatch,
        hint: unsupported ? s.advancedUnsupportedHint : null,
        actionLabel: s.retry,
        onAction: widget.onRetry,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (widget.section) {
          AdvancedSection.shotMap => ShotMapSection(match: match, data: data),
          AdvancedSection.momentum => MomentumSection(match: match, data: data),
          AdvancedSection.ratings => RatingsSection(match: match, data: data),
          AdvancedSection.heatmap => HeatmapSection(match: match, data: data),
        },
        if (data.sourcesUsed.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '${s.dataFrom}: ${data.sourcesUsed.map(_sourceLabel).join(' · ')}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
        ],
      ],
    );
  }
}

class _AdvancedEmpty extends StatelessWidget {
  const _AdvancedEmpty({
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: context.greenSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: context.accentText),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: context.muted),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shot map
// ---------------------------------------------------------------------------

/// Pixel position of a shot on the full pitch. Shots arrive
/// attacking-normalized, so home attacks right and away is mirrored to
/// attack left, like a standard shot map.
Offset shotOffset(AdvancedShot shot, Size size) {
  final w = size.width - _pitchPad * 2;
  final h = size.height - _pitchPad * 2;
  final xFrac = shot.isHome ? shot.x / 100 : 1 - shot.x / 100;
  return Offset(_pitchPad + xFrac * w, _pitchPad + shot.y / 100 * h);
}

double _shotRadius(AdvancedShot shot) =>
    (5 + math.sqrt((shot.xg ?? 0.04).clamp(0, 1)) * 13).clamp(5, 17);

String _outcomeLabel(BuildContext context, AdvancedShot shot) {
  final s = context.app.s;
  final o = (shot.outcome ?? '').toLowerCase();
  if (shot.isGoal) return s.shotGoal;
  if (o.contains('block')) return s.shotBlocked;
  if (o.contains('saved') || o.contains('save')) return s.shotSaved;
  if (shot.isOnTarget) return s.shotOnTarget;
  if (o.isNotEmpty) return s.shotOffTarget;
  return s.shotOther;
}

class ShotMapSection extends StatefulWidget {
  const ShotMapSection({super.key, required this.match, required this.data});
  final Match match;
  final AdvancedMatch data;

  @override
  State<ShotMapSection> createState() => _ShotMapSectionState();
}

class _ShotMapSectionState extends State<ShotMapSection> {
  String _filter = 'all'; // all | home | away
  AdvancedShot? _selected;

  List<AdvancedShot> get _shots => _filter == 'all'
      ? widget.data.shots
      : widget.data.shots.where((s) => s.side == _filter).toList();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = widget.match;
    final data = widget.data;
    final shots = _shots;
    final listed = [...shots]
      ..sort((a, b) => (b.minute ?? -1).compareTo(a.minute ?? -1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _xgHeader(context),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(s.allShots),
              selected: _filter == 'all',
              onSelected: (_) => setState(() {
                _filter = 'all';
                _selected = null;
              }),
            ),
            _filterChip(context, 'home', match.home.display(app.fa)),
            _filterChip(context, 'away', match.away.display(app.fa)),
          ],
        ),
        const SizedBox(height: 12),
        if (data.shots.isEmpty)
          _AdvancedEmpty(icon: Icons.sports_soccer_rounded, title: s.noShots)
        else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(
                constraints.maxWidth,
                constraints.maxWidth / 1.54,
              );
              return GestureDetector(
                onTapDown: (details) => _tapShot(details.localPosition, size),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    key: const Key('shotMapPitch'),
                    size: size,
                    painter: _ShotMapPainter(shots: shots, selected: _selected),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          _legend(context),
          const SizedBox(height: 4),
          Text(
            s.shotMapHint,
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
          if (_selected != null) ...[
            const SizedBox(height: 10),
            _selectedCard(context, _selected!),
          ],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [for (final shot in listed) _shotRow(context, shot)],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _tapShot(Offset pos, Size size) {
    AdvancedShot? best;
    var bestDist = 28.0;
    for (final shot in _shots) {
      final d = (shotOffset(shot, size) - pos).distance;
      if (d < bestDist) {
        bestDist = d;
        best = shot;
      }
    }
    setState(() => _selected = best);
  }

  Widget _filterChip(BuildContext context, String side, String label) {
    return ChoiceChip(
      avatar: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: side == 'away' ? _awayColor(context) : _homeColor(context),
          shape: BoxShape.circle,
        ),
      ),
      label: Text(label),
      selected: _filter == side,
      onSelected: (_) => setState(() {
        _filter = side;
        if (_selected != null && _selected!.side != side) _selected = null;
      }),
    );
  }

  Widget _xgHeader(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = widget.match;
    final data = widget.data;
    String xgText(String side) {
      final v = data.xgFor(side);
      return v == null ? '—' : digits(v.toStringAsFixed(2), fa: app.fa);
    }

    int shotCount(String side) =>
        data.shots.where((sh) => sh.side == side).length;
    Widget sideCol(TeamRef team, String side, Color color) => Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  team.display(app.fa),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            xgText(side),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            '${s.shots}: ${digits(shotCount(side), fa: app.fa)}',
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          children: [
            Text(
              s.expectedGoals,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: context.muted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                sideCol(match.home, 'home', _homeColor(context)),
                Text(
                  'xG',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: context.muted,
                  ),
                ),
                sideCol(match.away, 'away', _awayColor(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final s = context.app.s;
    Widget item(Color color, String label, {bool ring = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: ring ? Border.all(color: GColors.gold, width: 2) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11.5, color: context.muted)),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        item(GColors.neon, widget.match.home.display(context.app.fa)),
        item(GColors.amber, widget.match.away.display(context.app.fa)),
        item(Colors.white, s.shotGoal, ring: true),
        item(Colors.white38, s.shotOffTarget),
      ],
    );
  }

  Widget _selectedCard(BuildContext context, AdvancedShot shot) {
    final app = context.app;
    return Card(
      color: context.greenSoft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: _pitchSideColor(shot.side),
                shape: BoxShape.circle,
                border: shot.isGoal
                    ? Border.all(color: GColors.gold, width: 2)
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                [
                  if (shot.minute != null)
                    '${digits(shot.minute, fa: app.fa)}${app.s.minuteMark}',
                  shot.player ??
                      (shot.isHome
                          ? widget.match.home.display(app.fa)
                          : widget.match.away.display(app.fa)),
                  _outcomeLabel(context, shot),
                ].join(' · '),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (shot.xg != null)
              Text(
                'xG ${digits(shot.xg!.toStringAsFixed(2), fa: app.fa)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shotRow(BuildContext context, AdvancedShot shot) {
    final app = context.app;
    final selected = identical(shot, _selected);
    return InkWell(
      onTap: () => setState(() => _selected = selected ? null : shot),
      child: Container(
        color: selected ? context.greenSoft : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 42,
              child: Text(
                shot.minute == null
                    ? ''
                    : '${digits(shot.minute, fa: app.fa)}${app.s.minuteMark}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: _pitchSideColor(shot.side),
                shape: BoxShape.circle,
                border: shot.isGoal
                    ? Border.all(color: GColors.gold, width: 2)
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shot.player ??
                        (shot.isHome
                            ? widget.match.home.display(app.fa)
                            : widget.match.away.display(app.fa)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _outcomeLabel(context, shot),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: shot.isGoal ? context.accentText : context.muted,
                      fontWeight: shot.isGoal
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (shot.xg != null)
              Text(
                'xG ${digits(shot.xg!.toStringAsFixed(2), fa: app.fa)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (shot.xgot != null) ...[
              const SizedBox(width: 8),
              Text(
                'xGOT ${digits(shot.xgot!.toStringAsFixed(2), fa: app.fa)}',
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShotMapPainter extends CustomPainter {
  const _ShotMapPainter({required this.shots, required this.selected});
  final List<AdvancedShot> shots;
  final AdvancedShot? selected;

  @override
  void paint(Canvas canvas, Size size) {
    _paintPitch(canvas, size);
    // Non-goals first so goals sit on top.
    final ordered = [...shots]
      ..sort((a, b) => (a.isGoal ? 1 : 0).compareTo(b.isGoal ? 1 : 0));
    for (final shot in ordered) {
      final center = shotOffset(shot, size);
      final r = _shotRadius(shot);
      final color = _pitchSideColor(shot.side);
      if (shot.isGoal) {
        canvas.drawCircle(
          center,
          r + 3,
          Paint()
            ..color = GColors.gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
      final alpha = shot.isGoal || shot.isOnTarget ? 0.95 : 0.45;
      canvas.drawCircle(
        center,
        r,
        Paint()..color = color.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: shot.isGoal ? 0.95 : 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = shot.isGoal ? 1.8 : 1.1,
      );
      if (identical(shot, selected)) {
        canvas.drawCircle(
          center,
          r + 7,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ShotMapPainter old) =>
      old.shots != shots || old.selected != selected;
}

// ---------------------------------------------------------------------------
// Momentum
// ---------------------------------------------------------------------------

class MomentumSection extends StatelessWidget {
  const MomentumSection({super.key, required this.match, required this.data});
  final Match match;
  final AdvancedMatch data;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (data.momentum.isEmpty) {
      return _AdvancedEmpty(
        icon: Icons.show_chart_rounded,
        title: s.noMomentum,
      );
    }
    final maxMinute = math.max(
      90,
      data.momentum.map((m) => m.minute).fold(0, math.max),
    );
    final labels = [
      for (var m = 0; m <= maxMinute; m += 15) m,
      if (maxMinute % 15 != 0) maxMinute,
    ];
    Widget teamLabel(TeamRef team, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            team.display(app.fa),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: teamLabel(match.home, _homeColor(context))),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: teamLabel(match.away, _awayColor(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 180,
              child: CustomPaint(
                key: const Key('momentumChart'),
                painter: _MomentumPainter(
                  points: data.momentum,
                  maxMinute: maxMinute,
                  homeColor: _homeColor(context),
                  awayColor: _awayColor(context),
                  lineColor: context.border,
                ),
                size: Size.infinite,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final m in labels)
                  Text(
                    '${digits(m, fa: app.fa)}${s.minuteMark}',
                    style: TextStyle(fontSize: 10.5, color: context.muted),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              s.momentumHint,
              style: TextStyle(fontSize: 11.5, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _MomentumPainter extends CustomPainter {
  const _MomentumPainter({
    required this.points,
    required this.maxMinute,
    required this.homeColor,
    required this.awayColor,
    required this.lineColor,
  });
  final List<MomentumPoint> points;
  final int maxMinute;
  final Color homeColor;
  final Color awayColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final maxAbs = points.map((p) => p.value.abs()).fold<double>(0, math.max);
    // Half-time marker.
    final htX = 45 / maxMinute * size.width;
    canvas.drawLine(
      Offset(htX, 0),
      Offset(htX, size.height),
      Paint()
        ..color = lineColor
        ..strokeWidth = 1,
    );
    if (maxAbs > 0) {
      final barW = math.max(2.0, size.width / maxMinute * 0.72);
      for (final p in points) {
        final x = p.minute / maxMinute * size.width;
        final h = (p.value.abs() / maxAbs) * (midY - 4);
        if (h < 1) continue;
        final rect = p.value >= 0
            ? Rect.fromLTWH(x - barW / 2, midY - h, barW, h)
            : Rect.fromLTWH(x - barW / 2, midY, barW, h);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          Paint()
            ..color = (p.value >= 0 ? homeColor : awayColor).withValues(
              alpha: 0.9,
            ),
        );
      }
    }
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = lineColor
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_MomentumPainter old) =>
      old.points != points || old.maxMinute != maxMinute;
}

// ---------------------------------------------------------------------------
// Ratings
// ---------------------------------------------------------------------------

class RatingsSection extends StatelessWidget {
  const RatingsSection({super.key, required this.match, required this.data});
  final Match match;
  final AdvancedMatch data;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final ratings = data.ratings.where((r) => r.rating != null).toList()
      ..sort((a, b) {
        final byRating = b.rating!.compareTo(a.rating!);
        return byRating != 0
            ? byRating
            : (b.minutes ?? 0).compareTo(a.minutes ?? 0);
      });
    if (ratings.isEmpty) {
      return _AdvancedEmpty(
        icon: Icons.star_outline_rounded,
        title: s.noRatings,
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < ratings.length; i++)
              _row(context, i + 1, ratings[i]),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int rank, PlayerRating r) {
    final app = context.app;
    final s = app.s;
    final team = r.isHome ? match.home : match.away;
    return Container(
      color: rank == 1 ? context.greenSoft : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              digits(rank, fa: app.fa),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: rank == 1 ? context.accentText : context.muted,
              ),
            ),
          ),
          Container(
            width: 4,
            height: 34,
            decoration: BoxDecoration(
              color: r.isHome ? _homeColor(context) : _awayColor(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        r.player,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (rank == 1) ...[
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: GColors.gold,
                      ),
                    ],
                  ],
                ),
                Text(
                  team.display(app.fa),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
              ],
            ),
          ),
          if (r.minutes != null) ...[
            Text(
              '${digits(r.minutes, fa: app.fa)} ${s.minutes}',
              style: TextStyle(fontSize: 11.5, color: context.muted),
            ),
            const SizedBox(width: 10),
          ],
          RatingBadge(rating: r.rating!),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Heatmap
// ---------------------------------------------------------------------------

class HeatmapSection extends StatefulWidget {
  const HeatmapSection({super.key, required this.match, required this.data});
  final Match match;
  final AdvancedMatch data;

  @override
  State<HeatmapSection> createState() => _HeatmapSectionState();
}

class _HeatmapSectionState extends State<HeatmapSection> {
  String _side = 'home';
  String? _player; // null = whole team

  @override
  void initState() {
    super.initState();
    final heat = widget.data.heatmap;
    if (heat != null && heat.home.isEmpty && heat.away.isNotEmpty) {
      _side = 'away';
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = widget.match;
    final heat = widget.data.heatmap;
    if (heat == null || heat.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AdvancedEmpty(
            icon: Icons.grid_on_rounded,
            title: match.isFinished ? s.heatmapNotYet : s.heatmapAfterMatch,
            hint: s.heatmapNote,
          ),
        ],
      );
    }
    final players = heat.playersFor(_side);
    final selectedPlayer = players
        .where((p) => p.player == _player)
        .firstOrNull;
    final cells = selectedPlayer?.cells ?? heat.cellsFor(_side);
    final team = _side == 'away' ? match.away : match.home;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            _sideChip(context, 'home', match.home.display(app.fa)),
            _sideChip(context, 'away', match.away.display(app.fa)),
          ],
        ),
        if (players.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(s.heatmapTeam),
                  selected: _player == null,
                  onSelected: (_) => setState(() => _player = null),
                ),
                for (final p in players) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(p.player),
                    selected: _player == p.player,
                    onSelected: (_) => setState(() => _player = p.player),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (cells.isEmpty)
          _AdvancedEmpty(icon: Icons.grid_on_rounded, title: s.noData)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(
                constraints.maxWidth,
                constraints.maxWidth / 1.54,
              );
              return ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CustomPaint(
                  key: const Key('heatmapPitch'),
                  size: size,
                  painter: _HeatmapPainter(
                    cells: cells,
                    cols: heat.cols,
                    rows: heat.rows,
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.arrow_forward_rounded, size: 15, color: context.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '${team.display(app.fa)}'
                '${selectedPlayer == null ? '' : ' · ${selectedPlayer.player}'}'
                ' · ${s.attackingDirection}',
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, size: 15, color: context.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                s.heatmapNote,
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ),
          ],
        ),
        if (heat.source != null) ...[
          const SizedBox(height: 6),
          Text(
            '${s.dataFrom}: ${_sourceLabel(heat.source!)}',
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
        ],
      ],
    );
  }

  Widget _sideChip(BuildContext context, String side, String label) {
    return ChoiceChip(
      avatar: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: side == 'away' ? _awayColor(context) : _homeColor(context),
          shape: BoxShape.circle,
        ),
      ),
      label: Text(label),
      selected: _side == side,
      onSelected: (_) => setState(() {
        _side = side;
        _player = null;
      }),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter({
    required this.cells,
    required this.cols,
    required this.rows,
  });
  final List<HeatCell> cells;
  final int cols;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    _paintPitch(canvas, size, markingsAlpha: 0.12);
    // Aggregate duplicates, then scale intensity by the hottest cell.
    final grid = <(int, int), double>{};
    var maxValue = 0.0;
    for (final cell in cells) {
      final key = (cell.col(cols), cell.row(rows));
      grid[key] = (grid[key] ?? 0) + cell.value;
      maxValue = math.max(maxValue, grid[key]!);
    }
    if (maxValue <= 0) return;
    final w = (size.width - _pitchPad * 2) / cols;
    final h = (size.height - _pitchPad * 2) / rows;
    grid.forEach((pos, value) {
      final t = (value / maxValue).clamp(0, 1).toDouble();
      final color = Color.lerp(
        GColors.neon,
        GColors.gold,
        t * t,
      )!.withValues(alpha: 0.18 + 0.82 * t);
      canvas.drawRect(
        Rect.fromLTWH(
          _pitchPad + pos.$1 * w + 0.5,
          _pitchPad + pos.$2 * h + 0.5,
          w - 1,
          h - 1,
        ),
        Paint()..color = color,
      );
    });
    _paintMarkings(canvas, size, alpha: 0.35);
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.cells != cells || old.cols != cols || old.rows != rows;
}

// ---------------------------------------------------------------------------
// Shared pitch painting (horizontal, goals left/right)
// ---------------------------------------------------------------------------

void _paintPitch(Canvas canvas, Size size, {double markingsAlpha = 0.28}) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_pitchBgTop, _pitchBgBottom],
      ).createShader(rect),
  );
  _paintMarkings(canvas, size, alpha: markingsAlpha);
}

void _paintMarkings(Canvas canvas, Size size, {required double alpha}) {
  final paint = Paint()
    ..color = Colors.white.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;
  final pitch = Rect.fromLTWH(
    _pitchPad,
    _pitchPad,
    size.width - _pitchPad * 2,
    size.height - _pitchPad * 2,
  );
  canvas.drawRect(pitch, paint);
  canvas.drawLine(
    Offset(pitch.center.dx, pitch.top),
    Offset(pitch.center.dx, pitch.bottom),
    paint,
  );
  canvas.drawCircle(pitch.center, pitch.width * 0.087, paint);
  canvas.drawCircle(
    pitch.center,
    2,
    Paint()..color = Colors.white.withValues(alpha: alpha),
  );
  // Penalty + six-yard boxes and spots at both ends (real proportions).
  for (final left in [true, false]) {
    final boxW = pitch.width * 0.157;
    final boxH = pitch.height * 0.593;
    final smallW = pitch.width * 0.052;
    final smallH = pitch.height * 0.269;
    final x = left ? pitch.left : pitch.right - boxW;
    final sx = left ? pitch.left : pitch.right - smallW;
    canvas.drawRect(
      Rect.fromLTWH(x, pitch.center.dy - boxH / 2, boxW, boxH),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(sx, pitch.center.dy - smallH / 2, smallW, smallH),
      paint,
    );
    final spotX = left
        ? pitch.left + pitch.width * 0.105
        : pitch.right - pitch.width * 0.105;
    canvas.drawCircle(
      Offset(spotX, pitch.center.dy),
      2,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
  }
}
