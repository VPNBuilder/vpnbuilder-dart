# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.2.0] - 2026-12-07

### Added

- `DevicePlatform.tvos` and `DevicePlatform.androidtv`. Pass one in
  `VPNBuilderConfig` in a TV app.

## [0.1.0] - 2026-12-06

### Added

- `VPNBuilderClient` for the VPNBuilder App API v2, with one `Future` method
  per operation: authentication, TV sign-in, account, servers, VPN profile,
  WireGuard key, `.ovpn` download, manual credentials, devices, sessions,
  app config, public IP and support (logs, tickets, replies, attachments).
- `VPNBuilderConfig` with defaults for the device id (generated once and
  stored), device name, platform, user agent and timeouts.
- `TokenStore` interface and `InMemoryTokenStore`. Sign-in calls store the
  token; `logout`, `deleteMe` and a `401 unauthenticated` remove it.
- Sealed `VPNBuilderException` (`api`, `network`, `invalidResponse`) with
  `status`, `code`, `message`, `fieldErrors` and `retryAfter`, and
  `VPNBuilderErrorCodes` for every documented error code.
- `waitForDeviceToken` polling loop for TV sign-in, with timeout and
  cancellation.
- `WireGuardKeyPair` and `X25519` (pure Dart via `pinenacl`, checked against
  RFC 7748) and `registerWireGuardKey` with a single retry on
  `wireguard_key_in_use`.
- `VpnProfile.openVpnConfig` and `wireGuardConfig` config builders.
- Multipart uploads for support ticket attachments.
- Works on the Dart VM, in Flutter on every platform, and on the web
  (JavaScript and WebAssembly).
