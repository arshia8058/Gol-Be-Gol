import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../core/format.dart';
import 'models.dart';

/// Pushes up to 3 matches to the Android home-screen widget. The native
/// provider (GolWidgetProvider.kt) reads these keys from the
/// "HomeWidgetPreferences" SharedPreferences file.
class WidgetSync {
  static const androidName = 'GolWidgetProvider';
  static const qualifiedName =
      'io.github.arshia8058.gol_be_gol.GolWidgetProvider';

  static String _line(Match m, bool fa) {
    final home = m.home.display(fa);
    final away = m.away.display(fa);
    if (m.isLive || m.isFinished) {
      final minute = m.isLive && m.minute != null
          ? " ${digits(m.minute, fa: fa)}′"
          : '';
      return '$home ${digits(m.homeScore ?? 0, fa: fa)} - ${digits(m.awayScore ?? 0, fa: fa)} $away$minute';
    }
    final time = kickoffTime(m.kickoffUtc, tz: tzById('tehran'), fa: fa);
    return '$home - $away · $time';
  }

  static Future<void> update(List<Match> matches, {required bool fa}) async {
    try {
      await HomeWidget.saveWidgetData<String>(
        'widget_title',
        fa ? 'گل‌به‌گل' : 'Gol-Be-Gol',
      );
      for (var i = 0; i < 3; i++) {
        await HomeWidget.saveWidgetData<String>(
          'line${i + 1}',
          i < matches.length
              ? _line(matches[i], fa)
              : (i == 0 ? (fa ? 'بازی زنده‌ای نیست' : 'No live matches') : ''),
        );
      }
      final now = DateTime.now();
      await HomeWidget.saveWidgetData<String>(
        'widget_updated',
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      );
      await HomeWidget.updateWidget(
        androidName: androidName,
        qualifiedAndroidName: qualifiedName,
      );
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }
}
