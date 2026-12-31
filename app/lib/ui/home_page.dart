import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../data/widget_sync.dart';
import 'compare_page.dart';
import 'league_page.dart';
import 'lineup_builder_page.dart';
import 'match_page.dart';
import 'profile_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

/// Home: live matches, favorites, date strip, league filter, grouped
/// fixtures, offline cache fallback, 60s auto-refresh while anything is live.
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime _date = DateTime.now();
  List<LeagueGroup> _groups = const [];
  List<Match> _live = const [];
  String? _leagueFilter;
  bool _loading = true;
  bool _fromCache = false;
  bool _online = true;
  DateTime? _updatedAt;
  Timer? _timer;

  bool get _isToday => dateKey(_date) == dateKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_live.isNotEmpty || _isToday) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    final cache = await FixturesCache.load();
    try {
      final results = await Future.wait([
        api.fixtures(_date),
        if (_isToday) api.live() else Future.value(const <Match>[]),
      ]);
      if (!mounted) return;
      final groups = results[0] as List<LeagueGroup>;
      final live = results[1] as List<Match>;
      await cache.save(dateKey(_date), groups);
      setState(() {
        _groups = groups;
        _live = live;
        _loading = false;
        _fromCache = false;
        _online = true;
        _updatedAt = DateTime.now();
      });
      if (!mounted) return;
      final fa = context.app.fa;
      unawaited(WidgetSync.update(live.take(3).toList(), fa: fa));
    } catch (_) {
      if (!mounted) return;
      final cached = cache.read(dateKey(_date));
      setState(() {
        _loading = false;
        _online = false;
        if (cached != null) {
          _groups = cached.groups;
          _fromCache = true;
          _updatedAt = cached.savedAt;
        }
      });
    }
  }

  void _setDate(DateTime date) {
    setState(() {
      _date = DateTime(date.year, date.month, date.day);
      _leagueFilter = null;
    });
    _load();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) _setDate(picked);
  }

  void _openMatch(Match match) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => MatchPage(match: match)));
  }

  void _openLeague(LeagueRef league) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => LeaguePage(league: league)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.accentFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.sports_soccer_rounded,
                color: context.onAccentFill,
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.appName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                Text(
                  s.tagline,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.muted,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          _connectionChip(context),
          IconButton(
            tooltip: s.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsPage())),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ProfilePage())),
              child: const ProfileAvatar(size: 36),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _dateStrip(context),
          if (_fromCache) _cacheBanner(context),
          Expanded(
            child: RefreshIndicator(
              color: GColors.green,
              onRefresh: () => _load(silent: true),
              child: _body(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolsRow(BuildContext context) {
    final s = context.app.s;
    final tools = <(IconData, String, Widget)>[
      (
        Icons.dashboard_customize_outlined,
        s.lineupBuilder,
        const LineupBuilderPage(),
      ),
      (Icons.compare_arrows_rounded, s.comparePlayers, const ComparePage()),
      (Icons.person_outline_rounded, s.profile, const ProfilePage()),
      (Icons.settings_outlined, s.settings, const SettingsPage()),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: s.tools),
        Row(
          children: [
            for (var i = 0; i < tools.length; i++) ...[
              Expanded(
                child: Appear(
                  index: i,
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => tools[i].$3)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 4,
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: context.greenSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                tools[i].$1,
                                color: context.accentText,
                                size: 21,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              tools[i].$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (i != tools.length - 1) const SizedBox(width: 10),
            ],
          ],
        ),
      ],
    );
  }

  Widget _connectionChip(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final updated = _updatedAt == null
        ? ''
        : ' · ${two(_updatedAt!.hour, fa: app.fa)}:${two(_updatedAt!.minute, fa: app.fa)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _online ? context.greenSoft : context.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: _online ? GColors.green : GColors.liveRed,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${_online ? s.online : s.offline}$updated',
            style: TextStyle(fontSize: 11, color: context.muted),
          ),
        ],
      ),
    );
  }

  Widget _cacheBanner(BuildContext context) {
    final app = context.app;
    return Container(
      width: double.infinity,
      color: GColors.amber.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 16, color: GColors.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${app.s.savedData}'
              '${_updatedAt == null ? '' : ' · ${app.s.lastUpdated} ${two(_updatedAt!.hour, fa: app.fa)}:${two(_updatedAt!.minute, fa: app.fa)}'}',
              style: const TextStyle(fontSize: 12, color: GColors.amber),
            ),
          ),
          TextButton(onPressed: _load, child: Text(app.s.retry)),
        ],
      ),
    );
  }

  Widget _dateStrip(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final today = DateTime.now();
    final days = [
      for (var i = -3; i <= 3; i++)
        DateTime(today.year, today.month, today.day + i),
    ];
    String label(DateTime d) {
      final diff = DateTime(
        d.year,
        d.month,
        d.day,
      ).difference(DateTime(today.year, today.month, today.day)).inDays;
      return switch (diff) {
        -1 => s.yesterday,
        0 => s.today,
        1 => s.tomorrow,
        _ => weekdayShort(d, fa: app.fa),
      };
    }

    return SizedBox(
      height: 74,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        children: [
          for (final d in days) ...[
            _dateChip(context, d, label(d)),
            const SizedBox(width: 8),
          ],
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _pickDate,
            child: Container(
              width: 58,
              decoration: BoxDecoration(
                color: context.surface2,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.border),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    size: 20,
                    color: context.accentText,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.pickDate,
                    style: TextStyle(fontSize: 10, color: context.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateChip(BuildContext context, DateTime d, String label) {
    final app = context.app;
    final selected = dateKey(d) == dateKey(_date);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _setDate(d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 64,
        decoration: BoxDecoration(
          color: selected ? GColors.green : context.surface2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? GColors.green : context.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : context.muted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              shortDate(d, fa: app.fa, jalali: app.jalali),
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (_loading && _groups.isEmpty) return const SkeletonList();

    final filtered = _leagueFilter == null
        ? _groups
        : _groups.where((g) => g.league.id == _leagueFilter).toList();
    final favMatches = <Match>[
      for (final g in _groups)
        for (final m in g.matches)
          if (app.isFavTeam(m.home.id) ||
              app.isFavTeam(m.away.id) ||
              app.isNotifyMatch(m.id))
            m,
    ];

    if (_groups.isEmpty && _live.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _toolsRow(context),
          const SizedBox(height: 60),
          EmptyState(
            icon: _online
                ? Icons.sports_soccer_outlined
                : Icons.cloud_off_rounded,
            title: _online ? s.noMatches : s.loadError,
            hint: _online ? s.noMatchesHint : s.loadErrorHint,
            actionLabel: s.retry,
            onAction: _load,
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _toolsRow(context),
        if (_isToday && _live.isNotEmpty) ...[
          SectionTitle(
            title: s.liveNow,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LiveDot(),
                const SizedBox(width: 6),
                Text(
                  digits(_live.length, fa: app.fa),
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          for (final m in _live) ...[
            MatchCard(match: m, showLeague: true, onTap: () => _openMatch(m)),
            const SizedBox(height: 10),
          ],
        ],
        if (favMatches.isNotEmpty) ...[
          SectionTitle(title: s.favoriteMatches),
          for (final m in favMatches) ...[
            MatchCard(match: m, showLeague: true, onTap: () => _openMatch(m)),
            const SizedBox(height: 10),
          ],
        ],
        if (_groups.length > 1) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: Text(s.allLeagues),
                  selected: _leagueFilter == null,
                  onSelected: (_) => setState(() => _leagueFilter = null),
                ),
                for (final g in _groups) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(g.league.display(app.fa)),
                    selected: _leagueFilter == g.league.id,
                    onSelected: (_) =>
                        setState(() => _leagueFilter = g.league.id),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: EmptyState(
              icon: Icons.sports_soccer_outlined,
              title: s.noMatches,
              hint: s.noMatchesHint,
            ),
          )
        else
          for (final group in filtered) ...[
            LeagueHeader(
              league: group.league,
              onTap: () => _openLeague(group.league),
            ),
            for (final m in group.matches) ...[
              MatchCard(match: m, onTap: () => _openMatch(m)),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}
