import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api.dart';
import 'models.dart';

/// Optional live WebSocket for the match-detail page (experimental, off by
/// default — the free GOAL plan allows a single connection, so polling is
/// the default). Flow: POST /v1/ws-token on our backend, connect to
/// wss://api.goal-api.com/ws, subscribe to the match, and surface any
/// payload that looks like an updated Match. Any failure closes the socket
/// and the caller falls back to polling.
class LiveSocket {
  LiveSocket({
    required this.matchId,
    required this.onMatch,
    required this.onClosed,
  });

  final String matchId;
  final void Function(Match match) onMatch;
  final void Function() onClosed;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  bool _disposed = false;

  Future<bool> connect() async {
    try {
      final token = await api.wsToken();
      if (token.token.isEmpty) return false;
      final uri = Uri.parse(
        'wss://api.goal-api.com/ws?token=${Uri.encodeQueryComponent(token.token)}',
      );
      final channel = WebSocketChannel.connect(uri);
      await channel.ready.timeout(const Duration(seconds: 10));
      if (_disposed) {
        await channel.sink.close();
        return false;
      }
      _channel = channel;
      channel.sink.add(
        jsonEncode({
          'type': 'subscribe',
          'channel': 'match',
          'matchId': matchId,
        }),
      );
      _sub = channel.stream.listen(
        _onMessage,
        onError: (_) => _close(notify: true),
        onDone: () => _close(notify: true),
        cancelOnError: true,
      );
      return true;
    } catch (e) {
      debugPrint('LiveSocket connect failed, polling fallback: $e');
      return false;
    }
  }

  void _onMessage(dynamic raw) {
    try {
      final decoded = jsonDecode('$raw');
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      // Accept {match:{...}}, {data:{match:{...}}} or a bare Match payload.
      Map<String, dynamic>? matchJson;
      if (map['match'] is Map) {
        matchJson = Map<String, dynamic>.from(map['match'] as Map);
      } else if (map['data'] is Map && (map['data'] as Map)['match'] is Map) {
        matchJson = Map<String, dynamic>.from(
          (map['data'] as Map)['match'] as Map,
        );
      } else if (map['home'] is Map && map['away'] is Map) {
        matchJson = map;
      }
      if (matchJson == null) return;
      final match = Match.fromJson(matchJson);
      if (match.id.isEmpty || match.id == matchId) onMatch(match);
    } catch (_) {
      // Ignore non-JSON keepalives.
    }
  }

  void _close({required bool notify}) {
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
    if (notify && !_disposed) onClosed();
  }

  void dispose() {
    _disposed = true;
    _close(notify: false);
  }
}
