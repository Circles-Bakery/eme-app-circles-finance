/// Conditional export: localStorage-backed token store on web, in-memory
/// stub elsewhere (keeps VM tests compiling).
///
/// Usage: `import 'token_store.dart';` then call [loadLoyverseToken] /
/// [saveLoyverseToken].
export 'token_store_stub.dart'
    if (dart.library.html) 'token_store_web.dart';
