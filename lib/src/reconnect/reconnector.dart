import 'dart:async';
import 'dart:math';

/// Cooperative reconnect coordinator with exponential backoff.
///
class Reconnector {
  Reconnector({
    this.initialBackoff = const Duration(seconds: 1),
    this.maxBackoff = const Duration(seconds: 60),
    this.multiplier = 2.0,
    this.maxAttempts = 6,
    this.jitter = 0.2,
    Future<void> Function(Duration)? sleep,
    Random? random,
  })  : _sleep = sleep ?? Future<void>.delayed,
        _random = random ?? Random();

  final Duration initialBackoff;
  final Duration maxBackoff;
  final double multiplier;

  /// Stop attempting after this many consecutive failures. 0 means
  /// retry forever.
  final int maxAttempts;

  /// Jitter ratio (`±jitter * baseDelay`). 0 disables jitter.
  final double jitter;

  final Future<void> Function(Duration) _sleep;
  final Random _random;

  int _attempts = 0;
  bool _cancelled = false;

  int get attempts => _attempts;
  bool get cancelled => _cancelled;

  /// Reset attempt counter (after a successful connection).
  void reset() {
    _attempts = 0;
    _cancelled = false;
  }

  /// Cancel any in-flight wait. Subsequent calls to [run] return
  /// immediately as `false`.
  void cancel() {
    _cancelled = true;
  }

  /// Run [attempt] in a backoff loop until it returns true or the
  /// configured limit is reached. Returns true when [attempt]
  /// succeeded; false when cancelled or out of attempts.
  Future<bool> run(Future<bool> Function() attempt) async {
    while (!_cancelled) {
      _attempts++;
      try {
        final ok = await attempt();
        if (ok) {
          reset();
          return true;
        }
      } on Object {
        // swallow; loop will retry
      }
      if (maxAttempts > 0 && _attempts >= maxAttempts) return false;
      await _sleep(nextDelay());
    }
    return false;
  }

  /// Compute the wait before the next attempt. Public for telemetry +
  /// testability.
  Duration nextDelay() {
    var ms = initialBackoff.inMilliseconds * pow(multiplier, _attempts - 1);
    if (ms > maxBackoff.inMilliseconds) ms = maxBackoff.inMilliseconds;
    if (jitter > 0) {
      final j = (_random.nextDouble() * 2 - 1) * jitter * ms;
      ms = ms + j;
    }
    if (ms < 0) ms = 0;
    return Duration(milliseconds: ms.toInt());
  }
}
