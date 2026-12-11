// EvaluationContextExtension, the one way names are added to the
// framework's SpEL: what an extension gives, which extension answers a name
// several give (Spring Data's order: ids first, then the extensions sorted
// and asked from the last), what an extension cannot change, when the beans
// are read, the start check of what an extension declares with
// @SpelContributes, and the check a compiled expression makes of the order.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_core_dart/src/expression/root_names.dart';
import 'package:test/test.dart';

// The root of an expression: a request whose `path` is its own name.
final class Request {
  Request(this.path);

  final String path;
}

// A value an argument holds, whose `name` is its own.
final class Book {
  Book(this.name);

  final String name;
}

// The user of an extension's root object, read through its customize.
final class Account {
  Account(this.tenant);

  final String tenant;
}

final _requests = FunctionPropertyAccessor<Request>(
  getters: {'path': (request) => request.path},
);

final _books = FunctionPropertyAccessor<Book>(
  getters: {'name': (book) => book.name},
);

final _accounts = FunctionPropertyAccessor<Account>(
  getters: {'tenant': (account) => account.tenant},
);

// Gives what it is made with, and counts how often it is asked.
final class Given extends EvaluationContextExtension {
  Given(
    this.extensionId, {
    this._properties = const {},
    this._functions = const {},
    this.root,
    this.variables = const {},
  });

  @override
  final String extensionId;

  final Map<String, Object?> _properties;
  final Map<String, Object> _functions;
  final Object? root;
  final Map<String, Object?> variables;

  int asked = 0;

  @override
  Map<String, Object?> get properties {
    asked++;
    return _properties;
  }

  @override
  Map<String, Object> get functions => _functions;

  @override
  Object? get rootObject => root;

  @override
  void customize(StandardEvaluationContext context) {
    context
      ..addPropertyAccessor(_accounts)
      ..addPropertyAccessor(_books);
    variables.forEach(context.setVariable);
  }
}

// A Given with an order of its own.
final class OrderedGiven extends Given implements Ordered {
  OrderedGiven(super.extensionId, this.order, {super.properties});

  @override
  final int order;
}

// A Given sorted before every Ordered one.
final class PriorityGiven extends Given implements PriorityOrdered {
  PriorityGiven(super.extensionId, this.order, {super.properties});

  @override
  final int order;
}

Object? evaluate(
  String expression,
  List<EvaluationContextExtension> extensions, {
  Object? root,
  Set<String> rootNames = const {},
  Map<String, Object?> variables = const {},
}) {
  final context = StandardEvaluationContext(root ?? const <Object?>[])
    ..addPropertyAccessor(_requests);
  variables.forEach(context.setVariable);
  applyEvaluationContextExtensions(context, extensions, rootNames: rootNames);
  return SpelExpressionParser().parseExpression(expression).getValue(context);
}

void main() {
  group('applyEvaluationContextExtensions', () {
    test('properties, functions and the root object give bare names, and '
        'the id reaches one extension alone', () {
      final time = Given(
        'time',
        properties: {'year': 2026},
        functions: {'twice': (int value) => value * 2},
        root: Account('acme'),
      );
      expect(evaluate('year', [time]), 2026);
      expect(evaluate('twice(21)', [time]), 42);
      expect(evaluate('tenant', [time]), 'acme');
      expect(evaluate('time.year + 1', [time]), 2027);
      expect(evaluate('#root.year', [time]), 2026);
    });

    test('of two extensions that give a name, the one sorted later answers '
        'it: Spring reverses the sorted extensions; the id reaches one '
        'alone', () {
      final first = Given('first', properties: {'name': 'one'});
      final also = Given('also', properties: {'name': 'two'});
      final second = Given('second', root: Account('two'));
      final named = Given('named', properties: {'tenant': 'acme'});
      expect(evaluate('name', [first, also]), 'two');
      expect(evaluate('name', [also, first]), 'one');
      expect(evaluate('first.name', [first, also]), 'one');
      expect(evaluate('also.name', [also, first]), 'two');
      // A root object's property and a property of another extension.
      expect(evaluate('tenant', [second, named]), 'acme');
      expect(evaluate('tenant', [named, second]), 'two');
      expect(evaluate('second.tenant', [second, named]), 'two');
      expect(evaluate('named.tenant', [named, second]), 'acme');
      expect(evaluate('#root.name', [first, second]), 'one');
    });

    test('the extensions are sorted by PriorityOrdered and Ordered first, '
        'the others after them in their place', () {
      final early = OrderedGiven('early', 1, properties: {'name': 'early'});
      final late = OrderedGiven('late', 2, properties: {'name': 'late'});
      final plain = Given('plain', properties: {'name': 'plain'});
      final priority = PriorityGiven(
        'priority',
        100,
        properties: {'name': 'priority'},
      );
      expect(evaluate('name', [late, early]), 'late');
      expect(evaluate('name', [early, late]), 'late');
      expect(evaluate('name', [plain, late, early]), 'plain');
      expect(evaluate('name', [late, priority]), 'late');
      expect(evaluate('name', [priority]), 'priority');
    });

    test('a function is the first extension asked that has one taking the '
        "call's arguments; the id reaches one alone", () {
      final once = Given(
        'once',
        functions: {'twice': (int value) => value * 2},
      );
      final again = Given(
        'again',
        functions: {'twice': (int value) => value * 10},
      );
      final other = Given(
        'other',
        functions: {'twice': (int value, int times) => value * times},
      );
      expect(evaluate('twice(2)', [once, again]), 20);
      expect(evaluate('twice(2)', [again, once]), 4);
      expect(evaluate('once.twice(2)', [once, again]), 4);
      expect(evaluate('twice(2)', [once, other]), 4);
      expect(evaluate('twice(2, 5)', [once, other]), 10);
    });

    test("an extension's id is the extension, before another extension's "
        'property of that name, whatever their order', () {
      final principal = Given('principal', properties: {'username': 'ada'});
      final security = Given('security', properties: {'principal': 'grace'});
      for (final extensions in [
        [principal, security],
        [security, principal],
      ]) {
        expect(evaluate('principal.username', extensions), 'ada');
        expect(evaluate('security.principal', extensions), 'grace');
        expect(
          evaluate('principal', extensions).toString(),
          'EvaluationContextExtension(principal)',
        );
      }
    });

    test("an extension's id that is a property it gives is the extension: "
        'the property is read through it', () {
      for (final tenant in [
        Given('tenant', properties: {'tenant': 'acme'}),
        Given('tenant', root: Account('acme')),
      ]) {
        expect(evaluate('tenant.tenant', [tenant]), 'acme');
        expect(
          evaluate('tenant', [tenant]).toString(),
          'EvaluationContextExtension(tenant)',
        );
      }
    });

    test("a name read through an id is that extension's alone: null when "
        'it does not give it and another one does, an error when none '
        'does', () {
      final first = Given('first', properties: {'name': 'one'});
      final second = Given('second', root: Account('two'));
      expect(evaluate('second.name', [first, second]), isNull);
      expect(
        () => evaluate('second.missing', [first, second]),
        throwsA(isA<SpelEvaluationException>()),
      );
    });

    test('two extensions of one id fail the lookup of a bare name, as '
        "Spring's Duplicate key; an expression that reads none is "
        'evaluated', () {
      final extensions = [
        Given('dup', properties: {'a': 1}),
        Given('dup', properties: {'b': 2}),
      ];
      final duplicate = throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('Duplicate key dup'),
            contains('Give each an id of its own'),
          ),
        ),
      );
      expect(() => evaluate('a', extensions), duplicate);
      expect(() => evaluate('dup.a', extensions), duplicate);
      expect(evaluate('1 + 1', extensions), 2);
    });

    test("a member of another value stays that value's", () {
      final names = Given('names', properties: {'name': 'extension'});
      expect(
        evaluate('#book.name', [names], variables: {'book': Book('dart')}),
        'dart',
      );
      expect(evaluate('name', [names]), 'extension');
    });

    test('the root names keep their meaning whatever an extension gives', () {
      final paths = Given('paths', properties: {'path': '/hidden'});
      final request = Request('/books');
      expect(
        evaluate('path', [paths], root: request, rootNames: {'path'}),
        '/books',
      );
      // Where the root's names are not kept, the extension answers first.
      expect(evaluate('path', [paths], root: request), '/hidden');
    });

    test('each extension is asked once per evaluation, at each one', () {
      final counted = Given('counted', properties: {'a': 1, 'b': 2});
      expect(evaluate('a + b + a', [counted]), 4);
      expect(counted.asked, 1);
      expect(evaluate('a', [counted]), 1);
      expect(counted.asked, 2);
    });

    test('customize adds variables and accessors to the context', () {
      final variables = Given(
        'variables',
        variables: {'limit': 10},
        root: Account('acme'),
      );
      expect(evaluate('#limit * 2', [variables]), 20);
      expect(evaluate("tenant + '-' + #limit", [variables]), 'acme-10');
    });

    test('an unknown name is still an error of the evaluation', () {
      expect(
        () => evaluate('missing', [Given('empty')]),
        throwsA(isA<SpelEvaluationException>()),
      );
    });

    test('no extension leaves the context as it was', () {
      final context = StandardEvaluationContext(const <Object?>[]);
      final accessors = context.propertyAccessors.length;
      applyEvaluationContextExtensions(context, const []);
      expect(context.propertyAccessors, hasLength(accessors));
    });
  });

  group('spelRootNames', () {
    List<String> names(String expression) => [
      for (final name in spelRootNames(
        SpelExpressionParser().parseRaw(expression).ast,
      ))
        if (name.member == null)
          '${name.name}${name.isMethod ? '/${name.arguments}' : ''}'
        else
          '${name.name}.${name.member}',
    ];

    test('the names read of the root itself, with the member after an id', () {
      expect(names("principal.username == #owner and hasRole('A')"), [
        'principal.username',
        'hasRole/1',
      ]);
      expect(names('security.principal'), ['security.principal']);
      expect(names('#root.tenant + #this.name'), ['tenant', 'name']);
      expect(names('a.b(c, d.e)'), ['a.b', 'c', 'd.e']);
      expect(names('#list.?[name == tenant]'), isEmpty);
      expect(names('#list.?[#root.tenant == name]'), ['tenant']);
      expect(names('#map[tenant] + #list[size()]'), ['size/0']);
      expect(names('{tenant: principal}'), ['principal']);
      expect(names('#fn(user) ?: T(String).valueOf(other) ?: @bean.x'), [
        'user',
        'other',
      ]);
    });
  });

  group('lazyEvaluationContextExtensions', () {
    test('reads the beans at the first read of the list, in their order, '
        'not when the list is made', () {
      final log = <String>[];
      late List<EvaluationContextExtension> extensions;
      final context = AnnotationConfigApplicationContext([
        BeanModule('m', [
          BeanDefinition<Object>(
            name: 'consumer',
            create: (r) {
              extensions = lazyEvaluationContextExtensions(
                r.provider<EvaluationContextExtension>(),
              );
              log.add('consumer');
              return Object();
            },
          ),
          BeanDefinition<Given>(
            name: 'second',
            types: const [Given, EvaluationContextExtension],
            lazy: true,
            order: 2,
            create: (_) {
              log.add('second');
              return Given('second');
            },
          ),
          BeanDefinition<Given>(
            name: 'first',
            types: const [Given, EvaluationContextExtension],
            lazy: true,
            order: 1,
            create: (_) {
              log.add('first');
              return Given('first');
            },
          ),
        ]),
      ])..refresh();
      expect(log, ['consumer']);
      expect([for (final e in extensions) e.extensionId], ['first', 'second']);
      expect(log, unorderedEquals(['consumer', 'first', 'second']));
      // Read once: a later read makes nothing.
      expect(extensions, hasLength(2));
      expect(log, hasLength(3));
      context.close();
    });
  });

  group('checkSpelContributions', () {
    test('returns the extension when it gives every declared name', () {
      final extension = Given(
        'all',
        properties: {'now': 1},
        functions: {'twice': (int value) => value * 2},
        root: Account('acme'),
        variables: {'limit': 10},
      );
      expect(
        checkSpelContributions(
          extension,
          const SpelContributes(
            names: {'now', 'twice', 'tenant'},
            variables: {'limit', 'twice'},
          ),
        ),
        same(extension),
      );
    });

    test('its id is a name it gives: an expression reaches the extension '
        'alone by it', () {
      final extension = Given('tenants', properties: {'tenant': 'acme'});
      expect(
        checkSpelContributions(
          extension,
          const SpelContributes(names: {'tenant', 'tenants'}),
        ),
        same(extension),
      );
      expect(evaluate('tenants.tenant', [extension]), 'acme');
    });

    test('a declared name or variable it does not give stops the start, '
        'every one named', () {
      expect(
        () => checkSpelContributions(
          Given('partial', properties: {'now': 1}),
          const SpelContributes(names: {'now', 'today'}, variables: {'limit'}),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('"partial"'),
              contains('today, #limit'),
              isNot(contains('now,')),
            ),
          ),
        ),
      );
    });

    test('an id that is a property it gives, of its own or of its root, '
        'is no problem: a bare id is the extension, as in Spring', () {
      for (final extension in [
        Given('tenant', properties: {'tenant': 'acme'}),
        Given('tenant', root: Account('acme')),
      ]) {
        expect(
          checkSpelContributions(
            extension,
            const SpelContributes(names: {'tenant'}),
          ),
          same(extension),
        );
      }
    });

    test('the members it declares on other classes are not checked', () {
      final extension = Given('members');
      expect(
        checkSpelContributions(
          extension,
          const SpelContributes(
            members: {
              Account: {'tenant'},
            },
          ),
        ),
        same(extension),
      );
    });
  });

  group('compiled expressions', () {
    test('run under the default operation limit only', () {
      expect(
        SpelParserConfiguration.withDefaults().allowsCompiledExpressions,
        isTrue,
      );
      expect(
        SpelParserConfiguration.builder()
            .maximumOperations(SpelParserConfiguration.defaultMaxOperations * 2)
            .build()
            .allowsCompiledExpressions,
        isTrue,
      );
      expect(
        SpelParserConfiguration.builder()
            .maximumOperations(SpelParserConfiguration.defaultMaxOperations - 1)
            .build()
            .allowsCompiledExpressions,
        isFalse,
      );
    });

    test('cannot wait for a Future', () {
      expect(SpelOperations.synchronous('text'), 'text');
      expect(SpelOperations.synchronous<Object?>(null), isNull);
      expect(
        () => SpelOperations.synchronous<Object>(Future<int>.syncValue(1)),
        throwsStateError,
      );
    });

    test('compare no value that holds a Future, at any depth', () {
      final nested = <Object?>[
        1,
        {'a': 'b'},
        <Object?>{null},
      ];
      expect(SpelOperations.futureFree(nested), same(nested));
      expect(SpelOperations.futureFree<Object?>(null), isNull);
      final cyclic = <Object?>[1];
      cyclic.add(cyclic);
      expect(SpelOperations.futureFree(cyclic), same(cyclic));
      for (final holding in <Object>[
        Future<int>.syncValue(1),
        [
          [Future<int>.syncValue(1)],
        ],
        {'key': Future<int>.syncValue(1)},
        {Future<int>.syncValue(1): 'value'},
      ]) {
        expect(() => SpelOperations.futureFree(holding), throwsStateError);
      }
    });

    test('find their own form in a signature by annotation, attribute and '
        'text', () {
      final key = CompiledExpression(
        Component,
        'value',
        '#p0',
        (input) => input.arguments[0],
      );
      final signature = MethodSignature.of(
        'find',
        const AopTarget('Books'),
        expressions: [key],
      );
      expect(signature.compiledExpression(Component, 'value', '#p0'), key);
      expect(signature.compiledExpression(Component, 'value', '#p1'), null);
      expect(signature.compiledExpression(Service, 'value', '#p0'), null);
      expect(key.evaluate(const SpelInput(['isbn'])), 'isbn');
    });

    test('read an extension of the input by its id', () {
      final input = SpelInput(const [], extensions: [Given('time')]);
      expect(input.extension('time').extensionId, 'time');
      expect(
        () => input.extension('missing'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('"missing"'),
          ),
        ),
      );
      final twice = SpelInput(
        const [],
        extensions: [Given('time'), Given('time')],
      );
      expect(
        () => twice.extension('time'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Duplicate key time'),
          ),
        ),
      );
    });

    test("read a root object's member only where Spring's lookup reads it "
        'there, else throw for the interpreter', () {
      final security = Given('security', root: Account('acme'));
      final tenants = Given('tenants', properties: {'tenant': 'other'});
      final rooted = Given('rooted', root: Account('other'));
      final functions = Given('functions', functions: {'f': (int a) => a});
      SpelInput input(List<EvaluationContextExtension> extensions) =>
          SpelInput(const [], extensions: extensions);
      final elsewhere = throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains("may read 'tenant' elsewhere"),
        ),
      );

      expect(
        input([security]).extensionFor('tenant', 'security'),
        same(security),
      );
      // Asked after it: the security extension answers first.
      expect(
        input([tenants, security]).extensionFor('tenant', 'security'),
        same(security),
      );
      // Asked before it, with the name or with a root of its own.
      expect(
        () => input([security, tenants]).extensionFor('tenant', 'security'),
        elsewhere,
      );
      expect(
        () => input([security, rooted]).extensionFor('tenant', 'security'),
        elsewhere,
      );
      // Its own property hides its root's.
      expect(
        () => input([
          Given('security', properties: {'tenant': 'own'}, root: Account('a')),
        ]).extensionFor('tenant', 'security'),
        elsewhere,
      );
      // An id is the extension.
      expect(
        () => input([
          security,
          Given('tenant'),
        ]).extensionFor('tenant', 'security'),
        elsewhere,
      );
      // Through its id, only its own name comes first.
      expect(
        input([security, tenants, Given('tenant')]).extensionFor(
          'tenant',
          'security',
          qualified: true,
        ),
        same(security),
      );
      // A function of another arity is no answer.
      expect(
        input([security, functions]).extensionFor(
          'f',
          'security',
          arguments: 2,
        ),
        same(security),
      );
      expect(
        () => input([security, functions]).extensionFor(
          'f',
          'security',
          arguments: 1,
        ),
        throwsStateError,
      );
      expect(
        () => input([tenants]).extensionFor('tenant', 'security'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('"security"'),
          ),
        ),
      );
    });
    test('read a property of an untyped value through the accessors of the '
        "advice's context, made once, and throw for the interpreter", () {
      var made = 0;
      StandardEvaluationContext? context;
      StandardEvaluationContext interpreter() {
        if (context case final known?) {
          return known;
        }
        made++;
        return context = StandardEvaluationContext()
          ..addPropertyAccessor(_accounts);
      }

      final input = SpelInput(
        const [],
        properties: SpelInput.readingThrough(interpreter),
      );
      expect(input.property(Account('acme'), 'tenant'), 'acme');
      expect(input.property(Account('other'), 'tenant'), 'other');
      expect(made, 1);
      expect(input.property(null, 'tenant', nullSafe: true), isNull);
      expect(() => input.property(null, 'tenant'), throwsStateError);
      expect(() => input.property(Account('a'), 'missing'), throwsStateError);
      expect(
        () => const SpelInput([]).property(Account('a'), 'tenant'),
        throwsStateError,
      );
    });
  });
}
