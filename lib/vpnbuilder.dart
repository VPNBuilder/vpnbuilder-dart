/// Client for the VPNBuilder **App API**: sign-in, accounts, servers,
/// per-device VPN profiles (OpenVPN and WireGuard), TV sign-in, devices and
/// sessions, manual (router) credentials and support.
///
/// Pure Dart: it works in Flutter on every platform, on the Dart VM and on
/// the web. It supplies the configuration; your app supplies the tunnel.
///
/// Start with [VPNBuilderClient] and [VPNBuilderConfig].
library;

export 'src/client.dart' show VPNBuilderClient;
export 'src/config.dart' show VPNBuilderConfig;
export 'src/exceptions.dart';
export 'src/json.dart' show JsonMap;
export 'src/models.dart';
export 'src/support_models.dart';
export 'src/token_store.dart';
export 'src/values.dart';
export 'src/wireguard_keys.dart';
