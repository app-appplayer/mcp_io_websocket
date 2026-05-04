/// WebSocket adapter for mcp_io.
library;

// Transport + adapter (BC).
export 'src/websocket_transport.dart';
export 'src/websocket_adapter.dart';

// Close codes + IoError mapping.
export 'src/close/close_codes.dart';
export 'src/mapping/close_to_ioerror.dart';

// Heartbeat (ping/pong liveness).
export 'src/heartbeat/heartbeat.dart';

// Reconnect coordinator.
export 'src/reconnect/reconnector.dart';
