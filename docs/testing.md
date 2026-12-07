# Testing

`spring_boot_starter_test` lets a test start the real application, get its
beans, replace some of them with fakes, set properties for the test, and
call the controllers without a server. It runs on top of `package:test`.

Why start the application at all? A unit test that creates its objects by
hand cannot show that the config files bind, that the beans find each
other, or that a controller answers as a client expects. A test that
starts the application can, and it stays fast because the application
starts once for many tests.

Tests come in two forms, and both work the same way:

- **functions** in `main`: `springBootTest(...)`, `test(...)`, `setUp(...)`
  ([section 2](#2-tests-as-functions));
- **test classes with annotations**, the way Spring writes tests
  (sections 3 to 11). `spring_core_dart_generator` turns each class into
  the same functions ([section 15](#15-what-the-generator-writes)).

A test of repositories alone does not need the whole application: a
`@DataTest()` class starts its data beans on an in-memory database and
rolls every test back ([section 19](#19-data-tests-datatest)). A test that
needs a database, a Keycloak or any other service can start it in Docker
for the duration of the tests ([section 20](#20-containers-in-tests)).

**Flutter** apps have their own starter, `spring_boot_starter_flutter_test`
([Flutter testing](flutter-testing.md)). It is built on this one, so
everything on this page works there too; it adds widget tests that pump
widgets with the test's beans, themes and platforms.

| Spring (Java) | Here |
|---|---|
| `@SpringBootTest` on a class | `@SpringBootTest()` on a class, or `springBootTest(...)` in `main` |
| `@Autowired` field in a test | `@Autowired() late Checkout checkout;`, or `app.getBean<Checkout>()` |
| `@MockitoBean`, `@TestBean` | `@TestBean()` field, or `BeanOverride` |
| `@TestPropertySource`, `@ActiveProfiles`, `@DynamicPropertySource` | the same annotations, or `properties:`, `profiles:`, `dynamicProperties:` |
| `@Test`, `@DisplayName`, `@Nested`, `@Disabled`, `@Tag` | the same annotations, or `test(...)` and `group(...)` |
| `@BeforeEach`, `@AfterEach`, `@BeforeAll`, `@AfterAll` | the same annotations, or `setUp`, `tearDown`, `setUpAll`, `tearDownAll` |
| `@DirtiesContext` | the same annotation, or `app.markDirty()` |
| `OutputCaptureExtension` | `@CapturedOutput()` field, or `captureLogs()` |
| `ApplicationContextRunner` | `ApplicationContextRunner` |
| `@SpringBootTest(webEnvironment = RANDOM_PORT)`, `@LocalServerPort` | `@SpringBootTest(webEnvironment: WebEnvironment.randomPort)`, `@LocalServerPort()` field, or `webEnvironment:` and `app.localServerPort` |
| `@AutoConfigureMockMvc`, `MockMvc` | `@Autowired() late MockMvc mvc;`, or `app.mockMvc` |
| `src/test/resources` | `test/resources/` |
| `@DataJdbcTest`, `@AutoConfigureTestDatabase` | `@DataTest()` ([section 19](#19-data-tests-datatest)) |
| `@Rollback`, `@Commit` | the same annotations (`@DataTest` classes) |
| Testcontainers: `@Testcontainers`, `@Container`, `GenericContainer`, `PostgreSQLContainer`; Spring Boot's `@ServiceConnection` | the same annotations and `GenericContainer`; `PostgresContainer` for `PostgreSQLContainer`; all from `package:spring_boot_starter_test/containers.dart` ([section 20](#20-containers-in-tests)) |

## Contents

1. [Setup](#1-setup)
2. [Tests as functions](#2-tests-as-functions)
3. [A test class](#3-a-test-class)
4. [Which application](#4-which-application)
5. [Injecting beans](#5-injecting-beans)
6. [Replacing beans](#6-replacing-beans)
7. [Properties and profiles](#7-properties-and-profiles)
8. [Test methods](#8-test-methods)
9. [Before and after](#9-before-and-after)
10. [A fresh context: `@DirtiesContext`](#10-a-fresh-context-dirtiescontext)
11. [Groups: `@Nested`](#11-groups-nested)
12. [Logs and console output](#12-logs-and-console-output)
13. [Auto-configuration: `ApplicationContextRunner`](#13-auto-configuration-applicationcontextrunner)
14. [Matchers](#14-matchers)
15. [What the generator writes](#15-what-the-generator-writes)
16. [Build errors](#16-build-errors)
17. [Web tests: `MockMvc`](#17-web-tests-mockmvc)
18. [Differences from Spring](#18-differences-from-spring)
19. [Data tests: `@DataTest`](#19-data-tests-datatest)
20. [Containers in tests](#20-containers-in-tests)

## 1. Setup

```yaml
# pubspec.yaml
dev_dependencies:
  spring_boot_starter_test: ^0.11.2
  test: ^1.25.0
  build_runner: ^2.17.0   # already there for the application
```

Configuration and data for the tests go to `test/resources/`. During the
tests it comes first on the classpath, before `lib/resources/`, and it is
never shipped with the application (see
[Configuration, section 21](configuration.md#21-tests)):

```
test/
  resources/
    application-test.yml   # read with the 'test' profile
  checkout_test.dart
```

Test classes need `spring_core_dart_generator`, which the application
already has as a dev dependency, and `build_runner`. The generator runs
over `test/` by default with `dart run build_runner build` or `watch`.

## 2. Tests as functions

Here the whole application starts once for the test file, with a fake
payment gateway in place of the real one:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/shop.spring.dart'; // springApplication

class FakeGateway implements PaymentGateway {
  final charged = <double>[];

  @override
  String charge(double amount) {
    charged.add(amount);
    return 'fake charged $amount';
  }
}

void main() {
  final gateway = FakeGateway();
  final app = springBootTest(
    springApplication,
    args: ['--shop.name=Night Books'],
    profiles: ['dev', 'test'],
    systemEnvironment: {'SHOP_MAX_BASKET_SIZE': '25'},
    // The dev profile has several gateways; 'sandbox' is the one Checkout uses.
    overrides: [BeanOverride<PaymentGateway>(gateway, name: 'sandbox')],
  );

  test('properties from the command line and the environment', () {
    final properties = app.getBean<ShopProperties>();
    expect(properties.name, 'Night Books');
    expect(properties.maxBasketSize, 25);
  });

  test('checkout pays through the fake', () {
    app.getBean<Checkout>().pay(3);
    expect(gateway.charged, [3]);
  });
}
```

`springBootTest` registers a `setUpAll` that starts the context, a
`tearDownAll` that closes it with `closeAsync()`, and a `tearDown` that
closes it after a test that called `app.markDirty()`, so the next test
starts a new one. It returns at once: use `app` inside tests, `setUp`, or
a `setUpAll` declared after the call. Every option is listed in
[section 3](#3-a-test-class), next to its annotation.

## 3. A test class

The same test as a class:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/checkout.test.spring.dart'; // generated, in test/spring_gen/

@SpringBootTest(args: ['--shop.name=Night Books'])
@ActiveProfiles(['dev', 'test'])
@TestEnvironment({'SHOP_MAX_BASKET_SIZE': '25'})
class CheckoutTest {
  @Autowired()
  late ShopProperties properties;

  @Autowired()
  late Checkout checkout;

  @TestBean(name: 'sandbox')
  final gateway = FakeGateway();

  @Test()
  void propertiesFromTheCommandLineAndTheEnvironment() {
    expect(properties.name, 'Night Books');
    expect(properties.maxBasketSize, 25);
  }

  @Test('checkout pays through the fake')
  void pays() {
    checkout.pay(3);
    expect(gateway.charged, [3]);
  }
}

void main() => runSpringTests();
```

- **The class** holds the test's beans and its test methods. The
  annotations above it say how the application starts.
- **`main` stays.** `dart test` runs a file's `main`, and the generator
  cannot write into your file. `runSpringTests()` comes from the generated
  `test/spring_gen/checkout.test.spring.dart` and runs every test class of the
  file.
- **Plain tests** that need no context can sit next to it in `main`:

  ```dart
  void main() {
    runSpringTests();

    test('a basket starts empty', () => expect(Basket().items, isEmpty));
  }
  ```

Spring (Java):

```java
@SpringBootTest(args = "--shop.name=Night Books")
@ActiveProfiles({"dev", "test"})
class CheckoutTest {
  @Autowired ShopProperties properties;
  @Autowired Checkout checkout;
  @TestBean(name = "sandbox") PaymentGateway gateway;

  static PaymentGateway gateway() { return new FakeGateway(); }

  @Test
  void pays() { ... }
}
```

### `@SpringBootTest` options

| Option | Type | Default | `springBootTest` parameter | Spring |
|---|---|---|---|---|
| `application` | `String` | the package's only application ([section 4](#4-which-application)) | the first argument | `classes` |
| `args` | `List<String>` | `[]` | `args:` | `args` |
| `properties` | `Map<String, Object?>` | `{}` | `properties:` | `properties` |
| `resourceDirectories` | `List<String>` | `['test/resources']` | `resourceDirectories:` | the test classpath |
| `webEnvironment` | `WebEnvironment` | `WebEnvironment.mock` | `webEnvironment:` | `webEnvironment` ([section 17](#17-web-tests-mockmvc)) |

The other options have annotations of their own, so that a test reads like
Spring's:

| Annotation | On | `springBootTest` parameter | Spring |
|---|---|---|---|
| `@ActiveProfiles(['dev', 'test'])` | class | `profiles:` | `@ActiveProfiles` |
| `@TestPropertySource(properties: {...}, locations: [...])` | class | `properties:`, `propertyFiles:` | `@TestPropertySource` |
| `@TestEnvironment({'NAME': 'value'})` | class | `systemEnvironment:` | none ([section 18](#18-differences-from-spring)) |
| `@DynamicPropertySource()` | static method | `dynamicProperties:` | `@DynamicPropertySource` |
| `@ContextInitializer()` | static method | `initializers:` | `@ContextConfiguration(initializers = ...)` |
| `@TestBean()` | field | `overrides:` | `@TestBean`, `@MockitoBean` |
| `@DirtiesContext()` | class, method or `@Nested` field | `app.markDirty()` | `@DirtiesContext` |

## 4. Which application

A test class starts the application of its own package: the one generated
into `bin/<name>.spring.dart` or `lib/spring_gen/main.spring.dart`. With one
application in the package, nothing needs saying. With several (two
executables in `bin/`, say), name the entry point:

```dart
@SpringBootTest(application: 'bin/admin.dart')
class AdminTest { ... }
```

Spring names the application's class (`@SpringBootTest(classes =
AdminApplication.class)`). Here it is a path, because an annotation's
arguments must be constants and the generated `springApplication` is not
one. The generator checks that the path is an entry point with
`@SpringBootApplication` ([section 16](#16-build-errors)). The path may
point anywhere in the package, not only to `bin/` or `lib/`: a starter's
tests start an application of their own under `test/`
(`@SpringBootTest(application: 'test/app/shop_app.dart')`). Only an entry
point of `bin/` or `lib/` is chosen without a name.

## 5. Injecting beans

An `@Autowired()` field receives a bean of the application. It is set
before every test, so after a restart
([section 10](#10-a-fresh-context-dirtiescontext)) it holds the new
context's bean.

```dart
@SpringBootTest()
class OrdersTest {
  @Autowired()
  late Orders orders;                     // by type

  @Autowired()
  @Qualifier('express')
  late Shipping shipping;                 // one of several, by qualifier

  @Autowired()
  late List<PaymentGateway> gateways;     // every bean of the type, by @Order

  @Autowired()
  late ApplicationContext context;        // the context itself

  @Autowired()
  late SpringBootTestContext app;         // output, markDirty(), getBean

  @Value(r'${shop.max-basket-size}')
  late int maxBasketSize;                 // a property, converted

  @Autowired()
  late Environment environment;

  @Autowired()
  late MockMvc mvc;                       // the controllers in memory (web starter)
}
```

With the web starter, a `@LocalServerPort() late int port;` field gets
the port of the real server (`webEnvironment: WebEnvironment.randomPort`,
see [section 17](#17-web-tests-mockmvc)).

- A field must be `late`, public and not `final`: the generated code sets
  it from outside the class.
- The types are those of constructor injection. A nullable field is
  optional (`late Mailer? mailer;` stays `null` without a bean).
  `List<T>`, `Iterable<T>`, `Set<T>`, `Map<String, T>` (by bean name) and
  `ObjectProvider<T>` work too. `ApplicationContext`,
  `ConfigurableApplicationContext`, `Environment`,
  `ConfigurableEnvironment`, `SpringBootTestContext` and `MockMvc` are
  recognised by name.
- Spring also allows constructor injection in tests; here fields are the
  only way. The generated code creates the class with `Name()`, so it
  must be public, not abstract, and have an unnamed constructor without
  required parameters.
- **Superclasses:** annotated members of a superclass declared in the same
  file count, for a base class of shared beans, tests and set-up. A
  superclass in another file is not seen (the generator reads the test
  file as written), and the build warns about it.

## 6. Replacing beans

A bean that talks to something a test cannot use (a payment provider, the
wall clock, a mail server) is replaced with a field's value. Put
`@TestBean()` on a field with a value: the value replaces the
application's bean before the context starts. The real bean's definition
is removed first, so the real object is never built, and every bean that
injects it gets the value.

```dart
@SpringBootTest()
@ActiveProfiles(['dev'])
class PaymentTest {
  @TestBean(name: 'sandbox')            // replaces the bean named sandbox
  final gateway = FakeGateway();

  @TestBean()                           // replaces the only Clock
  final Clock clock = FixedClock(DateTime(2026, 1, 1));

  @TestBean()                           // no Mailer bean: adds one
  final Mailer mailer = RecordingMailer();

  @Autowired()
  late Checkout checkout;

  @Test()
  void paysThroughTheFake() {
    checkout.pay(12.5);
    expect(gateway.charged, [12.5]);
  }
}
```

Which bean is replaced, and what the generator writes for it:

| Given | Replaces | Generated |
|---|---|---|
| `name` only | the bean (or alias) with that name. The value is registered under the field's type, as in Spring (unless it is `Object`), under its runtime class, and under more types. A value created with a constructor (`FakeGateway()`, also `new` or `const`, a named constructor, a private class, an import prefix, in parentheses or followed by a cascade `..`) adds that class and all its public supertypes, as the generator registers a bean of that class, whatever the field's declared type (`types: [FakeGateway, PaymentGateway]`; a `SubGateway extends RealGateway` also stays a `RealGateway` with every interface of it; a fake `HttpClient` stays an `HttpClient`, written through `dart:io`; a private class is not written, its runtime class is added anyway). A type with a private class as a type argument cannot be written in the generated file and counts in its raw form only (`FakeRepo<_Draft>()` gives `types: [FakeRepo<dynamic>, Repo<dynamic>]`). The generator reads them from the resolved test file. Any other value (a function or static method call such as `Fakes.gateway()`, which may return any subclass, a variable), a class that cannot be resolved, or another type that cannot be written in the generated file (a function or record type argument) adds the types the replaced bean was registered under instead, except its own class (unless the field has that type); a fake that implements only some of those types fails where another is injected (create it with a constructor, or write the override with `BeanOverride.named(value, name: ..., types: [...])`, the fake's own types). | `BeanOverride.named(value, name: ...)` (`types: [...]` for a value created with a constructor), in a function that keeps the field's type as its type argument |
| `type` (with or without `name`) | the bean called `name` if given; else the only bean of `type`, or the `@Primary` one among several. The value is registered under `type` only | `BeanOverride<Type>(value)` |
| neither | the only (or `@Primary`) bean of the field's declared type. The type must be written (`final Clock clock = ...`), or the build fails | `BeanOverride<Clock>(value)` |

Without such a bean, the value is added as a new bean. Several beans of the
type and no single `@Primary` one fail the start with a `StateError` that
lists them: give a `name`.

- The field is a normal field, so the test reads its fake directly
  (`gateway.charged`), with the fake's own class.
- The value is created once, with the test class. When it holds state
  between tests, reset it in `@BeforeEach` or use `@DirtiesContext`.
- Mocks from `package:mocktail` work as values; the starter has no mocking
  library of its own (Spring ships Mockito).
- As a function: `overrides: [BeanOverride.named(gateway, name:
  'sandbox')]`, or `BeanOverride<PaymentGateway>(gateway)`.

Behaviour to know, as the code is today:

- **A misspelt `name` does not fail.** When no bean has that name, the
  value is added under it and the real bean stays. The usual symptom is
  that the real bean is still used, or that two beans of the type now
  compete.
- **With `type` (or none given), the replacement is registered under that
  one type.** If the original bean was also found under another interface,
  that interface no longer finds it.
- **Without `name` and without a bean of the type,** the value is
  registered under the type's default bean name (`Mailer` → `mailer`). If
  an unrelated bean already has that name, it is removed.

## 7. Properties and profiles

Where the test's properties come from, highest first:

1. `@DynamicPropertySource` values;
2. `@TestPropertySource(properties:)` and `@SpringBootTest(properties:)`
   (merged; on the same key, `@TestPropertySource` wins);
3. `@TestPropertySource(locations:)` files; when two files set a key, the
   later file wins;
4. command-line `args`;
5. `@TestEnvironment`, which stands in for the OS environment;
6. the config files: `test/resources/` first, then `lib/resources/`.

```dart
@SpringBootTest(properties: {'shop.name': 'Test Books'})
@ActiveProfiles(['test'])                       // application-test.yml
@TestPropertySource(
  locations: ['resources:big-shop.properties'],    // test/resources/
  properties: {'shop.max-basket-size': 100},
)
@TestEnvironment({'SHOP_CURRENCY': 'EUR'})
class ShopPropertiesTest {
  static final server = FakeServer();

  // The fake server's URL exists only once it runs.
  @DynamicPropertySource()
  static void serverUrl(DynamicPropertyRegistry registry) {
    registry.add('shop.payments.url', () => server.url); // read when used
  }

  @BeforeAll()
  static Future<void> startServer() => server.start();

  @AfterAll()
  static Future<void> stopServer() => server.stop();

  @Autowired()
  late ShopProperties shop;

  @Test()
  void readsEverySource() {
    expect(shop.name, 'Test Books');
    expect(shop.maxBasketSize, 100);
    expect(shop.currency, 'EUR');
    expect(shop.payments.url, server.url);
  }
}
```

- **`@ActiveProfiles`** sets `spring.profiles.active`, replacing the
  profiles of the config files, as in Spring. List the application's own
  profiles too when the tests need them.
- **`@TestEnvironment`** replaces the OS environment completely, so tests
  do not depend on the machine's variables. Without it the environment is
  empty.
- **`@DynamicPropertySource`** must be a static method, because it runs
  before the test class is created. It is called at every start of the
  context, and each value supplier each time the property is read, so a
  server started in `@BeforeAll` can hand over its port. A class may have
  several; all are called.
- **`@TestPropertySource(locations:)`**: a file that does not exist fails
  the start with a `StateError`.
- In `test/resources/`, an `application.yml` replaces the one in
  `lib/resources/` entirely (same path); an `application-test.yml` read
  with the `test` profile only adds to it.

## 8. Test methods

Every method with `@Test()` is a test. A method that returns a `Future` is
awaited.

```dart
@SpringBootTest()
class BasketTest {
  @Autowired()
  late Basket basket;

  @Test()                                       // name: "adds a book"
  void addsABook() => ...;

  @Test('an empty basket costs nothing')        // name given
  void emptyBasket() => ...;

  @Test()
  @DisplayName('checkout sends an email')       // JUnit's spelling
  Future<void> checkoutSendsAnEmail() async => ...;

  @Test()
  @Disabled('the payment sandbox is down')      // skipped, with the reason
  @Tag('slow')                                  // dart test --tags slow
  @TestOptions(timeout: Timeout(Duration(seconds: 5)), retry: 2)
  Future<void> paysOnline() async => ...;
}
```

| Annotation | Meaning |
|---|---|
| `@Test([name])` | a test; without a name, the method name split into words (`addsABook` → `adds a book`) |
| `@DisplayName(name)` | the test's name, the same as `@Test(name)`; it wins when both are given |
| `@Disabled([reason])` | skips the test (on the class or a `@Nested` field: every test of it), shown as skipped with the reason |
| `@Tag(name)` | a tag for `dart test --tags` / `--exclude-tags`; several allowed; on the class or a `@Nested` field for every test of it |
| `@TestOptions(timeout:, retry:, testOn:, onPlatform:)` | the other options of `test()`; on the class or a `@Nested` field for every test of it |

`package:test`'s own `@Skip`, `@Timeout`, `@Tags`, `@Retry`, `@TestOn` and
`@OnPlatform` can only annotate a whole library (`@TestOn('vm') library;`
at the top of the file still works). `@Disabled`, `@Tag` and
`@TestOptions` bring them to a single test.

Tests run in the order of the methods in the class. A test method takes
no parameters and is not static.

## 9. Before and after

```dart
@SpringBootTest()
class OrdersTest {
  @Autowired()
  late Orders orders;

  @BeforeAll()
  static Future<void> startDatabase() async { ... } // before the context starts

  @BeforeEach()
  void clear() => orders.clear();                 // the beans are injected by now

  @AfterEach()
  Future<void> report() async { ... }

  @AfterAll()
  static void stopDatabase() { ... }              // after the context closed
}
```

| Annotation | Runs | As a function |
|---|---|---|
| `@BeforeAll()` | once, before the context starts; a static method | `setUpAll` registered before `springBootTest(...)` |
| `@BeforeEach()` | before every test, after the fields were injected | `setUp` |
| `@AfterEach()` | after every test, before a `@DirtiesContext` restart | `tearDown` |
| `@AfterAll()` | once, after the context is closed; a static method | `tearDownAll` registered before `springBootTest(...)` |

Several methods with the same annotation run in the order of the class.
`@BeforeAll` and `@AfterAll` methods belong to the `@SpringBootTest`
class, not to a `@Nested` one. A returned `Future` is awaited.

## 10. A fresh context: `@DirtiesContext`

One context serves all the tests of a class, which keeps them fast. A test
that leaves beans in a state the next tests must not see (a counter, an
in-memory store, a cache) marks the context dirty. The context is closed
after that test, a new one starts before the next, and the `@Autowired`
fields are injected again.

```dart
@SpringBootTest()
class CounterTest {
  @Autowired()
  late Counter counter;

  @Test()
  @DirtiesContext()                 // a new context after this test
  void counts() {
    counter.increment();
    expect(counter.value, 1);
  }

  @Test()
  void startsAtZero() => expect(counter.value, 0);
}

@SpringBootTest()
@DirtiesContext()                   // a new context after every test
class FreshCounterTest { ... }
```

On a `@Nested` field it applies to every test of the group. As a
function: `app.markDirty()` in the test, or `setUp(app.markDirty)` for
every test.

On a class it restarts the context after each test, which Spring writes
`@DirtiesContext(classMode = AFTER_EACH_TEST_METHOD)`. Spring's default
for a class (`AFTER_CLASS`: a new context for the next class) is what
every class gets here anyway, as each class starts its own context.

## 11. Groups: `@Nested`

A field with `@Nested()` holds a class of tests that run as a `group`
inside the outer class, with the same context and beans. Use it to group
tests that share a setup, such as "with one book in the basket". The
nested class's `@BeforeEach` methods run after the outer ones.

```dart
@SpringBootTest()
class BasketTest {
  @Autowired()
  late Basket basket;

  @Nested('with one book')
  final withOneBook = WithOneBook();
}

class WithOneBook {
  @Autowired()
  late Basket basket;               // the same bean as in the outer class

  @BeforeEach()
  void addBook() => basket.add('Dune', 10);

  @Test()
  void costsItsPrice() => expect(basket.total, 10);
}
```

Spring nests inner classes (`@Nested class WithOneBook`). Dart has no
inner classes, so the group is a field holding an instance of its own
class.

- `@Disabled`, `@Tag`, `@TestOptions` and `@DirtiesContext` on the field
  (or on the nested class) apply to the whole group.
- The nested class must be declared in the test file. It may have
  `@Autowired`, `@Value` and `@CapturedOutput` fields, `@BeforeEach` and
  `@AfterEach` methods, tests and further `@Nested` fields.
- It may not have `@TestBean` fields or `@BeforeAll`, `@AfterAll`,
  `@DynamicPropertySource` and `@ContextInitializer` methods: they belong
  to the outer class, which owns the context.

## 12. Logs and console output

To check what the code logged, `captureLogs()` records what goes through
`SpringLog` during each test. Call it once in `main` or a `group`, outside
the tests; the capture is emptied before every test.

```dart
void main() {
  final logs = captureLogs();
  final app = springBootTest(springApplication);

  test('paying is logged', () {
    app.getBean<Checkout>().pay(3);
    expect(logs.messages, ['paid 3.0', 'gateway answered: fake charged 3.0']);
  });
}
```

In a test class, a `@CapturedOutput()` field does the same:

```dart
@SpringBootTest()
class CheckoutLogTest {
  @CapturedOutput()
  late CapturedLogs logs;                      // emptied before every test

  @Autowired()
  late Checkout checkout;

  @Test()
  void payingIsLogged() {
    checkout.pay(3);
    expect(logs.messages, contains('paid 3.0'));
  }
}
```

`CapturedLogs` has `records` (`SpringLogRecord` instances with level, logger and
message), `messages`, `text` (one `LEVEL [logger] message` line per
record), `atLevel(level)` (exactly that level) and `ofLogger(name)` (that
logger and the loggers below it). Records are captured after the loggers'
levels filtered them; `captureLogs(level: SpringLogLevel.debug)` sets the
global level during each test and restores it afterwards.

`app.output` is something else: the lines the application printed, such
as the failure report of a context that did not start, or the banner when
it is on. Each line is also shown when a test fails.

## 13. Auto-configuration: `ApplicationContextRunner`

A starter's auto-configuration must react to its surroundings: create a
bean by default, back off when the application declares its own, change
with a property, fail on a bad value. `ApplicationContextRunner` starts a
small context per test to check each case. There is no application and no
config file, only the modules and properties the test gives. It is used as
a function, as in Spring.

```dart
void main() {
  final runner = const ApplicationContextRunner()
      .withAutoConfiguration(springBootStarterCacheAutoConfiguration);

  test('a cache manager by default', () {
    runner.run((context) {
      expect(context, hasSingleBean<CacheManager>());
      expect(context.getBean<CacheManager>(), isA<InMemoryCacheManager>());
    });
  });

  test('spring.cache.type=none caches nothing', () {
    runner.withPropertyValues(['spring.cache.type=none']).run((context) {
      expect(context.getBean<CacheManager>(), isA<NoOpCacheManager>());
    });
  });

  test('backs off when the application declares a CacheManager', () {
    final own = InMemoryCacheManager(cacheNames: ['books']);
    // Registered before the auto-configuration, as the application's would be.
    runner.withBean<CacheManager>(() => own).run((context) {
      expect(context.getBean<CacheManager>(), same(own));
    });
  });
}
```

The runner is immutable: each `with...` method returns a new one. The
methods are `withAutoConfiguration`, `withUserConfiguration`, `withBean`,
`withBeanOverride`, `withPropertyValues`, `withSystemEnvironment`,
`withInitializer` and `withParent`; the package README
([`ApplicationContextRunner`](../framework/starters/core/spring_boot_starter_test/README.md#testing-auto-configuration-applicationcontextrunner))
describes each. Initializers run in the order they were added; their
`order` is not used.

`run` (or `runAsync` for a body that awaits) passes an
`AssertableApplicationContext`. A context that failed to start is passed
too, instead of throwing: `expect(context, hasFailed())`, or read
`startupFailure`.

## 14. Matchers

| Matcher | Passes when the context has |
|---|---|
| `hasSingleBean<T>()` | exactly one bean of type `T` |
| `hasBean<T>()` | at least one |
| `doesNotHaveBean<T>()` | none |
| `hasBeanNamed(name)` | a bean with that name or alias |
| `hasFailed([matcher])` | failed to start (`ApplicationContextRunner` only); with a matcher, the error must match it |

They take a `SpringBootTestContext`, an `AssertableApplicationContext`, or
any `ListableBeanFactory` such as an `ApplicationContext`. Beans of parent
contexts count too. On failure they list the beans found, or the reason
the context did not start.

## 15. What the generator writes

The generated files go to their own folder, `test/spring_gen/`, which mirrors
the structure of `test/`:

```
test/
  checkout_test.dart
  orders/
    basket_test.dart
  spring_gen/                          generated, do not edit
    checkout.test.spring.dart
    orders/basket.test.spring.dart
```

The `_test` suffix becomes `.test`, so `dart test` never runs a generated
file as a test of its own. Each test file gets its own generated file:
`dart test` compiles every test file separately, and a shared file would
make each of them compile all the tests (and an error in one would break
them all).

The generated file of `test/checkout_test.dart` holds `runSpringTests()`,
which writes the class out with the functions of
[section 2](#2-tests-as-functions). For the class of section 3:

```dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// Generated by spring_core_dart_generator from the @SpringBootTest classes of checkout_test.dart.

// ignore_for_file: type=lint, unused_import, unused_shown_name, duplicate_import

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';
import '../checkout_test.dart';
import 'package:spring_boot_starter_test/generated.dart' as _sbt;
import '../../bin/spring_gen/shop.spring.dart' as _app0;

/// Declares the tests of the `@SpringBootTest` classes of `checkout_test.dart`.
void runSpringTests() {
  _sbt.group('CheckoutTest', () {
    final $instance = CheckoutTest();
    final $app = _sbt.springBootTest(
      _app0.springApplication,
      args: ['--shop.name=Night Books'],
      profiles: ['dev', 'test'],
      systemEnvironment: {'SHOP_MAX_BASKET_SIZE': '25'},
      overrides: [
        _$named(_sbt.BeanOverride.named($instance.gateway, name: 'sandbox')),
      ],
    );
    _sbt.setUp(() {
      $instance.properties = $app.getBean();
      $instance.checkout = $app.getBean();
    });
    _sbt.test(
      'properties from the command line and the environment',
      () => $instance.propertiesFromTheCommandLineAndTheEnvironment(),
    );
    _sbt.test('checkout pays through the fake', () => $instance.pays());
  });
}

// The override of a @TestBean field, typed by the field: in the overrides
// list, BeanOverride.named (or BeanOverride) alone infers Object.
_sbt.BeanOverride<Object> _$named<T extends Object>(
  _sbt.BeanOverride<T> override,
) => override;
```

- **The test file is read as written**: it is resolved only for the
  class of a `@TestBean(name:)` value created with a call, and for the
  nullability of a `@TestBean` field whose type the text does not tell
  (below). The
  generated file imports what the test file imports (same prefixes,
  `show` and `hide`) plus the test file itself; relative imports, conditional ones included,
  are re-pointed from `test/spring_gen/`. So every type and constant in the
  annotations means the same there. A static constant of the class used in
  a member's annotation (`@Tag(slow)`) is written `ShopTest.slow`, and a
  private name fails the build, since another library cannot reach it.
  Annotations are recognised by name (`@Test`, also `@spring.Test` with a
  prefix). The generated names start with `$` (`$instance`, `$app`) or
  are private to the generated file (`_$named`), so they never hide one
  of the test file's.
- **Bean types are not repeated**: `$instance.checkout = $app.getBean();`
  takes `Checkout` from the field. A nullable field uses `findBean()`, a
  `List` field `getBeans()`, a `@Value` field `value(...)`.
- **`@TestBean(name:)`** becomes `BeanOverride.named`, passed through
  `_$named`: in the `overrides:` list, `BeanOverride.named` alone would
  get `Object` as its type argument, while through `_$named` it gets the
  field's type, which the replacement is registered under (as in Spring;
  not `Object`). A value created with a constructor (`= FakeGateway()`,
  `= f.FakeGateway.sandbox()`, `= _Fake()`, `= (FakeGateway()..reset())`,
  whatever the field's declared type) generates a `types:` list: that
  class and all its public supertypes, read from the resolved test file,
  as the generator registers a bean of that class (a supertype of an
  internal SDK library is written through the public one that exports
  it, `HttpClient` through `dart:io`; a private class is left out, its
  runtime class is added anyway; a type with a private class as a type
  argument is written in its raw form, `Repo<dynamic>` for
  `Repo<_Draft>`). Only a test file with such a value, or with a
  `@TestBean` field of an inferred type or of a named type without `?`
  that the file does not declare as a class (it may be a type alias), is
  resolved; the builder reads the others as syntax.
  Any other value (`= Fakes.gateway()`, a function's or static method's,
  which may return any subclass), a class that cannot be resolved or
  another type that cannot be written in the generated file gets no
  list: the replacement keeps the types of the bean it replaces except
  its own class (unless the field has that type), and adds the fake's
  class (a `FakeGateway` field replacing the `SandboxGateway` called
  `sandbox`: `getBean<SandboxGateway>()` then finds nothing). The fake
  must implement every other type of that bean then (Dart cannot check
  it at run time). A nullable `@TestBean`
  field is passed as `value ?? throw StateError(...)`: `null` fails the
  test file. That includes a field of a nullable type alias
  (`typedef MaybeMailer = Mailer?;`, from any library), read from the
  resolved file; without `name:` or `type:` such a field's override is
  `_$named(BeanOverride(...))`, typed by the value (`Mailer`), as the
  alias cannot be written without its `?`. A field of an inferred type
  (`final mailer = Fakes.maybeMailer();`) needs `name:` or `type:`,
  nullable or not (with one, an inferred nullable type is read from the
  resolved file and checked the same way); without either the build fails
  with "@TestBean field 'mailer' needs the type of the bean it replaces".
- **The application** is the package's `@SpringBootApplication` entry
  point in `bin/` or `lib/`, through its generated `springApplication`.
- **Order**: `@BeforeAll` and `@AfterAll` are declared before
  `springBootTest`, so they run before the context starts and after it
  closes. The fields are injected in a `setUp` before every test (new
  beans after a restart), then the `@BeforeEach` methods run.
- The test file and the generated file import each other, which Dart
  allows. No `part` is needed; the generated code uses only public
  members.
- Each test class becomes a `group` named after it, so
  `dart test --name` and the editor's run buttons find its tests.
- The generated file is plain code: open it to see what a test does, and
  set breakpoints in it.
- Keep `build_runner watch` running (or run `build`) before `dart test`,
  as for the application: a stale generated file runs the old tests.

## 16. Build errors

When a test class cannot be generated, the build stops with a message that
starts with the place (`test/checkout_test.dart:12:3: ...`):

| Message | Fix |
|---|---|
| `@Autowired field 'checkout' must be late and not final or static` | `@Autowired() late Checkout checkout;` (also `@Value`, `@CapturedOutput`, `@LocalServerPort`) |
| `@Autowired field 'checkout' needs its type written` | `late Checkout checkout;`, not `late var checkout;` |
| `'_checkout' is private; the generated test cannot reach it` | make it public |
| `@TestBean field 'gateway' needs a value` | `final gateway = FakeGateway();` (a static field does not count) |
| `@TestBean field 'gateway' needs the type of the bean it replaces` | `final PaymentGateway gateway = ...`, `@TestBean(type: PaymentGateway)` or `@TestBean(name: 'sandbox')` |
| `@TestBean field 'gateway' in a @Nested class` | move it to the `@SpringBootTest` class (one context) |
| `@BeforeAll method start must be static` | `static Future<void> start() ...` (also `@AfterAll`, `@DynamicPropertySource`, `@ContextInitializer`) |
| `@BeforeAll in a @Nested class: it belongs to the @SpringBootTest class` | move it to the outer class (also `@AfterAll`, `@DynamicPropertySource`, `@ContextInitializer`) |
| `@BeforeEach method before must not be static` | an instance method (also `@AfterEach`, `@Test`) |
| `@Test method pays has parameters` | test methods take none (widget tests with a `WidgetTester`: [Flutter testing](flutter-testing.md)) |
| `@ActiveProfiles on a method: it belongs to the class` | move it to the class, or write a second class (also `@SpringBootTest`, `@TestPropertySource`, `@TestEnvironment`) |
| `@Disabled on helper, which is not a @Test method` | add `@Test()` (also `@DisplayName`, `@Tag`, `@TestOptions`) |
| `@Disabled on the field x, which is not @Nested` | `@Disabled`, `@Tag`, `@TestOptions` and `@DirtiesContext` go on `@Test` methods, classes and `@Nested` fields |
| `@Nested field 'inner' needs a value` | `final inner = Inner();` |
| `@Nested field 'inner' must be created with a class of this file` | declare the class in the test file |
| `'CheckoutTest' needs a constructor without required parameters` | remove the constructor's required parameters |
| `'CheckoutTest' has no unnamed constructor` | add `CheckoutTest();` (the generated code calls it) |
| `'CheckoutTest' is abstract` | make it a concrete class |
| `'_CheckoutTest' is private` | make the class public (also a `@Nested` class) |
| `'_env' is private to the test file` | a constant used in an annotation must be public |
| `No application in this package` | a `@SpringBootApplication` entry point in `bin/` or `lib/` |
| `Several applications in this package (...)` | `@SpringBootTest(application: 'bin/shop.dart')` |
| `'bin/x.dart' is not an entry point with @SpringBootApplication` | the path of an entry point |
| `@DataTest and @SpringBootTest on one class` | keep one: the slice or the whole application (a second class for the other) |
| `@Commit needs a @DataTest class` | `@Commit` and `@Rollback` belong to `@DataTest` classes ([section 19](#19-data-tests-datatest)) |
| `@Commit on helper, which is not a @Test method` | add `@Test()` (also `@Rollback`); on a field they go on `@Nested` ones |
| `@Commit and @Rollback on the same element` | keep one of them |
| `@Container field 'db' must be static` | `@Container() static final db = ...;` (the containers start before the class is created) |
| `@Container field 'db' in a @Nested class` | move it to the test class (one context) |
| `@ServiceConnection on 'db' needs @Container` | put both on the field |
| `@Container field 'db' needs a value` | `static final db = PostgresContainer();` (or `static late`, assigned in `@BeforeAll`) |
| `test/checkout_test.dart does not import 'spring_gen/checkout.test.spring.dart'` (a warning) | add the import and `void main() => runSpringTests();` |

A missing bean is not a build error: the test fails when the context
starts, with the same report as the application (`No bean of type
Mailer`).

## 17. Web tests: `MockMvc`

With `spring_boot_starter_web`, a test calls the controllers in one of two
ways:

- **in memory, through `MockMvc`** (the default: no server starts).
  `MockMvc` runs the same handler as the server: filters, mapping,
  binding, `@Valid`, exception handlers and the `ProblemDetail` answers,
  only without the socket. It is fast and needs no free port;
- **over a real socket** on a free port, for clients that need one
  ([below](#a-real-server-webenvironment)).

As a class:

```dart
@SpringBootTest()
@AutoConfigureMockMvc()                  // optional: states the intent, as in Spring
class BookControllerTest {
  @Autowired()
  late MockMvc mvc;

  @Test()
  Future<void> findsABook() async {
    await mvc.get('/api/books/1111').andExpect(
      status: 200,
      contentType: MediaType.applicationJson,
      json: {'isbn': '1111', 'title': 'Dune'},
    );
  }

  @Test()
  Future<void> rejectsAnInvalidBook() async {
    // Empty fields fail @Valid: a 400 with a ProblemDetail body.
    await mvc
        .post('/api/books', json: {'isbn': '', 'title': ''})
        .andExpect(status: 400, contentType: MediaType.applicationProblemJson);
  }
}

void main() => runSpringTests();
```

As functions:

```dart
void main() {
  final app = springBootTest(springApplication);

  test('finds a book', () async {
    await app.mockMvc.get('/api/books/1111').andExpect(status: 200, json: containsPair('title', 'Dune'));
  });
}
```

Spring (Java):

```java
@SpringBootTest
@AutoConfigureMockMvc
class BookControllerTest {
  @Autowired MockMvc mvc;

  @Test
  void findsABook() throws Exception {
    mvc.perform(get("/api/books/1111"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.title").value("Dune"));
  }
}
```

Each call returns a `ResultActions`, which is a `Future`. Always `await`
it: a chain that is not awaited never reports a failed expectation.

### Requests and expectations

| Call | Request |
|---|---|
| `mvc.get(path, headers:, params:)` | `GET`; `params: {'q': 'dune', 'id': [1, 2]}` adds query parameters, a list sends the parameter once per element |
| `mvc.post(path, json:, body:, headers:)`, `put`, `patch` | a JSON body (`Content-Type: application/json`), or `body` (a `String` or bytes, sent as is, no content type added); `json` wins when both are given |
| `mvc.delete(path, headers:)` | `DELETE` |
| `mvc.multipart(path, files: [...], params: {...}, headers:, method:)` | a `multipart/form-data` upload, a `POST` unless `method` says otherwise, like `MockMvcRequestBuilders.multipart`; see below |
| `mvc.perform(MockRequestBuilder(HttpMethod.get, '/api/books/{isbn}', ['978-0']))` | anything else. The builder has `headers`, `params`, `cookies`, `principal`, `content(...)`, `json(...)` and `with_(postProcessor)`; each `{name}` is filled from the list, URL-encoded |
| `mvc.webSocket(path, headers:, postProcessors:)` | a WebSocket handshake in memory (see below) |

| On the result | Spring |
|---|---|
| `.andExpect(status: 201, contentType: ..., headers: {...}, body: ..., json: ...)` | `andExpect(status().isCreated())`, `content().contentType(...)`, `header().string(...)`, `content().string(...)`, `content().json(...)`; `body` and `json` take a value or a matcher (`hasLength(1)`, `containsPair(...)`) |
| `.andDo((result) => log.info(result.response.bodyText))` | `andDo(print())` |
| `await ....andReturn()` → `MvcResult` (`request`, `response`) | `andReturn()` |

`andExpect` checks only what is given. `status` must be equal; `contentType`
must be compatible (`application/json` matches
`application/json;charset=utf-8`); each header in `headers` must have
exactly that value. A failed expectation is a test failure that names the
request and shows the response (`GET http://localhost/api/books/1111:
expected status 404, got 200`). A `json:` check on a body that is not JSON
throws a `FormatException` instead.

The response is a `MockServerHttpResponse`: `statusCode`, `headers`,
`cookies`, `bodyText`, `bodyBytes`, `json`.

### Files: uploads and downloads

`mvc.multipart` sends `MockMultipartFile` instances (field name, original file
name, content type, bytes, as in Spring) and text fields (`params`) as one
`multipart/form-data` body. It goes through the same multipart parsing
and limits as on the server. A `MockMultipartFile` without a file name is
a plain part; with `application/json` it fills a `@RequestPart` object:

```dart
test('uploads a cover', () async {
  await app.mockMvc.multipart('/api/books', files: [
    MockMultipartFile('cover', 'dune.png', 'image/png', pngBytes),
    MockMultipartFile('book', null, 'application/json',
        utf8.encode(jsonEncode({'isbn': '9780441013593', 'title': 'Dune'}))),
  ], params: {'note': 'first edition'}).andExpect(status: 200);
});

test('a missing part, a file too large', () async {
  await app.mockMvc
      .multipart('/api/books', params: {'note': 'x'})
      .andExpect(status: 400, json: containsPair('detail', "Required part 'book' is not present."));
  await app.mockMvc.multipart('/api/books', files: [
    MockMultipartFile('cover', 'big.png', 'image/png', List.filled(2 * 1024 * 1024, 0)),
  ]).andExpect(status: 413);                    // above max-file-size (1MB)
});
```

`MockMultipartFile` comes with `spring_boot_starter_test`. Set the limits
for a test with `properties: {'spring.web.multipart.max-file-size':
'64KB'}`.

A download (a `Resource`, a byte stream, a `StreamingResponseBody`) is
read from `response.bodyBytes` (or `bodyText`). Headers such as `Range`
and `If-Modified-Since` are sent like any other:

```dart
test('downloads part of a cover', () async {
  final result = await app.mockMvc
      .get('/api/books/9780441013593/cover', headers: {'Range': 'bytes=0-99'})
      .andExpect(status: 206, contentType: 'image/png', headers: {'Accept-Ranges': 'bytes'})
      .andReturn();
  expect(result.response.bodyBytes, hasLength(100));

  // Asked again with the date it got: nothing changed, so no body.
  final modified = result.response.headers['Last-Modified']!;
  await app.mockMvc
      .get('/api/books/9780441013593/cover', headers: {'If-Modified-Since': modified})
      .andExpect(status: 304, body: '');
});
```

Over a real server (`WebEnvironment.randomPort`), an HTTP service
client sends files as `@RequestPart` parameters, as described in the
RestClient starter's
[HTTP service clients](../framework/starters/web/spring_boot_starter_restclient/README.md#http-service-clients).

### Server-sent events

A stream answers before it ends, so `andReturn()` completes as soon as
the headers are out. Read the events as they come, and end the stream from
the client's side:

```dart
test('streams changes', () async {
  final result = await app.mockMvc.get('/api/books/changes').andReturn();
  expect(result.response.headers.contentType, startsWith('text/event-stream'));
  final next = result.response.eventStream.firstWhere((e) => e.data != null);

  await app.mockMvc.post('/api/books', json: {'isbn': '5555', 'title': 'Vurt'});

  final event = await next;
  expect(event.id, '5555');
  expect(event.data, contains('Vurt'));         // the data as sent (JSON text)
  await result.cancel();                        // the client goes away
});
```

`response.events` holds the events written so far, `response.chunks` the
raw body from now on, and `result.completion` completes when the
application has finished the response. `SseEmitter` instances and
`application/x-ndjson` streams are read the same way.

### WebSocket endpoints

With `spring_boot_starter_websocket`, `mvc.webSocket(path)` performs the
handshake in memory, through the filters, the origin check and the
handshake interceptors. It returns the client's end of the connection;
the endpoint gets the other end:

```dart
test('echoes', () async {
  final session = await app.mockMvc.webSocket('/ws/echo/bob');
  final replies = StreamIterator(session.messages);
  session.sendMessage('hey');
  expect(await replies.moveNext(), isTrue);
  expect(jsonDecode(replies.current as String), {'text': 'bob: HEY'});
  await session.close();
});
```

A refused handshake throws a `WebSocketException` with the status and
body of the answer.

### A real server: `webEnvironment`

Some clients need a real socket: a `RestClient` or an HTTP service
client, `dart:io`'s `HttpClient`, a WebSocket client. For them the test starts the server on a
free port.

| `webEnvironment` | Spring | What starts |
|---|---|---|
| `WebEnvironment.mock` (default) | `MOCK` | no server; `MockMvc` |
| `WebEnvironment.randomPort` | `RANDOM_PORT` | the server on a free port; the context counts as started once it listens |
| `WebEnvironment.definedPort` | `DEFINED_PORT` | the server on `server.port`; the start fails when the port is taken |
| `WebEnvironment.none` | `NONE` | no server; `MockMvc` still works |

```dart
import 'dart:io' as io;

@SpringBootTest(webEnvironment: WebEnvironment.randomPort)
class ServerTest {
  @LocalServerPort()
  late int port;                          // also app.localServerPort

  @Test()
  Future<void> answersOverHttp() async {
    final client = io.HttpClient();
    final request = await client.getUrl(Uri.parse('http://localhost:$port/api/books/1111'));
    final response = await request.close();
    expect(response.statusCode, 200);
    client.close();
  }
}
```

`app.localServerPort` (and a `@LocalServerPort()` field) reads the
`local.server.port` property; without a running server it throws a
`StateError`. A server that cannot start fails the context with Spring
Boot's report. `MockMvc` works in every web environment; without the web
starter it throws a `StateError`.

### Changing every request: `RequestPostProcessor`

A `RequestPostProcessor` changes a request just before it is sent, as in
Spring. `spring_boot_starter_security/testing.dart` provides the security
ones: `user(...)`, `jwt()`, `csrf()`, `httpBasic(...)` and others. Write
your own for anything else, such as a header every request needs:

```dart
// Every request arrives as if through the HTTPS proxy of production.
final viaProxy = FunctionRequestPostProcessor(
  (request) => request..headers.set('X-Forwarded-Proto', 'https'),
);

await app.mockMvc.perform(
  MockRequestBuilder(HttpMethod.delete, '/api/books/1111')..with_(viaProxy),
).andExpect(status: 204);

// For every request of a MockMvc (DispatcherHandler comes from spring_boot_starter_web):
final mvc = MockMvc(app.getBean<DispatcherHandler>(), defaultPostProcessors: [viaProxy]);
```

The `defaultPostProcessors` run before those of the request itself.

### `ApplicationContextRunner`

The runner starts no server either: it sets
`spring.test.web-environment=mock`, so auto-configuration tests of a web
application never open a port. For a real server in a runner, add
`.withPropertyValues(['spring.test.web-environment=random-port'])`, then
`await context.getBean<WebServerStartStopLifecycle>().started` gives the
`WebServer` and its port.

## 18. Differences from Spring

- **`main` stays.** `dart test` runs `main`; a test file keeps one line,
  `void main() => runSpringTests();`.
- **Fields, not constructors**, for injection into tests, and they are
  `late`.
- **`@TestBean` takes a value**, not a factory method name or a Mockito
  mock; any object (a fake, a `mocktail` mock) works. Nothing is reset
  between tests.
- **`@TestEnvironment`** does not exist in Spring: Java tests cannot
  replace environment variables. Here a test's environment is empty unless
  given, so tests do not depend on the machine.
- **`@SpringBootTest(application:)`** is a path to the entry point, not a
  class, because annotation arguments must be constants.
- **`@Nested`** is a field holding another class: Dart has no inner
  classes.
- **One context per class**, not shared between classes with the same
  configuration (Spring's context cache). Each class starts its own;
  starting is fast, since nothing is scanned at run time: everything is
  generated.
- **Web tests** ([section 17](#17-web-tests-mockmvc)): `MockMvc` needs no
  `@AutoConfigureMockMvc` (an `@Autowired MockMvc` field or `app.mockMvc`
  always works with the web starter). Its expectations are named
  parameters with matchers instead of `status().isOk()` and
  `jsonPath(...)`. There is no `WebTestClient`, `RestTestClient` or
  `TestRestTemplate`: use a `RestClient` or `HttpClient` against
  `localServerPort`.
- **One test slice**, `@DataTest` ([section 19](#19-data-tests-datatest)).
  There is no `@WebMvcTest` yet; use `ApplicationContextRunner` for a part
  of the configuration.

## 19. Data tests: `@DataTest`

A repository test needs the repositories, a database and a clean slate for
every test, not the services, controllers and runners above them.
`@DataTest()` (from `spring_boot_starter_data`) starts exactly that, the
way Spring's `@DataJdbcTest` does:

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/book_repository.test.spring.dart'; // generated

@DataTest()
class BookRepositoryTest {
  @Autowired()
  late BookRepository books;

  @BeforeEach()
  Future<void> seed() async {                 // in the test's transaction
    await books.save(Book(title: 'Dune', year: 1965));
  }

  @Test()
  Future<void> findsABookByItsTitle() async {
    await books.save(Book(title: 'Emma', year: 1815));
    expect(await books.findByTitle('Emma'), hasLength(1));
  }                                           // rolled back

  @Test()
  Future<void> startsWithTheSeedOnly() async {
    expect(await books.count(), 1);           // no 'Emma' from the test before
  }
}

void main() => runSpringTests();
```

Spring (Java):

```java
@DataJdbcTest
class BookRepositoryTest {
  @Autowired BookRepository books;

  @BeforeEach void seed() { books.save(new Book("Dune", 1965)); }

  @Test void findsABookByItsTitle() { ... }   // @DataJdbcTest is @Transactional
}
```

The class is written like a `@SpringBootTest` one: `@Autowired()` fields,
`@Test()` methods, `@BeforeEach`, `@Nested`, `@ActiveProfiles`,
`@TestPropertySource`, `@TestBean` and the rest of sections 3 to 12 work
the same. A class has `@SpringBootTest()` or `@DataTest()`, not both.

The application needs `spring_boot_starter_data` and, for the in-memory
database, `sqlite3` among its dependencies; `spring_boot_starter_test` and
`build_runner` are dev dependencies as before.

### What the context holds

- **The data beans of the application**: its repositories, the
  `EntityIntrospections` bean that describes its entities, the driver bean
  the generator writes for `sqlite3`, the beans of the types the starter
  looks up or replaces (`DataSource`, `PlatformTransactionManager`,
  `TransactionTemplate`, `JdbcTemplate`, `NamedParameterJdbcTemplate`,
  `JdbcClient`, `DataStore`, `NamingStrategy`, `AuditorAware`,
  `DateTimeProvider`, `RepositoryFactory`...), and the class that carries
  `@EnableDataAuditing`. For a `@Bean` method that makes one of those
  beans, its configuration class comes along (the other `@Bean` methods of
  it do not).
- **The auto-configuration of the starter**, plus the core one and logging.
  That of other starters (web, cache, security, scheduling...) is left out.
  The starter's own is added when the application does not have it (the
  application of a starter's own tests).
- **Nothing else of the application**: services, controllers, runners,
  listeners, aspects and other components are not in the context. As in
  Spring, a bean that is left out is simply absent: an `@Autowired() late
  Library? library;` field stays `null`, and a kept bean that needs one
  fails the start with the usual report (`No bean of type ...`).
- **`include`** adds beans of the application by the type of their class:
  `@DataTest(include: [Library, ShopConfig])`. A configuration class
  brings all its `@Bean` methods. A type no bean has fails the start.

The generator writes the slice as calls, and the context decides what to
keep when it starts, from the types each bean is registered under (the
generator wrote them at build time). The beans are removed after the
modules are read, so their conditions (`@ConditionalOnProperty`...) were
decided with the whole application. What `@Import` registrars or other
code add at start, and what `@TestBean` adds, is not judged.

### The database

When the application configures a SQL database, `@DataTest` replaces it
with an **in-memory SQLite database** before the context starts
(Spring's `@AutoConfigureTestDatabase`, which replaces by default):

| Property | Set to | Why |
|---|---|---|
| `spring.datasource.url` | `sqlite::memory:` | the database lives as long as its connection |
| `spring.datasource.driver` | `sqlite3` | whatever the configuration named |
| `spring.datasource.pool.max-size` | `1` | each SQLite connection has an in-memory database of its own, and the SQLite that the `sqlite3` package bundles has no shared cache, so a second connection would see none of the tables |
| `spring.datasource.pool.min-idle`, `idle-timeout`, `max-lifetime` | `0`, `0`, `0` | the pool never closes the one connection and loses the data |

Every other setting stays. The same happens to each
`spring.datasources.<name>.url`. Without a configured database nothing is
replaced: the repositories use the in-memory store, as in the application.

- **`@DataTest(replaceDatabase: false)`** keeps the configured database,
  for one a container started, say. The tests still roll back.
- **The `sqlite3` driver is required** to replace a database: without it
  the start fails and says so (Spring fails the same way without an
  embedded database).
- **The application's own `DataSource` bean** (one the properties do not
  describe) is not replaced.
- **One connection means one task at a time.** A test runs in one
  transaction on that connection, which is all it needs. Code that starts a
  transaction of its own (`Propagation.requiresNew`) waits for a second
  connection and fails after `spring.datasource.pool.connection-timeout`
  (30 seconds). Test such code with `replaceDatabase: false` on a database
  with several connections.

### The schema

The schema comes from where it comes from in the application:

- **migrations** (`lib/resources/db/migration/`) are applied to the
  in-memory database, and the entities are validated against the result;
- **SQL scripts** (`schema.sql`, `data.sql`) run, as Spring Boot runs them on
  an embedded database;
- **without either**, the tables are created from the entities
  (`spring.data.jdbc.schema=create`), unless the property is set.

### The transaction

Each test runs in a transaction of **every** `PlatformTransactionManager` its
repositories write through, which are rolled back at its end: the primary
database's (a JDBC manager), the in-memory store's (a repository with
`@UseStore('memory')`, or all of them without a database) and those of the
named databases (`@UseDataSource`). The repositories, `TransactionTemplate`
and `@Transactional` methods join the one of their store, so tests never see
each other's data, whichever store it is in.

- `@BeforeEach` and `@AfterEach` methods (those of `@Nested` classes too)
  run **inside** the transaction, as in Spring: what a `@BeforeEach` seeds
  is rolled back with the test. `@BeforeAll` and `@AfterAll` run outside.
- **`@Commit()`** (or `@Rollback(false)`) on a test, a class or a `@Nested`
  group commits instead; the innermost one wins, and `@Rollback()` on a test
  of a committing class rolls it back. The data stays for the tests after
  it, so clean up in `@AfterEach` or in a later test. A **failing test is
  rolled back** even then, so a failure leaves nothing behind (Spring would
  commit).
- **`@DataTest(transactionManager: 'archive')`** runs the tests in the
  transaction of that one manager (its bean name or qualifier, as in
  `@Transactional(transactionManager: ...)`) and no other: the repositories
  of the other databases write for real, so clean up after them. A name no
  manager has fails the test with a `StateError` that says so.
- **`@Transactional(transactionManager: 'archive')` on a test method** picks
  the manager of that one test (Spring's `@Transactional(transactionManager =
  ...)` on a test method); on a `@Nested` group or a test class it picks it
  for the tests inside. The innermost one that names a manager wins, then
  `@DataTest(transactionManager:)`; `@Transactional()` without a name keeps
  the choice of the outer level. The other attributes of `@Transactional` do
  nothing on a test (the transaction is the test's own; use `@Commit` /
  `@Rollback` for its end). Without any, the test runs in a transaction of
  every manager, as before.
- Callbacks that wait for a commit (`afterCommit`) run only for tests that
  commit.
- Work the test starts and does not await cannot use the transaction after
  it ended; it fails with an `IllegalTransactionStateException`.

### Options

| Option | Default | Spring |
|---|---|---|
| `application` | the package's only application ([section 4](#4-which-application)) | `classes` |
| `args` | `[]` | |
| `properties` | `{}` | `properties` |
| `resourceDirectories` | `['test/resources']` | the test classpath |
| `include` | `[]` | `@Import`, `includeFilters` |
| `replaceDatabase` | `true` | `@AutoConfigureTestDatabase(replace = ...)` |
| `transactionManager` | `''` (every manager the repositories use); a test method, `@Nested` group or class overrides it with `@Transactional(transactionManager: ...)` | `@Transactional(transactionManager = ...)` |

### As functions

`DataTestSetup` and `runInTestTransaction`, from
`package:spring_boot_starter_data/testing.dart`, are what the generated
code calls:

```dart
import 'package:spring_boot_starter_data/testing.dart';

void main() {
  final data = DataTestSetup(springApplication);
  final app = springBootTest(
    springApplication,
    properties: data.properties,        // other starters' auto-configuration out
    initializers: [data.initializer],   // database replaced, beans left out
  );

  test('finds a book', () => runInTestTransaction(app.context, () async {
    final books = app.getBean<BookRepository>();
    await books.save(Book(title: 'Dune', year: 1965));
    expect(await books.findByTitle('Dune'), hasLength(1));
  }));                                  // rollback: false commits
}
```

Call `data.properties` first in the map, so your own properties can still
replace it. The generated file holds, for the class above (shortened):

```dart
_sbt.group('BookRepositoryTest', () {
  final $instance = BookRepositoryTest();
  final $slice = _data.DataTestSetup(_app0.springApplication);
  final $app = _sbt.springBootTest(
    _app0.springApplication,
    properties: $slice.properties,
    initializers: [$slice.initializer],
  );
  _sbt.setUp(() { $instance.books = $app.getBean(); });
  _sbt.test(
    'finds a book by its title',
    () => _data.runInTestTransaction(
      $app.context,
      () => $instance.findsABookByItsTitle(),
      before: [() => $instance.seed()],
    ),
  );
  ...
});
```

`package:test` runs `setUp`, the test and `tearDown` as separate steps, so
they cannot share a transaction: `runInTestTransaction` calls the
`@BeforeEach` and `@AfterEach` methods itself, inside it. The generated file
imports the data starter's library by its URL (`as _data`), so the starters
never depend on each other.

### Differences from Spring

- **Not `@Transactional`**: a `@DataTest` class is transactional by itself,
  and `@Commit` and `@Rollback` are the only controls. There is no
  `@Transactional` on a test class or method; the transaction manager is
  chosen with `@DataTest(transactionManager:)` (all the managers of the
  repositories are used without it), for the whole class, not per test.
- **The slice is decided from the bean's types**, not by a component scan
  with filters: the beans of the starter's extension points are in, the
  rest is out, and `include` adds. Spring excludes `@Configuration` classes
  from a slice; here the configuration class of a data bean stays.
- **Replacement is by property**: the database the properties describe
  becomes an in-memory SQLite one. An embedded H2 or Derby does not exist
  here, and `sqlite3` is the only database it can use.
- **A failing test is rolled back** even with `@Commit`.

## 20. Containers in tests

A test of a repository wants the database the application will use, not a
fake of it; a test of the security wants a Keycloak. Docker has both. With
the containers of `package:spring_boot_starter_test/containers.dart` a test
starts what it needs, the application is wired to it by itself, and the
containers are removed afterwards, on any image, as with Spring Boot's
Testcontainers support:

```dart
import 'package:spring_boot_starter_test/containers.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

@SpringBootTest()
@Testcontainers()
class BookRepositoryTest {
  // Started once for the class, before its context, and removed after it:
  // its URL, user and password become spring.datasource.* of the context.
  @Container()
  @ServiceConnection()
  static final postgres = PostgresContainer('postgres:17-alpine');

  // Any image: wait for a log line, an HTTP answer or a port, copy files in.
  @Container()
  static final keycloak = GenericContainer('quay.io/keycloak/keycloak:26.8')
      .withCommand(['start-dev', '--import-realm'])
      .withCopyFile('../example/keycloak/neon-realm.json',
          '/opt/keycloak/data/import/neon-realm.json')
      .withExposedPorts([8080])
      .waitingFor(Wait.forHttp('/realms/neon').forStatusCode(200));

  // Runs when the context starts, after the containers did.
  @DynamicPropertySource()
  static void properties(DynamicPropertyRegistry registry) => registry.add(
    'spring.security.oauth2.client.provider.keycloak.issuer-uri',
    () => '${keycloak.baseUrl(8080)}/realms/neon',
  );

  @Autowired()
  late BookRepository books;

  @Test()
  Future<void> savesAndFinds() async { /* ... */ }
}

void main() => runSpringTests();
```

Spring (Java), the same test with Testcontainers:

```java
@SpringBootTest
@Testcontainers
class BookRepositoryTest {
  @Container @ServiceConnection
  static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17-alpine");

  @Container
  static GenericContainer<?> keycloak = new GenericContainer<>("quay.io/keycloak/keycloak:26.8")
      .withCommand("start-dev", "--import-realm")
      .withCopyFileToContainer(MountableFile.forHostPath("../example/keycloak/neon-realm.json"),
          "/opt/keycloak/data/import/neon-realm.json")
      .withExposedPorts(8080)
      .waitingFor(Wait.forHttp("/realms/neon").forStatusCode(200));

  @DynamicPropertySource
  static void properties(DynamicPropertyRegistry registry) {
    registry.add("spring.security.oauth2.client.provider.keycloak.issuer-uri",
        () -> "http://" + keycloak.getHost() + ":" + keycloak.getMappedPort(8080) + "/realms/neon");
  }
  ...
}
```

The library is `containers.dart`, a library of its own: it needs `dart:io`
(there is nothing for the web), and its `Container` annotation would clash
with Flutter's widget of that name in widget tests. Flutter apps have no
Docker.

### Containers of a test class

- **`@Container()`** marks a `static` field holding a `GenericContainer` or
  a module. The containers start in the order of the fields, before the
  `@BeforeAll` methods and the context, and are removed after the context
  closed and the `@AfterAll` methods ran. One container serves all the
  tests of the class. A container per test (an instance field) is not
  supported: the context needs the containers before the first test.
- **`@ServiceConnection()`** on a `@Container` field puts the container's
  connection properties into the context's *dynamic properties*, the
  property source that wins over `properties:`, the config files and the
  environment (a `@DynamicPropertySource` method runs after them and can
  change one). `PostgresContainer` sets `spring.datasource.url`,
  `username` and `password`; `KeycloakContainer` sets
  `spring.security.oauth2.resourceserver.jwt.issuer-uri` and
  `spring.security.oauth2.client.provider.<id>.issuer-uri`. A container of
  your own does it by implementing `ServiceConnectionProperties` (a
  `Map<String, String> get connectionProperties`). This package does not
  depend on the data or security starters: the properties are strings.
- **`@DynamicPropertySource`** methods run each time the context starts, so
  after the containers: `keycloak.baseUrl(8080)`, `host` and
  `mappedPort(...)` are known there.
- **`@Testcontainers()`** is optional, as in Spring. It only sets what
  happens without Docker.
- **Without Docker** the whole class is skipped, with the reason (no
  Docker socket found). With the environment variable
  `CONTAINERS_REQUIRED=true` it fails instead (CI sets it, so a missing
  Docker never goes unnoticed), and so does
  `@Testcontainers(disabledWithoutDocker: false)`. The check looks for the
  daemon's socket when the tests are declared, so a daemon that is down
  behind a stale socket fails the start of the containers rather than
  skipping.
- **`@DataTest` works the same**: `@DataTest(replaceDatabase: false)` with a
  `@ServiceConnection` `PostgresContainer` runs the repositories on that
  PostgreSQL, with the migrations applied and every test rolled back:

  ```dart
  @DataTest(replaceDatabase: false)
  class BookRepositoryTest {
    @Container()
    @ServiceConnection()
    static final postgres = PostgresContainer('postgres:17-alpine');
    // ...
  }
  ```

In a test written as functions, `TestContainers` does what the generated
code does:

```dart
void main() {
  final postgres = PostgresContainer();
  final containers = TestContainers({'postgres': postgres},
      serviceConnections: {'postgres'});
  setUpAll(containers.start);
  tearDownAll(containers.stop);
  final app = springBootTest(
    springApplication,
    dynamicProperties: containers.registerConnections,
  );
  // ...
}
```

and `skip: TestContainers.skipReason()` skips a `group` or `test`.

### `GenericContainer`

Any image. The methods return the container, so they chain (on a module
use cascades, `..withReuse(true)`, to keep its type):

| Method | Does |
|---|---|
| `withEnv(name, value)`, `withEnvironment(map)` | environment variables |
| `withCommand(list)`, `withEntrypoint(list)` | replace the image's command or entry point |
| `withExposedPorts([5432])` | publish the ports on random free ports of the host (the loopback interface only, so a test database is not open to the network) |
| `withCopyFile(hostPath, containerPath)`, `withCopyContent(text, containerPath)` | files copied in before the start (a tar archive, written by hand, so nothing is mounted) |
| `withLabel(name, value)` | a label |
| `withHealthCheck(['CMD-SHELL', 'pg_isready'])` | a health check of the container's own, for images without one |
| `waitingFor(strategy)` | when it counts as ready |
| `withStartupTimeout(duration)` | 60 s by default; the image pull is not counted |
| `withReuse(true)` | keep it for the next run |
| `withNetwork(network)`, `withNetworkAliases(['db'])` | put it on a `Network` of the run, where the other containers of it reach this one by these names and the ports it listens on |
| `withExtraHost(host, address)` | a line of the container's hosts file; `host-gateway` is the machine the daemon runs on |

`start()` pulls the image when it is missing, creates the container, copies
the files, starts it and waits; `stop()` removes it. `host` (`127.0.0.1`
for a local daemon), `mappedPort(5432)`, `baseUrl(8080)`, `getLogs()` and
`execInContainer([...])` are there once it started. When it does not become
ready the container is removed and a `ContainerLaunchException` says why,
with the last lines it printed.

**Wait strategies** (`Wait`): `forListeningPort()` (the default: every
published port accepts a connection and keeps it, which tells a listening
server from Docker Desktop's port forwarder that accepts and drops),
`forLogMessage(regex, times)` (a line of standard output or error),
`forHttp(path)` with `.forStatusCode(200)`, `.forPort(8080)`,
`.forStatusCodeMatching(...)`, `.usingTls()`, `forHealthcheck()` and
`forAll([...])`. A container that exits while the strategy waits fails the
start at once, with its exit code.

**Modules**: `PostgresContainer([image])` (database, user and password
`test`; `withDatabaseName`, `withUsername`, `withPassword`,
`withInitScript`; `jdbcUrl` is `postgresql://host:port/db` and `url` has the
credentials in it, both in the form `spring_boot_starter_data` reads) and
`KeycloakContainer([image])` (admin `admin`/`admin`, `withAdminCredentials`,
`withRealmImport(hostPath)` for a realm export, `issuerUri`, `authServerUrl`,
`withProviderId`). There is no `RedisContainer`: `GenericContainer` covers
it.

### The Docker client

There is no package behind it, in line with the dependency rule
([dependencies](dependencies.md)): `DockerClient` speaks the Docker Engine
API over the daemon's Unix socket (or `tcp://`) with `dart:io`'s
`HttpClient`: `ping`, `version`, `imageExists`, `pullImage`,
`createContainer`, `putFiles`, `startContainer`, `containerLogs` (the
daemon's multiplexed frames split into lines), `inspectContainer`, `exec`,
`listContainers`, `stopContainer` and `removeContainer`. An error carries
the daemon's message (`DockerException`); no daemon is a
`DockerUnavailableException`. The daemon is found as the `docker` command
finds it: `DOCKER_HOST` (`unix:///path`, `tcp://host:2375`), else the first
of `/var/run/docker.sock`, Docker Desktop's `~/.docker/run/docker.sock`,
Colima's `~/.colima/default/docker.sock`, Rancher Desktop's
`~/.rd/docker.sock` and `$XDG_RUNTIME_DIR/docker.sock`. Windows' named
pipe is not supported yet (`DOCKER_HOST=tcp://localhost:2375` works), nor
is TLS to a remote daemon, nor private registries (pull the image
beforehand: `docker login`, `docker pull`).

### Cleanup that survives a crash

Every container carries the labels `org.testcontainers=true`,
`org.testcontainers.lang=dart` and `org.testcontainers.sessionId=<run id>`,
and is removed by `stop()` when its class is done. If the process dies
before that (`kill -9`, a crash, Ctrl+C), the reaper does it: Testcontainers'
own `testcontainers/ryuk` image, started before the first container of a
run. The run connects to its TCP port, sends `label=org.testcontainers.sessionId=<id>`,
and keeps the connection open; when it drops, Ryuk removes every container
with the label ten seconds later, and exits. A run is one isolate, which is
one test file under `dart test`, so each file with containers has its own
Ryuk. The connection closes when the last container is stopped, and a later
start reconnects.

- `TESTCONTAINERS_RYUK_DISABLED=true` switches the reaper off (the containers
  are still labelled and removed by `stop()`); if Ryuk cannot start (a daemon
  that cannot bind-mount its socket), the error says so.
- `TESTCONTAINERS_RYUK_CONTAINER_IMAGE` names another image than
  `testcontainers/ryuk:0.14.0`.

### Reuse between runs

`withReuse(true)` keeps a container alive after the tests, to be found again
by the next run: for fast iterations on a laptop. It is found by a hash of
its configuration (image, environment, command, entrypoint, ports, health
check, files and labels), carries no run id (so the reaper leaves it), and `stop()` does
not remove it. It is off when the `CI` environment variable is set. Remove
what was kept with
`docker rm -f $(docker ps -aq --filter label=org.testcontainers.reuse.hash)`.
The data in it survives, so tests must clean up after themselves.

### Containers that talk to each other

A container reaches the host's published ports, not another container.
For two that must talk (an API and its database), put them on a `Network`:

```dart
static final network = Network.newNetwork();

@Container()
static final database = PostgresContainer('postgres:17-alpine')
    .withNetwork(network)
    .withNetworkAliases(['db']);

@Container()
static final api = GenericContainer('postgrest/postgrest:v12.2.3')
    .withNetwork(network)
    .withEnv('PGRST_DB_URI', 'postgres://test:test@db:5432/test')
    .withExposedPorts([3000]);
```

Inside the network the database is `db:5432`: its alias and the port it
listens on. The test itself still uses `mappedPort`. The network is
created when its first container starts and is removed with the run's
containers (by the reaper too, when the process is killed);
`network.close()` removes it sooner. A container kept with `withReuse`
cannot be on one.

Spring (Java): `Network.newNetwork()`, `withNetwork`, `withNetworkAliases`
of Testcontainers.

### Differences from Testcontainers and Spring

- **`containers.dart` is its own import**, not part of
  `spring_boot_starter_test.dart` (the `Container` name, `dart:io`).
- **Static fields only** for `@Container`; no per-test containers.
- **Skipped without Docker by default**; Spring's `@Testcontainers` fails
  unless `disabledWithoutDocker = true`. `CONTAINERS_REQUIRED=true` is the
  switch for CI.
- **No `withCreateContainerCmdModifier`**: the settings above are what there
  is, plus `DockerClient` for the rest. No Docker Compose module, no
  `RedisContainer`, `MongoContainer`... yet.
- **Ports are published on the loopback interface** of a local daemon.
- **The fluent methods return `GenericContainer`**, not the module's own
  type: Dart has no self type. Use cascades on a module.
- **Not yet**: Windows' named pipe, Docker Compose support for development
  (`spring-boot-docker-compose`), and the Keycloak end-to-end tests of the
  security starters, which still expect a Keycloak started by hand.

### Running the tests of the containers

The tests that start containers are tagged `docker`: `dart test -t docker`
runs them, and without Docker they are skipped. CI runs them in their own
job with `CONTAINERS_REQUIRED=true`. The data starter's tests tagged
`postgres` run on `SPRING_TEST_POSTGRES_URL` when it is set (CI's service
container) and otherwise on a `PostgresContainer` each test file starts.
