// The mapper example of spring_core_dart's README, started with
// springBootTest(...) on its own scan root (test/mapping_readme/app/): the
// service injects the ConversionService the mapper's method joins, and the
// application declares no conversionService bean.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'mapping_readme/app/readme_mapper.dart';

void main() {
  final app = springBootTest(
    SpringApplication([readmeMapperBeans]),
    properties: {'spring.main.banner-mode': 'off'},
  );

  test('the service maps with the injected mapper', () {
    final notes = app.getBean<Notes>();
    expect(notes.view(Note('Plans', body: 'Sea')).summary, 'Sea');
    expect(notes.view(Note('Plans')).summary, 'Plans (no body)');
  });

  test('the service converts with the injected ConversionService', () {
    final notes = app.getBean<Notes>();
    final view = notes.converted(Note('Trips'));
    expect((view.title, view.summary), ('Trips', 'Trips (no body)'));
    expect(notes.conversions, same(app.getBean<ConversionService>()));
  });
}
