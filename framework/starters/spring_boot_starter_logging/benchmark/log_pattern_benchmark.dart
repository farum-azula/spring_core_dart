// What formatting one record costs, by pattern: Spring Boot's console and
// file patterns, the message alone, the time alone; for a warning of 1 KB,
// a short record with a field, and a message with line breaks and an
// escape code. Each pattern formats the same record 300,000 times, as a
// burst logs records of one millisecond. Not part of the tests; run with
//   dart compile exe benchmark/log_pattern_benchmark.dart -o /tmp/patterns
//   /tmp/patterns
//
// December 2026, Apple M5, AOT, foreground, ns per record, medians of 3
// (before: messages written as they are, the time made for each record):
//
// record   pattern   before   after
// 1KB      console     1215    1125
// 1KB      file         980     856
// 1KB      message       20     401
// 1KB      date         450      19
// short    console     1158     648
// short    file         845     401
// short    message      19      24
// short    date         456      20
// escaped  console        -    1157
// escaped  file           -     858
// escaped  message        -     548
//
// Looking for control characters costs about 0.4 ns a character of the
// message; making the time once a millisecond saves more than that for
// a message of 1 KB.
import 'dart:io';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

void main() {
  final time = DateTime.now();
  final records = {
    '1KB': SpringLogRecord(
      SpringLogLevel.warning,
      'neon.shop.api',
      'rejected request 12345 ${'x' * 1000}',
      time: time,
    ),
    'short': SpringLogRecord(
      SpringLogLevel.info,
      'neon.shop.checkout.PaymentService',
      'payment authorised',
      fields: const {'order': 42},
      time: time,
    ),
    'escaped': SpringLogRecord(
      SpringLogLevel.info,
      'neon.shop.api',
      'rejected request 12345\nfrom ada\x1B[2J ${'x' * 200}',
      time: time,
    ),
  };
  final patterns = {
    'console': LogPattern(LogPattern.defaultConsolePattern),
    'file': LogPattern(LogPattern.defaultFilePattern),
    'message': LogPattern('%m'),
    'date': LogPattern("%d{yyyy-MM-dd'T'HH:mm:ss.SSSXXX}"),
  };
  for (final MapEntry(key: kind, value: record) in records.entries) {
    for (final MapEntry(key: name, value: pattern) in patterns.entries) {
      var length = 0;
      for (var i = 0; i < 20000; i++) {
        length += pattern.formatLine(record).length;
      }
      const n = 300000;
      final watch = Stopwatch()..start();
      for (var i = 0; i < n; i++) {
        length += pattern.formatLine(record).length;
      }
      watch.stop();
      stdout.writeln(
        '${kind.padRight(8)} ${name.padRight(8)} '
        '${(watch.elapsedMicroseconds * 1000 / n).toStringAsFixed(0)} ns'
        '${length > 0 ? '' : ' (nothing formatted)'}',
      );
    }
  }
}
