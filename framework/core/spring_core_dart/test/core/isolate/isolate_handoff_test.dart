// What a pool hands the isolates it starts: values contributed by name,
// collected in the starting isolate, sent with the start message and
// received in the new isolate before its application starts.
@TestOn('vm')
library;

import 'dart:isolate';

import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

void main() {
  tearDown(() {
    IsolateHandoff.withdraw('test.port');
    IsolateHandoff.withdraw('test.count');
    IsolateHandoff.withdraw('test.none');
    IsolateHandoff.withdraw('test.failing');
    IsolateHandoff.receive(const {});
  });

  test('collect() asks each contribution now and leaves out nulls and '
      'contributions that throw', () {
    var count = 0;
    IsolateHandoff.contribute('test.count', () => ++count);
    IsolateHandoff.contribute('test.none', () => null);
    IsolateHandoff.contribute('test.failing', () => throw StateError('closed'));
    expect(IsolateHandoff.collect(), {'test.count': 1});
    expect(IsolateHandoff.collect(), {'test.count': 2});
  });

  test('a second contribution under a name replaces the first; withdraw() '
      'stops it', () {
    IsolateHandoff.contribute('test.count', () => 1);
    IsolateHandoff.contribute('test.count', () => 2);
    expect(IsolateHandoff.collect(), {'test.count': 2});
    IsolateHandoff.withdraw('test.count');
    expect(IsolateHandoff.collect(), isEmpty);
  });

  test('nothing is received in an isolate no pool started', () {
    expect(IsolateHandoff.received('test.port'), isNull);
  });

  test('a new isolate receives what the first collected, a SendPort '
      'included, and answers through it', () async {
    final answers = ReceivePort();
    addTearDown(answers.close);
    IsolateHandoff.contribute('test.port', () => answers.sendPort);
    final values = IsolateHandoff.collect();
    await Isolate.spawn(_poolIsolate, values);
    expect(await answers.first, 'joined');
  });

  test('receive() keeps a copy: changing the map afterwards changes '
      'nothing', () {
    final values = <String, Object?>{'test.count': 1};
    IsolateHandoff.receive(values);
    values['test.count'] = 2;
    expect(IsolateHandoff.received('test.count'), 1);
  });
}

void _poolIsolate(Map<String, Object?> values) {
  IsolateHandoff.receive(values);
  (IsolateHandoff.received('test.port')! as SendPort).send('joined');
}
