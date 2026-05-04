/// RFC 6455 §7.4 close code constants + named accessors.
class WsCloseCode {
  const WsCloseCode(this.value, this.name);
  final int value;
  final String name;

  // 1000~1015 — protocol-defined.
  static const normal = WsCloseCode(1000, 'Normal closure');
  static const goingAway = WsCloseCode(1001, 'Going away');
  static const protocolError = WsCloseCode(1002, 'Protocol error');
  static const unsupportedData =
      WsCloseCode(1003, 'Unsupported data');
  // 1004 reserved
  static const noStatusReceived =
      WsCloseCode(1005, 'No status received');
  static const abnormalClosure =
      WsCloseCode(1006, 'Abnormal closure');
  static const invalidFramePayloadData =
      WsCloseCode(1007, 'Invalid frame payload data');
  static const policyViolation =
      WsCloseCode(1008, 'Policy violation');
  static const messageTooBig = WsCloseCode(1009, 'Message too big');
  static const mandatoryExtension =
      WsCloseCode(1010, 'Mandatory extension missing');
  static const internalError = WsCloseCode(1011, 'Internal error');
  static const serviceRestart = WsCloseCode(1012, 'Service restart');
  static const tryAgainLater =
      WsCloseCode(1013, 'Try again later');
  static const badGateway = WsCloseCode(1014, 'Bad gateway');
  static const tlsHandshake = WsCloseCode(1015, 'TLS handshake');

  /// Whether [value] is the standard 1000~1015 range.
  static bool isStandard(int value) => value >= 1000 && value <= 1015;

  /// Whether [value] is the application code range 4000~4999.
  static bool isApplication(int value) =>
      value >= 4000 && value <= 4999;

  /// Best-effort name lookup. Returns `Application code` for 4xxx and
  /// `Unknown` otherwise.
  static String describe(int value) {
    switch (value) {
      case 1000:
        return normal.name;
      case 1001:
        return goingAway.name;
      case 1002:
        return protocolError.name;
      case 1003:
        return unsupportedData.name;
      case 1005:
        return noStatusReceived.name;
      case 1006:
        return abnormalClosure.name;
      case 1007:
        return invalidFramePayloadData.name;
      case 1008:
        return policyViolation.name;
      case 1009:
        return messageTooBig.name;
      case 1010:
        return mandatoryExtension.name;
      case 1011:
        return internalError.name;
      case 1012:
        return serviceRestart.name;
      case 1013:
        return tryAgainLater.name;
      case 1014:
        return badGateway.name;
      case 1015:
        return tlsHandshake.name;
      default:
        if (isApplication(value)) return 'Application code $value';
        return 'Unknown close code $value';
    }
  }
}
