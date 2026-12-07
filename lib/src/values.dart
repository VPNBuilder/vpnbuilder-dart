// Values from fixed lists in the spec are open String-backed extension
// types, not enums: a value added to the API later still decodes. Compare
// with the constants, or read `value`.

import 'platform/environment.dart' as environment;

/// An app platform, sent as `X-Device-Platform` and as the `platform` of
/// `VPNBuilderClient.getAppConfig`.
///
/// The API accepts only the listed constants. Named `DevicePlatform` (not
/// `Platform` as in the Swift and Kotlin SDKs) so it does not clash with
/// `dart:io`'s `Platform`.
extension type const DevicePlatform(String value) {
  /// iOS and iPadOS apps.
  static const ios = DevicePlatform('ios');

  /// Android phones and tablets.
  static const android = DevicePlatform('android');

  /// macOS apps.
  static const macos = DevicePlatform('macos');

  /// Windows apps.
  static const windows = DevicePlatform('windows');

  /// Linux apps.
  static const linux = DevicePlatform('linux');

  /// Apple TV. `getAppConfig` returns the brand's iOS versions for it.
  static const tvos = DevicePlatform('tvos');

  /// Android TV, Google TV and Fire TV: pass it in `VPNBuilderConfig` in a TV
  /// app. `getAppConfig` returns the brand's Android versions for it.
  static const androidtv = DevicePlatform('androidtv');

  /// The platform this code runs on, from `dart:io`; `null` on the web and
  /// on operating systems the API does not know (pass one explicitly then).
  static DevicePlatform? get current {
    final os = environment.operatingSystem;
    return switch (os) {
      'ios' ||
      'android' ||
      'macos' ||
      'windows' ||
      'linux' =>
        DevicePlatform(os!),
      _ => null,
    };
  }
}

/// Which server fleet a server or profile belongs to.
extension type const Fleet(String value) {
  /// The legacy fleet.
  static const legacy = Fleet('legacy');

  /// The node fleet (OpenVPN 2.6 and WireGuard).
  static const nodes = Fleet('nodes');
}

/// A VPN protocol a node server offers (`Server.protocols`).
extension type const ServerProtocol(String value) {
  /// OpenVPN over UDP.
  static const openvpnUdp = ServerProtocol('openvpn-udp');

  /// OpenVPN over TCP.
  static const openvpnTcp = ServerProtocol('openvpn-tcp');

  /// WireGuard.
  static const wireguard = ServerProtocol('wireguard');
}

/// Where the account's plan was bought (`Subscription.source`).
extension type const SubscriptionSource(String value) {
  /// Apple App Store.
  static const appStore = SubscriptionSource('app_store');

  /// Google Play.
  static const playStore = SubscriptionSource('play_store');

  /// Mac App Store.
  static const macAppStore = SubscriptionSource('mac_app_store');

  /// Stripe (the brand's website).
  static const stripe = SubscriptionSource('stripe');

  /// Set by the brand.
  static const manual = SubscriptionSource('manual');
}

/// What kind of credential an open VPN session uses (`Session.kind`).
extension type const SessionKind(String value) {
  /// An app install's device credential.
  static const device = SessionKind('device');

  /// A manual (router) credential.
  static const manual = SessionKind('manual');

  /// The legacy username of a migrated customer.
  static const legacy = SessionKind('legacy');
}

/// The status of a support ticket.
extension type const SupportTicketStatus(String value) {
  /// Waiting on support.
  static const open = SupportTicketStatus('open');

  /// Support replied last and is waiting on the user.
  static const waiting = SupportTicketStatus('waiting');

  /// Closed by support.
  static const resolved = SupportTicketStatus('resolved');
}

/// Where a support ticket was opened.
extension type const SupportTicketSource(String value) {
  /// Opened in the app.
  static const app = SupportTicketSource('app');

  /// Sent from the brand website.
  static const web = SupportTicketSource('web');
}

/// Who wrote a support ticket message (`from`).
extension type const SupportMessageSender(String value) {
  /// The user.
  static const customer = SupportMessageSender('customer');

  /// The brand's support team.
  static const staff = SupportMessageSender('staff');
}

/// The category of a ticket opened in the app. Website tickets may also
/// have `account`.
extension type const SupportTicketCategory(String value) {
  /// Payments and plans.
  static const billing = SupportTicketCategory('billing');

  /// Connection problems (the server default).
  static const technical = SupportTicketCategory('technical');

  /// Anything else.
  static const general = SupportTicketCategory('general');
}

/// How the app was distributed (`getAppConfig(channel: ...)`).
extension type const AppChannel(String value) {
  /// Installed from an app store (the default).
  static const store = AppChannel('store');

  /// An Android APK downloaded from the brand's website.
  static const direct = AppChannel('direct');
}
