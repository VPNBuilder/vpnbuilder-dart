import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

/// One row per App API operation (all 31 except the RevenueCat webhook).
typedef Op = ({
  String name,
  String method,
  String path,
  bool auth,
  http.Response Function() response,
  Future<Object?> Function(VPNBuilderClient c) call,
});

final List<Op> operations = [
  (
    name: 'register',
    method: 'POST',
    path: '/v2/auth/register',
    auth: false,
    response: () => json(fx.tokenNewUser, status: 201),
    call: (c) => c.register(name: 'Ada', email: 'a@e.x', password: 'p')
  ),
  (
    name: 'login',
    method: 'POST',
    path: '/v2/auth/login',
    auth: false,
    response: () => json(fx.tokenActiveUser),
    call: (c) => c.login(email: 'a@e.x', password: 'p')
  ),
  (
    name: 'logout',
    method: 'POST',
    path: '/v2/auth/logout',
    auth: true,
    response: noContent,
    call: (c) => c.logout()
  ),
  (
    name: 'forgotPassword',
    method: 'POST',
    path: '/v2/auth/forgot-password',
    auth: false,
    response: () => json({}, status: 202),
    call: (c) => c.forgotPassword('a@e.x')
  ),
  (
    name: 'resetPassword',
    method: 'POST',
    path: '/v2/auth/reset-password',
    auth: false,
    response: () => json(fx.tokenActiveUser),
    call: (c) => c.resetPassword(email: 'a@e.x', code: '042917', password: 'p')
  ),
  (
    name: 'startDeviceCode',
    method: 'POST',
    path: '/v2/auth/device-code',
    auth: false,
    response: () => json(fx.deviceCode),
    call: (c) => c.startDeviceCode(platform: 'androidtv')
  ),
  (
    name: 'pollDeviceToken',
    method: 'POST',
    path: '/v2/auth/device-token',
    auth: false,
    response: () => json(fx.tokenActiveUser),
    call: (c) => c.pollDeviceToken('dc')
  ),
  (
    name: 'approveDeviceCode',
    method: 'POST',
    path: '/v2/auth/device-approve',
    auth: true,
    response: () => json(fx.approvedDevice),
    call: (c) => c.approveDeviceCode('hq7m2kxp')
  ),
  (
    name: 'denyDeviceCode',
    method: 'POST',
    path: '/v2/auth/device-deny',
    auth: true,
    response: noContent,
    call: (c) => c.denyDeviceCode('HQ7M-2KXP')
  ),
  (
    name: 'getMe',
    method: 'GET',
    path: '/v2/me',
    auth: true,
    response: () => json({'user': fx.activeUser}),
    call: (c) => c.getMe()
  ),
  (
    name: 'updateMe',
    method: 'PATCH',
    path: '/v2/me',
    auth: true,
    response: () => json({'user': fx.activeUser}),
    call: (c) => c.updateMe(name: 'Ada King')
  ),
  (
    name: 'deleteMe',
    method: 'DELETE',
    path: '/v2/me',
    auth: true,
    response: noContent,
    call: (c) => c.deleteMe('p')
  ),
  (
    name: 'changePassword',
    method: 'PUT',
    path: '/v2/me/password',
    auth: true,
    response: () => json({'user': fx.activeUser}),
    call: (c) => c.changePassword(currentPassword: 'a', newPassword: 'b')
  ),
  (
    name: 'listServers',
    method: 'GET',
    path: '/v2/servers',
    auth: true,
    response: () => json(fx.serversBoth),
    call: (c) => c.listServers()
  ),
  (
    name: 'getVpnProfile',
    method: 'GET',
    path: '/v2/vpn/profile',
    auth: true,
    response: () => json(fx.profileLegacy),
    call: (c) => c.getVpnProfile(serverId: 12)
  ),
  (
    name: 'putWireguardKey',
    method: 'PUT',
    path: '/v2/wireguard/key',
    auth: true,
    response: () => json(fx.wireguardAddresses),
    call: (c) =>
        c.putWireguardKey('6Ff2kXQ0vH4p8yJr1bTnW3cZ5uLmA9sGdE7qNoRtYiU=')
  ),
  (
    name: 'downloadOvpn',
    method: 'GET',
    path: '/v2/vpn/ovpn',
    auth: true,
    response: () => http.Response(fx.ovpnFile, 200),
    call: (c) => c.downloadOvpn(serverId: 12, transport: 'udp')
  ),
  (
    name: 'listManualCredentials',
    method: 'GET',
    path: '/v2/vpn/manual-credentials',
    auth: true,
    response: () => json(fx.manualCredentials),
    call: (c) => c.listManualCredentials()
  ),
  (
    name: 'createManualCredential',
    method: 'POST',
    path: '/v2/vpn/manual-credentials',
    auth: true,
    response: () => json(fx.manualCredentialCreated, status: 201),
    call: (c) => c.createManualCredential('Home router')
  ),
  (
    name: 'deleteManualCredential',
    method: 'DELETE',
    path: '/v2/vpn/manual-credentials/312',
    auth: true,
    response: noContent,
    call: (c) => c.deleteManualCredential(312)
  ),
  (
    name: 'listDevices',
    method: 'GET',
    path: '/v2/devices',
    auth: true,
    response: () => json(fx.devices),
    call: (c) => c.listDevices()
  ),
  (
    name: 'revokeDevice',
    method: 'DELETE',
    path: '/v2/devices/305',
    auth: true,
    response: noContent,
    call: (c) => c.revokeDevice(305)
  ),
  (
    name: 'listSessions',
    method: 'GET',
    path: '/v2/sessions',
    auth: true,
    response: () => json(fx.sessions),
    call: (c) => c.listSessions()
  ),
  (
    name: 'getAppConfig',
    method: 'GET',
    path: '/v2/app/config',
    auth: false,
    response: () => json(fx.appConfig),
    call: (c) => c.getAppConfig()
  ),
  (
    name: 'getIp',
    method: 'GET',
    path: '/v2/ip',
    auth: false,
    response: () => json(fx.ip),
    call: (c) => c.getIp()
  ),
  (
    name: 'sendSupportLogs', method: 'POST', path: '/v2/support/logs',
    auth: true, // optional: sent when signed in
    response: () => json(fx.supportReference, status: 201),
    call: (c) => c.sendSupportLogs(const SupportLogsRequest(logs: 'log'))
  ),
  (
    name: 'listSupportTickets',
    method: 'GET',
    path: '/v2/support/tickets',
    auth: true,
    response: () => json(fx.supportTickets),
    call: (c) => c.listSupportTickets()
  ),
  (
    name: 'createSupportTicket',
    method: 'POST',
    path: '/v2/support/tickets',
    auth: true,
    response: () => json(fx.supportTicket, status: 201),
    call: (c) => c.createSupportTicket(const SupportTicketCreate(message: 'Hi'))
  ),
  (
    name: 'showSupportTicket',
    method: 'GET',
    path: '/v2/support/tickets/MV-7KQ2D',
    auth: true,
    response: () => json(fx.supportTicket),
    call: (c) => c.showSupportTicket('MV-7KQ2D')
  ),
  (
    name: 'replySupportTicket',
    method: 'POST',
    path: '/v2/support/tickets/MV-7KQ2D/messages',
    auth: true,
    response: () => json(fx.supportTicket, status: 201),
    call: (c) => c.replySupportTicket(
        'MV-7KQ2D', const SupportTicketReply(body: 'TCP works, thanks!'))
  ),
  (
    name: 'downloadSupportAttachment',
    method: 'GET',
    path: '/v2/support/tickets/MV-7KQ2D/attachments/41',
    auth: true,
    response: () => http.Response.bytes([137, 80, 78, 71], 200,
        headers: {
          'content-type': 'image/png',
          'content-disposition': 'attachment; filename="screenshot.png"',
        }),
    call: (c) => c.downloadSupportAttachment('MV-7KQ2D', 41)
  ),
];

void main() {
  test('covers the 31 app operations', () {
    expect(operations.map((o) => o.name).toSet(), hasLength(31));
  });

  for (final op in operations) {
    test('${op.name}: ${op.method} ${op.path}', () async {
      final h = Harness((_) => op.response(),
          store: InMemoryTokenStore(token: 'tok', deviceId: 'd'));
      await op.call(h.client);
      final request = h.requests.single;
      expect(request.method, op.method);
      expect(request.url.path, op.path);
      expect(request.headers['Authorization'], op.auth ? 'Bearer tok' : isNull);
      expect(request.headers['X-App-Key'], 'pk_acme_test');
    });
  }

  group('requests and unwrapped responses', () {
    late Harness h;
    setUp(() => h = Harness((_) => json({}),
        store: InMemoryTokenStore(token: 'tok', deviceId: 'd')));

    Harness answer(http.Response Function() response) =>
        h = Harness((_) => response(),
            store: InMemoryTokenStore(token: 'tok', deviceId: 'd'));

    test('getMe returns the User', () async {
      answer(() => json({'user': fx.activeUser}));
      final user = await h.client.getMe();
      expect(user.id, 42);
      expect(user.revenuecatAppUserId, 'vb_42');
    });

    test('listServers returns the list', () async {
      answer(() => json(fx.serversLegacy));
      final servers = await h.client.listServers();
      expect(servers.map((s) => s.id), [12, 4]);
    });

    test('getVpnProfile sends server_id', () async {
      answer(() => json(fx.profileLegacy));
      await h.client.getVpnProfile(serverId: 100003);
      expect(h.last.url.queryParameters, {'server_id': '100003'});
      await h.client.getVpnProfile();
      expect(h.last.url.query, isEmpty);
    });

    test('getIp returns the string', () async {
      answer(() => json(fx.ip));
      expect(await h.client.getIp(), '203.0.113.20');
    });

    test('getAppConfig passes platform, version and channel', () async {
      answer(() => json(fx.appConfig));
      await h.client.getAppConfig(
          platform: DevicePlatform.windows,
          version: '9.9',
          channel: AppChannel.direct);
      expect(h.last.url.queryParameters,
          {'platform': 'windows', 'version': '9.9', 'channel': 'direct'});
    });

    test('downloadOvpn returns the file and its name', () async {
      answer(() => http.Response(fx.ovpnFile, 200, headers: {
            'content-type': 'text/plain; charset=utf-8',
            'content-disposition': 'attachment; filename="acme-frankfurt.ovpn"',
          }));
      final file = await h.client.downloadOvpn(serverId: 12, transport: 'tcp');
      expect(
          h.last.url.queryParameters, {'server_id': '12', 'transport': 'tcp'});
      expect(file.filename, 'acme-frankfurt.ovpn');
      expect(file.contents, fx.ovpnFile);
    });

    test('downloadSupportAttachment returns bytes, type and name', () async {
      answer(() => http.Response.bytes([1, 2, 3], 200,
          headers: {
            'content-type': 'image/png; charset=binary',
            'content-disposition':
                "attachment; filename=\"x.png\"; filename*=UTF-8''sk%C3%A4rm.png",
          }));
      final file = await h.client.downloadSupportAttachment('MV-7KQ2D', 41);
      expect(file.bytes, Uint8List.fromList([1, 2, 3]));
      expect(file.mimeType, 'image/png');
      expect(file.filename, 'skärm.png');
    });

    test('sendSupportLogs returns the reference and fills defaults', () async {
      answer(() => json(fx.supportReference, status: 201));
      final reference = await h.client.sendSupportLogs(const SupportLogsRequest(
          logs: 'line 1\n', message: 'Help', contactEmail: 'a@e.x'));
      expect(reference, 'MV-7KQ2D');
      final body = h.body();
      expect(body['logs'], 'line 1\n');
      expect(body['message'], 'Help');
      expect(body['contact_email'], 'a@e.x');
      expect(body['app_version'], '3.0.2');
      expect(body['platform'], 'android');
      expect(body['os_version'], isWeb ? isNull : isA<String>());
      expect(body.containsKey('device_model'), isFalse);
    });

    test('sendSupportLogs works signed out', () async {
      h = Harness((_) => json(fx.supportReference, status: 201));
      await h.client.sendSupportLogs(
          const SupportLogsRequest(logs: 'x', appVersion: '1', platform: 'tv'));
      expect(h.last.headers.containsKey('Authorization'), isFalse);
      expect(h.body()['app_version'], '1');
      expect(h.body()['platform'], 'tv');
    });

    test('startDeviceCode and approveDeviceCode bodies', () async {
      answer(() => json(fx.deviceCode));
      final code = await h.client
          .startDeviceCode(deviceName: 'Living room TV', platform: 'androidtv');
      expect(
          h.body(), {'device_name': 'Living room TV', 'platform': 'androidtv'});
      expect(code.userCode, 'HQ7M-2KXP');

      answer(() => json(fx.approvedDevice));
      final tv = await h.client.approveDeviceCode('hq7m2kxp');
      expect(h.body(), {'user_code': 'hq7m2kxp'});
      expect(tv.deviceName, 'Living room TV');
    });

    test('changePassword and deleteMe bodies', () async {
      answer(() => json({'user': fx.activeUser}));
      await h.client.changePassword(currentPassword: 'old', newPassword: 'new');
      expect(h.body(), {'current_password': 'old', 'password': 'new'});

      answer(noContent);
      await h.client.deleteMe('secret');
      expect(h.body(), {'password': 'secret'});
    });

    test('resetPassword sends the code', () async {
      answer(() => json(fx.tokenActiveUser));
      await h.client.resetPassword(
          email: 'a@e.x', code: '042917', password: 'p', deviceName: 'TV');
      expect(h.body(), {
        'email': 'a@e.x',
        'code': '042917',
        'password': 'p',
        'device_name': 'TV',
      });
    });

    test('createManualCredential returns the password once', () async {
      answer(() => json(fx.manualCredentialCreated, status: 201));
      final credential = await h.client.createManualCredential('Home router');
      expect(h.body(), {'label': 'Home router'});
      expect(credential.password, 'Pm7rWq2xKt9vLz4N');
      expect(credential, isA<ManualCredential>());
      expect(credential.toString(), isNot(contains('Pm7rWq2xKt9vLz4N')));
    });
  });
}
