// The beans of blocs_test.dart in a @SpringBootTest class, the declarative
// form of springBootTest: the generator writes its runner into
// spring_gen/blocs_class.test.spring.dart (runSpringTests). A file without
// testWidgets sets up Flutter's binding itself before the tests run.
import 'package:bloc_showcase/src/blocs/counter_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'spring_gen/blocs_class.test.spring.dart';

@SpringBootTest()
@DirtiesContext() // a fresh cubit for every test
class CounterCubitTest {
  @Autowired()
  late CounterCubit counter;

  @Test()
  void incrementCountsUp() {
    counter.increment();
    expect(counter.state, 1);
  }

  @Test()
  void everyTestStartsAtZero() {
    expect(counter.state, 0);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  runSpringTests();
}
