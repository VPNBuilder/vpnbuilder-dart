# VPNBuilder for Dart

The Dart client for the [VPNBuilder](https://vpnbuilder.org) **App API**
(`/v2`): the API a brand's own apps call directly. It handles sign-in,
accounts, the server list, each device's VPN profile (OpenVPN and WireGuard),
WireGuard key registration, devices and sessions, router credentials, TV
sign-in by code and support tickets.

- Pure Dart, no Flutter dependency: works in Flutter on Android, iOS, macOS,
  Windows and Linux, on the Dart VM and on the web.
- `async`/`await`, one `Future` method per API operation.
- Two dependencies: [`http`](https://pub.dev/packages/http) (pass your own
  `http.Client` if you like) and [`pinenacl`](https://pub.dev/packages/pinenacl)
  for X25519 (pure Dart, tested against the RFC 7748 vectors on the VM, in
  JavaScript and in WebAssembly).
- The same names and behaviour as the
  [Swift](https://github.com/VPNBuilder/vpnbuilder-swift) and
  [Kotlin](https://github.com/VPNBuilder/vpnbuilder-android) SDKs.

> **This package supplies the configuration; your app supplies the tunnel.**
> It fetches the VPN profile and builds OpenVPN and WireGuard configs, but it
> does not open a VPN. Run the tunnel with a platform VPN plugin (for example
> one wrapping WireGuardKit on Apple platforms or wireguard-android and
> ics-openvpn on Android) and hand it the config this package builds.

## Install

```bash
dart pub add vpnbuilder      # Dart
flutter pub add vpnbuilder   # Flutter
```

Requires Dart 3.5 or later (Flutter 3.24 or later).

## Quick start

### Configure the client

Create one client for the whole app and share it:

```dart
import 'package:vpnbuilder/vpnbuilder.dart';

final client = VPNBuilderClient(VPNBuilderConfig(
  baseUrl: 'https://api.vpnbuilder.example',           // your VPNBuilder API host
  appKey: 'pk_acme_3Jx9cTq0aVb1mN8rLw2yKp5sDf7gHj4z',  // public, ships in the app
  tokenStore: SecureTokenStore(),                      // see "Token storage"
  deviceName: "Ada's Pixel 9",                         // e.g. from device_info_plus
  appVersion: '3.0.2',                                 // e.g. from package_info_plus
));
```

Every request carries `Accept`, `X-App-Key`, the device headers
(`X-Device-Id`, `X-Device-Name`, `X-Device-Platform`, `X-App-Version`) and
`User-Agent`; calls that need a signed-in user add `Authorization: Bearer
<token>`. `X-Device-Id` is a random UUID created on first use and kept in the
token store: it identifies this install and keys its VPN credential.

| Option | Default |
|---|---|
| `deviceId` | A random UUID, generated once and saved in the token store |
| `deviceName` | A generic name for the platform (`Android device`, `Mac`, …) |
| `platform` | Detected with `dart:io` (`DevicePlatform.android`, `.ios`, `.macos`, `.windows`, `.linux`); **required on the web** |
| `appVersion` | None (no `X-App-Version` header) |
| `httpClient` | An `http.Client()` the SDK owns |
| `userAgent` | `vpnbuilder-dart/0.2.0 (android)`; not sent on the web, where browsers forbid it |
| `timeout` | 30 seconds (uploads and downloads get 180 seconds) |

### Startup

```dart
final appConfig = await client.getAppConfig();   // no sign-in needed
if (isOlder(appVersion, appConfig.minSupportedVersion)) {
  showForcedUpdate(appConfig.updateUrl);
}
final announcement = appConfig.announcement;
if (announcement != null) showOnce(announcement.id, announcement.title);
```

### Register or sign in

```dart
final result = await client.register(
    name: 'Ada', email: 'ada@example.com', password: 'correct-horse-battery');
// or
final result = await client.login(
    email: 'ada@example.com', password: 'correct-horse-battery');

await client.isSignedIn();            // true: the token is stored
result.user.subscription.active;      // false -> show your paywall
await Purchases.logIn(result.user.revenuecatAppUserId); // "vb_42", if you use RevenueCat
```

`register`, `login`, `resetPassword` and `pollDeviceToken` store the token;
`logout` and `deleteMe` clear it. Password reset:

```dart
await client.forgotPassword('ada@example.com');   // emails a 6-digit code
await client.resetPassword(
    email: 'ada@example.com', code: '042917', password: 'a-brand-new-passphrase');
```

### Servers

```dart
final servers = await client.listServers();
final withLoad = servers.where((s) => s.load != null).toList()
  ..sort((a, b) => a.load!.compareTo(b.load!));
```

`server.address` is the hostname, else the IP. `server.supportsWireGuard` is
true for nodes that list `wireguard` in `protocols`.

### VPN profile and OpenVPN

Fetch the profile before every connection, with the server you are about to
use:

```dart
final profile = await client.getVpnProfile(serverId: server.id); // 403 subscription_required -> paywall

final ovpn = profile.openVpnConfig(server);                              // first UDP transport
final ovpnTcp = profile.openVpnConfig(server, profile.openVpnTransports.last);
final credentials = profile.credentials;   // give username/password to your OpenVPN library
```

`openVpnConfig` appends `remote`, `proto` and `auth-user-pass` to the
template. The credentials are never written into the config: pass them to
your OpenVPN library.

### WireGuard

```dart
if (server.supportsWireGuard) {
  var privateKey = await secureStorage.read(key: 'wg_private_key');
  if (privateKey == null) {
    final registration = await client.registerWireGuardKey(); // generates X25519 keys, PUTs the public key
    privateKey = registration.privateKey;                       // never leaves the device
    await secureStorage.write(key: 'wg_private_key', value: privateKey);
  }
  final profile = await client.getVpnProfile(serverId: server.id);
  final wgQuick = profile.wireGuardConfig(privateKey); // null until the device has an address
  // Hand wgQuick to your WireGuard tunnel.
}
```

`registerWireGuardKey()` retries once with a new key pair on
`409 wireguard_key_in_use`. Re-register after the device is revoked or the
user signs in again. The pieces are public too: `WireGuardKeyPair.generate()`,
`WireGuardKeyPair.fromPrivateKey(...)`, `client.putWireguardKey(publicKey)`
and `X25519`.

After the tunnel comes up or goes down, call `client.resetConnections()` so
the next request does not reuse a socket opened on the old route; then
`client.getIp()` shows the VPN exit IP.

### Devices, sessions and routers

```dart
await client.listDevices();                  // current == true for this install
await client.revokeDevice(deviceId);         // signs a lost device out
final sessions = await client.listSessions();
if (sessions.isAtLimit) showTooManyDevices(sessions.sessions);

final credential = await client.createManualCredential('Home router'); // password shown once
final file = await client.downloadOvpn(serverId: server.id, transport: 'udp'); // file.filename, file.contents
```

## TV sign-in

On the TV:

```dart
final code = await client.startDeviceCode(deviceName: 'Living room TV', platform: 'androidtv');
show(code.userCode, code.verificationUrl, qr: code.verificationUrlComplete);

final closed = Completer<void>();   // complete it when the user leaves the screen
try {
  await client.waitForDeviceToken(code, cancel: closed.future); // stores the token
  goToHome();
} on WaitCancelledException {
  // The screen was closed.
} on VPNBuilderException catch (e) {
  switch (e.code) {
    case VPNBuilderErrorCodes.accessDenied: showCancelled();
    case VPNBuilderErrorCodes.expiredToken: restartWithNewCode();
    default: showError(e.message);
  }
}
```

`waitForDeviceToken` waits `interval` seconds between polls, adds 5 s on
`slow_down`, waits `Retry-After` on `rate_limited`, keeps polling through
network errors, and stops on `access_denied`, `expired_token` or after
`expires_in` (or your `timeout`).

On the phone (signed in):

```dart
final tv = await client.approveDeviceCode('hq7m2kxp'); // case-insensitive, dash optional
showToast('${tv.deviceName} is now signed in');
// or: await client.denyDeviceCode('HQ7M-2KXP');
```

## Support

Send logs (works signed out too) and show the reference:

```dart
final reference = await client.sendSupportLogs(SupportLogsRequest(
  logs: appLog.dump(),
  message: "Can't connect on hotel Wi-Fi",
  deviceModel: 'Pixel 9',
));
showMessage('Your reference is $reference');
```

`appVersion` and `platform` default to the client's configuration, and
`osVersion` to the operating system's version where `dart:io` knows it.

Tickets for signed-in users:

```dart
final list = await client.listSupportTickets();   // list.unreadCount for a badge
final ticket = await client.createSupportTicket(SupportTicketCreate(
  message: "Can't connect on hotel Wi-Fi",
  category: SupportTicketCategory.technical,
  logs: appLog.dump(),
  attachments: [
    SupportAttachmentUpload(filename: 'screenshot.png', mimeType: 'image/png', bytes: pngBytes),
  ],
));
final thread = await client.showSupportTicket(ticket.reference); // marks it read
await client.replySupportTicket(ticket.reference, SupportTicketReply(body: 'TCP works, thanks!'));
final file = await client.downloadSupportAttachment(ticket.reference, 41); // file.bytes, file.mimeType
```

With attachments (at most 3 images or PDFs of 10 MB) the request is sent as
`multipart/form-data`; without, as JSON. Never put passwords, tokens or
private keys in logs (the server scrubs them, but only as a safety net).

## Error handling

Every failure is a `VPNBuilderException`, a sealed class:

| Type | When | `status` | `code` |
|---|---|---|---|
| `VPNBuilderApiException` | The API answered with an error | HTTP status | from the error envelope, e.g. `validation_failed` |
| `VPNBuilderNetworkException` | No response (offline, timeout, TLS) | `null` | `network` |
| `VPNBuilderInvalidResponseException` | A 2xx body that could not be decoded | HTTP status | `invalid_response` |

```dart
try {
  await client.login(email: email, password: password);
} on VPNBuilderException catch (e) {
  switch (e.code) {
    case VPNBuilderErrorCodes.invalidCredentials:
      showError('Wrong email or password');
    case VPNBuilderErrorCodes.validationFailed:
      e.fieldErrors.forEach((field, messages) => showFieldError(field, messages.first));
    case VPNBuilderErrorCodes.rateLimited:
      showError('Too many attempts. Try again in ${e.retryAfter?.inSeconds} s');
    case VPNBuilderErrorCodes.network:
      showError('No connection');
    default:
      showError('Something went wrong');
  }
}
```

- Branch on `code` (constants in `VPNBuilderErrorCodes`), never on `message`.
- `401 unauthenticated` means the token is gone: the client clears it, so
  `isSignedIn()` becomes false; send the user to sign in. `401
  invalid_credentials` (wrong password) does **not** sign the user out.
- `403 subscription_required` (`e.isSubscriptionRequired`): show your paywall.
- `retryAfter` (a `Duration`) is set from `Retry-After` on `429`.
- No retries are built in. Retry idempotent calls on `network` and
  `server_error` with backoff; do not retry other 4xx unchanged.

## Token storage

`TokenStore` is a small async interface: `readToken`, `writeToken`,
`readDeviceId` and `writeDeviceId`. The package ships `InMemoryTokenStore`
for tests and command-line tools; in an app, keep the token in secure
storage. A [`flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage)
adapter (add that package to your app; this one does not depend on it):

```dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

class SecureTokenStore implements TokenStore {
  SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _token = 'vpnbuilder.token';
  static const _deviceId = 'vpnbuilder.device_id';

  @override
  Future<String?> readToken() => _storage.read(key: _token);

  @override
  Future<void> writeToken(String? token) => token == null
      ? _storage.delete(key: _token)
      : _storage.write(key: _token, value: token);

  @override
  Future<String?> readDeviceId() => _storage.read(key: _deviceId);

  @override
  Future<void> writeDeviceId(String deviceId) =>
      _storage.write(key: _deviceId, value: deviceId);
}
```

The client reads the token before every authenticated request; cache it in
memory if your storage is slow. Keep the device id out of cloud backups (on
Android, exclude the storage from Auto Backup) so a restored backup on
another phone does not share this device's VPN credential.

## The web

The package compiles to JavaScript and WebAssembly. Pass `platform`
explicitly (it cannot be detected in a browser), and make sure the API host
allows your site's origin (CORS) for the `X-App-Key` and `X-Device-*`
headers. `User-Agent` is not sent from browsers.

## API coverage

One method per App API operation, named after its `operationId`:
`register`, `login`, `logout`, `forgotPassword`, `resetPassword`,
`startDeviceCode`, `pollDeviceToken`, `approveDeviceCode`, `denyDeviceCode`,
`getMe`, `updateMe`, `deleteMe`, `changePassword`, `listServers`,
`getVpnProfile`, `putWireguardKey`, `downloadOvpn`, `listManualCredentials`,
`createManualCredential`, `deleteManualCredential`, `listDevices`,
`revokeDevice`, `listSessions`, `getAppConfig`, `getIp`, `sendSupportLogs`,
`listSupportTickets`, `createSupportTicket`, `showSupportTicket`,
`replySupportTicket`, `downloadSupportAttachment`. Plus `waitForDeviceToken`
and `registerWireGuardKey`. The RevenueCat webhook is server-to-server and
not part of this package.

Values from fixed lists (`DevicePlatform`, `Fleet`, `ServerProtocol`,
`SubscriptionSource`, `SessionKind`, `SupportTicketStatus`, …) are extension
types over `String` with constants, so values added to the API later still
decode. Timestamps are UTC `DateTime`s.

## Development

```bash
dart pub get
dart analyze
dart test                        # Dart VM
dart test -p chrome              # JavaScript
dart test -p chrome -c dart2wasm # WebAssembly
```

## License

MIT. See [LICENSE](LICENSE).
