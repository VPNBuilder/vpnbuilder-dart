import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

final png =
    Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

void main() {
  test('createSupportTicket with attachments is multipart', () async {
    final h = Harness((_) => json(fx.supportTicket, status: 201),
        store: InMemoryTokenStore(token: 't', deviceId: 'd'));
    final ticket = await h.client.createSupportTicket(SupportTicketCreate(
      message: "Can't connect on hotel Wi-Fi",
      category: SupportTicketCategory.technical,
      logs: 'line 1\n',
      deviceModel: 'Pixel 9',
      attachments: [
        SupportAttachmentUpload(
            filename: 'screenshot.png', mimeType: 'image/png', bytes: png),
        SupportAttachmentUpload(
            filename: 'invoice.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList(utf8.encode('%PDF-1.7'))),
      ],
    ));
    expect(ticket.reference, 'MV-7KQ2D');

    final request = h.last;
    expect(request.headers['content-type'],
        startsWith('multipart/form-data; boundary='));
    final body = latin1.decode(request.bodyBytes);
    String field(String name, String value) =>
        'content-disposition: form-data; name="$name"\r\n\r\n$value\r\n';
    expect(body, contains(field('message', "Can't connect on hotel Wi-Fi")));
    expect(body, contains(field('category', 'technical')));
    expect(body, contains(field('logs', 'line 1\n')));
    expect(body, contains(field('app_version', '3.0.2')));
    expect(body, contains(field('platform', 'android')));
    expect(body, contains(field('device_model', 'Pixel 9')));
    expect(
        body,
        contains('content-type: image/png\r\n'
            'content-disposition: form-data; name="attachments[]"; '
            'filename="screenshot.png"\r\n\r\n${latin1.decode(png)}\r\n'));
    expect(body, contains('content-type: application/pdf\r\n'));
    expect(body, contains('filename="invoice.pdf"'));
    expect('name="attachments[]"'.allMatches(body), hasLength(2));
  });

  test('createSupportTicket without attachments is JSON', () async {
    final h = Harness((_) => json(fx.supportTicket, status: 201),
        store: InMemoryTokenStore(token: 't', deviceId: 'd'));
    await h.client.createSupportTicket(const SupportTicketCreate(
        message: 'Hello', category: SupportTicketCategory.billing));
    expect(h.last.headers['content-type'], startsWith('application/json'));
    final body = h.body();
    expect(body['message'], 'Hello');
    expect(body['category'], 'billing');
    expect(body['app_version'], '3.0.2');
    expect(body['platform'], 'android');
    expect(body.containsKey('logs'), isFalse);
    expect(body.containsKey('device_model'), isFalse);
  });

  test('replySupportTicket with and without attachments', () async {
    final h = Harness((_) => json(fx.supportTicket, status: 201),
        store: InMemoryTokenStore(token: 't', deviceId: 'd'));
    await h.client.replySupportTicket(
        'MV-7KQ2D', const SupportTicketReply(body: 'TCP works, thanks!'));
    expect(h.body(), {'body': 'TCP works, thanks!'});

    await h.client.replySupportTicket(
        'MV-7KQ2D',
        SupportTicketReply(body: 'Here', logs: 'new logs', attachments: [
          SupportAttachmentUpload(
              filename: 'a.png', mimeType: 'image/png', bytes: png),
        ]));
    expect(h.last.headers['content-type'], startsWith('multipart/form-data'));
    final body = latin1.decode(h.last.bodyBytes);
    expect(body, contains('name="body"\r\n\r\nHere\r\n'));
    expect(body, contains('name="logs"\r\n\r\nnew logs\r\n'));
    expect(body, contains('name="attachments[]"; filename="a.png"'));
  });

  group('timeouts', () {
    // config.timeout is 50 ms; the server takes 150 ms.
    VPNBuilderClient slowClient() => VPNBuilderClient(VPNBuilderConfig(
          baseUrl: 'https://x',
          appKey: 'pk',
          tokenStore: InMemoryTokenStore(token: 't', deviceId: 'd'),
          platform: DevicePlatform.android,
          timeout: const Duration(milliseconds: 50),
          httpClient: MockClient((request) async {
            await Future<void>.delayed(const Duration(milliseconds: 150));
            return request.url.path.contains('attachments/')
                ? http.Response.bytes(png, 200)
                : json(fx.supportTicket, status: 201);
          }),
        ));

    test('ordinary requests use config.timeout', () async {
      await expectLater(
          slowClient()
              .createSupportTicket(const SupportTicketCreate(message: 'x')),
          throwsA(isA<VPNBuilderNetworkException>()));
    });

    test('uploads and downloads get the transfer timeout', () async {
      expect(VPNBuilderClient.transferTimeout, const Duration(seconds: 180));
      final client = slowClient();
      await client.createSupportTicket(SupportTicketCreate(
          message: 'x',
          attachments: [
            SupportAttachmentUpload(
                filename: 'a.png', mimeType: 'image/png', bytes: png)
          ]));
      final file = await client.downloadSupportAttachment('MV-7KQ2D', 41);
      expect(file.bytes, png);
    });
  });
}
