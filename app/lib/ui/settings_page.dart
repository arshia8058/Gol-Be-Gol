import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/notifications.dart';
import '../data/store.dart';
import '../data/updater.dart';
import 'compare_page.dart';
import 'lineup_builder_page.dart';
import 'profile_page.dart';
import 'update_dialog.dart';
import 'widgets.dart';

/// Settings: language, theme, notifications, timezone, text size,
/// spoiler-free, calendar, live socket, about.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _version = '';
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    updater.currentVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _checkUpdates() async {
    final app = context.app;
    setState(() => _checkingUpdate = true);
    try {
      final release = await updater.check();
      if (!mounted) return;
      if (release == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(app.s.upToDate)));
      } else {
        await showUpdateDialog(context, release);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(app.s.updateCheckFailed)));
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _group(context, s.profile, [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const ProfileAvatar(size: 44),
              title: Text(
                app.profileName.trim().isEmpty
                    ? s.localProfile
                    : app.profileName.trim(),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(s.localProfileNote),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ProfilePage())),
            ),
            const Divider(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.dashboard_customize_outlined,
                color: context.accentText,
              ),
              title: Text(s.lineupBuilder),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LineupBuilderPage()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.compare_arrows_rounded,
                color: context.accentText,
              ),
              title: Text(s.comparePlayers),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ComparePage())),
            ),
          ]),
          _group(context, s.language, [
            _segmented<String>(
              context,
              value: app.lang,
              options: [('fa', s.persian), ('en', s.english)],
              onChanged: (v) => app.setLang(v),
            ),
          ]),
          _group(context, s.theme, [
            _segmented<ThemeMode>(
              context,
              value: app.themeMode,
              options: [
                (ThemeMode.dark, s.themeDark),
                (ThemeMode.light, s.themeLight),
                (ThemeMode.system, s.themeSystem),
              ],
              onChanged: (v) => app.setThemeMode(v),
            ),
          ]),
          _group(context, s.notifications, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.notifEnable),
              value: app.notifEnabled,
              onChanged: (v) async {
                await app.setNotif(enabled: v);
                if (v) await Notifier.instance.requestPermission();
                unawaited(syncBackgroundWork(enabled: v));
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.notifGoal),
              value: app.notifGoal,
              onChanged: app.notifEnabled ? (v) => app.setNotif(goal: v) : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.notifKickoff),
              value: app.notifKickoff,
              onChanged: app.notifEnabled
                  ? (v) => app.setNotif(kickoff: v)
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.notifFulltime),
              value: app.notifFulltime,
              onChanged: app.notifEnabled
                  ? (v) => app.setNotif(fulltime: v)
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.notifRedCard),
              value: app.notifRedCard,
              onChanged: app.notifEnabled
                  ? (v) => app.setNotif(redCard: v)
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                s.notifHint,
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ),
          ]),
          _group(context, s.timezone, [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tz in tzOptions)
                  ChoiceChip(
                    label: Text(tz.label(app.fa)),
                    selected: app.tzId == tz.id,
                    onSelected: (_) => app.setTz(tz.id),
                  ),
              ],
            ),
          ]),
          _group(context, s.textSize, [
            Row(
              children: [
                const Text('A', style: TextStyle(fontSize: 13)),
                Expanded(
                  child: Slider(
                    value: app.textScale,
                    min: 0.85,
                    max: 1.3,
                    divisions: 9,
                    activeColor: context.accentFill,
                    label: '${(app.textScale * 100).round()}%',
                    onChanged: (v) => app.setTextScale(v),
                  ),
                ),
                const Text('A', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Text(
                  '${digits((app.textScale * 100).round(), fa: app.fa)}٪'
                      .replaceAll('٪', app.fa ? '٪' : '%'),
                ),
              ],
            ),
          ]),
          _group(context, s.calendar, [
            _segmented<bool>(
              context,
              value: app.jalali,
              options: [(true, s.calendarJalali), (false, s.calendarGregorian)],
              onChanged: (v) => app.setJalali(v),
            ),
          ]),
          _group(context, s.spoilerFree, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.spoilerFree),
              subtitle: Text(s.spoilerFreeHint),
              value: app.spoilerFree,
              onChanged: (v) => app.setSpoilerFree(v),
            ),
          ]),
          _group(context, s.liveSocket, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.liveSocket),
              subtitle: Text(s.liveSocketHint),
              value: app.liveSocket,
              onChanged: (v) => app.setLiveSocket(v),
            ),
          ]),
          _group(context, s.checkUpdates, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.autoUpdateCheck),
              value: app.autoUpdateCheck,
              onChanged: app.setAutoUpdateCheck,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _checkingUpdate ? null : _checkUpdates,
              icon: _checkingUpdate
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.system_update_rounded),
              label: Text(s.checkUpdates),
            ),
          ]),
          SectionTitle(title: s.about),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: GColors.green,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.sports_soccer_rounded,
                          color: context.onAccentFill,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.appName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${s.version} ${digits(_version, fa: app.fa)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(s.aboutText, style: const TextStyle(fontSize: 13.5)),
                  const SizedBox(height: 10),
                  Text(
                    '${s.dataSource}: ${s.dataSourceValue}',
                    style: TextStyle(fontSize: 12.5, color: context.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: title),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
  }

  Widget _segmented<T>(
    BuildContext context, {
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T> onChanged,
  }) {
    return SegmentedButton<T>(
      segments: [
        for (final (v, label) in options)
          ButtonSegment<T>(value: v, label: Text(label)),
      ],
      selected: {value},
      onSelectionChanged: (set) => onChanged(set.first),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? context.accentFill
              : context.surface2,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? context.onAccentFill
              : null,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: context.border)),
      ),
    );
  }
}
