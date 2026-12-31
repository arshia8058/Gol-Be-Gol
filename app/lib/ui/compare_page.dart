import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'pickers.dart';
import 'widgets.dart';

/// Player comparison: pick two players, compare real season stats with
/// side-by-side bars. Missing stats are shown honestly, never invented.
class ComparePage extends StatefulWidget {
  const ComparePage({super.key, this.initialPlayer});
  final PlayerRef? initialPlayer;
  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  PlayerRef? _a;
  PlayerRef? _b;
  PlayerDetail? _detailA;
  PlayerDetail? _detailB;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _a = widget.initialPlayer;
    if (_a != null) _load();
  }

  Future<void> _pick(bool first) async {
    final picked = await pickPlayer(context);
    if (picked == null || !mounted) return;
    setState(() {
      if (first) {
        _a = picked;
        _detailA = null;
      } else {
        _b = picked;
        _detailB = null;
      }
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Future<PlayerDetail?> fetch(PlayerRef? p) async {
      if (p == null || p.id.isEmpty) return null;
      try {
        return await api.player(p.id);
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait([fetch(_a), fetch(_b)]);
    if (!mounted) return;
    setState(() {
      _detailA = results[0] ?? _detailA;
      _detailB = results[1] ?? _detailB;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.comparePlayers)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Text(
            s.compareHint,
            style: TextStyle(fontSize: 13, color: context.muted),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _slot(context, _a, s.playerA, () => _pick(true))),
              Padding(
                padding: const EdgeInsets.only(top: 34),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.accentFill,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    app.fa ? 'در برابر' : 'VS',
                    style: TextStyle(
                      fontSize: app.fa ? 9 : 13,
                      fontWeight: FontWeight.w700,
                      color: context.onAccentFill,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _slot(context, _b, s.playerB, () => _pick(false)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_a != null && _b != null)
            _comparison(context),
        ],
      ),
    );
  }

  Widget _slot(
    BuildContext context,
    PlayerRef? player,
    String label,
    VoidCallback onTap,
  ) {
    final app = context.app;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          child: Column(
            children: [
              if (player == null) ...[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: context.greenSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.accentText,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 30,
                    color: context.accentText,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  app.s.tapSlotToPick,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
              ] else ...[
                PlayerAvatar(
                  name: player.display(app.fa),
                  image: player.image,
                  size: 64,
                ),
                const SizedBox(height: 10),
                Text(
                  player.display(app.fa),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (player.teamDisplay(app.fa) != null)
                  Text(
                    player.teamDisplay(app.fa)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: context.muted),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _comparison(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final a = _detailA?.statistics;
    final b = _detailB?.statistics;
    if (a == null || b == null || (a.isEmpty && b.isEmpty)) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Icon(Icons.bar_chart_rounded, size: 36, color: context.muted),
              const SizedBox(height: 10),
              Text(
                s.compareMissing,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted),
              ),
            ],
          ),
        ),
      );
    }
    final rows = <(String, double?, double?, bool)>[
      (s.rating, a.rating, b.rating, true),
      (
        s.appearances,
        a.appearances?.toDouble(),
        b.appearances?.toDouble(),
        false,
      ),
      (s.minutes, a.minutes?.toDouble(), b.minutes?.toDouble(), false),
      (s.goals, a.goals?.toDouble(), b.goals?.toDouble(), false),
      (s.assists, a.assists?.toDouble(), b.assists?.toDouble(), false),
      (
        s.cleanSheets,
        a.cleanSheets?.toDouble(),
        b.cleanSheets?.toDouble(),
        false,
      ),
      (s.saves, a.saves?.toDouble(), b.saves?.toDouble(), false),
      (s.shots, a.shots?.toDouble(), b.shots?.toDouble(), false),
      (s.keyPasses, a.keyPasses?.toDouble(), b.keyPasses?.toDouble(), false),
      (s.tackles, a.tackles?.toDouble(), b.tackles?.toDouble(), false),
      (
        s.yellowCards,
        a.yellowCards?.toDouble(),
        b.yellowCards?.toDouble(),
        false,
      ),
      (s.redCards, a.redCards?.toDouble(), b.redCards?.toDouble(), false),
    ].where((r) => r.$2 != null || r.$3 != null).toList();
    if (rows.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            s.compareMissing,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    String fmt(double? v, bool decimal) => v == null
        ? '–'
        : digits(decimal ? v.toStringAsFixed(2) : '${v.round()}', fa: app.fa);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          children: [
            for (final (label, va, vb, decimal) in rows) ...[
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      fmt(va, decimal),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: (va ?? -1) >= (vb ?? -1)
                            ? context.accentText
                            : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: context.muted),
                    ),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(
                      fmt(vb, decimal),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: (vb ?? -1) >= (va ?? -1)
                            ? context.accentText
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              _bar(context, va, vb),
              const SizedBox(height: 13),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, double? va, double? vb) {
    final total = (va ?? 0) + (vb ?? 0);
    final frac = total == 0 ? 0.5 : (va ?? 0) / total;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              width: (w * frac).clamp(4, w - 7),
              height: 6,
              decoration: BoxDecoration(
                color: context.accentFill,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: context.surface2,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: context.border, width: 0.5),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Team comparison: recent form and performance stats from real team data.
class TeamComparePage extends StatefulWidget {
  const TeamComparePage({super.key, required this.team});
  final TeamRef team;
  @override
  State<TeamComparePage> createState() => _TeamComparePageState();
}

class _TeamComparePageState extends State<TeamComparePage> {
  TeamRef? _other;
  TeamDetail? _detailA;
  TeamDetail? _detailB;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _pick() async {
    final picked = await pickTeam(context);
    if (picked == null || !mounted) return;
    setState(() {
      _other = picked;
      _detailB = null;
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Future<TeamDetail?> fetch(TeamRef? t) async {
      if (t == null || t.id.isEmpty) return null;
      try {
        return await api.team(t.id);
      } catch (_) {
        return TeamDetail(team: t);
      }
    }

    final results = await Future.wait([fetch(widget.team), fetch(_other)]);
    if (!mounted) return;
    setState(() {
      _detailA = results[0] ?? _detailA;
      _detailB = results[1] ?? _detailB;
      _loading = false;
    });
  }

  /// W/D/L counts from real finished results.
  ({int w, int d, int l, int gf, int ga}) _form(TeamDetail? detail) {
    var w = 0, d = 0, l = 0, gf = 0, ga = 0;
    if (detail == null) return (w: 0, d: 0, l: 0, gf: 0, ga: 0);
    for (final m in detail.results.where((m) => m.isFinished && m.hasScore)) {
      final isHome = m.home.id == detail.team.id;
      final scored = isHome ? m.homeScore! : m.awayScore!;
      final conceded = isHome ? m.awayScore! : m.homeScore!;
      gf += scored;
      ga += conceded;
      if (scored > conceded) {
        w++;
      } else if (scored == conceded) {
        d++;
      } else {
        l++;
      }
    }
    return (w: w, d: d, l: l, gf: gf, ga: ga);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.compare)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _teamSlot(context, widget.team, null)),
              Padding(
                padding: const EdgeInsets.only(top: 34),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.accentFill,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    app.fa ? 'در برابر' : 'VS',
                    style: TextStyle(
                      fontSize: app.fa ? 9 : 13,
                      fontWeight: FontWeight.w700,
                      color: context.onAccentFill,
                    ),
                  ),
                ),
              ),
              Expanded(child: _teamSlot(context, _other, _pick)),
            ],
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_other != null)
            _comparison(context),
        ],
      ),
    );
  }

  Widget _teamSlot(BuildContext context, TeamRef? team, VoidCallback? onTap) {
    final app = context.app;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          child: Column(
            children: [
              if (team == null) ...[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: context.greenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 30,
                    color: context.accentText,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  app.s.pickTeam,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ] else ...[
                TeamAvatar(team: team, size: 64, fa: app.fa),
                const SizedBox(height: 10),
                Text(
                  team.display(app.fa),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _comparison(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final fa = _form(_detailA);
    final fb = _form(_detailB);
    final hasResults =
        (_detailA?.results.isNotEmpty ?? false) ||
        (_detailB?.results.isNotEmpty ?? false);
    if (!hasResults &&
        (_detailA?.stats.isEmpty ?? true) &&
        (_detailB?.stats.isEmpty ?? true)) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            s.noDataHint,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    final rows = <(String, int, int)>[
      if (hasResults) ...[
        (s.won, fa.w, fb.w),
        (s.drawn, fa.d, fb.d),
        (s.lost, fa.l, fb.l),
        (s.goalsFor, fa.gf, fb.gf),
        (s.goalsAgainst, fa.ga, fb.ga),
      ],
    ];
    // Shared numeric performance stats, when both sides provide them.
    final statsA = _detailA?.stats ?? const {};
    final statsB = _detailB?.stats ?? const {};
    for (final key in statsA.keys) {
      final va = double.tryParse(statsA[key] ?? '');
      final vb = double.tryParse(statsB[key] ?? '');
      if (va != null && vb != null) rows.add((key, va.round(), vb.round()));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          children: [
            for (final (label, va, vb) in rows) ...[
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      digits(va, fa: app.fa),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: va >= vb ? context.accentText : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: context.muted),
                    ),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(
                      digits(vb, fa: app.fa),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: vb >= va ? context.accentText : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
            ],
          ],
        ),
      ),
    );
  }
}
