import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:workmanager/workmanager.dart';

import 'app.dart';
import 'data/fcm.dart';
import 'data/notifications.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();

  // Background polling for goal/kick-off/full-time notifications and the
  // home-screen widget. Registration failures must never block startup.
  try {
    await Workmanager().initialize(callbackDispatcher);
    unawaited(syncBackgroundWork(enabled: state.notifEnabled));
  } catch (e) {
    debugPrint('WorkManager init failed: $e');
  }

  unawaited(Notifier.instance.init());
  // Optional: no-ops until google-services.json is added (see NOTES.md).
  unawaited(Fcm.instance.init());

  runApp(GolBeGolApp(state: state));
}
