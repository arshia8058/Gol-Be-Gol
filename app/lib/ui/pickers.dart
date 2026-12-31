import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/search_smart.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Bottom-sheet player picker backed by smart search + favorite players.
/// Returns the chosen [PlayerRef], or null when dismissed.
Future<PlayerRef?> pickPlayer(BuildContext context) {
  return showModalBottomSheet<PlayerRef>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _PickerSheet<PlayerRef>(players: true),
  );
}

/// Bottom-sheet team picker backed by smart search + favorite teams.
Future<TeamRef?> pickTeam(BuildContext context) {
  return showModalBottomSheet<TeamRef>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _PickerSheet<TeamRef>(players: false),
  );
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({required this.players});
  final bool players;
  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  final _controller = TextEditingController();
  Timer? _debounce;
  SearchResults? _results;
  bool _loading = false;
  bool _error = false;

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
        _results = null;
        _loading = false;
        _error = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(q));
  }

  Future<void> _search(String q) async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final results = await api.search(resolveSearchQuery(q));
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final height = MediaQuery.of(context).size.height * 0.78;
    return SizedBox(
      height: height,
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
                  widget.players ? s.pickPlayer : s.pickTeam,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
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
    if (_loading) return const SkeletonList(count: 4);
    if (_error) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: s.loadError,
        hint: s.loadErrorHint,
      );
    }
    final results = _results;
    if (results == null) {
      // Favorites first, so picking a known player/team is one tap.
      if (widget.players && app.favPlayers.isNotEmpty) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            SectionTitle(title: s.favPlayers),
            Card(
              child: Column(
                children: [
                  for (final p in app.favPlayers)
                    ListTile(
                      leading: PlayerAvatar(
                        name: p.display(app.fa),
                        image: p.image,
                      ),
                      title: Text(p.display(app.fa)),
                      subtitle: p.teamDisplay(app.fa) == null
                          ? null
                          : Text(p.teamDisplay(app.fa)!),
                      onTap: () => Navigator.of(context).pop(p),
                    ),
                ],
              ),
            ),
          ],
        );
      }
      if (!widget.players && app.favTeams.isNotEmpty) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            SectionTitle(title: s.favTeams),
            Card(
              child: Column(
                children: [
                  for (final t in app.favTeams)
                    ListTile(
                      leading: TeamAvatar(team: t, fa: app.fa),
                      title: Text(t.display(app.fa)),
                      onTap: () => Navigator.of(context).pop(t),
                    ),
                ],
              ),
            ),
          ],
        );
      }
      return EmptyState(
        icon: Icons.search_rounded,
        title: widget.players ? s.pickPlayer : s.pickTeam,
        hint: s.searchStart,
      );
    }
    final items = widget.players ? results.players : results.teams;
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: s.searchEmpty,
        hint: s.searchStart,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Card(
          child: Column(
            children: [
              if (widget.players)
                for (final p in results.players)
                  ListTile(
                    leading: PlayerAvatar(
                      name: p.display(app.fa),
                      image: p.image,
                    ),
                    title: Text(
                      p.display(app.fa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [?p.teamDisplay(app.fa), ?p.position].join(' · '),
                    ),
                    onTap: () => Navigator.of(context).pop(p),
                  )
              else
                for (final t in results.teams)
                  ListTile(
                    leading: TeamAvatar(team: t, fa: app.fa),
                    title: Text(
                      t.display(app.fa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: t.name == t.display(app.fa) ? null : Text(t.name),
                    onTap: () => Navigator.of(context).pop(t),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
