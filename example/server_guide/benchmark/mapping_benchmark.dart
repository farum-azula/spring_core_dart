// What a generated mapper costs beside the same mapping written by hand
// (test/mapping_benchmark/): a post of seven properties (an enum by name,
// a nested author through a used mapper, a list into a set, a default for
// a missing summary), a list of 100 posts, and a call through the
// ConversionService the mapper's methods join. Not part of the tests; run
// with
//   dart run benchmark/mapping_benchmark.dart
//   dart compile exe benchmark/mapping_benchmark.dart -o /tmp/mb && /tmp/mb
//
// December 2026, Apple M5 (a loaded machine), nanoseconds per call, AOT /
// JIT, generated (by hand): a post 31 / 48-60 (46 / 54-62), 100 posts
// 3,800 / 5,000-5,600 (5,060 / 5,830-6,100); through the ConversionService
// 70 / 93-96. The generated set literal beats the hand-written `toSet()`;
// the service adds one lookup of the converter by the pair of types.
import 'dart:io';

import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../test/mapping_benchmark/benchmark_mappers.dart';

// Nanoseconds per call of [body], over [calls] calls.
double _measure(void Function() body, {int calls = 2000000}) {
  for (var i = 0; i < calls ~/ 10; i++) {
    body();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < calls; i++) {
    body();
  }
  return watch.elapsedMicroseconds * 1000 / calls;
}

void main() {
  final context = AnnotationConfigApplicationContext([
    benchmarkMappers,
  ], environment: StandardEnvironment(systemEnvironment: {}))..refresh();
  final mapper = context.getBean<PostMapper>();
  final conversions = context.getBean<ConversionService>();
  final posts = [
    for (var i = 0; i < 100; i++)
      Post(
        i,
        'Post $i',
        i.isEven ? 'About $i' : null,
        Visibility.values[i % 3],
        Author('Ada', 'ada@example.com'),
        ['news', 'notes', 'news'],
        i * 3,
      ),
  ];
  final post = posts[1];
  var sink = 0;
  final results = {
    'a post, generated': _measure(() => sink += mapper.toView(post).likes),
    'a post, by hand': _measure(() => sink += postByHand(post).likes),
    '100 posts, generated': _measure(
      () => sink += mapper.toViews(posts).length,
      calls: 20000,
    ),
    '100 posts, by hand': _measure(
      () => sink += postsByHand(posts).length,
      calls: 20000,
    ),
    'a post, through the ConversionService': _measure(
      () => sink += conversions.convert<PostView>(post).likes,
    ),
  };
  for (final MapEntry(:key, :value) in results.entries) {
    stdout.writeln('$key: ${value.toStringAsFixed(1)} ns');
  }
  stdout.writeln('(sink $sink)');
  context.close();
}
