import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/notifications.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Settings: language, theme, notifications, timezone, text size,
/// spoiler-free, calendar, live socket, about.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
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
                    activeColor: GColors.green,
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
                        child: const Icon(
                          Icons.sports_soccer_rounded,
                          color: Colors.white,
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
                            '${s.version} ${digits('1.0.0', fa: app.fa)}',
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
              ? GColors.green
              : context.surface2,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : null,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: context.border)),
      ),
    );
  }
}
