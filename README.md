# MCP IO WebSocket

WebSocket adapter for [`mcp_io`](https://pub.dev/packages/mcp_io). Text/binary frame pub/sub with optional JSON topic filtering.

```dart
import 'package:mcp_io_websocket/mcp_io_websocket.dart';

final adapter = WebSocketIoAdapter(WebSocketTransport(uri));
registry.register('ws-1', adapter);
```

## License

MIT — see [LICENSE](LICENSE).
