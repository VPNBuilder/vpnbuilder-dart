// Facts about the runtime. `dart:io` is only imported where it exists, so the
// package also compiles for the web.
export 'environment_stub.dart'
    if (dart.library.io) 'environment_io.dart'
    if (dart.library.js_interop) 'environment_web.dart';
