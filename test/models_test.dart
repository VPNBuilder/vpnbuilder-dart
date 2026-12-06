import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;

Map<String, dynamic> _map(Object o) => Map<String, dynamic>.from(o as Map);

void main() {
  group('decodes the spec examples', () {
    test('TokenResponse and User', () {
      final r = TokenResponse.fromJson(_map(fx.tokenActiveUser));
      expect(r.token, '18|Q2hhbmdlTWVJbkFSZWFsQXBwVG9rZW5FeGFtcGxlMDI');
      expect(r.user.id, 42);
      expect(r.user.name, 'Ada Lovelace');
      expect(r.user.email, 'ada@example.com');
      expect(r.user.createdAt, DateTime.utc(2026, 11, 2, 9, 14, 5));
      expect(r.user.revenuecatAppUserId, 'vb_42');
      expect(r.user.connectionLimit, 5);
      final s = r.user.subscription;
      expect(s.active, isTrue);
      expect(s.type, '1 Year');
      expect(s.expiresAt, DateTime.utc(2027, 11, 2, 9, 14, 5));
      expect(s.source, SubscriptionSource.appStore);
      expect(s.manageUrl, 'https://apps.apple.com/account/subscriptions');
      expect(r.toString(), isNot(contains(r.token)));
    });

    test('a new user without a plan', () {
      final s = TokenResponse.fromJson(_map(fx.tokenNewUser)).user.subscription;
      expect(s.active, isFalse);
      expect(s.type, isNull);
      expect(s.expiresAt, isNull);
      expect(s.source, isNull);
      expect(s.manageUrl, isNull);
    });

    test('DeviceCode', () {
      final c = DeviceCode.fromJson(_map(fx.deviceCode));
      expect(c.deviceCode, hasLength(48));
      expect(c.userCode, 'HQ7M-2KXP');
      expect(c.verificationUrl, 'https://www.acmevpn.example/tv');
      expect(c.verificationUrlComplete,
          'https://www.acmevpn.example/tv?code=HQ7M-2KXP');
      expect(c.expiresIn, 600);
      expect(c.interval, 5);
      expect(c.toString(), isNot(contains(c.deviceCode)));
    });

    test('Server (legacy and both fleets)', () {
      final legacy = [
        for (final s in fx.serversLegacy['servers']!) Server.fromJson(_map(s))
      ];
      expect(legacy[0].country.code, 'DE');
      expect(legacy[0].country.name, 'Germany');
      expect(legacy[0].latitude, 50.1109);
      expect(legacy[0].load, 37);
      expect(legacy[0].address, 'fra-01.vpn.acmevpn.example');
      expect(legacy[0].fleet, isNull);
      expect(legacy[0].protocols, isNull);
      expect(legacy[0].supportsWireGuard, isFalse);
      expect(legacy[1].hostname, isNull);
      expect(legacy[1].address, '198.51.100.7');
      expect(legacy[1].load, isNull);

      final both = [
        for (final s in fx.serversBoth['servers']!) Server.fromJson(_map(s))
      ];
      expect(both[0].fleet, Fleet.legacy);
      expect(both[1].id, 100003);
      expect(both[1].fleet, Fleet.nodes);
      expect(both[1].protocols, [
        ServerProtocol.openvpnUdp,
        ServerProtocol.openvpnTcp,
        ServerProtocol.wireguard,
      ]);
      expect(both[1].supportsWireGuard, isTrue);
    });

    test('VpnProfile (legacy)', () {
      final p = VpnProfile.fromJson(_map(fx.profileLegacy['profile']!));
      expect(p.template, fx.legacyTemplate);
      expect(p.transports.map((t) => t.id), ['udp', 'tcp']);
      expect(p.credentials.username, 'acme7k2m9x4q1b8z');
      expect(p.credentials.password, 'Xq4v9TzL2mWp8RkN');
      expect(p.credentials.toString(), isNot(contains('Xq4v9TzL2mWp8RkN')));
      expect(p.toString(), isNot(contains('Xq4v9TzL2mWp8RkN')));
      expect(p.fleet, isNull);
      expect(p.wireguard, isNull);
      expect(p.wireGuardConfig('key'), isNull);
    });

    test('VpnProfile (WireGuard node)', () {
      final p = VpnProfile.fromJson(_map(fx.profileWireGuardNode['profile']!));
      expect(p.fleet, Fleet.nodes);
      expect(p.transports.last.isOpenVpn, isFalse);
      expect(p.openVpnTransports.map((t) => t.id), ['udp', 'tcp']);
      final wg = p.wireguard!;
      expect(
          wg.serverPublicKey, 'hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=');
      expect(wg.endpoint, '203.0.113.20:51820');
      expect(wg.allowedIps, '0.0.0.0/0, ::/0');
      expect(wg.dns, ['10.100.0.1']);
      expect(wg.address, '10.100.0.7/32');
      expect(wg.addressV6, 'fd5b:8b:0:100::7/128');
      expect(wg.persistentKeepalive, 25);
    });

    test('WireGuardAddresses', () {
      final a = WireGuardAddresses.fromJson(
          _map(fx.wireguardAddresses['wireguard']!));
      expect(a.address, '10.100.0.7/32');
      expect(a.addressV6, 'fd5b:8b:0:100::7/128');
      expect(a.dns, ['10.100.0.1']);
    });

    test('ManualCredential and ManualCredentialWithPassword', () {
      final c = ManualCredential.fromJson(
          _map((fx.manualCredentials['credentials']! as List).first as Object));
      expect(c.id, 311);
      expect(c.label, 'Home router');
      expect(c.lastUsedAt, DateTime.utc(2026, 12, 1, 7, 2, 41));
      final p = ManualCredentialWithPassword.fromJson(
          _map(fx.manualCredentialCreated['credential']!));
      expect(p.password, 'Pm7rWq2xKt9vLz4N');
      expect(p.lastUsedAt, isNull);
      expect(p.toJson()['password'], 'Pm7rWq2xKt9vLz4N');
    });

    test('Device', () {
      final d = [
        for (final x in fx.devices['devices']!) Device.fromJson(_map(x))
      ];
      expect(d[0].current, isTrue);
      expect(d[0].name, "Ada's iPhone");
      expect(d[1].lastSeenAt, isNull);
      expect(d[1].current, isFalse);
    });

    test('SessionList', () {
      final list = SessionList.fromJson(_map(fx.sessions));
      expect(list.limit, 5);
      expect(list.enforced, isTrue);
      expect(list.sessions, hasLength(2));
      expect(list.sessions[0].kind, SessionKind.device);
      expect(list.sessions[0].device!.id, 301);
      expect(list.sessions[0].server.countryCode, 'DE');
      expect(list.sessions[1].kind, SessionKind.manual);
      expect(list.sessions[1].device!.id, isNull);
      expect(list.sessions[1].device!.name, 'Home router');
      expect(list.isAtLimit, isFalse);
    });

    test('AppConfig', () {
      final c = AppConfig.fromJson(_map(fx.appConfig));
      expect(c.latestVersion, '2.5.0');
      expect(c.minSupportedVersion, '2.0.0');
      expect(c.updateUrl, 'https://apps.apple.com/app/id0000000000');
      expect(c.sha256, isNull);
      expect(c.notes, isNull);
      expect(c.links.supportEmail, 'support@acmevpn.example');
      expect(c.links.help, 'https://help.acmevpn.example');
      expect(c.announcement!.id, 'winter-2026');
      expect(c.announcement!.title, 'New servers in Tokyo');
      expect(c.connectionLimit, 5);
    });

    test('support tickets', () {
      final list = SupportTicketList.fromJson(_map(fx.supportTickets));
      expect(list.unreadCount, 1);
      final summary = list.tickets.single;
      expect(summary.reference, 'MV-7KQ2D');
      expect(summary.category, SupportTicketCategory.technical);
      expect(summary.status, SupportTicketStatus.waiting);
      expect(summary.source, SupportTicketSource.app);
      expect(summary.unread, isTrue);
      expect(summary.lastMessageAt, DateTime.utc(2026, 12, 2, 10, 15, 40));

      final t = SupportTicket.fromJson(_map(fx.supportTicket['ticket']!));
      expect(t.hasLogs, isTrue);
      expect(t.messages, hasLength(2));
      expect(t.messages[0].id, 0);
      expect(t.messages[0].from, SupportMessageSender.customer);
      expect(t.messages[0].authorName, isNull);
      expect(t.messages[0].attachments.single.id, 41);
      expect(t.messages[0].attachments.single.mime, 'image/png');
      expect(t.messages[0].attachments.single.size, 182044);
      expect(t.messages[1].from, SupportMessageSender.staff);
      expect(t.messages[1].authorName, 'Grace');
      expect(t.messages[1].attachments, isEmpty);
    });
  });

  group('open values', () {
    test('unknown values still decode', () {
      final server = Server.fromJson({
        'id': 1,
        'country': {'code': null, 'name': null},
        'fleet': 'satellite',
        'protocols': ['quic', 'wireguard'],
      });
      expect(server.fleet!.value, 'satellite');
      expect(server.protocols!.first, const ServerProtocol('quic'));
      expect(server.supportsWireGuard, isTrue);

      final session = Session.fromJson({
        'server': {'id': null, 'city': null, 'country_code': null},
        'started_at': null,
        'device': null,
        'kind': 'shared',
      });
      expect(session.kind.value, 'shared');
      expect(session.device, isNull);

      final ticket = SupportTicketSummary.fromJson({
        'reference': 'MV-AAAAA',
        'subject': null,
        'category': 'account',
        'status': 'escalated',
        'source': 'email',
        'created_at': '2026-12-02T08:03:11Z',
        'last_message_at': '2026-12-02T08:03:11Z',
        'unread': false,
        'preview': '',
      });
      expect(ticket.category!.value, 'account');
      expect(ticket.status.value, 'escalated');
      expect(ticket.source.value, 'email');

      final sub = Subscription.fromJson({'active': true, 'source': 'paypal'});
      expect(sub.source, const SubscriptionSource('paypal'));
    });

    test('lenient decoding: unknown keys, 42.0 for ints, missing optionals',
        () {
      final d = Device.fromJson({'id': 7.0, 'extra': 'ignored'});
      expect(d.id, 7);
      expect(d.current, isFalse);
      final config = AppConfig.fromJson({'connection_limit': 3});
      expect(config.links.website, isNull);
      expect(config.announcement, isNull);
    });

    test('mistyped required values throw a FormatException', () {
      expect(() => Device.fromJson({'id': 'seven'}), throwsFormatException);
      expect(() => Transport.fromJson({'id': 'udp', 'proto': 'udp'}),
          throwsFormatException);
      expect(
          () => SupportTicketMessage.fromJson({
                'id': 1,
                'from': 'staff',
                'created_at': 'yesterday',
              }),
          throwsFormatException);
    });
  });

  group('helpers', () {
    final profile =
        VpnProfile.fromJson(_map(fx.profileWireGuardNode['profile']!));
    final node = Server.fromJson(_map(fx.serversBoth['servers']![1]));

    test('openVpnConfig uses the first OpenVPN transport by default', () {
      final config = profile.openVpnConfig(node);
      expect(config, startsWith(profile.template));
      expect(
          config,
          endsWith('</tls-crypt>\nremote lon-1.nodes.acmevpn.example 1194\n'
              'proto udp\nauth-user-pass\n'));
      expect(config, isNot(contains('Xq4v9TzL2mWp8RkN')));
    });

    test('openVpnConfig with a transport, and the ip fallback', () {
      final legacy = Server.fromJson(_map(fx.serversLegacy['servers']![1]));
      final config = profile.openVpnConfig(legacy, profile.transports[1]);
      expect(config,
          endsWith('remote 198.51.100.7 443\nproto tcp\nauth-user-pass\n'));
    });

    test('openVpnConfig adds a missing final newline', () {
      const p = VpnProfile(
        template: 'client',
        transports: [Transport(id: 'udp', proto: 'udp', port: 1194)],
        credentials: VpnCredentials(username: 'u', password: 'p'),
      );
      expect(
          p.openVpnConfig(const Server(
              id: 1, country: ServerCountry(), hostname: ' ', ip: '192.0.2.1')),
          'client\nremote 192.0.2.1 1194\nproto udp\nauth-user-pass\n');
    });

    test('openVpnConfig rejects bad input', () {
      expect(() => profile.openVpnConfig(node, profile.transports.last),
          throwsArgumentError);
      expect(
          () => profile
              .openVpnConfig(const Server(id: 9, country: ServerCountry())),
          throwsArgumentError);
      const wgOnly = VpnProfile(
        template: 'client\n',
        transports: [
          Transport(id: 'wireguard', proto: 'wireguard', port: 51820)
        ],
        credentials: VpnCredentials(username: 'u', password: 'p'),
      );
      expect(() => wgOnly.openVpnConfig(node), throwsArgumentError);
    });

    test('wireGuardConfig builds a wg-quick config', () {
      expect(
        profile.wireGuardConfig('cHJpdmF0ZQ=='),
        '[Interface]\n'
        'PrivateKey = cHJpdmF0ZQ==\n'
        'Address = 10.100.0.7/32, fd5b:8b:0:100::7/128\n'
        'DNS = 10.100.0.1\n'
        '\n'
        '[Peer]\n'
        'PublicKey = hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=\n'
        'Endpoint = 203.0.113.20:51820\n'
        'AllowedIPs = 0.0.0.0/0, ::/0\n'
        'PersistentKeepalive = 25\n',
      );
    });

    test('wireGuardConfig is null until the device has an address', () {
      const wg = WireGuardProfile(
        serverPublicKey: 'k',
        endpoint: '203.0.113.20:51820',
        allowedIps: '0.0.0.0/0, ::/0',
        persistentKeepalive: 25,
      );
      expect(wg.wireGuardConfig('x'), isNull);
    });

    test('SessionList.isAtLimit', () {
      SessionList list(int limit, bool enforced) => SessionList.fromJson(
          {...fx.sessions, 'limit': limit, 'enforced': enforced});
      expect(list(2, true).isAtLimit, isTrue);
      expect(list(3, true).isAtLimit, isFalse);
      expect(list(2, false).isAtLimit, isFalse);
    });

    test('toJson round-trips', () {
      final p = VpnProfile.fromJson(profile.toJson());
      expect(p.wireGuardConfig('k'), profile.wireGuardConfig('k'));
      final user = User.fromJson(
          TokenResponse.fromJson(_map(fx.tokenActiveUser)).user.toJson());
      expect(user.subscription.expiresAt, DateTime.utc(2027, 11, 2, 9, 14, 5));
      final t = SupportTicket.fromJson(
          SupportTicket.fromJson(_map(fx.supportTicket['ticket']!)).toJson());
      expect(t.messages[0].attachments.single.filename, 'screenshot.png');
      final s = Server.fromJson(node.toJson());
      expect(s.protocols, node.protocols);
    });
  });
}
