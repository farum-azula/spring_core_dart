// What the build writes for a `@Mapper`: the generated class with each
// mapping written out, the bean made as it, the `ValueConverter` beans of
// its methods; and that it compiles against the real runtime.
@Tags(['integration'])
library;

import 'package:test/test.dart';

import '../support/generated_app.dart';
import '../support/spring_builder.dart';
import 'support/mapping_build.dart';

const _postMapper = '''
@Mapper()
abstract class PostMapper {
  @PropertyMapping(target: 'total', source: 'total', numberFormat: '0.00')
  @PropertyMapping(target: 'comment', source: 'note', defaultValue: 'none')
  PostView toView(Post post);
}
''';

void main() {
  group('the generated class', () {
    test('calls the constructor with the source properties and sets the '
        'rest', () async {
      final code = await generateMappers(_postMapper);
      expect(
        code,
        hasCode(r'''
final class _$PostMapperImpl extends PostMapper {
  _$PostMapperImpl();
  static final MappingNumberFormat _numberFormat = MappingNumberFormat(r'0.00');
  @override
  PostView toView(Post post) {
    final postView = PostView(
      post.id,
      post.title,
      total: _numberFormat.format(post.total),
      status: switch (post.status) {
        Status.open => StatusView.open,
        Status.paid => StatusView.paid,
        Status.cancelled => StatusView.cancelled,
      },
      publishedAt: post.publishedAt,
    );
    if (post.note case final value?) {
      postView.comment = value;
    } else {
      postView.comment = r'none';
    }
    return postView;
  }
}
'''),
      );
    });

    test('is the bean of the mapper, and each method a ValueConverter bean '
        'of its types', () async {
      final code = await generateMappers(_postMapper);
      expect(
        code,
        hasCode(r'''
BeanDefinition<PostMapper>(
  name: r'postMapper',
  source: r'package:pkg/src/service.dart#PostMapper',
  create: (r) => _$PostMapperImpl(),
'''),
      );
      expect(
        code,
        hasCode('''
BeanDefinition<ValueConverter<Post, PostView>>(
  name: r'postMapper#toView',
  source: r'package:pkg/src/service.dart#PostMapper.toView',
  types: [ValueConverter<Post, PostView>, ValueConverter],
  create: (r) => ValueConverter<Post, PostView>.of(
    r.dependency<PostMapper>(qualifier: r'postMapper').toView,
  ),
)
'''),
      );
    });

    test('converters: false leaves the ValueConverter beans out', () async {
      final code = await generateMappers(
        _postMapper.replaceFirst('@Mapper()', '@Mapper(converters: false)'),
      );
      expect(code, isNot(contains('ValueConverter')));
    });

    test('a method from a type of the SDK, a named method and one with a '
        'context are no converters', () async {
      final code = await generateMappers('''
@Mapper()
abstract class TextMapper {
  StatusView fromText(String text);

  @NamedMapping('loud')
  CustomerView loud(Customer customer);

  CustomerView withContext(Customer customer, @MappingContext() Post post);
}
''');
      expect(code, isNot(contains('ValueConverter')));
    });

    test('a mapper of uses:, a bean and a placeholder an expression reads '
        "come through the constructor, before the mapper's own", () async {
      final code = await generateMappers(r'''
@Component()
class Labels {
  String label() => 'L';
}

@Mapper()
abstract interface class CustomerMapper {
  CustomerView toView(Customer customer);
}

@Mapper(uses: [CustomerMapper])
abstract class PostMapper {
  PostMapper(this.prefix);
  final String prefix;

  @PropertyMapping(target: 'title', expression: r"@labels.label() + ${app.suffix:x}")
  @PropertyMapping(target: 'comment', source: 'customer.name')
  @PropertyMapping(target: 'total', ignore: true)
  @PropertyMapping(target: 'status', ignore: true)
  @PropertyMapping(target: 'publishedAt', ignore: true)
  PostView toView(Post post);

  CustomerView customerOf(Post post) => CustomerView(post.customer.name, null);
}
''');
      expect(
        code,
        hasCode(r'''
final class _$CustomerMapperImpl implements CustomerMapper {
'''),
      );
      expect(
        code,
        hasCode(r'''
final class _$PostMapperImpl extends PostMapper {
  _$PostMapperImpl(
    this._customerMapper,
    this._appSuffix,
    this._labels,
    super.p0,
  );
  final CustomerMapper _customerMapper;
  final String _appSuffix;
  final Labels _labels;
'''),
      );
      expect(
        code,
        hasCode(r'''
create: (r) => _$PostMapperImpl(
  r.dependency<CustomerMapper>(),
  r.value<String>(r'${app.suffix:x}'),
  r.dependency<Labels>(qualifier: r'labels'),
  r.dependency<String>(name: r'prefix'),
),
'''),
      );
      expect(
        code,
        hasCode(
          'SpelOperations.concat(_labels.label(), _appSuffix)',
        ),
      );
    });

    test("an update sets the target's properties, and returns nothing for a "
        'null source', () async {
      final code = await generateMappers('''
@Mapper(nullValuePropertyMappingStrategy: NullValuePropertyMappingStrategy.ignore)
abstract class TallyMapper {
  void update(Bill? bill, @MappingTarget() Tally tally);
}
''');
      expect(
        code,
        hasCode('''
@override
void update(Bill? bill, Tally tally) {
  if (bill == null) {
    return;
  }
  if (bill.money case final value?) {
    tally.money = value;
  }
}
'''),
      );
    });

    test('an enum method maps by name, with @ValueMapping and a remaining '
        'value', () async {
      final code = await generateMappers('''
@Mapper()
abstract class StatusMapper {
  @ValueMapping(source: 'cancelled', target: 'archived')
  StatusView toView(Status status);

  @ValueMapping(source: MappingConstants.anyRemaining, target: 'open')
  @ValueMapping(source: MappingConstants.nullValue, target: 'open')
  Status fromView(StatusView? status);

  Status fromText(String text);
}
''');
      expect(
        code,
        hasCode('''
StatusView toView(Status status) {
  return switch (status) {
    Status.cancelled => StatusView.archived,
    Status.open => StatusView.open,
    Status.paid => StatusView.paid,
  };
}
'''),
      );
      expect(
        code,
        hasCode('''
Status fromView(StatusView? status) {
  return switch (status) {
    null => Status.open,
    StatusView.open => Status.open,
    StatusView.paid => Status.paid,
    StatusView.cancelled => Status.cancelled,
    StatusView.archived => Status.open,
  };
}
'''),
      );
      expect(
        code,
        hasCode('''
Status fromText(String text) {
  return switch (text) {
    r'open' => Status.open,
    r'paid' => Status.paid,
    r'cancelled' => Status.cancelled,
    _ => MappingConversions.unmappedValue(text, r'Status'),
  };
}
'''),
      );
    });

    test(
      'a mapper under a condition makes its converters under it too',
      () async {
        final code = await generateMappers('''
@Mapper()
@Profile(['mapping'])
abstract class CustomerMapper {
  CustomerView toView(Customer customer);
}
''');
        final converter = code.substring(
          code.indexOf("name:r'customerMapper#toView'"),
        );
        expect(converter, contains('conditions:['));
        expect(converter, contains("r'mapping'"));
      },
    );
  });

  group('the generated code compiles', () {
    test('with every kind of mapping', () async {
      final errors = await mapperCompileErrors(r'''
class Clock {
  DateTime now() => DateTime.utc(2026);
}

@Component()
class Labels {
  String label() => 'L';
}

class Audit {
  final events = <String>[];

  @BeforeMapping()
  void before(Post post) => events.add('before ${post.id}');

  @AfterMapping()
  void after(@MappingTarget() PostView view) => events.add('after');
}

@MapperConfig(unmappedTargetPolicy: ReportingPolicy.ignore)
class Shared {}

@Mapper(config: Shared)
abstract interface class CustomerMapper {
  CustomerView toView(Customer customer);
  List<CustomerView> toViews(List<Customer> customers);
  Map<String, CustomerView> byName(Map<String, Customer> customers);
}

typedef Summary = ({int id, String title});

@Mapper(uses: [CustomerMapper])
abstract class PostMapper {
  @PropertyMapping(target: 'total', source: 'total', numberFormat: '#,##0.00')
  @PropertyMapping(target: 'comment', source: 'note', defaultExpression: "@labels.label()", conditionQualifiedByName: ['filled'])
  @PropertyMapping(target: 'title', expression: r"#post.title + ${app.suffix:!}")
  PostView toView(Post post, @MappingContext() Audit audit);

  @InheritInverseConfiguration()
  @PropertyMapping(target: 'customer', constant: 'ignored', qualifiedByName: ['customerOf'])
  @PropertyMapping(target: 'total', source: 'total', numberFormat: '#,##0.00', defaultValue: '0')
  @PropertyMapping(target: 'status', constant: 'open')
  Post fromView(PostView view);

  Summary summary(Post post);

  @PropertyMapping(target: 'money', expression: '#bill.money')
  void update(Bill bill, @MappingTarget() Tally tally);

  @PropertyMapping(target: 'cents', source: 'cents')
  Money copy(Money money);

  List<PostView> toViews(List<Post> posts, @MappingContext() Audit audit);

  @NamedMapping('customerOf')
  Customer customerOf(String name) => Customer(name);

  @MappingCondition()
  @NamedMapping('filled')
  bool filled(String value) => value.isNotEmpty;

  @TargetFactory()
  Tally tally() => Tally();
}
''');
      expect(errors, isEmpty);
    });
  });

  group('misuses of a mapper bean', () {
    test('a scope is refused: a mapper is a singleton', () async {
      final build = await buildMappers('''
@Mapper()
@Scope('prototype')
abstract class CustomerMapper {
  CustomerView toView(Customer customer);
}
''');
      expect(build.errors, contains('@Scope on CustomerMapper'));
    });

    test('@Lazy is refused', () async {
      final build = await buildMappers('''
@Mapper()
@Lazy()
abstract class CustomerMapper {
  CustomerView toView(Customer customer);
}
''');
      expect(build.errors, contains('@Lazy on CustomerMapper'));
    });

    test('a late field the container would set is refused', () async {
      final build = await buildMappers('''
@Mapper()
abstract class CustomerMapper {
  @Autowired()
  late Labels labels;
  CustomerView toView(Customer customer);
}

@Component()
class Labels {}
''');
      expect(
        build.errors,
        contains('@Autowired on the field CustomerMapper.labels'),
      );
    });

    test('a qualifier and @Primary apply to the bean', () async {
      final code = await generateMappers('''
@Mapper()
@Primary()
@Qualifier('customers')
abstract class CustomerMapper {
  CustomerView toView(Customer customer);
}
''');
      expect(code, contains('primary:true'));
      expect(code, contains("qualifiers:const{r'customers'}"));
    });
  });

  test('the application maps with the generated mapper, and its context '
      "converts with the mapper's methods", () async {
    final result = await runGeneratedApp({
      'lib/resources/application.yml':
          'spring:\n  main:\n    banner-mode: off\napp:\n  greeting: Hello\n',
      'lib/notes.dart': r'''
import 'package:spring_boot_dart/spring_boot_dart.dart';

class Note {
  Note(this.title, {this.body});
  final String title;
  final String? body;
}

class NoteView {
  NoteView({required this.title, required this.greeting});
  final String title;
  final String greeting;
  String? body;
}

@Mapper()
abstract class NoteMapper {
  @PropertyMapping(target: 'greeting', expression: r"${app.greeting} + ' ' + #note.title")
  @PropertyMapping(target: 'body', source: 'body', defaultValue: '(empty)')
  NoteView toView(Note note);
}
''',
      'bin/main.dart': r'''
import 'dart:convert';

import 'package:pkg/notes.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) {
  final context = runApplication(args);
  final view = context.getBean<NoteMapper>().toView(Note('Plans'));
  final converted = context.getBean<ConversionService>().convert<NoteView>(
    Note('Trips', body: 'Sea'),
  );
  print('RESULT ${jsonEncode({
    'title': view.title,
    'greeting': view.greeting,
    'body': view.body,
    'converted': converted.body,
  })}');
  context.close();
}
''',
    });
    expect(result, {
      'title': 'Plans',
      'greeting': 'Hello Plans',
      'body': '(empty)',
      'converted': 'Sea',
    });
  });
}
