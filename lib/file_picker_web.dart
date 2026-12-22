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
      final result = reader.result;
      if (result is ByteBuffer) {
        completer
            .complete(PickedFile(f.name, result.asUint8List()));
      } else {
        completer.complete(null);
      }
    });
    reader.onError.listen((_) => completer.complete(null));
    reader.readAsArrayBuffer(f);
  });
  input.click();
  return completer.future;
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
