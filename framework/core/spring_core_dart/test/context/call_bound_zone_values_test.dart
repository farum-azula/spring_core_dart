// CallBoundZoneValues: a task that SimpleAsyncTaskExecutor runs later
// does not see the registered zone values of the call that handed it over
// (the data starter's transaction), as a task on another thread in Spring
// does not see its thread-locals; the other zone values follow it.
import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

final Object _callBound = CallBoundZoneValues.register(Object());
final Object _other = Object();

void main() {
  test('a task of SimpleAsyncTaskExecutor runs without the registered zone '
      'values, with the others', () async {
    final executor = SimpleAsyncTaskExecutor();
    final seen = <Object?>[];
    runZoned(
      () => executor.execute(() {
        seen
          ..add(Zone.current[_callBound])
          ..add(Zone.current[_other]);
      }),
      zoneValues: {_callBound: 'transaction', _other: 'deadline'},
    );
    await executor.whenIdle;
    expect(seen, [null, 'deadline']);
  });

  test('runDetached clears them for what the body starts, not after', () {
    runZoned(() {
      CallBoundZoneValues.runDetached(() {
        expect(Zone.current[_callBound], isNull);
      });
      expect(Zone.current[_callBound], 'transaction');
    }, zoneValues: {_callBound: 'transaction'});
  });

  test('SyncTaskExecutor runs the task in the call, which sees them', () {
    Object? seen;
    runZoned(
      () => const SyncTaskExecutor().execute(
        () => seen = Zone.current[_callBound],
      ),
      zoneValues: {_callBound: 'transaction'},
    );
    expect(seen, 'transaction');
  });
}
