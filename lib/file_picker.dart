/// Conditional export: browser file picker/download on web, no-op stubs
/// everywhere else.
///
/// Usage: `import 'file_picker.dart';` then call [pickFile] / [downloadBytes].
export 'file_picker_stub.dart'
    if (dart.library.html) 'file_picker_web.dart';
