import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/fantasy.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'pickers.dart';
import 'pitch.dart';
import 'widgets.dart';

/// Lineup builder: pick a formation, tap slots to add players from search
/// or favorites (or a manual name), persisted locally, shareable as an
/// image card.
class LineupBuilderPage extends StatefulWidget {
  const LineupBuilderPage({super.key});
  @override
  State<LineupBuilderPage> createState() => _LineupBuilderPageState();
}

class _LineupBuilderPageState extends State<LineupBuilderPage> {
  String _formationName = '4-3-3';
  final Map<int, PlayerRef> _slots = {};
  final _shareKey = GlobalKey();
  bool _loaded = false;

  Formation get _formation => formationByName(_formationName);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(PrefKeys.lineupBuilder);
      if (raw != null) {
        final j = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _formationName = '${j['formation'] ?? '4-3-3'}';
        final slots = j['slots'];
        if (slots is Map) {
          slots.forEach((k, v) {
            final i = int.tryParse('$k');
            if (i != null && v is Map) {
              _slots[i] = PlayerRef.fromJson(Map<String, dynamic>.from(v));
            }
          });
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PrefKeys.lineupBuilder,
      jsonEncode({
        'formation': _formationName,
        'slots': {for (final e in _slots.entries) '${e.key}': e.value.toJson()},
      }),
    );
  }

  void _setFormation(String name) {
    // Keep players in the same slot index; formation shapes share GK +
    // defence/midfield/forward ordering, so most stay sensible.
    setState(() => _formationName = name);
    _save();
  }

  Future<void> _onSlotTap(int slot) async {
    final app = context.app;
    final s = app.s;
    final existing = _slots[slot];
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (existing != null)
              ListTile(
                leading: PlayerAvatar(
                  name: existing.display(app.fa),
                  image: existing.image,
                ),
                title: Text(existing.display(app.fa)),
                subtitle: existing.teamDisplay(app.fa) == null
                    ? null
                    : Text(existing.teamDisplay(app.fa)!),
              ),
            ListTile(
              leading: const Icon(Icons.search_rounded),
              title: Text(s.pickPlayer),
              onTap: () => Navigator.of(context).pop('search'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(s.manualName),
              onTap: () => Navigator.of(context).pop('manual'),
            ),
            if (existing != null)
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
    switch (action) {
      case 'search':
        final picked = await pickPlayer(context);
        if (picked == null || !mounted) return;
        setState(() => _slots[slot] = picked);
        await _save();
      case 'manual':
        final name = await _manualNameDialog();
        if (name == null || name.trim().isEmpty || !mounted) return;
        setState(() => _slots[slot] = PlayerRef(id: '', name: name.trim()));
        await _save();
      case 'remove':
        setState(() => _slots.remove(slot));
        await _save();
    }
  }

  Future<String?> _manualNameDialog() {
    final controller = TextEditingController();
    final s = context.app.s;
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.manualName),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: s.manualNameHint),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(s.add),
          ),
        ],
      ),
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
      final file = File('${dir.path}/gol_be_gol_lineup.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: '${context.app.s.lineupBuilder} · ${context.app.s.appName}',
        ),
      );
    } catch (e) {
      debugPrint('Lineup share failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.lineupBuilder),
        actions: [
          IconButton(
            tooltip: s.resetLineup,
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () async {
              setState(_slots.clear);
              await _save();
            },
          ),
          IconButton(
            tooltip: s.shareLineup,
            icon: const Icon(Icons.share_rounded),
            onPressed: _share,
          ),
        ],
      ),
      body: !_loaded
          ? const SkeletonList(count: 4)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
              children: [
                Text(
                  s.builderHint,
                  style: TextStyle(fontSize: 12.5, color: context.muted),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in formations) ...[
                        ChoiceChip(
                          label: Text(digits(f.name, fa: app.fa)),
                          selected: _formationName == f.name,
                          onSelected: (_) => _setFormation(f.name),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RepaintBoundary(
                  key: _shareKey,
                  child: FormationPitch(
                    formation: _formation,
                    title: '${s.appName} · ${s.lineupBuilder}',
                    slots: {
                      for (final e in _slots.entries)
                        e.key: PitchSlot(
                          name: e.value.display(app.fa),
                          image: e.value.image,
                          subtitle: e.value.teamDisplay(app.fa),
                        ),
                    },
                    onSlotTap: _onSlotTap,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _share,
                  icon: const Icon(Icons.share_rounded),
                  label: Text(s.shareLineup),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () async {
                    setState(_slots.clear);
                    await _save();
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(s.resetLineup),
                ),
              ],
            ),
    );
  }
}
