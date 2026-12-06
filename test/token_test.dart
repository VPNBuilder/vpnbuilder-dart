import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

const _active = '18|Q2hhbmdlTWVJbkFSZWFsQXBwVG9rZW5FeGFtcGxlMDI';

http.Response _unauthenticated() =>
    json(fx.error('unauthenticated', 'Unauthenticated.'), status: 401);

http.Response _invalidCredentials() =>
    json(fx.error('invalid_credentials', 'The email or password is incorrect.'),
        status: 401);

void main() {
  group('sign-in calls store the token', () {
    final calls = <String, Future<Object?> Function(VPNBuilderClient)>{
      'login': (c) => c.login(email: 'a@e.x', password: 'p'),
      'register': (c) => c.register(name: 'A', email: 'a@e.x', password: 'p'),
      'resetPassword': (c) =>
          c.resetPassword(email: 'a@e.x', code: '123456', password: 'p'),
      'pollDeviceToken': (c) => c.pollDeviceToken('dc'),
    };
    calls.forEach((name, call) {
      test(name, () async {
        final h = Harness((_) => json(fx.tokenActiveUser));
        expect(await h.client.isSignedIn(), isFalse);
        await call(h.client);
        expect(h.store.token, _active);
        expect(await h.client.isSignedIn(), isTrue);
      });
    });

    test('the stored token is sent afterwards', () async {
      final h = Harness(sequence([
        () => json(fx.tokenActiveUser),
        () => json({'user': fx.activeUser}),
      ]));
      await h.client.login(email: 'a@e.x', password: 'p');
      await h.client.getMe();
      expect(h.last.headers['Authorization'], 'Bearer $_active');
    });

    test('a failed login keeps the previous token', () async {
      final h = Harness((_) => _invalidCredentials(),
          store: InMemoryTokenStore(token: 'old', deviceId: 'd'));
      await expectLater(h.client.login(email: 'a@e.x', password: 'bad'),
          throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 'old');
    });
  });

  group('logout', () {
    test('clears the token on success', () async {
      final h = Harness((_) => noContent(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await h.client.logout();
      expect(h.last.headers['Authorization'], 'Bearer t');
      expect(h.store.token, isNull);
    });

    test('treats 401 as success', () async {
      final h = Harness((_) => _unauthenticated(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await h.client.logout();
      expect(h.store.token, isNull);
    });

    test('clears the token even when the call fails', () async {
      final server = Harness(
          (_) => json(fx.error('server_error', 'Oops'), status: 500),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          server.client.logout(), throwsA(isA<VPNBuilderApiException>()));
      expect(server.store.token, isNull);

      final offline = Harness((_) => throw http.ClientException('offline'),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          offline.client.logout(), throwsA(isA<VPNBuilderNetworkException>()));
      expect(offline.store.token, isNull);
    });
  });

  group('deleteMe', () {
    test('clears the token', () async {
      final h = Harness((_) => noContent(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await h.client.deleteMe('p');
      expect(h.store.token, isNull);
    });

    test('a wrong password keeps the user signed in', () async {
      final h = Harness((_) => _invalidCredentials(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.deleteMe('bad'), throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 't');
    });
  });

  group('401 handling', () {
    test('401 unauthenticated clears the token', () async {
      final h = Harness((_) => _unauthenticated(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.getMe(), throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, isNull);
      expect(await h.client.isSignedIn(), isFalse);
    });

    test('401 without an envelope clears the token', () async {
      final h = Harness((_) => http.Response('', 401),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.listServers(), throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, isNull);
    });

    test('401 invalid_credentials never clears the token', () async {
      final h = Harness((_) => _invalidCredentials(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.changePassword(currentPassword: 'bad', newPassword: 'new'),
          throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 't');
    });

    test('a 401 with another code does not clear the token', () async {
      final h = Harness((_) => json(fx.error('mystery', 'x'), status: 401),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.getMe(), throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 't');
    });

    test('only the token that was sent is cleared', () async {
      final store = InMemoryTokenStore(token: 'old', deviceId: 'd');
      final h = Harness((request) {
        // A sign-in finished while this request was in flight.
        store.token = 'new';
        return _unauthenticated();
      }, store: store);
      await expectLater(
          h.client.getMe(), throwsA(isA<VPNBuilderApiException>()));
      expect(h.last.headers['Authorization'], 'Bearer old');
      expect(store.token, 'new');
    });

    test('401 on an optional-auth call keeps the token', () async {
      final h = Harness((_) => _unauthenticated(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.sendSupportLogs(const SupportLogsRequest(logs: 'x')),
          throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 't');
    });

    test('401 on a public call keeps the token', () async {
      final h = Harness((_) => _unauthenticated(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.getAppConfig(), throwsA(isA<VPNBuilderApiException>()));
      expect(h.store.token, 't');
    });
  });

  test('signOutLocally forgets the token without a request', () async {
    final h = Harness((_) => fail('no request expected'),
        store: InMemoryTokenStore(token: 't', deviceId: 'd'));
    await h.client.signOutLocally();
    expect(h.store.token, isNull);
    expect(h.requests, isEmpty);
  });
}
