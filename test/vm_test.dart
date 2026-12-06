@TestOn('vm')
library;

import 'dart:io' show File;

import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

void main() {
  test('detects the platform on the VM', () {
    final config = VPNBuilderConfig(
        baseUrl: 'https://x', appKey: 'pk', tokenStore: InMemoryTokenStore());
    expect(config.platform, DevicePlatform.current);
    expect(config.userAgent, startsWith('vpnbuilder-dart/0.1.0'));
  });

  test('sdkVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\nversion: ${VPNBuilderClient.sdkVersion}\n'));
  });
}
