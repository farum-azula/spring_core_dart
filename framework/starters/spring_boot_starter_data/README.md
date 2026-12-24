# spring_boot_starter_data

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-boot-starter-data](https://farum-azula.org/components/spring-boot-starter-data)

> **First release.** Repositories run in memory (with transactions and
> locks) or on SQLite and PostgreSQL from properties. What is planned next
> is in
> [the roadmap](https://github.com/farum-azula/spring_dart/blob/main/roadmap/spring_boot_starter_data.md).

Spring Data for [`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart)
applications: describe an aggregate with `@Table`, declare a repository
interface, and the generator writes its implementation, derived queries
included.

The model is Spring Data JDBC's, not JPA's: an aggregate is loaded and
saved whole, `save` writes at once, and other aggregates are referenced by
id. There is no persistence context, no lazy loading and no proxy of
entities.

```dart
@Table('books')
class Book {
  Book({this.id, required this.title, this.year});

  @Id()
  int? id;
  String title;
  int? year;

  @Version()
  int version = 0;
}

// No annotation needed: extending a repository interface is enough.
abstract interface class BookRepository
    implements
        ListCrudRepository<Book, int>,
        ListPagingAndSortingRepository<Book, int> {
  Future<List<Book>> findByTitleContainingIgnoreCase(String text);
  Future<Page<Book>> findByYearGreaterThan(int year, Pageable page);
  Future<int> countByYearBetween(int from, int to);
}
```

`save` inserts a new entity and updates an existing one, and the rule is
Spring Data's. With a `@Version`, the entity is new when the version is
`null`, or `0` for a version that cannot be null (`int version = 0`, Java's
primitive `long`); a nullable `int? version` (Java's `Long`) is new only when
`null`, so a row stored at version `0` (by a SQL script, or by a Spring Data
JDBC application) is updated, not inserted again. A `DateTime` version is new
when `null`. Without a version, an entity is new when its id is `null`.

The build parses the method names and checks them against the entity: a
name the entity does not support (`findByTitel`) is a build error, not a
startup one (`No property 'titel' found for type 'Book'; did you mean
'title'?`). The generated class extends `SimpleRepository` (the CRUD,
sorting and paging methods) and writes only what the interface declares:
a constant `PartTree` and one call for each derived query, a constant
`QueryMethod` for each `@Query` method. At startup the repository checks what
the build cannot know: its store and data source, its entity, the
`${property}` placeholders and the expressions of its `@Query` texts.

## `@Query`, checked by the build

```dart
abstract interface class BookRepository
    implements ListCrudRepository<Book, int> {
  @Query('select {Book.title} from {Book} where {Book.authorId} = :authorId')
  Future<List<String>> titlesOf(int authorId);

  @Query('select b.title, a.name as author_name from books b '
      'join authors a on a.id = b.author_id where b.year > :year')
  Future<Page<BookCard>> cards(int year, Pageable page);

  @Modifying()
  @Query('update books set year = year + 1 where year > :year')
  Future<int> shift(int year);
}
```

What can be checked without running is checked by the build, and every
problem of the interface is one build error:

- the method against its annotation: it returns a `Future` or a `Stream`; a
  `Page` or `Slice` has a `Pageable`; `@Modifying` returns `int`, `bool` or
  nothing and has no `rowMapper` or `Pageable`; `void` needs `@Modifying`;
  `countQuery` is for a `Page`; a `rowMapper` or `resultSetExtractor` is a
  function of a `JdbcRow` or a `JdbcResult`; no `@Lock`; the rows can become
  the result: the entity, a class of yours (the generator describes it), a
  column type or a `Map<String, Object?>`;
- the text: each `:name` is a parameter of the method, a plain `?` and a
  `#{...}` other than `#{#entityName}` are refused;
- the `:#{expression}` values (SpEL). The build compiles each one it can to
  Dart, a function of the arguments, so a mistake is a build error with a
  suggestion and nothing is interpreted at run time:

  ```dart
  @Query('select * from books where title = :#{#book.title}')
  Future<List<Book>> sameTitle(Book book);
  // generated: expressions: [(arguments, context) => (arguments[0] as Book).title]

  @Query('select * from books where title = :#{#book.titel}')
  // BookRepository.sameTitle: the expression :#{#book.titel} is invalid:
  //   No property 'titel' on type 'Book'; did you mean 'title'?
  ```

  The variables are `#name` of each parameter, `#p0` and `#a0`, `#root` (the
  list of the arguments), `#entityName` and `#methodName`; `@bean` is a bean
  of the application and `@environment.getProperty(key, default)` the
  environment; bare names come from the extensions (with Spring Security,
  `authentication`, `principal`, `hasRole(...)`: see below). An unknown
  `#variable`, a wrong call and a syntax error are build errors too. A
  member of a value that can be null, read without `?.`, is compiled with a
  null check: a `null` there fails the call with the interpreter's error
  (EL1007E), as without the build.
  A property of a value the build sees as `Object` (`principal.username`)
  is read by its name through the interpreter's property accessors.
  What the compiler leaves alone (`T(...)`, `new`, selection, `matches`,
  `instanceof`, Java-style `size()`, a method of `Object`) is interpreted at
  run time, and only the arguments of such a method are described for it
  (`@Introspected()` on their classes always does);
- the entity placeholders: `{Book}` is the quoted table of the entity `Book`
  and `{Book.authorId}` the quoted column of its property (`author_id`;
  the naming strategy, `@Table` and `@Column` decide, at run time, through
  the mapping). `Book` must be a `@Table` class of the application and
  `authorId` a stored property (not `@Transient`, not a `@MappedCollection`).
  The column is not qualified: write `b.{Book.authorId}` in a join;
- misspelled names. The build knows the tables and columns of the entities
  and of the migrations and init scripts in `lib/resources/`
  (`db/migration/V*__*.sql`, `R__*.sql`, `schema.sql`: `create table`,
  `alter table` to add, rename or drop a column or rename the table, `drop
  table`, `create view` with its select list, in the order they run). A
  table after `from`, `join`, `update`, `into` or `delete from`, a qualified
  `alias.column` and an unqualified column that it does not know, when it
  knows a close name, is an error:

  ```text
  Invalid repository BookRepository:
    - BookRepository.cards: b.titel: no column titel in books, did you mean 'title'?
  ```

  The rule is made to say nothing when unsure: a name nothing is close to is
  left alone (another schema's table, a function, a word of your database),
  as are the columns of a table or view the build only partly understands, of
  a `select *` and of a `${placeholder}` table; keywords, functions, aliases
  (of tables, columns and CTEs), casts and quoted text are never names. When
  the application declares its own `NamingStrategy` bean, the names derived
  from entities are not known to the build. It reads
  `spring.sql.migration.locations` and `spring.sql.init.schema-locations`
  from `application.properties`, `application.yml` and `application.yaml`
  (`resources:` only; any other location turns the check off, and so does a
  profile file or a profile-specific YAML document that sets them, a
  `spring.config.import` or the settings of a named data source). With
  `{vendor}` in a location, the migrations of each database are an
  alternative: a column of any of them is known. A name of one or two
  characters is never taken for a typo. A `{Entity}` that is no `@Table`
  class of the application, and close to none, is left to the start up (an
  entity of another package the repository's library can see is written
  through it).

### The current user and names of your own: `EvaluationContextExtension`

An `EvaluationContextExtension` bean (spring_core_dart's, the one way to add
names to the framework's SpEL: the cache keys, method security and the rate
limit keys read them too) gives the `:#{...}` expressions of every query (a
`@Query`, a store's own query such as `@PostgrestQuery`) names of its own: the `properties` a bare `name` reads, the `functions` a bare
`name(...)` calls, and a `rootObject` whose properties and methods are bare
names too. A bare name is looked for in the extensions first, then among
the arguments' list (`#root`); the extension's id reaches it alone
(`security.principal`), before any property of that name. Of two
extensions that give a name, the one sorted later answers it, as in Spring
Data: the extensions are sorted by their order (`Ordered`, `@Order`, then
the order of their beans) and asked from the last. Where the order must not
decide, the expression names the one it means by its id.

With Spring Security in the application (`spring_security_core`, which
`spring_boot_starter_security` brings), its auto-configuration registers
its extension, the bean `securityEvaluationContextExtension`, and the build
compiles the expressions that use it: a query reads the current user with
the names of `@PreAuthorize`.

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('notes')
class Note {
  Note({required this.owner, required this.text, this.id});

  @Id()
  int? id;

  String owner;
  String text;
}

abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  /// The notes of the current user.
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();

  /// Every note for an admin, their own for anyone else.
  @Query(
    "select * from notes where :#{hasRole('ADMIN')} "
    'or owner = :#{authentication?.name}',
  )
  Future<List<Note>> findVisible();
}
```

The user is read at each call, from the security context of that call;
nothing is kept from one call to the next. The functions answer as in
`@PreAuthorize`, with the application's `RoleHierarchy`,
`PermissionEvaluator`, `GrantedAuthorityDefaults` and
`EvaluationContextExtension` beans (Spring Boot's extension uses the
defaults). The build compiles `authentication`, `principal`,
`hasRole`, `hasAuthority`, `isAuthenticated()`, `isFullyAuthenticated()`,
`isAnonymous()` and `isRememberMe()`; `hasAnyRole`, `hasAllRoles`,
`hasAnyAuthority`, `hasAllAuthorities` and `hasPermission` (any number of
arguments) and a member of the `principal` (an `Object` to the build) are
interpreted at each call. `authentication` can be null (no user): read its
members with `?.`; with `authentication.name`, a call without a user fails
with the interpreter's error, as in Spring. Without Spring Security such an
expression is a build error that names what is missing:

```text
Invalid repository NoteRepository:
  - NoteRepository.findMine: the expression :#{authentication?.name} is
    invalid: 'authentication' is Spring Security's: its
    SecurityEvaluationContextExtension gives query expressions
    authentication, principal and the functions of @PreAuthorize. Add
    spring_security_core to the dependencies of the package
    (spring_boot_starter_security brings it)
```

With Spring Security's extension left out (`springSecurityCoreAutoConfiguration`
excluded), a query the build compiled for it stops the start, one of the
startup checks (`queryExtensionValidator`, in debug builds by default):

```text
NoteRepository.findMine: its compiled expressions read the
EvaluationContextExtension "security", which the application does not have
(its extensions: none). Add the package whose bean it is
(spring_security_core registers "security"), or give the RepositoryFactory
the extension
```

Without the startup checks, such a call is interpreted, and the
interpreter's error is the answer.

#### Caching a query that reads the user

A cache key comes from the arguments, and `findMine()` has none: cached
with `@Cacheable('notes')` (spring_boot_starter_cache), its one entry would
give the first user's notes to everyone. The build refuses a `@Cacheable`
or `@CachePut` on a query that reads the user (`authentication`,
`principal`, or another name of Spring Security's extension, such as
`hasRole`) when its key does not, with the repository's other problems:

```text
Invalid repository NoteRepository:
  - NoteRepository.findMine: its query reads the current user
    (authentication), and @Cacheable('notes') keys its entries by the
    arguments alone: every user would get the rows cached for another one.
    Read the user in the key too (key: "authentication?.name"), or name a
    keyGenerator or a cacheResolver that keeps the entries of the users apart
```

The key reads the names of Spring Security's extension as the query does,
at each call:

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

abstract interface class CachedNoteRepository
    implements ListCrudRepository<Note, int> {
  /// One entry for each user.
  @Cacheable('notes', key: 'authentication?.name')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();

  /// One entry for each user and pattern.
  @Cacheable('notes', key: "authentication?.name + ':' + #pattern")
  @Query(
    'select * from notes where owner = :#{authentication?.name} '
    'and text like :pattern',
  )
  Future<List<Note>> findMineLike(String pattern);

  /// One entry for the admins, one for everyone else.
  @Cacheable('visible', key: "hasRole('ADMIN')")
  @Query("select * from notes where :#{hasRole('ADMIN')} or owner = 'all'")
  Future<List<Note>> findShared();
}
```

A key generator keeps the users apart too, for every method that names it
(`keyGenerator: 'userKeys'`, or the interface's `@CacheConfig`):

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// The user of the call, then the arguments.
final class UserKeys implements KeyGenerator {
  const UserKeys();

  @override
  Object? generate(Object target, MethodSignature method, List<Object?> args) =>
      SimpleKey([
        SecurityContextHolder.getContext().authentication?.name,
        method.name,
        ...args,
      ]);
}

final userKeysModule = BeanModule('userKeys', [
  BeanDefinition<KeyGenerator>(
    name: 'userKeys',
    create: (r) => const UserKeys(),
  ),
]);

abstract interface class KeyedNoteRepository
    implements ListCrudRepository<Note, int> {
  @Cacheable('notes', keyGenerator: 'userKeys')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();
}
```

An extension of yours is a bean (here a class, `@Component`). Its names are
interpreted at each call. The build reads them from its code: the literal
of `extensionId` and the literal keys of the maps `properties` and
`functions` return. The expressions that use none of them are still
compiled, and a misspelt name is still a build error. Keys the code cannot
show (read from the configuration) are declared with `@SpelContributes`;
without it, the build leaves every name it does not know to the
interpreter (spring_core_dart's README has the example):

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// `:#{today}`: the date of the call, in every query.
@Component()
class CalendarExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'calendar';

  @override
  Map<String, Object?> get properties => {
    'today': DateTime.now().toUtc().toIso8601String().substring(0, 10),
  };
}

@Table('tasks')
class Task {
  Task({required this.title, required this.due, this.id});

  @Id()
  int? id;

  String title;
  String due;
}

abstract interface class TaskRepository
    implements ListCrudRepository<Task, int> {
  @Query('select * from tasks where due < :#{today}')
  Future<List<Task>> findOverdue();
}
```

The same extension without the annotation, registered as a bean
definition, or handed to a factory you build yourself:

```dart
final calendarModule = BeanModule('calendar', [
  BeanDefinition<EvaluationContextExtension>(
    name: 'calendarExtension',
    create: (r) => CalendarExtension(),
  ),
]);

RepositoryFactory tasksFactory(RelationalMappingContext mappingContext) =>
    RepositoryFactory(
      mappingContext: mappingContext,
      converter: EntityConverter(),
      extensions: [CalendarExtension()],
    );
```

Dart has no reflection: the members of a `rootObject` are read as those of
an `@Introspected` class, or by what the extension's `customize` adds to the
evaluation context (a `FunctionPropertyAccessor`, a
`FunctionMethodResolver`). Two extensions of one id stop the start (the
`RepositoryFactory` checks them; Spring Data fails each evaluation). A
`@DataTest` keeps the extension beans.

An extension of yours that gives `principal` beside Spring Security's
answers `:#{principal.username}` when it is sorted after it, as in Spring
Data; `security.principal.username` reads Spring Security's,
`tenant.principal` the other one's, whatever the order. A compiled
expression that reads Spring Security's `principal` checks the order at
each call: when another extension answers first, the interpreter
evaluates the expression.

### In the editor

The Dart language server of the `dart_spring` extension (Zed) knows the data
layer, from the entities in your sources and the `entities` of
`lib/spring_gen/spring_metadata.json`: inside `@Query('...')` it colours the
SQL, completes `{` (entities), `{Book.` (properties) and `:` (parameters),
goes from `{Book}` to the class, from `{Book.authorId}` to the field and from
`:year` to the parameter, shows the table and column on hover, and reports
what the build would, while you type: an unknown `{Entity}` or property with
"did you mean", a `:name` that is no parameter, a parameter the query never
uses (a warning; `Pageable` and `Sort` are exempt), a mistake in a `:#{...}`
expression (the parameters are `#name`, beans `@name`), unbalanced quotes
and parentheses. A derived query name (`findByTitelAndYear`) is read with the
build's grammar: the unknown property is underlined with a suggestion, the
parameter count is checked, a hover shows the SQL the name stands for and the
property part goes to the entity's field.

At startup the repository still resolves `${property:default}` from the
environment, writes the names of `{Entity}` placeholders through the mapping,
and runs the `:#{expression}` values the build did not compile (SpEL).

## Derived finds that return a class of yours (DTO projections)

A derived find may return a class of the application instead of the
entity: the class takes some of the entity's properties by name, and the
children of a `@MappedCollection` either whole or as a class of their own
in turn.

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('orders')
class PurchaseOrder {
  PurchaseOrder({
    required this.customer,
    this.id,
    this.lines = const [],
    this.tags = const {},
  });

  @Id()
  int? id;

  String customer;

  @MappedCollection()
  List<OrderLine> lines;

  @MappedCollection()
  Set<OrderTag> tags;
}

@Table('order_lines')
class OrderLine {
  OrderLine({required this.sku, required this.quantity});

  String sku;
  int quantity;
}

@Table('order_tags')
class OrderTag {
  OrderTag({required this.label});

  String label;
}

// What a list of orders shows.
class OrderSummary {
  OrderSummary(this.id, this.customer, this.lines, this.tags);

  // The id may drop its `?`: an order the store read has one.
  final int id;
  final String customer;

  // The lines, each made into a LineSku.
  final List<LineSku> lines;

  // The tags, whole.
  final Set<OrderTag> tags;
}

class LineSku {
  LineSku(this.sku);

  final String sku;
}

abstract interface class Orders
    implements ListCrudRepository<PurchaseOrder, int> {
  Future<List<OrderSummary>> findByCustomerStartingWithOrderById(String prefix);

  Future<OrderSummary?> findFirstByCustomerOrderByIdDesc(String customer);

  Future<Page<OrderSummary>> findByCustomer(String customer, Pageable page);

  Stream<OrderSummary> streamByCustomer(String customer);
}
```

Every return type of a find takes the class: one (nullable or not), a
`List`, a `Set`, an `Iterable`, a `Stream`, a `Page` or a `Slice` of it.
The build checks the class against the entity, and each mistake joins the
other problems of the repository in one build error:

- each property of the class (what its constructor takes, or a field it
  can set) names a property of the entity;
- its type takes the entity's value: `String` for a `String`, `String?` or
  `Object?` for a `String?`, never `String` for a `String?`. The `@Id` is
  the exception: an aggregate the store read always has one;
- a collection of children keeps its kind: a `List` for a `List`, a `Set`
  for a `Set`, a `Map` with the same key for a `Map`; it holds the child or
  a class that takes some of the child's properties, checked the same way;
- the class is no entity: a find of `Orders` returns orders, not another
  aggregate.

```text
Invalid repository Orders:
  - Orders.findFirstByCustomerOrderByIdDesc: OrderSummary.custmer names no
    property of PurchaseOrder: a projection takes the entity's properties
    by name (id, customer, lines, tags)
```

How it is read depends on the store. The in-memory store and the SQL store
read the aggregates whole and make each into the class. A store that can
read only some columns (a `ProjectingDataStore`, such as the REST store of
`spring_boot_starter_supabase`) asks only for what the class takes: its
columns, and the columns of the children it takes. With `@Lock` the
aggregates are read whole, locked, then made into the class. The
`RepositoryOperations` calls of the generated class are `listAs`, `setAs`,
`oneAs`, `singleAs`, `streamAs`, `pageAs` and `sliceAs`, with the class as
`projection: const ClassType<OrderSummary>()`.

Spring Data has these as class-based projections (DTOs) of query methods.
Interface-based projections and a find that takes the class as a parameter
(dynamic projections) are not here.

## Scrolling: `Window` and `ScrollPosition`

A derived find that takes a `ScrollPosition` returns a `Window`: the rows
after the position, and the position of each to go on from. A keyset
position continues after the sort keys of the last row (the id is added as
the last key), so rows written in between neither repeat nor skip one; an
offset position continues after an index.

```dart
abstract interface class Posts implements ListCrudRepository<Post, int> {
  Future<Window<Post>> findFirst20ByAuthorOrderByCreatedAtDesc(
    String author,
    ScrollPosition position,
  );
  Future<Window<Post>> findByAuthor(String author, Pageable page);
  Future<List<Post>> findByAuthorOrderByCreatedAtDesc(String a, Limit limit);
}

Future<void> printFeed(Posts posts) async {
  final feed = WindowIterator.of<Post>(
    (position) =>
        posts.findFirst20ByAuthorOrderByCreatedAtDesc('ada', position),
  ).startingAt(ScrollPosition.keyset());
  await for (final post in feed) {
    print(post.title);
  }
}
```

A `Pageable` reads the window of its page (`toScrollPosition()`, the size
and the sort of the page), as in Spring Data. A `Limit` (`Limit.of(10)`,
`Limit.unlimited()`) cuts the results of a derived find or of a store
query, and is the size of a window. The build refuses a `Window` without a
`ScrollPosition` or a `Pageable`, a keyset scroll without an order or
ordered by a nullable property (an `OffsetScrollPosition` may), a `Limit`
beside a `Pageable` or `First`/`Top`, a `Limit` in a `@Query`, and a
`ScrollPosition` or a `Limit` on a count, an exists or a delete. A position
is a value: `toJson` and `ScrollPosition.fromJson` keep it as a cursor.
Flutter's widgets library has a `ScrollPosition` and a `Page` too: import
it with `hide ScrollPosition, Page` where both are used.

More: [farum-azula.org/components/spring-boot-starter-data/scrolling](https://farum-azula.org/components/spring-boot-starter-data/scrolling)

## References, foreign keys and unique keys

Aggregates reference each other by id, in one of two ways:

```dart
@Table('books')
@UniqueConstraint(['authorId', 'title'], name: 'uq_books_author_title')
class Book {
  Book({this.id, required this.title, required this.authorId, this.editor});

  @Id()
  int? id;
  String title;

  // A plain id: the id type comes from Author's @Id and is checked.
  // Derived queries (findByAuthorId) and @Query work on it as on any column.
  @Reference(Author)
  @OnDelete(OnDeleteAction.cascade) // deleting an author deletes its books
  int authorId;

  // Or an AggregateReference; no @OnDelete means noAction.
  AggregateReference<Editor, int>? editor;
}

@Table('authors')
class Author {
  Author({this.id, required this.name});

  @Id()
  int? id;

  @Unique() // a DuplicateKeyException on a second author of this name
  String name;
}
```

- A field whose type is an entity (`Author author;`) is a mapping error with
  a hint: it would be a child of the aggregate in Spring Data JDBC, so it
  is never guessed.
- Every reference is a foreign key in a schema the starter creates
  (`spring.data.jdbc.schema=create`), with an index on its column.
  `@OnDelete(OnDeleteAction.x)` chooses the action: `noAction` (default),
  `restrict`, `cascade`, `setNull` (the property must be nullable) or
  `setDefault` (the property needs a constant default, the initializer of
  its field, `int? publisherId = 1`, or the constant default of its
  constructor parameter, which the schema writes as the column's
  `DEFAULT`; a property without one stops the start, and a null default
  needs a nullable property; the aggregate the default references must
  exist when the delete happens). `@Unique()` and
  `@UniqueConstraint([...], name:)` become `UNIQUE` constraints
  (`uq_<table>_<columns>` by default).
- `spring.data.jdbc.schema=validate` checks them against the database: an
  explicit `@OnDelete`, `@Unique` or `@UniqueConstraint` that the database
  does not have is an error; a reference without a foreign key is a warning
  (its integrity is not enforced).
- The in-memory store behaves exactly like SQLite with `foreign_keys = ON`,
  so a test that passes in memory does not fail in production: a reference
  to a missing aggregate is a `DataIntegrityViolationException`, a delete
  follows the `@OnDelete` (cascades are recursive and run in the
  transaction, so a rollback undoes them), a duplicate is a
  `DuplicateKeyException`, null references and null unique values are never
  checked.
- A cascade or `setNull` is done by the database, not by the repository: no
  `@Version` check and no auditing on the rows it changes (Hibernate's
  `@OnDelete` has the same limit). A reference must point to an aggregate
  root.

## JSON columns

`@Json()` on a property stores it as JSON in one column: a class of the
application, a list or a map of them, or plain `Map<String, Object?>` / `List`
data.

```dart
@Table('profiles')
class UserProfile {
  @Id()
  int? id;

  @Json() // PostgreSQL: jsonb
  Settings settings; // a class of the application

  @Json(binary: false) // PostgreSQL: json
  Map<String, Object?> raw;

  @Json()
  List<Address>? addresses;
}
```

The value is written and read by the application's `ObjectMapper` (the bean
controllers and HTTP clients use, so its settings and the `@Json...`
annotations of the classes apply; without the bean, a mapper with the default
settings). The build describes the classes of the property's type for it,
nested ones too, the way it describes a controller's body: no `@Introspected`
to add for the classes of the application's package (a class of another
package is described there, with `@Introspected`). A `null` property is a SQL
`NULL`, not the JSON `null`.

| Store | What it keeps |
|---|---|
| PostgreSQL | a `jsonb` column, or `json` with `binary: false` (the text as written: key order, spaces); bound as text with `CAST(? AS JSONB)` |
| SQLite | the JSON text in a `TEXT` column; a table the starter creates has `CHECK (json_valid("column"))` |
| any other SQL database | the JSON text in a `TEXT` column: what a dialect that overrides nothing does |
| in-memory | the decoded JSON (maps, lists, numbers, strings), copied on the way in and out, so a saved value does not change with the object it came from |
| a store over a REST API (Supabase) | the decoded JSON, sent and received as nested JSON |

`spring.data.jdbc.schema: create` writes those column types and `validate`
checks them: PostgreSQL wants exactly `jsonb` or `json`, SQLite a text column
(or one declared `JSON`, or without a type); another type is reported like any
other mismatch (`Column "settings" in table "profiles" for
UserProfile.settings has the wrong type: expected JSONB (Settings), found
json`). A JSON column gets no `DEFAULT`: the property's default value is used
when a row has none.

A dialect says how its database keeps JSON in one place,
`SqlDialect.jsonStorage(Json)`, which returns a `JsonStorage` (the column
type, the test of an existing column, an optional `CHECK`, the marker and the
value an insert or update binds, the reading of what the driver gives). The
default suits a database without a JSON type; a dialect of your own overrides
it for one that has it.

A `@Query` reads such a column like the repository's own methods do, into the
entity or into a class with a `@Json` property of its own, and it is the way
to filter by what is inside:

```dart
@Query("select * from profiles where settings ->> 'theme' = :theme")
Future<List<UserProfile>> themed(String theme);
```

What is refused, with the fix in the message:

- A condition or an order on a `@Json` property in a derived query
  (`findBySettings`, `OrderBySettings`, a `Sort` by it): a build error, and an
  `InvalidDataAccessApiUsageException` at run time on every store. Use
  `@Query` with the database's JSON operators on a SQL store, or `@Procedure`.
- `@Json` on the `@Id`, the `@Version`, an audited property, a
  `@MappedCollection` or a reference to another aggregate: a
  `MappingException` when the entity is read.
- A stored value that cannot be read as the property's type: a
  `MappingException` naming the class and the property (and the place in the
  JSON), never the value.

Without `@Json`, a `Map`, `List` or `Set` property (other than `List<int>` and
`Uint8List`, which are bytes, and a `@MappedCollection`) is no column of a SQL
database, and the SQL store refuses it before any statement runs:

```
Invalid repository Parcels:
  - Parcel.meta: a Map<String, Object?> property without @Json has no column on a SQL store: add @Json() to keep it as JSON, or @MappedCollection for rows of a child table
```

- **At build time**, when the build knows that the repository's store is the
  SQL store (`@UseStore('jdbc')`, `@UseDataSource`, or `spring.datasource.url`
  in the configuration): a `Map`, a `Set`, or a `List` of anything but simple
  values is a build error. A store says it needs this check with
  `DataStoreDescriptor(collectionsNeedJson: true)`.
- **When the application starts**, on every SQL store: the repository is not
  created (`Invalid repository X:`), and `spring.data.jdbc.schema: validate`
  and `create` report the same line (`SchemaValidator`, `SchemaCreator`). The
  store asks its dialect: `SqlDialect.storesCollection(type)`.
- **PostgreSQL arrays** stay: a `List` of simple values (`List<String>`,
  `List<double>`, `List<bool>`, `List<DateTime>`) is stored in and read from
  an array column you create (`tags text[]`), so the build leaves such a list
  to the store, and SQLite, which has no arrays, refuses it at start. A `Set`
  and a `Map` are never arrays.

The in-memory store keeps the Dart object as it is (its inner lists and maps
are shared with the instance that was saved), and a store over a REST API
sends a plain map or list as JSON and reads it back, but cannot build classes
from it: neither is checked.

## Ids

Every way of Spring Data JDBC, on every store:

| The id | How | The entity |
|---|---|---|
| The database gives it (an identity column, SQLite's rowid) | `save` of an entity whose id is null inserts it; the id is read back | `@Id() int? id;` |
| A sequence of the database gives it | `@Sequence('order_seq')` on the id: the repository asks for the next value before the insert | `@Id() @Sequence('order_seq') int? id;` |
| The database makes a UUID (`DEFAULT gen_random_uuid()`, Supabase's usual key) | as an identity: null at the insert, read back with `RETURNING` | `@Id() String? id;` |
| The application makes it | a `BeforeConvertCallback` sets it while it is null, with an `IdGenerator` | `@Id() String? id;` |
| It arrives set (made on a device, a natural key) | `JdbcAggregateTemplate.insert`, or the entity is `Persistable`, or it has a `@Version` (0 or null: new) | `@Id() String id;` |

```dart
@Table('orders')
class Order {
  Order({required this.item, this.id});

  @Id()
  @Sequence('order_seq') // PostgreSQL and the memory store have sequences
  int? id;
  String item;
}

@Table('notes')
class Note {
  Note({required this.text, this.id});

  @Id()
  String? id; // a UUID, set by the callback below
  String text;
}

@Configuration()
class NoteIdConfiguration {
  @Bean()
  IdGenerator idGenerator() => RandomIdGenerator(); // random version 4 UUIDs

  @Bean()
  BeforeConvertCallback<Note> noteIds(IdGenerator ids) =>
      BeforeConvertCallback((note) => note..id ??= ids.generateId());
}
```

Whether an entity is new is decided before the callbacks run, so an id
the callback sets is inserted, not updated. An entity that arrives with
its id (a note made on a device, sent to the server) is inserted with
`JdbcAggregateTemplate.insert`, whatever its id and version say
(`update` updates); a repository's `save` would update it:

```dart
@Service()
class NoteSync {
  NoteSync(this.aggregates);

  final JdbcAggregateTemplate aggregates;

  Future<Note> received(Note note) => aggregates.insert(note);
}
```

Or the entity says itself whether it is new, as a `Persistable`:

```dart
@Table('currencies')
class Currency implements Persistable<String> {
  Currency(this.id, this.name);

  @Id()
  @override
  final String id; // 'EUR', a natural key
  String name;

  @Transient() // not stored, as Spring's @Transient boolean isNew
  @override
  bool isNew = false;
}

await currencies.save(Currency('EUR', 'Euro')..isNew = true); // INSERT
```

A `String` id the database makes needs a column default
(`id uuid PRIMARY KEY DEFAULT gen_random_uuid()`), written in a
migration: the tables of `spring.data.jdbc.schema=create` give a `String`
id none, so there the application gives it (the callback above). The
memory store gives a null `String` id a random UUID. A non-nullable `int`
id of 0 counts as no id yet, as Spring Data's primitive ids.

`@Sequence` needs a store with sequences (`DataStoreCapability.sequences`):
PostgreSQL and the memory store; on SQLite (or Supabase) the repository
fails when it is created, naming the entity. With
`spring.data.jdbc.schema=validate` the sequence must exist, `create`
creates it, and with migrations a migration creates it
(`CREATE SEQUENCE order_seq`). A sequence's values are not given back
when a transaction rolls back, as in PostgreSQL. `IdGenerator` (in
`spring_core_dart`): `RandomIdGenerator` makes random version 4 UUIDs from
a secure random number generator, `SimpleIdGenerator` counts up from
`00000000-0000-0000-0000-000000000001` for tests.

## Auditing

`@EnableDataAuditing()` on a `@Configuration` class (Spring Data JDBC's
`@EnableJdbcAuditing`) sets the properties marked `@CreatedDate`,
`@LastModifiedDate`, `@CreatedBy` and `@LastModifiedBy` on each save. The
time comes from a `DateTimeProvider` bean (the system clock when there is
none). The auditor comes from an `AuditorAware` bean that the application
declares: no starter provides one, the security starter included, so
without it the `@CreatedBy` and `@LastModifiedBy` properties stay as they
are. With several, `auditorAwareRef` / `dateTimeProviderRef` name the
bean.

```dart
@Configuration()
@EnableDataAuditing()
class AuditConfig {
  // The logged-in user's name, from the security context.
  @Bean()
  AuditorAware<String> auditor() => CurrentUserAuditor();
}

final class CurrentUserAuditor implements AuditorAware<String> {
  @override
  String? getCurrentAuditor() =>
      SecurityContextHolder.getContext().authentication?.name;
}
```

## Entity callbacks and events

A save, a read and a delete go through Spring Data JDBC's steps. At each
one the repository publishes an event and then calls the entity
callbacks of that step; a callback may return another instance (an
immutable entity is copied), and the next one goes on with it:

| Step | Event | Callback |
|---|---|---|
| a save, before the entity is converted to rows | `BeforeConvertEvent` | `BeforeConvertCallback` (the auditing is one, at order 100) |
| a save, before the write (after a `@Sequence` id) | `BeforeSaveEvent` | `BeforeSaveCallback` |
| a save, after the write | `AfterSaveEvent` | `AfterSaveCallback` (what it returns, `save` returns) |
| every entity read (finds, derived queries, pages, streams, `@Query` methods that return the entity) | `AfterConvertEvent` | `AfterConvertCallback` |
| a delete of an instance | `BeforeDeleteEvent`, then `AfterDeleteEvent` | `BeforeDeleteCallback`, `AfterDeleteCallback` |
| a delete by id | the same two events, with the id and no entity | none |

`deleteAll()` and the derived deletes (`deleteByTitle`) run one statement
and publish nothing, as Spring Data JDBC's `deleteAll(Class)`.

A callback is a bean: a class that implements the interface, or a
`@Bean` method that makes one from a function.

```dart
// As a class.
@Component()
class TitleCase implements BeforeSaveCallback<Book> {
  @override
  Book onBeforeSave(Book book) => book..title = book.title.trim();
}

// From a function; `order:` places it among the others (lower first),
// as Ordered and @Order do.
@Configuration()
class BookCallbacks {
  @Bean()
  AfterConvertCallback<Book> defaultSubtitle() =>
      AfterConvertCallback((book) => book..subtitle ??= '');

  // Every aggregate, before the auditing (order 100).
  @Bean()
  BeforeConvertCallback<Object> tenant(TenantContext tenants) =>
      BeforeConvertCallback((aggregate) => tenants.stamp(aggregate), order: 50);
}
```

An event is heard as any other, with `@EventListener` or a listener added
in code:

```dart
@Component()
class BookAudit {
  @EventListener()
  void saved(AfterSaveEvent<Book> event) => print('saved ${event.entity.id}');

  @EventListener()
  void deleted(AfterDeleteEvent<Book> event) => print('deleted ${event.id}');
}

context.addApplicationListener(
  ApplicationListenerAdapter.of<AfterSaveEvent<Book>>(
    (event) => print(event.entity.title),
  ),
);
```

A callback is called for the aggregates that are instances of its type
argument, as Spring Data decides by the aggregate's class: one of `Book`
for books (a subclass's instances too), one of `Object` for every
aggregate. The build reads the type argument of each public, non-generic
callback class of the libraries it generates for, as Dart cannot read it
at run time; a callback of another class (private, generic, or in a
library the build does not read) is refused when the callbacks are first
looked up, with what to change. A function constructor keeps the type it
is given.

The callbacks and the listeners run in the repository's transaction: one
that throws fails the call, its error reaching the caller as it is (an
auditor's too), and on a store with transactions the write is rolled
back. The callbacks are looked up when the first aggregate needs them, so
a callback may depend on a repository.

## Transactions

```dart
@Service()
class Checkout {
  Checkout(this.stock, this.orders);
  final StockRepository stock;
  final OrderRepository orders;

  // One transaction: the stock row stays locked until the order is saved;
  // any exception rolls everything back.
  @Transactional()
  Future<void> place(int bookId) async {
    final row = (await stock.findByBookId(bookId))!; // @Lock(pessimisticWrite)
    row.available--;
    await stock.save(row);
    await orders.save(PurchaseOrder(bookId: bookId));
  }
}
```

The transaction lives in a `Zone`: it follows `await`, and work started
in it without `await` that outlives it fails instead of running outside
it. A task handed to a `TaskExecutor` that runs it later (an `@Async`
listener of an event the transaction published) does not see it, as a
task on another thread in Spring does not: its repository calls and
`@Transactional` methods open a transaction of their own, which commits
or rolls back on its own.

With `@Retryable` on the same method (`spring.resilience.enabled: true`)
each attempt is a new transaction: the retry runs outside it. A call that
runs inside a transaction it did not open (its own `@Transactional`
joins one, or it has none and is called inside one) is not retried, even
for an error of `noRollbackFor`: a failed attempt may have marked that
transaction rollback-only, so a new attempt in it could not succeed.
Spring has no such rule. The exception goes to the caller as it is, and a
debug build says so once per method. Put `@Retryable` outside the
transaction, on the method that opens it, or give the retried method
`@Transactional(propagation: Propagation.requiresNew)`. An
`UnexpectedRollbackException` or a `TransactionSystemException` (the
commit may have happened) is never retried.

With a cache annotation of the cache starter on the same method
(`@Cacheable`, `@CachePut`, `@CacheEvict`), the cache runs outside the
transaction and inside the retries: a hit opens no transaction, and a
result is stored once its transaction has committed. A call that fails,
even after its commit (an `afterCommit` that threw, a
`TransactionSystemException`), has the entries of its `@CachePut` and
`@CacheEvict` removed. Inside an outer
transaction the method joins, what the cache stores or evicts waits for
the outer commit, and a transaction that does not commit has the entries
it wrote evicted (`spring.cache.transaction-aware`, on by default; the
cache starter's README has the details).

Packages that must not depend on this starter hear its transactions
through the bean `transactionLifecycleRegistry` (spring_core_dart's
`TransactionLifecycleRegistry`): begin, commit, rollback or an unknown
outcome (`afterRollbackOrUnknown`), savepoints included. The signals
starter publishes the writes of a transaction on commit and drops them on
rollback this way; the cache starter holds the writes of the cache
annotations until the commit. Once the outcome of a transaction is
decided, the registry reports no transaction (`transactionKey` is
`null`), so what those packages are given from then on, in the
transaction's `afterCommit` or `afterCompletion`, is made at once
([below](#work-at-the-end-transactionsynchronization)).

### Work at the end: `TransactionSynchronization`

Code inside a transaction registers a `TransactionSynchronization`
(Spring's) with `TransactionSynchronizationManager.registerSynchronization`
to run something as the transaction ends: `beforeCommit` before the
store commits, `beforeCompletion` before it commits or rolls back,
`afterCommit` once it has committed, `afterCompletion` with the outcome
(`committed`, `rolledBack` or `unknown`), and `savepoint` and
`savepointRollback` around a nested block.
Mail, a message to another system, a cache to warm: work that must not
happen when the transaction rolls back goes in `afterCommit`.

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('shipments')
class Shipment {
  Shipment({required this.address, this.id});

  @Id()
  int? id;
  String address;
}

abstract interface class ShipmentRepository
    implements ListCrudRepository<Shipment, int> {}

/// The warehouse's API, a bean of the application.
abstract interface class Warehouse {
  Future<void> dispatch(int shipmentId);
}

// Tells the warehouse once the shipment is committed: a rollback tells
// it nothing.
final class DispatchAfterCommit extends TransactionSynchronization {
  DispatchAfterCommit(this.warehouse, this.shipmentId);

  final Warehouse warehouse;
  final int shipmentId;

  @override
  Future<void> afterCommit() => warehouse.dispatch(shipmentId);
}

@Service()
class Shipping {
  Shipping(this.shipments, this.warehouse, this.transactions);

  final ShipmentRepository shipments;
  final Warehouse warehouse;
  final TransactionTemplate transactions;

  // Declarative: the transaction of the method.
  @Transactional()
  Future<void> ship(String address) async {
    final shipment = await shipments.save(Shipment(address: address));
    TransactionSynchronizationManager.registerSynchronization(
      DispatchAfterCommit(warehouse, shipment.id!),
    );
  }

  // Programmatic: the transaction of a TransactionTemplate.
  Future<void> shipByHand(String address) =>
      transactions.executeWithoutResult((_) async {
        final shipment = await shipments.save(Shipment(address: address));
        TransactionSynchronizationManager.registerSynchronization(
          DispatchAfterCommit(warehouse, shipment.id!),
        );
      });
}
```

What holds once the store has committed or rolled back:

- **The transaction is still the current one.** In `afterCommit` and
  `afterCompletion`, `TransactionSynchronizationManager.currentTransaction`
  is the transaction that ended, and a `@Transactional` method called
  there joins it, as in Spring, but no commit follows: to write to the
  database there, use a transaction of its own
  (`Propagation.requiresNew`), which has its own synchronizations.
- **The outcome is decided.** `TransactionInfo.outcome` is set once the
  store has committed (before `afterCommit`) or rolled back (before
  `afterCompletion`), and from then on the `transactionLifecycleRegistry`
  reports no transaction: a cached method or a `@Signal` written in
  `afterCommit` is written at once, not held for a commit that has
  already happened.
- **No synchronization can join it.** `registerSynchronization`, and the
  registry's `registerListener`, throw `IllegalTransactionStateException`
  from then on: a synchronization registered there would never be told of
  the end. Spring takes one registered in `afterCommit` and calls only its
  `afterCompletion`, so its `afterCommit` work is silently lost; one
  registered in `afterCompletion` fails there too.
- **Every synchronization is told.** Each one gets its `afterCommit` even
  when one before it throws: the first exception goes to the code that
  committed (the caller of the `@Transactional` method, or of
  `TransactionTemplate.execute`) once every `afterCompletion` has run, and
  the later ones are logged by the manager. The commit stands: the
  exception does not roll anything back. Spring's
  `TransactionSynchronizationUtils.invokeAfterCommit` stops at the first
  exception, and the synchronizations after it never hear of the commit.
  `savepoint` and `savepointRollback` tell every one the same way; an
  exception from `afterCompletion` is logged, as in Spring.
- **In order.** The synchronizations are called by their `order`
  (`Ordered`, the lowest value first; equal ones in the order they were
  registered), as Spring sorts them. The registry's listeners
  (`DataTransactionLifecycleRegistry.listenerOrder`,
  `Ordered.lowestPrecedence - 1000`) come before the application's
  synchronizations, which keep `Ordered.lowestPrecedence` unless they
  override `order`: what the cache and the signals held is written before
  the application's `afterCommit` runs, so a newer value written there is
  not overwritten by an older one held for the commit.

### Compared with Spring

The transactions are checked against Spring itself, on PostgreSQL:
`tool/data_reference` is a Spring Boot 4.1 application (Spring Data JDBC,
real `@Transactional` services) and `test/transaction_matrix` runs the same
304 scenarios in both, each giving a normalized outcome (the rows that
committed, the values read, the kind of each exception with its SQL state).
The CI job "Data compared with Spring Data" compares them outcome by outcome;
the suite alone (`dart test -t postgres`) checks the starter's side against a
model of Spring's rules. Two transactions run side by side, step by step, with
no sleeps: the test waits until PostgreSQL reports a backend waiting for a
lock.

| Scenarios | Count | What is shown |
|---|---|---|
| Propagation | 224 + 7 | every outer (none or the seven) against every inner (the seven), four ways each: nothing fails, the inner throws and the outer catches it, the inner throws through the outer, the outer throws after the inner returned; and the inner waiting for a row the outer holds (`requiresNew` and `notSupported` use another connection and wait for the outer to end: a statement timeout shows the wait) |
| Rollback rules, templates, read only | 22 | `rollbackFor`, `noRollbackFor` (with subtypes), errors, `TransactionTemplate`, `setRollbackOnly`, read-only refusing writes (and a joined method keeping the outer's mode) |
| Isolation | 31 | dirty read, non-repeatable read, phantom, lost update (read-modify-write and atomic) and write skew at five levels, and a deadlock |
| Locks, versions, timeouts | 20 | `FOR UPDATE`, `FOR SHARE`, `NOWAIT`, `SKIP LOCKED` (with a limit), a lock timeout, `@Version` lost updates, `@Transactional(timeout:)` |

What the propagation matrix shows, as Spring has it: a method that joins
runs in the outer transaction and, when it fails, marks it rollback-only
(the outer commit then throws `UnexpectedRollbackException`, even when the
outer caught the error); `nested` rolls back to its savepoint and the outer
goes on; `requiresNew` commits or rolls back alone and does not see the
outer's uncommitted rows; `notSupported` runs in autocommit; `mandatory`
without a transaction and `never` within one are
`IllegalTransactionStateException`.

PostgreSQL's isolation (the level is really set: the scenarios read
`transaction_isolation`):

| | read uncommitted, read committed (default) | repeatable read | serializable |
|---|---|---|---|
| dirty read | no (read uncommitted runs as read committed) | no | no |
| non-repeatable read | yes | no | no |
| phantom | yes | no (a snapshot) | no |
| lost update, read-modify-write | the second overwrites | the second fails: `CannotSerializeTransactionException` (`40001`) | the same |
| lost update, `balance = balance + n` | none (the second waits, then adds) | the second fails (`40001`) | the same |
| write skew | yes | yes | the second commit fails (`40001`) |
| deadlock | `DeadlockLoserDataAccessException` (`40P01`) for one of the two | | |

What the comparison found in the starter, now fixed (each with a regression
test): a transaction that timed out was not rollback-only (Spring marks it:
its commit is an `UnexpectedRollbackException`); a commit that PostgreSQL
refused (a serialization failure under `serializable`) came wrapped in a
`TransactionSystemException` (Spring throws the translated
`DataAccessException` as it is); the exceptions had no
`ConcurrencyFailureException` root (the type retry code catches: the
version conflict, lock, deadlock and serialization failures extend it).

Where the starter deliberately differs (the differential test pins both
sides of each):

| Difference | Why |
|---|---|
| Every exception rolls back (Spring commits after a checked one: `rules/checked-exception`) | Dart has no checked exceptions; list the ones to commit in `noRollbackFor` |
| A `@Lock` query outside a transaction fails with `IllegalTransactionStateException` (Spring runs it in autocommit: the lock is gone at once) | an unlocked "locking" read is a bug |
| `40001` is a `CannotSerializeTransactionException`, `40P01` a `DeadlockLoserDataAccessException`, `55P03` a `CannotAcquireLockException`, `25006` an `InvalidDataAccessResourceUsageException` | Spring 7's `JdbcTemplate` translates by SQL state and gives `CannotAcquireLockException`, `PessimisticLockingFailureException`, `UncategorizedSQLException` and `UncategorizedSQLException`; the starter keeps the finer classes of Spring's PostgreSQL error-code table, with the same supertypes for code that retries (the comparison treats them as equal: `equivalentKinds`) |
| One transaction is not tied to a thread: it follows `await` through a `Zone`, and work started without `await` that outlives it fails | Dart has no thread-bound transactions |

## SQL databases

**Which store, in the log at start.** A data source's pool says it when it
starts, at its first connection (at start with `schema: validate`, the
default), with the data source's name (`default` for
`spring.datasource`): `default - Starting... (sqlite:file:library.db,
max-size 4)`, then `default - Start completed.` Repositories without a data source keep their
data in memory, and the first of them says so once, at info:
`memory - Starting... (in memory: the data lives until the application
stops)` (logger `spring.data.memory.InMemoryDataStore`). An application
meant to run on a database that shows this line has no
`spring.datasource.url`.

The starter has no driver inside: list the one you want in `pubspec.yaml`
(`sqlite3`, `postgres`), run the code generator, and set properties. The generator
writes a `JdbcDriver` bean for each driver package it finds; the URL's
scheme chooses among them.

```properties
# lib/resources/application.properties
spring.datasource.url=sqlite:file:library.db
spring.datasource.pool.max-size=4

# A second database: its own beans, qualifier and properties.
spring.datasources.stats.url=sqlite:file:stats.db
spring.datasources.stats.sql.migration.locations=resources:db/stats

# Migrations: lib/resources/db/migration/V1__books.sql, V2__orders.sql,
# R__views.sql (applied at startup, before any repository is used).
```

```dart
@UseDataSource('stats')                 // a repository on the second one
abstract interface class VisitRepository
    implements ListCrudRepository<Visit, int> {}

@Transactional(transactionManager: 'stats')
Future<void> visit(String page) => ...
```

With `spring.datasource.url` the starter makes (each skipped when the
application declares a bean of its type):

| Bean | What |
|---|---|
| `dataSource` | the primary `DataSource` (a pool; `@Primary`), its schema set up before its first connection |
| `transactionManager` | a `DataSourceTransactionManager` of it (the in-memory one serves only an application with no data source) |
| `jdbcTemplate`, `namedParameterJdbcTemplate`, `jdbcClient` | over the primary data source |
| `<name>DataSource`, `<name>TransactionManager`, `<name>JdbcTemplate`, `<name>NamedParameterJdbcTemplate`, `<name>JdbcClient` | for each `spring.datasources.<name>.url`, qualified `<name>` (fallbacks, so injection by type still finds the primary) |
| `jdbcLogSettings` | the `spring.data.jdbc.*` log switches; in the build by `spring.data.jdbc.show-sql` (below) |
| `jdbcSlowQueryLogSettings` | `spring.data.jdbc.slow-query-threshold` alone, in a build without `jdbcLogSettings` |
| `dataFailureAnalyzer` | explains a URL no driver handles, a failed migration, a schema that does not fit; a startup check (below) |

**What a release build leaves out.** Two modules of the starter are in the
build by a key the generator reads in `application.yml` or
`application.properties` without a profile: `true` keeps the module in
every build, `false` in none, not set in debug builds only (a profile or
a release build ships none of its code; `true` puts it in a profile
build).

| Module | Key | What |
|---|---|---|
| `springBootStarterDataStartupChecksAutoConfiguration` | `spring.main.startup-checks.enabled` | `transactionValidator` (a `@Transactional` method that is not async, or names a manager that does not exist, stops the start; without it, its first call fails), `queryExtensionValidator` (a query compiled for an `EvaluationContextExtension` the application does not have stops the start; without it, the call is interpreted) and `dataFailureAnalyzer` |
| `springBootStarterDataSqlLoggingAutoConfiguration` | `spring.data.jdbc.show-sql` | `jdbcLogSettings`: what `show-sql`, `format-sql` and `show-parameters` do. Without it the slow statements are still logged at warn (`jdbcSlowQueryLogSettings`), the statements at debug and their values at trace |

So `show-sql: true` in `application-dev.yml` turns the statements on in a
debug run, and does nothing in a release build: the build warns about it.

Repositories without `@UseStore` use `jdbc` when a primary data source
exists, `memory` otherwise.

**The schema is ready before any use.** At startup the context applies the
migrations and checks the entities against the schema (a failure stops
the start with its message), and the data source itself holds back every
connection until that is done, so a repository, a `JdbcTemplate`, a
runner or a synchronous `@PostConstruct` that starts a query never sees an
unmigrated database. The entities checked or created are those of the
repositories on that data source (their children come with them);
entities no repository uses are the application's own tables. A
`DataSource` the application declares itself gets the same setup at
startup, but does not hold back early queries.

| Key | Default | Meaning |
|---|---|---|
| `spring.datasource.url` | | `sqlite:file:books.db`, `sqlite::memory:` (one connection: `pool.max-size=1`), `postgresql://user:password@host:5432/shop?sslmode=require`; a leading `jdbc:` is dropped |
| `spring.datasource.username`, `.password` | | when the URL does not carry them; never logged |
| `spring.datasource.driver` | | the driver's name (`sqlite3`, `postgres`) when two handle the scheme |
| `spring.datasource.pool.max-size` | `10` | most connections at once |
| `spring.datasource.pool.min-idle` | `0` | connections kept open when idle |
| `spring.datasource.pool.connection-timeout` | `30s` | the longest wait for a connection |
| `spring.datasource.pool.idle-timeout` | `10m` | an idle connection above `min-idle` older than this is closed |
| `spring.datasource.pool.max-lifetime` | `30m` | a connection older than this is closed when released |
| `spring.datasource.pool.validation` | `true` | check a connection that waited, before handing it out |
| `spring.datasource.sqlite.busy-timeout` | `5000` | milliseconds a connection waits for a lock |
| `spring.datasource.sqlite.base-directory` | working directory | where relative `sqlite:file:` names are looked for; beats `SqliteJdbcDriver.baseDirectory` |
| `spring.datasource.sqlite.isolate` | `false` | `true` opens each connection inside an isolate of its own; beats `SqliteJdbcDriver(isolate:)` |
| `spring.datasource.sqlite.web.module` | `sqlite3.wasm` | in a browser: SQLite as a WebAssembly module, a path beside the page, a `resources:` file, or an `https://` address with its `sha256` (`web.module.location` and `web.module.sha256`); ignored on the other platforms (see "SQLite in a browser") |
| `spring.datasource.postgresql.sslmode` | `prefer` | `disable`, `allow`, `prefer`, `require`, `verify-ca`, `verify-full`; `ssl-root-cert`, `connect-timeout`, `application-name` and `search-path` sit beside it. Like every `postgresql.*` and `sqlite.*` key, also set by a variable (`SPRING_DATASOURCE_POSTGRESQL_SSLMODE=verify-full`, `SPRING_DATASOURCES_SHOP_POSTGRESQL_SSLMODE` for a named database) |
| `spring.datasource.sqlite.location` | `support` | read by the Flutter starter only: `support`, `cache` or `documents`, the directory it sets `base-directory` to |
| `spring.datasources.<name>.*` | | the same keys for a named database, also `sql.init.*`, `sql.migration.*`, `data.jdbc.schema` |
| `spring.sql.init.*`, `spring.sql.migration.*`, `spring.data.jdbc.schema` | see [the configuration reference](https://github.com/farum-azula/spring_dart/blob/main/docs/configuration.md#20-reference-sql-databases) | scripts, migrations, `none` / `validate` (default) / `create` / `create-drop` |
| `spring.jdbc.template.query-timeout` | none | bounds each statement of the `JdbcTemplate` beans |
| `spring.data.jdbc.show-sql`, `format-sql`, `show-parameters` | `false` | statements (and values) at info; the values of a name that looks secret, and the values bound without a name, are masked (see "What the logs hold"). The generator reads `show-sql` too: `true` without a profile keeps the three in every build, `false` in none, not set in debug builds only |
| `spring.data.jdbc.slow-query-threshold` | none | a slower statement is logged at warn, in every build |
| `spring.main.startup-checks.enabled` | debug builds | read by the generator: `true` keeps `transactionValidator`, `queryExtensionValidator` and `dataFailureAnalyzer` in every build, `false` in none |
| `spring.data.memory.lock-timeout` | `10s` | the in-memory store's wait for a row lock |
| `spring.data.store` | `jdbc` with a primary data source, else `memory` | the store of the repositories without `@UseStore` and `@UseDataSource`: `memory`, `jdbc` or the name of another store; the build reads it too (see "Stores") |

**The schema from the entities: `spring.data.jdbc.schema`.** Without
migrations or scripts, the starter can build the tables from your
`@Table` entities, or check them:

| Value | At the start | When the context closes |
|---|---|---|
| `none` | nothing | nothing |
| `validate` (default) | the entities' tables and columns must exist and fit, else the start fails naming each difference | nothing |
| `create` | the missing tables are created (`CREATE TABLE IF NOT EXISTS`); tables already there, and their rows, stay | nothing |
| `create-drop` | the entities' tables are **dropped and created anew**: every start begins with empty tables | the tables are dropped |

`create-drop` is for development and tests. It drops at the start too,
as Hibernate's does, because a run does not always close its context: a
Flutter hot restart, a crash or a killed process leave the tables and
their rows behind, and the next start would otherwise find them. A hot
reload keeps the context, so the data stays. `create` never drops
anything; Hibernate's `create` drops and recreates at every start, ours
only adds what is missing. Neither runs with migrations or `spring.sql.init`
scripts: the start fails naming the two owners of the schema.

```yaml
# lib/resources/application-debug.yml: an empty database at every start of
# a debug build (an app without migrations); validate in the others.
spring:
  data:
    jdbc:
      schema: create-drop
```

**PostgreSQL.** List `postgres` (the `postgres` package is the application's
dependency, never the starter's) and give a `postgresql://` URL, in the
properties or as pasted from Spring Boot (`jdbc:postgresql://host/db`). The
generator writes a `PostgresBinding` over the package and the
`postgresJdbcDriver` bean; the starter's `PostgresJdbcDriver` and
`PostgresDialect` do the rest:

- `?` markers become `$1`, `$2` (`??` is a literal `?`), values are always
  parameters; `int` is `BIGINT`, `DateTime` `TIMESTAMPTZ` (UTC), `bool`
  `BOOLEAN`, `Uint8List` `BYTEA`, `BigInt` `NUMERIC`; generated ids are
  `GENERATED BY DEFAULT AS IDENTITY`, read back with `RETURNING`;
- every isolation level (read uncommitted runs as read committed, as
  PostgreSQL does), read only transactions, savepoints, statement timeouts
  cancelled on the server, transactional DDL, advisory lock for the
  migrations of several instances;
- `@Lock` is `FOR UPDATE` / `FOR SHARE`, `NOWAIT` for a zero timeout,
  `SKIP LOCKED`, `SET LOCAL lock_timeout` for a longer wait;
- errors by SQL state (`23505` a `DuplicateKeyException`, `40001` a
  `CannotSerializeTransactionException`, `40P01` a
  `DeadlockLoserDataAccessException`, `55P03` a `CannotAcquireLockException`,
  `57014` a `QueryTimeoutException`, `42xxx` wrong SQL, `08xxx` a lost
  connection...), with the server's message but never a bound value or a
  password;
- TLS follows `sslmode` (default `prefer`: TLS if the server has it, plain
  text when it has none, which an attacker on the path can force: the driver
  logs a warning, once for each database, when it falls back; use `require`
  or `verify-full` outside development, also through
  `SPRING_DATASOURCE_POSTGRESQL_SSLMODE`);
- text is ordered by the database's collation, not code units as in the
  in-memory store and SQLite;
- a derived `In` / `NotIn` is one array parameter (`= any($1)`), so a list can
  have more than the protocol's 65 535 parameters; SQLite refuses a list past
  its 32 766 with a clear message, and a NUL character in a text is refused
  before it is sent (`InvalidDataAccessApiUsageException`, on every store for
  a derived query).

The [configuration reference](../../../docs/configuration.md#postgresql) has the
URL parameters and every detail. The tests of the driver, the schema, the
locks and the suites memory, SQLite and PostgreSQL share run against a real
server when `SPRING_TEST_POSTGRES_URL` is set; without it each test file
starts a PostgreSQL container of its own when Docker is there (the
containers of `spring_boot_starter_test`, `dart test -t postgres`), and
they are skipped when it is not (tag `postgres`):

```text
docker run --rm -d --name spring-pg-test -e POSTGRES_PASSWORD=test -p 55432:5432 postgres:17
SPRING_TEST_POSTGRES_URL=postgresql://postgres:test@localhost:55432/postgres dart test -t postgres
docker stop spring-pg-test
```

**SQLite on an isolate of its own.** SQLite's calls are synchronous: on
Flutter's UI isolate or a server's event loop, a long query or a wait for a
lock holds everything else. With `spring.datasource.sqlite.isolate=true`
each connection opens its database inside a worker isolate, and every
statement is a message to it. Nothing else changes: transactions,
savepoints, read-only mode, streams (rows come in batches, the cursor is
closed when the stream is cancelled) and errors, with their types, work as
before. Values are copied between the isolates, so a very large result costs
a copy; a connection must be closed (the pool does it when the application
closes), which ends its isolate; if the isolate dies, the pending and the
later statements fail with a `SqlError` whose `connectionLost` is true.
The generated `SqliteBinding` is sent to the isolate, so a binding of your
own must hold no native resource. A loader override of the `sqlite3` package
(`open.overrideFor(...)`) belongs to the isolate that runs it: the one made
in `main` does not reach the worker, which opens the database with the
package's default loader, and the starter has no hook to run code in the
worker. When a platform needs an override, keep the databases on the
caller's isolate with `spring.datasource.sqlite.isolate=false`. In a Flutter
app,
[`spring_boot_starter_flutter`](https://pub.dev/packages/spring_boot_starter_flutter)
turns it on and points `spring.datasource.sqlite.base-directory` at the
app's own directory (`spring.datasource.sqlite.location`: `support`,
`cache` or `documents`): it only sets these properties, the starters do not
depend on each other.

**SQLite in a browser.** An application compiled for the web, with dart2js
or dart2wasm, runs its `sqlite:` data source too: the same URL, repositories,
`@Transactional` methods, migrations and `JdbcClient`. Two things to do: list
`sqlite3` (3.8.0 or later) in the dependencies, and download
`sqlite3.wasm` from the
[release of `sqlite3`](https://github.com/simolus3/sqlite3.dart/releases) of
the version in `pubspec.lock` (`sqlite3-3.9.4`) into the application's `web/`
folder, beside `index.html`. Change the file when that version changes.

```dart
@Table('notes')
class const Note({
  required final String title,
  @Id() final int? id,
});

abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {}

@Service()
class Notebook(final NoteRepository _notes) {
  @Transactional()
  Future<void> writeAll(List<String> titles) async {
    for (final title in titles) {
      await _notes.save(Note(title: title));
    }
  }
}
```

```yaml
# lib/resources/application.yml: the same file on a phone and in a browser
spring:
  datasource:
    url: sqlite:file:notes.db
```

- **Where the data is.** `sqlite:file:` is an IndexedDB database of the site
  and survives a reload; `sqlite::memory:` is gone with the page. The whole
  database is also in memory while it is open, so this is for megabytes, not
  gigabytes.
- **A commit is durable when it returns.** `commit`, and a statement outside a
  transaction, completes once IndexedDB has the change; when the browser
  refuses it (no space left), the call fails and the next connection starts
  from what is stored. Reads wait for nothing. Each such write costs a write
  to IndexedDB, so put many of them in one transaction.
- **A second connection cannot write beside an open transaction** that has
  read or written: there is no WAL. A `requiresNew` method that writes, called
  inside such a transaction, waits `busy-timeout` and fails as busy: call it
  before or after.
- **One tab at a time.** The database is locked (Web Locks API) while a
  connection is open. A second tab waits
  `spring.datasource.sqlite.busy-timeout`, then its start fails, saying the
  database is open in another tab. The browser offers the locks to
  `https://` pages and `localhost` only: elsewhere the start is refused.
- **Queries run on the page's thread.** There are no worker isolates: a long
  query stops the interface. `sqlite.isolate` and the SQLite URI
  parameters other than `mode` are ignored, with one warning when they are
  set. A stream reads all its rows before it gives the first one.
- **Integers above 2^53** come as `BigInt` with dart2js, whose `int` does not
  hold them, and as `int` with dart2wasm. Keep such values as `TEXT`.
- **`ATTACH`** opens a file kept within the database that attaches it, not the
  file of another data source, which cannot be attached.
- **With a Content-Security-Policy**, `script-src` needs
  `'wasm-unsafe-eval'`.

Do not keep the only copy of important data here. The author of `sqlite3`
calls its web library not ready for production, and says the format of its
storage may change; the browser may delete a site's data when space runs out
or when the user clears it, and a power cut may lose the last commit.

The data is not encrypted: every script of the site, and whoever uses the
browser's profile, can read it, so keep no secrets in it. When a user signs
out, delete the rows and then run `VACUUM` (outside a transaction): SQLite
leaves the text of deleted rows in the file until then.

PostgreSQL cannot be reached from a browser, which opens no TCP sockets: the
start says so. Use an API of your server, or
[`spring_boot_starter_supabase`](https://pub.dev/packages/spring_boot_starter_supabase).

**What the logs hold.** Statements are logged at debug without values. The
values are logged at trace (`spring.jdbc.core.StatementCreatorUtils`), or at
info with `spring.data.jdbc.show-parameters=true`, each with the name it is
bound to: the column of a repository's `save`, derived query or `delete`, the
`:name` of a `@Query`. The value of a name that looks secret is written
`******`, in the repository's method line too. Case and separators are
ignored; a name looks secret when, written together, it contains
`password`, `passwd`, `passphrase`, `passcode`, `secret`, `credential`,
`token`, `apikey`, `privatekey`, `accesskey`, `signingkey`,
`encryptionkey`, `sessionid`, `connectionstring`, `mnemonic`,
`seedphrase`, `clientassertion` or `codeverifier`; when one of its words
is `pwd` or `key`; or when its last word is `jwt`, `bearer`,
`authorization`, `cookie`, `session`, `dsn`, `otp`, `pin`, `cvv`, `cvc`,
`hmac`, `assertion` or `verifier`. So `password_hash`, `apiToken`,
`clientSecret`, `sslpassword`, `privatekey` and `card_pin` are masked;
`monkey`, `keyword`, `tokenizer`, `secretary`, `pin_hint` and
`session_timeout` are not. A value bound without a name
(a plain list given to a `JdbcTemplate`) cannot be told from a secret: it is
shown at trace, as Spring does, and masked when `show-parameters` puts it at
info. A password of the URL's user info is never logged, and neither is the
value of a query parameter whose name looks secret
(`?password=…`, `sslpassword`, `token`): the pool's "Starting..." line and
every message about a URL show `password=******`. Names that do not look
secret but hold one (`pw`, `pin_code`) are not masked: name columns so the
rule sees them, or keep trace off in production.

**Input from requests.** A `Sort` or a `Pageable` built from request
parameters never reaches the SQL as text: sort properties are entity
properties (or, for a `@Query`, identifiers, quoted: `a.b`), directions
are `asc` and `desc`. A `@Query` that returns an entity checks the name
against the entity's properties and columns, and one that returns a class
against the class's properties (`authorName` sorts by `author_name`, as the
row mapper matches it) and the entity's; a single column, a `Map` or a
`rowMapper` result knows nothing to check against, and the database answers an
unknown column. A property that does not exist is a
`PropertyReferenceException` (an `InvalidDataAccessApiUsageException`) whose
message writes the name escaped, so a name with a line break cannot forge a
log line. `PageRequest.of` refuses a negative page, a size below one, and a
page and size whose offset would pass 2^53 - 1 (an
`InvalidPagingRequestException`, an `ArgumentError`), so an offset never
wraps around to another page; a `Pageable` of your own with a negative
offset is refused by the stores. A controller's `Pageable` and `Sort`
parameters (the resolver the generator adds with the web starter, see
`WebPaging`) cap `size` at `spring.data.web.pageable.max-page-size`
(2000), and refuse more than 16 properties to sort by
(`InvalidPagingRequestException`, a 400; a limit of this framework, Spring
has none). A sort is an `ORDER BY` oracle: a client can learn the order of
values it cannot read, such as a salary, even when a DTO or a mapper leaves
them out of the answer. Name the properties a request may sort by with
`@AllowedSortProperties(['title', 'year'])` on the parameter (this
framework's own annotation): another one is a `PropertyReferenceException`
(a 400). The build warns about a handler's `Pageable` or `Sort` without it.
Bind request bodies to DTOs, not to entities: an entity
binding lets the client choose the id and the version.

**In a web application.** With
[`spring_boot_starter_web`](https://pub.dev/packages/spring_boot_starter_web)
among the application's dependencies, the generator adds a
`HandlerExceptionResolver` (the bean `dataAccessExceptionResolver`) that
answers an `OptimisticLockingFailureException` or a `DuplicateKeyException`
with a 409, a `PermissionDeniedDataAccessException` with a 403 ("Access
denied"), an `EmptyResultDataAccessException` with a 404, and a
`PropertyReferenceException` ("Invalid sort property") or an
`InvalidPagingRequestException` ("Invalid page or sort request") or an
`InvalidDataArgumentException` ("Invalid request value": a text with a NUL
character, a list longer than a statement binds, a `LIKE` pattern the
database rejects; the caller's value, not a developer's mistake, so the
other `InvalidDataAccessApiUsageException` instances stay a 500) with a 400,
with a fixed detail that never shows the exception's message (the web
starter logs these answers at debug); the starters do not depend on each
other.

A `Pageable` or `Sort` parameter of a controller method is filled from
`?page=&size=&sort=title,desc&sort=year` by the same glue (the bean
`pagingArgumentResolvers`, a `WebMvcConfigurer`), with Spring Data Web's
rules and Spring Boot's properties `spring.data.web.pageable.default-page-size`
(20), `max-page-size` (2000), `one-indexed-parameters` (false),
`page-parameter`, `size-parameter`, `prefix`, `qualifier-delimiter` and
`spring.data.web.sort.sort-parameter`; `@PageableDefault(size:, page:, sort:,
direction:)` and `@SortDefault(sort:, direction:)` go on the parameter, and a
`@Qualifier('x')` reads `x_page`, `x_size`, `x_sort`. A size above the maximum
is cut, a negative or non-numeric page is 0, a size below one is the default.
A sort property the entity does not have is a 400. A returned `Page<T>` is
written as Spring Data 3.3's stable JSON: `{"content": [...], "page": {"size",
"number", "totalElements", "totalPages"}}`.

Durations are written `500ms`, `30s`, `10m`, `PT30S`, or as milliseconds
(`spring.datasource.postgresql.connect-timeout` does not take `PT30S`).
The names of `spring.datasources` are found in property sources that list
their keys (files, the command line), not in an environment variable
alone. The context must be refreshed with `refreshAsync()` (what
`SpringApplication.runAsync` and `ApplicationContextRunner.runAsync` do):
the schema is set up on a connection, which Dart cannot wait for without
`await`. With a SQL data source start the application with
`await runApplicationAsync(args)`; the synchronous `runApplication(args)`
fails at start with a report that says so.

### The rate limiter's buckets: `JdbcRateLimitStore`

The web starter's rate limiter (`spring.web.rate-limit.*`, its
[Rate limiting](../spring_boot_starter_web/README.md#rate-limiting)
section) keeps its buckets in a table of the primary data source when the
application has one: every server on the database then shares the limits,
and they outlive a restart. Nothing to declare; `spring.web.rate-limit.store`
is `jdbc` by default with a primary `DataSource` (set it to `memory` to
keep the counting out of the database).

An acquisition is one statement, atomic in the database and on its clock,
on a connection of its own (a rolled-back transaction of the request has
still been counted):

```sql
-- PostgreSQL; SQLite runs the same with min / max and its own clock.
insert into rate_limit as b (key, tokens, allowed, updated_at, expires_at)
values (:key, :capacity - :permits, true, now, now + :capacity / :refill)
on conflict (key) do update set
  tokens  = <the bucket filled for the time that passed, less :permits when it holds them>,
  allowed = <whether it held them>,
  updated_at = greatest(b.updated_at, excluded.updated_at),
  expires_at = excluded.expires_at
returning allowed, tokens
```

The table:

```sql
create unlogged table if not exists rate_limit (   -- SQLite: a plain table, real and integer
  key text primary key,
  tokens double precision not null,
  allowed boolean not null,
  updated_at double precision not null,              -- seconds since 1970
  expires_at double precision not null               -- when the bucket is full again
);
create index if not exists rate_limit_expires_at on rate_limit (expires_at);
```

The store creates it before its first statement when
`spring.data.jdbc.schema` is `create` or `create-drop` (or
`spring.data.jdbc.rate-limit.create-table: true`). Otherwise it comes
from your migrations: copy `lib/sql/rate_limit/postgresql.sql` or
`lib/sql/rate_limit/sqlite.sql` of this package
(`package:spring_boot_starter_data/sql/rate_limit/...`).
`spring.data.jdbc.rate-limit.table` renames the table (`name` or
`schema.name`). Rows of buckets that are full again are deleted about
once a minute, in the background of an acquisition; in a function that
work goes to the context's `BackgroundWorkTracker`, so it is not lost
when the instance stops after the response. For a database the starter has no statements for, declare
a `RateLimitStatements` bean. Spring has no counterpart; Bucket4j's JDBC
`ProxyManager` is the nearest.

### Locks across servers: `JdbcLockRegistry`

`JdbcLockRegistry` is a `LockRegistry` (the core's, Spring Integration's
`LockRegistry`) whose locks are rows of a table: every server on the
database shares them. It is the registry of
`spring.task.scheduling.lock.registry: jdbc`, which runs each slot of a
`@Scheduled` task on one server (the scheduling starter's
[locks](../spring_boot_starter_scheduling/README.md#one-run-on-all-servers-locks)):

```yaml
# lib/resources/application.yml (no profile: the build reads it)
spring:
  datasource:
    url: postgresql://db.internal:5432/app
  task:
    scheduling:
      lock:
        enabled: true
        registry: jdbc
```

With the properties, the starter registers the registry on the primary
`DataSource`; `registry: jdbc` without one fails the start naming
`spring.datasource.url`. Without them, or for locks of your own work,
declare it:

```dart
@Configuration()
class Locks {
  @Bean()
  LockRegistry lockRegistry(DataSource dataSource) =>
      JdbcLockRegistry(dataSource);
}

// Anywhere: one server at a time rebuilds the report.
final lock = registry.obtain('report');
if (await lock.tryLock(lease: const Duration(minutes: 5))) {
  try {
    await buildReport();
  } finally {
    await lock.unlock();
  }
}
```

Each step is one statement on a connection of its own, atomic in the
database and on its clock, so the servers' clocks do not matter:

```sql
-- PostgreSQL; SQLite runs the same on its own clock.
insert into spring_lock as l (lock_key, holder, expires_at)
values (:key, :holder, clock_timestamp() + :lease)
on conflict (lock_key) do update
  set holder = excluded.holder, expires_at = excluded.expires_at
  where l.holder = excluded.holder or l.expires_at <= clock_timestamp()
```

The lock is taken when a row changed; `renew` and `unlock` update or
delete the row only where the holder is still the caller's, and throw a
`LockLostException` when another holder took it after the lease ran out.
A holder is random (16 bytes from a secure generator), new for each
`obtain`.

The table:

```sql
create table if not exists spring_lock (
  lock_key text primary key,
  holder text not null,
  expires_at timestamp with time zone not null  -- SQLite: real, seconds since 1970
);
```

| Property | Default | Meaning |
|---|---|---|
| `spring.data.jdbc.lock-registry.table` | `spring_lock` | the table (`name` or `schema.name`) |
| `spring.data.jdbc.lock-registry.initialize-schema` | `embedded` | `embedded`: the registry creates the table on an in-memory database only; `always`: on any; `never`: not at all |

The table is checked at the start: when it cannot be read the start
fails, saying which migration to copy and which property to set. In
production, create it with a migration: copy
`lib/sql/lock/postgresql.sql` or `lib/sql/lock/sqlite.sql` of this
package (`package:spring_boot_starter_data/sql/lock/...`); the
application then needs only to read and write its rows. For a database
the starter has no statements for, declare a `LockRegistryStatements`
bean (`supports`, `createTable`, `acquire`, `renew`, `release`). Spring
Integration's counterpart is its `JdbcLockRegistry` over a
`DefaultLockRepository` (table `INT_LOCK`).

### Sessions per user: `JdbcSessionHook`

A `JdbcSessionHook` bean prepares the database session of a connection
for the work about to run on it: the way to run every statement as the
current user (a role and the user's claims, for row-level security), to
set a tenant or a search path. All the beans of the type run, in `@Order`,
on every `DataSource` bean:

```dart
@Component()
class CurrentUserSession extends JdbcSessionHook {
  CurrentUserSession(this.users);
  final CurrentUser users;

  // Right after a transaction began: transaction scope, gone at its end.
  @override
  Future<void> afterBegin(ConnectionHolder transaction) async {
    await transaction.connection.query(
      "select set_config('app.user_id', ?, true)",
      [users.id],
    );
  }

  // Around one unit of work outside a transaction, on a pooled connection.
  @override
  Future<void> beforeWork(DataSource dataSource, JdbcConnection c) async {
    await c.query("select set_config('app.user_id', ?, false)", [users.id]);
  }

  @override
  Future<void> afterWork(DataSource dataSource, JdbcConnection c) =>
      c.execute('reset app.user_id');
}
```

`afterBegin` runs once for each transaction, before its first statement
(every `DataSourceTransactionManager` of the data source calls it);
`beforeWork` and `afterWork` run around each call of `JdbcTemplate`,
`JdbcClient` or a repository outside a transaction (a stream until it
ends), `afterWork` in reverse order. A hook that fails before the work
fails it and the connection is closed; a hook that fails after it is
logged and the connection is closed instead of going back to the pool, so
no statement runs unprepared and no connection is reused with another
user's state. Migrations, the schema initializer and the health check do
not go through the hooks. A statement the database refuses for a missing
privilege or a row-level security policy (PostgreSQL's `42501`) is a
`PermissionDeniedDataAccessException`.

## Stores: what a store can do

A repository talks to a `DataStore`: the in-memory one, the SQL one
(`JdbcDataStore`), or one of another package registered under its
`@UseStore` name. A store says what it has beyond the CRUD and derived
queries in `capabilities`, and a repository that uses more fails at
startup, with the method, the store and the fix:

| Capability | Used by | Memory | SQL | Interface of the store |
|---|---|---|---|---|
| `transactions` | `@Transactional`, atomic writes | yes | yes | `TransactionalDataStore` |
| `locks` | `@Lock` | yes | yes | |
| `queries` | the SQL of `@Query` | no | yes | |
| `functions` | `@Procedure` (database functions) | no | PostgreSQL | `FunctionDataStore` |
| `changes` | streams of changes | yes | no | `ChangeStreamDataStore` |

```text
Invalid repository StockRepository:
  - StockRepository.findBySku: @Lock needs a store with row locks, and the
    rest store is none: use a SQL store (@UseStore('jdbc') with
    spring.datasource.url), or remove @Lock (a @Version checks concurrent
    writes without a lock)
```

**The store of a repository** is its `@UseStore('name')`; else the SQL
store with a `@UseDataSource`; else `spring.data.store` (`memory`, `jdbc`
or the name of any other store) when it is set; else `jdbc` with a primary
data source and `memory` without. A name of no store fails the start with
the stores there are.

The starter's in-memory store is the bean `inMemoryDataStore`; a bean of
that name replaces it. Any other `InMemoryDataStore` bean is an extra store
that `@UseStore('<its name>')` selects: the default `memory` store and the
primary `transactionManager` stay the starter's, and two stores of one name
fail the start.

**Checked by the build.** A package describes its store to the build with
a constant in (or exported by) its `lib/spring_auto_configuration.dart`,
and the starter describes `memory` and `jdbc` the same way:

```dart
@DataStoreDeclaration()
const documentStore = DataStoreDescriptor(
  'documents',
  capabilities: DataStoreCapabilities(changes: true),
  // The default store when the application's application.yml (without a
  // profile) sets every `whenProperty` and none of `unlessProperty`.
  defaultWhen: DataStoreDefault(
    whenProperty: ['documents.url'],
    unlessProperty: ['spring.datasource.url', 'spring.data.store'],
  ),
  // The store's own fix for what it lacks, said before the general one.
  fixes: {
    DataStoreCapability.transactions:
        'set documents.sql-url to keep the documents in SQL',
  },
);
```

When the build knows the store of a repository (`@UseStore`,
`@UseDataSource`, `spring.data.store` in `application.yml` or
`application.properties`, or the first described store whose `defaultWhen`
holds) and the store is described, the error above is a build error, in
the list of the repository's problems. So is a `@Transactional` (without a
`transactionManager:`) on any bean when the application's default store is
described without transactions. A capability that depends on the database
(`functions` of the SQL store) is declared `true` and decided at startup;
a store nothing describes is checked at startup only.

**Database functions.** A method with `@Procedure('name')` calls the function
with its parameters as named arguments, each named in snake case
(`accountId` → `account_id`), and reads its rows as the rows of a `@Query`
are: the entity, a described class, a single column; as a `List`, a
`Set`, a `Stream`, one value or nothing. On PostgreSQL the call is
`select * from "name"("argument" => ?)`, in the caller's transaction.

```dart
abstract interface class Accounts implements CrudRepository<Account, int> {
  @Procedure('transfer')
  Future<void> transfer(int fromId, int toId, int amount);

  @Procedure('accounts_over')
  Future<List<Account>> over(int balance);
}
```

**Changes of rows.** Two more kinds of derived methods, on a store that
reports its changes (the in-memory store does, at commit, never from a
transaction that rolls back):

```dart
abstract interface class Tasks implements CrudRepository<Task, int> {
  // The result of the query, emitted when the stream is listened to and
  // again after every change that concerns it.
  Stream<List<Task>> watchByListIdOrderByPositionAsc(int listId);

  // Every task: nothing after `By`, as `findAllBy()`.
  Stream<List<Task>> watchAllBy(Sort sort);

  // The inserts, updates and deletes of the rows the conditions match,
  // each with the row after and before.
  Stream<RowChange<Task>> changesByListId(int listId);
}
```

A `watch…By` method takes what a find takes (`First`/`Top`, `Distinct`,
`OrderBy`, a `Sort` or a `Pageable`) and returns `Stream<List<T>>`; it
never runs two queries at once, and cancelling the subscription stops the
store's reporting. A `changes…By` method returns `Stream<RowChange<T>>`
and has conditions only. Any other return type is a build error.
`stream…By` keeps its meaning (the result once, as a stream).
`CriteriaMatcher` tests an instance or a row against a `Criteria` without
a database.

**A store's own queries.** A store with a query language of its own (the
REST API of `spring_boot_starter_supabase`, a document database) gives it
an annotation marked `@QueryAnnotation` with the store's name, as `@Query`
is the annotation of SQL, and implements `StoreQueryDataStore`:

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@QueryAnnotation('documents')
class DocumentQuery {
  const DocumentQuery(this.value);

  final String value;
}

// The reads and writes of the store are those of any DataStore (left
// abstract here); what it adds is its query language.
abstract class DocumentStore implements StoreQueryDataStore {
  @override
  String get name => 'documents';

  @override
  bool runsStoreQuery(StoreQueryMethod method) =>
      method.annotation is DocumentQuery;

  // What is wrong with a method, found when the repository is created.
  @override
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => [
    if ((method.annotation as DocumentQuery).value.trim().isEmpty)
      '$where: @DocumentQuery has no text',
  ];

  // The SpEL of the text's `:#{...}` places, in its order (none here).
  @override
  List<String> storeQueryExpressions(StoreQueryMethod method) => const [];

  // The rows of the text, with the arguments by the names of the
  // parameters and the values of its expressions.
  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) async => [
    {'id': 1, 'title': 'Dune', 'tag': arguments['tag']},
  ];
}
```

A repository method with the annotation runs its text on that store:

```dart
@Table('notes')
class Note {
  Note({required this.title, required this.tag, this.id});

  @Id()
  int? id;

  String title;
  String tag;
}

@UseStore('documents')
abstract interface class Notes implements DataRepository<Note, int> {
  @DocumentQuery('tag = :tag')
  Future<List<Note>> byTag(String tag);

  @DocumentQuery('tag = :tag')
  Stream<Note> streamByTag(String tag);
}
```

The generated class gives the method a constant `StoreQueryMethod` (the
annotation, the parameters, the shape of the result) and calls
`operations.storeQuery` or `storeQueryStream`; the rows are read as the
rows of a `@Query` are: the entity (with its children, through
`RowReadingDataStore.readAggregates` when the store is one), a class of
yours, a single column; as a `List`, a `Set`, a `Stream` or one value.
The build refuses a method with two store queries, one with `@Query`,
`@Procedure`, `@Modifying` or `@Lock` beside it, a `Pageable` or `Sort`
parameter (the text has its own window and order), a `Page` or a `Slice`,
and, when it knows the repository's store, a repository on another store
than the annotation's. When the repository is created, the store says what
is wrong with each method (`storeQueryProblems`), in one error with the
repository's other problems.

A language with SpEL places (`:#{#tag.trim()}`, as in a `@Query`) lists
them in `storeQueryExpressions`, in the order of the text. The repository
evaluates them at each call with what a `@Query`'s expressions have (the
arguments as `#name`, `#p0` and `#a0`, the beans as `@name`,
`#entityName` for the entity's table, `#methodName`, the names of the
`EvaluationContextExtension`s: Spring Security's `principal`) and gives their
values to `runStoreQuery`, in the same order. The build compiles the
expressions of a language it knows (the Supabase starter's
`@PostgrestQuery`) into the method's `StoreQueryMethod`; the others are
interpreted. One that does not parse fails the creation of the
repository.

## Testing: `@DataTest`

A test class marked `@DataTest()` runs on the repositories of the
application only: its data beans, an in-memory SQLite database (the
migrations applied, or the tables made from the entities) and a transaction
around every test that is rolled back afterwards. The services, controllers
and runners of the application are not in the context, and
[`spring_boot_starter_test`](https://pub.dev/packages/spring_boot_starter_test)
runs it (a dev dependency; the starters do not depend on each other, the
generator joins them in `test/spring_gen/<name>.test.spring.dart`).

```dart
@DataTest()
class BookRepositoryTest {
  @Autowired()
  late BookRepository books;

  @Test()
  Future<void> findsABookByItsTitle() async {
    await books.save(Book(title: 'Dune', year: 1965));
    expect(await books.findByTitle('Dune'), hasLength(1));
  } // rolled back: the next test starts with no books
}

void main() => runSpringTests();
```

`@Commit()` (or `@Rollback(false)`) on a test, a class or a `@Nested` group
commits instead; `@BeforeEach` and `@AfterEach` run inside the transaction;
`@DataTest(include: [Library])` adds beans of the application, and
`replaceDatabase: false` keeps the configured database;
`@DataTest(transactionManager: 'stats')` runs the tests in the transaction of
that one manager (and no other) instead of every manager the repositories
use, and `@Transactional(transactionManager: 'stats')` on a test method (or a
`@Nested` group) does it for that test alone. The in-memory
database is one connection, so a test cannot start a `requiresNew`
transaction on it. [Testing, section 19](../../../docs/testing.md#19-data-tests-datatest)
has the details; `DataTestSetup` and `runInTestTransaction`
(`package:spring_boot_starter_data/testing.dart`) do the same for tests
written as functions.

## Differences from Spring

- The repository marker is `DataRepository` (`@Repository` is the
  stereotype annotation), a sort step is `SortOrder` (`@Order` orders
  beans).
- Dart has no overloading: `findAll()`, `findAllSorted(Sort)` and
  `findAllPaged(Pageable)`.
- The database and store of a repository: `@UseDataSource('analytics')`,
  `@UseStore('memory')`.
- Every method is asynchronous (`Future` or `Stream`).
- An order that ignores case (`SortOrder.ignoreCase`,
  `?sort=name,ignorecase`) lowers the column only for a `String` or an
  enum property; for any other property it is a plain order, so a client
  cannot get a database error out of `?sort=id,ignorecase` on PostgreSQL.
  Spring Data JPA lowers `String` properties only. A sort name of a
  `@Query` method that is no property of the entity is still lowered as
  asked.
- References: `AggregateReference` or `@Reference(Author) int authorId`
  (Spring Data JDBC has only the first), with foreign keys, `@OnDelete`
  (Hibernate's name) and `@Unique` / `@UniqueConstraint` (JPA's names).
  Spring Data JDBC 4.2 writes the foreign keys of an `AggregateReference`
  in the schema it generates (and in its Liquibase changesets), but has
  no `@OnDelete`, no unique constraints and no `@Reference` on a plain id.
- `@Transactional(transactionManager: 'x')` instead of a positional value;
  every exception rolls back unless listed in `noRollbackFor` (Dart has
  no checked exceptions); when `rollbackFor` and `noRollbackFor` both match,
  the entry closest to the exception's class wins, as in Spring.
- At the end of a transaction every synchronization gets its
  `afterCommit`, `savepoint` and `savepointRollback` even when one before
  it throws (Spring's `TransactionSynchronizationUtils.invokeAfterCommit`
  stops at the first exception); the first exception is thrown once the
  `afterCompletion` callbacks have run, the later ones are logged. Once
  the outcome is decided, `registerSynchronization` throws
  `IllegalTransactionStateException` (Spring takes a synchronization in
  `afterCommit` and calls only its `afterCompletion`). See
  [Work at the end](#work-at-the-end-transactionsynchronization).
- A store declares its `DataStoreCapabilities`, and a repository that
  needs more fails at startup (Spring Data has a module for each store
  instead). `@Procedure('name')` calls a database function (Spring Data JPA's
  `@Procedure`; Spring Data JDBC has none); `RowChange` streams have no
  counterpart in Spring Data JDBC.
- `JdbcSessionHook` beans prepare the connections' sessions; Spring has
  `DataSourceTransactionManager.prepareTransactionalConnection` to
  override and `DataSource` adapters.
- Entity callbacks: the type argument of a callback class is read by the
  build (Spring reads it by reflection), so a class it does not read is
  refused, with what to change. `@Order` on a `@Bean` method orders its
  callback (as `ObjectProvider.orderedStream` does; Spring Data's lookup
  of callbacks ignores it). The save and delete callbacks and events
  carry no `AggregateChange`. The auditing of
  `JdbcAggregateTemplate.insert` marks the aggregate created, whatever its
  id says (Spring's marks an aggregate with an id modified only).
- `JdbcAggregateTemplate` works on any store of the application (Spring's
  on its JDBC data source only); its entity type is a type argument
  (`findById<Note>(id)`), not a `Class` parameter.
- `@DataTest` replaces `@DataJdbcTest` with `@AutoConfigureTestDatabase`: it
  is transactional by itself, and the database is always an in-memory SQLite
  one (`replaceDatabase: false` keeps yours).
- An `EvaluationContextExtension` gives the bare names of an expression
  only: `#book.name` stays the book's (in Spring Data, an extension's
  property `name` answers it too, whatever value it is read on). Its
  `functions` are Dart functions (or a `VarargsFunction`), and its root
  object is read as an `@Introspected` class or through its `customize`,
  where Spring reads it by reflection. Spring Security's extension takes the
  beans of `@PreAuthorize` (a `RoleHierarchy`...), which Spring Boot's
  `SecurityEvaluationContextExtension` bean ignores.
- The extensions apply to every `:#{...}` expression of a query. Spring
  Data gives an expression only the extensions whose names it reads at its
  top level (`ExpressionDependencies`), so in Spring an expression that
  reads no bare name has none, and `security.principal` finds no
  extension whose root object is typed. The lookup itself (the id first,
  then the extensions sorted and asked from the last) is Spring's. Two
  extensions of one id stop the start, where Spring Data fails each
  evaluation.
- A `@Cacheable` or `@CachePut` on a query that reads the current user,
  with a key that does not, fails the build ("Caching a query that reads
  the user"); Spring caches the rows under the arguments, for every user.
