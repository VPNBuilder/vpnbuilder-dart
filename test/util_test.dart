import 'package:test/test.dart';
import 'package:vpnbuilder/src/http_util.dart';

void main() {
  group('asciiHeaderValue', () {
    test('maps typography to ASCII', () {
      expect(asciiHeaderValue('Ada’s “Pixel” – 9…', 100, 'x'),
          'Ada\'s "Pixel" - 9...');
      expect(asciiHeaderValue('Ada  Pixel\n9', 100, 'x'), 'Ada Pixel 9');
    });

    test('drops other characters and falls back when empty', () {
      expect(asciiHeaderValue('Café 📱', 100, 'x'), 'Caf');
      expect(asciiHeaderValue('小米', 100, 'Android device'), 'Android device');
      expect(asciiHeaderValue(null, 100, 'fallback'), 'fallback');
    });

    test('cuts to the maximum length', () {
      expect(asciiHeaderValue('a' * 300, 100, 'x'), hasLength(100));
      expect(asciiHeaderValue('ab cd', 3, 'x'), 'ab');
    });
  });

  group('parseRetryAfter', () {
    final now = DateTime.utc(2026, 12, 6, 12);

    test('delay seconds', () {
      expect(parseRetryAfter('42'), const Duration(seconds: 42));
      expect(parseRetryAfter(' 0 '), Duration.zero);
      expect(parseRetryAfter('-5'), Duration.zero);
    });

    test('HTTP dates', () {
      expect(parseRetryAfter('Sun, 06 Dec 2026 12:01:30 GMT', now: now),
          const Duration(seconds: 90));
      expect(parseRetryAfter('Sunday, 06-Dec-26 12:00:10 GMT', now: now),
          const Duration(seconds: 10));
      expect(parseRetryAfter('Sun, 06 Dec 2026 11:00:00 GMT', now: now),
          Duration.zero);
    });

    test('absent or unreadable', () {
      expect(parseRetryAfter(null), isNull);
      expect(parseRetryAfter(''), isNull);
      expect(parseRetryAfter('soon'), isNull);
    });
  });

  group('fileNameOf', () {
    test('quoted, bare and RFC 5987 names', () {
      expect(fileNameOf('attachment; filename="acme-frankfurt.ovpn"'),
          'acme-frankfurt.ovpn');
      expect(fileNameOf('attachment; filename=a.ovpn'), 'a.ovpn');
      expect(
          fileNameOf(
              "attachment; filename=\"a.png\"; filename*=UTF-8''sk%C3%A4rm%201.png"),
          'skärm 1.png');
      expect(fileNameOf('attachment'), isNull);
      expect(fileNameOf(null), isNull);
    });
  });

  test('randomUuid is a version 4 UUID', () {
    final ids = {for (var i = 0; i < 100; i++) randomUuid()};
    expect(ids, hasLength(100));
    for (final id in ids) {
      expect(
          id,
          matches(RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    }
  });

  test('Mutex runs critical sections one at a time', () async {
    final mutex = Mutex();
    final log = <String>[];
    Future<void> section(String name) => mutex.run(() async {
          log.add('$name start');
          await Future<void>.delayed(const Duration(milliseconds: 5));
          log.add('$name end');
        });
    await Future.wait([section('a'), section('b')]);
    expect(log, ['a start', 'a end', 'b start', 'b end']);
  });
}
