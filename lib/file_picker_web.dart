/// Web implementation of the file helpers using dart:html.
///
/// Imported through the conditional export in `file_picker.dart`; never
/// imported directly (dart:html does not exist on the VM).
library;

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'file_picker_stub.dart';

export 'file_picker_stub.dart';

/// Opens the browser file picker. Returns null when the user cancels.
///
/// Throws [PickFileException] when the browser could not read the selected
/// file, so callers can tell "user cancelled" (null) apart from a failure.
Future<PickedFile?> pickFile({String accept = ''}) async {
  final input = html.FileUploadInputElement()
    ..multiple = false;
  if (accept.isNotEmpty) input.accept = accept;

  final completer = Completer<PickedFile?>();
  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      completer.complete(null);
      return;
    }
    final f = files.first;
    final reader = html.FileReader();
    reader.onLoad.listen((_) {
      // dart:html's FileReader.result wraps a readAsArrayBuffer result in
      // a Uint8List (it only hands back a raw ByteBuffer for other read
      // modes), so the old `result is ByteBuffer` check never matched and
      // the pick silently looked like a user cancel. Accept both shapes.
      final result = reader.result;
      final List<int>? bytes;
      if (result is Uint8List) {
        bytes = result;
      } else if (result is ByteBuffer) {
        bytes = result.asUint8List();
      } else {
        bytes = null;
      }
      if (bytes == null) {
        completer.completeError(
            PickFileException('FileReader returned no data'));
        return;
      }
      completer.complete(PickedFile(f.name, bytes));
    });
    reader.onError.listen((_) => completer
        .completeError(PickFileException('Could not read the file')));
    reader.onAbort.listen((_) => completer
        .completeError(PickFileException('Reading the file was aborted')));
    reader.readAsArrayBuffer(f);
  });
  input.click();
  return completer.future;
}

/// Raised when the browser file picker found a file but could not read it.
class PickFileException implements Exception {
  final String message;
  const PickFileException(this.message);

  @override
  String toString() => message;
}

/// Triggers a browser download of [bytes] as [filename].
void downloadBytes(String filename, List<int> bytes) {
  final blob = html.Blob([Uint8List.fromList(bytes)]);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  // Revoke on the next tick so the download has started.
  Future.microtask(() => html.Url.revokeObjectUrl(url));
}