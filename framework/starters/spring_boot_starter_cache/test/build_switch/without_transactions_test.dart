// The example's beans built with spring.cache.transaction-aware: false
// (example/without_transactions/), as a @SpringBootTest class: the build
// left the module of the transaction-aware caches out, so the writes of a
// transaction are made at once, the eviction after a failed call too, and
// the property set to true where the build does not read it is reported
// at the start. The generator writes
// spring_gen/build_switch/without_transactions.test.spring.dart.
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../example/example.dart';
import '../spring_gen/build_switch/without_transactions.test.spring.dart';
import '../support/transactions.dart';

@SpringBootTest(
  application: 'example/without_transactions/without_transactions.dart',
  properties: {'spring.cache.transaction-aware': 'true'},
)
class WithoutTransactionsTest {
  static final transactions = Transactions();
  static final records = <SpringLogRecord>[];
  static void Function()? _stopListening;

  @BeforeAll()
  static void listen() => _stopListening = SpringLog.listen(records.add);

  @AfterAll()
  static void stopListening() => _stopListening?.call();

  // What a transaction manager adds, which the module would have taken.
  @ContextInitializer()
  static void addTransactions(ConfigurableApplicationContext context) =>
      context.register(
        BeanModule('transactions', [
          BeanDefinition<TransactionLifecycleRegistry>(
            name: 'transactionLifecycleRegistry',
            create: (_) => transactions,
          ),
        ]),
      );

  // The example's catalog, which fails to remove [_unanswered].
  @TestBean()
  final CatalogApi catalog = _CatalogDown();

  @Autowired()
  late ApplicationContext context;

  @Autowired()
  late Books books;

  @Autowired()
  late CacheManager caches;

  @Test()
  void theBuildHasNoTransactionAwareCaches() {
    expect(
      context.containsBeanDefinition(
        TransactionAwareCachePostProcessor.beanName,
      ),
      isFalse,
    );
    expect(context.getBean<CacheInterceptor>().cachePostProcessors, isEmpty);
  }

  @Test()
  Future<void> theWritesOfATransactionAreMadeAtOnce() async {
    await transactions.run((_) async {
      await books.find('978-1');
      expect(caches.getCache('books')!.get('978-1'), isNotNull);
    });
  }

  @Test()
  Future<void> theEvictionAfterAFailedCallIsMadeAtOnce() async {
    await books.find(_unanswered);
    await transactions.run((_) async {
      await expectLater(books.remove(_unanswered), throwsStateError);
      expect(caches.getCache('books')!.get(_unanswered), isNull);
    });
  }

  @Test()
  void thePropertySetWhereTheBuildDoesNotReadItIsReported() {
    expect(
      [
        for (final record in records)
          if (record.message.contains('no transaction-aware caches'))
            record.level,
      ],
      [SpringLogLevel.warning],
    );
  }
}

// The book the catalog does not answer for (the example's own run, at the
// start, removes another one).
const _unanswered = '978-2';

final class _CatalogDown extends CatalogApi {
  @override
  Future<void> remove(String isbn) async {
    if (isbn == _unanswered) {
      throw StateError('the catalog did not answer');
    }
  }
}

void main() => runSpringTests();
