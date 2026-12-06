// Internal helpers: header values, Retry-After, Content-Disposition, UUIDs.

import 'dart:math';

final _singleQuotes = RegExp('[‘’‛′]');
final _doubleQuotes = RegExp('[“”″]');
final _dashes = RegExp('[–—−]');
final _spaces = RegExp('[  -​\t\r\n]');
final _nonAscii = RegExp(r'[^\x20-\x7E]');
final _runsOfSpaces = RegExp(r'\s+');

/// HTTP header values must be printable ASCII; device names often are not
/// ("Ada’s Pixel"). Maps common typography to ASCII, drops the rest, cuts to
/// [maxLength] and falls back to [fallback] when nothing is left.
String asciiHeaderValue(String? value, int maxLength, String fallback) {
  var mapped = (value ?? '')
      .replaceAll(_singleQuotes, "'")
      .replaceAll(_doubleQuotes, '"')
      .replaceAll(_dashes, '-')
      .replaceAll('…', '...')
      .replaceAll(_spaces, ' ')
      .replaceAll(_nonAscii, '')
      .replaceAll(_runsOfSpaces, ' ')
      .trim();
  if (mapped.length > maxLength) mapped = mapped.substring(0, maxLength).trim();
  return mapped.isEmpty ? fallback : mapped;
}

const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};
final _httpDate = RegExp(
    r'^(?:[A-Za-z]+,\s*)?(\d{1,2})[\s-](\w{3})[\s-](\d{2,4})\s+(\d{2}):(\d{2}):(\d{2})\s*GMT$',
    caseSensitive: false);

/// Parses `Retry-After`: delay seconds or an HTTP date. `null` when absent
/// or unreadable; never negative.
Duration? parseRetryAfter(String? header, {DateTime? now}) {
  final value = header?.trim();
  if (value == null || value.isEmpty) return null;
  final seconds = int.tryParse(value);
  if (seconds != null) return Duration(seconds: max(0, seconds));
  final m = _httpDate.firstMatch(value);
  final month = m == null ? null : _months[m.group(2)!.toLowerCase()];
  if (m == null || month == null) return null;
  var year = int.parse(m.group(3)!);
  if (year < 100) year += year < 70 ? 2000 : 1900;
  final date = DateTime.utc(year, month, int.parse(m.group(1)!),
      int.parse(m.group(4)!), int.parse(m.group(5)!), int.parse(m.group(6)!));
  final delta = date.difference((now ?? DateTime.now()).toUtc());
  // Round up to whole seconds, like the other SDKs.
  final wait = (delta.inMilliseconds + 999) ~/ 1000;
  return Duration(seconds: max(0, wait));
}

final _filenameStar = RegExp(r"""filename\*\s*=\s*([\w-]*)'[^']*'([^;]+)""",
    caseSensitive: false);
final _filename =
    RegExp(r'''filename\s*=\s*(?:"([^"]*)"|([^;]+))''', caseSensitive: false);

/// The file name of a `Content-Disposition` header (`filename*` preferred).
String? fileNameOf(String? contentDisposition) {
  if (contentDisposition == null) return null;
  final star = _filenameStar.firstMatch(contentDisposition);
  if (star != null) {
    try {
      final name = Uri.decodeComponent(star.group(2)!.trim());
      if (name.isNotEmpty) return name;
    } on ArgumentError {
      // Fall through to the plain filename.
    }
  }
  final plain = _filename.firstMatch(contentDisposition);
  final name = (plain?.group(1) ?? plain?.group(2))?.trim();
  return name == null || name.isEmpty ? null : name;
}

/// A random (version 4) UUID in lower case.
String randomUuid([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Serialises async critical sections (token read-compare-write).
class Mutex {
  Future<void> _last = Future.value();

  /// Runs [action] after every earlier [run] has finished.
  Future<T> run<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
