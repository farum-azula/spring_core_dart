/// Writes [json] to the file at [path]; this platform has no files.
Future<bool> writeVectorStoreFile(String path, String json) =>
    throw UnsupportedError(
      'Saving a vector store to a file needs dart:io; on the web, keep the '
      'JSON of contentAsJson() where the application keeps its data',
    );
