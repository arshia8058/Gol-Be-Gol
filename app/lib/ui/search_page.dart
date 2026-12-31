import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/search_smart.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'league_page.dart';
import 'player_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Smart search: Persian/Arabic + English normalization, fa<->en alias
/// translation (آرسنال -> Arsenal), typo-tolerant fuzzy re-ranking,
/// autocomplete from recent searches + aliases + cached results, recent
/// searches and cached results for offline/instant repeats.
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
  bool _fromCache = false;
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
    setState(() => _query = q);
    if (q.length < 2) {
      setState(() {
        _results = null;
        _loading = false;
        _error = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(q));
  }

  SearchResults _rank(SearchResults results, String query) {
    final resolved = resolveSearchQuery(query);
    return SearchResults(
      teams: rankByRelevance(
        dedupeByName(results.teams, (t) => t.name),
        resolved,
        (t) => [t.name, t.nameFa ?? ''],
      ),
      leagues: rankByRelevance(
        dedupeByName(results.leagues, (l) => l.name),
        resolved,
        (l) => [l.name, l.nameFa ?? ''],
      ),
      players: rankByRelevance(
        dedupeByName(results.players, (p) => p.name),
        resolved,
        (p) => [p.name, p.nameFa ?? ''],
      ),
    );
  }

  Future<void> _search(String q) async {
    final app = context.app;
    final cacheKey = normalizeSearch(q);
    final cached = app.cachedSearch(cacheKey);
    setState(() {
      _query = q;
      _loading = cached == null;
      _error = false;
      _fromCache = cached != null;
      if (cached != null) _results = _rank(cached, q);
    });
    try {
      final results = await api.search(resolveSearchQuery(q));
      if (!mounted || _query != q) return;
      final ranked = _rank(results, q);
      setState(() {
        _results = ranked;
        _loading = false;
        _fromCache = false;
      });
      unawaited(app.cacheSearch(cacheKey, results));
      if (!ranked.isEmpty) unawaited(app.addRecentSearch(q));
    } catch (_) {
      if (!mounted || _query != q) return;
      setState(() {
        _loading = false;
        _error = _results == null;
      });
    }
  }

  void _submitSuggestion(String value) {
    _controller.text = value;
    _controller.selection = TextSelection.collapsed(offset: value.length);
    _onChanged(value);
    if (value.trim().length >= 2) _search(value.trim());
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
    if (results == null) return _suggestions(context);
    if (results.isEmpty) {
      return Column(
        children: [
          Expanded(
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: s.searchEmpty,
              hint: s.searchStart,
            ),
          ),
          _suggestionChips(context),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (_fromCache)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded, size: 15, color: context.muted),
                const SizedBox(width: 6),
                Text(
                  s.cachedResults,
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
              ],
            ),
          ),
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
        if (results.players.isNotEmpty) ...[
          SectionTitle(title: s.players),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < results.players.length; i++) ...[
                  ListTile(
                    leading: PlayerAvatar(
                      name: results.players[i].display(app.fa),
                      image: results.players[i].image,
                    ),
                    title: Text(
                      results.players[i].display(app.fa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        ?results.players[i].teamDisplay(app.fa),
                        ?results.players[i].position,
                      ].join(' · '),
                    ),
                    trailing: results.players[i].rating == null
                        ? null
                        : RatingBadge(rating: results.players[i].rating!),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlayerPage(player: results.players[i]),
                      ),
                    ),
                  ),
                  if (i != results.players.length - 1)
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
      ],
    );
  }

  Widget _suggestions(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final suggestions = searchSuggestions(
      _query,
      recent: app.recentSearches,
      cachedNames: app.cachedSearchNames(),
      fa: app.fa,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (app.recentSearches.isNotEmpty && _query.isEmpty) ...[
          SectionTitle(
            title: s.recentSearches,
            trailing: TextButton(
              onPressed: app.clearRecentSearches,
              child: Text(s.clearAll),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final recent in app.recentSearches)
                ActionChip(
                  avatar: const Icon(Icons.history_rounded, size: 16),
                  label: Text(recent),
                  onPressed: () => _submitSuggestion(recent),
                ),
            ],
          ),
        ],
        if (suggestions.isNotEmpty) ...[
          SectionTitle(title: s.suggestions),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < suggestions.length; i++) ...[
                  ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.trending_up_rounded,
                      size: 19,
                      color: context.accentText,
                    ),
                    title: Text(suggestions[i]),
                    onTap: () => _submitSuggestion(suggestions[i]),
                  ),
                  if (i != suggestions.length - 1)
                    const Divider(indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 60),
            child: EmptyState(
              icon: Icons.search_rounded,
              title: s.search,
              hint: s.searchStart,
            ),
          ),
      ],
    );
  }

  Widget _suggestionChips(BuildContext context) {
    final app = context.app;
    final suggestions = searchSuggestions(
      _query,
      recent: app.recentSearches,
      cachedNames: app.cachedSearchNames(),
      fa: app.fa,
      limit: 5,
    );
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final suggestion in suggestions)
            ActionChip(
              label: Text(suggestion),
              onPressed: () => _submitSuggestion(suggestion),
            ),
        ],
      ),
    );
  }
}
