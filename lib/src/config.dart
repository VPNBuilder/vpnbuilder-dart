import 'package:http/http.dart' as http;

import 'token_store.dart';
import 'values.dart';
import 'version.dart';

/// Configuration of a `VPNBuilderClient`.
///
/// ```dart
/// final client = VPNBuilderClient(VPNBuilderConfig(
///   baseUrl: 'https://api.vpnbuilder.example',
///   appKey: 'pk_acme_...',
///   tokenStore: SecureTokenStore(),   // your TokenStore
///   deviceName: "Ada's Pixel 9",
///   appVersion: '3.0.2',
/// ));
/// ```
final class VPNBuilderConfig {
  /// Creates a configuration.
  ///
  /// [platform] defaults to [DevicePlatform.current]; on the web it cannot
  /// be detected and must be passed. Throws an [ArgumentError] when
  /// [baseUrl] or [appKey] is empty, or no platform is known.
  VPNBuilderConfig({
    required String baseUrl,
    required this.appKey,
    required this.tokenStore,
    this.deviceId,
    String? deviceName,
    DevicePlatform? platform,
    this.appVersion,
    this.httpClient,
    String? userAgent,
    this.timeout = const Duration(seconds: 30),
  })  : baseUrl = baseUrl.trim(),
        platform = platform ??
            DevicePlatform.current ??
            (throw ArgumentError.value(null, 'platform',
                'Cannot be detected on this platform; pass one')),
        deviceName =
            deviceName ?? defaultDeviceName(platform ?? DevicePlatform.current),
        userAgent = userAgent ?? defaultUserAgent {
    if (this.baseUrl.isEmpty) {
      throw ArgumentError.value(baseUrl, 'baseUrl', 'Required');
    }
    if (appKey.trim().isEmpty) {
      throw ArgumentError.value(appKey, 'appKey', 'Required');
    }
  }

  /// The API host, for example `https://api.vpnbuilder.example` (without
  /// `/v2`).
  final String baseUrl;

  /// The brand's public app key (`pk_<brand>_…`), sent as `X-App-Key`.
  final String appKey;

  /// Where the user token and the device id are kept.
  final TokenStore tokenStore;

  /// A fixed `X-Device-Id`. Leave `null` to use a random UUID generated once
  /// and kept in [tokenStore].
  final String? deviceId;

  /// `X-Device-Name` and the default token name, for example
  /// "Ada's Pixel 9". Non-ASCII characters are transliterated or dropped in
  /// the header. Pure Dart cannot read the device's name: pass it (for
  /// example from `device_info_plus`).
  final String deviceName;

  /// `X-Device-Platform` and the default `platform` of `getAppConfig`.
  final DevicePlatform platform;

  /// Your app's version: `X-App-Version` (at most 32 characters) and the
  /// default `version`/`app_version` of app-config and support calls.
  final String? appVersion;

  /// An `http.Client` to use (for example to share it with your app, add
  /// logging, or a `MockClient` in tests). The SDK never closes a client you
  /// pass. When `null`, the SDK creates and owns one.
  final http.Client? httpClient;

  /// The `User-Agent` header. Browsers do not let scripts set it, so it is
  /// not sent on the web.
  final String userAgent;

  /// The timeout of an ordinary request. Uploads and downloads get 180
  /// seconds.
  final Duration timeout;

  /// A generic device name for [platform], used when none is given.
  static String defaultDeviceName(DevicePlatform? platform) =>
      switch (platform) {
        DevicePlatform.ios => 'iOS device',
        DevicePlatform.android => 'Android device',
        DevicePlatform.macos => 'Mac',
        DevicePlatform.windows => 'Windows PC',
        DevicePlatform.linux => 'Linux PC',
        _ => 'Dart device',
      };

  /// `vpnbuilder-dart/<version>`, plus the operating system when known.
  static String get defaultUserAgent {
    final os = DevicePlatform.current;
    return os == null
        ? 'vpnbuilder-dart/$sdkVersion'
        : 'vpnbuilder-dart/$sdkVersion (${os.value})';
  }

  @override
  String toString() => 'VPNBuilderConfig(baseUrl: $baseUrl, '
      'deviceName: $deviceName, platform: ${platform.value}, '
      'appVersion: $appVersion)';
}
