import 'package:flutter/foundation.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Asks for a file that is kept, with the [validators] of the copy
/// (`If-None-Match`, `If-Modified-Since`): [ask] sends the request with the
/// headers it is given.
///
/// In a browser these headers have a request to another origin approved
/// first (the preflight of CORS, an `OPTIONS`), which a host of static
/// files may refuse while it gives the file to any page. A request that
/// fails there is sent once more without them.
///
/// Internal to the starter.
Future<T> askWithValidators<T>(
  Map<String, String> validators,
  Future<T> Function(Map<String, String> validators) ask, {
  bool preflight = kIsWeb,
}) async {
  if (!preflight || validators.isEmpty) {
    return ask(validators);
  }
  try {
    return await ask(validators);
  } on DataBufferLimitException {
    rethrow;
  } on Exception {
    return ask(const {});
  }
}
