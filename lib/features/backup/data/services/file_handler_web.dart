import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../domain/services/backup_parser.dart';

Future<void> downloadFileImpl({
  required String fileName,
  required String content,
}) =>
    _downloadTextFile(
      fileName: fileName,
      content: content,
      mimeType: 'application/json;charset=utf-8',
    );

Future<void> downloadCsvFileImpl({
  required String fileName,
  required String content,
}) =>
    _downloadTextFile(
      fileName: fileName,
      content: content,
      mimeType: 'text/csv;charset=utf-8',
    );

Future<void> _downloadTextFile({
  required String fileName,
  required String content,
  required String mimeType,
}) async {
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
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
    await Future<void>.delayed(const Duration(seconds: 1));
    web.URL.revokeObjectURL(url);
  }
}

Future<String?> pickFileImpl() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json'
    ..style.display = 'none';

  final completed = Completer<void>();
  void finish() {
    if (!completed.isCompleted) completed.complete();
  }

  final changeListener = ((web.Event _) => finish()).toJS;
  final cancelListener = ((web.Event _) => finish()).toJS;
  final focusListener = ((web.Event _) {
    Future<void>.delayed(const Duration(milliseconds: 300), finish);
  }).toJS;

  input.addEventListener('change', changeListener);
  input.addEventListener('cancel', cancelListener);
  web.window.addEventListener('focus', focusListener);

  try {
    web.document.body?.append(input);
    input.click();
    await completed.future;
    final file = input.files?.item(0);
    if (file == null) return null;
    if (file.size > BackupParser.maximumFileSizeBytes) {
      throw const FormatException(
        'Backup file is too large. Maximum supported size is 10 MB.',
      );
    }
    return (await file.text().toDart).toDart;
  } finally {
    input.removeEventListener('change', changeListener);
    input.removeEventListener('cancel', cancelListener);
    web.window.removeEventListener('focus', focusListener);
    input.remove();
  }
}
