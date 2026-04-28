/// WebSocket transport abstraction for mcp_io_websocket.
///
/// An instance is opened against a single endpoint URI. Received frames are
/// surfaced on [incoming] as either `String` (text frame) or `List<int>`
/// (binary frame).
library;

import 'dart:async';
import 'dart:io';

abstract class WebSocketTransport {
  /// Open the connection to [endpoint]. Idempotent.
  Future<void> open(Uri endpoint);

  /// Send a text frame.
  Future<void> sendText(String message);

  /// Send a binary frame.
  Future<void> sendBinary(List<int> data);

  /// Stream of incoming frames.
  ///
  /// Each event is either a `String` (text frame) or a `List<int>` (binary).
  Stream<Object> get incoming;

  /// Close the connection.
  Future<void> close({int? code, String? reason});
}

/// Production transport wrapping dart:io WebSocket.
class DartWebSocketTransport implements WebSocketTransport {
  WebSocket? _socket;
  final StreamController<Object> _incomingCtrl =
      StreamController<Object>.broadcast();

  @override
  Future<void> open(Uri endpoint) async {
    if (_socket != null) return;
    _socket = await WebSocket.connect(endpoint.toString());
    _socket!.listen(
      (frame) => _incomingCtrl.add(frame as Object),
      onError: _incomingCtrl.addError,
      onDone: () {
        if (!_incomingCtrl.isClosed) _incomingCtrl.close();
      },
    );
  }

  @override
  Future<void> sendText(String message) async {
    _requireSocket().add(message);
  }

  @override
  Future<void> sendBinary(List<int> data) async {
    _requireSocket().add(data);
  }

  @override
  Stream<Object> get incoming => _incomingCtrl.stream;

  @override
  Future<void> close({int? code, String? reason}) async {
    await _socket?.close(code, reason);
    _socket = null;
    if (!_incomingCtrl.isClosed) {
      await _incomingCtrl.close();
    }
  }

  WebSocket _requireSocket() {
    final s = _socket;
    if (s == null) throw StateError('WebSocket not open');
    return s;
  }
}

/// In-memory transport for tests. [inject] simulates an incoming frame;
/// [sentMessages] captures all sent frames for assertion.
class InMemoryWebSocketTransport implements WebSocketTransport {
  final StreamController<Object> _incomingCtrl =
      StreamController<Object>.broadcast();
  final List<Object> sentMessages = [];
  Uri? openedEndpoint;
  bool isClosed = false;

  @override
  Future<void> open(Uri endpoint) async {
    openedEndpoint = endpoint;
  }

  @override
  Future<void> sendText(String message) async {
    if (isClosed) throw StateError('transport closed');
    sentMessages.add(message);
  }

  @override
  Future<void> sendBinary(List<int> data) async {
    if (isClosed) throw StateError('transport closed');
    sentMessages.add(List<int>.unmodifiable(data));
  }

  @override
  Stream<Object> get incoming => _incomingCtrl.stream;

  @override
  Future<void> close({int? code, String? reason}) async {
    isClosed = true;
    if (!_incomingCtrl.isClosed) {
      await _incomingCtrl.close();
    }
  }

  /// Simulate an inbound frame (text or binary).
  void inject(Object frame) {
    if (_incomingCtrl.isClosed) return;
    _incomingCtrl.add(frame);
  }
}
