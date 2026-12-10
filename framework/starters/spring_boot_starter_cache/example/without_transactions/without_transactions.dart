// The example's beans built without the caches that wait for a
// transaction's commit: lib/resources/application.yml sets
// spring.cache.transaction-aware: false, so the generated application
// (spring_gen/without_transactions/) leaves their auto-configuration out
// and the executable has none of their code.
//
//   dart run example/without_transactions/without_transactions.dart

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

import '../example.dart';
import '../spring_gen/without_transactions/without_transactions.spring.dart';

const _log = SpringLog('example');

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  final books = context.getBean<Books>();
  _log.info('title: ${(await books.find('978-0')).title}'); // title: Dune
  await context.closeAsync();
}
