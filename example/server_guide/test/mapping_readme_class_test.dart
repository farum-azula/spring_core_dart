// The mapper example of spring_core_dart's README in a @SpringBootTest
// class: the application of test/mapping_readme/readme_application.dart
// (the bookstore and the README's mapper), whose service injects the
// ConversionService with no conversionService bean of the application.
// The generator writes spring_gen/mapping_readme_class.test.spring.dart.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'mapping_readme/app/readme_mapper.dart';
import 'spring_gen/mapping_readme_class.test.spring.dart';

@SpringBootTest(application: 'test/mapping_readme/readme_application.dart')
class MappingReadmeClassTest {
  @Autowired()
  late Notes notes;

  @Autowired()
  late ConversionService conversions;

  @Test()
  void theServiceMapsWithTheInjectedMapper() {
    expect(notes.view(Note('Plans', body: 'Sea')).summary, 'Sea');
    expect(notes.view(Note('Plans')).summary, 'Plans (no body)');
  }

  @Test()
  void theServiceConvertsWithTheInjectedConversionService() {
    final view = notes.converted(Note('Trips'));
    expect((view.title, view.summary), ('Trips', 'Trips (no body)'));
    expect(notes.conversions, same(conversions));
  }
}

void main() => runSpringTests();
