/// WebSocketIoAdapter — `AdapterBase` implementation for a single
/// WebSocket endpoint.
///
/// URI semantics for `TopicSpec.uri` on [subscribe]:
///   - `*`   — emit every received frame unchanged.
///   - any other string — treated as a topic filter: a text frame that
///     parses as a JSON object with a `topic` field must equal the URI.
///     Non-JSON frames (or JSON without a `topic`) are skipped.
///
/// Command actions:
///   - `send` with `args['message']`:
///       * String        → sent as a text frame.
///       * `List<int>`   → sent as a binary frame.
///       * Any other JSON-serialisable object → encoded with `jsonEncode`
///         and sent as a text frame.
library;

import 'dart:async';
import 'dart:convert';

import 'package:mcp_bundle/mcp_bundle.dart';
import 'package:mcp_io/mcp_io.dart';

import 'websocket_transport.dart';

class WebSocketIoAdapter extends AdapterBase {
  final String deviceId;
  final Uri endpoint;
  final WebSocketTransport _transport;

  IoConnectionState _state = IoConnectionState.disconnected;

  WebSocketIoAdapter({
    required this.deviceId,
    required this.endpoint,
    required WebSocketTransport transport,
    AdapterManifest? manifest,
  })  : _transport = transport,
        super(manifest: manifest ?? _defaultManifest);

  static final AdapterManifest _defaultManifest = AdapterManifest(
    adapterId: 'mcp_io_websocket',
    adapterVersion: '0.1.0',
    contractVersionRange: '>=0.1.0 <1.0.0',
    displayName: 'WebSocket Adapter',
    description: 'Generic WebSocket adapter (text + binary frames).',
  );

  // === Lifecycle ===

  @override
  Future<void> connect() async {
    await _transport.open(endpoint);
    _state = IoConnectionState.connected;
  }

  @override
  Future<void> disconnect() async {
    await _transport.close();
    _state = IoConnectionState.disconnected;
  }

  @override
  Future<List<DeviceDescriptor>> probe(dynamic transport) async => const [];

  // === 4-Primitive Contract ===

  @override
  Future<DeviceDescriptor> describe() async {
    return DeviceDescriptor(
      deviceId: deviceId,
      manufacturer: 'WebSocket',
      model: endpoint.host,
      transport: 'websocket',
      connectionState: _state,
    );
  }

  @override
  Future<ReadResult> read(ReadSpec spec) async {
    final now = DateTime.now();
    return ReadResult(
      items: [
        for (final t in spec.targets)
          ReadResultItem(
            uri: t,
            error: IoError(
              code: 'device.unsupported',
              message: 'WebSocket read is async; use subscribe()',
              timestamp: now,
            ),
          ),
      ],
    );
  }

  @override
  Future<CommandResult> execute(Command command) async {
    try {
      switch (command.action) {
        case 'send':
          final message = command.args['message'];
          if (message == null) {
            return CommandResult(
              status: CommandStatus.rejected,
              error: IoError(
                code: 'exec.invalid_args',
                message: 'send requires args["message"]',
                timestamp: DateTime.now(),
              ),
            );
          }
          if (message is String) {
            await _transport.sendText(message);
          } else if (message is List<int>) {
            await _transport.sendBinary(message);
          } else {
            await _transport.sendText(jsonEncode(message));
          }
          return CommandResult(
            status: CommandStatus.completed,
            result: {'target': command.target},
          );
        default:
          return CommandResult(
            status: CommandStatus.rejected,
            error: IoError(
              code: 'exec.unknown_action',
              message: 'Unknown action: ${command.action}',
              timestamp: DateTime.now(),
            ),
          );
      }
    } catch (e) {
      return CommandResult(
        status: CommandStatus.failed,
        error: AdapterBase.mapException(e),
      );
    }
  }

  @override
  Stream<PayloadEnvelope> subscribe(TopicSpec spec) {
    final filterTopic = spec.uri;
    return _transport.incoming
        .map((frame) => _toFiltered(frame, filterTopic))
        .where((env) => env != null)
        .cast<PayloadEnvelope>();
  }

  @override
  Future<EmergencyStopResult> emergencyStop(EmergencyStopRequest request) async {
    await disconnect();
    return EmergencyStopResult(success: true, stoppedDevices: [deviceId]);
  }

  // === Internal helpers ===

  PayloadEnvelope? _toFiltered(Object frame, String filterUri) {
    final now = DateTime.now();
    final isWildcard = filterUri == '*';
    // Binary frames are passed through only on wildcard subscriptions.
    if (frame is List<int> && frame is! String) {
      if (!isWildcard) return null;
      return PayloadEnvelope(
        uri: filterUri,
        kind: PayloadKind.read,
        payload: TypedPayload(
          type: PayloadType.blob,
          value: List<int>.unmodifiable(frame),
          timestamp: now,
        ),
        meta: EnvelopeMeta(capturedAt: now, sourceAddress: 'binary'),
      );
    }
    if (frame is! String) return null;
    Object? parsed;
    try {
      parsed = jsonDecode(frame);
    } catch (_) {
      parsed = null;
    }
    if (!isWildcard) {
      if (parsed is! Map || parsed['topic'] != filterUri) {
        return null;
      }
    }
    final value = parsed ?? frame;
    final type = (value is Map || value is List)
        ? PayloadType.struct_
        : PayloadType.scalar;
    return PayloadEnvelope(
      uri: isWildcard ? '*' : filterUri,
      kind: PayloadKind.read,
      payload: TypedPayload(
        type: type,
        value: value,
        timestamp: now,
      ),
      meta: EnvelopeMeta(capturedAt: now, sourceAddress: 'text'),
    );
  }
}
