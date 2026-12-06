import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

final code = DeviceCode.fromJson(Map<String, dynamic>.from(fx.deviceCode));

http.Response pending() => json(
    fx.error('authorization_pending', 'Waiting for the code to be approved.'),
    status: 428);
http.Response slowDown() => json(
    fx.error('slow_down', 'Polling too fast. Wait 5 seconds between requests.'),
    status: 429);
http.Response approved() => json(fx.tokenActiveUser);

const s = Duration(seconds: 1);

void main() {
  test('polls every interval until approved and stores the token', () async {
    final h = Harness(sequence([pending, pending, approved]));
    final result = await h.client.waitForDeviceToken(code);
    expect(result.user.id, 42);
    expect(h.store.token, result.token);
    expect(h.requests, hasLength(3));
    expect(h.sleeps, [s * 5, s * 5, s * 5]);
    expect(h.body(), {'device_code': code.deviceCode});
    expect(h.last.url.path, '/v2/auth/device-token');
  });

  test('slow_down adds 5 seconds to the interval', () async {
    final h = Harness(sequence([slowDown, pending, slowDown, approved]));
    await h.client.waitForDeviceToken(code);
    expect(h.sleeps, [s * 5, s * 10, s * 10, s * 15]);
  });

  test('rate_limited waits Retry-After before the next poll', () async {
    final h = Harness(sequence([
      () => json(fx.error('rate_limited', 'Too many requests.'),
          status: 429, headers: {'retry-after': '30'}),
      approved,
    ]));
    await h.client.waitForDeviceToken(code);
    // 5 s, then 25 s more so 30 s pass before the next poll, then 5 s.
    expect(h.sleeps, [s * 5, s * 25, s * 5]);
    expect(h.requests, hasLength(2));
  });

  test('network errors keep polling', () async {
    var n = 0;
    final h = Harness((_) {
      if (n++ < 2) throw http.ClientException('Wi-Fi blip');
      return approved();
    });
    await h.client.waitForDeviceToken(code);
    expect(h.requests, hasLength(3));
  });

  test('access_denied throws', () async {
    final h = Harness(sequence([
      pending,
      () => json(fx.error('access_denied', 'The sign-in was denied.'),
          status: 403),
    ]));
    await expectLater(
        h.client.waitForDeviceToken(code),
        throwsA(isA<VPNBuilderApiException>()
            .having((e) => e.code, 'code', VPNBuilderErrorCodes.accessDenied)));
    expect(h.store.token, isNull);
  });

  test('expired_token from the API throws', () async {
    final h = Harness((_) => json(
        fx.error('expired_token', 'The code has expired. Start again.'),
        status: 410));
    await expectLater(
        h.client.waitForDeviceToken(code),
        throwsA(isA<VPNBuilderApiException>()
            .having((e) => e.status, 'status', 410)));
    expect(h.requests, hasLength(1));
  });

  test('other errors are not retried', () async {
    final h =
        Harness((_) => json(fx.error('server_error', 'Oops'), status: 500));
    await expectLater(h.client.waitForDeviceToken(code),
        throwsA(isA<VPNBuilderApiException>()));
    expect(h.requests, hasLength(1));
  });

  test('stops with expired_token once expires_in has passed', () async {
    final h = Harness((_) => pending());
    final short = DeviceCode.fromJson(
        {...fx.deviceCode, 'expires_in': 12, 'interval': 5});
    await expectLater(
        h.client.waitForDeviceToken(short),
        throwsA(isA<VPNBuilderApiException>()
            .having((e) => e.code, 'code', VPNBuilderErrorCodes.expiredToken)));
    expect(h.requests, hasLength(2)); // at 5 s and 10 s; 15 s is too late
  });

  test('timeout overrides expires_in', () async {
    final h = Harness((_) => pending());
    await expectLater(
        h.client.waitForDeviceToken(code, timeout: const Duration(seconds: 5)),
        throwsA(isA<VPNBuilderApiException>()));
    expect(h.requests, hasLength(1));
  });

  test('interval: the code interval is never undercut, minimum 1 s', () async {
    final longer = Harness(sequence([pending, approved]));
    await longer.client.waitForDeviceToken(code, interval: s * 7);
    expect(longer.sleeps, [s * 7, s * 7]);

    final shorter = Harness(sequence([approved]));
    await shorter.client.waitForDeviceToken(code, interval: s * 2);
    expect(shorter.sleeps, [s * 5]);

    final zero = Harness(sequence([approved]));
    await zero.client.waitForDeviceToken(
        DeviceCode.fromJson({...fx.deviceCode, 'interval': 0}));
    expect(zero.sleeps, [s]);
  });

  test('cancel stops polling between polls', () async {
    final cancel = Completer<void>();
    final h = Harness((_) {
      cancel.complete();
      return pending();
    });
    await expectLater(h.client.waitForDeviceToken(code, cancel: cancel.future),
        throwsA(isA<WaitCancelledException>()));
    expect(h.requests, hasLength(1));
  });

  test('cancel interrupts a wait', () async {
    final requests = <http.Request>[];
    final client = VPNBuilderClient(
      VPNBuilderConfig(
        baseUrl: 'https://x',
        appKey: 'pk',
        tokenStore: InMemoryTokenStore(deviceId: 'd'),
        platform: DevicePlatform.android,
        httpClient: MockClient((r) async {
          requests.add(r);
          return approved();
        }),
      ),
      sleep: (_) => Completer<void>().future, // never wakes up
    );
    final cancel = Completer<void>();
    final wait = client.waitForDeviceToken(code, cancel: cancel.future);
    cancel.complete();
    await expectLater(wait, throwsA(isA<WaitCancelledException>()));
    expect(requests, isEmpty);
  });
}
