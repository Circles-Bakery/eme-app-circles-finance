const _server = String.fromEnvironment(
  'SITEROOT',
  defaultValue: 'https://circles.eme.world',
);

/// Server root, e.g. https://circles.eme.world (no trailing slash).
/// On web the app is served by the same server, so default to the page origin;
/// native builds pass `--dart-define=EME_SERVER=https://host`.
String get emeServer => _server;
