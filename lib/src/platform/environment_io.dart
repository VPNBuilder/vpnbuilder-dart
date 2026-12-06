import 'dart:io' as io;

/// `Platform.operatingSystem`, or `null` where `dart:io` is unavailable.
String? get operatingSystem => io.Platform.operatingSystem;

/// `Platform.operatingSystemVersion`, or `null` where `dart:io` is unavailable.
String? get operatingSystemVersion => io.Platform.operatingSystemVersion;

/// True in a browser, where `User-Agent` is a forbidden request header.
bool get isWeb => false;
