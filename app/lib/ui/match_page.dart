import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/fcm.dart';
import '../data/live_socket.dart';
import '../data/models.dart';
import '../data/notifications.dart';
import '../data/store.dart';
import 'advanced_tabs.dart';
import 'league_page.dart';
import 'player_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Match detail: score header, events timeline, pitch lineups, comparative
/// stats, league table, head-to-head, favorite/notify/share actions.
/// Refreshes by polling (30s live / 60s otherwise); the experimental live
/// socket replaces polling when enabled in settings, with polling fallback.
class MatchPage extends StatefulWidget {
  const MatchPage({super.key, required this.match});
  final Match match;
  @override
  State<MatchPage> createState() => _MatchPageState();
}

class _MatchPageState extends State<MatchPage>
    with SingleTickerProviderStateMixin {
  MatchDetail? _detail;
  List<StandingRow> _standings = const [];
  bool _loading = true;
  bool _error = false;
  Timer? _timer;
  LiveSocket? _socket;
  final _shareKey = GlobalKey();
  late final TabController _tabs;

  // Advanced data (shot map/momentum/ratings/heatmap), loaded lazily when
  // an advanced tab first builds; the API cache gates live refetches to
  // once per 60s while this page polls.
  AdvancedMatch? _advanced;
  bool _advancedLoading = false;
  bool _advancedError = false;
  bool _advancedRequested = false;

  Match get _match => _detail?.match ?? widget.match;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 10, vsync: this);
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startRefresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    _timer?.cancel();
    _socket?.dispose();
    super.dispose();
  }

  Future<void> _loadAdvanced({bool force = false}) async {
    if (_advancedLoading && !force) return;
    _advancedRequested = true;
    if (mounted) {
      setState(() {
        _advancedLoading = true;
        if (force) _advancedError = false;
      });
    }
    try {
      final match = _match;
      final data = await api.matchAdvanced(
        kickoffUtc: match.kickoffUtc,
        homeName: match.home.name,
        awayName: match.away.name,
        status: match.status,
        force: force,
      );
      if (!mounted) return;
      setState(() {
        _advanced = data;
        _advancedLoading = false;
        _advancedError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _advancedLoading = false;
        _advancedError = _advanced == null;
      });
    }
  }

  Future<void> _startRefresh() async {
    final app = context.app;
    if (app.liveSocket && _match.isLive) {
      _socket = LiveSocket(
        matchId: _match.id,
        onMatch: (m) {
          if (!mounted) return;
          setState(() {
            _detail = _detail?.copyWith(match: m);
          });
          // Events/stats still need an occasional full refresh.
          _load(silent: true);
        },
        onClosed: () {
          if (mounted) _startPolling();
        },
      );
      final ok = await _socket!.connect();
      if (ok) return;
    }
    _startPolling();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: _match.isLive ? 30 : 60), (_) {
      if (_match.isFinished) {
        _timer?.cancel();
        return;
      }
      _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = false;
      });
    }
    try {
      final detail = await api.match(widget.match.id);
      List<StandingRow> standings = _standings;
      if (detail.match.leagueId.isNotEmpty) {
        try {
          standings = await api.standings(detail.match.leagueId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _standings = standings;
        _loading = false;
        _error = false;
      });
      // Keep advanced tabs fresh alongside the page poll; the API cache
      // limits live refetches to once per 60s.
      if (_advancedRequested) unawaited(_loadAdvanced());
      if (!mounted) return;
      final app = context.app;
      if (app.isNotifyMatch(detail.match.id)) {
        unawaited(app.updateNotifyMatch(detail.match));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _detail == null;
      });
    }
  }

  Future<void> _toggleNotify() async {
    final app = context.app;
    final on = await app.toggleNotifyMatch(_match);
    if (on) {
      await Notifier.instance.requestPermission();
      unawaited(Fcm.instance.subscribeMatch(_match.id));
      unawaited(syncBackgroundWork(enabled: app.notifEnabled));
    } else {
      unawaited(Fcm.instance.unsubscribeMatch(_match.id));
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(on ? app.s.notifyOn : app.s.notifyOff)),
    );
  }

  Future<void> _share() async {
    try {
      final boundary =
          _shareKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/gol_be_gol_${_match.id}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      if (!mounted) return;
      final app = context.app;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text:
              '${_match.home.display(app.fa)} '
              '${_match.homeScore ?? ''} - ${_match.awayScore ?? ''} '
              '${_match.away.display(app.fa)} · ${app.s.appName}',
        ),
      );
    } catch (e) {
      debugPrint('Share failed: $e');
    }
  }

  void _openTeam(TeamRef team) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TeamPage(team: team)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = _match;
    final notifyOn = app.isNotifyMatch(match.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          match.leagueDisplay(app.fa),
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: s.notifyMatch,
            icon: Icon(
              notifyOn
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
            ),
            color: notifyOn ? GColors.amber : null,
            onPressed: _toggleNotify,
          ),
          IconButton(
            tooltip: s.shareResult,
            icon: const Icon(Icons.share_rounded),
            onPressed: _share,
          ),
        ],
      ),
      body: _loading && _detail == null
          ? const SkeletonList(count: 5)
          : _error
          ? EmptyState(
              icon: Icons.cloud_off_rounded,
              title: s.loadError,
              hint: s.loadErrorHint,
              actionLabel: s.retry,
              onAction: _load,
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: RepaintBoundary(
                    key: _shareKey,
                    child: _headerCard(context),
                  ),
                ),
                if (_detail?.venue != null || _detail?.referee != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Wrap(
                      spacing: 16,
                      children: [
                        if (_detail?.venue != null)
                          _metaChip(
                            context,
                            Icons.stadium_outlined,
                            '${s.venue}: ${_detail!.venue}',
                          ),
                        if (_detail?.referee != null)
                          _metaChip(
                            context,
                            Icons.sports_outlined,
                            '${s.referee}: ${_detail!.referee}',
                          ),
                      ],
                    ),
                  ),
                TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: s.overview),
                    Tab(text: s.lineups),
                    Tab(text: s.stats),
                    Tab(text: s.shotMap),
                    Tab(text: s.momentum),
                    Tab(text: s.playerRatings),
                    Tab(text: s.heatmap),
                    Tab(text: s.timeline),
                    Tab(text: s.h2h),
                    Tab(text: s.table),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      _tabList(context, [
                        SectionTitle(title: s.events),
                        _eventsCard(context),
                        if ((_detail?.commentary ?? const []).isNotEmpty) ...[
                          SectionTitle(title: s.commentary),
                          _commentaryCard(context),
                        ],
                      ]),
                      _tabList(context, [_lineupsSection(context)]),
                      _tabList(context, [_statsCard(context)]),
                      _advancedTab(context, AdvancedSection.shotMap),
                      _advancedTab(context, AdvancedSection.momentum),
                      _advancedTab(context, AdvancedSection.ratings),
                      _advancedTab(context, AdvancedSection.heatmap),
                      _tabList(context, [_eventsCard(context)]),
                      _tabList(context, [_h2hSection(context)]),
                      _tabList(context, [_tableSection(context)]),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _advancedTab(BuildContext context, AdvancedSection section) {
    final app = context.app;
    return RefreshIndicator(
      color: context.accentFill,
      onRefresh: () async {
        await _load(silent: true);
        await _loadAdvanced(force: true);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          AdvancedTabView(
            match: _match,
            section: section,
            data: _advanced,
            loading: _advancedLoading,
            error: _advancedError,
            spoilerHidden: app.scoreHidden(_match.id),
            onReveal: () => app.reveal(_match.id),
            onEnsureLoaded: () {
              if (!_advancedRequested) unawaited(_loadAdvanced());
            },
            onRetry: () => unawaited(_loadAdvanced(force: true)),
          ),
        ],
      ),
    );
  }

  Widget _tabList(BuildContext context, List<Widget> children) {
    return RefreshIndicator(
      color: context.accentFill,
      onRefresh: () => _load(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: children,
      ),
    );
  }

  Widget _commentaryCard(BuildContext context) {
    final app = context.app;
    final items = _detail?.commentary ?? const <CommentaryItem>[];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(
                        item.time == null
                            ? ''
                            : '${digits(item.time, fa: app.fa)}${app.s.minuteMark}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: context.accentText,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item.text,
                        style: const TextStyle(fontSize: 13.5, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _h2hSection(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (_detail == null || _detail!.h2h.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            s.noH2h,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final m in _detail!.h2h) ...[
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

  Widget _tableSection(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final match = _match;
    if (_standings.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            s.noStandings,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LeaguePage(
                  league: LeagueRef(
                    id: match.leagueId,
                    name: match.leagueName,
                    nameFa: match.leagueNameFa,
                    country: match.country,
                  ),
                ),
              ),
            ),
            child: Text(match.leagueDisplay(app.fa)),
          ),
        ),
        StandingsTable(
          rows: _standings,
          highlightTeamIds: {match.home.id, match.away.id},
          onTeamTap: _openTeam,
        ),
      ],
    );
  }

  Widget _metaChip(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: context.muted),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 12.5, color: context.muted)),
      ],
    );
  }

  Widget _headerCard(BuildContext context) {
    final app = context.app;
    final match = _match;
    final hidden = app.scoreHidden(match.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: _headerTeam(context, match.home)),
                SizedBox(
                  width: 118,
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: hidden ? () => app.reveal(match.id) : null,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: hidden
                              ? Column(
                                  key: const ValueKey('hidden'),
                                  children: [
                                    Icon(
                                      Icons.visibility_off_outlined,
                                      size: 30,
                                      color: context.muted,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      app.s.tapToReveal,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: context.muted,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  match.hasScore &&
                                          match.status != MatchStatus.scheduled
                                      ? '${digits(match.homeScore, fa: app.fa)} - ${digits(match.awayScore, fa: app.fa)}'
                                      : kickoffTime(
                                          match.kickoffUtc,
                                          tz: app.tz,
                                          fa: app.fa,
                                        ),
                                  key: ValueKey(
                                    '${match.homeScore}-${match.awayScore}-${match.status}',
                                  ),
                                  style: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w700,
                                    color: match.isLive
                                        ? GColors.liveRed
                                        : null,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (match.isLive) ...[
                            const LiveDot(),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            statusLabel(context, match),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: match.isLive
                                  ? GColors.liveRed
                                  : context.muted,
                            ),
                          ),
                        ],
                      ),
                      if (match.kickoffUtc != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          displayDate(
                            inTz(match.kickoffUtc!, app.tz),
                            fa: app.fa,
                            jalali: app.jalali,
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(child: _headerTeam(context, match.away)),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${match.leagueDisplay(app.fa)} · ${app.s.appName}',
              style: TextStyle(fontSize: 11.5, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerTeam(BuildContext context, TeamRef team) {
    final app = context.app;
    final fav = app.isFavTeam(team.id);
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _openTeam(team),
          child: TeamAvatar(team: team, size: 58, fa: app.fa),
        ),
        const SizedBox(height: 8),
        Text(
          team.display(app.fa),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(
            fav ? Icons.star_rounded : Icons.star_border_rounded,
            color: fav ? GColors.amber : context.muted,
          ),
          onPressed: () async {
            await app.toggleFavTeam(team);
            if (app.isFavTeam(team.id)) {
              unawaited(Fcm.instance.subscribeTeam(team.id));
            } else {
              unawaited(Fcm.instance.unsubscribeTeam(team.id));
            }
          },
        ),
      ],
    );
  }

  Widget _eventsCard(BuildContext context) {
    final app = context.app;
    final events = _detail?.events ?? const <MatchEvent>[];
    if (events.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            app.s.noEvents,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    final sorted = [...events]
      ..sort(
        (a, b) => (int.tryParse(a.minute ?? '') ?? 0).compareTo(
          int.tryParse(b.minute ?? '') ?? 0,
        ),
      );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final e in sorted)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        e.minute == null
                            ? ''
                            : '${digits(e.minute, fa: app.fa)}${app.s.minuteMark}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _eventIcon(context, e),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (e.detail != null)
                            Text(
                              app.fa ? e.detail! : e.detail!,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      e.side == 'home'
                          ? _match.home.display(app.fa)
                          : e.side == 'away'
                          ? _match.away.display(app.fa)
                          : '',
                      style: TextStyle(fontSize: 11.5, color: context.muted),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _eventIcon(BuildContext context, MatchEvent e) {
    final (icon, color) = switch (e.type) {
      'goal' => (Icons.sports_soccer_rounded, context.accentText),
      'card' => (
        Icons.style_rounded,
        e.isRedCard ? GColors.liveRed : GColors.amber,
      ),
      'sub' => (Icons.swap_horiz_rounded, context.muted),
      _ => (Icons.circle_outlined, context.muted),
    };
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: context.greenSoft,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }

  Widget _lineupsSection(BuildContext context) {
    final app = context.app;
    final lineups = _detail?.lineups ?? const Lineups();
    if (lineups.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            app.s.noLineups,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    return Column(
      children: [
        _PitchView(match: _match, lineups: lineups),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _squadList(
                context,
                _match.home,
                lineups.home,
                lineups.homeFormation,
                lineups.homeSubs,
                coach: _detail?.homeCoach ?? lineups.homeCoach,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _squadList(
                context,
                _match.away,
                lineups.away,
                lineups.awayFormation,
                lineups.awaySubs,
                coach: _detail?.awayCoach ?? lineups.awayCoach,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _squadList(
    BuildContext context,
    TeamRef team,
    List<LineupPlayer> players,
    String? formation,
    List<LineupPlayer> subs, {
    String? coach,
  }) {
    final app = context.app;
    Widget row(LineupPlayer p) => InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: (p.id == null || p.id!.isEmpty)
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PlayerPage(
                  player: PlayerRef(
                    id: p.id!,
                    name: p.name,
                    nameFa: p.nameFa,
                    image: p.image,
                    position: p.position,
                    number: p.number,
                    rating: p.rating,
                    teamId: team.id,
                    teamName: team.name,
                    teamNameFa: team.nameFa,
                  ),
                ),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            PlayerAvatar(name: p.display(app.fa), image: p.image, size: 28),
            const SizedBox(width: 7),
            SizedBox(
              width: 22,
              child: Text(
                p.number == null ? '' : digits(p.number, fa: app.fa),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.accentText,
                ),
              ),
            ),
            Expanded(
              child: Text(
                p.display(app.fa),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
            if (p.rating != null) RatingBadge(rating: p.rating!),
          ],
        ),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${team.display(app.fa)}${formation == null ? '' : ' · ${digits(formation, fa: app.fa)}'}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            if (coach != null) ...[
              const SizedBox(height: 3),
              Text(
                '${app.s.coach}: $coach',
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ],
            const SizedBox(height: 8),
            for (final p in players) row(p),
            if (subs.isNotEmpty) ...[
              const Divider(height: 20),
              Text(
                app.s.substitutes,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.muted,
                ),
              ),
              const SizedBox(height: 4),
              for (final p in subs) row(p),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statsCard(BuildContext context) {
    final app = context.app;
    final stats = _detail?.stats ?? const <MatchStat>[];
    if (stats.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            app.s.noStats,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: [
            for (final stat in stats) ...[
              Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      digits(stat.home, fa: app.fa),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      stat.display(app.fa),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: context.muted),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      digits(stat.away, fa: app.fa),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              _statBar(context, stat),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statBar(BuildContext context, MatchStat stat) {
    final total = stat.homeNum + stat.awayNum;
    final homeFrac = total == 0 ? 0.5 : stat.homeNum / total;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Row(
          children: [
            Container(
              width: w * homeFrac,
              height: 5,
              decoration: BoxDecoration(
                color: GColors.green,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 5,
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

/// Formation-based pitch view. Rows come from the formation string
/// (e.g. "4-2-3-1"); players fill rows in lineup order after the goalkeeper.
/// Falls back to grouping by position label when no formation is given.
class _PitchView extends StatelessWidget {
  const _PitchView({required this.match, required this.lineups});
  final Match match;
  final Lineups lineups;

  List<List<LineupPlayer>> _rows(
    List<LineupPlayer> players,
    String? formation,
  ) {
    if (players.isEmpty) return const [];
    final gk = players
        .where((p) => (p.position ?? '').toLowerCase().contains('goal'))
        .toList();
    final rest = players.where((p) => !gk.contains(p)).toList();
    final counts = (formation ?? '')
        .split('-')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .where((e) => e > 0)
        .toList();
    final rows = <List<LineupPlayer>>[
      if (gk.isNotEmpty) [gk.first],
    ];
    if (counts.isNotEmpty &&
        counts.fold(0, (a, b) => a + b) >= rest.length - 1) {
      var i = 0;
      for (final count in counts) {
        if (i >= rest.length) break;
        rows.add(rest.sublist(i, (i + count).clamp(0, rest.length)));
        i += count;
      }
      if (i < rest.length) rows.add(rest.sublist(i));
    } else {
      // Group by position label, defence to attack.
      const order = ['defend', 'midfield', 'forward', 'attack'];
      final groups = <String, List<LineupPlayer>>{};
      for (final p in rest) {
        groups.putIfAbsent(p.position ?? '', () => []).add(p);
      }
      final keys = groups.keys.toList()
        ..sort((a, b) {
          int rank(String k) {
            final i = order.indexWhere((o) => k.toLowerCase().contains(o));
            return i < 0 ? 99 : i;
          }

          return rank(a).compareTo(rank(b));
        });
      rows.addAll([for (final k in keys) groups[k]!]);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final homeRows = _rows(lineups.home, lineups.homeFormation);
    final awayRows = _rows(lineups.away, lineups.awayFormation);
    if (homeRows.isEmpty && awayRows.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        color: const Color(0xFF14532D),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            _teamLabel(context, match.home, lineups.homeFormation),
            const SizedBox(height: 8),
            // Home attacks downward: GK first (top), forwards near middle.
            for (final row in homeRows) _pitchRow(context, row, home: true),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const Expanded(child: Divider(color: Colors.white38)),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white38),
                    ),
                    child: const Icon(
                      Icons.sports_soccer_rounded,
                      color: Colors.white54,
                      size: 20,
                    ),
                  ),
                  const Expanded(child: Divider(color: Colors.white38)),
                ],
              ),
            ),
            // Away mirrored: forwards near middle, GK last (bottom).
            for (final row in awayRows.reversed)
              _pitchRow(context, row, home: false),
            const SizedBox(height: 8),
            _teamLabel(context, match.away, lineups.awayFormation),
            const SizedBox(height: 2),
            Text(
              app.fa ? 'ترکیب روی زمین' : 'Lineups on the pitch',
              style: const TextStyle(color: Colors.white54, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamLabel(BuildContext context, TeamRef team, String? formation) {
    final app = context.app;
    return Text(
      '${team.display(app.fa)}${formation == null ? '' : ' · ${digits(formation, fa: app.fa)}'}',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _pitchRow(
    BuildContext context,
    List<LineupPlayer> row, {
    required bool home,
  }) {
    final app = context.app;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final p in row)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: (p.id == null || p.id!.isEmpty)
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlayerPage(
                          player: PlayerRef(
                            id: p.id!,
                            name: p.name,
                            nameFa: p.nameFa,
                            image: p.image,
                            position: p.position,
                            number: p.number,
                            rating: p.rating,
                          ),
                        ),
                      ),
                    ),
              child: SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: home
                                ? Colors.white
                                : const Color(0xFF0B0F0C),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: home ? GColors.green : Colors.white,
                              width: 1.6,
                            ),
                          ),
                          alignment: Alignment.center,
                          child:
                              (p.image != null && p.image!.startsWith('http'))
                              ? ClipOval(
                                  child: Image.network(
                                    p.image!,
                                    width: 30,
                                    height: 30,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Text(
                                      p.number == null
                                          ? ''
                                          : digits(p.number, fa: app.fa),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: home
                                            ? const Color(0xFF14532D)
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  p.number == null
                                      ? ''
                                      : digits(p.number, fa: app.fa),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: home
                                        ? const Color(0xFF14532D)
                                        : Colors.white,
                                  ),
                                ),
                        ),
                        if (p.rating != null)
                          PositionedDirectional(
                            end: -10,
                            top: -6,
                            child: RatingBadge(rating: p.rating!),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      p.display(app.fa).split(' ').last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
