// A cache key that reads a name of an EvaluationContextExtension bean, as
// a @SpringBootTest class: the example's application with the shelf of
// test/support/tenant_shelf.dart registered. The generator writes
// spring_gen/declarative/extension_keys.test.spring.dart.
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/declarative/extension_keys.test.spring.dart';
import '../support/tenant_shelf.dart';

@SpringBootTest(application: 'example/example.dart')
class ExtensionKeysTest {
  @ContextInitializer()
  static void addShelf(ConfigurableApplicationContext context) =>
      context.register(shelfModule);

  @Autowired()
  late Shelf shelf;

  @Autowired()
  late Directory directory;

  @Autowired()
  late CacheManager caches;

  @Test()
  void aKeyReadsTheNameOfAnExtensionBean() {
    shelf
      ..find('1')
      ..find('1');
    expect(shelf.loads, 1);
    expect(caches.getCache('books')!.get('acme:1')?.value, 'book 1');
  }

  @Test()
  void theBeanTheExtensionNeedsIsAdvised() {
    shelf
      ..find('2')
      ..find('3');
    expect(directory.lookups, 1);
  }
}

void main() => runSpringTests();
