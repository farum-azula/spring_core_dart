import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/src/data_auto_configuration.dart'
    show defaultStoreOf;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../example/spring_gen/example.spring.dart' as example;
import 'repository/support/plain_store.dart';
import 'support/app.dart';

final class _Auditor implements AuditorAware<String> {
  _Auditor(this.name);

  final String name;

  @override
  String? getCurrentAuditor() => name;
}

final class _PrefixedNaming extends NamingStrategy {
  const _PrefixedNaming();

  @override
  String tableName(String className, Table? table) =>
      'app_${super.tableName(className, table)}';
}

// A configuration bean carrying @EnableDataAuditing with [settings].
BeanModule _auditing(
  EnableDataAuditing settings, [
  List<BeanDefinition<Object>> beans = const [],
]) => BeanModule('auditing', [
  BeanDefinition<Object>(
    name: 'auditingSetup',
    create: (_) => Object(),
    annotations: [settings],
  ),
  ...beans,
]);

BeanDefinition<Object> _auditor(String name, {String? bean}) =>
    BeanDefinition<_Auditor>(
      name: bean ?? name,
      types: const [_Auditor, AuditorAware<String>],
      create: (_) => _Auditor(name),
    );

void main() {
  const runner = ApplicationContextRunner();

  group('spring.data.store', () {
    Environment environment([Map<String, Object?> properties = const {}]) {
      final environment = StandardEnvironment();
      environment.propertySources.addFirst(
        MapPropertySource('test', properties),
      );
      return environment;
    }

    test('not set: jdbc with a primary data source, else memory', () {
      expect(
        defaultStoreOf(environment(), hasPrimaryDataSource: true),
        'jdbc',
      );
      expect(
        defaultStoreOf(environment(), hasPrimaryDataSource: false),
        'memory',
      );
      expect(
        defaultStoreOf(
          environment({'spring.data.store': '  '}),
          hasPrimaryDataSource: true,
        ),
        'jdbc',
      );
    });

    test('set: the name of any store, whatever the data sources', () {
      for (final name in ['memory', 'jdbc', 'documents']) {
        expect(
          defaultStoreOf(
            environment({'spring.data.store': ' $name '}),
            hasPrimaryDataSource: name == 'memory',
          ),
          name,
        );
      }
    });

    test('the factory of the application has it; a repository without '
        '@UseStore is on that store', () {
      exampleRunner.run((context) {
        expect(context.startupFailure, isNull);
        expect(context.getBean<RepositoryFactory>().defaultStore, 'memory');
      });
      runner
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .withUserConfiguration(
            BeanModule('stores', [
              BeanDefinition<DataStore>(
                name: 'documentStore',
                types: const [DataStore],
                create: (r) => PlainStore(
                  r.dependency<InMemoryDataStore>(),
                  name: 'documents',
                ),
              ),
            ]),
          )
          .withPropertyValues(['spring.data.store=documents'])
          .run((context) {
            expect(context.startupFailure, isNull);
            final factory = context.getBean<RepositoryFactory>();
            expect(factory.defaultStore, 'documents');
            expect(factory.stores['documents'], isA<PlainStore>());
          });
    });

    test('a name of no store fails the start, with the stores there '
        'are', () {
      exampleRunner.withPropertyValues(['spring.data.store=cassandra']).run((
        context,
      ) {
        expect(
          '${context.startupFailure}',
          allOf(
            contains("the default store 'cassandra' names no store"),
            contains('the stores here: memory'),
          ),
        );
      });
    });
  });

  test('the starter adds its beans', () {
    exampleRunner.run((context) {
      expect(context.startupFailure, isNull);
      expect(context, hasSingleBean<RelationalMappingContext>());
      expect(context, hasSingleBean<EntityConverter>());
      expect(context, hasSingleBean<InMemoryDataStore>());
      expect(context, hasSingleBean<RepositoryFactory>());
      expect(context, hasSingleBean<AuditingHandler>());
      expect(context, hasBean<DataStore>());
      expect(context, hasBeanNamed('bookRepository'));
    });
  });

  test(
    "the mapping context is built from the modules' entity descriptions",
    () {
      exampleRunner.run((context) {
        final mapping = context.getBean<RelationalMappingContext>();
        final modules = [
          for (final name
              in context.getBeanNamesForType<EntityIntrospections>())
            context.getBeanByName(name) as EntityIntrospections,
        ];
        expect(modules, isNotEmpty);
        for (final module in modules) {
          for (final described in module.introspections) {
            expect(mapping.introspectionOf(described.type), isNotNull);
          }
        }
        // Described by the generated module, found through it.
        expect(mapping.getRequiredPersistentEntity<Book>().tableName, 'books');
      });
    },
  );

  test('without @EnableDataAuditing there is no auditing', () {
    runner.withAutoConfiguration(springBootStarterDataAutoConfiguration).run((
      context,
    ) {
      expect(context.startupFailure, isNull);
      expect(context, doesNotHaveBean<AuditingHandler>());
      expect(context, hasSingleBean<RepositoryFactory>());
    });
  });

  test("beans of the application replace the starter's", () {
    final converter = EntityConverter();
    exampleRunner.withBean<EntityConverter>(() => converter).run((context) {
      expect(context.startupFailure, isNull);
      expect(context.getBean<EntityConverter>(), same(converter));
      expect(context, hasSingleBean<EntityConverter>());
    });
  });

  group("an application's InMemoryDataStore", () {
    BeanModule notes(InMemoryDataStore Function(DependencyResolver r) make) =>
        BeanModule('notes', [
          BeanDefinition<InMemoryDataStore>(
            name: 'notesStore',
            types: const [InMemoryDataStore, DataStore],
            create: make,
          ),
        ]);

    test('of another name is an extra store: the default store and the '
        "transaction manager stay the starter's", () async {
      await exampleRunner
          .withUserConfiguration(
            notes(
              (r) => InMemoryDataStore(
                converter: r.dependency<EntityConverter>(),
                name: 'notes',
              ),
            ),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final starter = context.getBeanByName('inMemoryDataStore');
            final notesStore = context.getBeanByName('notesStore');
            final factory = context.getBean<RepositoryFactory>();
            expect(factory.stores['memory'], same(starter));
            expect(factory.stores['notes'], same(notesStore));
            final manager = context.getBean<PlatformTransactionManager>();
            expect(
              (manager as InMemoryTransactionManager).store,
              same(starter),
            );

            // @Transactional (the primary manager) covers the default memory
            // repositories: a rollback undoes their writes.
            final books = context.getBean<BookRepository>();
            await expectLater(
              TransactionTemplate(manager).execute<void>((_) async {
                await books.save(Book(title: 'Gone', year: 2000));
                throw StateError('roll back');
              }),
              throwsStateError,
            );
            expect(await books.count(), 0);
          });
    });

    test('named inMemoryDataStore replaces the default store', () async {
      final mine = InMemoryDataStore(converter: EntityConverter());
      await exampleRunner
          .withUserConfiguration(
            BeanModule('mine', [
              BeanDefinition<InMemoryDataStore>(
                name: 'inMemoryDataStore',
                types: const [InMemoryDataStore, DataStore],
                create: (_) => mine,
              ),
            ]),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context, hasSingleBean<InMemoryDataStore>());
            expect(
              context.getBean<RepositoryFactory>().stores['memory'],
              same(mine),
            );
            final manager = context.getBean<PlatformTransactionManager>();
            expect((manager as InMemoryTransactionManager).store, same(mine));
          });
    });

    test('named memory under another bean name fails the start: two stores '
        'would answer to memory', () async {
      await exampleRunner
          .withUserConfiguration(
            notes((r) => InMemoryDataStore(converter: EntityConverter())),
          )
          .runAsync((context) async {
            expect(
              '${context.startupFailure}',
              allOf(
                contains("two stores are named 'memory'"),
                contains('inMemoryDataStore'),
              ),
            );
          });
    });
  });

  test('a NamingStrategy bean names the tables', () {
    exampleRunner.withBean<NamingStrategy>(_PrefixedNaming.new).run((context) {
      final mapping = context.getBean<RelationalMappingContext>();
      expect(mapping.namingStrategy, isA<_PrefixedNaming>());
      expect(
        mapping.getRequiredPersistentEntity<Book>().tableName,
        'app_books',
      );
    });
  });

  test(
    "an application's DataStore is a store repositories can name",
    () async {
      final custom = InMemoryDataStore(
        converter: EntityConverter(),
        name: 'archive',
      );
      final annotated = BeanModule('archived', [
        BeanDefinition<InMemoryDataStore>(
          name: 'archive',
          types: const [InMemoryDataStore, DataStore],
          create: (_) => custom,
        ),
      ]);
      await exampleRunner.withUserConfiguration(annotated).runAsync((context) {
        final factory = context.getBean<RepositoryFactory>();
        expect(factory.stores.keys, containsAll(['memory', 'archive']));
      });
    },
  );

  group('an extra InMemoryDataStore in an application springBootTest '
      'starts', () {
    final glue = example.springApplication;
    final app = springBootTest(
      SpringApplication(
        [
          example.$application,
          BeanModule('notes', [
            BeanDefinition<InMemoryDataStore>(
              name: 'notesStore',
              types: const [InMemoryDataStore, DataStore],
              create: (r) => InMemoryDataStore(
                converter: r.dependency<EntityConverter>(),
                name: 'notes',
              ),
            ),
          ]),
        ],
        autoConfigurations: glue.autoConfigurations,
        autoConfigurationMetadata: glue.autoConfigurationMetadata,
      ),
      properties: const {'spring.main.banner-mode': 'off'},
    );

    test('leaves the transactions of the default store to the primary '
        'manager', () async {
      final books = app.getBean<BookRepository>();
      final before = await books.count();
      await expectLater(
        app.getBean<TransactionTemplate>().execute<void>((_) async {
          await books.save(Book(title: 'Gone', year: 2000));
          throw StateError('roll back');
        }),
        throwsStateError,
      );
      expect(await books.count(), before);
      expect(
        app.getBean<RepositoryFactory>().stores.keys,
        containsAll(['memory', 'notes']),
      );
    });
  });

  group('@EnableDataAuditing', () {
    test('the only AuditorAware and DateTimeProvider beans are used', () {
      final clock = DateTimeProvider(() => DateTime.utc(2000));
      runner
          .withUserConfiguration(
            _auditing(const EnableDataAuditing(), [_auditor('ada')]),
          )
          .withBean<DateTimeProvider>(() => clock)
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            expect(context.startupFailure, isNull);
            final handler = context.getBean<AuditingHandler>();
            expect(handler.auditorAware, isA<_Auditor>());
            expect(handler.dateTimeProvider, same(clock));
            expect(handler.setDates, isTrue);
            expect(handler.modifyOnCreate, isTrue);
          });
    });

    test('references pick a bean among several', () {
      runner
          .withUserConfiguration(
            _auditing(const EnableDataAuditing(auditorAwareRef: 'grace'), [
              _auditor('ada'),
              _auditor('grace'),
            ]),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            final handler = context.getBean<AuditingHandler>();
            expect((handler.auditorAware! as _Auditor).name, 'grace');
          });
    });

    test('the flags are passed on', () {
      runner
          .withUserConfiguration(
            _auditing(
              const EnableDataAuditing(setDates: false, modifyOnCreate: false),
            ),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            final handler = context.getBean<AuditingHandler>();
            expect(handler.setDates, isFalse);
            expect(handler.modifyOnCreate, isFalse);
            expect(handler.auditorAware, isNull);
          });
    });

    test('several auditors without a reference fail the start', () {
      runner
          .withUserConfiguration(
            _auditing(const EnableDataAuditing(), [
              _auditor('ada'),
              _auditor('grace'),
            ]),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            expect(
              context,
              hasFailed(
                isA<BeanCreationException>().having(
                  (e) => '$e',
                  'message',
                  contains('Several AuditorAware beans'),
                ),
              ),
            );
          });
    });

    test('a reference to nothing, or to a bean of another type, fails', () {
      runner
          .withUserConfiguration(
            _auditing(const EnableDataAuditing(auditorAwareRef: 'nobody')),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            expect(
              context,
              hasFailed(
                isA<BeanCreationException>().having(
                  (e) => '$e',
                  'message',
                  contains('auditorAwareRef: "nobody"'),
                ),
              ),
            );
          });
      runner
          .withUserConfiguration(
            _auditing(
              const EnableDataAuditing(dateTimeProviderRef: 'auditingSetup'),
            ),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            expect(
              context,
              hasFailed(
                isA<BeanCreationException>().having(
                  (e) => '$e',
                  'message',
                  contains('not a DateTimeProvider'),
                ),
              ),
            );
          });
      runner
          .withUserConfiguration(
            _auditing(
              const EnableDataAuditing(auditorAwareRef: 'auditingSetup'),
            ),
          )
          .withAutoConfiguration(springBootStarterDataAutoConfiguration)
          .run((context) {
            expect(
              context,
              hasFailed(
                isA<BeanCreationException>().having(
                  (e) => '$e',
                  'message',
                  contains('not an AuditorAware'),
                ),
              ),
            );
          });
    });

    test("an AuditingHandler of the application replaces the starter's", () {
      final own = AuditingHandler(converter: EntityConverter());
      exampleRunner.withBean<AuditingHandler>(() => own).run((context) {
        expect(context.getBean<AuditingHandler>(), same(own));
      });
    });
  });
}
