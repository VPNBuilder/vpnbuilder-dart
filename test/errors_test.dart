import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

Future<VPNBuilderException> failure(Future<Object?> call) async {
  try {
    await call;
  } on VPNBuilderException catch (e) {
    return e;
  }
  fail('Expected a VPNBuilderException');
}

void main() {
  test('422 validation_failed carries the field errors', () async {
    final h = Harness((_) => json(
        fx.error('validation_failed', 'The given data was invalid.', {
          'email': ['The email field must be a valid email address.'],
          'password': ['Too short.', 'No line breaks.'],
        }),
        status: 422));
    final e =
        await failure(h.client.register(name: 'A', email: 'x', password: 'p'));
    expect(e, isA<VPNBuilderApiException>());
    expect(e.status, 422);
    expect(e.code, VPNBuilderErrorCodes.validationFailed);
    expect(e.message, 'The given data was invalid.');
    expect(e.fieldErrors['password'], ['Too short.', 'No line breaks.']);
    expect(e.fieldError('email'),
        'The email field must be a valid email address.');
    expect(e.fieldError('name'), isNull);
    expect(e.toString(), contains('validation_failed'));
  });

  test('401 unauthenticated', () async {
    final h = Harness((_) =>
        json(fx.error('unauthenticated', 'Unauthenticated.'), status: 401));
    final e = await failure(h.client.getMe());
    expect(e.status, 401);
    expect(e.isUnauthenticated, isTrue);
  });

  test('401 invalid_credentials is not unauthenticated', () async {
    final h = Harness((_) => json(
        fx.error('invalid_credentials', 'The email or password is incorrect.'),
        status: 401));
    final e = await failure(h.client.login(email: 'a@e.x', password: 'bad'));
    expect(e.code, VPNBuilderErrorCodes.invalidCredentials);
    expect(e.isUnauthenticated, isFalse);
  });

  test('429 rate_limited with Retry-After seconds', () async {
    final h = Harness((_) => json(
        fx.error('rate_limited', 'Too many requests. Please try again later.'),
        status: 429,
        headers: {'retry-after': '42', 'x-ratelimit-reset': '1764697482'}));
    final e = await failure(h.client.login(email: 'a@e.x', password: 'p'));
    expect(e.code, VPNBuilderErrorCodes.rateLimited);
    expect(e.retryAfter, const Duration(seconds: 42));
  });

  test('429 with an HTTP-date Retry-After', () async {
    final at = DateTime.now().toUtc().add(const Duration(seconds: 90));
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${days[at.weekday - 1]}, ${two(at.day)} ${months[at.month - 1]} '
        '${at.year} ${two(at.hour)}:${two(at.minute)}:${two(at.second)} GMT';
    final h = Harness((_) => json(fx.error('rate_limited', 'Slow down'),
        status: 429, headers: {'retry-after': date}));
    final e = await failure(h.client.getIp());
    expect(e.retryAfter!.inSeconds, inInclusiveRange(88, 91));
  });

  test('403 subscription_required', () async {
    final h = Harness((_) => json(
        fx.error(
            'subscription_required', 'An active subscription is required.'),
        status: 403));
    final e = await failure(h.client.getVpnProfile(serverId: 1));
    expect(e.isSubscriptionRequired, isTrue);
    expect(e.isUnauthenticated, isFalse);
  });

  test('responses without an envelope get a fallback code', () async {
    Future<VPNBuilderException> statusOnly(int status) => failure(
        Harness((_) => http.Response('<html>Bad gateway</html>', status))
            .client
            .getIp());
    final e500 = await statusOnly(502);
    expect(e500.code, VPNBuilderErrorCodes.serverError);
    expect(e500.message, 'HTTP 502');
    expect((await statusOnly(404)).code, VPNBuilderErrorCodes.httpError);
    expect((await statusOnly(401)).code, VPNBuilderErrorCodes.unauthenticated);
  });

  test('network failures become VPNBuilderNetworkException', () async {
    final h = Harness((_) => throw http.ClientException('Connection refused'));
    final e = await failure(h.client.getIp());
    expect(e, isA<VPNBuilderNetworkException>());
    expect(e.code, VPNBuilderErrorCodes.network);
    expect(e.status, isNull);
    expect(e.isNetworkError, isTrue);
    expect(
        (e as VPNBuilderNetworkException).cause, isA<http.ClientException>());
  });

  test('a request that times out is a network error', () async {
    final client = VPNBuilderClient(VPNBuilderConfig(
      baseUrl: 'https://x',
      appKey: 'pk',
      tokenStore: InMemoryTokenStore(deviceId: 'd'),
      platform: DevicePlatform.linux,
      timeout: const Duration(milliseconds: 20),
      httpClient: MockClient((_) => Completer<http.Response>().future),
    ));
    final e = await failure(client.getIp());
    expect(e, isA<VPNBuilderNetworkException>());
    expect((e as VPNBuilderNetworkException).cause, isA<TimeoutException>());
  });

  test('undecodable 2xx bodies are invalid responses', () async {
    final notJson = await failure(
        Harness((_) => http.Response('not json', 200)).client.getIp());
    expect(notJson, isA<VPNBuilderInvalidResponseException>());
    expect(notJson.code, VPNBuilderErrorCodes.invalidResponse);
    expect(notJson.status, 200);

    final missing = await failure(Harness((_) => json({
          'servers': [
            {'country': {}}
          ]
        })).client.listServers());
    expect(missing, isA<VPNBuilderInvalidResponseException>());
    expect(missing.message, contains('"id"'));
  });

  test('the hierarchy is sealed and has named constructors', () {
    String describe(VPNBuilderException e) => switch (e) {
          VPNBuilderApiException(:final code) => 'api $code',
          VPNBuilderNetworkException() => 'network',
          VPNBuilderInvalidResponseException() => 'invalid',
        };
    expect(
        describe(const VPNBuilderException.api(
            status: 404, code: 'not_found', message: 'Not found.')),
        'api not_found');
    expect(describe(VPNBuilderException.network(Exception('x'))), 'network');
    expect(
        describe(const VPNBuilderException.invalidResponse(
            status: 200, message: 'bad')),
        'invalid');
  });

  test('VPNBuilderErrorCodes lists every code in the spec', () {
    const specCodes = [
      'invalid_app_key',
      'unauthenticated',
      'invalid_credentials',
      'wrong_brand',
      'subscription_required',
      'brand_suspended',
      'brand_not_live',
      'access_denied',
      'forbidden',
      'not_found',
      'method_not_allowed',
      'account_exists',
      'wireguard_key_in_use',
      'device_limit',
      'expired_token',
      'validation_failed',
      'invalid_reset_code',
      'authorization_pending',
      'slow_down',
      'rate_limited',
      'http_error',
      'server_error',
    ];
    expect(VPNBuilderErrorCodes.all, containsAll(specCodes));
    expect(VPNBuilderErrorCodes.all.toSet(), hasLength(specCodes.length + 2));
  });
}
