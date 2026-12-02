# mcp_io_websocket

WebSocket adapter for [`mcp_io`](https://pub.dev/packages/mcp_io) —
bidirectional text / binary streams with RFC 6455 close codes,
heartbeat, and exponential-backoff reconnect.

## Capability matrix

| Area | Support |
|---|---|
| Frames | Text (UTF-8), binary, ping, pong, close (fragmentation handled by the underlying transport) |
| Transport | Pluggable `WebSocketTransport`; `ws://` (80) / `wss://` (443) supplied by host project |
| Heartbeat | Optional `Heartbeat` (`pingInterval` + `pongTimeout`) — calls the host's `onPing(id)` at the interval and emits `pingSent` / `pongReceived` / `timeout` events; the host routes pongs to `onPongReceived(id)` and decides what a timeout means |
| Reconnect | Optional `Reconnector` — exponential backoff + jitter, `maxBackoff` cap, manual `cancel()`; used by `connect()` (initial dial and re-dial after `disconnect()`) |
| Close codes | RFC 6455 1000..1015 standard + 4000..4999 application range, mapped to `IoError` |
| Capabilities | `ws.send_text`, `ws.send_binary`, `ws.subscribe` (legacy `send` retained for BC) |

## Quick start

```dart
import 'package:mcp_bundle/mcp_bundle.dart';
import 'package:mcp_io_websocket/mcp_io_websocket.dart';

final adapter = WebSocketIoAdapter(
  deviceId: 'ws-1',
  endpoint: Uri.parse('wss://stream.example.com'),
  transport: DartWebSocketTransport(), // tests: InMemoryWebSocketTransport()
  heartbeat: Heartbeat(
    pingInterval: const Duration(seconds: 30),
    pongTimeout: const Duration(seconds: 10),
    onPing: (pingId) async {/* send a ping through the transport */},
  ),
  reconnector: Reconnector(
    maxAttempts: 5,
    initialBackoff: const Duration(seconds: 1),
    maxBackoff: const Duration(seconds: 30),
  ),
);
await adapter.connect();

await adapter.execute(const Command(
  action: 'ws.send_text',
  target: '',
  args: {'message': 'hello'},
));

final stream = adapter.subscribe(
  const TopicSpec(uri: '*', mode: TopicMode.continuous),
);
stream.listen((env) {
  final value = env.payload.value;
});
```

## Learn more

- **Samples** — runnable examples: [github.com/makemind-academy](https://github.com/makemind-academy)
- **Lessons** — step-by-step courses: [academy.makemind.dev](https://academy.makemind.dev)
- **Magazine** — articles and case studies: [makemind.dev](https://makemind.dev)

## License

MIT — see [LICENSE](LICENSE).
