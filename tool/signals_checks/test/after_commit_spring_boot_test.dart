// A @Signal written from the afterCommit of a transaction, as a
// @SpringBootTest class: the transaction's outcome is decided by then, its
// registry reports no transaction, so the write is told at once, after
// what the transaction itself wrote. The generator writes
// spring_gen/after_commit_spring_boot.test.spring.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:signals_core/signals_core.dart' as signals;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show
        Autowired,
        BeforeEach,
        DynamicPropertyRegistry,
        DynamicPropertySource,
        SpringBootTest,
        Test;

import 'spring_gen/after_commit_spring_boot.test.spring.dart';
import 'support.dart';

@SpringBootTest(application: 'lib/main.dart')
class AfterCommitSpringBootTest {
  @DynamicPropertySource()
  static void database(DynamicPropertyRegistry registry) {
    final directory = Directory.systemTemp.createTempSync('signals_checks');
    registry.add(
      'spring.datasource.url',
      () => 'jdbc:sqlite:file:${directory.path}/after_commit.db',
    );
  }

  @Autowired()
  late Ledger ledger;

  @BeforeEach()
  Future<void> startFromZero() async {
    await ledger.setUp();
    ledger
      ..balance = 0
      ..other = 0;
    await told();
    trace.clear();
  }

  List<T> _follow<T>(T Function() read) {
    final seen = <T>[];
    addTearDown(signals.effect(() => seen.add(read())));
    return seen;
  }

  @Test()
  Future<void> aSignalWrittenInAfterCommitWhenTheBodyWroteNoneIsTold() async {
    final seen = _follow(() => ledger.balance);
    await ledger.assignAfterCommit(7, false);
    await told();
    expect(ledger.balance, 7);
    expect(seen, [0, 7]);
  }

  @Test()
  Future<void> aSignalWrittenInAfterCommitIsToldAfterTheTransaction() async {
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
  }
}

void main() => runSpringTests();
