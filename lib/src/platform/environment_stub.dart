/// `Platform.operatingSystem`, or `null` where `dart:io` is unavailable.
String? get operatingSystem => null;

/// `Platform.operatingSystemVersion`, or `null` where `dart:io` is unavailable.
String? get operatingSystemVersion => null;

/// True in a browser, where `User-Agent` is a forbidden request header.
bool get isWeb => false;
