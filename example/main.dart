// Signs in, lists servers and prints the VPN config for the least loaded one.
//
//   VPNBUILDER_URL=https://api.vpnbuilder.example \
//   VPNBUILDER_APP_KEY=pk_acme_... \
//   VPNBUILDER_EMAIL=ada@example.com VPNBUILDER_PASSWORD=... \
//   dart run example/main.dart
//
// In an app, use a TokenStore backed by secure storage instead of
// InMemoryTokenStore (see the README), and hand the config to your tunnel.

import 'dart:io';

import 'package:vpnbuilder/vpnbuilder.dart';

Future<void> main() async {
  final env = Platform.environment;
  final client = VPNBuilderClient(VPNBuilderConfig(
    baseUrl: env['VPNBUILDER_URL'] ?? 'https://api.vpnbuilder.example',
    appKey: env['VPNBUILDER_APP_KEY'] ?? 'pk_acme_example',
    tokenStore: InMemoryTokenStore(),
    deviceName: 'vpnbuilder example',
    appVersion: '0.1.0',
  ));

  try {
    final appConfig = await client.getAppConfig();
    print('Latest app version: ${appConfig.latestVersion}');

    final result = await client.login(
      email: env['VPNBUILDER_EMAIL'] ?? 'ada@example.com',
      password: env['VPNBUILDER_PASSWORD'] ?? 'correct-horse-battery',
    );
    print('Signed in as ${result.user.email}; '
        'plan active: ${result.user.subscription.active}');

    final servers = await client.listServers();
    if (servers.isEmpty) return;
    final server = (servers.where((s) => s.load != null).toList()
              ..sort((a, b) => a.load!.compareTo(b.load!)))
            .firstOrNull ??
        servers.first;
    print('Server: ${server.city}, ${server.country.name} (${server.address})');

    final profile = await client.getVpnProfile(serverId: server.id);
    if (server.supportsWireGuard) {
      final registration = await client.registerWireGuardKey();
      final refreshed = await client.getVpnProfile(serverId: server.id);
      print(refreshed.wireGuardConfig(registration.privateKey));
    } else {
      print(profile.openVpnConfig(server));
      print('Username: ${profile.credentials.username}');
    }

    await client.logout();
  } on VPNBuilderException catch (e) {
    stderr.writeln('Failed: ${e.code} ${e.message}');
    exitCode = 1;
  } finally {
    client.close();
  }
}
