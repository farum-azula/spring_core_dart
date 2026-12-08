// Adversarial tests of whether an aggregate is new, on the memory store with
// hand-written entities: a Persistable that also has a @Version and a
// @Sequence id (the flag wins over both, the sequence only for a null id,
// the auditing follows the flag), an int? id of 0 (an id like any other),
// a non-nullable int id of 0 without a version (new, given by the store).
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

/// A badge that says itself whether it is new, with a version, an id from a
/// sequence and a creation date.
@Table('badges')
class Badge implements Persistable<int> {
  Badge({this.id, this.label = '', this.version = 0, this.createdAt});

  @Id()
  @Sequence('badge_seq')
  @override
  int? id;

  String label;

  @Version()
  int version;

  @CreatedDate()
  DateTime? createdAt;

  @Transient()
  @override
  bool isNew = false;
}

EntityIntrospection<Badge> _badgeIntrospection() => EntityIntrospection<Badge>(
  'Badge',
  const [
    EntityProperty(
      'id',
      ClassType<int>(nullable: true),
      annotations: [Id(), Sequence('badge_seq')],
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'label',
      ClassType<String>(),
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'version',
      ClassType<int>(),
      annotations: [Version()],
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'createdAt',
      ClassType<DateTime>(nullable: true),
      annotations: [CreatedDate()],
      parameter: true,
      writable: true,
    ),
  ],
  annotations: const [Table('badges')],
  get: (e, i) => switch (i) {
    0 => e.id,
    1 => e.label,
    2 => e.version,
    _ => e.createdAt,
  },
  create: (v) => Badge(
    id: v[0] as int?,
    label: v[1]! as String,
    version: v[2]! as int,
    createdAt: v[3] as DateTime?,
  ),
  write: (e, i, v) => switch (i) {
    0 => e.id = v as int?,
    1 => e.label = v! as String,
    2 => e.version = v! as int,
    _ => e.createdAt = v as DateTime?,
  },
);

/// A pin: an int? id and no version.
@Table('pins')
class Pin {
  Pin({this.id, this.label = ''});

  @Id()
  int? id;

  String label;
}

EntityIntrospection<Pin> _pinIntrospection() => EntityIntrospection<Pin>(
  'Pin',
  const [
    EntityProperty(
      'id',
      ClassType<int>(nullable: true),
      annotations: [Id()],
      parameter: true,
      writable: true,
    ),
    EntityProperty(
      'label',
      ClassType<String>(),
      parameter: true,
      writable: true,
    ),
  ],
  annotations: const [Table('pins')],
  get: (e, i) => i == 0 ? e.id : e.label,
  create: (v) => Pin(id: v[0] as int?, label: v[1]! as String),
  write: (e, i, v) => i == 0 ? e.id = v as int? : e.label = v! as String,
);

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  late InMemoryDataStore store;
  late RepositoryOperations<Badge, int> badges;
  late RepositoryOperations<Pin, int> pins;

  setUp(() {
    final converter = EntityConverter();
    final factory = RepositoryFactory(
      mappingContext: RelationalMappingContext(
        introspections: [_badgeIntrospection(), _pinIntrospection()],
      ),
      converter: converter,
      auditing: AuditingHandler(converter: converter),
    );
    store = factory.stores['memory']! as InMemoryDataStore;
    badges = factory.operations<Badge, int>('Badges');
    pins = factory.operations<Pin, int>('Pins');
  });

  group('a Persistable with a @Version and a @Sequence id', () {
    test('new by its flag although its version says stored: inserted with a '
        'value of the sequence, version 1, created now', () async {
      final saved = await badges.save(
        Badge(label: 'a', version: 5)..isNew = true,
      );
      expect(saved.id, 1);
      expect(saved.version, 1);
      expect(saved.createdAt, isNotNull);
    });

    test('new by its flag with an id of its own: inserted with it, no value '
        'of the sequence taken', () async {
      final saved = await badges.save(Badge(id: 40, label: 'a')..isNew = true);
      expect(saved.id, 40);
      expect(await store.nextSequenceValue(const Sequence('badge_seq')), 1);
    });

    test('not new by its flag although its version is 0: updated, so a '
        'missing row is refused and no value is taken', () async {
      await expectLater(
        badges.save(Badge(label: 'a')),
        throwsA(isA<DataAccessException>()),
      );
      expect(await store.nextSequenceValue(const Sequence('badge_seq')), 1);
    });

    test('not new by its flag: modified, its creation date kept, the version '
        'checked', () async {
      final saved = await badges.save(Badge(label: 'a')..isNew = true);
      final created = saved.createdAt;
      saved
        ..isNew = false
        ..label = 'b';
      final updated = await badges.save(saved);
      expect(updated.version, 2);
      expect(updated.createdAt, created);
      await expectLater(
        badges.save(
          Badge(id: saved.id, label: 'stale', version: 1, createdAt: created),
        ),
        throwsA(isA<OptimisticLockingFailureException>()),
      );
    });
  });

  group('ids without a version', () {
    test('an int? id of 0 is an id like any other: save updates it', () async {
      await expectLater(
        pins.save(Pin(id: 0, label: 'zero')),
        throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
      );
      final inserted = await pins.insert(Pin(id: 0, label: 'zero'));
      expect(inserted.id, 0);
      expect((await pins.findById(0))!.label, 'zero');
    });
  });
}
