// What reading a JSON body costs: its bytes decoded as text in the charset
// of the Content-Type (HttpResponse.decodeBody, UTF-8 here) with malformed
// bytes replaced (allowMalformed: true, as every body was read up to
// 0.11.2) and refused (data, since), and the converter of a RestClient
// that reads them into a map (JsonHttpMessageConverter: the strict
// decoding and the ObjectMapper). Bodies of 1 KB in ASCII, 1 KB with
// characters of two, three and four bytes, and 64 KB.
// Not part of the tests; run with
//   dart compile exe benchmark/body_decode_benchmark.dart -o /tmp/bd && /tmp/bd
//
// December 2026, Apple M5, Dart 3.14, AOT, microseconds per call, the
// median of 5 runs of the program (each the median of 5 rounds), replaced
// / refused:
//   decodeBody, 1 KB ASCII:            0.36 / 0.37
//   decodeBody, 1 KB multi-byte:       1.79 / 1.81
//   decodeBody, 64 KB:                 20.4 / 20.5
//   JsonHttpMessageConverter, 1 KB:    12.8
// The differences are within the spread of the runs: dart:convert's UTF-8
// decoder runs the same loop either way and only acts differently on a
// malformed byte. The converter of a build of 0.11.2, which replaced, took
// 12.5 against 12.7 for this one (the medians of 7 runs taken in turns).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _json = MapType<String, Object?>(ClassType<String>(), DynamicType());

Uint8List _body(String Function(int i) value, int size) {
  final fields = <String, Object?>{};
  for (var i = 0; jsonEncode(fields).length < size; i++) {
    fields['field$i'] = value(i);
  }
  return utf8.encode(jsonEncode(fields));
}

double _perCall(void Function() call, int count) {
  final watch = Stopwatch()..start();
  for (var i = 0; i < count; i++) {
    call();
  }
  return watch.elapsedMicroseconds / count;
}

double _median(List<double> runs) => (runs..sort())[runs.length ~/ 2];

// The medians of 5 rounds of [first] and [second], taken in turns so that
// neither gets the faster moments of the machine.
(double, double) _pair(
  void Function() first,
  void Function() second,
  int count,
) {
  _perCall(first, count ~/ 4);
  _perCall(second, count ~/ 4);
  final firstRuns = <double>[];
  final secondRuns = <double>[];
  for (var round = 0; round < 5; round++) {
    firstRuns.add(_perCall(first, count));
    secondRuns.add(_perCall(second, count));
  }
  return (_median(firstRuns), _median(secondRuns));
}

void main(List<String> args) {
  final count = args.isEmpty ? 200000 : int.parse(args.first);
  const type = 'application/json';
  final bodies = {
    '1 KB ASCII': (_body((i) => 'value number $i', 1024), count),
    '1 KB multi-byte': (
      _body((i) => 'café naïve 5 € ½ → ¾ 🎉 $i', 1024),
      count,
    ),
    '64 KB': (
      _body((i) => 'a longer value, number $i of many', 64 * 1024),
      count ~/ 40,
    ),
  };
  var sink = 0;
  stdout.writeln('microseconds per call, replaced / refused');
  for (final MapEntry(key: name, value: (body, calls)) in bodies.entries) {
    final (replaced, refused) = _pair(
      () => sink += HttpResponse.decodeBody(
        body,
        type,
        allowMalformed: true,
      ).length,
      () => sink += HttpResponse.decodeBody(body, type).length,
      calls,
    );
    stdout.writeln(
      '${'decodeBody, $name:'.padRight(36)}'
      '${replaced.toStringAsFixed(2)} / ${refused.toStringAsFixed(2)}',
    );
  }
  final converter = JsonHttpMessageConverter(ObjectMapper());
  final ascii = bodies['1 KB ASCII']!.$1;
  final read = _median([
    for (var round = 0; round < 5; round++)
      _perCall(
        () => sink += (converter.read(_json, ascii, type)! as Map).length,
        count ~/ 10,
      ),
  ]);
  stdout.writeln(
    '${'JsonHttpMessageConverter, 1 KB:'.padRight(36)}'
    '${read.toStringAsFixed(2)}',
  );
  if (sink == 0) {
    stdout.writeln('nothing decoded');
  }
}
