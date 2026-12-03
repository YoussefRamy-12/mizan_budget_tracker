Future<void> downloadFileImpl({
  required String fileName,
  required String content,
}) async {
  throw UnsupportedError('File download is only supported on web');
}

Future<void> downloadCsvFileImpl({
  required String fileName,
  required String content,
}) async {
  throw UnsupportedError('File download is only supported on web');
}

Future<String?> pickFileImpl() async {
  throw UnsupportedError('File picker is only supported on web');
}
