import 'dart:io';

/// Writes [text] to the file at [path] as UTF-8: the file created or
/// replaced, or [text] added at its end with [append].
Future<void> writeDocumentFile(
  String path,
  String text, {
  required bool append,
}) => File(path).writeAsString(
  text,
  mode: append ? FileMode.append : FileMode.write,
  flush: true,
);
