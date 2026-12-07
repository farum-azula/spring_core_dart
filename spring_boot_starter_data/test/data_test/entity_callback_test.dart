// A @DataTest class that includes an entity callback of the application: the
// slice brings what the callbacks need (the module's EntityCallbackTypes
// bean), so the callback runs on the repository's saves. The generator
// writes spring_gen/data_test/entity_callback.test.spring.dart.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/data_test/entity_callback.test.spring.dart';
import 'app/data_test_app.dart';

@DataTest(
  application: 'test/data_test/app/data_test_app.dart',
  include: [TitleTrimmer],
)
class EntityCallbackTest {
  @Autowired()
  late BookRepository books;

  @Autowired()
  late ApplicationContext context;

  @Test()
  Future<void> runsTheIncludedCallbackOnSave() async {
    final saved = await books.save(Book(title: '  Dune  ', year: 1965));

    expect(saved.title, 'Dune');
    expect(await books.findByTitle('Dune'), hasLength(1));
  }

  @Test()
  void keepsTheCallbackAndLeavesOutTheService() {
    expect(context.containsBean('titleTrimmer'), isTrue);
    expect(context.containsBean('bookService'), isFalse);
  }
}

void main() => runSpringTests();
