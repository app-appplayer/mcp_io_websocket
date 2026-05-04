import 'dart:async';

/// Liveness monitor for a WebSocket connection.
///
/// Drives a periodic application-level ping and reports whether the
/// peer answered within the pong window. Keeping ping/pong outside
/// the dart:io transport lets us layer it on top of any
/// [WebSocketTransport] implementation (real socket, in-memory fake,
/// proxied connection, ...).
///
class Heartbeat {
  Heartbeat({
    this.pingInterval = const Duration(seconds: 30),
    this.pongTimeout = const Duration(seconds: 10),
    required Future<void> Function(int pingId) onPing,
    DateTime Function()? clock,
  })  : _onPing = onPing,
        _clock = clock ?? DateTime.now;

  final Duration pingInterval;
  final Duration pongTimeout;

  final Future<void> Function(int pingId) _onPing;
  final DateTime Function() _clock;

  Timer? _intervalTimer;
  Timer? _pongTimer;
  int _lastPingId = 0;

  // ignore: close_sinks
  // Closed in stop().
  final StreamController<HeartbeatEvent> _events =
      StreamController<HeartbeatEvent>.broadcast();

  /// Stream of heartbeat events (pingSent / pongReceived / timeout).
  Stream<HeartbeatEvent> get events => _events.stream;

  bool get isRunning => _intervalTimer != null;

  /// Last successfully matched pong's wall-clock time. `null` until
  /// the first ack.
  DateTime? lastPong;

  void start() {
    if (_intervalTimer != null) return;
    _intervalTimer = Timer.periodic(pingInterval, (_) => _ping());
  }

  Future<void> _ping() async {
    _lastPingId = (_lastPingId + 1) & 0x7FFFFFFF;
    final id = _lastPingId;
    _events.add(HeartbeatEvent.pingSent(id));
    _pongTimer?.cancel();
    _pongTimer = Timer(pongTimeout, () {
      _events.add(HeartbeatEvent.timeout(id));
    });
    try {
      await _onPing(id);
    } on Object catch (e, st) {
      if (!_events.isClosed) _events.addError(e, st);
    }
  }

  /// Caller invokes this when the application sees a pong (or any
  /// inbound message that proves liveness). Cancels the pong timer if
  /// the most-recent ping is the one being acknowledged.
  void onPongReceived(int pingId) {
    if (pingId != _lastPingId) return;
    _pongTimer?.cancel();
    _pongTimer = null;
    lastPong = _clock();
    _events.add(HeartbeatEvent.pongReceived(pingId));
  }

  Future<void> stop() async {
    _intervalTimer?.cancel();
    _intervalTimer = null;
    _pongTimer?.cancel();
    _pongTimer = null;
    if (!_events.isClosed) await _events.close();
  }
}

enum HeartbeatEventKind { pingSent, pongReceived, timeout }

class HeartbeatEvent {
  const HeartbeatEvent._(this.kind, this.pingId);
  final HeartbeatEventKind kind;
  final int pingId;

  factory HeartbeatEvent.pingSent(int id) =>
      HeartbeatEvent._(HeartbeatEventKind.pingSent, id);
  factory HeartbeatEvent.pongReceived(int id) =>
      HeartbeatEvent._(HeartbeatEventKind.pongReceived, id);
  factory HeartbeatEvent.timeout(int id) =>
      HeartbeatEvent._(HeartbeatEventKind.timeout, id);
}
