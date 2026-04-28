import 'dart:convert';

import 'package:mcp_bundle/mcp_bundle.dart';
import 'package:mcp_io_websocket/mcp_io_websocket.dart';
import 'package:test/test.dart';

WebSocketIoAdapter _adapter(InMemoryWebSocketTransport transport) =>
    WebSocketIoAdapter(
      deviceId: 'ws',
      endpoint: Uri.parse('ws://example.com/events'),
      transport: transport,
    );

void main() {
  group('connect / disconnect', () {
    test('open records endpoint; close marks closed', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      expect(transport.openedEndpoint,
        Uri.parse('ws://example.com/events'));
      await adapter.disconnect();
      expect(transport.isClosed, isTrue);
    });

    test('describe reflects connection state', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      expect((await adapter.describe()).connectionState,
        IoConnectionState.disconnected);
      await adapter.connect();
      expect((await adapter.describe()).connectionState,
        IoConnectionState.connected);
    });
  });

  group('execute send', () {
    test('string message is sent as text frame', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final res = await adapter.execute(const Command(
        action: 'send', target: '/events',
        args: {'message': 'ping'},
      ));
      expect(res.status, CommandStatus.completed);
      expect(transport.sentMessages, ['ping']);
    });

    test('List<int> message is sent as binary frame', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      await adapter.execute(const Command(
        action: 'send', target: '/events',
        args: {'message': [0x01, 0x02, 0x03]},
      ));
      expect(transport.sentMessages.single, [0x01, 0x02, 0x03]);
    });

    test('Map message is JSON-encoded as text frame', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      await adapter.execute(const Command(
        action: 'send', target: '/events',
        args: {'message': {'op': 'subscribe', 'topic': 't'}},
      ));
      final sent = transport.sentMessages.single as String;
      final decoded = jsonDecode(sent) as Map;
      expect(decoded['op'], 'subscribe');
      expect(decoded['topic'], 't');
    });

    test('missing message → rejected', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final res = await adapter.execute(const Command(
        action: 'send', target: '/events',
      ));
      expect(res.status, CommandStatus.rejected);
      expect(res.error?.code, 'exec.invalid_args');
    });

    test('unknown action → rejected', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final res = await adapter.execute(const Command(
        action: 'blast', target: '/x',
      ));
      expect(res.status, CommandStatus.rejected);
    });

    test('transport failure → failed with IoError', () async {
      final transport = InMemoryWebSocketTransport();
      await transport.close();   // close before send to force failure
      final adapter = _adapter(transport);
      final res = await adapter.execute(const Command(
        action: 'send', target: '/x',
        args: {'message': 'x'},
      ));
      expect(res.status, CommandStatus.failed);
    });
  });

  group('subscribe — wildcard (*)', () {
    test('wildcard delivers every text frame', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();

      final seen = <String>[];
      final sub = adapter.subscribe(const TopicSpec(
        uri: '*', mode: TopicMode.onChange,
      )).listen((env) => seen.add(env.payload.value.toString()));

      transport.inject('hello');
      transport.inject('world');
      await Future<void>.delayed(Duration.zero);
      expect(seen, ['hello', 'world']);
      await sub.cancel();
    });

    test('wildcard delivers binary frames as blob payloads', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();

      final seen = <List<int>>[];
      final sub = adapter.subscribe(const TopicSpec(
        uri: '*', mode: TopicMode.onChange,
      )).listen((env) {
        if (env.payload.type == PayloadType.blob) {
          seen.add(env.payload.value as List<int>);
        }
      });
      transport.inject([0xAA, 0xBB]);
      await Future<void>.delayed(Duration.zero);
      expect(seen, [[0xAA, 0xBB]]);
      await sub.cancel();
    });

    test('wildcard JSON frame is decoded and typed as struct_', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();

      PayloadEnvelope? received;
      final sub = adapter.subscribe(const TopicSpec(
        uri: '*', mode: TopicMode.onChange,
      )).listen((env) => received = env);
      transport.inject(jsonEncode({'topic': 'x', 'value': 42}));
      await Future<void>.delayed(Duration.zero);
      expect(received, isNotNull);
      expect(received!.payload.type, PayloadType.struct_);
      final value = received!.payload.value as Map;
      expect(value['value'], 42);
      await sub.cancel();
    });
  });

  group('subscribe — topic filter (JSON)', () {
    test('filters by JSON topic field exact match', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();

      final seen = <Object?>[];
      final sub = adapter.subscribe(const TopicSpec(
        uri: 'temperature/room1', mode: TopicMode.onChange,
      )).listen((env) => seen.add((env.payload.value as Map)['value']));

      transport.inject(jsonEncode({'topic': 'temperature/room1', 'value': 21.5}));
      transport.inject(jsonEncode({'topic': 'temperature/room2', 'value': 22.0}));
      transport.inject(jsonEncode({'topic': 'humidity/room1', 'value': 55}));
      await Future<void>.delayed(Duration.zero);
      expect(seen, [21.5]);
      await sub.cancel();
    });

    test('non-JSON text frame is skipped when filter is a specific topic', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final seen = <PayloadEnvelope>[];
      final sub = adapter.subscribe(const TopicSpec(
        uri: 'alerts', mode: TopicMode.onChange,
      )).listen(seen.add);
      transport.inject('plain text, not JSON');
      transport.inject(jsonEncode({'topic': 'other'}));
      transport.inject(jsonEncode({'topic': 'alerts', 'level': 'warn'}));
      await Future<void>.delayed(Duration.zero);
      expect(seen, hasLength(1));
      expect((seen.first.payload.value as Map)['level'], 'warn');
      await sub.cancel();
    });

    test('binary frame is skipped when filter is non-wildcard', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final seen = <PayloadEnvelope>[];
      final sub = adapter.subscribe(const TopicSpec(
        uri: 'topic/x', mode: TopicMode.onChange,
      )).listen(seen.add);
      transport.inject([0x00, 0x01]);
      await Future<void>.delayed(Duration.zero);
      expect(seen, isEmpty);
      await sub.cancel();
    });
  });

  group('read + emergency', () {
    test('read returns device.unsupported per target', () async {
      final adapter = _adapter(InMemoryWebSocketTransport());
      final res = await adapter.read(
        const ReadSpec(targets: ['/a', '/b']),
      );
      expect(res.items.length, 2);
      for (final item in res.items) {
        expect(item.error?.code, 'device.unsupported');
      }
    });

    test('emergencyStop disconnects and reports success', () async {
      final transport = InMemoryWebSocketTransport();
      final adapter = _adapter(transport);
      await adapter.connect();
      final r = await adapter.emergencyStop(const EmergencyStopRequest(
        reason: 't', actorId: 'u',
      ));
      expect(r.success, isTrue);
      expect(transport.isClosed, isTrue);
    });

    test('probe returns empty', () async {
      final adapter = _adapter(InMemoryWebSocketTransport());
      expect(await adapter.probe(null), isEmpty);
    });
  });
}
