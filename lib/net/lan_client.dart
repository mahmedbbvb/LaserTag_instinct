import 'dart:async';
import 'dart:io';

import 'protocol.dart';

enum LinkStatus { idle, connecting, connected, closed, failed }

/// The guest's side of the link: one WebSocket to the host's phone.
class LanClient {
  WebSocket? _socket;
  final StreamController<GameMessage> _messages =
      StreamController<GameMessage>.broadcast();
  final StreamController<LinkStatus> _status =
      StreamController<LinkStatus>.broadcast();

  LinkStatus current = LinkStatus.idle;
  String? lastError;

  Stream<GameMessage> get messages => _messages.stream;
  Stream<LinkStatus> get status => _status.stream;

  void _setStatus(LinkStatus status, [String? error]) {
    current = status;
    if (error != null) lastError = error;
    if (!_status.isClosed) _status.add(status);
  }

  Future<bool> connect(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    _setStatus(LinkStatus.connecting);
    try {
      final WebSocket socket =
          await WebSocket.connect('ws://$host:$port/ws').timeout(timeout);
      _socket = socket;
      socket.pingInterval = const Duration(seconds: 5);
      socket.listen(
        (dynamic data) {
          if (data is! String) return;
          final GameMessage? message = GameMessage.tryDecode(data);
          if (message != null && !_messages.isClosed) _messages.add(message);
        },
        onDone: () => _setStatus(LinkStatus.closed),
        onError: (Object e) => _setStatus(LinkStatus.failed, '$e'),
        cancelOnError: true,
      );
      _setStatus(LinkStatus.connected);
      return true;
    } on TimeoutException {
      _setStatus(LinkStatus.failed, 'The host did not answer in time.');
      return false;
    } catch (e) {
      _setStatus(LinkStatus.failed, '$e');
      return false;
    }
  }

  void send(GameMessage message) {
    _socket?.add(message.encode());
  }

  Future<void> close() async {
    try {
      _socket?.add(GameMessage(MessageType.bye).encode());
      await _socket?.close(WebSocketStatus.normalClosure, 'guest left');
    } catch (_) {
      // Already gone.
    }
    _socket = null;
    _setStatus(LinkStatus.closed);
    await _messages.close();
    await _status.close();
  }
}
