import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/search_smart.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/fantasy.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'lineup_builder_page.dart';
import 'pitch.dart';
import 'widgets.dart';

/// Local-first fantasy: 100 virtual budget, 11 starters + captain,
/// formation, weekly transfers, points from real match events, team of
/// the week and a local private league. No money, no fake opponents.
class FantasyPage extends StatefulWidget {
  const FantasyPage({super.key});
  @override
  State<FantasyPage> createState() => _FantasyPageState();
}

class _FantasyPageState extends State<FantasyPage> {
  List<LeagueRef> _leagues = const [];
  LeagueRef? _league;
  FantasyPool? _pool;
  FantasySquad? _squad;
  List<TopScorer> _scorers = const [];
  String? _leagueCode;
  bool _loading = true;
  bool _poolError = false;
  bool _computing = false;
  Map<int, int> _lastPoints = const {};

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final leagues = await api.leagues();
      // Fantasy leagues: England + Iran first (pool availability), then rest.
      int rank(LeagueRef l) => switch (l.key) {
        'epl' => 0,
        'iran' => 1,
        _ => 2,
      };
      leagues.sort((a, b) => rank(a).compareTo(rank(b)));
      if (!mounted) return;
      setState(() {
        _leagues = leagues;
        _league = leagues.isEmpty ? null : leagues.first;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
    if (_league != null) await _loadLeague(_league!);
    final code = await (await FantasyStore.load()).leagueCode();
    if (mounted) setState(() => _leagueCode = code);
  }

  Future<void> _loadLeague(LeagueRef league) async {
    setState(() {
      _loading = true;
      _poolError = false;
      _league = league;
    });
    final store = await FantasyStore.load();
    final squad = store.squad(league.id);
    FantasyPool? pool;
    var scorers = const <TopScorer>[];
    try {
      pool = await api.fantasyPool(league.id);
    } catch (_) {
      pool = null;
    }
    try {
      final detail = await api.league(league.id);
      scorers = detail.topScorers;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _squad = squad;
      _pool = pool;
      _scorers = scorers;
      _poolError = pool == null || pool.players.isEmpty;
      _loading = false;
      _lastPoints = const {};
    });
  }

  Future<void> _save() async {
    final squad = _squad;
    if (squad == null) return;
    await (await FantasyStore.load()).save(squad);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _onSlotTap(int slot) async {
    final squad = _squad;
    final pool = _pool;
    if (squad == null) return;
    final app = context.app;
    final s = app.s;
    final existing = squad.slots[slot];
    if (existing != null) {
      final action = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: PlayerAvatar(
                  name: existing.display(app.fa),
                  image: existing.image,
                ),
                title: Text(existing.display(app.fa)),
                subtitle: Text(
                  '${existing.teamDisplay(app.fa) ?? ''} · ${s.virtualPrice} ${digits(existing.price.toStringAsFixed(1), fa: app.fa)}',
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.star_rounded, color: GColors.gold),
                title: Text(s.makeCaptain),
                onTap: () => Navigator.of(context).pop('captain'),
              ),
              ListTile(
                leading: const Icon(Icons.swap_horiz_rounded),
                title: Text(s.transfers),
                onTap: () => Navigator.of(context).pop('replace'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: GColors.liveRed,
                ),
                title: Text(s.removePlayer),
                onTap: () => Navigator.of(context).pop('remove'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      if (!mounted || action == null) return;
      if (action == 'captain') {
        setState(() => squad.captainSlot = slot);
        await _save();
        return;
      }
      if (action == 'remove') {
        setState(() => squad.remove(slot));
        await _save();
        return;
      }
      // replace falls through to the pool picker
    }
    if (pool == null || pool.players.isEmpty) {
      _snack(s.poolEmpty);
      return;
    }
    final group = squad.formation.slots[slot];
    final picked = await showModalBottomSheet<FantasyPlayer>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PoolPicker(
        pool: pool.players
            .where((p) => posGroupOf(p.position) == group)
            .toList(),
        group: group,
        squad: squad,
        slot: slot,
      ),
    );
    if (picked == null || !mounted) return;
    final error = squad.pickError(slot, picked, DateTime.now());
    if (error != null) {
      _snack(switch (error) {
        'budget' => s.overBudget,
        'already' => s.alreadyPicked,
        'transfers' => s.transfersLeft,
        _ => s.noData,
      });
      return;
    }
    setState(() => squad.pick(slot, picked, DateTime.now()));
    await _save();
  }

  Future<void> _computePoints() async {
    final squad = _squad;
    final league = _league;
    if (squad == null || league == null) return;
    final app = context.app;
    if (!squad.isComplete) {
      _snack(app.s.squadIncomplete);
      return;
    }
    setState(() => _computing = true);
    try {
      final detail = await api.league(league.id);
      final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 7));
      final recent = detail.fixturesPast
          .where(
            (m) =>
                m.isFinished &&
                (m.kickoffUtc == null || m.kickoffUtc!.isAfter(cutoff)),
          )
          .take(10)
          .toList();
      final details = <MatchDetail>[];
      for (final match in recent) {
        try {
          details.add(await api.match(match.id));
        } catch (_) {}
      }
      final result = FantasyScoring.squadPoints(squad, details);
      final wk = weekKey(DateTime.now());
      squad.history
        ..removeWhere((h) => h.week == wk)
        ..add((
          week: wk,
          points: result.total,
          at: DateTime.now().toIso8601String(),
        ));
      await _save();
      if (!mounted) return;
      setState(() => _lastPoints = result.bySlot);
      _snack(
        '${app.s.points}: ${digits(result.total, fa: app.fa)} '
        '(${digits(details.length, fa: app.fa)} ${app.fa ? 'بازی' : 'matches'})',
      );
    } catch (_) {
      _snack(app.s.loadError);
    } finally {
      if (mounted) setState(() => _computing = false);
    }
  }

  Future<void> _shareInvite() async {
    final app = context.app;
    final code = _leagueCode ?? '';
    await SharePlus.instance.share(
      ShareParams(
        text: app.fa
            ? 'به لیگ خصوصی فانتزی من در گل‌به‌گل بپیوند! کد لیگ: $code'
            : 'Join my private Gol-Be-Gol fantasy league! League code: $code',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final squad = _squad;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.fantasyTitle),
        actions: [
          IconButton(
            tooltip: s.lineupBuilder,
            icon: const Icon(Icons.dashboard_customize_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LineupBuilderPage()),
            ),
          ),
        ],
      ),
      body: _loading && squad == null
          ? const SkeletonList(count: 5)
          : RefreshIndicator(
              color: context.accentFill,
              onRefresh: () async {
                if (_league != null) await _loadLeague(_league!);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Text(
                    s.fantasyLocalNote,
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                  const SizedBox(height: 12),
                  if (_leagues.isNotEmpty)
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final league in _leagues) ...[
                            ChoiceChip(
                              label: Text(league.display(app.fa)),
                              selected: _league?.id == league.id,
                              onSelected: (_) => _loadLeague(league),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  if (_poolError) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.groups_outlined,
                              size: 36,
                              color: context.muted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              s.poolEmpty,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (squad != null) ...[
                    SectionTitle(title: s.myTeam),
                    _budgetBar(context, squad),
                    const SizedBox(height: 12),
                    _formationChips(context, squad),
                    const SizedBox(height: 12),
                    FormationPitch(
                      formation: squad.formation,
                      slots: {
                        for (final e in squad.slots.entries)
                          e.key: PitchSlot(
                            name: e.value.display(app.fa),
                            image: e.value.image,
                            subtitle: e.value.teamDisplay(app.fa),
                            badge: _lastPoints[e.key] == null
                                ? digits(
                                    e.value.price.toStringAsFixed(1),
                                    fa: app.fa,
                                  )
                                : '${digits(_lastPoints[e.key], fa: app.fa)} ${s.points}',
                            captain: squad.captainSlot == e.key,
                          ),
                      },
                      onSlotTap: _onSlotTap,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.tapSlotToPick,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: context.muted),
                    ),
                    if (_pool?.priceFormula != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${s.priceFormula}: ${_pool!.priceFormula}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: context.muted),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _statCard(
                            context,
                            s.totalPoints,
                            digits(squad.totalPoints, fa: app.fa),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _statCard(
                            context,
                            s.transfersLeft,
                            digits(
                              squad.transfersLeft(DateTime.now()),
                              fa: app.fa,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _statCard(
                            context,
                            s.captain,
                            squad.captainSlot == null
                                ? '–'
                                : (squad.slots[squad.captainSlot]
                                          ?.display(app.fa)
                                          .split(' ')
                                          .last ??
                                      '–'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _computing ? null : _computePoints,
                      icon: _computing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.calculate_outlined),
                      label: Text(s.computePoints),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.scoringFormula,
                      style: TextStyle(fontSize: 11.5, color: context.muted),
                    ),
                    if (squad.history.isNotEmpty) ...[
                      SectionTitle(title: s.pointsHistory),
                      Card(
                        child: Column(
                          children: [
                            for (final h in squad.history.reversed)
                              ListTile(
                                dense: true,
                                title: Text(digits(h.week, fa: app.fa)),
                                trailing: Text(
                                  '${digits(h.points, fa: app.fa)} ${s.points}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  _teamOfWeek(context),
                  SectionTitle(title: s.privateLeague),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${s.leagueCode}: ',
                                style: TextStyle(color: context.muted),
                              ),
                              Text(
                                _leagueCode ?? '…',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2,
                                  color: context.accentText,
                                ),
                              ),
                              const Spacer(),
                              FilledButton.icon(
                                onPressed: _shareInvite,
                                icon: const Icon(Icons.share_rounded, size: 17),
                                label: Text(s.shareInvite),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.localLeagueNote,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const ProfileAvatar(size: 38),
                            title: Text(
                              app.profileName.trim().isEmpty
                                  ? s.myTeam
                                  : app.profileName.trim(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(_league?.display(app.fa) ?? ''),
                            trailing: Text(
                              '${digits(squad?.totalPoints ?? 0, fa: app.fa)} ${s.points}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _budgetBar(BuildContext context, FantasySquad squad) {
    final app = context.app;
    final s = app.s;
    final frac = (squad.spent / fantasyBudget).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  '${s.budget}: ${digits(squad.spent.toStringAsFixed(1), fa: app.fa)} / ${digits(fantasyBudget.toStringAsFixed(0), fa: app.fa)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  '${s.remaining}: ${digits(squad.remaining.toStringAsFixed(1), fa: app.fa)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: squad.remaining < 0
                        ? GColors.liveRed
                        : context.accentText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: frac,
                minHeight: 8,
                backgroundColor: context.surface2,
                color: squad.remaining < 0
                    ? GColors.liveRed
                    : context.accentFill,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${digits(squad.slots.length, fa: app.fa)}/${digits(11, fa: app.fa)} · ${s.virtualPrice}',
              style: TextStyle(fontSize: 11.5, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formationChips(BuildContext context, FantasySquad squad) {
    final app = context.app;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final f in formations) ...[
            ChoiceChip(
              label: Text(digits(f.name, fa: app.fa)),
              selected: squad.formationName == f.name,
              onSelected: (_) async {
                setState(() => squad.setFormation(f.name));
                await _save();
              },
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _statCard(BuildContext context, String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: context.accentText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamOfWeek(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final result = teamOfWeek(_pool?.players ?? const [], _scorers);
    if (result.xi.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          title: s.teamOfWeek,
          trailing: Text(
            result.basis == 'rating' ? s.totwByRating : s.totwByGoals,
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
        ),
        FormationPitch(
          formation: formationByName('4-3-3'),
          slots: {
            for (final e in result.xi.entries)
              e.key: PitchSlot(
                name: e.value.display(app.fa),
                image: e.value.image,
                subtitle: e.value.teamDisplay(app.fa),
                badge: result.basis == 'rating' && e.value.rating != null
                    ? digits(e.value.rating!.toStringAsFixed(1), fa: app.fa)
                    : (e.value.goals == null
                          ? null
                          : '${digits(e.value.goals, fa: app.fa)} ${s.goals}'),
              ),
          },
        ),
      ],
    );
  }
}

/// Pool picker for one position group, with search + price/rating sort.
class _PoolPicker extends StatefulWidget {
  const _PoolPicker({
    required this.pool,
    required this.group,
    required this.squad,
    required this.slot,
  });
  final List<FantasyPlayer> pool;
  final PosGroup group;
  final FantasySquad squad;
  final int slot;
  @override
  State<_PoolPicker> createState() => _PoolPickerState();
}

class _PoolPickerState extends State<_PoolPicker> {
  String _query = '';
  bool _byRating = false;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    var players = [...widget.pool];
    if (_query.trim().isNotEmpty) {
      final q = normalizeSearch(_query);
      players = players
          .where(
            (p) =>
                normalizeSearch(p.name).contains(q) ||
                normalizeSearch(p.nameFa ?? '').contains(q) ||
                fuzzyScore(_query, p.name) >= 0.65,
          )
          .toList();
    }
    players.sort(
      (a, b) => _byRating
          ? (b.rating ?? 0).compareTo(a.rating ?? 0)
          : b.price.compareTo(a.price),
    );
    final title = switch (widget.group) {
      PosGroup.gk => s.goalkeeper,
      PosGroup.def => s.defenders,
      PosGroup.mid => s.midfielders,
      PosGroup.fwd => s.forwards,
    };
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.82,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: context.border,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Row(
              children: [
                Text(
                  '$title · ${s.pickFromPool}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                ChoiceChip(
                  label: Text(s.virtualPrice),
                  selected: !_byRating,
                  onSelected: (_) => setState(() => _byRating = false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(s.rating),
                  selected: _byRating,
                  onSelected: (_) => setState(() => _byRating = true),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: players.isEmpty
                ? EmptyState(
                    icon: Icons.groups_outlined,
                    title: s.poolEmpty,
                    hint: s.noDataHint,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: players.length,
                    itemBuilder: (context, i) {
                      final p = players[i];
                      final error = widget.squad.pickError(
                        widget.slot,
                        p,
                        DateTime.now(),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: PlayerAvatar(
                              name: p.display(app.fa),
                              image: p.image,
                            ),
                            title: Text(
                              p.display(app.fa),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              [
                                ?p.teamDisplay(app.fa),
                                if (p.goals != null)
                                  '${digits(p.goals, fa: app.fa)} ${s.goals}',
                                if (p.rating != null)
                                  '${s.rating} ${digits(p.rating!.toStringAsFixed(1), fa: app.fa)}',
                              ].join(' · '),
                            ),
                            trailing: Text(
                              digits(p.price.toStringAsFixed(1), fa: app.fa),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: error == 'budget'
                                    ? GColors.liveRed
                                    : context.accentText,
                              ),
                            ),
                            enabled: error == null,
                            onTap: error == null
                                ? () => Navigator.of(context).pop(p)
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
