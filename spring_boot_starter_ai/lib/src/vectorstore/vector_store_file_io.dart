import 'dart:io';

/// Writes [json] to the file at [path], as UTF-8 (the file created, or
/// replaced); whether the file was there before.
Future<bool> writeVectorStoreFile(String path, String json) async {
  final file = File(path);
  final existed = file.existsSync();
  await file.writeAsString(json, flush: true);
  return existed;
}
