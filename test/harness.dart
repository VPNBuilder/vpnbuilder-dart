import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

/// A JSON response.
http.Response json(Object? body,
        {int status = 200, Map<String, String> headers = const {}}) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status,
        headers: {'content-type': 'application/json', ...headers});

/// An empty 204 response.
http.Response noContent() => http.Response('', 204);

/// A client over a `MockClient` that records every request.
class Harness {
  Harness(
    FutureOr<http.Response> Function(http.Request request) handler, {
    InMemoryTokenStore? store,
    String? appVersion = '3.0.2',
    String deviceName = "Ada’s Pixel 9 — “Pro”",
    String? deviceId,
  }) : store = store ?? InMemoryTokenStore(deviceId: 'device-1') {
    client = VPNBuilderClient(
      VPNBuilderConfig(
        baseUrl: 'https://api.vpnbuilder.example/',
        appKey: 'pk_acme_test',
        tokenStore: this.store,
        deviceId: deviceId,
        deviceName: deviceName,
        platform: DevicePlatform.android,
        appVersion: appVersion,
        httpClient: MockClient((request) async {
          requests.add(request);
          return handler(request);
        }),
        userAgent: 'test-agent/1.0',
      ),
      sleep: (duration) async => sleeps.add(duration),
    );
  }

  final InMemoryTokenStore store;
  late final VPNBuilderClient client;
  final requests = <http.Request>[];
  final sleeps = <Duration>[];

  http.Request get last => requests.last;

  /// The decoded JSON body of [request] (the last one by default).
  Map<String, Object?> body([http.Request? request]) =>
      (jsonDecode((request ?? last).body) as Map).cast<String, Object?>();
}

/// A handler that answers with [responses] in order (the last one repeats).
FutureOr<http.Response> Function(http.Request) sequence(
    List<FutureOr<http.Response> Function()> responses) {
  var i = 0;
  return (_) => responses[i < responses.length - 1 ? i++ : i]();
}

/// True when the tests run compiled for the web.
const isWeb = bool.fromEnvironment('dart.library.js_interop');
