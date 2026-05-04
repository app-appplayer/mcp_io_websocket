import 'package:mcp_bundle/mcp_bundle.dart';

import '../close/close_codes.dart';

/// Maps a WebSocket close code (RFC 6455 + application 4xxx) to a
/// canonical [IoError] code.
///
/// Returns null when the close was a normal one (1000) — caller should
/// treat that as a successful disconnect.
class CloseToIoError {
  CloseToIoError._();

  static IoError? fromCloseCode(int code,
      {String? reason, DateTime? timestamp}) {
    if (code == 1000) return null;
    final ts = timestamp ?? DateTime.now();
    final ioCode = _mapCode(code);
    return IoError(
      code: ioCode,
      message: '${WsCloseCode.describe(code)}'
          '${reason != null && reason.isNotEmpty ? ' — $reason' : ''}',
      timestamp: ts,
    );
  }

  /// Whether [code] should trigger automatic reconnect attempts.
  static bool requiresReconnect(int code) {
    switch (code) {
      case 1001: // going away — server reload, page nav (transient)
      case 1006: // abnormal — TCP drop
      case 1011: // internal — server bug, may recover
      case 1012: // service restart
      case 1013: // try again later
      case 1014: // bad gateway
        return true;
      default:
        return false;
    }
  }

  static String _mapCode(int code) {
    switch (code) {
      case 1001:
        return 'device.going_away';
      case 1002:
        return 'protocol.error';
      case 1003:
        return 'protocol.unsupported_data';
      case 1005:
        return 'transport.no_status';
      case 1006:
        return 'transport.abnormal';
      case 1007:
        return 'protocol.invalid_payload';
      case 1008:
        return 'policy.violation';
      case 1009:
        return 'protocol.message_too_big';
      case 1010:
        return 'feature.extension_missing';
      case 1011:
        return 'server.internal';
      case 1012:
        return 'server.restart';
      case 1013:
        return 'server.try_again_later';
      case 1014:
        return 'gateway.bad';
      case 1015:
        return 'security.tls_handshake';
      default:
        if (WsCloseCode.isApplication(code)) {
          return 'app.close.$code';
        }
        return 'protocol.unknown';
    }
  }
}
