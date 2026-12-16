import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/http/json_answer.dart';
import 'package:spring_boot_starter_supabase/src/supabase_exception.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// How the starter reads the answers of the project's REST API: the rows,
/// a count, the JSON of a function, and a failure as the data starter's
/// exception. Shared by `PostgrestDataStore` and the stores of the starter
/// that call the REST API themselves (the locks, the sessions, the vector
/// store).
abstract final class PostgrestAnswers {
  /// The total of Content-Range in [response], asked with `count=exact`:
  /// `0-24/3573`, `*/0` for no row, `*/2` for the rows a write changed.
  static int totalOf(HttpResponse response, String table) {
    final range = response.headers[HttpHeaders.contentRangeHeader] ?? '';
    final total = int.tryParse(range.substring(range.indexOf('/') + 1));
    if (total == null) {
      throw DataAccessResourceFailureException(
        'The count of $table did not come back (Content-Range: "$range")',
      );
    }
    return total;
  }

  /// [call], its failure to reach the project as the data starter's
  /// exception (a timeout as a [QueryTimeoutException]).
  static Future<HttpResponse> guard(
    Future<HttpResponse> Function() call,
  ) async {
    try {
      return await call();
    } on SupabaseUnavailableException catch (error) {
      if (error.isTimeout) {
        throw QueryTimeoutException(error.message, cause: error);
      }
      throw DataAccessResourceFailureException(error.message, cause: error);
    }
  }

  // The body of an error as JSON, null when it is not: an error is read
  // leniently, for its message.
  static Object? _decode(HttpResponse response) {
    if (response.bodyBytes.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(response.bodyText);
    } on FormatException {
      return null;
    }
  }

  /// The JSON of a successful answer, null for an empty body. A body that
  /// is not JSON is no answer of PostgREST, never "nothing".
  static Object? answer(HttpResponse response, String what) => jsonAnswer(
    response,
    (answered) => throw _unreadable(response, what, answered),
  );

  /// The rows of a successful answer: PostgREST answers rows as a JSON
  /// array of objects, or one object. Anything else, an empty body
  /// included, is not an answer of it: read as "no row", a find would say
  /// the row is not there, an insert that the row is hidden from its
  /// caller, an update that someone else changed it.
  static List<Map<String, Object?>> rowsOf(
    HttpResponse response,
    String what,
  ) {
    if (response.bodyBytes.isEmpty) {
      throw _unreadable(response, what, 'no body where it gives rows');
    }
    return switch (answer(response, what)) {
      final List<Object?> list => [
        for (final row in list)
          if (row is Map<String, Object?>)
            row
          else
            throw _unreadable(
              response,
              what,
              'an array holding ${jsonKind(row)} where it gives rows',
            ),
      ],
      final Map<String, Object?> row => [row],
      final other => throw _unreadable(
        response,
        what,
        '${jsonKind(other)} where it gives rows',
      ),
    };
  }

  // The failure of a successful answer that cannot be read. The message
  // names what the body is, never what it holds: a body cut short may hold
  // rows, and messages end up in logs.
  static DataRetrievalFailureException _unreadable(
    HttpResponse response,
    String what,
    String answered,
  ) => DataRetrievalFailureException(
    unreadableAnswer(
      what,
      response,
      answered,
      service: 'the REST API',
      server: 'PostgREST',
    ),
  );

  /// The response when it succeeded, else the data starter's exception of
  /// its failure: the database's own SQLSTATE translated as on the SQL path
  /// (`23505` a [DuplicateKeyException] naming the constraint), the
  /// errors of PostgREST by their code and status.
  static HttpResponse checked(HttpResponse response, String what) {
    if (response.isSuccess) {
      return response;
    }
    final status = response.statusCode.value;
    final body = switch (_decode(response)) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    final code = switch (body['code']) {
      final String text when text.isNotEmpty => text,
      _ => null,
    };
    final said = [
      for (final key in const ['message', 'details', 'hint'])
        if (body[key] case final String text when text.isNotEmpty) text,
    ].join('; ');
    final message =
        '$what: ${said.isEmpty ? 'the REST API answered $status' : said}'
        '${code == null ? '' : ' [$code]'}';
    if (code != null && RegExp(r'^[0-9A-Z]{5}$').hasMatch(code)) {
      // The database's own code: the same exception as on the SQL path.
      throw const PostgresDialect().translate(
        SqlError(message, sqlState: code),
      );
    }
    throw switch ((code, status)) {
      // The token: expired, not accepted, no role.
      ('PGRST301' || 'PGRST302' || 'PGRST303', _) ||
      (_, 401 || 403) => PermissionDeniedDataAccessException(message),
      // A write that would change more rows than its max-affected.
      ('PGRST124', _) => IncorrectUpdateSemanticsDataAccessException(message),
      // A table, a column or a function the API does not know.
      ('PGRST200' || 'PGRST202' || 'PGRST204' || 'PGRST205', _) ||
      (_, 404) => InvalidDataAccessResourceUsageException(message),
      (_, 409) => DataIntegrityViolationException(message),
      (_, >= 500) => DataAccessResourceFailureException(message),
      // The request itself: a filter, an order or a body it cannot read.
      _ => InvalidDataAccessApiUsageException(message),
    };
  }

  /// A row or the arguments of a function as JSON.
  static Object? json(Object? value) => switch (value) {
    null || num() || bool() || String() => value,
    final DateTime time => time.toUtc().toIso8601String(),
    final Enum value => value.name,
    final BigInt number => '$number',
    final Duration duration => '${duration.inMicroseconds} microseconds',
    final Uint8List bytes =>
      '\\x${[for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join()}',
    final Map<Object?, Object?> map => {
      for (final entry in map.entries) '${entry.key}': json(entry.value),
    },
    final Iterable<Object?> list => [for (final item in list) json(item)],
    _ => '$value',
  };
}
