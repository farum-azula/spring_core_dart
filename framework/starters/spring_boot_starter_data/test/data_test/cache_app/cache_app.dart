// An application whose cached methods run in transactions: the cache
// starter holds what they write inside a transaction until its commit
// (spring.cache.transaction-aware, on by default), and writes at once from
// the transaction's afterCommit (cache_app.spring.dart, from
// `dart run build_runner build`).
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../../spring_gen/data_test/cache_app/cache_app.spring.dart';
import '../../transaction/support/recording_transaction_manager.dart';

/// The transaction manager, which records what it is asked.
@Configuration()
class Managers {
  @Bean()
  RecordingTransactionManager transactionManager() =>
      RecordingTransactionManager();
}

/// The stock of a shelf, cached; each computation gives a new number.
@Service()
class Shelves {
  Shelves(this.manager);

  final RecordingTransactionManager manager;
  int calls = 0;

  @Cacheable('shelves')
  @Transactional()
  Future<int> count(String isbn) async {
    calls++;
    manager.events.add('count $isbn');
    return 40 + calls;
  }

  @CachePut('shelves')
  @Transactional()
  Future<int> recount(String isbn) async {
    calls++;
    manager.events.add('recount $isbn');
    return 40 + calls;
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  context.close();
}
