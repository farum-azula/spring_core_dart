import 'dart:convert';

import 'package:spring_web_dart/spring_web_dart.dart';

/// The JSON of a successful answer of a Supabase service, read strictly:
/// UTF-8 and JSON, or [unreadable] with what the body is. An empty body is
/// `null`; what that means is the caller's.
///
/// A body that cannot be read is no answer of the service (a page that
/// answered in its place, a proxy's, a body cut short), never "nothing":
/// read as nothing, a find says the row is not there and a listing that
/// the folder is empty.
Object? jsonAnswer(
  HttpResponse response,
  Never Function(String answered) unreadable,
) {
  final bytes = response.bodyBytes;
  if (bytes.isEmpty) {
    return null;
  }
  try {
    return jsonDecode(utf8.decode(bytes));
  } on FormatException {
    unreadable('a body that is not JSON (${bodyKind(response)})');
  }
}

/// What the body of [response] is, never what it holds: a body cut short
/// may hold personal data, and messages end up in logs.
String bodyKind(HttpResponse response) =>
    '${response.headers.contentType ?? 'no Content-Type'}, '
    '${response.bodyBytes.length} bytes';

/// The kind of [json], for a message.
String jsonKind(Object? json) => switch (json) {
  null => 'null',
  bool() => 'true or false',
  num() => 'a number',
  String() => 'a string',
  List() => 'an array',
  _ => 'an object',
};

/// The message of a successful answer that is no answer of [server]: what
/// was asked ([what]), who answered ([service]) and with what
/// ([answered]).
String unreadableAnswer(
  String what,
  HttpResponse response,
  String answered, {
  required String service,
  required String server,
}) =>
    '$what: $service answered ${response.statusCode.value} with $answered, '
    'which is no answer of $server: a page that answered in its place (is '
    "spring.supabase.url the project's URL? a proxy between?) or a body cut "
    'short';
