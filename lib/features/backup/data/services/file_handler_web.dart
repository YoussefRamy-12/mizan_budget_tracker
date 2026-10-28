import 'dart:convert';
import 'dart:html' as html;

Future<void> downloadFileImpl({
  required String fileName,
  required String content,
}) async {
  final bytes = utf8.encode(content);
  final blob = html.Blob([bytes], 'application/json');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.Url.revokeObjectUrl(url);
}

Future<String?> pickFileImpl() async {
  final uploadInput = html.FileUploadInputElement()
    ..accept = '.json,application/json';
  uploadInput.click();
  await uploadInput.onChange.first;
  final files = uploadInput.files;
  if (files == null || files.isEmpty) return null;
  final file = files.first;
  final reader = html.FileReader();
  reader.readAsText(file);
  await reader.onLoad.first;
  return reader.result as String?;
}
