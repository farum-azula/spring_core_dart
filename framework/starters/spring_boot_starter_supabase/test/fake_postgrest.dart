// A PostgREST in memory, as an HttpTransport: tables with their keys and
// foreign keys, the filters, logical trees, orders, windows and Prefer
// headers the starter's stores send, database functions written in Dart,
// row-level security without policies (only the service role reads and
// writes), and PostgREST's errors (409 naming the constraint, 404 for an
// unknown table or function, 406 for a schema it does not serve). Every
// request is recorded, whatever it asked for, so a test can check that a
// store called nothing else.
//
// It answers at most [FakePostgrest.maxRows] rows, as a project's "Max
// rows" does, without saying so: a store that does not page loses rows.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

/// The type of a column, as PostgREST reads and writes it in JSON.
enum FakeType { text, integer, float, boolean, timestamptz, jsonb, vector }

/// A column of a [FakeTable].
final class FakeColumn {
  /// A column [name] of [type]; [defaultValue] when an insert leaves it
  /// out; [nullable] whether it takes null.
  const FakeColumn(
    this.name,
    this.type, {
    this.nullable = false,
    this.defaultValue,
  });

  /// The column's name.
  final String name;

  /// Its type.
  final FakeType type;

  /// Whether it takes null.
  final bool nullable;

  /// Its value when an insert leaves it out.
  final Object? Function()? defaultValue;
}

/// A foreign key of a [FakeTable]: [columns] refer to [refColumns] of
/// [table], the rows deleted with theirs ([cascade]).
final class FakeForeignKey {
  /// The key [name].
  const FakeForeignKey(
    this.name,
    this.columns,
    this.table,
    this.refColumns, {
    this.cascade = true,
  });

  /// The constraint's name.
  final String name;

  /// The columns of the referring table.
  final List<String> columns;

  /// The referred table.
  final String table;

  /// Its columns.
  final List<String> refColumns;

  /// Whether a delete of the referred row deletes the referring ones.
  final bool cascade;
}

/// A table: its columns, its primary key and unique constraints (by
/// name), its foreign keys and its rows.
final class FakeTable {
  /// The table [name].
  FakeTable(
    this.name,
    List<FakeColumn> columns, {
    required this.primaryKey,
    String? primaryKeyName,
    this.unique = const {},
    this.foreignKeys = const [],
  }) : columns = {for (final column in columns) column.name: column},
       primaryKeyName = primaryKeyName ?? '${name}_pkey';

  /// Its name.
  final String name;

  /// Its columns by name.
  final Map<String, FakeColumn> columns;

  /// The columns of its primary key.
  final List<String> primaryKey;

  /// The name of the primary key's constraint.
  final String primaryKeyName;

  /// Its unique constraints, by name.
  final Map<String, List<String>> unique;

  /// Its foreign keys.
  final List<FakeForeignKey> foreignKeys;

  /// Its rows, in the order they were inserted.
  List<Map<String, Object?>> rows = [];

  Map<String, List<String>> get _constraints => {
    primaryKeyName: primaryKey,
    ...unique,
  };
}

/// A database function: the JSON body of the call, and the rows (or a
/// value) it gives.
typedef FakeFunction = Object? Function(Object? body, FakePostgrest db);

/// PostgREST over [tables] and [functions], in memory.
final class FakePostgrest implements HttpTransport {
  /// A database with [tables] and [functions], answering at most
  /// [maxRows] rows; [schemas] are the schemas it serves.
  FakePostgrest({
    List<FakeTable> tables = const [],
    Map<String, FakeFunction> functions = const {},
    this.functionColumns = const {},
    this.maxRows = 1000,
    this.schemas = const ['public'],
    this.serviceRoleKey = 'service-key',
  }) : tables = {for (final table in tables) table.name: table},
       functions = {...functions};

  /// The tables, by name.
  final Map<String, FakeTable> tables;

  /// The functions, by name.
  final Map<String, FakeFunction> functions;

  /// The types of the columns of a function's rows, for its filters.
  final Map<String, Map<String, FakeType>> functionColumns;

  /// The most rows of one answer.
  final int maxRows;

  /// The schemas served.
  final List<String> schemas;

  /// The key of the service role: the only caller that reads and writes
  /// the tables (row-level security without a policy).
  final String serviceRoleKey;

  final _requests = <FakeRequest>[];

  /// Every request so far, in order.
  List<FakeRequest> get requests => List.unmodifiable(_requests);

  /// The clock of the database.
  DateTime Function() clock = () => DateTime.now().toUtc();

  /// Called before a write is made, with the table and the rows: a test
  /// changes the database in between (another writer's commit).
  void Function(String table, List<Map<String, Object?>> rows)? beforeInsert;

  /// The table [name].
  FakeTable table(String name) =>
      tables[name] ?? (throw StateError('No table $name'));

  @override
  Future<HttpResponse> send(HttpRequest request) async {
    final body =
        request.body ??
        (request.streamingBody == null
            ? null
            : await request.streamingBody!.toBytes());
    final recorded = FakeRequest(
      request.method,
      request.url,
      request.headers,
      body == null ? null : utf8.decode(body),
    );
    _requests.add(recorded);
    try {
      return _answer(recorded, request);
    } on _Failure catch (failure) {
      return _json(
        failure.status,
        {
          'code': failure.code,
          'details': failure.details,
          'hint': null,
          'message': failure.message,
        },
        request,
      );
    }
  }

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    final response = await send(request);
    return StreamedHttpResponse(
      response.statusCode.value,
      headers: response.headers,
      body: Stream.value(response.bodyBytes),
      request: request,
    );
  }

  @override
  void close() {}

  HttpResponse _answer(FakeRequest call, HttpRequest request) {
    final path = call.url.path;
    if (!path.startsWith('/rest/v1/')) {
      throw _Failure(404, 'FAKE404', 'Only the REST API is served: $path');
    }
    for (final header in ['Accept-Profile', 'Content-Profile']) {
      if (call.headers[header] case final schema?
          when !schemas.contains(schema)) {
        throw _Failure(
          406,
          'PGRST106',
          'Invalid schema: $schema',
          'Only the following schemas are exposed: ${schemas.join(', ')}',
        );
      }
    }
    final serviceRole =
        call.headers['apikey'] == serviceRoleKey &&
        call.headers['Authorization'] == 'Bearer $serviceRoleKey';
    final name = Uri.decodeComponent(path.substring('/rest/v1/'.length));
    if (name.startsWith('rpc/')) {
      return _call(name.substring(4), call, request, serviceRole);
    }
    final table =
        tables[name] ??
        (throw _Failure(
          404,
          'PGRST205',
          "Could not find the table 'public.$name' in the schema cache",
        ));
    if (!serviceRole) {
      // Row-level security without a policy, and no grant to anon or
      // authenticated.
      throw _Failure(
        401,
        '42501',
        'permission denied for table ${table.name}',
      );
    }
    final query = call.query;
    return switch (call.method) {
      HttpMethod.get || HttpMethod.head => _read(table, query, call, request),
      HttpMethod.post => _insert(table, query, call, request),
      HttpMethod.patch => _update(table, query, call, request),
      HttpMethod.delete => _delete(table, query, call, request),
      _ => throw _Failure(405, 'PGRST117', 'Unsupported HTTP method'),
    };
  }

  HttpResponse _call(
    String name,
    FakeRequest call,
    HttpRequest request,
    bool serviceRole,
  ) {
    final function =
        functions[name] ??
        (throw _Failure(
          404,
          'PGRST202',
          'Could not find the function public.$name in the schema cache',
        ));
    if (!serviceRole) {
      throw _Failure(401, '42501', 'permission denied for function $name');
    }
    if (call.method != HttpMethod.post) {
      throw _Failure(405, 'PGRST101', 'Only POST calls this function');
    }
    final result = function(
      call.body == null ? null : jsonDecode(call.body!),
      this,
    );
    if (result is! List<Map<String, Object?>>) {
      return _json(200, result, request);
    }
    final types = functionColumns[name] ?? const {};
    var rows = _filtered(result, call.query, (column) => types[column]);
    rows = _windowed(rows, call.query, types);
    return _json(200, _selected(rows, call.query), request);
  }

  HttpResponse _read(
    FakeTable table,
    List<MapEntry<String, String>> query,
    FakeRequest call,
    HttpRequest request,
  ) {
    final matched = _filtered(table.rows, query, (c) => table.columns[c]?.type);
    final types = {
      for (final column in table.columns.values) column.name: column.type,
    };
    final window = _windowed(matched, query, types);
    final headers = <String, String>{};
    if (call.prefers('count=exact')) {
      final offset = _int(query, 'offset') ?? 0;
      headers[HttpHeaders.contentRangeHeader] = window.isEmpty
          ? '*/${matched.length}'
          : '$offset-${offset + window.length - 1}/${matched.length}';
    }
    return _json(
      200,
      [for (final row in _selected(window, query)) _out(table, row)],
      request,
      headers: headers,
    );
  }

  HttpResponse _insert(
    FakeTable table,
    List<MapEntry<String, String>> query,
    FakeRequest call,
    HttpRequest request,
  ) {
    final body = jsonDecode(call.body ?? 'null');
    final given = switch (body) {
      final Map<String, Object?> row => [row],
      final List<Object?> rows => [
        for (final row in rows) row! as Map<String, Object?>,
      ],
      _ => throw _Failure(400, 'PGRST102', 'Empty or invalid json'),
    };
    beforeInsert?.call(table.name, given);
    final ignore = call.prefers('resolution=ignore-duplicates');
    final merge = call.prefers('resolution=merge-duplicates');
    final target = switch (_value(query, 'on_conflict')) {
      final columns? => columns.split(','),
      null => table.primaryKey,
    };
    // All or none: the rows go into a copy, kept when every one fits.
    final rows = [
      for (final row in table.rows) {...row},
    ];
    final written = <Map<String, Object?>>[];
    for (final input in given) {
      final row = _complete(table, input);
      final same = rows
          .where((r) => target.every((c) => _same(r[c], row[c])))
          .firstOrNull;
      if (same != null && (ignore || merge)) {
        if (merge) {
          same.addAll({
            for (final key in input.keys) key: row[key],
          });
          _checkUnique(table, rows, same);
          written.add(same);
        }
        continue;
      }
      _checkUnique(table, rows, row);
      _checkReferences(table, row);
      rows.add(row);
      written.add(row);
    }
    table.rows = rows;
    return _written(table, written, call, request, 201);
  }

  HttpResponse _update(
    FakeTable table,
    List<MapEntry<String, String>> query,
    FakeRequest call,
    HttpRequest request,
  ) {
    final change = jsonDecode(call.body ?? 'null');
    if (change is! Map<String, Object?>) {
      throw _Failure(400, 'PGRST102', 'Empty or invalid json');
    }
    final matched = _filtered(
      table.rows,
      query,
      (c) => table.columns[c]?.type,
    ).toSet();
    final rows = [
      for (final row in table.rows)
        {...row, if (matched.contains(row)) ..._typed(table, change)},
    ];
    final written = <Map<String, Object?>>[];
    for (final (i, row) in rows.indexed) {
      if (matched.contains(table.rows[i])) {
        _checkUnique(table, [...rows]..removeAt(i), row);
        written.add(row);
      }
    }
    table.rows = rows;
    return _written(table, written, call, request, 200);
  }

  HttpResponse _delete(
    FakeTable table,
    List<MapEntry<String, String>> query,
    FakeRequest call,
    HttpRequest request,
  ) {
    if (query.every((entry) => _windowKeys.contains(entry.key))) {
      // Supabase's safeupdate: a delete names its rows.
      throw _Failure(400, '21000', 'DELETE requires a WHERE clause');
    }
    final matched = _filtered(
      table.rows,
      query,
      (c) => table.columns[c]?.type,
    ).toSet();
    table.rows = [
      for (final row in table.rows)
        if (!matched.contains(row)) row,
    ];
    _cascade(table, matched);
    return _written(table, matched.toList(), call, request, 200);
  }

  void _cascade(FakeTable table, Set<Map<String, Object?>> deleted) {
    for (final other in tables.values) {
      for (final key in other.foreignKeys) {
        if (key.table != table.name || !key.cascade) {
          continue;
        }
        final gone = {
          for (final row in other.rows)
            if (deleted.any(
              (d) => [
                for (final (i, column) in key.columns.indexed)
                  _same(row[column], d[key.refColumns[i]]),
              ].every((same) => same),
            ))
              row,
        };
        other.rows = [
          for (final row in other.rows)
            if (!gone.contains(row)) row,
        ];
        _cascade(other, gone);
      }
    }
  }

  HttpResponse _written(
    FakeTable table,
    List<Map<String, Object?>> rows,
    FakeRequest call,
    HttpRequest request,
    int status,
  ) {
    final headers = <String, String>{};
    if (call.prefers('count=exact')) {
      headers[HttpHeaders.contentRangeHeader] = '*/${rows.length}';
    }
    if (call.prefers('return=representation')) {
      return _json(
        status,
        [for (final row in rows) _out(table, row)],
        request,
        headers: headers,
      );
    }
    return HttpResponse(
      status == 201 ? 201 : 204,
      headers: HttpHeaders(headers),
      request: request,
    );
  }

  Map<String, Object?> _complete(
    FakeTable table,
    Map<String, Object?> input,
  ) {
    for (final key in input.keys) {
      if (!table.columns.containsKey(key)) {
        throw _Failure(
          400,
          'PGRST204',
          "Could not find the '$key' column of '${table.name}' in the "
              'schema cache',
        );
      }
    }
    final row = <String, Object?>{};
    for (final column in table.columns.values) {
      final value = input.containsKey(column.name)
          ? _in(column, input[column.name])
          : column.defaultValue?.call();
      if (value == null && !column.nullable) {
        throw _Failure(
          400,
          '23502',
          'null value in column "${column.name}" of relation '
              '"${table.name}" violates not-null constraint',
        );
      }
      row[column.name] = value;
    }
    return row;
  }

  Map<String, Object?> _typed(FakeTable table, Map<String, Object?> change) => {
    for (final MapEntry(:key, :value) in change.entries)
      key: _in(
        table.columns[key] ??
            (throw _Failure(400, 'PGRST204', "No column '$key'")),
        value,
      ),
  };

  // A value of [column] as the database keeps it.
  static Object? _in(FakeColumn column, Object? value) {
    if (value == null) {
      return null;
    }
    return switch (column.type) {
      FakeType.timestamptz => switch (DateTime.tryParse('$value')) {
        final time? => time.toUtc(),
        null => throw _Failure(
          400,
          '22007',
          'invalid input syntax for type timestamp with time zone: "$value"',
        ),
      },
      FakeType.vector => _vector('$value'),
      FakeType.integer => switch (value) {
        final int number => number,
        _ => int.parse('$value'),
      },
      FakeType.float => (value as num).toDouble(),
      _ => value,
    };
  }

  static Float32List _vector(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith('[') || !trimmed.endsWith(']')) {
      throw _Failure(400, '22P02', 'invalid input syntax for type vector');
    }
    return Float32List.fromList([
      for (final part in trimmed.substring(1, trimmed.length - 1).split(','))
        double.parse(part.trim()),
    ]);
  }

  // A row as PostgREST writes it in JSON.
  static Map<String, Object?> _out(FakeTable table, Map<String, Object?> row) =>
      {
        for (final MapEntry(:key, :value) in row.entries)
          key: switch (value) {
            final DateTime time => _timestamp(time),
            final Float32List vector => '[${vector.join(',')}]',
            _ => value,
          },
      };

  // As PostgreSQL writes a timestamptz in UTC: `2026-02-01T00:00:00+00:00`,
  // with the fraction only when there is one.
  static String _timestamp(DateTime time) {
    final text = time.toUtc().toIso8601String();
    final withoutZone = text.substring(0, text.length - 1);
    final trimmed = withoutZone.contains('.')
        ? withoutZone.replaceFirst(RegExp(r'\.?0+$'), '')
        : withoutZone;
    return '$trimmed+00:00';
  }

  void _checkUnique(
    FakeTable table,
    List<Map<String, Object?>> rows,
    Map<String, Object?> row,
  ) {
    for (final MapEntry(key: name, value: columns)
        in table._constraints.entries) {
      for (final other in rows) {
        if (identical(other, row)) {
          continue;
        }
        if (columns.every((c) => _same(other[c], row[c]))) {
          throw _Failure(
            409,
            '23505',
            'duplicate key value violates unique constraint "$name"',
            'Key (${columns.join(', ')})=(${_values(columns, row)}) '
                'already exists.',
          );
        }
      }
    }
  }

  /// The values of [columns] in [row], as PostgreSQL lists them.
  static String _values(List<String> columns, Map<String, Object?> row) =>
      columns.map((c) => row[c]).join(', ');

  void _checkReferences(FakeTable table, Map<String, Object?> row) {
    for (final key in table.foreignKeys) {
      final referred = this.table(key.table);
      final found = referred.rows.any(
        (r) => [
          for (final (i, column) in key.columns.indexed)
            _same(r[key.refColumns[i]], row[column]),
        ].every((same) => same),
      );
      if (!found) {
        throw _Failure(
          409,
          '23503',
          'insert or update on table "${table.name}" violates foreign key '
              'constraint "${key.name}"',
          'Key (${key.columns.join(', ')})=(${_values(key.columns, row)}) '
              'is not present in table "${key.table}".',
        );
      }
    }
  }

  static bool _same(Object? a, Object? b) => switch ((a, b)) {
    (final DateTime x, final DateTime y) => x.isAtSameMomentAs(y),
    (final num x, final num y) => x == y,
    _ => a == b,
  };

  // ------------------------------------------------------------- filters

  static const _windowKeys = {
    'select',
    'order',
    'limit',
    'offset',
    'on_conflict',
    'columns',
  };

  List<Map<String, Object?>> _filtered(
    List<Map<String, Object?>> rows,
    List<MapEntry<String, String>> query,
    FakeType? Function(String column) types,
  ) {
    final conditions = <_Condition>[
      for (final MapEntry(:key, :value) in query)
        if (!_windowKeys.contains(key)) _parseParameter(key, value),
    ];
    return [
      for (final row in rows)
        if (conditions.every((c) => c.holds(row, types) ?? false)) row,
    ];
  }

  List<Map<String, Object?>> _windowed(
    List<Map<String, Object?>> rows,
    List<MapEntry<String, String>> query,
    Map<String, FakeType> types,
  ) {
    var sorted = rows;
    if (_value(query, 'order') case final order?) {
      final keys = [
        for (final part in order.split(','))
          if (part.trim().isNotEmpty) part.trim().split('.'),
      ];
      sorted = [...rows]
        ..sort((a, b) {
          for (final key in keys) {
            final column = key.first;
            final descending = key.contains('desc');
            final byKey = _compareSorted(
              a[column],
              b[column],
              descending: descending,
              nullsFirst:
                  key.contains('nullsfirst') ||
                  (descending && !key.contains('nullslast')),
            );
            if (byKey != 0) {
              return byKey;
            }
          }
          return 0;
        });
    }
    final offset = _int(query, 'offset') ?? 0;
    final limit = math.min(_int(query, 'limit') ?? maxRows, maxRows);
    return sorted.skip(offset).take(limit).toList();
  }

  static int _compareSorted(
    Object? a,
    Object? b, {
    required bool descending,
    required bool nullsFirst,
  }) {
    if (a == null || b == null) {
      if (a == b) {
        return 0;
      }
      return (a == null) == nullsFirst ? -1 : 1;
    }
    final order = _compare(a, b);
    return descending ? -order : order;
  }

  static int _compare(Object a, Object b) => switch ((a, b)) {
    (final num x, final num y) => x.compareTo(y),
    (final DateTime x, final DateTime y) => x.compareTo(y),
    (final bool x, final bool y) => x == y ? 0 : (x ? 1 : -1),
    _ => '$a'.compareTo('$b'),
  };

  List<Map<String, Object?>> _selected(
    List<Map<String, Object?>> rows,
    List<MapEntry<String, String>> query,
  ) {
    final select = _value(query, 'select');
    if (select == null || select == '*') {
      return rows;
    }
    final columns = select.split(',').map((c) => c.trim()).toList();
    return [
      for (final row in rows) {for (final c in columns) c: row[c]},
    ];
  }

  static String? _value(List<MapEntry<String, String>> query, String key) =>
      query.where((e) => e.key == key).map((e) => e.value).lastOrNull;

  static int? _int(List<MapEntry<String, String>> query, String key) =>
      switch (_value(query, key)) {
        null => null,
        final text => int.parse(text),
      };

  HttpResponse _json(
    int status,
    Object? body,
    HttpRequest request, {
    Map<String, String> headers = const {},
  }) => HttpResponse(
    status,
    headers: HttpHeaders({
      HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      ...headers,
    }),
    body: utf8.encode(jsonEncode(body)),
    request: request,
  );

  // `column=op.value`, or `and=(...)` / `or=(...)` (with `not.` before).
  static _Condition _parseParameter(String key, String value) {
    final logic = RegExp(r'^(not\.)?(and|or)$').firstMatch(key);
    if (logic != null) {
      final parser = _TreeParser(value);
      final children = parser.list();
      parser.end();
      return _Logic(logic[2]!, children, negated: logic[1] != null);
    }
    return _Comparison.parse(_Field.parse(key), value);
  }
}

/// A request as the fake read it.
final class FakeRequest {
  /// The request.
  FakeRequest(this.method, this.url, this.headers, this.body);

  /// Its method.
  final HttpMethod method;

  /// Its address.
  final Uri url;

  /// Its headers.
  final HttpHeaders headers;

  /// Its body, as text.
  final String? body;

  /// The query parameters in order, decoded.
  List<MapEntry<String, String>> get query => [
    for (final part in url.query.split('&'))
      if (part.isNotEmpty)
        MapEntry(
          Uri.decodeQueryComponent(part.split('=').first),
          Uri.decodeQueryComponent(part.split('=').skip(1).join('=')),
        ),
  ];

  /// The query parameters in order, decoded, as `name=value`.
  List<String> get parameters => [
    for (final MapEntry(:key, :value) in query) '$key=$value',
  ];

  /// The path below `/rest/v1`.
  String get resource => url.path.replaceFirst('/rest/v1/', '');

  /// Whether `Prefer` holds [preference].
  bool prefers(String preference) => (headers['Prefer'] ?? '')
      .split(',')
      .map((p) => p.trim())
      .contains(preference);

  @override
  String toString() => '${method.value} $url';
}

final class _Failure implements Exception {
  _Failure(this.status, this.code, this.message, [this.details]);

  final int status;
  final String code;
  final String message;
  final String? details;
}

sealed class _Condition {
  const _Condition();

  // Three values, as SQL: null when unknown.
  bool? holds(Map<String, Object?> row, FakeType? Function(String) types);
}

final class _Logic extends _Condition {
  const _Logic(this.operator, this.children, {required this.negated});

  final String operator;
  final List<_Condition> children;
  final bool negated;

  @override
  bool? holds(Map<String, Object?> row, FakeType? Function(String) types) {
    final values = [for (final child in children) child.holds(row, types)];
    final bool? result;
    if (operator == 'and') {
      result = values.contains(false)
          ? false
          : (values.contains(null) ? null : true);
    } else {
      result = values.contains(true)
          ? true
          : (values.contains(null) ? null : false);
    }
    return negated ? (result == null ? null : !result) : result;
  }
}

// A column, or a JSON path in one: `metadata->>genre`, `metadata->year`,
// `metadata->>"author.name"`.
final class _Field {
  const _Field(this.column, this.key, {required this.text});

  final String column;
  final String? key;
  final bool text;

  static _Field parse(String field) {
    final arrow = field.indexOf('->');
    if (arrow < 0) {
      return _Field(field, null, text: false);
    }
    final text = field.startsWith('->>', arrow);
    var key = field.substring(arrow + (text ? 3 : 2));
    if (key.startsWith('"') && key.endsWith('"') && key.length >= 2) {
      key = key.substring(1, key.length - 1);
    }
    return _Field(field.substring(0, arrow), key, text: text);
  }
}

final class _Comparison extends _Condition {
  const _Comparison(this.field, this.operator, this.value, {this.negated});

  final _Field field;
  final String operator;
  final String value;
  final bool? negated;

  static _Comparison parse(_Field field, String text) {
    var rest = text;
    var negated = false;
    if (rest.startsWith('not.')) {
      negated = true;
      rest = rest.substring(4);
    }
    final dot = rest.indexOf('.');
    if (dot < 0) {
      throw _Failure(400, 'PGRST100', '"failed to parse filter ($text)"');
    }
    return _Comparison(
      field,
      rest.substring(0, dot),
      rest.substring(dot + 1),
      negated: negated,
    );
  }

  @override
  bool? holds(Map<String, Object?> row, FakeType? Function(String) types) {
    final result = _holds(row, types);
    return negated == true ? (result == null ? null : !result) : result;
  }

  bool? _holds(Map<String, Object?> row, FakeType? Function(String) types) {
    if (!row.containsKey(field.column)) {
      throw _Failure(400, '42703', 'column ${field.column} does not exist');
    }
    final raw = row[field.column];
    final Object? actual;
    final FakeType type;
    if (field.key case final key?) {
      final json = raw is Map ? raw[key] : null;
      final present = raw is Map && raw.containsKey(key);
      if (field.text) {
        actual = json == null
            ? null
            : (json is String ? json : jsonEncode(json));
        type = FakeType.text;
      } else {
        actual = present ? _JsonValue(json) : null;
        type = FakeType.jsonb;
      }
    } else {
      actual = raw;
      type = types(field.column) ?? FakeType.text;
    }
    if (operator == 'is') {
      return switch (value) {
        'null' => actual == null,
        'true' => actual == true,
        'false' => actual == false,
        _ => throw _Failure(400, 'PGRST100', 'is.$value'),
      };
    }
    if (actual == null) {
      return null;
    }
    if (operator == 'in') {
      final items = _TreeParser(value).values();
      final results = [
        for (final item in items) _equal(actual, item, type),
      ];
      return results.contains(true)
          ? true
          : (results.contains(null) ? null : false);
    }
    if (operator == 'cs') {
      final wanted = jsonDecode(value);
      return _contains(actual is _JsonValue ? actual.value : actual, wanted);
    }
    final order = _order(actual, value, type);
    return switch (operator) {
      'eq' => order == 0,
      'neq' => order != 0,
      'gt' => order > 0,
      'gte' => order >= 0,
      'lt' => order < 0,
      'lte' => order <= 0,
      _ => throw _Failure(400, 'PGRST100', 'unknown operator $operator'),
    };
  }

  static bool? _equal(Object actual, String literal, FakeType type) =>
      _order(actual, literal, type) == 0;

  // The order of a value of the database and a literal of the filter, as
  // PostgreSQL compares them for the column's type; jsonb across kinds:
  // null < string < number < boolean < array < object.
  static int _order(Object actual, String literal, FakeType type) {
    switch (type) {
      case FakeType.jsonb:
        final Object? parsed;
        try {
          parsed = jsonDecode(literal);
        } on FormatException {
          throw _Failure(
            400,
            '22P02',
            'invalid input syntax for type json',
            'Token "$literal" is invalid.',
          );
        }
        final value = actual is _JsonValue ? actual.value : actual;
        final kinds = _jsonKind(value).compareTo(_jsonKind(parsed));
        if (kinds != 0) {
          return kinds;
        }
        return switch ((value, parsed)) {
          (final num a, final num b) => a.compareTo(b),
          (final String a, final String b) => a.compareTo(b),
          (final bool a, final bool b) => a == b ? 0 : (a ? 1 : -1),
          (null, null) => 0,
          _ => jsonEncode(value) == jsonEncode(parsed) ? 0 : 1,
        };
      case FakeType.integer || FakeType.float:
        return (actual as num).compareTo(num.parse(literal));
      case FakeType.timestamptz:
        return (actual as DateTime).compareTo(DateTime.parse(literal).toUtc());
      case FakeType.boolean:
        final b = literal == 'true';
        return actual == b ? 0 : ((actual as bool) ? 1 : -1);
      case FakeType.text || FakeType.vector:
        return '$actual'.compareTo(literal);
    }
  }

  static int _jsonKind(Object? value) => switch (value) {
    null => 0,
    String() => 1,
    num() => 2,
    bool() => 3,
    List<Object?>() => 4,
    _ => 5,
  };

  static bool _contains(Object? actual, Object? wanted) {
    if (wanted is Map) {
      return actual is Map &&
          wanted.entries.every(
            (e) =>
                actual.containsKey(e.key) && _contains(actual[e.key], e.value),
          );
    }
    if (wanted is List) {
      return actual is List &&
          wanted.every((w) => actual.any((a) => _contains(a, w)));
    }
    return actual == wanted;
  }
}

// A JSON value that is there (JSON null included), for `->`.
final class _JsonValue {
  const _JsonValue(this.value);

  final Object? value;
}

// PostgREST's logical trees and lists: `(a.eq.1,or(b.gt."x,y",c.is.null))`,
// values quoted with `"`, `\` escaping within quotes.
final class _TreeParser {
  _TreeParser(this.text);

  final String text;
  int _at = 0;

  Never _fail(String what) => throw _Failure(
    400,
    'PGRST100',
    '"failed to parse logic tree ($text)" at $_at: $what',
  );

  void end() {
    if (_at != text.length) {
      _fail('unexpected text');
    }
  }

  List<_Condition> list() {
    _expect('(');
    final items = <_Condition>[_item()];
    while (_peek == ',') {
      _at++;
      items.add(_item());
    }
    _expect(')');
    return items;
  }

  List<String> values() {
    _expect('(');
    final items = <String>[];
    if (_peek != ')') {
      items.add(_valueUntil(const {',', ')'}));
      while (_peek == ',') {
        _at++;
        items.add(_valueUntil(const {',', ')'}));
      }
    }
    _expect(')');
    end();
    return items;
  }

  String? get _peek => _at < text.length ? text[_at] : null;

  void _expect(String char) {
    if (_peek != char) {
      _fail('expected $char');
    }
    _at++;
  }

  _Condition _item() {
    final logic = RegExp(r'(not\.)?(and|or)\(').matchAsPrefix(text, _at);
    if (logic != null) {
      _at = logic.end - 1;
      final children = list();
      return _Logic(logic[2]!, children, negated: logic[1] != null);
    }
    // field.[not.]op.value
    final field = _fieldName();
    _expect('.');
    var negated = false;
    if (text.startsWith('not.', _at)) {
      negated = true;
      _at += 4;
    }
    final operator = RegExp('[a-z]+').matchAsPrefix(text, _at);
    if (operator == null) {
      _fail('expected an operator');
    }
    _at = operator.end;
    _expect('.');
    final String value;
    if (operator[0] == 'in') {
      final start = _at;
      var depth = 0;
      var quoted = false;
      while (_at < text.length) {
        final c = text[_at];
        if (quoted) {
          if (c == r'\') {
            _at++;
          } else if (c == '"') {
            quoted = false;
          }
        } else if (c == '"') {
          quoted = true;
        } else if (c == '(') {
          depth++;
        } else if (c == ')') {
          depth--;
          if (depth == 0) {
            _at++;
            break;
          }
        }
        _at++;
      }
      value = text.substring(start, _at);
    } else {
      value = _valueUntil(const {',', ')'});
    }
    return _Comparison(
      _Field.parse(field),
      operator[0]!,
      value,
      negated: negated,
    );
  }

  String _fieldName() {
    final buffer = StringBuffer();
    while (_at < text.length) {
      final c = text[_at];
      if (c == '"') {
        buffer.write(c);
        _at++;
        while (_at < text.length && text[_at] != '"') {
          buffer.write(text[_at++]);
        }
        _expect('"');
        buffer.write('"');
        continue;
      }
      if (c == '.' || c == ',' || c == '(' || c == ')') {
        break;
      }
      buffer.write(c);
      _at++;
    }
    return '$buffer';
  }

  String _valueUntil(Set<String> stops) {
    if (_peek == '"') {
      _at++;
      final buffer = StringBuffer();
      while (_at < text.length && text[_at] != '"') {
        if (text[_at] == r'\' && _at + 1 < text.length) {
          _at++;
        }
        buffer.write(text[_at++]);
      }
      _expect('"');
      return '$buffer';
    }
    final start = _at;
    while (_at < text.length && !stops.contains(text[_at])) {
      if (text[_at] == '(' || text[_at] == '"') {
        _fail('a reserved character in an unquoted value');
      }
      _at++;
    }
    return text.substring(start, _at);
  }
}
