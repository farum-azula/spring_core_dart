// What the generator writes for a data repository of
// spring_boot_starter_data, an interface extending `DataRepository`: a class
// extending `SimpleRepository` (the CRUD methods) with one line for each
// other method, and no description of the methods for the starter to read at
// start up. A derived query (`findByTitleAndYear`) is parsed and checked by
// the build, which writes it as a constant `PartTree`: a wrong name is a
// build error, listed with every other problem of the interface.
//
// The sources use the real starter, so the generated code is checked
// against the real runtime API.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/data/part_tree_parser.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

const _scan = r'''
import 'package:pkg/spring_gen/src/beans.spring.dart';
import 'package:spring_core_dart/spring_core_dart.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _header =
    "import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';\n";

// The entities of the tests: properties named like the keywords of method
// names (`Or`, `And`, `In`, `Is`), every kind of property, a child.
const _entities = '''
enum Status { draft, published }

@Table('authors')
class Author {
  Author({this.id, required this.name});

  @Id()
  int? id;

  String name;
}

@Table('chapters')
class Chapter {
  Chapter({required this.number});

  int number;
}

@Table('books')
class Book {
  Book({this.id, required this.title, this.year = 0});

  @Id()
  int? id;

  String title;
  int year;
  double price = 0;
  bool inStock = true;
  int orderNumber = 0;
  String origin = '';
  String android = '';
  String isbn = '';
  String? notes;
  int? between;
  String URL = '';
  String address = '';
  DateTime? published;
  Status status = Status.draft;
  AggregateReference<Author, int>? author;

  @Reference(Author)
  int? writerId;

  @MappedCollection()
  List<Chapter> chapters = [];

  @Transient()
  String cache = '';
}

class BookCard {
  const BookCard({required this.title});

  final String title;
}
''';

Future<TestBuilderResult> _build(
  String model, {
  ProxyMode proxyMode = ProxyMode.none,
  String header = _header,
  String entities = _entities,
  Map<String, String> files = const {},
  PackageDirectories? packageDirectories,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(
      generations: packageGenerations,
      proxyMode: proxyMode,
      packageDirectories: packageDirectories,
    ),
    {
      'pkg|lib/src/beans.dart': _scan,
      'pkg|lib/src/model.dart': '$header$entities$model',
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

String _normalize(String code) => code
    .replaceAll(RegExp(r'\b_i\d+\.'), '')
    .replaceAll(RegExp(r'\s'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (m) => m[1]!);

Matcher _has(String code) => contains(_normalize(code));

/// The generated module for [model] (declarations after the entities).
Future<String> _generate(
  String model, {
  ProxyMode proxyMode = ProxyMode.none,
  String header = _header,
  String entities = _entities,
  Map<String, String> files = const {},
}) async {
  final result = await _build(
    model,
    proxyMode: proxyMode,
    header: header,
    entities: entities,
    files: files,
  );
  expect(result.errors, isEmpty);
  return moduleText(
    result,
    AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
  );
}

/// The build errors for [model].
Future<String> _errors(
  String model, {
  String header = _header,
  Map<String, String> files = const {},
  PackageDirectories? packageDirectories,
}) async => (await _build(
  model,
  header: header,
  files: files,
  packageDirectories: packageDirectories,
)).errors.join('\n');

/// An interface `BookRepository` with [methods] as its body.
String _bookRepository(String methods) =>
    '''
abstract interface class BookRepository
    implements ListCrudRepository<Book, int> {
$methods
}
''';

// A method of the catalogue of valid names, written as
// `declaration :: expectation`, and the `PartTree` the build writes for it.
//
// The declaration is Dart without a return type (a `Future<List<Book>>`) or
// with one. The expectation is the predicate and, after `;`, the options:
//
//  * predicate: `-` for none, else parts joined by `&` (And), the
//    alternatives by `|` (Or); a part is `property`, `property:type` or
//    `property:type:i` for a part that ignores case (`title::i` for the
//    default type);
//  * options: `count`, `exists` or `delete`, `max=3`, `distinct`, and
//    `sort=+title,-year`.
//
// `findByTitle(String t) :: title` is the tree
// `PartTree(r'findByTitle', [OrPart([Part(r'title')])])`.
class _Case {
  _Case(String row) {
    final [source, expectation] = row.split(' :: ');
    declaration = RegExp(r'^\w+\(').hasMatch(source)
        ? 'Future<List<Book>> $source;'
        : '$source;';
    name = RegExp(r'(\w+)\(').firstMatch(source)!.group(1)!;
    expected = _expected(name, expectation);
  }

  late final String declaration;
  late final String name;
  late final String expected;

  static String _expected(String name, String expectation) {
    final [predicate, ...options] = [
      for (final part in expectation.split(';')) part.trim(),
    ];
    var kind = 'find';
    int? max;
    var distinct = false;
    var sort = <String>[];
    for (final option in options.expand((o) => o.split(' '))) {
      if (option.startsWith('max=')) {
        max = int.parse(option.substring(4));
      } else if (option == 'distinct') {
        distinct = true;
      } else if (option.startsWith('sort=')) {
        sort = [
          for (final order in option.substring(5).split(',')) _order(order),
        ];
      } else if (option.isNotEmpty) {
        kind = option;
      }
    }
    final alternatives = predicate == '-'
        ? <String>[]
        : [
            for (final and in predicate.split(' | '))
              'OrPart([${[
                for (final part in and.split(' & ')) _part(part),
              ].join(', ')}])',
          ];
    final subject = kind == 'find' && max == null && !distinct
        ? ''
        : ', subject: Subject(SubjectKind.$kind'
              "${max == null ? '' : ', maxResults: $max'}"
              "${distinct ? ', distinct: true' : ''})";
    final order = sort.isEmpty ? '' : ', sort: Sort([${sort.join(', ')}])';
    return "static const _$name = PartTree(r'$name', "
        '[${alternatives.join(', ')}]$subject$order);';
  }

  // `-year` is `SortOrder.desc(r'year')`.
  static String _order(String order) {
    final direction = order.startsWith('-') ? 'desc' : 'asc';
    return "SortOrder.$direction(r'${order.substring(1)}')";
  }

  static String _part(String text) {
    final [property, ...rest] = text.split(':');
    final type = rest.isEmpty || rest[0].isEmpty ? 'simpleProperty' : rest[0];
    final ignoreCase = rest.length > 1 && rest[1] == 'i';
    // `ignoreCase` is the third positional parameter of `Part`.
    return "Part(r'$property'"
        "${type == 'simpleProperty' && !ignoreCase ? '' : ', PartType.$type'}"
        "${ignoreCase ? ', true' : ''})";
  }
}

const _books = 'Future<List<Book>>';

const _chapterReference = 'AggregateReference<Chapter, int>';

// The catalogue of valid names, one method each: a row per line; a line that
// starts with spaces goes on with the one before (with no space before a
// parenthesis), and `#` starts a comment.
Iterable<String> _rows(String table) sync* {
  var row = '';
  for (final line in table.split('\n')) {
    if (line.startsWith('#')) {
      continue;
    }
    if (line.startsWith('  ')) {
      row += '${line.trim().startsWith('(') ? '' : ' '}${line.trim()}';
      continue;
    }
    if (row.isNotEmpty) {
      yield row;
    }
    row = line.trim();
  }
  if (row.isNotEmpty) {
    yield row;
  }
}

final List<_Case> _cases = [
  // The prefix is the subject.
  for (final prefix in ['find', 'read', 'get', 'query', 'search', 'stream'])
    '${prefix}ByTitle(String t) :: title',
  ..._rows('''
Future<int> countByTitle(String t) :: title ; count
Future<bool> existsByTitle(String t) :: title ; exists
Future<int> deleteByTitle(String t) :: title ; delete
Future<int> removeByTitle(String t) :: title ; delete
# First and Top, with and without a number; other words are ignored.
findFirstByTitle(String t) :: title ; max=1
findTopByTitle(String t) :: title ; max=1
findTop10ByTitle(String t) :: title ; max=10
findFirst3ByTitle(String t) :: title ; max=3
findBooksByTitle(String t) :: title
findFirstBooksByTitle(String t) :: title ; max=1
findAllByTitle(String t) :: title
getAllBooksByYear(int y) :: year
# Distinct anywhere in the subject.
findDistinctByTitle(String t) :: title ; distinct
findDistinctTop2ByTitle(String t) :: title ; max=2 distinct
findTop2DistinctByTitle(String t) :: title ; max=2 distinct
Future<int> countDistinctByTitle(String t) :: title ; count distinct
# An empty predicate matches everything.
findAllBy() :: -
findBy() :: -
Future<int> countBy() :: - ; count
findAllByOrderByTitleAsc() :: - ; sort=+title
# And binds tighter than Or.
findByTitleOrYearAndPrice(String t, int y, double p) :: title | year & price
findByTitleAndYearOrPrice(String t, int y, double p) :: title & year | price
findByYearBetweenAndTitleOrInStockTrue(int a, int b, String t)
  :: year:between & title | inStock:isTrue
# Properties that contain Or, And and keywords stay whole.
findByOrderNumber(int v) :: orderNumber
findByOrigin(String v) :: origin
findByAndroid(String v) :: android
findByIsbn(String v) :: isbn
findByInStock(bool v) :: inStock
findByNotes(String? v) :: notes
findByBetween(int? v) :: between
findByURL(String v) :: URL
findByAddress(String v) :: address
findByOrderNumberAndOriginOrAndroidAndIsbn
  (int a, String b, String c, String d)
  :: orderNumber & origin | android & isbn
findByOrderNumberOrderByOrigin(int n) :: orderNumber ; sort=+origin
# Keywords on properties named like keywords.
findByNotesNull() :: notes:isNull
findByNotesNotNull() :: notes:isNotNull
findByBetweenIn(List<int> v) :: between:in_
findByInStockNot(bool v) :: inStock:negatingSimpleProperty
findByURLContaining(String v) :: URL:containing
# Ignore case, on one part and on all.
findByTitleIgnoreCase(String t) :: title::i
findByAddressIgnoringCase(String t) :: address::i
findByTitleContainingIgnoreCase(String t) :: title:containing:i
findByTitleIgnoreCaseAndOrigin(String t, String o) :: title::i & origin
findByTitleAndYearAndOriginAllIgnoreCase(String t, int y, String o)
  :: title::i & year & origin::i
findByIsbnAndPriceAndAndroidAllIgnoringCase(String t, double y, String o)
  :: isbn::i & price & android::i
findByTitleAllIgnoreCaseOrderByYear(String t) :: title::i ; sort=+year
findByNotesNullAndOriginAllIgnoreCase(String t) :: notes:isNull & origin::i
# Order by.
findByYearOrderByYearDescTitleAscOriginAscAndroid(int y)
  :: year ; sort=-year,+title,+origin,+android
findAllByOrderByYear() :: - ; sort=+year
findAllByOrderByOrderNumberDesc() :: - ; sort=-orderNumber
# Every keyword and alias.
findByYearBetween(int a, int b) :: year:between
findByYearIsBetween(int a, int b) :: year:between
findByNotesIsNotNull() :: notes:isNotNull
findByNotesIsNull() :: notes:isNull
findByYearLessThan(int y) :: year:lessThan
findByYearIsLessThan(int y) :: year:lessThan
findByYearBefore(int y) :: year:lessThan
findByYearIsBefore(int y) :: year:lessThan
findByYearLessThanEqual(int y) :: year:lessThanEqual
findByYearIsLessThanEqual(int y) :: year:lessThanEqual
findByYearGreaterThan(int y) :: year:greaterThan
findByYearIsGreaterThan(int y) :: year:greaterThan
findByYearAfter(int y) :: year:greaterThan
findByYearIsAfter(int y) :: year:greaterThan
findByYearGreaterThanEqual(int y) :: year:greaterThanEqual
findByYearIsGreaterThanEqual(int y) :: year:greaterThanEqual
findByTitleNotLike(String t) :: title:notLike
findByTitleIsNotLike(String t) :: title:notLike
findByTitleLike(String t) :: title:like
findByTitleIsLike(String t) :: title:like
findByTitleStartingWith(String t) :: title:startingWith
findByTitleIsStartingWith(String t) :: title:startingWith
findByTitleStartsWith(String t) :: title:startingWith
findByTitleEndingWith(String t) :: title:endingWith
findByTitleIsEndingWith(String t) :: title:endingWith
findByTitleEndsWith(String t) :: title:endingWith
findByTitleNotContaining(String t) :: title:notContaining
findByTitleIsNotContaining(String t) :: title:notContaining
findByTitleNotContains(String t) :: title:notContaining
findByTitleContaining(String t) :: title:containing
findByTitleIsContaining(String t) :: title:containing
findByTitleContains(String t) :: title:containing
findByYearNotIn(List<int> y) :: year:notIn
findByYearIsNotIn(List<int> y) :: year:notIn
findByYearIn(List<int> y) :: year:in_
findByYearIsIn(List<int> y) :: year:in_
findByInStockTrue() :: inStock:isTrue
findByInStockIsTrue() :: inStock:isTrue
findByInStockFalse() :: inStock:isFalse
findByInStockIsFalse() :: inStock:isFalse
findByYearNot(int y) :: year:negatingSimpleProperty
findByYearIsNot(int y) :: year:negatingSimpleProperty
findByYearIs(int y) :: year
findByYearEquals(int y) :: year
findByYear(int y) :: year
# The example of the docs.
findTop5ByTitleContainingIgnoreCaseAndYearGreaterThanOrderByYearDesc
  (String title, int year)
  :: title:containing:i & year:greaterThan ; max=5 sort=-year
# Parameters that fit the property: nullable, num, dynamic, Object, ...
findByOrderNumberIs(int? v) :: orderNumber
findByOrderNumberEquals(num v) :: orderNumber
findByOrderNumberIsNot(dynamic v) :: orderNumber:negatingSimpleProperty
findByOrderNumberNot(Object v) :: orderNumber:negatingSimpleProperty
findByPrice(int v) :: price
findByPriceIs(double v) :: price
findByPublished(DateTime v) :: published
findByStatus(Status v) :: status
findByTitleIs(String? v) :: title
# ... a reference by the reference or by its id, an id marked @Reference.
findByAuthor(int v) :: author
findByAuthorIs(AggregateReference<Author, int> v) :: author
findByAuthorEquals(Object v) :: author
findByAuthorIn(List<int> v) :: author:in_
findByWriterId(int v) :: writerId
# In takes a collection of elements that fit.
findByOriginNotIn(Set<String> v) :: origin:notIn
findByAddressIn(Iterable<String> v) :: address:in_
findByIsbnIn(List<Object> v) :: isbn:in_
findByAndroidIn(dynamic v) :: android:in_
# Sort and Pageable are no part of the name, wherever they are.
findByTitleAndOrigin(String t, Sort s, String o) :: title & origin
findByIsbnAndAndroid(Pageable p, String a, String b) :: isbn & android
findByAddressAndURL(String a, String u, Pageable p) :: address & URL
findByYearBetweenAndPrice(int a, Pageable p, int b, double c)
  :: year:between & price
findTop3ByNotes(String? t, Pageable p) :: notes ; max=3
# Return types: the entity, nullable or not, collections, streams, pages.
Future<Book> findByTitleIsNot(String t) :: title:negatingSimpleProperty
Future<Book?> findFirstByIsbn(String t) :: isbn ; max=1
Future<Set<Book>> findByAddressNot(String t) :: address:negatingSimpleProperty
Future<Iterable<Book>> findByOriginIs(String t) :: origin
Stream<Book> streamByYear(int y) :: year
Future<Page<Book>> findByPriceAfter(double p, Pageable a) :: price:greaterThan
Future<Slice<Book>> findByPriceBefore(double p, Pageable a) :: price:lessThan
Future<List<Book>?> findByIsbnLike(String p) :: isbn:like
Future<void> deleteByYearIs(int y) :: year ; delete
Future<List<Book>> removeByYearIs(int y) :: year ; delete
Future<int?> countByYearIs(int y) :: year ; count
'''),
].map(_Case.new).toList();

// The core's description of a class, `Introspection` followed by [code]
// (`<Book>(`) in the flattened output, and not the data starter's
// `EntityIntrospection<Book>`.
Matcher _introspection(String code) =>
    matches(RegExp('(?<!Entity)Introspection${RegExp.escape(code)}'));

void main() {
  group('the class of a repository', () {
    const model = '''
// CRUD only: nothing to write.
abstract interface class AuthorRepository
    implements ListCrudRepository<Author, int> {}

abstract interface class Searchable<T> {
  Future<List<T>> findByTitleContaining(String part);

  @Query('select count(*) from books')
  Future<int> total();
}

class Rules {
  const Rules(this.types);
  final List<Type> types;
}

class OutOfStock implements Exception {}

@Repository('library')
@UseStore('jdbc')
abstract interface class BookRepository
    implements
        ListCrudRepository<Book, int>,
        ListPagingAndSortingRepository<Book, int>,
        Searchable<Book> {
  // A CRUD method redeclared: SimpleRepository implements it.
  @override
  Future<List<Book>> findAll();

  Future<List<Book>> findByTitleAndYear(String title, int year);
  Future<Iterable<Book>> findByYearLessThanOrderByYear(int year);
  Future<Set<Book>> findByYear(int year);
  Future<Book?> findFirstByOrderByYearAsc();
  Future<Book> getByTitle(String title);
  Stream<Book> streamByInStock(bool inStock);
  Future<Page<Book>> findByYearAfter(int year, Pageable page);
  Future<Slice<Book>> findByInStockIsTrue(Pageable page);
  Future<List<Book>> findByInStock(bool inStock, Sort order);
  Stream<Book> streamByYear(int year, Pageable page);
  Future<int> countByInStock(bool inStock);
  Future<bool> existsByTitle(String title);
  Future<int> deleteByYearLessThan(int year);
  Future<void> removeByTitle(String title);
  Future<List<Book>> deleteByInStock(bool inStock);
  Future<List<Book>> findByNotesNull();
  Future<List<Book>> findByYearIn({required List<int> years});

  @Rules([OutOfStock])
  Future<List<Book>> findByOrigin(String origin);

  @Lock(LockMode.pessimisticWrite)
  Future<Book?> findById(int id);

  @Lock(LockMode.pessimisticRead, skipLocked: true)
  Future<Book?> findOneByYearAndTitle(int year, String title);

  @Lock(LockMode.pessimisticWrite)
  Future<Page<Book>> findByTitle(String title, Pageable page);

  @Query('select title from books where year = :year')
  Future<List<BookCard>> cards(int year);

  @Query('select title from books')
  Stream<BookCard> cardStream();

  // A name that would be derived: @Query wins, and is never parsed.
  @Query('select * from books')
  Future<List<Book>> findByEverything();

  @Modifying()
  @Query('delete from books where year = :year')
  Future<void> purge({required int year});

  @Modifying()
  @Query('update books set year = year + 1 where year > :year')
  Future<int> bump(int year);

  @Query('select * from books where year > :year')
  Future<Page<Book>> pageAfter(int year, Pageable pageable);

  @Query('select * from books where year > :year')
  Future<Slice<Book>> sliceAfter(int year, Pageable pageable);

  @Query('select * from books where year > :year',
      countQuery: 'select count(*) from books where year > :year')
  Future<Page<Book>> pageCounted(int year, Pageable pageable);

  @Query('select * from books where year > :year')
  Future<List<Book>> sorted(Sort sort, int year);

  @Query('select * from {Book} b where b.{Book.year} = :year')
  Future<Book?> viaPlaceholder(int year);

  @Query('select * from books where year = :#{#year + 1} or year = :#{[0]}')
  Future<Set<Book>> viaExpressions(int year);

  @Query('select title from books', rowMapper: firstColumn)
  Future<List<String>> titles();

  @Query('select title from books where id = :id')
  Future<String?> titleOf(int id);

  @Query('select status from books where id = :id')
  Future<Status> statusOf(int id);
}

Object? firstColumn(JdbcRow row) => row.values.first;
''';

    late String raw;
    late String output;
    late String authors;
    late String books;

    setUpAll(() async {
      raw = await _generate(model);
      output = _normalize(raw);
      final authorsStart = raw.indexOf(r'class _$AuthorRepositoryImpl');
      final booksStart = raw.indexOf(r'class _$BookRepositoryImpl');
      authors = raw.substring(authorsStart, booksStart);
      books = raw.substring(booksStart);
    });

    test('extends SimpleRepository with the type arguments of the entity', () {
      expect(
        _normalize(authors),
        _has(r'''
class _$AuthorRepositoryImpl extends SimpleRepository<Author, int>
    implements AuthorRepository {
  _$AuthorRepositoryImpl(super.operations);
  static _$AuthorRepositoryImpl $create(DependencyResolver r) =>
      _$AuthorRepositoryImpl(
        r.dependency<RepositoryFactory>()
            .operations<Author, int>(r'AuthorRepository'),
      );
}
'''),
      );
    });

    test('a repository with CRUD methods only has nothing else', () {
      expect(authors, isNot(contains('static const')));
      expect(authors, isNot(contains('@override')));
      expect(authors, isNot(contains('queries:')));
      expect(authors, isNot(contains('annotations:')));
    });

    test('the annotations of the interface and its queries are passed', () {
      expect(
        _normalize(books),
        _has('''
operations<Book, int>(
  r'BookRepository',
  annotations: const [Repository(r'library'), UseStore(r'jdbc')],
  queries: [
    _cards, _cardStream, _findByEverything, _purge, _bump, _pageAfter,
    _sliceAfter,
    _pageCounted, _sorted, _viaPlaceholder, _viaExpressions, _titles, _titleOf,
    _statusOf, _total,
  ],
  requirements: const ['''),
      );
    });

    test('what the methods need of the store is passed: a lock, a '
        'query', () {
      final written = _normalize(books);
      for (final requirement in [
        "StoreRequirement(r'findById', DataStoreCapability.locks)",
        "StoreRequirement(r'findOneByYearAndTitle', DataStoreCapability.locks)",
        "StoreRequirement(r'cards', DataStoreCapability.queries)",
        "StoreRequirement(r'total', DataStoreCapability.queries)",
      ]) {
        expect(written, _has(requirement), reason: requirement);
      }
      // A derived find without a lock needs nothing.
      expect(written, isNot(_has("StoreRequirement(r'findByTitleAndYear'")));
      expect(authors, isNot(contains('requirements:')));
    });

    test('the bean has the name, types and creation of the interface', () {
      expect(output, _has("name: r'library'"));
      expect(output, _has("name: r'authorRepository'"));
      expect(output, _has('BeanDefinition<BookRepository>('));
      expect(output, _has(r'create: (r) => _$BookRepositoryImpl.$create(r)'));
      expect(
        output,
        _has('''
types: const [
  BookRepository,
  ListCrudRepository<Book, int>,
  CrudRepository<Book, int>,
  DataRepository<Book, int>,'''),
      );
      expect(
        output,
        _has(
          "annotations: const [Repository(r'library'), UseStore(r'jdbc')]",
        ),
      );
    });

    test('a derived query is a constant tree and a one-line call', () {
      expect(
        output,
        _has('''
static const _findByTitleAndYear = PartTree(r'findByTitleAndYear', [
  OrPart([Part(r'title'), Part(r'year')]),
]);'''),
      );
      expect(
        output,
        _has('''
Future<List<Book>> findByTitleAndYear(String title, int year) =>
    this.operations.list(_findByTitleAndYear, [title, year]);'''),
      );
    });

    test('the operation follows the return type', () {
      for (final (call, signature) in [
        (
          'list(_findByYearLessThanOrderByYear, [year])',
          'Future<Iterable<Book>> findByYearLessThanOrderByYear(int year)',
        ),
        ('set(_findByYear, [year])', 'Future<Set<Book>> findByYear(int year)'),
        (
          'one(_findFirstByOrderByYearAsc, const [])',
          'Future<Book?> findFirstByOrderByYearAsc()',
        ),
        (
          'single(_getByTitle, [title])',
          'Future<Book> getByTitle(String title)',
        ),
        (
          'stream(_streamByInStock, [inStock])',
          'Stream<Book> streamByInStock(bool inStock)',
        ),
        (
          'page(_findByYearAfter, [year], page)',
          'Future<Page<Book>> findByYearAfter(int year, Pageable page)',
        ),
        (
          'slice(_findByInStockIsTrue, const [], pageable: page)',
          'Future<Slice<Book>> findByInStockIsTrue(Pageable page)',
        ),
        (
          'countBy(_countByInStock, [inStock])',
          'Future<int> countByInStock(bool inStock)',
        ),
        (
          'existsBy(_existsByTitle, [title])',
          'Future<bool> existsByTitle(String title)',
        ),
        (
          'deleteBy(_deleteByYearLessThan, [year])',
          'Future<int> deleteByYearLessThan(int year)',
        ),
        (
          'deleteBy(_removeByTitle, [title])',
          'Future<void> removeByTitle(String title)',
        ),
        (
          'deleteByReturning(_deleteByInStock, [inStock])',
          'Future<List<Book>> deleteByInStock(bool inStock)',
        ),
      ]) {
        expect(
          output,
          _has('$signature => this.operations.$call;'),
          reason: signature,
        );
      }
    });

    test('Sort and Pageable are passed by name, a page takes its own', () {
      expect(
        output,
        _has('''
Future<List<Book>> findByInStock(bool inStock, Sort order) =>
    this.operations.list(_findByInStock, [inStock], sort: order);'''),
      );
      expect(
        output,
        _has('''
Stream<Book> streamByYear(int year, Pageable page) =>
    this.operations.stream(_streamByYear, [year], pageable: page);'''),
      );
    });

    test('a named parameter is an argument like any other', () {
      expect(
        output,
        _has('''
Future<List<Book>> findByYearIn({required List<int> years}) =>
    this.operations.list(_findByYearIn, [years]);'''),
      );
    });

    test('@Lock is passed with the call', () {
      expect(
        output,
        _has('''
Future<Book?> findOneByYearAndTitle(int year, String title) =>
    this.operations.one(
      _findOneByYearAndTitle, [year, title],
      lock: const Lock(LockMode.pessimisticRead, skipLocked: true));'''),
      );
      expect(
        output,
        _has('''
Future<Page<Book>> findByTitle(String title, Pageable page) =>
    this.operations.page(
      _findByTitle, [title], page,
      lock: const Lock(LockMode.pessimisticWrite));'''),
      );
    });

    test('findById with @Lock overrides the CRUD method with the lock', () {
      expect(
        output,
        _has(
          '''
Future<Book?> findById(int id) =>
    this.operations.findById(id, lock: const Lock(LockMode.pessimisticWrite));''',
        ),
      );
    });

    test('a CRUD method redeclared is left to SimpleRepository', () {
      expect(output, isNot(_has('Future<List<Book>> findAll()')));
      expect(output, isNot(contains('_findAll')));
      expect(output, isNot(_has('operations.findAll')));
    });

    test('a CRUD method of a repository without CrudRepository too', () async {
      final source = await _generate('''
abstract interface class AuthorRepository
    implements DataRepository<Author, int> {
  @override
  Future<Author?> findById(int id);
  Future<int> count();
  @Lock(LockMode.pessimisticRead)
  Future<Author?> findByName(String name);
}
''');
      final output = _normalize(source);
      expect(output, _has('extends SimpleRepository<Author, int>'));
      expect(output, isNot(_has('operations.findById')));
      expect(output, isNot(contains('_count')));
      expect(output, _has('this.operations.one(_findByName'));
    });

    test(
      'the CRUD methods are found with nothing imported but the marker',
      () async {
        // Only `DataRepository` and `Lock` are imported: no library that
        // exports `ListCrudRepository`.
        final source = await _generate(
          '''
class Note {
  Note(this.text);
  String text;
}

abstract interface class NoteRepository
    implements DataRepository<Note, int> {
  @Lock(LockMode.pessimisticWrite)
  Future<Note?> findById(int id);
  Future<int> count();
  Future<List<Note>> findByText(String text);
}
''',
          header: '''
import 'package:spring_boot_starter_data/src/annotations.dart'
    show Lock, LockMode;
import 'package:spring_boot_starter_data/src/repository/repository.dart'
    show DataRepository;
''',
          entities: '',
        );
        final output = _normalize(source);
        expect(
          output,
          _has(
            '''
Future<Note?> findById(int id) =>
    this.operations.findById(id, lock: const Lock(LockMode.pessimisticWrite));''',
          ),
        );
        expect(output, isNot(contains('_count')));
        expect(output, _has('this.operations.list(_findByText'));
      },
    );

    test('a parameter called operations does not hide the call', () async {
      const model = '''
abstract interface class StockRepository
    implements ListCrudRepository<Book, int> {
  Future<List<Book>> findByYear(int operations);
  Future<Page<Book>> findByTitle(String title, Pageable operations);
  @Query('select * from books where year = :operations')
  Future<List<Book>> byOperations(int operations);
}
''';
      final raw = await _generate(model);
      final output = _normalize(raw);
      expect(
        output,
        _has('''
Future<List<Book>> findByYear(int operations) =>
    this.operations.list(_findByYear, [operations]);'''),
      );
      expect(
        output,
        _has('''
Future<Page<Book>> findByTitle(String title, Pageable operations) =>
    this.operations.page(_findByTitle, [title], operations);'''),
      );
      expect(
        output,
        _has(
          'this.operations.query<List<Book>>(_byOperations, [operations])',
        ),
      );
      final errors = await resolveSources<List<String>>(
        {
          'pkg|lib/src/beans.dart': _scan,
          'pkg|lib/src/model.dart': '$_header$_entities$model',
          ...moduleSources(raw),
        },
        (resolver) async {
          final library = await resolver.libraryFor(
            AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
          );
          final result = await moduleErrors(library);
          return [
            if (result case ErrorsResult(:final diagnostics))
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error) diagnostic.message,
          ];
        },
        rootPackage: 'pkg',
        resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
        readAllSourcesFromFilesystem: true,
      );
      expect(errors, isEmpty);
    });

    test('a method named like a member of the generated class', () async {
      final message = await _errors(r'''
abstract interface class StockRepository
    implements ListCrudRepository<Book, int> {
  @Query('select * from books')
  Future<List<Book>> operations();
  @Query('select * from books')
  Future<List<Book>> $create();
}
''');
      for (final name in ['operations', r'$create']) {
        expect(
          message,
          contains(
            'StockRepository.$name: the generated class has a member of this '
            'name: rename the method.',
          ),
        );
      }
    });

    test(
      '@Query is a constant for the starter, listed in the factory call',
      () {
        expect(
          output,
          _has("""
static const _cards = QueryMethod(
  r'cards',
  Query(r'select title from books where year = :year'),
  parameters: [r'year'],
  element: ClassType<BookCard>(),
);"""),
        );
        expect(
          output,
          _has('''
Future<List<BookCard>> cards(int year) =>
    this.operations.query<List<BookCard>>(_cards, [year]);'''),
        );
      },
    );

    test('a @Query returning a Stream is a queryStream', () {
      expect(
        output,
        _has("""
static const _cardStream = QueryMethod(
  r'cardStream',
  Query(r'select title from books'),
  shape: QueryShape.stream,
  element: ClassType<BookCard>(),
);"""),
      );
      expect(
        output,
        _has('''
Stream<BookCard> cardStream() =>
    this.operations.queryStream<BookCard>(_cardStream, const []);'''),
      );
    });

    test('@Query wins over a name that would be derived', () {
      expect(output, isNot(contains('_findByEverything = PartTree')));
      expect(
        output,
        _has('this.operations.query<List<Book>>(_findByEverything, const [])'),
      );
    });

    test('a change says what it returns, and has no element', () {
      expect(
        output,
        _has("""
static const _purge = QueryMethod(
  r'purge',
  Query(r'delete from books where year = :year'),
  parameters: [r'year'],
  change: QueryChange.nothing,
);"""),
      );
      expect(
        output,
        _has('''
Future<void> purge({required int year}) =>
    this.operations.query<void>(_purge, [year]);'''),
      );
      expect(
        output,
        _has("""
static const _bump = QueryMethod(
  r'bump',
  Query(r'update books set year = year + 1 where year > :year'),
  parameters: [r'year'],
  change: QueryChange.rows,
);"""),
      );
    });

    test(
      'pages, slices and sorts: the shape and the index of the argument',
      () {
        expect(
          output,
          _has("""
static const _pageAfter = QueryMethod(
  r'pageAfter',
  Query(r'select * from books where year > :year'),
  parameters: [r'year', r'pageable'],
  pageable: 1,
  shape: QueryShape.page,
  element: ClassType<Book>(),
);"""),
        );
        expect(
          output,
          _has("""
static const _sliceAfter = QueryMethod(
  r'sliceAfter',
  Query(r'select * from books where year > :year'),
  parameters: [r'year', r'pageable'],
  pageable: 1,
  shape: QueryShape.slice,
  element: ClassType<Book>(),
);"""),
        );
        expect(
          output,
          _has("""
static const _pageCounted = QueryMethod(
  r'pageCounted',
  Query(
    r'select * from books where year > :year',
    countQuery: r'select count(*) from books where year > :year',
  ),
  parameters: [r'year', r'pageable'],
  pageable: 1,
  shape: QueryShape.page,
  element: ClassType<Book>(),
);"""),
        );
        expect(
          output,
          _has("""
static const _sorted = QueryMethod(
  r'sorted',
  Query(r'select * from books where year > :year'),
  parameters: [r'sort', r'year'],
  sort: 0,
  element: ClassType<Book>(),
);"""),
        );
      },
    );

    test('results: a single one, nullable or not, a scalar, an enum', () {
      expect(
        output,
        _has("""
static const _titleOf = QueryMethod(
  r'titleOf',
  Query(r'select title from books where id = :id'),
  parameters: [r'id'],
  shape: QueryShape.single,
  element: ClassType<String>(nullable: true),
);"""),
      );
      expect(
        output,
        _has("""
static const _statusOf = QueryMethod(
  r'statusOf',
  Query(r'select status from books where id = :id'),
  parameters: [r'id'],
  shape: QueryShape.single,
  element: EnumType<Status>(Status.values),
);"""),
      );
    });

    test('an entity placeholder names the entity class, once', () {
      expect(
        output,
        _has("""
static const _viaPlaceholder = QueryMethod(
  r'viaPlaceholder',
  Query(r'select * from {Book} b where b.{Book.year} = :year'),
  parameters: [r'year'],
  shape: QueryShape.single,
  element: ClassType<Book>(nullable: true),
  entities: {r'Book': Book},
);"""),
      );
    });

    test('an expression the build compiles is a function of the arguments', () {
      expect(
        output,
        _has(r"""
static final _viaExpressions = QueryMethod(
  r'viaExpressions',
  const Query(
    r'select * from books where year = :#{#year + 1} or year = :#{[0]}',
  ),
  parameters: const [r'year'],
  shape: QueryShape.set,
  element: const ClassType<Book>(),
  expressions: [_$spelYear, _$spelExpression],
);"""),
      );
      expect(
        output,
        allOf(
          _has(
            r'Object? _$spelYear(SpelInput input) => '
            '(input.arguments[0] as int) + 1;',
          ),
          _has(
            r'Object? _$spelExpression(SpelInput input) => '
            'SpelOperations.listElement(input.arguments, 0);',
          ),
        ),
      );
    });

    test('a row mapper stays in the annotation, as a function reference', () {
      expect(
        output,
        _has("""
static const _titles = QueryMethod(
  r'titles',
  Query(r'select title from books', rowMapper: firstColumn),
  element: ClassType<String>(),
);"""),
      );
    });

    test('a method inherited from another interface, with its types', () {
      expect(
        output,
        _has('''
static const _findByTitleContaining = PartTree(r'findByTitleContaining', [
  OrPart([Part(r'title', PartType.containing)]),
]);'''),
      );
      expect(
        output,
        _has('''
Future<List<Book>> findByTitleContaining(String part) =>
    this.operations.list(_findByTitleContaining, [part]);'''),
      );
      expect(
        output,
        _has(
          'Future<int> total() => '
          'this.operations.query<int>(_total, const []);',
        ),
      );
    });

    test('nothing is described for the starter to read at start up', () {
      expect(output, isNot(contains('InterfaceMetadata')));
      expect(output, isNot(contains('InvocationHandler')));
      expect(output, isNot(contains('supertypeArguments')));
      expect(output, isNot(contains('call:')));
      // The @Query methods have a QueryMethod, never a ProxyMethod.
      expect(output, isNot(contains('ProxyMethod')));
      expect('QueryMethod('.allMatches(output), hasLength(15));
      expect(output, isNot(_has("QueryMethod(r'findByTitleAndYear'")));
    });

    test('the types of repository signatures are not introspected', () {
      expect(output, isNot(_introspection('<')));
    });

    test('the generated code compiles against the starter', () async {
      final errors = await resolveSources<List<String>>(
        {
          'pkg|lib/src/beans.dart': _scan,
          'pkg|lib/src/model.dart': '$_header$_entities$model',
          ...moduleSources(raw),
        },
        (resolver) async {
          final library = await resolver.libraryFor(
            AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
          );
          final result = await moduleErrors(library);
          return [
            if (result case ErrorsResult(:final diagnostics))
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error) diagnostic.message,
          ];
        },
        rootPackage: 'pkg',
        resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
        readAllSourcesFromFilesystem: true,
      );
      expect(errors, isEmpty);
    });
  });

  group('beans', () {
    test('a generic interface is a base, never a bean', () async {
      final output = _normalize(
        await _generate('''
abstract interface class BaseRepository<T> implements CrudRepository<T, int> {}

abstract interface class AuthorRepository
    implements BaseRepository<Author> {
  Future<Author?> findByName(String name);
}
'''),
      );
      expect(output, isNot(contains(r'_$BaseRepositoryImpl')));
      expect(output, isNot(_has("name: r'baseRepository'")));
      expect(output, _has('extends SimpleRepository<Author, int>'));
    });

    test('a concrete @Repository class stays a component', () async {
      final output = _normalize(
        await _generate('''
@Repository()
class AuditLog {
  final lines = <String>[];
}
'''),
      );
      expect(output, _has("name: r'auditLog'"));
      expect(output, isNot(contains(r'_$AuditLogImpl')));
    });

    test('an advised repository is wrapped in its proxy', () async {
      final output = _normalize(
        await _generate('''
abstract interface class AuthorRepository
    implements ListCrudRepository<Author, int> {
  @Transactional()
  Future<List<Author>> findByName(String name);
}
''', proxyMode: ProxyMode.all),
      );
      expect(output, _has(r'class _$AuthorRepositoryProxy'));
      expect(output, _has(r'create: (r) => _$AuthorRepositoryImpl.$create(r)'));
      expect(output, _has('aopProxy: AopProxyFactory('));
    });

    test(
      'CrudRepository alone is enough: SimpleRepository narrows it',
      () async {
        final output = _normalize(
          await _generate('''
abstract interface class AuthorRepository
    implements CrudRepository<Author, int> {
  Future<List<Author>> findAll();
}
'''),
        );
        expect(output, _has('extends SimpleRepository<Author, int>'));
        expect(output, isNot(contains('operations.findAll')));
      },
    );
  });

  group('derived query names', () {
    late String output;

    setUpAll(() async {
      output = _normalize(
        await _generate(
          _bookRepository([for (final c in _cases) c.declaration].join('\n')),
        ),
      );
    });

    test('are unique in the catalogue', () {
      expect(_cases.map((c) => c.name).toSet(), hasLength(_cases.length));
    });

    test('are written as constant trees (subjects, predicates, order)', () {
      for (final c in _cases) {
        expect(output, _has(c.expected), reason: c.name);
      }
    });

    test('are told from other names by their start', () {
      for (final name in [
        'findByTitle',
        'findAllBooksByTitle',
        'countBy',
        'removeByTitle',
      ]) {
        expect(PartTreeParser.isDerivedQuery(name), isTrue, reason: name);
      }
      for (final name in [
        'save',
        'findAll',
        'fetchByTitle',
        'findbyTitle',
        'titleBy',
      ]) {
        expect(PartTreeParser.isDerivedQuery(name), isFalse, reason: name);
      }
    });
  });

  group('build errors', () {
    // The problems of one interface, `BookRepository`: each row is a method
    // and the line the build lists for it.
    final problems = <(String, String)>[
      // Getters and setters come first: they are found before the methods.
      (
        'int get size;',
        'BookRepository.size: only methods are supported in a repository '
            '(no getters or setters).',
      ),
      // The name is not a query.
      (
        'Future<List<Book>> fetchByTitle(String t);',
        'BookRepository.fetchByTitle: not a CRUD method of the repository '
            'interfaces and not a derived query: a query method starts with '
            'find, read, get, query, search, stream, watch, changes, count, '
            'exists, delete or remove, then By and the conditions '
            '(findByTitle)',
      ),
      (
        'Future<List<Book>> findbyTitle(String t);',
        'BookRepository.findbyTitle: not a CRUD method',
      ),
      (
        'Future<List<Book>> doSomething();',
        'BookRepository.doSomething: not a CRUD method of the repository '
            'interfaces and not a derived query',
      ),
      // A CRUD name with another arity is not CRUD.
      (
        'Future<void> save(Book a, Book b);',
        'BookRepository.save: not a CRUD method of the repository '
            'interfaces and not a derived query',
      ),
      (
        'Future<void> deleteAll(int x);',
        'BookRepository.deleteAll: not a CRUD method',
      ),
      (
        'Future<void> count(int x, int y);',
        'BookRepository.count: not a CRUD method',
      ),
      // A CRUD name with a signature that does not fit it.
      (
        'Future<int> findById(int id);',
        'BookRepository.findById: has the name of a CRUD method of the '
            'repository interfaces, Future<Book?> findById(int id), but a '
            'signature that does not fit it',
      ),
      // Properties.
      (
        'Future<List<Book>> findByTitel(String title);',
        "BookRepository.findByTitel: No property 'titel' found for type "
            "'Book'; did you mean 'title'? Available properties: id, title, "
            'year, price, inStock, orderNumber, origin, android, isbn, notes, '
            'between, URL, address, published, status, author, writerId.',
      ),
      (
        'Future<List<Book>> findByZzzzzz(String t);',
        "BookRepository.findByZzzzzz: No property 'zzzzzz' found for type "
            "'Book' Available properties:",
      ),
      (
        'Future<List<Book>> findByChapters(List<Chapter> c);',
        "BookRepository.findByChapters: property 'chapters' cannot be used "
            'in a condition: it holds child entities, and derived queries '
            "stay within the columns of the root entity's own table",
      ),
      (
        'Future<List<Book>> findByCache(String c);',
        "BookRepository.findByCache: No property 'cache' found",
      ),
      (
        'Future<List<Book>> findByAddressCity(String c);',
        'BookRepository.findByAddressCity: nested property path '
            "'addressCity' (property 'address' and then 'city') is not "
            'supported yet',
      ),
      (
        'Future<List<Book>> findByAddress_City(String c);',
        'BookRepository.findByAddress_City: nested property path '
            "'address_City' is not supported yet",
      ),
      (
        'Future<List<Book>> findByAddressCityContaining(String c);',
        'BookRepository.findByAddressCityContaining: nested property path',
      ),
      (
        'Future<List<Book>> findByYearTitle(String c);',
        'BookRepository.findByYearTitle: nested property path',
      ),
      (
        'Future<List<Book>> findAllByOrderByTitel();',
        "BookRepository.findAllByOrderByTitel: No property 'titel'",
      ),
      (
        'Future<List<Book>> findAllByOrderByTitleOrderByYear();',
        'BookRepository.findAllByOrderByTitleOrderByYear: the name has more '
            'than one "OrderBy"',
      ),
      (
        'Future<List<Book>> findAllByOrderByChapters();',
        "BookRepository.findAllByOrderByChapters: property 'chapters' cannot "
            'be used in OrderBy',
      ),
      // Parameters.
      (
        'Future<List<Book>> getByTitle();',
        'BookRepository.getByTitle: the name needs 1 parameter(s) besides '
            'Sort, Pageable, Limit and ScrollPosition, but the method '
            'declares 0',
      ),
      (
        'Future<List<Book>> readByTitle(String a, String b);',
        'BookRepository.readByTitle: the name needs 1 parameter(s) besides '
            'Sort, Pageable, Limit and ScrollPosition, but the method '
            'declares 2',
      ),
      (
        'Future<List<Book>> findByYearBetween(int a);',
        'BookRepository.findByYearBetween: the name needs 2 parameter(s)',
      ),
      (
        'Future<List<Book>> queryByTitle(int t);',
        "BookRepository.queryByTitle: parameter 't' (int) does not fit "
            "'title' (String)",
      ),
      (
        'Future<List<Book>> searchByYear(String year);',
        "BookRepository.searchByYear: parameter 'year' (String) does not fit "
            "'year' (int)",
      ),
      (
        'Future<List<Book>> findByTitleContaining(int t);',
        "BookRepository.findByTitleContaining: parameter 't' (int) must be a "
            "String for Containing on 'title' (String)",
      ),
      (
        'Future<List<Book>> findByYearContaining(String t);',
        'BookRepository.findByYearContaining: Containing needs a String '
            "property, but 'year' (int) is not",
      ),
      (
        'Future<List<Book>> findByYearIgnoreCase(int y);',
        'BookRepository.findByYearIgnoreCase: IgnoreCase needs a String '
            "property, but 'year' is int",
      ),
      (
        'Future<List<Book>> findByTitleTrue();',
        'BookRepository.findByTitleTrue: True/False need a bool property, '
            "but 'title' is String",
      ),
      (
        'Future<List<Book>> findByYearFalse();',
        'BookRepository.findByYearFalse: True/False need a bool property',
      ),
      (
        'Future<List<Book>> findByOrderNumberIn(int y);',
        "BookRepository.findByOrderNumberIn: parameter 'y' (int) must be a "
            "List, Set or Iterable for In on 'orderNumber' (int)",
      ),
      (
        'Future<List<Book>> findByOrderNumberIsIn(int y);',
        "BookRepository.findByOrderNumberIsIn: parameter 'y' (int) must be a "
            "List, Set or Iterable for IsIn on 'orderNumber' (int)",
      ),
      (
        'Future<List<Book>> findByOrderNumberLessThan(String y);',
        "BookRepository.findByOrderNumberLessThan: parameter 'y' (String) "
            "does not fit 'orderNumber' (int) with LessThan",
      ),
      (
        'Future<List<Book>> findByIsbnIn(List<int> y);',
        "BookRepository.findByIsbnIn: the elements of parameter 'y' (int) do "
            "not fit 'isbn' (String) with In",
      ),
      (
        'Future<List<Book>> findByAuthorIs($_chapterReference a);',
        "BookRepository.findByAuthorIs: parameter 'a' "
            '(AggregateReference<Chapter, int>) does not fit',
      ),
      (
        'Future<List<Book>> findByTitleAndOrigin(String t, Pageable p);',
        'BookRepository.findByTitleAndOrigin: the name needs 2 parameter(s) '
            'besides Sort, Pageable, Limit and ScrollPosition, but the '
            'method declares 1',
      ),
      (
        'Future<List<Book>> findByAndroid(String t, Sort s, Pageable p);',
        'BookRepository.findByAndroid: it has a Pageable and a Sort '
            'parameter; sort in the Pageable instead',
      ),
      (
        'Future<List<Book>> findByIsbn(String t, Sort s, Sort s2);',
        'BookRepository.findByIsbn: it has more than one Sort parameter',
      ),
      (
        'Future<List<Book>> findByAddress(String t, Pageable a, Pageable b);',
        'BookRepository.findByAddress: it has more than one Pageable '
            'parameter',
      ),
      (
        'Future<int> countByTitle(String t, Sort s);',
        'BookRepository.countByTitle: a Sort or Pageable parameter is only '
            'allowed on a find method, not on count',
      ),
      (
        '$_books findByYearBetweenAndTitle(int a, String b, String t);',
        "BookRepository.findByYearBetweenAndTitle: parameter 'b' (String) "
            'does not fit',
      ),
      (
        'Future<List<Book>> findByTitleAndYearBetween(int a, int b, int c);',
        "BookRepository.findByTitleAndYearBetween: parameter 'a' (int) does "
            'not fit',
      ),
      // Return types.
      (
        'Future<Author> findByStatus(Status s);',
        'BookRepository.findByStatus: returns Author, another entity: a find '
            'returns Book, or a class of yours that takes some of its '
            'properties (a DTO projection)',
      ),
      (
        'Future<List<Author>> findByPrice(double p);',
        'BookRepository.findByPrice: returns Author, another entity',
      ),
      (
        'Future<String> findByPublished(DateTime p);',
        'BookRepository.findByPublished: a find method must return Book or a '
            'class of yours that takes some of its properties (a DTO '
            'projection), or a List, Set, Iterable, Stream, Page, Slice or '
            'Window of one, not String',
      ),
      (
        'Future<Page<Author>> findByBetween(int p, Pageable a);',
        'BookRepository.findByBetween: returns Author, another entity',
      ),
      (
        'Future<Page<Book>> findByOrigin(String o);',
        'BookRepository.findByOrigin: a method returning Page needs a '
            'Pageable parameter, the page to read and count',
      ),
      (
        'Future<Slice<Book>> findByAndroidLike(String o);',
        'BookRepository.findByAndroidLike: a method returning Slice needs a '
            'Pageable parameter, or a Limit for its first slice',
      ),
      (
        'Future<Stream<Book>> findByIsbnLike(String o);',
        'BookRepository.findByIsbnLike: a Stream is already asynchronous: '
            'return Stream<Book>, not a Future of it',
      ),
      (
        'Future<String> countByIsbn(String s);',
        'BookRepository.countByIsbn: a count method must return int',
      ),
      (
        'Future<int> existsByOrigin(String o);',
        'BookRepository.existsByOrigin: an exists method must return bool',
      ),
      (
        'Future<String> deleteByAndroid(String a);',
        'BookRepository.deleteByAndroid: a delete method must return void, '
            'int (the number deleted) or List<Book>',
      ),
      (
        'Future<List<Author>> removeByAddress(String a);',
        'BookRepository.removeByAddress: a delete method must return void',
      ),
      // What the generated code could not say.
      (
        'Future<Book?> findFirstByYear(int y, Pageable p);',
        'BookRepository.findFirstByYear: a method that returns one Book? '
            'cannot take a Pageable: return a List, Page or Slice of it',
      ),
      (
        'Future<Page<Book>> findByStatusNot(Status s, Pageable? p);',
        "BookRepository.findByStatusNot: the Pageable parameter 'p' of a "
            'method returning a Page or Slice must not be nullable',
      ),
      // Every method is asynchronous.
      (
        'List<Book> findByURL(String u);',
        'BookRepository.findByURL: a repository method is asynchronous: '
            'return a Future (Future<List<Book>>) or a Stream',
      ),
      (
        "@Query('select 1') List<Book> rows();",
        'BookRepository.rows: a repository method is asynchronous',
      ),
      // @Lock reads rows.
      (
        '@Lock(LockMode.pessimisticWrite) Future<int> countByYearIs(int y);',
        'BookRepository.countByYearIs: @Lock is for the derived find methods '
            '(findByTitle) and findById: a lock is taken by reading rows, and '
            'this one counts',
      ),
      (
        '@Lock(LockMode.pessimisticWrite) Future<int> deleteByYearIs(int y);',
        'BookRepository.deleteByYearIs: @Lock is for the derived find '
            'methods (findByTitle) and findById: a lock is taken by reading '
            'rows, and this one deletes',
      ),
      (
        '@Lock(LockMode.pessimisticWrite) Future<bool> existsByYearIs(int y);',
        'BookRepository.existsByYearIs: @Lock is for the derived find '
            'methods',
      ),
      (
        '@Lock(LockMode.pessimisticWrite) @override '
            'Future<List<Book>> findAll();',
        'BookRepository.findAll: @Lock is for the derived find methods '
            '(findByTitle) and findById: a lock is taken by reading rows',
      ),
      // @Procedure: a database function, with the rules of a @Query's result.
      (
        "@Procedure('f') int plain();",
        'BookRepository.plain: a repository method is asynchronous: return '
            'a Future (Future<int>) or a Stream',
      ),
      (
        "@Procedure('') Future<int> unnamed();",
        'BookRepository.unnamed: @Procedure has no function name',
      ),
      (
        "@Procedure('f') @Query('select 1') Future<int> both();",
        'BookRepository.both: @Procedure and @Query on one method: it calls a '
            'database function or runs SQL, not both',
      ),
      (
        "@Procedure('f') @Modifying() Future<int> changing();",
        'BookRepository.changing: @Modifying is for a @Query: a function '
            'changes what it changes; return what it returns, or nothing '
            '(Future<void>)',
      ),
      (
        "@Procedure('f') @Lock(LockMode.pessimisticWrite) "
            'Future<Book?> locked();',
        'BookRepository.locked: @Lock is for the derived find methods and '
            'findById: a function takes its own locks',
      ),
      (
        "@Procedure('f') Future<List<Book>> windowed(Pageable page);",
        "BookRepository.windowed: the parameter 'page' is a Pageable: every "
            'parameter of a @Procedure method is an argument of the function; '
            'give the function a limit, an offset or an order as arguments '
            'of its own',
      ),
      (
        "@Procedure('f') Future<Page<Book>> paged();",
        'BookRepository.paged: @Procedure cannot return a page: a function is '
            'not windowed; return a List, or give the function a limit and an '
            'offset as arguments',
      ),
      (
        "@Procedure('f') Future<Stream<Book>> deferred();",
        'BookRepository.deferred: a Stream is already asynchronous: return '
            'Stream<Book>, not a Future of it',
      ),
      (
        "@Procedure('f') Future<Uri> odd();",
        'BookRepository.odd: Uri cannot be built from rows: it is no column '
            'type, no Map<String, Object?> and no class of yours; return '
            'the entity, a class of yours, a column type or a Map\n',
      ),
      // watch...By and changes...By: streams of one type each.
      (
        'Future<List<Book>> watchByTitle(String t);',
        'BookRepository.watchByTitle: a watch method keeps the result of '
            'its query up to date: it returns Stream<List<Book>>, not '
            'Future<List<Book>>',
      ),
      (
        'Stream<Book> watchByYear(int y);',
        'BookRepository.watchByYear: a watch method keeps the result of its '
            'query up to date: it returns Stream<List<Book>>, not '
            'Stream<Book>',
      ),
      (
        'Stream<List<Book?>> watchByOrigin(String o);',
        'BookRepository.watchByOrigin: a watch method keeps the result of '
            'its query up to date: it returns Stream<List<Book>>, not '
            'Stream<List<Book?>>',
      ),
      (
        '@Lock(LockMode.pessimisticRead) '
            'Stream<List<Book>> watchByIsbn(String i);',
        'BookRepository.watchByIsbn: @Lock is for the derived find methods '
            'and findById: a watch method reads outside the transaction of '
            'its caller',
      ),
      (
        'Stream<List<Book>> watchByTitel(String t);',
        "BookRepository.watchByTitel: No property 'titel' found for type "
            "'Book'; did you mean 'title'?",
      ),
      (
        'Stream<List<Book>> changesByTitle(String t);',
        'BookRepository.changesByTitle: a changes method reports the '
            'changes of the rows its conditions match: it returns '
            'Stream<RowChange<Book>>, not Stream<List<Book>>',
      ),
      (
        'Stream<RowChange<Author>> changesByOrigin(String o);',
        'BookRepository.changesByOrigin: a changes method reports the '
            'changes of the rows its conditions match: it returns '
            'Stream<RowChange<Book>>, not Stream<RowChange<Author>>',
      ),
      (
        'Stream<RowChange<Book>> changesTop3ByYear(int y);',
        'BookRepository.changesTop3ByYear: a changes method reports '
            'changes, not a result: no First, Top, Distinct or OrderBy in '
            'its name, and no Sort or Pageable parameter (a watch method '
            'has them)',
      ),
      (
        'Stream<RowChange<Book>> changesByIsbn(String i, Sort sort);',
        'BookRepository.changesByIsbn: a changes method reports changes, '
            'not a result',
      ),
      (
        'Stream<RowChange<Book>> changesByYear(int a, int b);',
        'BookRepository.changesByYear: the name needs 1 parameter(s) besides '
            'Sort, Pageable, Limit and ScrollPosition, but the method '
            'declares 2',
      ),
      // What the generated class cannot implement.
      (
        'Future<int> twice() async => 2;',
        'BookRepository.twice has a body: every method of the interface is '
            'implemented by the generated class.',
      ),
      (
        'Future<T?> findByTitleOfAny<T>(String t);',
        'BookRepository.findByTitleOfAny must not be generic.',
      ),
    ];

    late String message;

    setUpAll(() async {
      message = await _errors(
        _bookRepository(
          [for (final (source, _) in problems) source].join('\n'),
        ),
      );
    });

    test('are one error, naming the interface', () {
      expect(message, contains('Invalid repository BookRepository:\n  - '));
      expect('Invalid repository'.allMatches(message), hasLength(1));
      expect('\n  - '.allMatches(message), hasLength(problems.length));
    });

    for (final (source, line) in problems) {
      test(source, () {
        expect(message, contains('\n  - $line'));
      });
    }

    test('an operator is named once, as the method name writes it', () {
      final lines = message.split('\n');
      for (final internal in ['in_', 'simpleProperty', 'containing']) {
        expect(lines, everyElement(isNot(contains(' $internal'))));
      }
      expect(lines, everyElement(isNot(contains('with In on'))));
    });

    test('every problem is listed in the order of the methods', () {
      var from = 0;
      for (final (_, line) in problems) {
        final at = message.indexOf('\n  - $line', from);
        expect(at, greaterThanOrEqualTo(from), reason: line);
        from = at;
      }
    });

    test('a name with no property close enough has no suggestion', () {
      final line = message
          .split('\n')
          .firstWhere((l) => l.contains('BookRepository.findByZzzzzz'));
      expect(line, isNot(contains('did you')));
    });

    test('a method has one problem: the first one', () async {
      final one = await _errors(
        _bookRepository('Future<List<Book>> findByTitelAndYeer(String t);'),
      );
      expect(one, contains("No property 'titel' found"));
      expect(one, isNot(contains('yeer')));
    });
  });

  group('@Json properties', () {
    const model = '''
class Settings {
  Settings(this.theme);
  String theme;
}

@Table('accounts')
class Account {
  Account({required this.name, required this.settings, this.id});
  @Id()
  int? id;
  String name;
  @Json()
  Settings settings;
}

abstract interface class AccountRepository
    implements ListCrudRepository<Account, int> {
  METHODS
}
''';
    const fix =
        'it is a @Json property, one JSON value no derived query compares; '
        "use @Query with the database's JSON operators on a SQL store, or "
        '@Procedure';

    test('a condition on one is a build error that says the fix', () async {
      final message = await _errors(
        model.replaceFirst(
          'METHODS',
          'Future<List<Account>> findBySettings(Settings settings);',
        ),
      );
      expect(
        message,
        contains(
          "AccountRepository.findBySettings: property 'settings' cannot be "
          'used in a condition: $fix',
        ),
      );
    });

    test('an order by one is a build error that says the fix', () async {
      final message = await _errors(
        model.replaceFirst(
          'METHODS',
          'Future<List<Account>> findByNameOrderBySettingsDesc(String name);',
        ),
      );
      expect(
        message,
        contains(
          'AccountRepository.findByNameOrderBySettingsDesc: property '
          "'settings' cannot be used in OrderBy: $fix",
        ),
      );
    });

    test('the other properties, and @Query, stay usable', () async {
      final output = await _generate(
        model.replaceFirst('METHODS', '''
  Future<List<Account>> findByName(String name);
  @Query("select * from accounts where settings ->> 'theme' = :theme")
  Future<List<Account>> themed(String theme);'''),
      );
      expect(output, contains('findByName'));
      expect(_normalize(output), _introspection('<Settings>('));
    });
  });

  group('collections without @Json', () {
    // Every kind of collection property: the ones no SQL database has a
    // column for, and the ones that are columns, JSON or tables.
    String parcels(String annotations) =>
        '''
enum Size { small, large }

class Stamp {
  Stamp(this.country);
  String country;
}

@Table('lines')
class Line {
  Line({required this.sku, this.options = const {}});
  String sku;
  Map<String, String> options;
}

@Table('parcels')
class Parcel {
  Parcel({
    required this.meta,
    required this.labels,
    required this.stamps,
    required this.tags,
    required this.sizes,
    required this.bytes,
    required this.kept,
    required this.lines,
    this.id,
    this.extra,
    this.scratch = const {},
  });
  @Id()
  int? id;
  Map<String, Object?> meta;
  Set<String> labels;
  List<Stamp> stamps;
  Map<String, int>? extra;
  // Columns, or left to the store: an array of simple values.
  List<String> tags;
  List<Size> sizes;
  List<int> bytes;
  @Json()
  Map<String, Object?> kept;
  @MappedCollection()
  List<Line> lines;
  @Transient()
  Map<String, Object?> scratch;
}

$annotations
abstract interface class Parcels implements CrudRepository<Parcel, int> {}
''';

    String refused(String where, String type) =>
        '  - $where: a $type property without @Json has no column on a SQL '
        'store: add @Json() to keep it as JSON, or @MappedCollection for '
        'rows of a child table';

    test('on the SQL store a Map, a Set and a List of classes are build '
        'errors naming the entity, the property and the fix; bytes, lists '
        'of simple values, @Json, @MappedCollection and @Transient are '
        'not', () async {
      for (final annotations in [
        "@UseStore('jdbc')",
        "@UseDataSource('stats')",
      ]) {
        final message = await _errors(parcels(annotations));
        expect(
          message,
          contains(
            'Invalid repository Parcels:\n'
            '${refused('Parcel.meta', 'Map<String, Object?>')}\n'
            '${refused('Parcel.labels', 'Set<String>')}\n'
            '${refused('Parcel.stamps', 'List<Stamp>')}\n'
            '${refused('Parcel.extra', 'Map<String, int>')}\n'
            '${refused('Line.options', 'Map<String, String>')}',
          ),
          reason: annotations,
        );
        expect('\n  - '.allMatches(message), hasLength(5), reason: message);
      }
    });

    test('the SQL store as the default (spring.datasource.url) refuses '
        'them too', () async {
      final message = await _errors(
        parcels(''),
        files: const {
          'lib/resources/application.yml':
              'spring:\n  datasource:\n    url: sqlite:app.db\n',
        },
      );
      expect(message, contains(refused('Parcel.meta', 'Map<String, Object?>')));
    });

    test('the memory store, and a store the build does not know, keep '
        'them', () async {
      for (final annotations in ["@UseStore('memory')", '']) {
        final result = await _build(parcels(annotations));
        expect(result.errors, isEmpty, reason: annotations);
      }
    });
  });

  group('functions, changes and what the store must do', () {
    // A store of the application's own package, declared as a starter
    // declares its store: in a library that
    // `lib/spring_auto_configuration.dart` exports.
    const documents = {
      'lib/spring_auto_configuration.dart': "export 'src/stores.dart';\n",
      'lib/src/stores.dart': '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@DataStoreDeclaration()
const documentStore = DataStoreDescriptor(
  'documents',
  capabilities: DataStoreCapabilities(changes: true),
  defaultWhen: DataStoreDefault(
    whenProperty: ['documents.url'],
    unlessProperty: ['spring.datasource.url', 'spring.data.store'],
  ),
  fixes: {
    DataStoreCapability.transactions:
        'set documents.sql-url to keep the documents in SQL',
  },
);
''',
    };

    // Everything a store may be asked: a lock, SQL, a function, changes,
    // a transaction (on a method and, for Shelves, on the interface).
    String demanding(String annotations) =>
        '''
$annotations
abstract interface class Notes implements CrudRepository<Book, int> {
  @Lock(LockMode.pessimisticWrite)
  Future<Book?> findByTitle(String title);

  @Query('select * from books')
  Future<List<Book>> all();

  @Procedure('book_total')
  Future<int> total();

  Stream<List<Book>> watchByYear(int year);

  Stream<RowChange<Book>> changesByYear(int year);

  @Transactional()
  Future<List<Book>> findByIsbn(String isbn);
}

@Transactional()
$annotations
abstract interface class Shelves implements CrudRepository<Book, int> {}
''';

    const services = '''
@Service()
class Checkout {
  @Transactional()
  Future<void> place() async {}

  Future<void> look() async {}
}

@Service()
@Transactional()
class Billing {
  Future<void> charge() async {}
}

@Service()
class Reports {
  @Transactional(transactionManager: 'reportsTransactionManager')
  Future<void> run() async {}
}
''';

    const lockOnDocuments =
        'Notes.findByTitle: @Lock needs a store with row locks, and the '
        "documents store is none: use a SQL store (@UseStore('jdbc') with "
        'spring.datasource.url), or remove @Lock (a @Version checks '
        'concurrent writes without a lock)';

    test('@Procedure, watch and changes methods are written, with what every '
        'method needs of the store', () async {
      const model = '''
@UseStore('jdbc')
abstract interface class Ledger implements CrudRepository<Book, int> {
  @Procedure('books_over')
  Future<List<Book>> over(int minYear);

  @Procedure('book_total')
  Future<int> total();

  @Procedure('archive')
  Future<void> archive(int olderThan, {bool dryRun = false});

  @Procedure('books_of')
  Stream<Book> streamOf(String title);

  @Procedure('best')
  Future<Book?> best();

  @Procedure('cards')
  Future<Set<BookCard>> cards();

  // A name that would be derived: @Procedure wins, and is never parsed.
  @Procedure('by_anything')
  Future<List<Book>> findByAnything(String x);

  @Transactional()
  Future<Book?> findByIsbn(String isbn);
}

@Transactional()
abstract interface class LiveBooks implements CrudRepository<Book, int> {
  Stream<List<Book>> watchByTitle(String title);

  Stream<List<Book>> watchTop3ByYearGreaterThanOrderByTitleAsc(
    int year,
    Pageable page,
  );

  Stream<List<Book>> watchAllBy(Sort sort);

  Stream<RowChange<Book>> changesByTitleAndYear(String title, int year);

  Stream<RowChange<Book>> changesAllBy();
}

// A store the build does not know: left to the run time.
@UseStore('cassandra')
abstract interface class Elsewhere implements CrudRepository<Book, int> {
  @Lock(LockMode.pessimisticWrite)
  Future<Book?> findByTitle(String title);

  @Procedure('f')
  Future<int> total();

  Stream<List<Book>> watchByYear(int year);
}
''';
      // Book has children (@MappedCollection): the CRUD writes every
      // repository here inherits need a transaction.
      const aggregateWrites = """
StoreRequirement(
  r'save',
  DataStoreCapability.transactions,
  usedBy: r'writing Book with its children (@MappedCollection: save, saveAll, deleteById, delete, deleteAllById, deleteAllOf, deleteAll)',
  fix: r'read it through a DataRepository<Book, int> with the finds you need, and write it in one database function (@Procedure)',
),""";
      final raw = await _generate(model);
      final output = _normalize(raw);
      for (final code in [
        // The descriptors.
        """
static const _over = ProcedureMethod(
  r'over',
  Procedure(r'books_over'),
  parameters: [r'minYear'],
  element: ClassType<Book>(),
);""",
        """
static const _total = ProcedureMethod(
  r'total',
  Procedure(r'book_total'),
  shape: QueryShape.single,
  element: ClassType<int>(),
);""",
        """
static const _archive = ProcedureMethod(
  r'archive',
  Procedure(r'archive'),
  parameters: [r'olderThan', r'dryRun'],
);""",
        """
static const _streamOf = ProcedureMethod(
  r'streamOf',
  Procedure(r'books_of'),
  parameters: [r'title'],
  shape: QueryShape.stream,
  element: ClassType<Book>(),
);""",
        """
static const _best = ProcedureMethod(
  r'best',
  Procedure(r'best'),
  shape: QueryShape.single,
  element: ClassType<Book>(nullable: true),
);""",
        """
static const _cards = ProcedureMethod(
  r'cards',
  Procedure(r'cards'),
  shape: QueryShape.set,
  element: ClassType<BookCard>(),
);""",
        // The calls.
        '''Future<List<Book>> over(int minYear) => this.operations.procedure<List<Book>>(_over, [minYear]);''',
        '''Future<int> total() => this.operations.procedure<int>(_total, const []);''',
        '''Future<void> archive(int olderThan, {bool dryRun = false}) => this.operations.procedure<void>(_archive, [olderThan, dryRun]);''',
        '''Stream<Book> streamOf(String title) => this.operations.procedureStream<Book>(_streamOf, [title]);''',
        '''Future<Book?> best() => this.operations.procedure<Book?>(_best, const []);''',
        '''Future<Set<BookCard>> cards() => this.operations.procedure<Set<BookCard>>(_cards, const []);''',
        '''Future<List<Book>> findByAnything(String x) => this.operations.procedure<List<Book>>(_findByAnything, [x]);''',
        // What the factory is given.
        """
operations<Book, int>(
  r'Ledger',
  annotations: const [UseStore(r'jdbc')],
  functions: [
    _over, _total, _archive, _streamOf, _best, _cards, _findByAnything,
  ],
  requirements: const [
    StoreRequirement(r'over', DataStoreCapability.functions),
    StoreRequirement(r'total', DataStoreCapability.functions),
    StoreRequirement(r'archive', DataStoreCapability.functions),
    StoreRequirement(r'streamOf', DataStoreCapability.functions),
    StoreRequirement(r'best', DataStoreCapability.functions),
    StoreRequirement(r'cards', DataStoreCapability.functions),
    StoreRequirement(r'findByAnything', DataStoreCapability.functions),
    StoreRequirement(r'findByIsbn', DataStoreCapability.transactions),
    $aggregateWrites
  ],
)""",
        // The interface's own @Transactional is among its annotations.
        """
operations<Book, int>(
  r'LiveBooks',
  annotations: const [Transactional()],
  requirements: const [
    StoreRequirement(r'watchByTitle', DataStoreCapability.changes),
    StoreRequirement(
      r'watchTop3ByYearGreaterThanOrderByTitleAsc',
      DataStoreCapability.changes,
    ),
    StoreRequirement(r'watchAllBy', DataStoreCapability.changes),
    StoreRequirement(r'changesByTitleAndYear', DataStoreCapability.changes),
    StoreRequirement(r'changesAllBy', DataStoreCapability.changes),
    $aggregateWrites
  ],
)""",
        // The streams that follow the store.
        """
static const _watchTop3ByYearGreaterThanOrderByTitleAsc = PartTree(
  r'watchTop3ByYearGreaterThanOrderByTitleAsc',
  [
    OrPart([Part(r'year', PartType.greaterThan)]),
  ],
  subject: Subject(SubjectKind.find, maxResults: 3),
  sort: Sort([SortOrder.asc(r'title')]),
);""",
        "static const _watchAllBy = PartTree(r'watchAllBy', []);",
        '''Stream<List<Book>> watchByTitle(String title) => this.operations.watch(_watchByTitle, [title]);''',
        '''this.operations.watch(_watchTop3ByYearGreaterThanOrderByTitleAsc, [year], pageable: page)''',
        '''Stream<List<Book>> watchAllBy(Sort sort) => this.operations.watch(_watchAllBy, const [], sort: sort);''',
        '''Stream<RowChange<Book>> changesByTitleAndYear(String title, int year) => this.operations.changes(_changesByTitleAndYear, [title, year]);''',
        '''Stream<RowChange<Book>> changesAllBy() => this.operations.changes(_changesAllBy, const []);''',
        // The store nothing describes: written, and checked at startup.
        """
operations<Book, int>(
  r'Elsewhere',
  annotations: const [UseStore(r'cassandra')],
  functions: [_total],
  requirements: const [
    StoreRequirement(r'findByTitle', DataStoreCapability.locks),
    StoreRequirement(r'total', DataStoreCapability.functions),
    StoreRequirement(r'watchByYear', DataStoreCapability.changes),
    $aggregateWrites
  ],
)""",
      ]) {
        expect(output, _has(code), reason: code);
      }
      // The class a function's rows become is described, as a @Query's.
      expect(output, _has('EntityIntrospection<BookCard>('));
      final errors = await resolveSources<List<String>>(
        {
          'pkg|lib/src/beans.dart': _scan,
          'pkg|lib/src/model.dart': '$_header$_entities$model',
          ...moduleSources(raw),
        },
        (resolver) async {
          final library = await resolver.libraryFor(
            AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
          );
          final result = await moduleErrors(library);
          return [
            if (result case ErrorsResult(:final diagnostics))
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error) diagnostic.message,
          ];
        },
        rootPackage: 'pkg',
        resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
        readAllSourcesFromFilesystem: true,
      );
      expect(errors, isEmpty);
    });

    test("@UseStore('memory'): SQL and functions are refused, locks, "
        'changes and transactions are not', () async {
      final message = await _errors(demanding("@UseStore('memory')"));
      expect('Invalid repository'.allMatches(message), hasLength(1));
      expect(
        message,
        contains(
          'Invalid repository Notes:\n'
          '  - Notes.all: @Query needs a SQL store, and the memory store is '
          'none: set spring.datasource.url and add a driver '
          "(@UseStore('jdbc')), or write a derived query\n"
          '  - Notes.total: @Procedure needs a store with database functions, '
          'and the memory store is none: use a store whose database has them '
          '(PostgreSQL), or write the work as repository calls\n',
        ),
      );
      expect('\n  - '.allMatches(message), hasLength(2));
    });

    test("@UseStore('jdbc'): changes are refused, the rest is not; a "
        '@UseDataSource alone is the SQL store too', () async {
      for (final annotations in [
        "@UseStore('jdbc')",
        "@UseDataSource('stats')",
      ]) {
        final message = await _errors(demanding(annotations));
        expect('Invalid repository'.allMatches(message), hasLength(1));
        expect(
          message,
          contains(
            '  - Notes.watchByYear: a stream of changes needs a store that '
            'reports the changes of its rows, and the jdbc store is none: '
            'use a store that does (the memory store), or return a Future '
            'and query again when the data may have changed\n'
            '  - Notes.changesByYear: a stream of changes needs',
          ),
          reason: annotations,
        );
        expect('\n  - '.allMatches(message), hasLength(2));
      }
    });

    test('a store of another package, by @UseStore: every capability it '
        'lacks, with its own fix first; the services are not its '
        'business', () async {
      final message = await _errors(
        '${demanding("@UseStore('documents')")}$services',
        files: documents,
      );
      expect('Invalid repository'.allMatches(message), hasLength(2));
      expect(
        message,
        contains(
          'Invalid repository Notes:\n'
          '  - $lockOnDocuments\n'
          '  - Notes.all: @Query needs a SQL store, and the documents store '
          'is none: set spring.datasource.url and add a driver '
          "(@UseStore('jdbc')), or write a derived query\n"
          '  - Notes.total: @Procedure needs a store with database functions, '
          'and the documents store is none: use a store whose database has '
          'them (PostgreSQL), or write the work as repository calls\n'
          '  - Notes.findByIsbn: @Transactional needs a store with '
          'transactions, and the documents store is none: set '
          'documents.sql-url to keep the documents in SQL, or use a SQL '
          "store (@UseStore('jdbc') with spring.datasource.url), or remove "
          '@Transactional and do the atomic work in one database function '
          '(@Procedure)\n',
        ),
      );
      expect(
        message,
        contains(
          'Invalid repository Shelves:\n'
          '  - Shelves: @Transactional needs a store with transactions, and '
          'the documents store is none: set documents.sql-url',
        ),
      );
      // It reports changes: the two streams are fine.
      expect(message, isNot(contains('watchByYear')));
      expect(message, isNot(contains('changesByYear')));
      // The default store is not known: the services are left alone.
      expect(message, isNot(contains('Checkout')));
    });

    test('by spring.data.store: the repositories without @UseStore, and '
        'the @Transactional of the services', () async {
      final message = await _errors(
        '''
${demanding('')}
@UseStore('memory')
abstract interface class Kept implements CrudRepository<Book, int> {
  @Lock(LockMode.pessimisticWrite)
  Future<Book?> findByTitle(String title);
}
$services''',
        files: {
          ...documents,
          'lib/resources/application.properties':
              'spring.data.store=documents\n',
        },
      );
      expect(message, contains('Invalid repository Notes:\n'));
      expect(message, contains('  - $lockOnDocuments\n'));
      expect(message, contains('Invalid repository Shelves:\n'));
      expect(message, isNot(contains('Kept')));
      expect(
        message,
        contains(
          'Checkout.place: @Transactional needs a store with transactions, '
          'and the default store of the application, documents, has none: '
          'set documents.sql-url to keep the documents in SQL, or select a '
          'store with transactions (spring.data.store, or the property of '
          'its starter), or name the transaction manager of another store '
          "(@Transactional(transactionManager: 'x')), or do the atomic "
          'work in one database function (@Procedure)',
        ),
      );
      expect(
        message,
        contains('Billing: @Transactional needs a store with transactions'),
      );
      // A named transaction manager is the application's own business.
      expect(message, isNot(contains('Reports')));
      expect(message, isNot(contains('Checkout.look')));
    });

    test('by the rule of the store: its property is set', () async {
      final message = await _errors(
        '${demanding('')}$services',
        files: {
          ...documents,
          'lib/resources/application.yml':
              'documents:\n  url: \${DOCUMENTS_URL}\n',
        },
      );
      expect(message, contains('  - $lockOnDocuments\n'));
      expect(message, contains('Checkout.place: @Transactional needs'));
    });

    test('the rule does not hold: another store is the default, and what '
        'that one can do is accepted', () async {
      // spring.datasource.url: the SQL store's own rule holds, the
      // documents' does not.
      final files = {
        ...documents,
        'lib/resources/application.yml':
            'documents:\n  url: http://documents\n'
            'spring:\n  datasource:\n    url: sqlite:file:app.db\n',
      };
      final message = await _errors(
        '${demanding('')}$services',
        files: files,
      );
      expect(message, isNot(contains('documents store')));
      expect(message, isNot(contains('@Lock')));
      expect(message, isNot(contains('@Transactional')));
      expect(
        message,
        contains('Notes.watchByYear: a stream of changes needs a store'),
      );
      expect(message, contains('the jdbc store is none'));
      expect('Invalid repository'.allMatches(message), hasLength(1));
    });

    test('no rule holds and nothing is said: the store is not known, and '
        'everything is left to the run time', () async {
      final result = await _build(
        '${demanding('')}$services',
        files: documents,
      );
      expect(result.errors, isEmpty);
    });

    test('a @DataStoreDeclaration on anything else is refused', () async {
      final message = await _errors(
        demanding(''),
        files: {
          'lib/spring_auto_configuration.dart': '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@DataStoreDeclaration()
const documentStore = 'documents';
''',
        },
      );
      expect(
        message,
        contains(
          '@DataStoreDeclaration is for a constant DataStoreDescriptor: '
          'documentStore of package:pkg/spring_auto_configuration.dart is '
          'none.',
        ),
      );
    });
  });

  group('build errors of the repository itself', () {
    test('a repository that names no entity', () async {
      final message = await _errors('''
abstract interface class LooseRepository implements DataRepository {}
''');
      expect(message, contains('Invalid repository LooseRepository:'));
      expect(
        message,
        contains(
          'the entity type of DataRepository<T, ID> is dynamic: '
          'LooseRepository must name a class',
        ),
      );
    });

    test('a CRUD name with the wrong arity is not CRUD', () async {
      final message = await _errors(
        _bookRepository('Future<List<Book>> findAll(String x);'),
      );
      expect(
        message,
        contains(
          'BookRepository.findAll: not a CRUD method of the repository '
          'interfaces and not a derived query',
        ),
      );
    });

    test('a nullable entity', () async {
      final message = await _errors('''
abstract interface class NullRepository
    implements DataRepository<Book?, int> {}
''');
      expect(message, contains('the entity type of DataRepository<T, ID>'));
    });

    test('a private interface', () async {
      final message = await _errors('''
abstract interface class _Hidden implements DataRepository<Book, int> {}
''');
      expect(message, contains('Interface _Hidden must be public.'));
    });

    test('problems of two repositories are both reported', () async {
      final message = await _errors('''
abstract interface class FirstRepository
    implements DataRepository<Book, int> {
  Future<List<Book>> findByTitel(String t);
}

abstract interface class SecondRepository
    implements DataRepository<Author, int> {
  Future<List<Author>> findByNme(String t);
}
''');
      expect(message, contains('Invalid repository FirstRepository:'));
      expect(message, contains("did you mean 'title'?"));
      expect(message, contains('Invalid repository SecondRepository:'));
      expect(message, contains("did you mean 'name'?"));
    });

    test('a derived query on an entity without the property', () async {
      final message = await _errors('''
abstract interface class AuthorRepository
    implements DataRepository<Author, int> {
  Future<List<Author>> findByTitle(String t);
}
''');
      expect(
        message,
        contains(
          "AuthorRepository.findByTitle: No property 'title' found for type "
          "'Author' Available properties: id, name.",
        ),
      );
    });
  });

  group('DTO projections of derived finds', () {
    const cards = '''
class YearCard {
  YearCard(this.id, this.title, this.year, this.chapters);

  final int id;
  final String title;
  final int year;
  final List<ChapterNumber> chapters;
}

class ChapterNumber {
  ChapterNumber(this.number);

  final int number;
}
''';

    test('a find that returns a class of yours projects into it; the id may '
        'drop its ?', () async {
      final output = _normalize(
        await _generate(
          '$cards${_bookRepository('''
  Future<List<YearCard>> findByYear(int year);
  Future<YearCard?> findFirstByTitle(String title);
  Future<Page<BookCard>> findByOrigin(String origin, Pageable pageable);
  Stream<YearCard> streamByIsbn(String isbn);
''')}',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.listAs<YearCard>(_findByYear, [year], '
          'projection: const ClassType<YearCard>())',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.oneAs<YearCard>(_findFirstByTitle, [title], '
          'projection: const ClassType<YearCard>())',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.pageAs<BookCard>(_findByOrigin, [origin], '
          'pageable, projection: const ClassType<BookCard>())',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.streamAs<YearCard>(_streamByIsbn, [isbn], '
          'projection: const ClassType<YearCard>())',
        ),
      );
    });

    test('the build checks the class against the entity', () async {
      final message = await _errors('''
class Misnamed {
  Misnamed(this.titel);
  final String titel;
}

class Mistyped {
  Mistyped(this.year);
  final String year;
}

class NotNull {
  NotNull(this.notes);
  final String notes;
}

class ChapterSet {
  ChapterSet(this.chapters);
  final Set<Chapter> chapters;
}

class ChapterInts {
  ChapterInts(this.chapters);
  final List<int> chapters;
}

class ChapterCard {
  ChapterCard(this.chapters);
  final List<ChapterTitle> chapters;
}

class ChapterTitle {
  ChapterTitle(this.title);
  final String title;
}

${_bookRepository('''
  Future<List<Misnamed>> findByYear(int year);
  Future<List<Mistyped>> findByTitle(String title);
  Future<List<NotNull>> findByOrigin(String origin);
  Future<List<ChapterSet>> findByIsbn(String isbn);
  Future<List<ChapterInts>> findByAddress(String address);
  Future<List<ChapterCard>> findByAndroid(String android);
''')}''');
      expect(
        message,
        contains(
          'BookRepository.findByYear: Misnamed.titel names no property of '
          "Book: a projection takes the entity's properties by name (id, "
          'title, year,',
        ),
      );
      expect(
        message,
        contains(
          'BookRepository.findByTitle: Mistyped.year is String, and Book.year '
          'is int, which does not fit it: give it the type of the '
          "entity's property",
        ),
      );
      expect(
        message,
        contains(
          'BookRepository.findByOrigin: NotNull.notes is String, and '
          'Book.notes is String?, which does not fit it',
        ),
      );
      expect(
        message,
        contains(
          'BookRepository.findByIsbn: ChapterSet.chapters is Set<Chapter>, '
          'and Book.chapters is List<Chapter>: a projection keeps the kind '
          'of the collection (List, Set, Map) and its key',
        ),
      );
      expect(
        message,
        contains(
          'BookRepository.findByAddress: ChapterInts.chapters holds int, '
          'neither Chapter nor a class of yours that takes some of its '
          'properties',
        ),
      );
      expect(
        message,
        contains(
          'BookRepository.findByAndroid (ChapterCard.chapters): '
          'ChapterTitle.title names no property of Chapter',
        ),
      );
      expect('Invalid repository'.allMatches(message), hasLength(1));
      expect('\n  - '.allMatches(message), hasLength(6));
    });
  });

  group("a store's own query (@QueryAnnotation)", () {
    const header =
        "import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';\n"
        "import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';\n";

    test('a method with @PostgrestQuery is a constant StoreQueryMethod and a '
        'one-line call', () async {
      final output = _normalize(
        await _generate(header: header, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('title=eq.:title&order=year.desc')
  Future<List<Book>> titled(String title);

  @PostgrestQuery('select=title&id=eq.:id')
  Future<String?> titleOf(int id);

  @PostgrestQuery('year=gt.:year')
  Stream<Book> after(int year);
}
'''),
      );
      expect(
        output,
        _has('''
static const _titled = StoreQueryMethod(
  r'titled',
  PostgrestQuery(r'title=eq.:title&order=year.desc'),
  store: r'supabase',
  annotationName: r'PostgrestQuery',
  parameters: [r'title'],
  element: ClassType<Book>(),
);'''),
      );
      expect(
        output,
        _has(
          'shape: QueryShape.single, '
          'element: ClassType<String>(nullable: true)',
        ),
      );
      expect(output, _has('storeQueries: [_titled, _titleOf, _after]'));
      expect(
        output,
        _has(
          'Future<List<Book>> titled(String title) => '
          'this.operations.storeQuery<List<Book>>(_titled, [title]);',
        ),
      );
      expect(
        output,
        _has(
          'Stream<Book> after(int year) => '
          'this.operations.storeQueryStream<Book>(_after, [year]);',
        ),
      );
    });

    test('the build checks the text, the method and the store', () async {
      final message = await _errors(header: header, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('title=eq.:titel')
  Future<List<Book>> misnamed(String title);

  @PostgrestQuery('select=:columns')
  Future<List<Book>> columns(String columns);

  @PostgrestQuery('title=eq.:title')
  @Query('select 1')
  Future<List<Book>> both(String title);

  @PostgrestQuery('title=eq.:title')
  Future<Page<Book>> paged(String title);

  @PostgrestQuery('title=eq.:title')
  Future<List<Book>> sorted(String title, Sort sort);

  @PostgrestQuery('title=eq.:title')
  @Modifying()
  Future<int> changing(String title);
}

@UseStore('memory')
abstract interface class Notes implements DataRepository<Book, int> {
  @PostgrestQuery('title=eq.:title')
  Future<List<Book>> titled(String title);
}
''');
      expect(
        message,
        contains(
          'Catalog.misnamed: @PostgrestQuery names :titel, which is no '
          'parameter of the method (its parameters: title)',
        ),
      );
      expect(
        message,
        contains(
          "Catalog.misnamed: @PostgrestQuery leaves out the parameter 'title': "
          'write :title where its value goes, or remove the parameter',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.columns: @PostgrestQuery puts :columns in select, which '
          'names columns: a parameter is a value (of a filter, limit, '
          'offset)',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.both: @PostgrestQuery and @Query on one method: it runs the '
          'query of the supabase store or SQL, not both',
        ),
      );
      expect(
        message,
        contains(
          "Catalog.sorted: the parameter 'sort' is a Sort: every parameter "
          'of a @PostgrestQuery method is an argument of its text, or the '
          'one Pageable; write the order in the text, or take a Pageable',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.paged: @PostgrestQuery returns a page without a Pageable '
          'parameter: add one, or return a List and give the text its window',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.changing: @Modifying is for a @Query: @PostgrestQuery '
          'says in its own attributes what it does; remove @Modifying',
        ),
      );
      expect(
        message,
        contains(
          'Notes.titled: @PostgrestQuery is a query of the supabase store, and '
          'Notes is on the memory store: put the repository on that store '
          "(@UseStore('supabase')), or write the query for this one "
          '(@Query, a derived query)',
        ),
      );
    });

    test('an expression of the text the build compiles is a function of '
        'the arguments, and the StoreQueryMethod is final', () async {
      final output = _normalize(
        await _generate(header: header, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('year=gt.:#{#year + 1}&title=eq.:#{#p0}')
  Future<List<Book>> after(String title, int year);

  @PostgrestQuery('select=*,parent:#{#entityName}(*)&title=eq.:title')
  Future<List<Book>> titled(String title);
}
'''),
      );
      expect(
        output,
        _has(r'''
static final _after = StoreQueryMethod(
  r'after',
  const PostgrestQuery(r'year=gt.:#{#year + 1}&title=eq.:#{#p0}'),
  store: r'supabase',
  annotationName: r'PostgrestQuery',
  parameters: const [r'title', r'year'],
  element: const ClassType<Book>(),
  expressions: [_$spelYear, _$spelP0],
);'''),
      );
      expect(
        output,
        allOf(
          _has(
            r'Object? _$spelYear(SpelInput input) => '
            '(input.arguments[1] as int) + 1;',
          ),
          _has(
            r'Object? _$spelP0(SpelInput input) => '
            '(input.arguments[0] as String);',
          ),
        ),
      );
      expect(output, _has('static const _titled = StoreQueryMethod('));
    });

    test('the build refuses an argument where no value goes, a #{...} other '
        'than #{#entityName}, and an expression that does not '
        'compile', () async {
      final message = await _errors(header: header, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('title=:title')
  Future<List<Book>> bare(String title);

  @PostgrestQuery('title=eq.#{#title}&year=gt.:year')
  Future<List<Book>> template(int year);

  @PostgrestQuery(':column=eq.1')
  Future<List<Book>> keyed(String column);

  @PostgrestQuery('year=gt.:#{#year.nope}')
  Future<List<Book>> misspelled(int year);
}
''');
      expect(
        message,
        contains(
          'Catalog.bare: @PostgrestQuery puts :title where no value goes: an '
          'argument is the value after an operator (title=eq.:title) or '
          'after the wildcards of a like or a match (title=ilike.*:q*, '
          'title=imatch.^:q), an item of a list (id=in.(:ids)), or the '
          'limit or the offset',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.template: @PostgrestQuery has #{#title}, which is not '
          'allowed in the text: only #{#entityName} is; to bind a value '
          'write :#{#title}',
        ),
      );
      expect(
        message,
        contains(
          'Catalog.keyed: @PostgrestQuery puts :column in the name of a '
          'parameter, where a column goes: a parameter is a value (of a '
          'filter, limit, offset)',
        ),
      );
      expect(message, isNot(contains("leaves out the parameter 'column'")));
      expect(
        message,
        contains(
          'Catalog.misspelled: the expression :#{#year.nope} is invalid',
        ),
      );
    });

    test('the columns and resources a text names are checked against the '
        "migrations of the package's Supabase project", () async {
      final root = Directory.systemTemp.createTempSync('supabase_project');
      addTearDown(() => root.deleteSync(recursive: true));
      void write(String path, String content) => File('${root.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
      write(
        '.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'pkg', 'rootUri': '../app', 'packageUri': 'lib/'},
          ],
        }),
      );
      write('app/pubspec.yaml', 'name: pkg\n');
      write('supabase/config.toml', 'project_id = "app"\n');
      write(
        'supabase/migrations/20260101000000_books.sql',
        'create table books (id bigint primary key, title text, year int);\n'
            'create table chapters (books_id bigint references books, '
            'books_key int, number int);\n',
      );
      write(
        'supabase/migrations/20260102000000_rating.sql',
        'alter table books add column rating int;\n',
      );
      final message = await _errors(
        header: header,
        packageDirectories: PackageDirectories(workingDirectory: root),
        '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('select=titel,rating,chapterz(number)&yer=gt.:year')
  Future<List<Book>> misspelled(int year);

  @PostgrestQuery('select=title,rating,chapters(number)&year=gt.:year')
  Future<List<Book>> fine(int year);
}
''',
      );
      expect(
        message,
        contains(
          'Catalog.misspelled: @PostgrestQuery names the column titel, which '
          "books does not have; did you mean 'title'?",
        ),
      );
      expect(
        message,
        contains(
          'Catalog.misspelled: @PostgrestQuery embeds chapterz, which is no '
          "table or view the migrations create; did you mean 'chapters'?",
        ),
      );
      expect(
        message,
        contains(
          'Catalog.misspelled: @PostgrestQuery names the column yer, which '
          "books does not have; did you mean 'year'?",
        ),
      );
      expect(message, isNot(contains('Catalog.fine')));
      expect(message, isNot(contains('rating')));
    });

    const notes = '''
@Table('notes')
class Note {
  @Id()
  int? id;

  String title = '';
  bool done = false;
  int priority = 0;
}

class NotePatch {
  const NotePatch({this.title, this.done});

  final String? title;
  final bool? done;
}

class NoteTitle {
  const NoteTitle({required this.title});

  final String title;
}

@Table('drafts')
class Draft {
  @Id()
  int? id;

  @Version()
  int version = 0;

  String title = '';
}

class WrongPatch {
  const WrongPatch({this.titel, this.priority});

  final String? titel;
  final String? priority;
}
''';

    test('a write, a count, a change and a page are constant '
        'StoreQueryMethods: the change is a part, the Pageable is '
        'named', () async {
      final output = _normalize(
        await _generate(header: header, '''
$notes
@UseStore('supabase')
abstract interface class Notes implements DataRepository<Note, int> {
  @PostgrestQuery('done=is.true', delete: true, maxAffected: 10)
  Future<int> purge();

  @PostgrestUpdate('{"done": true, "priority": :priority}')
  @PostgrestQuery('id=eq.:id&select=title')
  Future<List<NoteTitle>> close(int id, int priority);

  @PostgrestUpdate(':patch')
  @PostgrestQuery('id=eq.:id')
  Future<void> change(int id, NotePatch patch);

  @PostgrestQuery('done=is.false')
  Future<Page<Note>> open(Pageable page);

  @PostgrestQuery('title=eq.:title', count: true)
  Future<int> titled(String title);

}
'''),
      );
      expect(
        output,
        _has(
          "PostgrestQuery(r'done=is.true', delete: true, maxAffected: 10)",
        ),
      );
      expect(
        output,
        _has(
          'parts: [PostgrestUpdate(r\'{"done": true, "priority": '
          ":priority}')]",
        ),
      );
      expect(output, _has("parts: [PostgrestUpdate(r':patch')]"));
      expect(output, _has("pageable: r'page'"));
      expect(output, _has('shape: QueryShape.page'));
      expect(output, _has("PostgrestQuery(r'title=eq.:title', count: true)"));
      expect(
        output,
        _has(
          'Future<void> change(int id, NotePatch patch) => '
          'this.operations.storeQuery<void>(_change, [id, patch]);',
        ),
      );
      expect(
        output,
        _has(
          'Future<Page<Note>> open(Pageable page) => '
          'this.operations.storeQuery<Page<Note>>(_open, [page]);',
        ),
      );
    });

    test('the build checks every write, count, test of existence, change '
        'and page, all in one report', () async {
      final message = await _errors(header: header, '''
$notes
@UseStore('supabase')
abstract interface class Notes implements DataRepository<Note, int> {
  @PostgrestQuery('order=id.asc', delete: true)
  Future<void> everything();

  @PostgrestQuery('id=eq.:id', delete: true, count: true)
  Future<int> both(int id);

  @PostgrestQuery('id=eq.:id', maxAffected: 1)
  Future<List<Note>> boundedRead(int id);

  @PostgrestQuery('id=eq.:id', delete: true, maxAffected: 0)
  Future<void> noRow(int id);

  @PostgrestQuery('title=eq.:title', count: true)
  Future<bool> counted(String title);

  @PostgrestQuery('title=eq.:title', exists: true)
  Future<int> existing(String title);

  @PostgrestQuery('title=eq.:title&limit=5', count: true)
  Future<int> countedWindow(String title);

  @PostgrestQuery('done=is.true&order=id.asc&limit=100', delete: true)
  Future<void> limited();

  @PostgrestUpdate('{"done": false}')
  @PostgrestQuery('done=is.true&limit=10&offset=10')
  Future<void> windowedChange();

  @PostgrestQuery('done=is.true&select=title', delete: true)
  Future<List<Note>> selectedEntity();

  @PostgrestQuery('done=is.true', delete: true)
  Future<Note?> oneDeleted();

  @PostgrestQuery('done=is.false&order=id.asc')
  Future<Page<Note>> pagedOrder(Pageable page);

  @PostgrestQuery('done=is.true', delete: true)
  Future<void> pagedDelete(Pageable page);

  @PostgrestUpdate('{"titel": :title}')
  @PostgrestQuery('id=eq.:id')
  Future<void> misnamedColumn(int id, String title);

  @PostgrestUpdate('{"priority": :priority}')
  @PostgrestQuery('id=eq.:id')
  Future<void> wrongType(int id, String priority);

  @PostgrestUpdate(':patch')
  @PostgrestQuery('id=eq.:id')
  Future<void> wrongPatch(int id, WrongPatch patch);

  @PostgrestUpdate(':patch')
  @PostgrestQuery('id=eq.:id')
  Future<void> mapPatch(int id, Map<String, Object?> patch);

  @PostgrestUpdate('{"title": :titel}')
  @PostgrestQuery('id=eq.:id')
  Future<void> unknownName(int id, String title);

  @PostgrestUpdate('{"title": :#{#title.nope}}')
  @PostgrestQuery('id=eq.:id')
  Future<void> badExpression(int id, String title);

  @PostgrestUpdate('{"done": true}')
  @PostgrestQuery('done=is.false', delete: true)
  Future<void> deleteAndChange();

  @PostgrestUpdate('{"done": true}')
  Future<void> noQuery();

  @PostgrestUpdate('{"done": true}')
  @PostgrestQuery('id=eq.:id')
  Stream<Note> streamed(int id);
}

@UseStore('supabase')
abstract interface class Drafts implements DataRepository<Draft, int> {
  @PostgrestUpdate('{"title": :title}')
  @PostgrestQuery('id=eq.:id')
  Future<void> retitle(int id, String title);
}

@UseStore('supabase')
abstract interface class Shelf implements DataRepository<Book, int> {
  @PostgrestQuery('id=eq.:id', delete: true)
  Future<void> drop(int id);

  @PostgrestUpdate('{"chapters": []}')
  @PostgrestQuery('id=eq.:id')
  Future<void> clear(int id);
}

@UseStore('memory')
abstract interface class Memo implements DataRepository<Note, int> {
  @PostgrestQuery('id=eq.:id', delete: true)
  Future<void> drop(int id);
}
''');
      expect(
        message,
        contains(
          'Notes.everything: @PostgrestQuery: delete needs a filter, and the '
          'text has none: it would delete every row of the table. Write '
          'the filter of the rows to delete (id=eq.:id)',
        ),
      );
      expect(
        message,
        contains(
          'Notes.both: count and delete on one method: a @PostgrestQuery '
          'reads, counts (count: true), tells whether a row matches '
          '(exists: true), deletes (delete: true) or changes '
          '(@PostgrestUpdate), one of them; keep one',
        ),
      );
      expect(
        message,
        contains(
          'Notes.boundedRead: @PostgrestQuery: maxAffected bounds a write '
          '(delete: true, or a @PostgrestUpdate), and this method reads: '
          'remove it',
        ),
      );
      expect(
        message,
        contains(
          'Notes.noRow: @PostgrestQuery: maxAffected is 0: a bound is one row '
          'or more',
        ),
      );
      expect(
        message,
        contains(
          'Notes.counted: @PostgrestQuery: count: true gives the number of '
          'rows the filters match: the method returns Future<int>',
        ),
      );
      expect(
        message,
        contains(
          'Notes.existing: @PostgrestQuery: exists: true gives whether a row '
          'matches the filters: the method returns Future<bool>',
        ),
      );
      expect(
        message,
        contains(
          'Notes.countedWindow: @PostgrestQuery: count: true reads every row '
          'the filters match: no order, limit or offset (it has limit)',
        ),
      );
      expect(
        message,
        contains(
          'Notes.limited: @PostgrestQuery: a write takes no order, limit or '
          'offset (it has order, limit): the REST API leaves them out of a '
          'DELETE or a PATCH and would delete every row the filters match. '
          'Narrow the filters, or bound the write with maxAffected: n, '
          'which fails and changes nothing when more rows match',
        ),
      );
      expect(
        message,
        contains(
          'Notes.windowedChange: @PostgrestQuery: a write takes no order, '
          'limit or offset (it has limit, offset): the REST API leaves them '
          'out of a DELETE or a PATCH and would change every row',
        ),
      );
      expect(
        message,
        contains(
          'Notes.selectedEntity: @PostgrestQuery: select in a write reads the '
          'rows it returns into a class of yours',
        ),
      );
      expect(
        message,
        contains(
          'Notes.oneDeleted: @PostgrestQuery: a write returns Future<void> '
          '(nothing), Future<int> (the number of rows changed) or '
          'Future<List<T>> (the rows)',
        ),
      );
      expect(
        message,
        contains(
          'Notes.pagedOrder: @PostgrestQuery has order beside the Pageable '
          "parameter 'page', which gives the order and the window: remove "
          'order from the text, or the Pageable',
        ),
      );
      expect(
        message,
        contains(
          'Notes.pagedDelete: @PostgrestQuery: a write takes no Pageable '
          "('page')",
        ),
      );
      expect(
        message,
        contains(
          'Notes.misnamedColumn: @PostgrestUpdate sets the column titel, which '
          "Note has no property for; did you mean 'title'? (its columns: "
          'id, title, done, priority)',
        ),
      );
      expect(
        message,
        contains(
          "Notes.wrongType: @PostgrestUpdate writes the parameter 'priority' "
          '(String) to priority, the column of Note.priority (int): pass a '
          'value of that type',
        ),
      );
      expect(
        message,
        contains(
          'Notes.wrongPatch: @PostgrestUpdate writes WrongPatch.titel, which '
          "is no column of Note; did you mean 'title'?",
        ),
      );
      expect(
        message,
        contains(
          'Notes.wrongPatch: @PostgrestUpdate writes WrongPatch.priority '
          "(String?) to Note.priority (int): give it the entity's type",
        ),
      );
      expect(
        message,
        contains(
          "Notes.mapPatch: @PostgrestUpdate writes the parameter 'patch' as a "
          'whole object, and Map<String, Object?> is no class of yours',
        ),
      );
      expect(
        message,
        contains(
          'Notes.unknownName: @PostgrestUpdate names :titel, which is no '
          'parameter of the method (its parameters: id, title)',
        ),
      );
      expect(
        message,
        contains(
          "Notes.unknownName: @PostgrestQuery leaves out the parameter 'title'",
        ),
      );
      expect(
        message,
        contains(
          'Notes.badExpression: the expression :#{#title.nope} is invalid',
        ),
      );
      expect(
        message,
        contains(
          'Notes.deleteAndChange: delete and @PostgrestUpdate on one method',
        ),
      );
      expect(
        message,
        contains(
          'Notes.noQuery: @PostgrestUpdate goes with the query annotation of '
          'the supabase store on the same method',
        ),
      );
      expect(
        message,
        contains(
          'Notes.streamed: @PostgrestQuery: a write returns Future<void>',
        ),
      );
      expect(
        message,
        contains(
          'Drafts.retitle: @PostgrestUpdate changes Draft, which has @Version '
          '(version): the change cannot say version = version + 1',
        ),
      );
      expect(
        message,
        contains(
          'Shelf.drop: @PostgrestQuery: Book has a @MappedCollection: a root '
          'and its children are deleted together',
        ),
      );
      expect(
        message,
        contains(
          'Shelf.clear: @PostgrestUpdate sets chapters, a @MappedCollection of '
          "Book: a change through the REST API changes only the root's "
          'columns',
        ),
      );
      expect(
        message,
        contains(
          'Memo.drop: @PostgrestQuery is a query of the supabase store, and '
          'Memo is on the memory store',
        ),
      );
      expect(message, isNot(contains('Notes.badExpression: @PostgrestQuery')));
    });

    test('an aggregate on a store without transactions: the CRUD writes it '
        'inherits are refused, a read-only repository is fine', () async {
      final message = await _errors(header: header, '''
@UseStore('supabase')
abstract interface class Books implements ListCrudRepository<Book, int> {}

@UseStore('supabase')
abstract interface class Shelf implements DataRepository<Book, int> {
  Future<Book?> findById(int id);
}
''');
      expect(
        message,
        contains(
          'Books.save: writing Book with its children (@MappedCollection: '
          'save, saveAll, deleteById, delete, deleteAllById, deleteAllOf, '
          'deleteAll) needs',
        ),
      );
      expect(
        message,
        contains(
          'read it through a DataRepository<Book, int> with the finds you '
          'need, and write it in one database function (@Procedure)',
        ),
      );
      expect(message, isNot(contains('Shelf')));
    });
  });

  group('windows: a ScrollPosition and a Window', () {
    const supabase =
        "import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';\n"
        "import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';\n";

    test('a derived find is a call of window, the position given by '
        'name; a projection is windowAs, its keys read by the '
        'starter', () async {
      final output = _normalize(
        await _generate(
          _bookRepository('''
  Future<Window<Book>> findFirst10ByYearGreaterThanOrderByYearDesc(
    int year,
    ScrollPosition position,
  );
  Future<Window<Book>> findByOrigin(
    String origin,
    Sort sort,
    KeysetScrollPosition position,
  );
  Future<Window<BookCard>> findTop5ByInStockOrderByYear(
    bool inStock,
    ScrollPosition position,
  );
  Future<Window<Book>> findFirst3ByOrderByPublished(
    OffsetScrollPosition position,
  );
'''),
        ),
      );
      expect(
        output,
        _has(
          'this.operations.window('
          '_findFirst10ByYearGreaterThanOrderByYearDesc, [year], '
          'position: position)',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.window(_findByOrigin, [origin], '
          'position: position, sort: sort)',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.windowAs<BookCard>(_findTop5ByInStockOrderByYear, '
          '[inStock], projection: const ClassType<BookCard>(), '
          'position: position)',
        ),
      );
      expect(
        output,
        _has(
          'this.operations.window(_findFirst3ByOrderByPublished, const [], '
          'position: position)',
        ),
      );
    });

    test('a @PostgrestQuery that returns a Window passes its position by '
        'name, and the text leaves it out', () async {
      final output = _normalize(
        await _generate(header: supabase, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('origin=eq.:origin&order=year.desc&limit=:size')
  Future<Window<Book>> feed(String origin, int size, ScrollPosition position);
}
'''),
      );
      expect(
        output,
        _has(
          "parameters: [r'origin', r'size', r'position'], "
          'shape: QueryShape.window, element: ClassType<Book>(), '
          "scrollPosition: r'position'",
        ),
      );
      expect(
        output,
        _has(
          'this.operations.storeQuery<Window<Book>>(_feed, '
          '[origin, size, position]);',
        ),
      );
    });

    // Every misuse of a derived find, a @Query and a @Procedure, a line
    // each in the one report of `BookRepository`.
    final problems = <(String, String)>[
      (
        'Future<Window<Book>> findFirst10ByOrderByYear();',
        'BookRepository.findFirst10ByOrderByYear: a method returning a '
            'Window needs a ScrollPosition parameter, where the window '
            'starts (ScrollPosition.keyset() reads the first one), or a '
            'Pageable, whose page it reads',
      ),
      (
        'Future<List<Book>> findByYearOrderById(int y, ScrollPosition p);',
        "BookRepository.findByYearOrderById: the ScrollPosition parameter 'p' "
            'says where a Window starts, and the method returns List<Book>: '
            'return Window<Book> (a Future of it), or '
            'remove the parameter',
      ),
      (
        'Future<Window<Book>> findFirst10ByYear(int y, ScrollPosition p);',
        'BookRepository.findFirst10ByYear: a Window needs an order: a keyset '
            'position continues after the sort keys of the last row, and an '
            'offset one needs the same order every time; add OrderBy to the '
            'name (OrderByCreatedAtDesc, or OrderById for the order of the '
            'ids) or a Sort parameter',
      ),
      (
        'Future<Window<Book>> findFirst10ByYearOrderByPublishedDesc(\n'
            '    int y, ScrollPosition p);',
        'BookRepository.findFirst10ByYearOrderByPublishedDesc: keyset '
            'scrolling needs sort keys that are never null, and '
            "'published' is DateTime?: a null has no place to continue "
            'after. Order by a property that cannot be null, or take an '
            "OffsetScrollPosition ('p')",
      ),
      (
        'Future<Window<Book>> findByTitleOrderById(\n'
            '    String t, ScrollPosition? p);',
        "BookRepository.findByTitleOrderById: the ScrollPosition parameter 'p' "
            'must not be nullable: ScrollPosition.keyset() (or '
            'ScrollPosition.offset()) reads the first window',
      ),
      (
        'Future<Window<Book>> findByAddressOrderById(\n'
            '    String a, ScrollPosition p, ScrollPosition q);',
        'BookRepository.findByAddressOrderById: it has more than one '
            'ScrollPosition parameter: one says where the Window starts; '
            'keep one',
      ),
      (
        'Future<int> countByYear(int y, ScrollPosition p);',
        "BookRepository.countByYear: a ScrollPosition ('p') says where the "
            'Window of a find method starts, and count reads every row its '
            'conditions match: remove it',
      ),
      (
        'Future<bool> existsByYear(int y, ScrollPosition p);',
        "BookRepository.existsByYear: a ScrollPosition ('p') says where the "
            'Window of a find method starts, and exists reads every row its '
            'conditions match: remove it',
      ),
      (
        'Future<void> deleteByYear(int y, ScrollPosition p);',
        "BookRepository.deleteByYear: a ScrollPosition ('p') says where the "
            'Window of a find method starts, and delete reads every row its '
            'conditions match: remove it',
      ),
      (
        "@Query('select * from books where year > :y')\n"
            '  Future<Window<Book>> after(int y, ScrollPosition p);',
        'BookRepository.after: ',
      ),
      (
        "@Query('select * from books where year > :y')\n"
            '  Future<List<Book>> since(int y, ScrollPosition p);',
        "BookRepository.since: the parameter 'p' is a ScrollPosition: a "
            '@Query is not scrolled; scroll with a derived query that '
            'returns a Window '
            '(findFirst20ByOrderByCreatedAtDesc(ScrollPosition position)), or '
            'page the @Query with a Pageable',
      ),
    ];

    late String message;

    setUpAll(() async {
      message = await _errors(
        _bookRepository(
          [for (final (source, _) in problems) source].join('\n'),
        ),
      );
    });

    test('several misuses are one report, a line each', () {
      expect(message, contains('Invalid repository BookRepository:\n  - '));
      expect('Invalid repository'.allMatches(message), hasLength(1));
    });

    for (final (source, line) in problems) {
      test(source, () {
        expect(message, contains('\n  - $line'));
      });
    }

    test('a @Query cannot return a Window', () {
      expect(
        message,
        contains(
          'a @Query cannot return a Window: scroll with a derived query '
          '(findFirst20ByOrderByCreatedAtDesc(ScrollPosition position)), or '
          'return a Slice with a Pageable',
        ),
      );
    });

    test('an OffsetScrollPosition may order by a nullable property, a Sort '
        'parameter gives the order', () async {
      final output = await _generate(
        _bookRepository('''
  Future<Window<Book>> findFirst3ByOrderByNotes(OffsetScrollPosition p);
  Future<Window<Book>> findByYear(int y, Sort sort, ScrollPosition p);
'''),
      );
      expect(output, contains('findFirst3ByOrderByNotes'));
    });

    test('a store query: a Window without a position, a Pageable window '
        'with an order in the text, a position for a List, nullable, an '
        'offset in the text, no order, a nullable order column, a count, all '
        'in one report', () async {
      final message = await _errors(header: supabase, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('order=year.desc&limit=10')
  Future<Window<Book>> unplaced();

  @PostgrestQuery('order=year.desc&limit=10')
  Future<Window<Book>> paged(ScrollPosition p, Pageable page);

  @PostgrestQuery('order=year.desc&limit=10')
  Future<List<Book>> listed(ScrollPosition p);

  @PostgrestQuery('order=year.desc&limit=10')
  Future<Window<Book>> nullable(ScrollPosition? p);

  @PostgrestQuery('order=year.desc&limit=10&offset=20')
  Future<Window<Book>> offset(ScrollPosition p);

  @PostgrestQuery('year=gt.2000&limit=10')
  Future<Window<Book>> unordered(ScrollPosition p);

  @PostgrestQuery('order=published.desc&limit=10')
  Future<Window<Book>> publishedFirst(ScrollPosition p);

  @PostgrestQuery('order=published.desc&limit=10')
  Future<Window<Book>> publishedByOffset(OffsetScrollPosition p);

  @PostgrestQuery('year=gt.2000', count: true)
  Future<int> counted(ScrollPosition p);
}
''');
      expect('Invalid repository'.allMatches(message), hasLength(1));
      void has(String line) =>
          expect(message, contains('\n  - $line'), reason: line);
      has(
        'Catalog.unplaced: @PostgrestQuery returns a Window without a '
        'ScrollPosition parameter: add one (ScrollPosition.keyset() reads '
        'the first window) or a Pageable (the window of a page), or return '
        'a List and give the text its window',
      );
      has(
        'Catalog.paged: @PostgrestQuery has order beside the Pageable '
        "parameter 'page', which gives the order and the window: remove "
        'order from the text, or the Pageable',
      );
      expect(message, isNot(contains('both say where the rows start')));
      has(
        "Catalog.listed: the ScrollPosition parameter 'p' says where a Window "
        'starts, and @PostgrestQuery returns List<Book>: return a Window '
        '(a Future of it), or remove the parameter',
      );
      has(
        "Catalog.nullable: the ScrollPosition parameter 'p' must not be "
        'nullable',
      );
      has(
        'Catalog.offset: @PostgrestQuery has offset beside the ScrollPosition '
        "parameter 'p', which says where the window starts: remove "
        'offset from the text',
      );
      has(
        'Catalog.unordered: @PostgrestQuery returns a Window and has no '
        'order: a keyset position continues after the sort keys of the '
        'last row, and an offset one needs the same order every time. '
        'Add order= to the text (order=created_at.desc, or order=id for '
        'the order of the ids)',
      );
      has(
        'Catalog.publishedFirst: @PostgrestQuery: keyset scrolling needs '
        "sort keys that are never null, and published ('published') is "
        'DateTime?: a null has no place to continue after. Order by a '
        'column that cannot be null, or take an OffsetScrollPosition '
        "('p')",
      );
      has(
        "Catalog.counted: the ScrollPosition parameter 'p' says where a "
        'Window starts, and @PostgrestQuery returns int',
      );
      expect(message, isNot(contains('publishedByOffset')));
    });

    test('a @Procedure cannot return a Window', () async {
      final message = await _errors(header: supabase, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @Procedure('recent_books')
  Future<Window<Book>> recent(ScrollPosition p);
}
''');
      expect(
        message,
        contains(
          'Catalog.recent: @Procedure cannot return a Window: a function is '
          'not scrolled; return a List, or give the function the keys to '
          'continue after as arguments',
        ),
      );
    });
  });

  group('a Limit, and a Window by a Pageable, as Spring Data has them', () {
    const supabase =
        "import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';\n"
        "import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';\n";

    test('a Limit is the limit of the call, beside a Sort; a Window by a '
        'Pageable is read at its page, beside a ScrollPosition at the '
        'position', () async {
      final output = _normalize(
        await _generate(
          _bookRepository('''
  Future<List<Book>> findByYear(int year, Limit limit);
  Future<List<Book>> findByOrigin(String origin, Sort sort, Limit limit);
  Future<Slice<Book>> findByAndroid(String android, Limit limit);
  Future<Book?> findOneByIsbn(String isbn, Limit limit);
  Stream<BookCard> streamByYear(int year, Limit? limit);
  Future<Window<Book>> findByInStock(bool inStock, Pageable page);
  Future<Window<BookCard>> findByTitle(String title, Pageable page);
  Future<Window<Book>> findTop5ByOrderByYear(Pageable page);
  Future<Window<Book>> findByAddressOrderById(
    String address,
    ScrollPosition position,
    Pageable page,
  );
  Future<Window<Book>> findByYearOrderByYearDesc(
    int year,
    ScrollPosition position,
    Limit? limit,
  );
'''),
        ),
      );
      void emits(String call) => expect(output, _has(call), reason: call);
      emits('this.operations.list(_findByYear, [year], limit: limit)');
      emits(
        'this.operations.list(_findByOrigin, [origin], sort: sort, '
        'limit: limit)',
      );
      emits('this.operations.slice(_findByAndroid, [android], limit: limit)');
      emits('this.operations.one(_findOneByIsbn, [isbn], limit: limit)');
      emits(
        'this.operations.streamAs<BookCard>(_streamByYear, [year], '
        'projection: const ClassType<BookCard>(), limit: limit)',
      );
      emits(
        'this.operations.window(_findByInStock, [inStock], pageable: page)',
      );
      emits(
        'this.operations.windowAs<BookCard>(_findByTitle, [title], '
        'projection: const ClassType<BookCard>(), pageable: page)',
      );
      emits(
        'this.operations.window(_findTop5ByOrderByYear, const [], '
        'pageable: page)',
      );
      emits(
        'this.operations.window(_findByAddressOrderById, [address], '
        'position: position, pageable: page)',
      );
      emits(
        'this.operations.window(_findByYearOrderByYearDesc, [year], '
        'position: position, limit: limit)',
      );
    });

    test('a @PostgrestQuery passes its Limit and its Pageable by name, and '
        'the text leaves them out', () async {
      final output = _normalize(
        await _generate(header: supabase, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('origin=eq.:origin&order=year.desc')
  Future<List<Book>> latest(String origin, Limit limit);

  @PostgrestQuery('origin=eq.:origin')
  Future<Window<Book>> paged(String origin, Pageable page);

  @PostgrestQuery('order=year.desc')
  Future<Window<Book>> sized(ScrollPosition position, Limit limit);
}
'''),
      );
      expect(
        output,
        _has(
          "parameters: [r'origin', r'limit'], element: ClassType<Book>(), "
          "limit: r'limit'",
        ),
      );
      expect(
        output,
        _has(
          "parameters: [r'origin', r'page'], shape: QueryShape.window, "
          "element: ClassType<Book>(), pageable: r'page'",
        ),
      );
      expect(
        output,
        _has(
          "parameters: [r'position', r'limit'], shape: QueryShape.window, "
          "element: ClassType<Book>(), scrollPosition: r'position', "
          "limit: r'limit'",
        ),
      );
    });

    // Every misuse of a Limit and of a Window by a Pageable in a derived
    // find, a @Query, a @Procedure and a watch method, a line each in the
    // one report of `BookRepository`.
    final problems = <(String, String)>[
      (
        'Future<List<Book>> findByYear(int y, Limit l, Limit m);',
        'BookRepository.findByYear: it has more than one Limit parameter: '
            'one says how many results to read; keep one',
      ),
      (
        'Future<List<Book>> findByTitle(String t, Pageable p, Limit l);',
        "BookRepository.findByTitle: it has a Pageable ('p') and a Limit "
            "('l'), and a Pageable already defines a limit, its page size: "
            'keep one',
      ),
      (
        'Future<List<Book>> findTop3ByOrigin(String o, Limit l);',
        'BookRepository.findTop3ByOrigin: the name limits the results with '
            "First/Top, and the method takes a Limit ('l'): they may not be "
            'mixed; drop First/Top from the name, or the Limit',
      ),
      (
        'Future<int> countByIsbn(String i, Limit l);',
        "BookRepository.countByIsbn: a Limit ('l') cuts the results of a "
            'find method, and count reads every row its conditions match: '
            'remove it',
      ),
      (
        'Future<bool> existsByIsbn(String i, Limit l);',
        "BookRepository.existsByIsbn: a Limit ('l') cuts the results of a "
            'find method, and exists reads every row its conditions match: '
            'remove it',
      ),
      (
        'Future<void> deleteByIsbn(String i, Limit l);',
        "BookRepository.deleteByIsbn: a Limit ('l') cuts the results of a "
            'find method, and delete reads every row its conditions match: '
            'remove it',
      ),
      (
        'Future<Page<Book>> findByAndroid(String a, Limit l);',
        'BookRepository.findByAndroid: a method returning Page needs a '
            'Pageable parameter, the page to read and count',
      ),
      (
        'Future<Slice<Book>> findByAddress(String a, Sort s);',
        'BookRepository.findByAddress: a method returning Slice needs a '
            'Pageable parameter, or a Limit for its first slice',
      ),
      (
        'Future<Window<Book>> findByNotes(String n);',
        'BookRepository.findByNotes: a method returning a Window needs a '
            'ScrollPosition parameter, where the window starts '
            '(ScrollPosition.keyset() reads the first one), or a Pageable, '
            'whose page it reads',
      ),
      (
        'Future<Window<Book>> findByURL(String u, Pageable? p);',
        "BookRepository.findByURL: the Pageable parameter 'p' says where the "
            'Window starts and must not be nullable: PageRequest.of(0, 20) '
            'reads the first window',
      ),
      (
        "@Query('select * from books where year > :y')\n"
            '  Future<List<Book>> recent(int y, Limit l);',
        "BookRepository.recent: the parameter 'l' is a Limit, and a @Query "
            'is not limited by one (as in Spring Data JDBC): write limit '
            ':max in the SQL with an int parameter, or use a derived query '
            '(findByAuthorOrderByCreatedAtDesc(String author, Limit limit))',
      ),
      (
        "@Procedure('recent_books')\n"
            '  Future<List<Book>> recentBooks(Limit l);',
        "BookRepository.recentBooks: the parameter 'l' is a Limit: every "
            'parameter of a @Procedure method is an argument of the '
            'function; give the function a limit, an offset or an order as '
            'arguments of its own',
      ),
      (
        'Stream<List<Book>> watchByYear(int y, Limit l);',
        "BookRepository.watchByYear: the parameter 'l' is a Limit: a watch "
            'method cuts its result with First/Top in its name or a Pageable '
            '(PageRequest.of(0, n))',
      ),
      (
        'Stream<RowChange<Book>> changesByIsbn(String i, Limit l);',
        "BookRepository.changesByIsbn: the parameter 'l' is a Limit: a "
            'changes method reports changes, not a result; remove it',
      ),
    ];

    late String message;

    setUpAll(() async {
      message = await _errors(
        _bookRepository(
          [for (final (source, _) in problems) source].join('\n'),
        ),
      );
    });

    test('several misuses are one report, a line each', () {
      expect(message, contains('Invalid repository BookRepository:\n  - '));
      expect('Invalid repository'.allMatches(message), hasLength(1));
    });

    for (final (source, line) in problems) {
      test(source, () {
        expect(message, contains('\n  - $line'));
      });
    }

    test('a store query: a limit beside the Limit, a Limit beside a '
        'Pageable, two of them, on a count and on a write, all in one '
        'report', () async {
      final message = await _errors(header: supabase, '''
@UseStore('supabase')
abstract interface class Catalog implements DataRepository<Book, int> {
  @PostgrestQuery('order=year.desc&limit=10')
  Future<List<Book>> both(Limit l);

  @PostgrestQuery('year=gt.2000')
  Future<List<Book>> paged(Limit l, Pageable p);

  @PostgrestQuery('year=gt.2000')
  Future<List<Book>> twice(Limit a, Limit b);

  @PostgrestQuery('year=gt.2000', count: true)
  Future<int> counted(Limit l);

  @PostgrestQuery('id=eq.:id', delete: true)
  Future<void> removed(int id, Limit l);

  @PostgrestQuery('year=gt.2000')
  Future<List<Book>> fine(Limit l);
}
''');
      expect('Invalid repository'.allMatches(message), hasLength(1));
      void has(String line) =>
          expect(message, contains('\n  - $line'), reason: line);
      has(
        'Catalog.both: @PostgrestQuery has limit beside the Limit parameter '
        "'l', which says how many rows to read: remove limit from the text, "
        'or the Limit',
      );
      has(
        "Catalog.paged: the Limit 'l' and the Pageable 'p' both cut the "
        'rows, and a Pageable already defines a limit, its page size: keep '
        'one',
      );
      has(
        'Catalog.twice: 2 Limit parameters (a, b): one says how many rows '
        'to read; keep one',
      );
      has(
        "Catalog.counted: @PostgrestQuery: count: true takes no Limit ('l'): "
        'it reads every row the filters match',
      );
      has(
        "Catalog.removed: @PostgrestQuery: a write takes no Limit ('l'): it "
        'changes every row its filters match (maxAffected bounds how many)',
      );
      expect(message, isNot(contains('Catalog.fine')));
    });
  });
}
