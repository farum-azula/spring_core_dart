import 'dart:async';

import 'package:spring_boot_dart/spring_auto_configuration.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

class MyMessages extends StaticMessageSource {}

/// A plain form `Validator` (Spring's `org.springframework.validation`
/// one), not a Bean Validation one.
class FormValidator implements Validator {
  @override
  bool supports(Object target) => false;
  @override
  void validate(Object target, Errors errors) {}
}

class Order {
  const Order({required this.orderId, this.note});
  final int orderId;
  final String? note;
}

final class OrderIdSerializer extends JsonSerializer<Uri> {
  const OrderIdSerializer();
  @override
  Object? serialize(Uri value, ObjectMapper mapper) => 'uri:$value';
}

class Money {
  const Money(this.cents);
  final int cents;
}

final class MoneySerializer extends JsonSerializer<Money> {
  const MoneySerializer();
  @override
  Object? serialize(Money value, ObjectMapper mapper) => '${value.cents}c';
}

final class MoneyDeserializer extends JsonDeserializer<Money> {
  const MoneyDeserializer();
  @override
  Money deserialize(Object json, ObjectMapper mapper) =>
      Money(int.parse((json as String).replaceAll('c', '')));
}

final _orderIntrospection = Introspection<Order>(
  properties: [
    IntrospectedProperty<Order>(
      'orderId',
      type: int,
      typeInfo: const ClassType<int>(),
      get: (b) => b.orderId,
    ),
    IntrospectedProperty<Order>(
      'note',
      type: String,
      nullable: true,
      typeInfo: const ClassType<String>(nullable: true),
      get: (b) => b.note,
    ),
  ],
  constructor: IntrospectedConstructor<Order>(
    parameters: const [
      IntrospectedParameter(
        'orderId',
        type: ClassType<int>(),
        symbol: #orderId,
        isRequired: true,
      ),
      IntrospectedParameter(
        'note',
        type: ClassType<String>(nullable: true),
        symbol: #note,
      ),
    ],
    create: (positional, named) =>
        Function.apply(Order.new, positional, named) as Order,
  ),
);

void main() {
  Resources.registerAll(const {
    'i18n/messages.properties': EmbeddedResource.text('hello=Hello {0}'),
    'i18n/messages_pt.properties': EmbeddedResource.text('hello=Olá {0}'),
  });

  ConfigurableApplicationContext run(
    List<BeanModule> modules,
    List<String> args,
  ) => SpringApplication(
    modules,
    autoConfigurations: [springBootAutoConfiguration],
    out: (_) {},
  ).run(args, systemEnvironment: const {});

  test('MessageSourceAutoConfiguration reads spring.messages.basename', () {
    final context = run([], ['--spring.messages.basename=i18n/messages']);
    expect(context.getMessage('hello', args: ['Ada']), 'Hello Ada');
    expect(
      context.getMessage('hello', args: ['Ada'], locale: 'pt'),
      'Olá Ada',
    );
    expect(
      context.getBean<MessageSource>(),
      isA<ReloadableResourceBundleMessageSource>()
          .having((s) => s.cacheSeconds, 'cacheSeconds', -1)
          .having((s) => s.fallbackToSystemLocale, 'fallback', isTrue),
    );
    context.close();
  });

  test('spring.messages cache-duration and fallback-to-system-locale', () {
    final context = run([], [
      '--spring.messages.basename=i18n/messages',
      '--spring.messages.cache-duration=10',
      '--spring.messages.fallback-to-system-locale=false',
    ]);
    final source =
        context.getBean<MessageSource>()
            as ReloadableResourceBundleMessageSource;
    expect(source.cacheSeconds, 10);
    expect(source.fallbackToSystemLocale, isFalse);
    context.close();
    final minutes = run([], [
      '--spring.messages.basename=i18n/messages',
      '--spring.messages.cache-duration=2m',
    ]);
    expect(
      (minutes.getBean<MessageSource>()
              as ReloadableResourceBundleMessageSource)
          .cacheSeconds,
      120,
    );
    minutes.close();
  });

  test('the context id is spring.application.name, else application', () {
    final named = run([], ['--spring.application.name=shop']);
    expect(named.id, 'shop');
    named.close();
    final plain = run([], []);
    expect(plain.id, 'application');
    plain.close();
  });

  test('dotted basenames are paths, like Boot', () {
    final context = run([], ['--spring.messages.basename=i18n.messages']);
    expect(context.getMessage('hello', args: ['Ada']), 'Hello Ada');
    context.close();
  });

  // Review before 0.5.0: only the web server read
  // spring.lifecycle.timeout-per-shutdown-phase; the context's processor
  // kept Spring Framework's 10 s and destroyed beans under running
  // requests. Boot's LifecycleAutoConfiguration applies the property.
  group('LifecycleAutoConfiguration', () {
    test('the lifecycle processor has the timeout of the property, 30 s by '
        'default', () {
      var context = run([], []);
      expect(
        context.getBean<LifecycleProcessor>(),
        isA<DefaultLifecycleProcessor>().having(
          (p) => p.timeoutPerShutdownPhase,
          'timeoutPerShutdownPhase',
          const Duration(seconds: 30),
        ),
      );
      context.close();
      context = run([], ['--spring.lifecycle.timeout-per-shutdown-phase=45s']);
      expect(
        (context.getBean<LifecycleProcessor>() as DefaultLifecycleProcessor)
            .timeoutPerShutdownPhase,
        const Duration(seconds: 45),
      );
      context.close();
    });

    test('a lifecycleProcessor bean of the application wins', () {
      late DefaultLifecycleProcessor own;
      final context = run(
        [
          BeanModule('app', [
            BeanDefinition<LifecycleProcessor>(
              name: 'lifecycleProcessor',
              create: (r) => own = DefaultLifecycleProcessor(
                r.dependency<ConfigurableListableBeanFactory>(),
                timeoutPerShutdownPhase: const Duration(seconds: 3),
              ),
            ),
          ]),
        ],
        ['--spring.lifecycle.timeout-per-shutdown-phase=45s'],
      );
      expect(context.getBean<LifecycleProcessor>(), same(own));
      context.close();
    });

    test('the processor waits that long for a slow stop', () async {
      final stopped = Completer<void>();
      final context = run(
        [
          BeanModule('app', [
            BeanDefinition<_SlowStop>(
              name: 'slowStop',
              types: const [_SlowStop, SmartLifecycle, Lifecycle],
              create: (_) => _SlowStop(stopped),
            ),
          ]),
        ],
        ['--spring.lifecycle.timeout-per-shutdown-phase=300ms'],
      );
      final watch = Stopwatch()..start();
      await context.closeAsync();
      // Gave up after 300 ms, not Spring Framework's 10 s.
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(stopped.isCompleted, isFalse);
    });
  });

  group('ValidationAutoConfiguration', () {
    test('defaultValidator and methodValidationPostProcessor', () {
      final context = run([], []);
      expect(context.getBeanByName('defaultValidator'), isA<BeanValidator>());
      expect(context.getBean<Validator>(), isA<BeanValidator>());
      final processor = context.getBean<MethodValidationPostProcessor>();
      expect(processor.excludeFilters.single(const [Validated()]), isFalse);
      expect(
        processor.excludeFilters.single(const [
          ConfigurationProperties('db'),
          Validated(),
        ]),
        isTrue,
        reason: '@ConfigurationProperties beans are not proxied',
      );
      context.close();
    });

    test('backs off for an application Validator', () {
      final mine = BeanValidator();
      final context = run([
        BeanModule('app', [
          BeanDefinition<BeanValidator>(
            name: 'myValidator',
            types: const [BeanValidator, Validator],
            create: (_) => mine,
          ),
        ]),
      ], []);
      expect(context.containsBean('defaultValidator'), isFalse);
      expect(context.getBean<Validator>(), same(mine));
      expect(
        context.getBean<MethodValidationPostProcessor>().advice.validator,
        same(mine),
      );
      context.close();
    });

    test('plain form Validator beans keep defaultValidator, like Boot', () {
      final context = run([
        BeanModule('app', [
          for (final name in ['formA', 'formB'])
            BeanDefinition<FormValidator>(
              name: name,
              types: const [FormValidator, Validator],
              create: (_) => FormValidator(),
            ),
        ]),
      ], []);
      final defaultValidator = context.getBeanByName('defaultValidator');
      expect(defaultValidator, isA<BeanValidator>());
      expect(
        context.getBean<MethodValidationPostProcessor>().advice.validator,
        same(defaultValidator),
      );
      context.close();
    });

    test('two BeanValidators: method validation uses its own', () {
      final context = run([
        BeanModule('app', [
          for (final name in ['first', 'second'])
            BeanDefinition<BeanValidator>(
              name: name,
              types: const [BeanValidator, Validator],
              create: (_) => BeanValidator(),
            ),
        ]),
      ], []);
      expect(context.containsBean('defaultValidator'), isFalse);
      final used = context
          .getBean<MethodValidationPostProcessor>()
          .advice
          .validator;
      expect(used, isNot(same(context.getBeanByName('first'))));
      expect(used, isNot(same(context.getBeanByName('second'))));
      context.close();
    });
  });

  test('backs off without a bundle or with an application messageSource', () {
    final none = run([], ['--spring.messages.basename=missing']);
    // The context's own empty DelegatingMessageSource.
    expect(none.getBeanByName('messageSource'), isA<DelegatingMessageSource>());
    none.close();

    final custom = run(
      [
        BeanModule('app', [
          BeanDefinition<MyMessages>(
            name: 'messageSource',
            types: const [MyMessages, MessageSource],
            create: (_) => MyMessages(),
          ),
        ]),
      ],
      ['--spring.messages.basename=i18n/messages'],
    );
    expect(custom.getBeanByName('messageSource'), isA<MyMessages>());
    custom.close();
  });

  group('JacksonAutoConfiguration', () {
    final app = BeanModule(
      'app',
      [
        BeanDefinition<JsonModule>(
          name: 'uriModule',
          create: (_) => const JsonModule(serializers: [OrderIdSerializer()]),
        ),
      ],
      introspections: [_orderIntrospection],
    );

    test('an ObjectMapper from spring.json.* with the app classes', () {
      final context = run(
        [app],
        [
          '--spring.json.property-naming-strategy=SNAKE_CASE',
          '--spring.json.default-property-inclusion=non_null',
          '--spring.json.deserialization.fail-on-unknown-properties=true',
        ],
      );
      final mapper = context.getBean<ObjectMapper>();
      expect(
        mapper.writeValueAsString(const Order(orderId: 7)),
        '{"order_id":7}',
      );
      expect(mapper.readValue<Order>('{"order_id":8,"note":"x"}').note, 'x');
      expect(
        () => mapper.readValue<Order>('{"order_id":8,"extra":1}'),
        throwsA(isA<JsonMappingException>()),
      );
      // JsonModule beans are added.
      expect(mapper.writeValueAsString(Uri.parse('a')), '"uri:a"');
      // Jackson 3's default.
      expect(
        mapper.isEnabled(DeserializationFeature.failOnNullForPrimitives),
        isTrue,
      );
      context.close();
    });

    test('spring.json.deserialization.fail-on-null-for-primitives', () {
      final context = run(
        [app],
        ['--spring.json.deserialization.fail-on-null-for-primitives=false'],
      );
      final mapper = context.getBean<ObjectMapper>();
      expect(mapper.readValue<int>('null'), 0);
      context.close();
    });

    test('spring.json.factory.constraints.*, as Boot 4.1', () {
      final defaults = run([app], const []);
      expect(
        defaults.getBean<ObjectMapper>().streamReadConstraints,
        const StreamReadConstraints(),
      );
      defaults.close();
      final context = run(
        [app],
        [
          '--spring.json.factory.constraints.read.max-nesting-depth=2',
          '--spring.json.factory.constraints.read.max-document-length=100',
          '--spring.json.factory.constraints.read.max-token-count=50',
          '--spring.json.factory.constraints.read.max-number-length=5',
          '--spring.json.factory.constraints.read.max-string-length=40',
          '--spring.json.factory.constraints.read.max-name-length=30',
          '--spring.json.factory.constraints.write.max-nesting-depth=3',
        ],
      );
      final mapper = context.getBean<ObjectMapper>();
      expect(
        mapper.streamReadConstraints,
        const StreamReadConstraints(
          maxNestingDepth: 2,
          maxDocumentLength: 100,
          maxTokenCount: 50,
          maxNumberLength: 5,
          maxStringLength: 40,
          maxNameLength: 30,
        ),
      );
      expect(mapper.streamWriteConstraints.maxNestingDepth, 3);
      expect(
        () => mapper.readValue<Object?>('[[[1]]]'),
        throwsA(isA<JsonMappingException>()),
      );
      context.close();
    });

    test('JsonSerializer / JsonDeserializer beans (@JsonComponent)', () {
      final context = run([
        BeanModule('json', [
          // The types the generator lists for these beans.
          BeanDefinition<MoneySerializer>(
            name: 'moneySerializer',
            types: const [
              MoneySerializer,
              JsonSerializer<Money>,
              JsonSerializer<Object>,
            ],
            create: (_) => const MoneySerializer(),
          ),
          BeanDefinition<MoneyDeserializer>(
            name: 'moneyDeserializer',
            types: const [
              MoneyDeserializer,
              JsonDeserializer<Money>,
              JsonDeserializer<Object>,
            ],
            create: (_) => const MoneyDeserializer(),
          ),
        ]),
      ], []);
      final mapper = context.getBean<ObjectMapper>();
      expect(mapper.writeValueAsString(const Money(250)), '"250c"');
      expect(mapper.readValue<Money>('"99c"').cents, 99);
      context.close();
    });

    test('the mapper bean is named like Boot 4 names it', () {
      final context = run([app], []);
      expect(context.containsBean('jacksonJsonMapper'), isTrue);
      expect(context.containsBean('objectMapper'), isFalse);
      context.close();
    });

    test('spring.json.datatype.datetime.write-dates-as-timestamps', () {
      final instant = DateTime.utc(2026, 1, 1, 10);
      final context = run(
        [app],
        ['--spring.json.datatype.datetime.write-dates-as-timestamps=true'],
      );
      // Jackson 3: seconds with the fraction.
      expect(
        context.getBean<ObjectMapper>().writeValueAsString(instant),
        '1767261600.0',
      );
      context.close();
      final millis = run(
        [app],
        [
          '--spring.json.datatype.datetime.write-dates-as-timestamps=true',
          // A string that cannot be split without changing it.
          // ignore: lines_longer_than_80_chars
          '--spring.json.datatype.datetime.write-date-timestamps-as-nanoseconds=false',
          '--spring.json.datatype.datetime.write-durations-as-timestamps=true',
          '--spring.json.default-property-inclusion=non_default',
        ],
      );
      final mapper = millis.getBean<ObjectMapper>();
      expect(mapper.writeValueAsString(instant), '1767261600000');
      expect(mapper.writeValueAsString(const Duration(seconds: 2)), '2000');
      expect(mapper.inclusion, JsonInclusion.nonDefault);
      millis.close();
      // The Boot 4 key wins over the Boot 3 one.
      final both = run(
        [app],
        [
          '--spring.json.datatype.datetime.write-dates-as-timestamps=false',
          '--spring.json.serialization.write-dates-as-timestamps=true',
        ],
      );
      expect(
        both.getBean<ObjectMapper>().writeValueAsString(instant),
        '"2026-01-01T10:00:00.000Z"',
      );
      both.close();
    });

    test('unsupported spring.json.* keys are logged, not applied', () {
      final warnings = <String>[];
      final handler = SpringLog.handler;
      SpringLog.handler = (record) {
        if (record.loggerName == 'spring_boot_dart.JacksonAutoConfiguration') {
          warnings.add(record.message);
        }
      };
      addTearDown(() => SpringLog.handler = handler);
      final context = run(
        [app],
        [
          '--spring.json.date-format=yyyy',
          '--spring.json.serialization.fail-on-empty-beans=false',
          '--spring.json.property-naming-strategy=SNAKE_CASE',
          '--spring.json.time-zone=UTC',
        ],
      );
      expect(warnings, hasLength(2));
      expect(warnings[0], contains("'spring.json.date-format'"));
      expect(
        warnings[1],
        contains("'spring.json.serialization.fail-on-empty-beans'"),
      );
      context.close();
    });

    test('a named time zone fails with a clear message', () {
      expect(
        () => run([app], ['--spring.json.time-zone=Europe/Berlin']),
        throwsA(
          predicate(
            (e) =>
                e.toString().contains('Europe/Berlin') &&
                e.toString().contains('no time zone database'),
          ),
        ),
      );
    });

    test('spring.json.time-zone', () {
      final context = run([app], ['--spring.json.time-zone=+02:00']);
      final mapper = context.getBean<ObjectMapper>();
      expect(mapper.timeZone, '+02:00');
      expect(
        mapper.writeValueAsString(DateTime.utc(2026, 1, 1, 10)),
        '"2026-01-01T12:00:00.000+02:00"',
      );
      context.close();
    });

    test('spring.json.mapper.sort-properties-alphabetically=false', () {
      final context = run(
        [app],
        ['--spring.json.mapper.sort-properties-alphabetically=false'],
      );
      final mapper = context.getBean<ObjectMapper>();
      expect(mapper.sortPropertiesAlphabetically, isFalse);
      expect(
        mapper.writeValueAsString(const Order(orderId: 1)),
        '{"orderId":1,"note":null}',
      );
      context.close();
    });

    test('defaults, and backs off for an application ObjectMapper', () {
      final defaults = run([app], []);
      final mapper = defaults.getBean<ObjectMapper>();
      expect(mapper.namingStrategy, PropertyNamingStrategy.lowerCamelCase);
      expect(mapper.failOnUnknownProperties, isFalse);
      expect(
        mapper.writeValueAsString(const Order(orderId: 1)),
        '{"note":null,"orderId":1}',
      );
      expect(mapper.sortPropertiesAlphabetically, isTrue);
      defaults.close();

      final own = ObjectMapper(indentOutput: true);
      final custom = run([
        BeanModule('own', [
          BeanDefinition<ObjectMapper>(name: 'myMapper', create: (_) => own),
        ]),
      ], []);
      expect(custom.getBean<ObjectMapper>(), same(own));
      custom.close();
    });
  });
}

// A lifecycle bean whose stop never calls back.
final class _SlowStop with SmartLifecycle {
  _SlowStop(this.stopped);

  final Completer<void> stopped;
  var _running = false;

  @override
  bool get isRunning => _running;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;

  @override
  void stopWithCallback(void Function() callback) {
    // Never calls back: the processor's timeout ends the wait.
  }
}
