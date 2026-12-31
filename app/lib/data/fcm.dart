import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Optional Firebase Cloud Messaging.
///
/// The app builds and runs WITHOUT google-services.json: initialization is
/// guarded and every call is a no-op until Firebase is configured (see
/// NOTES.md for the two Gradle lines + file needed to enable it). When FCM
/// is available, marking a match/team subscribes to `match_<id>` /
/// `team_<id>` topics so a future push server can target them.
class Fcm {
  Fcm._();
  static final instance = Fcm._();

  bool _available = false;
  bool get available => _available;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _available = true;
      await FirebaseMessaging.instance.requestPermission();
      FirebaseMessaging.onMessage.listen((message) {
        debugPrint('FCM foreground: ${message.notification?.title}');
      });
    } catch (e) {
      // Expected until google-services.json is added.
      _available = false;
      debugPrint('FCM unavailable (running without Firebase): $e');
    }
  }

  String _topic(String prefix, String id) =>
      '${prefix}_${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}';

  Future<void> subscribeMatch(String id) => _subscribe(_topic('match', id));
  Future<void> unsubscribeMatch(String id) => _unsubscribe(_topic('match', id));
  Future<void> subscribeTeam(String id) => _subscribe(_topic('team', id));
  Future<void> unsubscribeTeam(String id) => _unsubscribe(_topic('team', id));

  Future<void> _subscribe(String topic) async {
    if (!_available) return;
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
    } catch (e) {
      debugPrint('FCM subscribe failed: $e');
    }
  }

  Future<void> _unsubscribe(String topic) async {
    if (!_available) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    } catch (e) {
      debugPrint('FCM unsubscribe failed: $e');
    }
  }
}
