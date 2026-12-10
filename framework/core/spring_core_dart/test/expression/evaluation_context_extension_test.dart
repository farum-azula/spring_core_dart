// EvaluationContextExtension, the one way names are added to the
// framework's SpEL: what an extension gives, that a name two extensions
// give is refused (at the evaluation, and by the check the start runs),
// what an extension cannot change, when the beans are read, and the start
// check of what an extension declares with @SpelContributes.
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

    test('a name two extensions give is refused, whatever their order; '
        'the id reaches one alone', () {
      final first = Given('first', properties: {'name': 'one'});
      final also = Given('also', properties: {'name': 'two'});
      final second = Given('second', root: Account('two'));
      final named = Given('named', properties: {'tenant': 'acme'});
      Matcher refused(String name, String suggestion) => throwsA(
        isA<SpelEvaluationException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains(
              "'$name' is given by more than one EvaluationContextExtension",
            ),
            contains(suggestion),
          ),
        ),
      );
      expect(
        () => evaluate('name', [first, also]),
        refused('name', 'first.name or also.name'),
      );
      expect(
        () => evaluate('name', [also, first]),
        refused('name', 'also.name or first.name'),
      );
      expect(evaluate('also.name', [first, also]), 'two');
      // A root object's property and a property of another extension.
      expect(
        () => evaluate('tenant', [second, named]),
        refused('tenant', 'second.tenant or named.tenant'),
      );
      expect(evaluate('second.tenant', [second, named]), 'two');
      expect(evaluate('named.tenant', [second, named]), 'acme');
      expect(evaluate('#root.name', [first, second]), 'one');
    });

    test('a function two extensions give is refused, the id reaches one '
        'alone, and another arity is no clash', () {
      final once = Given(
        'once',
        functions: {'twice': (int value) => value * 2},
      );
      final again = Given(
        'again',
        functions: {'twice': (int value) => value + value},
      );
      final other = Given(
        'other',
        functions: {'twice': (int value, int times) => value * times},
      );
      expect(
        () => evaluate('twice(2)', [once, again]),
        throwsA(
          isA<SpelEvaluationException>().having(
            (error) => error.message,
            'message',
            contains('once.twice(...) or again.twice(...)'),
          ),
        ),
      );
      expect(evaluate('again.twice(2)', [once, again]), 4);
      expect(evaluate('twice(2)', [once, other]), 4);
      expect(evaluate('twice(2, 5)', [once, other]), 10);
    });

    test("an extension's id and another extension's name are one clash: "
        'principal.username must not read the wrong one', () {
      final principal = Given('principal', properties: {'username': 'ada'});
      final security = Given('security', properties: {'principal': 'grace'});
      expect(
        () => evaluate('principal', [principal, security]),
        throwsA(
          isA<SpelEvaluationException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains("'principal' (its id) and 'security'"),
              contains('security.principal'),
              contains("give the extension 'principal' another id"),
            ),
          ),
        ),
      );
      expect(evaluate('security.principal', [principal, security]), 'grace');
    });

    test("an extension's id that is a property it gives is refused, alone "
        'or read through: a cache key must not read the extension instead', () {
      final tenant = Given('tenant', properties: {'tenant': 'acme'});
      final byRoot = Given('account', root: Account('acme'));
      for (final (expression, extension) in [
        ('tenant', tenant),
        ("tenant + ':' + 1", tenant),
        ('tenant.tenant', tenant),
        ('tenant', Given('tenant', root: Account('acme'))),
      ]) {
        expect(
          () => evaluate(expression, [extension]),
          throwsA(
            isA<SpelEvaluationException>().having(
              (error) => error.message,
              'message',
              contains(
                "'${extension.extensionId}' is the id of the "
                "EvaluationContextExtension '${extension.extensionId}' and a "
                'property it gives: a bare ${extension.extensionId} could '
                'mean either. Give the extension another id',
              ),
            ),
          ),
          reason: expression,
        );
      }
      expect(evaluate('account.tenant', [byRoot]), 'acme');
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

  group('ambiguousExtensionNames', () {
    final tenant = Given('tenant', properties: {'principal': 'ada'});
    final security = Given('security', root: Account('acme'));
    final both = Given('both', properties: {'tenant': 'other'});

    test('names each bare name two extensions give, as the evaluation '
        'refuses it, and nothing of the expression runs', () {
      expect(
        ambiguousExtensionNames("tenant + '/' + #owner", [security, both]),
        [
          allOf(
            contains("'tenant' is given by more than one"),
            contains('security.tenant or both.tenant'),
          ),
        ],
      );
      expect(
        ambiguousExtensionNames('#root.tenant', [security, both]),
        hasLength(1),
      );
      final again = Given('again', properties: {'principal': 1});
      expect(
        ambiguousExtensionNames('@clock.now() == principal', [tenant, again]),
        [contains("'principal' is given by more than one")],
      );
    });

    test('a name read through an id, of another value, inside a selection, '
        'or given once is no problem', () {
      for (final expression in [
        'security.tenant',
        'both.tenant',
        '#account.tenant',
        '{1, 2}.?[#this > 0].size() > 0',
        'principal',
        "'tenant'",
      ]) {
        expect(
          ambiguousExtensionNames(expression, [tenant, security, Given('x')]),
          isEmpty,
          reason: expression,
        );
      }
      expect(ambiguousExtensionNames('tenant', [security]), isEmpty);
      expect(
        ambiguousExtensionNames(
          'tenant',
          [security, both],
          rootNames: {'tenant'},
        ),
        isEmpty,
      );
    });

    test('an expression that is no valid SpEL is left to its parse', () {
      expect(ambiguousExtensionNames('tenant +', [security, both]), isEmpty);
    });

    test('names the id of an extension that is a property it gives, with '
        'that extension alone', () {
      final named = Given('tenant', properties: {'tenant': 'acme'});
      expect(ambiguousExtensionNames("tenant + ':' + #id", [named]), [
        contains(
          "'tenant' is the id of the EvaluationContextExtension 'tenant' and "
          'a property it gives',
        ),
      ]);
      expect(ambiguousExtensionNames('tenant', [both]), isEmpty);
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
        'stops the start', () {
      for (final extension in [
        Given('tenant', properties: {'tenant': 'acme'}),
        Given('tenant', root: Account('acme')),
      ]) {
        expect(
          () => checkSpelContributions(
            extension,
            const SpelContributes(names: {'tenant'}),
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains(
                  'The EvaluationContextExtension "tenant" (Given) gives a '
                  "property named as its id, 'tenant': a bare tenant could "
                  'mean either',
                ),
                contains('Give the extension another id.'),
                isNot(contains('declares with @SpelContributes names')),
              ),
            ),
          ),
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
    });
  });
}
