// Where @Sequence may go: on the int @Id of an aggregate root, naming its
// sequence; anywhere else the mapping refuses it with the build's text.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

/// A row of two values whose types and annotations each test chooses.
class Pair {
  Pair([this.first, this.second]);

  Object? first;
  Object? second;
}

/// A root whose children are [Pair]s.
class Holder {
  Holder([this.id, List<Pair>? children]) : children = children ?? [];

  int? id;
  List<Pair> children;
}

EntityIntrospection<Pair> _pair(
  TypeInfo<Object?> firstType,
  List<Object> firstAnnotations,
  TypeInfo<Object?> secondType,
  List<Object> secondAnnotations,
) => EntityIntrospection<Pair>(
  'Pair',
  [
    EntityProperty(
      'first',
      firstType,
      annotations: firstAnnotations,
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'second',
      secondType,
      annotations: secondAnnotations,
      parameter: true,
      writable: true,
    ),
  ],
  annotations: const [Table('pairs')],
  get: (p, i) => i == 0 ? p.first : p.second,
  create: (v) => Pair(v[0], v[1]),
  write: (p, i, v) => i == 0 ? p.first = v : p.second = v,
);

EntityIntrospection<Holder> _holder() => EntityIntrospection<Holder>(
  'Holder',
  const [
    EntityProperty(
      'id',
      ClassType<int>(nullable: true),
      annotations: [Id()],
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'children',
      ListType<Pair>(ClassType<Pair>()),
      annotations: [MappedCollection()],
      parameter: true,
      writable: true,
    ),
  ],
  annotations: const [Table('holders')],
  get: (h, i) => i == 0 ? h.id : h.children,
  create: (v) => Holder(v[0] as int?, v[1] as List<Pair>?),
  write: (h, i, v) => i == 0 ? h.id = v as int? : h.children = v! as List<Pair>,
);

const _intN = ClassType<int>(nullable: true);
const _int = ClassType<int>();
const _string = ClassType<String>();
const _stringN = ClassType<String>(nullable: true);

PersistentEntity<Pair> _map(EntityIntrospection<Pair> pair) =>
    RelationalMappingContext(
      introspections: [pair],
    ).getRequiredPersistentEntity<Pair>();

Matcher _refused(String message) => throwsA(
  isA<MappingException>().having((e) => e.message, 'message', message),
);

void main() {
  test('an int? or int id takes the sequence, with its schema', () {
    final nullable = _map(
      _pair(_intN, const [Id(), Sequence('pair_seq')], _string, const []),
    );
    expect(nullable.idProperty!.sequence!.value, 'pair_seq');
    expect(nullable.idProperty!.sequence!.schema, isNull);
    expect(nullable.idProperty!.hasSequence, isTrue);
    expect(nullable.properties[1].hasSequence, isFalse);
    final plain = _map(
      _pair(
        _int,
        const [
          Id(),
          Sequence('pair_seq', schema: 'billing'),
        ],
        _string,
        const [],
      ),
    );
    expect(plain.idProperty!.sequence!.schema, 'billing');
  });

  test('a property that is not the @Id is refused', () {
    expect(
      () => _map(
        _pair(_intN, const [Id()], _intN, const [Sequence('number_seq')]),
      ),
      _refused(
        'Pair.second: @Sequence is only allowed on the @Id, whose value it '
        'gives to a new entity',
      ),
    );
  });

  test('an id that is not an int is refused', () {
    for (final type in const [_stringN, ClassType<double>(nullable: true)]) {
      expect(
        () => _map(
          _pair(type, const [Id(), Sequence('pair_seq')], _string, const []),
        ),
        _refused(
          'Pair.first: @Sequence must be on an int id, not ${type.type}: a '
          'sequence gives integers',
        ),
      );
    }
  });

  test('a sequence without a name is refused', () {
    expect(
      () => _map(
        _pair(_intN, const [Id(), Sequence('  ')], _string, const []),
      ),
      _refused('Pair.first: @Sequence needs the name of the sequence'),
    );
  });

  test('the id of a child is refused', () {
    final context = RelationalMappingContext(
      introspections: [
        _holder(),
        _pair(_intN, const [Id(), Sequence('child_seq')], _string, const []),
      ],
    );
    expect(
      () => context.getRequiredPersistentEntity<Holder>(),
      _refused(
        'Pair.first: @Sequence is only allowed on the id of an aggregate '
        'root; the id of a child is given by the database (an identity '
        'column) or by the application',
      ),
    );
  });
}
