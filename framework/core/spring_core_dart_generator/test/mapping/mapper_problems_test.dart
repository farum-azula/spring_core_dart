// What a mapper cannot do fails the build, each problem with what to
// change, all of a build's problems in one report: each group below is one
// build of several mistakes, and each test one message of its report.
import 'package:test/test.dart';

import 'support/mapping_build.dart';

/// One build per group; one test per expected message.
void problems(String name, String mappers, Map<String, String> messages) {
  group(name, () {
    late MappingBuild build;
    setUpAll(() async => build = await buildMappers(mappers));

    test('the build fails, with every problem in one report', () {
      expect(build.succeeded, isFalse);
      expect(
        build.errors,
        startsWith('${messages.length} problems in this build:'),
      );
    });
    for (final MapEntry(key: name, value: message) in messages.entries) {
      test(name, () => expect(build.errors, contains(message)));
    }
  });
}

void main() {
  problems(
    'where the annotations go',
    '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

@Mapper()
class ConcreteMapper {}

@Mapper()
abstract interface class PostRepository implements CrudRepository<Post, int> {}

@Mapper()
abstract interface class PostsClient {
  @GetExchange('/posts')
  Future<List<Post>> all();
}

@Mapper()
@Component()
abstract class ComponentMapper {}

@Mapper()
abstract class BaseMapper {}

@Mapper()
abstract class ChildMapper extends BaseMapper {}

@Mapper()
abstract class GenericMapper<T> {}

@Mapper()
sealed class SealedMapper {}

@Mapper()
@MapperConfig()
abstract class ConfiguredMapper {}

class Plain {
  @PropertyMapping(target: 'title')
  PostView toView(Post post) => PostView(post.id, post.title);

  @MappingTarget()
  Post? post;

  @MappingCondition()
  String notBool(String value) => value;

  @MappingConstructor()
  void build() {}
}

@Mapper()
abstract class BodyMapper {
  @PropertyMapping(target: 'title')
  PostView toView(Post post) => PostView(post.id, post.title);

  @BeforeMapping()
  void before(Post post);
}
''',
    {
      'a mapper is abstract':
          '@Mapper on ConcreteMapper: the build generates its implementation, '
          'so it must be abstract. Declare it `abstract class ConcreteMapper` '
          '(or `abstract interface class ConcreteMapper`).',
      'a repository is no mapper':
          '@Mapper on PostRepository: PostRepository is a repository, whose '
          'implementation the data starter generates. Declare the mapper as '
          "an abstract class of its own and call it from the repository's "
          'users.',
      'an HTTP client is no mapper':
          '@Mapper on PostsClient: PostsClient declares HTTP calls (exchange '
          'annotations), which the HTTP client implements. Declare the mapper '
          'as an abstract class of its own.',
      'a mapper has no stereotype':
          '@Mapper on ComponentMapper: @Mapper makes the bean, so the '
          'stereotype on it would make a second one. Remove the stereotype; '
          'the bean is named componentMapper (@Qualifier, @Primary and the '
          '@Conditional annotations apply).',
      'a mapper extends no mapper':
          '@Mapper on ChildMapper: it extends the mapper BaseMapper, so both '
          'beans would have the type BaseMapper and an injection of it would '
          'be ambiguous. Share the methods through a class without @Mapper, '
          'or through uses:.',
      'a mapper is not generic':
          '@Mapper on GenericMapper: a generic mapper cannot be a bean, whose '
          'type is one. Declare a mapper per type, without type parameters.',
      'a mapper is not sealed':
          '@Mapper on SealedMapper: a sealed class cannot be implemented '
          'outside its library, where the build writes the implementation. '
          'Remove `sealed`.',
      'a mapper is no configuration':
          '@Mapper on ConfiguredMapper: it has @MapperConfig too. Keep the '
          'shared options on a class of their own, named in @Mapper(config: '
          '...).',
      '@MappingTarget goes on a parameter':
          '@MappingTarget on the field Plain.post: it goes on a parameter of a '
          'mapping method (or of a @BeforeMapping, @AfterMapping, '
          '@TargetFactory or @MappingCondition method).',
      '@PropertyMapping goes on a mapper':
          '@PropertyMapping on Plain.toView: Plain has no @Mapper, so nothing '
          'reads it. Add @Mapper() to Plain, or remove @PropertyMapping.',
      'a condition returns bool':
          '@MappingCondition on Plain.notBool: a condition returns bool.',
      '@MappingConstructor goes on a constructor':
          '@MappingConstructor on Plain.build: it marks the constructor a '
          'mapping calls to make the class.',
      '@PropertyMapping goes on an abstract method':
          '@PropertyMapping on BodyMapper.toView: the method has a body, so '
          'the build does not write it and nothing reads @PropertyMapping. '
          'Make the method abstract, or remove @PropertyMapping.',
      'a lifecycle method has a body':
          '@BeforeMapping on BodyMapper.before: the method is abstract, so the '
          'build would have to write it. Give it a body.',
    },
  );

  problems(
    'the mapper class and its methods',
    '''
class Clock {}

class NotAConfig {}

@Mapper()
abstract class FieldMapper {
  @Autowired()
  late Clock clock;
}

@Mapper()
abstract class NamedOnlyMapper {
  NamedOnlyMapper.a();
  NamedOnlyMapper.b();
}

@Mapper()
abstract class OptionalMapper {
  OptionalMapper([String? prefix]);
}

@Mapper(config: NotAConfig)
abstract class ConfigMapper {}

@Mapper(uses: [SelfMapper])
abstract class SelfMapper {}

@Mapper()
abstract class MethodsMapper {
  T generic<T>(Post post);
  Future<PostView> later(Post post);
  PostView none();
  void lost(Post post);
  void twice(Post post, @MappingTarget() PostView a, @MappingTarget() PostView b);
  PostView unnamed(Post _);
}

@Mapper()
abstract class GetterMapper {
  String get name;
}

@Mapper()
abstract interface class BodyInterfaceMapper {
  PostView toView(Post post);
  String text(Post post) => post.title;
}

@Mapper(uses: [SecondMapper])
abstract class FirstMapper {}

@Mapper(uses: [FirstMapper])
abstract class SecondMapper {}
''',
    {
      'an injected field is no dependency of a mapper':
          '@Autowired on the field FieldMapper.clock: the build writes the '
          'implementation of FieldMapper, and nothing is injected into its '
          'methods. Remove @Autowired.',
      'the constructor the implementation calls':
          '@Mapper on NamedOnlyMapper: the generated implementation extends '
          'it, and it has several named constructors (a, b). Add an unnamed '
          'one, or keep one.',
      'an optional positional constructor parameter':
          '@Mapper on OptionalMapper: its constructor has the optional '
          'positional parameter prefix, which the generated constructor '
          'cannot forward after the beans it takes. Make it named or '
          'required.',
      'a config is a @MapperConfig':
          '@Mapper(config: NotAConfig) on ConfigMapper: NotAConfig has no '
          '@MapperConfig. Add @MapperConfig(...) to it.',
      'a mapper does not use itself':
          '@Mapper on SelfMapper lists itself in uses:; its own methods are '
          'used without it. Remove it.',
      'a generic method':
          'MethodsMapper.generic is generic, and the build writes one mapping '
          'per type. Declare a method for each type, without type parameters.',
      'a Future':
          'MethodsMapper.later returns Future<PostView>; a mapping runs at '
          'once. Return PostView.',
      'no source':
          'MethodsMapper.none has no source parameter, so there is nothing to '
          'map. Take the value to map (a parameter without @MappingTarget or '
          '@MappingContext).',
      'void without a target':
          'MethodsMapper.lost returns nothing and has no @MappingTarget() '
          'parameter, so its result would be lost. Return the target type, or '
          'mark the parameter to update with @MappingTarget().',
      'two targets':
          'MethodsMapper.twice has several @MappingTarget() parameters (a, b); '
          'an update has one target.',
      'a parameter without a name':
          'MethodsMapper.unnamed: a parameter has no name, and the mappings '
          'name the parameters. Name it.',
      'an abstract getter':
          '@Mapper on GetterMapper: name is an abstract getter, and the build '
          'writes mapping methods only. Give it a body, or make it a method.',
      'an interface with a method with a body':
          '@Mapper on BodyInterfaceMapper: an interface class is implemented, '
          'so its methods with a body (text) would have to be written again. '
          'Declare it `abstract class BodyInterfaceMapper`, whose '
          'implementation extends it.',
      'mappers that use each other':
          '@Mapper on FirstMapper: the mappers use each other (FirstMapper -> '
          'SecondMapper -> FirstMapper), so none can be made first. Move the '
          'methods they share into a mapper that uses neither.',
    },
  );

  problems(
    'properties',
    '''
@Mapper()
abstract class PropertyMapper {
  StatusView statusOf(Status status);

  @PropertyMapping(target: 'titel', source: 'title')
  PostView unknownTarget(Post post);

  @PropertyMapping(target: 'title', source: 'titel')
  PostView unknownSource(Post post);

  @PropertyMapping(target: 'title', source: 'title.length')
  PostView throughValue(Post post);

  @PropertyMapping(target: 'status', source: 'customer')
  PostView noConversion(Post post);

  @PropertyMapping(target: 'extra', ignore: true)
  Strict ignoredRequired(Post post);

  Strict unmappedRequired(Post post);

  @PropertyMapping(target: 'title', source: 'title', constant: 'x')
  PostView sourceAndConstant(Post post);

  @PropertyMapping(target: 'total', ignore: true, defaultValue: '1')
  PostView ignoredWithDefault(Post post);

  @PropertyMapping(target: 'comment', defaultValue: 'a', defaultExpression: "'b'")
  PostView twoDefaults(Post post);

  @PropertyMapping(target: 'publishedAt', expression: '#post.publishedAt', dateFormat: 'yyyy')
  PostView expressionWithFormat(Post post);

  @PropertyMapping(target: 'comment', constant: 'x', conditionExpression: 'true')
  PostView constantWithCondition(Post post);

  @PropertyMapping(target: 'id', source: 'id')
  @PropertyMapping(target: 'id', source: 'id')
  PostView duplicate(Post post);

  @PropertyMapping(target: 'title', source: 'title', qualifiedByName: ['shout'])
  PostView unknownQualifier(Post post);

  @PropertyMapping(target: 'customer.name', source: 'title')
  PostView nestedTarget(Post post);

  @PropertyMapping(target: 'title', source: 'note')
  PostView nullableIntoRequired(Post post);

  PostView nullResult(Post? post);

  Draft abstractTarget(Post post);

  Twice namedConstructors(Post post);

  Marked twoMarked(Post post);

  @PropertyMapping(target: 'id', source: 'id')
  PostView ambiguousSources(Post post, Receipt receipt);

  PostView ambiguousImplicit(Post post, Receipt receipt);

  @PropertyMapping(target: 'comment', source: 'note', conditionExpression: '#post.id')
  PostView conditionNotBool(Post post);

  @PropertyMapping(target: 'comment', source: 'note', conditionQualifiedByName: ['filled'])
  PostView unknownCondition(Post post);

  void updateValue(Post post, @MappingTarget() String target);

  Receipt updateWrongResult(Post post, @MappingTarget() PostView target);

  @PropertyMapping(target: 'money', source: 'money', nullValuePropertyMappingStrategy: NullValuePropertyMappingStrategy.setToDefault)
  void noEmptyValue(Bill bill, @MappingTarget() Tally tally);
}
''',
    {
      'an unknown target, with the closest name':
          "PropertyMapper.unknownTarget: @PropertyMapping(target: 'titel'): "
          "PostView has no property titel to set; did you mean 'title'? "
          'Properties: id, title, total, status, publishedAt, comment.',
      'an unknown source, with the closest name':
          "PropertyMapper.unknownSource, target property 'title': source "
          "'titel': Post has no property titel; did you mean 'title'? "
          'Properties: id, title, total, status, customer, note, tags, '
          'publishedAt.',
      'a path through a value':
          "PropertyMapper.throughValue, target property 'title': source "
          "'title.length': post.title is a String, which has no property "
          'length.',
      'no conversion':
          "PropertyMapper.noConversion, target property 'status': the source "
          'post.customer (Customer): no conversion from Customer to '
          'StatusView?. Declare a method `StatusView map(Customer value)` in '
          'the mapper (or in a mapper of uses:), or map it with an '
          'expression.',
      'a required constructor parameter is not ignored':
          "PropertyMapper.ignoredRequired, target property 'extra': Strict "
          'requires extra (a String) in its constructor, so it cannot be '
          'ignored. Map it, or make the parameter optional or nullable.',
      'a required constructor parameter nothing fills':
          "PropertyMapper.unmappedRequired, target property 'extra': Strict "
          'requires extra (a String) in its constructor, and no source '
          "property has that name. Map it: @PropertyMapping(target: 'extra', "
          "source: '...'), or with a constant, defaultValue or expression.",
      'a source and a constant':
          "PropertyMapper.sourceAndConstant: @PropertyMapping(target: 'title') "
          'sets both source and constant, which exclude each other. Keep one.',
      'an ignored target with a value':
          'PropertyMapper.ignoredWithDefault: @PropertyMapping(target: '
          "'total') sets ignore and defaultValue: an ignored target gets no "
          'value. Remove ignore or the others.',
      'two defaults':
          'PropertyMapper.twoDefaults: '
          "@PropertyMapping(target: 'comment') sets both defaultValue and "
          'defaultExpression, which exclude each other. Keep one.',
      'an expression with a format':
          'PropertyMapper.expressionWithFormat: @PropertyMapping(target: '
          "'publishedAt') sets both expression and dateFormat, which exclude "
          'each other. Keep one.',
      'a constant with a condition':
          'PropertyMapper.constantWithCondition: @PropertyMapping(target: '
          "'comment') sets both constant and conditionExpression, which "
          'exclude each other. Keep one.',
      'two mappings of a target':
          "PropertyMapper.duplicate: two @PropertyMapping of target 'id'. Keep "
          'one.',
      'an unknown qualifiedByName':
          "PropertyMapper.unknownQualifier, target property 'title': "
          "qualifiedByName 'shout': no method of the mapper or of the classes "
          "it uses carries @NamedMapping('shout').",
      'a nested target':
          'PropertyMapper.nestedTarget: @PropertyMapping(target: '
          "'customer.name'): a target is a property of PostView, not a path. "
          'Map the nested object with a method of its own, which this method '
          'calls for the property.',
      'a nullable source into a required parameter':
          "PropertyMapper.nullableIntoRequired, target property 'title': the "
          'source post.note may be null, and the constructor of PostView '
          'needs a String for title. Give it a defaultValue or '
          'defaultExpression, make the parameter nullable, or map a source '
          'that is never null.',
      'null for a result that is not nullable':
          'PropertyMapper.nullResult: post may be null, and then the method '
          'returns null (nullValueMappingStrategy returnNull), but it returns '
          'PostView. Return PostView?, make the source non-null, or set '
          'nullValueMappingStrategy: NullValueMappingStrategy.returnDefault.',
      'an abstract target':
          'PropertyMapper.abstractTarget: Draft is abstract, so a mapping '
          'cannot make one. Return a class that can be made, or add a '
          '@TargetFactory() method returning Draft to the mapper.',
      'named constructors only':
          'PropertyMapper.namedConstructors: Twice has several constructors '
          '(Twice.first(), Twice.second()) and none is unnamed, so the mapping '
          'does not know which to call. Mark one @MappingConstructor().',
      'two marked constructors':
          'PropertyMapper.twoMarked: Marked has several constructors marked '
          '@MappingConstructor(): Marked.first(), Marked.second(). Keep one.',
      'a path two sources have':
          "PropertyMapper.ambiguousSources, target property 'id': source 'id': "
          'post and receipt both have id. Prefix it with the parameter: '
          "'post.id'.",
      'a property two sources have':
          "PropertyMapper.ambiguousImplicit, target property 'id': the "
          'sources post.id and receipt.id both give id. Choose one: '
          "@PropertyMapping(target: 'id', source: 'post.id').",
      'a condition that is no bool':
          "PropertyMapper.conditionNotBool, target property 'comment': "
          "conditionExpression '#post.id' gives int, not bool.",
      'an unknown condition':
          "PropertyMapper.unknownCondition, target property 'comment': "
          "conditionQualifiedByName 'filled': no @MappingCondition() method "
          'with those @NamedMapping names takes a String.',
      'an update of a value':
          'PropertyMapper.updateValue: the @MappingTarget target is a String, '
          'which has no properties to set. Update a class with setters (or a '
          'List, Set or Map).',
      'an update returning another type':
          'PropertyMapper.updateWrongResult: an update returns its '
          '@MappingTarget target, a PostView, or nothing (void); it returns '
          'Receipt.',
      'a default for a type without one':
          "PropertyMapper.noEmptyValue, target property 'money': "
          'nullValuePropertyMappingStrategy setToDefault: Money has no empty '
          'value (no constructor without arguments). Give a defaultValue or '
          'defaultExpression, or choose another strategy.',
    },
  );

  problems(
    'expressions and constants',
    r'''
@Component()
class Labels {
  String label() => 'L';
}

@Mapper()
abstract class ValueMapper {
  @PropertyMapping(target: 'comment', expression: '#post.titel')
  PostView unknownProperty(Post post);

  @PropertyMapping(target: 'comment', expression: '@missing.name')
  PostView unknownBean(Post post);

  @PropertyMapping(target: 'comment', expression: 'T(Math).max(1, 2)')
  PostView interpreted(Post post);

  @PropertyMapping(target: 'comment', expression: r"'${app.name}'")
  PostView quotedPlaceholder(Post post);

  @PropertyMapping(target: 'publishedAt', expression: '@labels')
  PostView expressionType(Post post);

  @PropertyMapping(target: 'title', expression: '#post.note')
  PostView nullableExpression(Post post);

  @PropertyMapping(target: 'id', constant: 'abc')
  PostView badConstant(Post post);

  @PropertyMapping(target: 'status', constant: 'payed')
  PostView badEnumConstant(Post post);

  @PropertyMapping(target: 'total', source: 'total', numberFormat: '0.0.0')
  PostView badPattern(Post post);

  @PropertyMapping(target: 'total', source: 'total', numberFormat: "#,##0.00'")
  PostView unclosedNumberQuote(Post post);

  @PropertyMapping(target: 'comment', source: 'publishedAt', dateFormat: "yyyy-'MM")
  PostView unclosedDateQuote(Post post);

  @PropertyMapping(target: 'comment', source: 'publishedAt', dateFormat: 'qqq')
  PostView unknownDateLetter(Post post);

  @PropertyMapping(target: 'publishedAt', constant: '2026', dateFormat: "yyyy'")
  PostView constantWithBadDateFormat(Post post);

  @PropertyMapping(target: 'id', constant: '5', numberFormat: "0'")
  PostView constantWithBadNumberFormat(Post post);
}
''',
    {
      'an unknown property of an expression':
          "ValueMapper.unknownProperty, target property 'comment': expression "
          "'#post.titel': No property 'titel' on type 'Post'; did you mean "
          "'title'?",
      'an unknown bean':
          "ValueMapper.unknownBean, target property 'comment': expression "
          "'@missing.name': ",
      'an expression only the interpreter runs':
          "ValueMapper.interpreted, target property 'comment': expression "
          "'T(Math).max(1, 2)': the build compiles a mapper's expressions, "
          'and it cannot compile',
      'a placeholder in a text literal':
          "ValueMapper.quotedPlaceholder, target property 'comment': "
          r"expression ''${app.name}'': the placeholder ${app.name} is "
          'inside a text literal, where it stays as written. Write it '
          r"outside the quotes: ${app.name} + 'suffix'.",
      'an expression of another type':
          "ValueMapper.expressionType, target property 'publishedAt': "
          "expression '@labels' gives Labels, and the target is a "
          'DateTime?, with no conversion between them. Make the expression '
          'give a DateTime?.',
      'a nullable expression for a required value':
          "ValueMapper.nullableExpression, target property 'title': expression "
          "'#post.note' gives String?, which may be null, and the target is a "
          "String. Give a value for null in the expression: '... ?: "
          "<value>'.",
      'a constant the type cannot hold':
          "ValueMapper.badConstant, target property 'id': constant 'abc' "
          'cannot be an int: Invalid radix-10 number.',
      'an unknown enum constant, with the closest name':
          "ValueMapper.badEnumConstant, target property 'status': constant "
          "'payed' cannot be a StatusView: StatusView has no such value; did "
          "you mean 'paid'? Values: open, paid, cancelled, archived.",
      'a pattern the formats refuse':
          "ValueMapper.badPattern, target property 'total': the numberFormat "
          "'0.0.0' is no pattern: ",
      'a numberFormat with an unclosed quote':
          "ValueMapper.unclosedNumberQuote, target property 'total': the "
          "numberFormat '#,##0.00'' is no pattern: Unterminated quote in "
          "'#,##0.00''.",
      'a dateFormat with an unclosed quote':
          "ValueMapper.unclosedDateQuote, target property 'comment': the "
          "dateFormat 'yyyy-'MM' is no pattern: unclosed quote.",
      'a dateFormat with a letter the format does not know':
          "ValueMapper.unknownDateLetter, target property 'comment': the "
          "dateFormat 'qqq' is no pattern: unsupported pattern letter 'q'.",
      'a constant with a dateFormat that is no pattern':
          'ValueMapper.constantWithBadDateFormat, target property '
          "'publishedAt': the dateFormat 'yyyy'' is no pattern: unclosed "
          'quote.',
      'a constant with a numberFormat that is no pattern':
          "ValueMapper.constantWithBadNumberFormat, target property 'id': the "
          "numberFormat '0'' is no pattern: Unterminated quote in '0''.",
    },
  );

  problems(
    'the options of a method',
    '''
@Mapper()
abstract class OptionMapper {
  @BeanMapping(ignoreByDefault: true)
  @PropertyMapping(target: 'id', source: 'id')
  Strict unlistedRequired(Post post);

  @BeanMapping(qualifiedByName: ['blnk'])
  Tally unknownBeanQualifier(Bill bill);

  @TargetFactory()
  @NamedMapping('blank')
  Tally blankTally() => Tally();
}
''',
    {
      'ignoreByDefault and a required constructor parameter':
          "OptionMapper.unlistedRequired, target property 'extra': Strict "
          'requires extra (a String) in its constructor, and '
          '@BeanMapping(ignoreByDefault: true) maps only the targets of the '
          "method's @PropertyMappings. Add @PropertyMapping(target: 'extra', "
          '...), or make the parameter optional or nullable.',
      'a qualifiedByName of the method no factory or lifecycle method '
              'carries':
          'OptionMapper.unknownBeanQualifier: @BeanMapping(qualifiedByName: '
          "'blnk'): no @TargetFactory(), @BeforeMapping() or @AfterMapping() "
          'method of the mapper or of the classes it uses carries '
          "@NamedMapping('blnk'); did you mean 'blank'? Named: blank.",
    },
  );

  group('a type name the library imports twice', () {
    test('fails with the import to hide it in', () async {
      final build = await buildMappers(
        '''
import 'orders.dart';

@Mapper()
abstract class OrderMapper {
  OrderView toView(Order order);
}
''',
        extra: {
          'lib/src/orders.dart': '''
class Order {
  Order(this.id);
  final int id;
}

class OrderView {
  OrderView(this.id);
  final int id;
}
''',
        },
      );
      expect(build.succeeded, isFalse);
      expect(
        build.errors,
        contains(
          'Parameter order of method OrderMapper.toView has the type Order, '
          'which package:pkg/src/service.dart imports from '
          'package:spring_core_dart/spring_core_dart.dart and '
          'package:pkg/src/orders.dart, so Dart cannot tell which one it is. '
          'Hide it in the import that does not mean it: import '
          "'package:spring_core_dart/spring_core_dart.dart' hide Order; (or "
          'import that library with a prefix).',
        ),
      );
    });

    test('each method is reported once, however many checks find the '
        'type', () async {
      final build = await buildMappers(
        '''
import 'orders.dart';

@Mapper()
abstract class OrderMapper {
  OrderView toView(Order order);
  Order fromView(OrderView view);
  OrderView merge(Order order, int extra);
}
''',
        extra: {
          'lib/src/orders.dart': '''
class Order {
  Order(this.id);
  final int id;
}

class OrderView {
  OrderView(this.id);
  final int id;
}
''',
        },
      );
      expect(build.succeeded, isFalse);
      int count(String text) => text.allMatches(build.errors).length;
      expect(count('Parameter order of method OrderMapper.toView has'), 1);
      expect(count('Method OrderMapper.fromView returns the type Order'), 1);
      expect(count('Parameter order of method OrderMapper.merge has'), 1);
      expect(build.errors, startsWith('3 problems in this build:'));
    });
  });

  problems(
    'enums',
    '''
@Mapper()
abstract class StatusMapper {
  @ValueMapping(source: 'opened', target: 'open')
  StatusView unknownSource(Status status);

  @ValueMapping(source: 'cancelled', target: 'archive')
  StatusView unknownTarget(Status status);

  @ValueMapping(source: 'open', target: 'paid')
  @ValueMapping(source: 'open', target: 'archived')
  StatusView twice(Status status);

  Status unmapped(StatusView status);

  @ValueMapping(source: MappingConstants.anyRemaining, target: 'open')
  @ValueMapping(source: MappingConstants.anyUnmapped, target: 'open')
  StatusView bothRemaining(Status status);

  @ValueMapping(source: 'cancelled', target: MappingConstants.nullValue)
  StatusView nullConstant(Status status);

  @ValueMapping(source: 'open', target: 'open')
  CustomerView notAnEnum(Customer customer);
}
''',
    {
      'an unknown source constant':
          "StatusMapper.unknownSource: @ValueMapping(source: 'opened'): Status "
          "has no such constant; did you mean 'open'? Constants: open, paid, "
          'cancelled.',
      'an unknown target constant':
          "StatusMapper.unknownTarget: @ValueMapping(target: 'archive'): the "
          "target has no such constant; did you mean 'archived'? Constants: "
          'open, paid, cancelled, archived.',
      'a source mapped twice':
          "StatusMapper.twice: two @ValueMapping of source 'open'. Keep one.",
      'constants without a target':
          'StatusMapper.unmapped: the constants archived of StatusView have no '
          'constant of that name in Status. Map them with '
          "@ValueMapping(source: 'archived', target: '...'), or map every "
          'remaining one with '
          '@ValueMapping(source: MappingConstants.anyRemaining, target: '
          "'...').",
      'both kinds of remaining constants':
          'StatusMapper.bothRemaining: @ValueMapping with <ANY_REMAINING> and '
          '<ANY_UNMAPPED>; keep one, they both map the remaining constants.',
      'null for a result that is not nullable':
          'StatusMapper.nullConstant: some values map to null (<NULL>, or a '
          'null source without @ValueMapping(source: '
          'MappingConstants.nullValue, ...)), and the method returns '
          'StatusView. Return StatusView?, or map them to a constant.',
      '@ValueMapping on a method of no enum':
          'StatusMapper.notAnEnum: @ValueMapping maps the constants of an enum '
          '(or text to and from one), and the method maps Customer to '
          'CustomerView. Remove it, or map an enum.',
    },
  );

  problems(
    'inherited configuration and the methods a value goes through',
    '''
@Mapper()
abstract class InheritingMapper {
  StatusView statusOf(Status status);

  @PropertyMapping(target: 'total', source: 'total')
  PostView first(Post post);

  @PropertyMapping(target: 'total', source: 'total')
  PostView second(Post post);

  @InheritConfiguration()
  CustomerView fitsNone(Customer customer);

  @InheritConfiguration()
  PostView fitsSeveral(Post post);

  @InheritConfiguration(name: 'frist')
  PostView unknownName(Post post);

  @InheritConfiguration(name: 'statusOf')
  PostView wrongTypes(Post post);

  @InheritConfiguration(name: 'loopB')
  PostView loopA(Post post);

  @InheritConfiguration(name: 'loopA')
  PostView loopB(Post post);
}

@Mapper()
abstract class AmbiguousMapper {
  StatusView statusOf(Status status);
  StatusView otherStatusOf(Status status);
  PostView toView(Post post);
}
''',
    {
      'no method to inherit from':
          'InheritingMapper.fitsNone: @InheritConfiguration, and no other '
          'mapping method maps Customer to CustomerView. Remove it, or declare '
          'that method.',
      'several methods to inherit from':
          'InheritingMapper.fitsSeveral: @InheritConfiguration, and several '
          'methods fit: first, second, unknownName, wrongTypes, loopA, loopB. '
          "Choose one: @InheritConfiguration(name: 'first').",
      'an unknown method name':
          "InheritingMapper.unknownName: @InheritConfiguration(name: 'frist'): "
          'the mapper has no mapping method of that name; did you mean '
          "'first'?",
      'a method of other types':
          'InheritingMapper.wrongTypes: @InheritConfiguration(name: '
          "'statusOf'): statusOf maps Status to StatusView, which does not fit "
          'Post to PostView.',
      'a loop':
          'InheritingMapper.loopA inherits its configuration from itself, '
          'through @InheritConfiguration. Break the loop.',
      'a loop, from its other end':
          'InheritingMapper.loopB inherits its configuration from itself, '
          'through @InheritConfiguration. Break the loop.',
      'two methods for one value':
          "AmbiguousMapper.toView, target property 'status': several methods "
          'map Status to StatusView?: AmbiguousMapper.statusOf, '
          'AmbiguousMapper.otherStatusOf. Name one with @NamedMapping and '
          'choose it with qualifiedByName, or remove the others.',
    },
  );

  group('unmapped properties', () {
    const mapper = '''
@Mapper(%OPTIONS%)
abstract class ViewMapper {
  PostView toView(Post post);
}
''';

    test('a target property nothing fills is a warning by default', () async {
      final build = await buildMappers(mapper.replaceAll('%OPTIONS%', ''));
      expect(build.errors, isEmpty);
      const warning =
          'ViewMapper.toView: unmapped target properties of PostView: '
          "comment. Map them with @PropertyMapping(target: 'comment', ...), "
          "ignore them with @PropertyMapping(target: 'comment', ignore: "
          'true), or set unmappedTargetPolicy: ReportingPolicy.ignore.';
      expect(build.warnings, [warning]);
    });

    test('unmappedTargetPolicy error fails the build', () async {
      final build = await buildMappers(
        mapper.replaceAll(
          '%OPTIONS%',
          'unmappedTargetPolicy: ReportingPolicy.error',
        ),
      );
      expect(
        build.errors,
        contains(
          'ViewMapper.toView: unmapped target properties of PostView: '
          'comment.',
        ),
      );
    });

    test('unmappedTargetPolicy ignore says nothing', () async {
      final build = await buildMappers(
        mapper.replaceAll(
          '%OPTIONS%',
          'unmappedTargetPolicy: ReportingPolicy.ignore',
        ),
      );
      expect(build.errors, isEmpty);
      expect(build.warnings, isEmpty);
    });

    test('a source property nothing reads is reported when asked', () async {
      final build = await buildMappers(
        mapper.replaceAll(
          '%OPTIONS%',
          'unmappedTargetPolicy: ReportingPolicy.ignore, '
              'unmappedSourcePolicy: ReportingPolicy.warn',
        ),
      );
      expect(build.errors, isEmpty);
      const warning =
          'ViewMapper.toView: unmapped source properties of Post (post): '
          'customer, note, tags. Map them, list them in '
          "@BeanMapping(ignoreUnmappedSourceProperties: ['customer']), or set "
          'unmappedSourcePolicy: ReportingPolicy.ignore.';
      expect(build.warnings, [warning]);
    });

    test(
      '@BeanMapping(ignoreByDefault: true) sets only what is mapped',
      () async {
        final build = await buildMappers('''
@Mapper()
abstract class ViewMapper {
  @BeanMapping(ignoreByDefault: true)
  @PropertyMapping(target: 'id', source: 'id')
  @PropertyMapping(target: 'title', source: 'title')
  PostView toView(Post post);
}
''');
        expect(build.errors, isEmpty);
        expect(build.warnings, isEmpty);
      },
    );
  });
}
