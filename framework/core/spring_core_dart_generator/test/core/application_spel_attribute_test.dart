// An annotation of the application's own whose fields hold SpEL
// (`@SpelAttribute`), as tool/spel_attribute_checks runs it: the build
// compiles its expressions on every proxied member with the member's types,
// with no marker on the annotation; a misspelled name is a build error;
// `@BeanMethodAnnotation()` lists the methods in
// `BeanDefinition.annotatedMethods`, whose `IntrospectedMethod` holds the
// expressions no proxy evaluates, those of a bean the build prunes the
// proxy of included; `spring.expression.compiler.mode: off` writes no
// compiled form, keeps the checks, and the aspect interprets.
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/generated_app.dart';
import '../support/spring_builder.dart';

const _annotations = '''
class KeepWhereRoot {
  const KeepWhereRoot(this.filterObject);
  final Object? filterObject;
}

class KeepWhere {
  const KeepWhere(String this.result) : arguments = null, elementsOf = null;
  const KeepWhere.arguments(String this.arguments, {this.elementsOf})
    : result = null;

  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.resultElement},
  )
  final String? result;

  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.argumentElement},
    elementsOf: 'elementsOf',
  )
  final String? arguments;

  final String? elementsOf;
}

@BeanMethodAnnotation()
class Audited {
  const Audited({this.condition, this.unless});

  @SpelAttribute()
  final String? condition;

  @SpelAttribute(variables: {'result': SpelValue.result})
  final String? unless;
}

class Item {
  const Item(this.id, {this.active = true});
  final String id;
  final bool active;
}

class Note {
  const Note(this.text, {this.active = true});
  final String text;
  final bool active;
}

class Receipt {
  const Receipt({this.declined = false});
  final bool declined;
}
''';

// A library build of [source] (every proxy written), with the annotations;
// [configuration] is its `application.yml`.
Future<({bool succeeded, String errors, String output})> _build(
  String source, {
  String? configuration,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$coreImport$_annotations$source',
    'lib/resources/application.yml': ?configuration,
  }, proxyMode: ProxyMode.all);
  return (
    succeeded: result.succeeded,
    errors: result.errors.join('\n'),
    output: result.succeeded ? normalize(moduleText(result)) : '',
  );
}

// [output] from the description of the annotated method [method] of
// [bean] to what comes after it: the next method, the proxy, the next
// bean.
String _introspectedMethod(String output, String bean, String method) {
  final start = output.indexOf("IntrospectedMethod<$bean>(r'$method'");
  expect(start, isNot(-1), reason: '$bean.$method is no annotated method');
  final ends = [
    for (final next in ['IntrospectedMethod<', 'aopProxy:', 'BeanDefinition<'])
      if (output.indexOf(next, start + 1) case final end when end != -1) end,
  ];
  return output.substring(
    start,
    ends.isEmpty ? output.length : ends.reduce((a, b) => a < b ? a : b),
  );
}

const _shop = '''
@Service()
class Items {
  @KeepWhere('filterObject.active')
  List<Item> all() => const [];

  @KeepWhere.arguments('filterObject.active')
  List<String> ship(List<Item> items) => const [];

  @KeepWhere.arguments('filterObject.active', elementsOf: 'notes')
  List<String> merge(List<Item> items, List<Note> notes) => const [];
}

@Service()
class Payments {
  @Audited(condition: '#amount > 1000', unless: '#result.declined')
  Receipt pay(String account, int amount) => const Receipt();
}
''';

void main() {
  group("an annotation of the application's own", () {
    test('is compiled on every proxied member with its types, with no '
        'marker on the annotation', () async {
      final result = await _build(_shop);
      expect(result.errors, isEmpty);
      final output = result.output;
      for (final code in [
        "CompiledExpression(KeepWhere, r'result', r'filterObject.active'",
        "CompiledExpression(KeepWhere, r'arguments', r'filterObject.active'",
        "CompiledExpression(Audited, r'condition', r'#amount > 1000'",
        "CompiledExpression(Audited, r'unless', r'#result.declined'",
        // An element of the result, of the only collection argument, of
        // the argument elementsOf names.
        '(input.element as Item).active',
        '(input.element as Note).active',
        '(input.arguments[1] as int).compareTo(1000) > 0',
        '(input.result as Receipt).declined',
      ]) {
        expect(output, contains(normalize(code)), reason: code);
      }
    });

    test('a misspelled member is a build error with a suggestion', () async {
      final result = await _build('''
@Service()
class Items {
  @KeepWhere('filterObject.activ')
  List<Item> all() => const [];
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            '@KeepWhere on Items.all: the result expression '
            "'filterObject.activ' is invalid",
          ),
          contains("did you mean 'active'?"),
        ),
      );
    });

    test('a misspelled argument is a build error, each in the one '
        'report', () async {
      final result = await _build('''
@Service()
class Payments {
  @Audited(condition: '#amout > 1000')
  Receipt pay(String account, int amount) => const Receipt();

  @Audited(unless: '#result.declinde')
  Receipt refund(String account, int amount) => const Receipt();
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            '@Audited on Payments.pay: the condition expression '
            "'#amout > 1000' is invalid",
          ),
          contains(
            '@Audited on Payments.refund: the unless expression '
            "'#result.declinde' is invalid",
          ),
        ),
      );
    });

    test('@BeanMethodAnnotation() lists the methods in annotatedMethods; '
        "a proxied member's expressions are the proxy's", () async {
      final result = await _build(_shop);
      expect(result.errors, isEmpty);
      final output = result.output;
      // KeepWhere has no marker: Items has no annotated methods.
      expect(output, isNot(contains('IntrospectedMethod<Items>')));
      expect(
        _introspectedMethod(output, 'Payments', 'pay'),
        isNot(contains('CompiledExpression(')),
      );
    });

    test('the expressions of a bean whose proxy the build prunes go to its '
        'IntrospectedMethod', () async {
      final output = await generateApplication('''
$_annotations
@Aspect()
@Component()
class AuditAspect {
  @Around('@annotation(Audited) && !within(Ledger)')
  Object? audit(ProceedingJoinPoint call) => call.proceed();
}

@Service()
class Payments {
  @Audited(condition: '#amount > 1000')
  Receipt pay(String account, int amount) => const Receipt();
}

@Service()
class Ledger {
  @Audited(condition: '#amount > 1000', unless: "#result == 'skipped'")
  String post(String account, int amount) => 'posted';
}
''');
      // No pointcut matches Ledger: no proxy class, no signature.
      expect(output, contains('AopProxyFactory.pruned('));
      final post = _introspectedMethod(output, 'Ledger', 'post');
      expect(
        post,
        allOf(
          contains(
            normalize(
              "CompiledExpression(Audited, r'condition', r'#amount > 1000'",
            ),
          ),
          contains(
            normalize("CompiledExpression(Audited, r'unless', \"#result =="),
          ),
        ),
      );
      // Payments keeps its proxy, which evaluates them.
      expect(
        _introspectedMethod(output, 'Payments', 'pay'),
        isNot(contains('CompiledExpression(')),
      );
    });

    test('the expressions of a member the pruned proxy leaves out go to '
        'its IntrospectedMethod', () async {
      final output = await generateApplication('''
$_annotations
@Aspect()
@Component()
class AuditAspect {
  @Around('execution(* Ledger.pay(..))')
  Object? audit(ProceedingJoinPoint call) => call.proceed();
}

@Service()
class Ledger {
  @Audited(condition: '#amount > 1000')
  Receipt pay(String account, int amount) => const Receipt();

  @Audited(condition: '#amount > 5000')
  String post(String account, int amount) => 'posted';
}
''');
      expect(
        _introspectedMethod(output, 'Ledger', 'pay'),
        isNot(contains('CompiledExpression(')),
      );
      expect(
        _introspectedMethod(output, 'Ledger', 'post'),
        contains(
          normalize(
            "CompiledExpression(Audited, r'condition', r'#amount > 5000'",
          ),
        ),
      );
    });

    test('with spring.expression.compiler.mode: off nothing is compiled, '
        'and a misspelled name is still a build error', () async {
      const off = 'spring:\n  expression:\n    compiler:\n      mode: off\n';
      final result = await _build(_shop, configuration: off);
      expect(result.errors, isEmpty);
      expect(result.output, isNot(contains('CompiledExpression(')));
      final misspelled = await _build('''
@Service()
class Items {
  @KeepWhere('filterObject.activ')
  List<Item> all() => const [];
}
''', configuration: off);
      expect(misspelled.errors, contains("did you mean 'active'?"));
    });

    for (final (mode, answer) in [
      ('mixed', 'compiled'),
      ('off', 'interpreted'),
    ]) {
      test(
        'an aspect evaluates it with compiler mode $mode: $answer',
        () async {
          final result = await runGeneratedApp({
            'lib/resources/application.yml':
                'spring:\n  main:\n    banner-mode: off\n'
                '  expression:\n    compiler:\n      mode: $mode\n',
            'lib/shop.dart': _application,
            'bin/main.dart': _runner,
          });
          expect(result, {
            'all': ['a-1', 'a-3'],
            'ship': ['s-1'],
            'answers': List.filled(5, answer),
          });
        },
        tags: ['integration'],
      );
    }
  });
}

// An application with an aspect that applies @KeepWhere: by the compiled
// form when there is one, else by the interpreter, recording which.
const _application =
    '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

$_annotationsOfTheApp

@Introspected()
class Item {
  const Item(this.id, {this.active = true});
  final String id;
  final bool active;
}

@Component()
class Answers {
  final List<String> answers = [];
}

@Aspect()
@Component()
class KeepWhereAspect {
  KeepWhereAspect(this.introspector, this.answers);

  final Introspector introspector;
  final Answers answers;

  bool test(JoinPoint call, String attribute, String text, Object? element) {
    final compiled = call.signature.compiledExpression(
      KeepWhere,
      attribute,
      text,
    );
    final root = KeepWhereRoot(element);
    if (compiled != null) {
      answers.answers.add('compiled');
      return compiled.evaluate(SpelInput(call.args, root: root, element: element))
          == true;
    }
    answers.answers.add('interpreted');
    final context = StandardEvaluationContext(root)
      ..addPropertyAccessor(IntrospectionPropertyAccessor(introspector));
    return SpelExpressionParser().parseExpression(text).getValue(context) ==
        true;
  }

  @Around('@annotation(keep)')
  Object? keep(ProceedingJoinPoint call, KeepWhere keep) {
    if (keep.arguments case final text?) {
      final elements = call.args.single! as List;
      return call.proceed([
        elements.where((e) => test(call, 'arguments', text, e)).toList(),
      ]);
    }
    final elements = call.proceed()! as List;
    return elements.where((e) => test(call, 'result', keep.result!, e)).toList();
  }
}

@Service()
class Items {
  @KeepWhere('filterObject.active')
  List<Item> all() => const [Item('a-1'), Item('a-2', active: false), Item('a-3')];

  @KeepWhere.arguments('filterObject.active')
  List<String> ship(List<Item> items) => [for (final item in items) item.id];
}
''';

const _annotationsOfTheApp = '''
@Introspected()
class KeepWhereRoot {
  const KeepWhereRoot(this.filterObject);
  final Object? filterObject;
}

class KeepWhere {
  const KeepWhere(String this.result) : arguments = null;
  const KeepWhere.arguments(String this.arguments) : result = null;

  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.resultElement},
  )
  final String? result;

  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.argumentElement},
  )
  final String? arguments;
}
''';

const _runner = r'''
import 'dart:convert';

import 'package:pkg/shop.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) {
  final context = runApplication(args);
  final items = context.getBean<Items>();
  final all = [for (final item in items.all()) item.id];
  final ship = items.ship(const [Item('s-1'), Item('s-2', active: false)]);
  print('RESULT ${jsonEncode({
    'all': all,
    'ship': ship,
    'answers': context.getBean<Answers>().answers,
  })}');
  context.close();
}
''';
