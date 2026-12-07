/// Writes [text] to the file at [path] ([append]ed to it); this platform
/// has no files.
Future<void> writeDocumentFile(
  String path,
  String text, {
  required bool append,
}) => throw UnsupportedError('Writing documents to a file needs dart:io');
