// The mappers the generator implements (test/mapping/app/), started with
// springBootTest(...) without the bookstore: every kind of mapping, as the
// context makes them.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'mapping/app/mapping_app.dart';

SpringApplication _application() => SpringApplication([mappingBeans]);

Reading _reading({
  int id = 3,
  String? note,
  String? interval,
  List<String> tags = const [],
  Map<String, int> levels = const {},
}) => Reading(
  id: id,
  value: 21.46,
  unit: Unit.kelvin,
  station: Station('N1', city: 'Oslo'),
  takenAt: DateTime.utc(2026, 5, 1, 23, 30),
  note: note,
  tags: tags,
  levels: levels,
  interval: interval,
);

void main() {
  group('a mapper with the context, uses, beans and placeholders', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off', 'app.label-suffix': '?'},
    );

    test('maps every property: formats, constants and defaults', () {
      final view = app.getBean<ReadingMapper>().toView(
        _reading(
          tags: ['a', 'b', 'a'],
          levels: {'low': 1},
          interval: 'PT5M',
        ),
        MappingLog(),
      );
      expect(view.id, '3');
      expect(view.value, '21.5');
      expect(view.unit, UnitView.other);
      expect(view.stationCode, 'N1');
      expect(view.takenOn, '2026-05-01');
      expect(view.source, 'sensor');
      expect(view.note, '(none)');
      expect(view.tags, {'a', 'b'});
      expect(view.levels, {'low': '1'});
      expect(view.interval, const Duration(minutes: 5));
    });

    test('a source that is there wins over the default value', () {
      final view = app.getBean<ReadingMapper>().toView(
        _reading(note: 'calibrated'),
        MappingLog(),
      );
      expect(view.note, 'calibrated');
      expect(view.interval, isNull);
    });

    test('an expression reads a bean and a placeholder', () {
      final view = app.getBean<ReadingMapper>().toView(
        _reading(),
        MappingLog(),
      );
      expect(view.label, 'Station N1?');
    });

    test('a property maps through the method of a used mapper', () {
      final view = app.getBean<ReadingMapper>().toView(
        _reading(),
        MappingLog(),
      );
      expect((view.station?.code, view.station?.city), ('N1', 'Oslo'));
    });

    test('a context passes through, its lifecycle methods called', () {
      final log = MappingLog();
      final views = app.getBean<ReadingMapper>().toViews([
        _reading(id: 1),
        _reading(id: 2),
      ], log);
      expect(views.map((view) => view.id), ['1', '2']);
      expect(log.events, ['before 1', 'after 1', 'before 2', 'after 2']);
    });

    test('enums map by name, by @ValueMapping and from text', () {
      final readings = app.getBean<ReadingMapper>();
      expect(readings.unitOf(Unit.celsius), UnitView.celsius);
      expect(readings.unitOf(Unit.kelvin), UnitView.other);
      expect(readings.unitFrom(UnitView.fahrenheit), Unit.fahrenheit);
      expect(readings.unitFrom(UnitView.other), Unit.celsius);
      expect(readings.unitFrom(null), Unit.celsius);
      expect(readings.unitFromText('kelvin'), Unit.kelvin);
      expect(() => readings.unitFromText('rankine'), throwsArgumentError);
    });
  });

  group('a placeholder without a value', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('takes its default, resolved when the mapper is made', () {
      final view = app.getBean<ReadingMapper>().toView(
        _reading(),
        MappingLog(),
      );
      expect(view.label, 'Station N1!');
    });
  });

  group('a mapper with a constructor, conditions and inheritance', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('a constructor bean and a method of the mapper in an expression', () {
      final customers = app.getBean<CustomerMapper>();
      expect(customers.toRecord(Customer('Ada', points: 600)).tier, 'gold');
      expect(customers.toRecord(Customer('Bo', points: 120)).tier, 'silver');
      expect(customers.toRecord(Customer('Cy')).tier, 'basic');
    });

    test('a @MappingCondition method keeps a value that fails it out', () {
      final customers = app.getBean<CustomerMapper>();
      expect(
        customers.toRecord(Customer('Ada', email: 'a@b.c')).email,
        'a@b.c',
      );
      expect(customers.toRecord(Customer('Ada', email: 'none')).email, isNull);
    });

    test('an inverse configuration maps back, with a constant', () {
      final customer = app.getBean<CustomerMapper>().fromRecord(
        CustomerRecord('Ada', 'a@b.c'),
      );
      expect(
        (customer.name, customer.email, customer.points),
        (
          'Ada',
          'a@b.c',
          10,
        ),
      );
    });

    test('an inherited configuration maps as its method does', () {
      final record = app.getBean<CustomerMapper>().maybe(
        Customer('Ada', email: 'none', points: 500),
      );
      expect(
        (record?.name, record?.email, record?.tier),
        (
          'Ada',
          null,
          'gold',
        ),
      );
    });

    test('a null source gives null, or the empty default', () {
      final customers = app.getBean<CustomerMapper>();
      expect(customers.maybe(null), isNull);
      expect(customers.all(null), isEmpty);
      expect(customers.all([Customer('Ada')]).single.name, 'Ada');
    });

    test('a record is a target', () {
      final summary = app.getBean<CustomerMapper>().summary(
        Customer('Ada', points: 7),
      );
      expect(summary, (name: 'Ada', points: 7));
    });
  });

  group('the methods as converters', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('the ConversionService converts with them', () {
      final conversions = app.getBean<ConversionService>();
      expect(
        conversions.convert<CustomerRecord>(Customer('Ada', points: 600)).tier,
        'gold',
      );
      expect(conversions.convert<UnitView>(Unit.kelvin), UnitView.other);
      expect(conversions.convert<StationView>(Station('N1')).code, 'N1');
    });

    test('each is a ValueConverter bean', () {
      final names = app.context.getBeanNamesForType(ValueConverter);
      expect(names, contains('readingMapper#unitOf'));
      expect(names, contains('customerMapper#toRecord'));
      expect(names, isNot(contains('readingMapper#toView')));
    });

    test('a mapper with converters: false gives none', () {
      final names = app.context.getBeanNamesForType(ValueConverter);
      expect(names.where((name) => name.startsWith('noteMapper')), isEmpty);
      expect(
        app.getBean<ConversionService>().canConvert(NoteDraft, ReadingForm),
        isFalse,
      );
    });
  });

  group('updates, null strategies and a target factory', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('an update writes into the target, a condition first', () {
      final note = Note('Groceries', body: 'milk');
      app.getBean<NoteMapper>().update(NoteDraft(body: 'eggs'), note);
      expect((note.title, note.body, note.edits), ('Groceries', 'eggs', 1));
      app.getBean<NoteMapper>().update(NoteDraft(title: 'Errands'), note);
      expect((note.title, note.body, note.edits), ('Errands', null, 2));
    });

    test('a null source property is ignored under the ignore strategy', () {
      final note = Note('Groceries', body: 'milk');
      final patched = app.getBean<NoteMapper>().patch(
        NoteDraft(title: 'Errands'),
        note,
      );
      expect(patched, same(note));
      expect((note.title, note.body, note.edits), ('Errands', 'milk', 1));
    });

    test('a @TargetFactory makes the target', () {
      final notes = app.getBean<NoteMapper>();
      final form = notes.toForm(NoteDraft(body: 'milk'));
      expect(
        (form.note, form.label, form.priority),
        (
          'made by the factory',
          'untitled',
          4,
        ),
      );
      expect(notes.toForm(NoteDraft(title: 'Errands')).label, 'Errands');
      expect(notes.toForm(NoteDraft()).priority, 0);
    });

    test('ignoreByDefault maps only the targets of its mappings', () {
      final draft = app.getBean<NoteMapper>().titleOnly(
        Note('Groceries', body: 'milk'),
      );
      expect((draft.title, draft.body), ('Groceries', null));
    });

    test('a qualifiedByName of the method chooses the named factory and '
        'lifecycle methods, the others only the unnamed ones', () {
      final notes = app.getBean<NoteMapper>();
      final blank = notes.blankForm(NoteDraft(title: 'Errands', body: 'x'));
      expect(
        (blank.note, blank.label, blank.priority),
        (
          'blank',
          'Errands',
          -1,
        ),
      );
      final form = notes.toForm(NoteDraft(title: 'Errands'));
      expect((form.note, form.priority), ('made by the factory', 0));
    });
  });
}
