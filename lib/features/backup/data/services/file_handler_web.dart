import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> downloadFileImpl({
  required String fileName,
  required String content,
}) async {
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';

  try {
    web.document.body?.append(anchor);
    anchor.click();
  } finally {
    anchor.remove();
    // Allow the browser to start reading the Blob before releasing its URL.
    await Future<void>.delayed(const Duration(seconds: 1));
    web.URL.revokeObjectURL(url);
  }
}

Future<String?> pickFileImpl() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json'
    ..style.display = 'none';

  final changed = Completer<void>();
  input.addEventListener(
    'change',
    ((web.Event _) {
      if (!changed.isCompleted) changed.complete();
    }).toJS,
  );

  web.document.body?.append(input);
  input.click();

  try {
    await changed.future;
    final file = input.files?.item(0);
    if (file == null) return null;
    return (await file.text().toDart).toDart;
  } finally {
    input.remove();
  }
}
