import 'dart:async';
import 'dart:io';

/// One benchmark: runs its operation [count] times.
typedef Batch = FutureOr<void> Function(int count);

final Map<String, Batch> _benchmarks = {};

/// Adds the benchmark [name] to those [runBenchmarks] times.
void benchmark(String name, Batch batch) => _benchmarks[name] = batch;

/// Times every benchmark whose name contains the first of [arguments]
/// (none: all of them): the best of seven runs of about 0.2 seconds each,
/// in nanoseconds for one operation.
Future<void> runBenchmarks(List<String> arguments) async {
  final filter = arguments.firstOrNull ?? '';
  for (final MapEntry(key: name, value: batch) in _benchmarks.entries) {
    if (!name.contains(filter)) {
      continue;
    }
    final count = await _countFor(batch);
    var best = double.infinity;
    for (var run = 0; run < 7; run++) {
      final watch = Stopwatch()..start();
      await batch(count);
      final nanoseconds = watch.elapsedMicroseconds * 1000 / count;
      if (nanoseconds < best) {
        best = nanoseconds;
      }
    }
    stdout.writeln(
      '${name.padRight(58)} ${best.toStringAsFixed(1).padLeft(9)} ns',
    );
  }
}

// How many operations take about 0.2 seconds, once the code is warm.
Future<int> _countFor(Batch batch) async {
  await batch(20000);
  for (var count = 20000; ; count *= 2) {
    final watch = Stopwatch()..start();
    await batch(count);
    if (watch.elapsedMicroseconds > 200000) {
      return count;
    }
  }
}
