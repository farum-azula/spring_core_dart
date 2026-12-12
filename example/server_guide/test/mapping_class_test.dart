// The generated mappers in a @SpringBootTest class: the application of
// test/mapping/mapping_application.dart (the bookstore and the mappers of
// test/mapping/app/), its mappers injected into fields and their methods
// converters of the context. The generator writes
// spring_gen/mapping_class.test.spring.dart.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'mapping/app/mapping_app.dart';
import 'spring_gen/mapping_class.test.spring.dart';

@SpringBootTest(
  application: 'test/mapping/mapping_application.dart',
  properties: {'app.label-suffix': '?'},
)
class MappingClassTest {
  @Autowired()
  late ReadingMapper readings;

  @Autowired()
  late CustomerMapper customers;

  @Autowired()
  late NoteMapper notes;

  @Autowired()
  late ConversionService conversions;

  @Test()
  void anInjectedMapperMapsWithItsContextBeansAndPlaceholders() {
    final log = MappingLog();
    final view = readings.toView(
      Reading(
        id: 3,
        value: 21.46,
        unit: Unit.kelvin,
        station: Station('N1'),
        takenAt: DateTime.utc(2026, 5, 2),
      ),
      log,
    );
    expect(view.value, '21.5');
    expect(view.unit, UnitView.other);
    expect(view.label, 'Station N1?');
    expect(view.station?.code, 'N1');
    expect(log.events, ['before 3', 'after 3']);
  }

  @Test()
  void theContextConvertsWithTheMappersMethods() {
    final record = conversions.convert<CustomerRecord>(
      Customer('Ada', points: 600),
    );
    expect(record.tier, 'gold');
  }

  @Test()
  void anInverseConfigurationMapsBack() {
    final customer = customers.fromRecord(CustomerRecord('Ada', 'a@b.c'));
    expect(
      (customer.name, customer.email, customer.points),
      (
        'Ada',
        'a@b.c',
        10,
      ),
    );
  }

  @Test()
  void aMapperWithoutConvertersStillMaps() {
    final note = Note('Groceries');
    notes.patch(NoteDraft(body: 'milk'), note);
    expect((note.title, note.body, note.edits), ('Groceries', 'milk', 1));
    expect(conversions.canConvert(NoteDraft(), ReadingForm), isFalse);
  }
}

void main() => runSpringTests();
