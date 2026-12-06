import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

void main() {
  group('headers', () {
    test('every request carries the app key and device headers', () async {
      final h = Harness((_) => json(fx.serversLegacy),
          store: InMemoryTokenStore(token: 'tok', deviceId: 'device-1'));
      await h.client.listServers();

      final headers = h.last.headers;
      expect(h.last.method, 'GET');
      expect(
          h.last.url.toString(), 'https://api.vpnbuilder.example/v2/servers');
      expect(headers['Accept'], 'application/json');
      expect(headers['X-App-Key'], 'pk_acme_test');
      expect(headers['X-Device-Id'], 'device-1');
      expect(headers['X-Device-Name'], 'Ada\'s Pixel 9 - "Pro"');
      expect(headers['X-Device-Platform'], 'android');
      expect(headers['X-App-Version'], '3.0.2');
      // Browsers forbid setting User-Agent, so it is only sent off the web.
      expect(headers['User-Agent'], isWeb ? isNull : 'test-agent/1.0');
      expect(headers['Authorization'], 'Bearer tok');
    });

    test('public endpoints never send the token', () async {
      final h = Harness(
          (r) => r.url.path.endsWith('/ip') ? json(fx.ip) : json(fx.appConfig),
          store: InMemoryTokenStore(token: 'tok', deviceId: 'device-1'));
      await h.client.getAppConfig();
      expect(h.last.headers.containsKey('Authorization'), isFalse);
      expect(h.last.url.queryParameters,
          {'platform': 'android', 'version': '3.0.2'});
      expect(h.last.headers['X-App-Key'], 'pk_acme_test');

      await h.client.getIp();
      expect(h.last.headers.containsKey('Authorization'), isFalse);
    });

    test('no Authorization header when signed out', () async {
      final h = Harness((_) => json(fx.serversLegacy));
      await h.client.listServers();
      expect(h.last.headers.containsKey('Authorization'), isFalse);
    });

    test('X-App-Version is omitted when unknown', () async {
      final h = Harness((_) => json(fx.ip), appVersion: null);
      await h.client.getIp();
      expect(h.last.headers.containsKey('X-App-Version'), isFalse);
    });

    test('X-App-Version is cut to 32 ASCII characters', () async {
      final h = Harness((_) => json(fx.ip), appVersion: '1.0.0-' * 10);
      await h.client.getIp();
      expect(h.last.headers['X-App-Version']!.length, lessThanOrEqualTo(32));
    });

    test('a non-ASCII device name falls back to a generic one', () async {
      final h = Harness((_) => json(fx.ip), deviceName: '小米手机');
      await h.client.getIp();
      expect(h.last.headers['X-Device-Name'], 'Android device');
    });

    test('downloads accept any type', () async {
      final h = Harness((_) => http.Response(fx.ovpnFile, 200),
          store: InMemoryTokenStore(token: 'tok', deviceId: 'd'));
      await h.client.downloadOvpn(serverId: 12);
      expect(h.last.headers['Accept'], 'application/json, */*');
    });

    test('JSON bodies are application/json without null fields', () async {
      final h = Harness((_) => json(fx.tokenActiveUser));
      await h.client.login(email: 'ada@example.com', password: 'pw');
      expect(h.last.headers['content-type'], startsWith('application/json'));
      expect(h.body(), {
        'email': 'ada@example.com',
        'password': 'pw',
        'device_name': 'Ada’s Pixel 9 — “Pro”',
      });

      await h.client.updateMe();
      expect(h.body(), isEmpty);
    });

    test('base URL path prefixes are kept and path segments are encoded',
        () async {
      final requests = <http.Request>[];
      final client = VPNBuilderClient(VPNBuilderConfig(
        baseUrl: 'https://example.com/api/',
        appKey: 'pk',
        tokenStore: InMemoryTokenStore(token: 't', deviceId: 'd'),
        platform: DevicePlatform.ios,
        httpClient: MockClient((r) async {
          requests.add(r);
          return json(fx.supportTicket);
        }),
      ));
      await client.showSupportTicket('MV 1/2');
      expect(requests.single.url.toString(),
          'https://example.com/api/v2/support/tickets/MV%201%2F2');
    });
  });

  group('device id', () {
    test('is generated once, stored, and reused', () async {
      final store = InMemoryTokenStore();
      final h = Harness((_) => json(fx.ip), store: store);
      await Future.wait([h.client.getIp(), h.client.getIp()]);
      await h.client.getIp();

      final id = store.deviceId;
      expect(
          id,
          matches(RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      expect(h.requests.map((r) => r.headers['X-Device-Id']), everyElement(id));
      expect(await h.client.deviceId(), id);
    });

    test('a configured id wins and is not stored', () async {
      final store = InMemoryTokenStore();
      final h = Harness((_) => json(fx.ip), store: store, deviceId: 'fixed');
      await h.client.getIp();
      expect(h.last.headers['X-Device-Id'], 'fixed');
      expect(store.deviceId, isNull);
    });

    test('survives sign-out', () async {
      final store = InMemoryTokenStore(token: 't', deviceId: 'keep-me');
      final h = Harness((_) => noContent(), store: store);
      await h.client.logout();
      expect(store.token, isNull);
      expect(store.deviceId, 'keep-me');
    });
  });

  group('config', () {
    test('requires a base URL and an app key', () {
      VPNBuilderConfig make(String url, String key) => VPNBuilderConfig(
            baseUrl: url,
            appKey: key,
            tokenStore: InMemoryTokenStore(),
            platform: DevicePlatform.ios,
          );
      expect(() => make(' ', 'pk'), throwsArgumentError);
      expect(() => make('https://x', ''), throwsArgumentError);
      expect(make('https://x', 'pk').deviceName, 'iOS device');
    });
  });
}
