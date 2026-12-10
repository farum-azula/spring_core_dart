// A @Signal written from the afterCommit of a transaction, in the
// application started by springBootTest: the transaction's outcome is
// decided by then, its registry reports no transaction, so the write is
// told at once, after what the transaction itself wrote.
// after_commit_spring_boot_test.dart checks the same as a @SpringBootTest
// class.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:signals_checks/spring_gen/main.spring.dart';
import 'package:signals_core/signals_core.dart' as signals;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show springBootTest;

import 'support.dart';

List<T> _follow<T>(T Function() read) {
  final seen = <T>[];
  addTearDown(signals.effect(() => seen.add(read())));
  return seen;
}

void main() {
  final directory = Directory.systemTemp.createTempSync('signals_checks');
  final app = springBootTest(
    springApplication,
    properties: {
      'spring.datasource.url':
          'jdbc:sqlite:file:${directory.path}/after_commit.db',
    },
  );
  late Ledger ledger;

  setUp(() async {
    ledger = app.getBean<Ledger>();
    await ledger.setUp();
    ledger
      ..balance = 0
      ..other = 0;
    await told();
    trace.clear();
  });

  test('a signal written in afterCommit, when the body wrote none, is '
      'told', () async {
    final seen = _follow(() => ledger.balance);
    await ledger.assignAfterCommit(7, false);
    await told();
    expect(ledger.balance, 7);
    expect(seen, [0, 7]);
  });

  test('a signal written in afterCommit is told after what the transaction '
      'wrote, though its synchronization was registered first', () async {
    final seen = _follow(() => '${ledger.balance}/${ledger.other}');
    await ledger.assignAfterCommit(8, true);
    await told();
    expect(seen, ['0/0', '0/8', '8/8']);
    // The application's @Effect hears the transaction's write before the
    // afterCommit runs, then the afterCommit's own at once.
    expect(trace, [
      'body assign other=8',
      'body end',
      '@Effect saw balance=0 other=8',
      'afterCommit assign balance=8',
      '@Effect saw balance=8 other=8',
    ]);
  });
}
