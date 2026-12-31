import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'league_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Search teams / players / leagues with debounce. Players open an info
/// sheet built only from search data (no invented detail page).
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  SearchResults? _results;
  bool _loading = false;
  bool _error = false;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _query = q;
        _results = null;
        _loading = false;
        _error = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(q));
  }

  Future<void> _search(String q) async {
    setState(() {
      _query = q;
      _loading = true;
      _error = false;
    });
    try {
      final results = await api.search(q);
      if (!mounted || _query != q) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || _query != q) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _playerSheet(PlayerRef player) {
    final app = context.app;
    final s = app.s;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.greenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_rounded,
                    size: 28,
                    color: context.accentText,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        s.playerInfo,
                        style: TextStyle(color: context.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (player.teamName != null)
              _infoRow(context, s.team, player.teamName!),
            if (player.position != null)
              _infoRow(context, s.position, player.position!),
            if (player.nationality != null)
              _infoRow(context, s.nationality, player.nationality!),
            const SizedBox(height: 10),
            Text(
              s.playerInfoHint,
              style: TextStyle(fontSize: 12.5, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(color: context.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.search)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                if (v.trim().length >= 2) _search(v.trim());
              },
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (_loading) return const SkeletonList(count: 5);
    if (_error) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: s.loadError,
        hint: s.loadErrorHint,
        actionLabel: s.retry,
        onAction: () => _search(_query),
      );
    }
    final results = _results;
    if (results == null) {
      return EmptyState(
        icon: Icons.search_rounded,
        title: s.search,
        hint: s.searchStart,
      );
    }
    if (results.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: s.searchEmpty,
        hint: s.searchStart,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (results.teams.isNotEmpty) ...[
          SectionTitle(title: s.teams),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < results.teams.length; i++) ...[
                  ListTile(
                    leading: TeamAvatar(team: results.teams[i], fa: app.fa),
                    title: Text(
                      results.teams[i].display(app.fa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle:
                        results.teams[i].name !=
                            results.teams[i].display(app.fa)
                        ? Text(results.teams[i].name)
                        : null,
                    trailing: IconButton(
                      icon: Icon(
                        app.isFavTeam(results.teams[i].id)
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: app.isFavTeam(results.teams[i].id)
                            ? GColors.amber
                            : context.muted,
                      ),
                      onPressed: () => app.toggleFavTeam(results.teams[i]),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TeamPage(team: results.teams[i]),
                      ),
                    ),
                  ),
                  if (i != results.teams.length - 1)
                    const Divider(indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ],
        if (results.leagues.isNotEmpty) ...[
          SectionTitle(title: s.leagues),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < results.leagues.length; i++) ...[
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: context.greenSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.emoji_events_outlined,
                        color: context.accentText,
                      ),
                    ),
                    title: Text(
                      results.leagues[i].display(app.fa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: results.leagues[i].country == null
                        ? null
                        : Text(results.leagues[i].country!),
                    trailing: IconButton(
                      icon: Icon(
                        app.isFavLeague(results.leagues[i].id)
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: app.isFavLeague(results.leagues[i].id)
                            ? GColors.amber
                            : context.muted,
                      ),
                      onPressed: () => app.toggleFavLeague(results.leagues[i]),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LeaguePage(league: results.leagues[i]),
                      ),
                    ),
                  ),
                  if (i != results.leagues.length - 1)
                    const Divider(indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ],
        if (results.players.isNotEmpty) ...[
          SectionTitle(title: s.players),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < results.players.length; i++) ...[
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: context.greenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: context.accentText,
                      ),
                    ),
                    title: Text(
                      results.players[i].name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: results.players[i].teamName == null
                        ? null
                        : Text(results.players[i].teamName!),
                    onTap: () => _playerSheet(results.players[i]),
                  ),
                  if (i != results.players.length - 1)
                    const Divider(indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
