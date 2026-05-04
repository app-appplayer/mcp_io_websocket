## [0.2.0] - 2026-05-04

- RFC 6455 close codes + `IoError` mapping.
- Heartbeat (ping/pong) with missed-pong detection.
- Reconnect coordinator with exponential back-off + jitter.

## [0.1.0] - 2026-04-28 - Initial Release

### Added
- WebSocket transport and adapter for mcp_io.
- Text and binary frame pub/sub.
- Optional JSON topic filtering.
