// Lenient JSON readers for the hand-written `fromJson` factories. Unknown
// keys are ignored; a missing or mistyped required value throws a
// FormatException naming the key (the client turns it into
// VPNBuilderInvalidResponseException).

/// A decoded JSON object.
typedef JsonMap = Map<String, dynamic>;

Never _bad(String key, String expected, Object? value) => throw FormatException(
    '"$key": expected $expected, got ${value == null ? 'null' : value.runtimeType}');

/// Casts a decoded JSON value to an object.
JsonMap asObject(Object? value, [String key = 'value']) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  _bad(key, 'an object', value);
}

/// A required object.
JsonMap readObject(JsonMap json, String key) => asObject(json[key], key);

/// An optional object.
JsonMap? readObjectOrNull(JsonMap json, String key) =>
    json[key] == null ? null : asObject(json[key], key);

/// A required integer (`1.0` is accepted).
int readInt(JsonMap json, String key) =>
    readIntOrNull(json, key) ?? _bad(key, 'an integer', null);

/// An optional integer.
int? readIntOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value == null || value is int) return value as int?;
  if (value is num && value == value.truncateToDouble()) return value.toInt();
  _bad(key, 'an integer', value);
}

/// An optional number.
double? readDoubleOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is num) return value.toDouble();
  _bad(key, 'a number', value);
}

/// A required string.
String readString(JsonMap json, String key) =>
    readStringOrNull(json, key) ?? _bad(key, 'a string', null);

/// An optional string.
String? readStringOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  _bad(key, 'a string', value);
}

/// A boolean; [fallback] when absent (required when [fallback] is null).
bool readBool(JsonMap json, String key, {bool? fallback}) {
  final value = json[key];
  if (value is bool) return value;
  if (value == null && fallback != null) return fallback;
  _bad(key, 'a boolean', value);
}

/// A required ISO 8601 timestamp.
DateTime readDate(JsonMap json, String key) =>
    readDateOrNull(json, key) ?? _bad(key, 'a date-time', null);

/// An optional ISO 8601 timestamp.
DateTime? readDateOrNull(JsonMap json, String key) {
  final value = readStringOrNull(json, key);
  if (value == null) return null;
  final date = DateTime.tryParse(value);
  if (date == null) throw FormatException('"$key": invalid date-time', value);
  return date.toUtc();
}

/// A list of objects; an absent list is empty unless [required].
List<T> readList<T>(
  JsonMap json,
  String key,
  T Function(JsonMap item) parse, {
  bool required = false,
}) {
  final value = json[key];
  if (value == null && !required) return <T>[];
  if (value is! List) _bad(key, 'an array', value);
  return List<T>.unmodifiable(value.map((item) => parse(asObject(item, key))));
}

/// A list of strings; an absent list is empty.
List<String> readStringList(JsonMap json, String key) {
  final value = json[key];
  if (value == null) return const [];
  if (value is! List) _bad(key, 'an array', value);
  return List<String>.unmodifiable(value.map((item) {
    if (item is String) return item;
    _bad(key, 'strings', item);
  }));
}

/// An optional list of strings (null stays null).
List<String>? readStringListOrNull(JsonMap json, String key) =>
    json[key] == null ? null : readStringList(json, key);

/// Formats a timestamp for `toJson`.
String? formatDate(DateTime? date) => date?.toUtc().toIso8601String();
