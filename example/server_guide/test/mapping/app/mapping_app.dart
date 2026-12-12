// The beans of the mapping tests: mappers of readings, notes and customers
// with every kind of mapping, implemented by the generator into
// test/spring_gen/mapping/app/mapping_app.spring.dart, from
// `dart run build_runner build`. A scan root of its own, which
// test/mapping_test.dart starts alone and the application of
// test/mapping/mapping_application.dart imports.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../../spring_gen/mapping/app/mapping_app.spring.dart';

@ComponentScan()
final BeanModule mappingBeans = $mappingBeans;

enum Unit { celsius, fahrenheit, kelvin }

enum UnitView { celsius, fahrenheit, other }

class Station {
  Station(this.code, {this.city});
  final String code;
  final String? city;
}

class StationView {
  StationView(this.code, this.city);
  final String code;
  final String? city;
}

class Reading {
  Reading({
    required this.id,
    required this.value,
    required this.unit,
    required this.station,
    required this.takenAt,
    this.note,
    this.tags = const [],
    this.levels = const {},
    this.interval,
  });
  final int id;
  final double value;
  final Unit unit;
  final Station station;
  final DateTime takenAt;
  final String? note;
  final List<String> tags;
  final Map<String, int> levels;
  final String? interval;
}

class ReadingView {
  ReadingView({
    required this.id,
    required this.value,
    required this.unit,
    required this.stationCode,
    required this.takenOn,
    this.source = 'sensor',
  });
  final String id;
  final String value;
  final UnitView unit;
  final String stationCode;
  final String takenOn;
  final String source;
  String? note;
  String? label;
  Set<String> tags = {};
  Map<String, String> levels = {};
  Duration? interval;
  StationView? station;
}

class ReadingForm {
  String? note;
  String label = '';
  int priority = 0;
}

class Customer {
  Customer(this.name, {this.email, this.points = 0});
  final String name;
  final String? email;
  final int points;
}

class CustomerRecord {
  CustomerRecord(this.name, this.email);
  final String name;
  final String? email;
  String? tier;
}

typedef CustomerSummary = ({String name, int points});

class Note {
  Note(this.title, {this.body});
  String title;
  String? body;
  int edits = 0;
}

class NoteDraft {
  NoteDraft({this.title, this.body});
  final String? title;
  final String? body;
}

/// A bean the expressions read.
@Component()
class Labels {
  String labelOf(String code) => 'Station $code';
}

/// A context the mappings carry through: it records the lifecycle calls.
class MappingLog {
  final events = <String>[];

  @BeforeMapping()
  void before(Reading reading) => events.add('before ${reading.id}');

  @AfterMapping()
  void after(@MappingTarget() ReadingView view) =>
      events.add('after ${view.id}');
}

@MapperConfig(unmappedTargetPolicy: ReportingPolicy.ignore)
class QuietMappers {}

@Mapper(config: QuietMappers)
abstract interface class StationMapper {
  StationView toView(Station station);
}

@Mapper(uses: [StationMapper], unmappedTargetPolicy: ReportingPolicy.ignore)
abstract class ReadingMapper {
  @PropertyMapping(target: 'id', source: 'id')
  @PropertyMapping(target: 'value', source: 'value', numberFormat: '0.0')
  @PropertyMapping(target: 'stationCode', source: 'station.code')
  @PropertyMapping(
    target: 'takenOn',
    source: 'takenAt',
    dateFormat: 'yyyy-MM-dd',
  )
  @PropertyMapping(target: 'note', source: 'note', defaultValue: '(none)')
  @PropertyMapping(
    target: 'label',
    expression:
        r'@labels.labelOf(#reading.station.code) + ${app.label-suffix:!}',
  )
  @PropertyMapping(target: 'interval', source: 'interval')
  ReadingView toView(Reading reading, @MappingContext() MappingLog log);

  List<ReadingView> toViews(
    List<Reading> readings,
    @MappingContext() MappingLog log,
  );

  @ValueMapping(source: 'kelvin', target: 'other')
  UnitView unitOf(Unit unit);

  @ValueMapping(source: MappingConstants.anyRemaining, target: 'celsius')
  @ValueMapping(source: MappingConstants.nullValue, target: 'celsius')
  Unit unitFrom(UnitView? unit);

  Unit unitFromText(String text);
}

@Mapper()
abstract class CustomerMapper {
  CustomerMapper(this.tiers);

  final Tiers tiers;

  @PropertyMapping(target: 'tier', expression: 'tierOf(#customer.points)')
  @PropertyMapping(
    target: 'email',
    source: 'email',
    conditionQualifiedByName: ['present'],
  )
  CustomerRecord toRecord(Customer customer);

  @InheritInverseConfiguration(name: 'toRecord')
  @PropertyMapping(target: 'points', constant: '10')
  Customer fromRecord(CustomerRecord record);

  CustomerSummary summary(Customer customer);

  @InheritConfiguration(name: 'toRecord')
  CustomerRecord? maybe(Customer? customer);

  @BeanMapping(
    nullValueMappingStrategy: NullValueMappingStrategy.returnDefault,
  )
  List<CustomerRecord> all(List<Customer>? customers);

  String tierOf(int points) {
    var tier = 'basic';
    for (final MapEntry(:key, :value) in tiers.least.entries) {
      if (points >= value) {
        tier = key;
      }
    }
    return tier;
  }

  @MappingCondition()
  @NamedMapping('present')
  bool present(String value) => value.contains('@');
}

@Mapper(converters: false, unmappedTargetPolicy: ReportingPolicy.ignore)
abstract class NoteMapper {
  @PropertyMapping(
    target: 'title',
    source: 'title',
    conditionExpression: '#draft.title != null',
  )
  void update(NoteDraft draft, @MappingTarget() Note note);

  @BeanMapping(
    nullValuePropertyMappingStrategy: NullValuePropertyMappingStrategy.ignore,
  )
  Note patch(NoteDraft draft, @MappingTarget() Note note);

  @PropertyMapping(target: 'label', source: 'title', defaultValue: 'untitled')
  @PropertyMapping(target: 'priority', expression: '#draft.body?.length ?: 0')
  ReadingForm toForm(NoteDraft draft);

  @BeanMapping(ignoreByDefault: true)
  @PropertyMapping(target: 'title')
  NoteDraft titleOnly(Note note);

  @BeanMapping(ignoreByDefault: true, qualifiedByName: ['blank'])
  @PropertyMapping(target: 'label', source: 'title', defaultValue: 'untitled')
  ReadingForm blankForm(NoteDraft draft);

  @AfterMapping()
  void counted(@MappingTarget() Note note) => note.edits++;

  @TargetFactory()
  ReadingForm newForm() => ReadingForm()..note = 'made by the factory';

  @TargetFactory()
  @NamedMapping('blank')
  ReadingForm newBlankForm() => ReadingForm()..note = 'blank';

  @AfterMapping()
  @NamedMapping('blank')
  void stamped(@MappingTarget() ReadingForm form) => form.priority = -1;
}

/// The tiers by their least points, a bean the customer mapper's
/// constructor takes.
class Tiers {
  const Tiers(this.least);
  final Map<String, int> least;
}

@Configuration()
class MappingConfiguration {
  @Bean()
  Tiers tiers() => const Tiers({'silver': 100, 'gold': 500});
}
