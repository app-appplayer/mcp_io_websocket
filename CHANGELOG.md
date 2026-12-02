## [0.2.2] - 2026-12-02

### Changed
- `mcp_bundle` floor raised to `^0.4.16` (expression integer literals are integers).
- README rewritten against the published API, with links to samples, lessons and the magazine.

## [0.2.1] - 2026-05-23 - mcp_bundle 0.4.0 cascade

### Changed (cascade)
- `mcp_bundle` caret bumped from `^0.3.0` to `^0.4.0`.
- `mcp_io` caret bumped from `^0.2.0` to `^0.2.1`.

mcp_io_websocket does not touch `UiSection.pages` directly — caret-only cascade. Consumers should bump to `^0.2.1`.

## [0.2.0] - 2026-05-04

- RFC 6455 close codes + `IoError` mapping.
- Heartbeat (ping/pong) with missed-pong detection.
- Reconnect coordinator with exponential back-off + jitter.

## [0.1.0] - 2026-04-28 - Initial Release

### Added
- WebSocket transport and adapter for mcp_io.
- Text and binary frame pub/sub.
- Optional JSON topic filtering.
