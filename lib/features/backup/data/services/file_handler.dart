import 'file_handler_stub.dart'
    if (dart.library.js_interop) 'file_handler_web.dart';

abstract final class FileHandler {
  static Future<void> downloadJson({
    required String fileName,
    required String content,
  }) =>
      downloadFileImpl(fileName: fileName, content: content);

  static Future<void> downloadCsv({
    required String fileName,
    required String content,
  }) =>
      downloadCsvFileImpl(fileName: fileName, content: content);

  static Future<String?> pickJsonFile() => pickFileImpl();
}
