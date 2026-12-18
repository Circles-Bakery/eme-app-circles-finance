import 'package:flutter/foundation.dart';

const _server = String.fromEnvironment('EME_SERVER');

/// Server root, e.g. https://circles.eme.world (no trailing slash).
/// On web the app is served by the same server, so default to the page origin;
/// native builds pass `--dart-define=EME_SERVER=https://host`.
String get emeServer => _server.isNotEmpty
    ? _server
    : (kIsWeb ? Uri.base.origin : 'http://localhost:8080');
