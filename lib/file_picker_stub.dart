/// VM / non-web implementation of the file helpers (no-op).
///
/// The app is web-only; this stub exists so unit tests and analysis can
/// compile the code paths that import `file_picker.dart`.
library;

class PickedFile {
  final String name;
  final List<int> bytes;
  const PickedFile(this.name, this.bytes);
}

/// Always returns null on the VM (no browser file picker).
Future<PickedFile?> pickFile({String accept = ''}) async => null;

/// No-op on the VM.
void downloadBytes(String filename, List<int> bytes) {}
