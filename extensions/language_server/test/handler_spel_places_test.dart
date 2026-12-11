// The SpEL a starter reads from the method or the class it calls, which the
// build compiles and checks (a misspelled name is a build error): the key
// of a @RateLimiter on a controller's handler (an expression about the
// request) and on a bot's handler (about the sender), the from: of the bot
// mappings and @BotController, and @PreAuthorize on a @ScreenRoute class
// (the guard of the screen's route, with no arguments). The editor reports
// the same misspellings, and no name the root or an extension gives.
import 'package:dart_spring_language_server/src/workspace.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

// An extension of the application: its id and the keys of its
// properties are names of the expressions it applies to, as the build
// infers them, and so is a name of its @SpelContributes.
const _extension = """
@Component()
class TenantExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenancy';

  @override
  Map<String, Object?> get properties => {'tenant': 'acme'};
}

@SpelContributes(names: {'region'})
@Component()
class RegionExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'deployment';

  @override
  Map<String, Object?> get properties => regions();
}
""";

const _isAuthenticatd =
    "Unknown name 'isAuthenticatd' in this expression. Did you mean "
    "'isAuthenticated'?";

const _isAuthenticatdInSecurity =
    "Unknown name 'isAuthenticatd' in a security expression. Did you mean "
    "'isAuthenticated'?";

void main() {
  late EditorFixture fixture;

  void create({List<String> dependencies = const []}) {
    fixture = EditorFixture.create(dependencies: dependencies);
    addTearDown(fixture.dispose);
  }

  List<Problem> problems(String text) =>
      fixture.workspace.problems(fixture.open('lib/a.dart', text));

  List<String> messagesOf(String text) => [
    for (final problem in problems(text)) problem.message,
  ];

  List<String> labels(String text, String marker) => [
    for (final item
        in fixture.workspace
                .completion(fixture.open('lib/a.dart', text), at(text, marker))
                ?.items ??
            const <Completion>[])
      item.label,
  ];

  String? hover(String text, String marker) => fixture.workspace.hover(
    fixture.open('lib/a.dart', text),
    at(text, marker),
  );

  String controller(String key) =>
      """
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: "$key")
  List<String> list(String id) => const [];
}
""";

  group("a @RateLimiter's key on a controller's handler", () {
    setUp(create);

    test('a misspelled name of the request is reported, with the name it '
        'means', () {
      final found = problems(controller('#{adress}'));
      expect(
        [for (final p in found) p.message],
        ["Unknown name 'adress' in this expression. Did you mean 'address'?"],
      );
      expect(found.single.fixes, hasLength(1));
    });

    test('a misspelled member of the user is reported', () {
      expect(messagesOf(controller('#{authentication?.nmae}')), [
        "Unknown member 'nmae' of Principal. Did you mean 'name'?",
      ]);
    });

    test("the handler's arguments are no variables of the key", () {
      expect(messagesOf(controller('#{#id}')), [
        "Unknown variable '#id'",
      ]);
    });

    test('the names of the request are clean, and what is read through '
        'request is not checked (it is interpreted)', () {
      for (final key in [
        '#{address}',
        "#{path}:#{headers['X-Tenant']}",
        '#{authentication?.name ?: address}',
        '#{principal?.name}',
        '#{method}',
        '#{request.path}',
        '#{request.anything}',
      ]) {
        expect(messagesOf(controller(key)), isEmpty, reason: key);
      }
    });

    test('a name of an extension of the application is no unknown name', () {
      for (final key in [
        '#{tenant}',
        '#{tenancy.tenant}',
        '#{region}',
        '#{deployment}',
      ]) {
        expect(
          messagesOf('${controller(key)}$_extension'),
          isEmpty,
          reason: key,
        );
      }
    });

    test('completion offers the names of the request and of the '
        'extensions; a hover explains a name of the request', () {
      final text = '${controller('#{re}')}$_extension';
      expect(labels(text, '#{re|'), containsAll(['request', 'tenant']));
      expect(
        hover(controller('#{address}'), '#{addr|ess'),
        contains("The client's address."),
      );
    });
  });

  group("a @RateLimiter's key on a controller's handler with Spring "
      'Security', () {
    setUp(() => create(dependencies: const ['spring_security_core']));

    test("Spring Security's names are the extension's: no unknown name, and "
        "principal stays the request's", () {
      expect(
        messagesOf(controller("#{hasRole('ADMIN') ? 'admin' : address}")),
        isEmpty,
      );
      expect(messagesOf(controller('#{principal?.nmae}')), [
        "Unknown member 'nmae' of Principal. Did you mean 'name'?",
      ]);
    });
  });

  test("without Spring Security, hasRole is no name of a controller's "
      'key', () {
    create();
    expect(messagesOf(controller("#{hasRole('ADMIN') ? 'admin' : 'all'}")), [
      "Unknown name 'hasRole' in this expression",
    ]);
  });

  group("a bot's handler", () {
    setUp(create);

    test('misspelled names in from: and in the rate limit key are reported, '
        'each with the name it means', () {
      expect(
        messagesOf("""
@BotController(from: "hasRol('ADMIN')")
class Admin {
  @CommandMapping('/ban', from: 'isAuthenticatd()')
  @RateLimiter('5/1m', key: '#{authentication.nmae}')
  String ban() => '';
}
"""),
        [
          "Unknown name 'hasRol' in this expression. Did you mean 'hasRole'?",
          _isAuthenticatd,
          "Unknown member 'nmae' of Authentication. Did you mean 'name'?",
        ],
      );
    });

    test('the names of the sender are clean, isChatAdmin() included', () {
      expect(
        messagesOf("""
@BotController(from: "hasRole('ADMIN')")
class Admin {
  @CommandMapping('/ban', from: 'principal != null and principal.id == 42')
  @RateLimiter('5/1m', key: "#{hasRole('ADMIN') ? 'admin' : authentication.name}")
  String ban() => '';

  @TextMapping('hello', from: 'isChatAdmin() or isAuthenticated()')
  String hello() => '';

  @CallbackMapping('vote:{id}', from: "hasAnyRole('A', 'B')")
  String vote() => '';
}
"""),
        isEmpty,
      );
    });

    test("a handler's arguments are no variables of from:", () {
      expect(
        messagesOf("""
@BotController()
class Admin {
  @CommandMapping('/ban', from: '#chatId == 1')
  String ban(int chatId) => '';
}
"""),
        ["Unknown variable '#chatId'"],
      );
    });

    test("the key on a bot's handler reads the sender, not the request: on "
        'the method and on its class', () {
      expect(
        messagesOf("""
@BotController()
@RateLimiter('50/1m', key: '#{path}')
class Admin {
  @CommandMapping('/ban')
  @RateLimiter('5/1m', key: '#{address}')
  String ban() => '';
}
"""),
        [
          "Unknown name 'path' in this expression",
          "Unknown name 'address' in this expression",
        ],
      );
    });

    test('a name of an extension of the application is no unknown name', () {
      expect(
        messagesOf("""
@BotController(from: "tenant == 'acme'")
class Admin {
  @CommandMapping('/ban', from: "deployment != null and region == 'eu'")
  @RateLimiter('5/1m', key: '#{tenancy.tenant}')
  String ban() => '';
}
$_extension"""),
        isEmpty,
      );
    });

    test('completion offers the functions and the sender; hovers explain '
        'them; from: is highlighted', () {
      const text = """
@BotController(from: 'is')
class Admin {
  @CommandMapping('/ban', from: 'principal.')
  String ban() => '';

  @CommandMapping('/kick', from: 'isChatAdmin()')
  String kick() => '';
}
""";
      expect(
        labels(text, "from: 'is|"),
        containsAll(['isChatAdmin', 'isAuthenticated', 'hasRole']),
      );
      expect(
        labels(text, "from: 'principal.|"),
        containsAll(['id', 'languageCode']),
      );
      expect(
        hover(text, "from: 'isChat|Admin()"),
        contains('administers the chat'),
      );
      final path = fixture.open('lib/a.dart', text);
      final lines = text.split('\n');
      expect(
        [
          for (final token in fixture.workspace.semanticTokens(path))
            (
              lines[token.line].substring(
                token.column,
                token.column + token.length,
              ),
              token.type.legendName,
            ),
        ],
        contains(('isChatAdmin', 'method')),
      );
    });
  });

  group("a screen's @PreAuthorize", () {
    setUp(create);

    String screen(String expression) =>
        """
@ScreenRoute('/admin')
@PreAuthorize("$expression")
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});
}
""";

    test('a misspelled name is reported once, with the name it means', () {
      final found = problems(screen('isAuthenticatd()'));
      expect(
        [for (final p in found) p.message],
        [
          _isAuthenticatd,
        ],
      );
      expect(found.single.fixes, hasLength(1));
    });

    test('a misspelled member of the authentication is reported', () {
      expect(messagesOf(screen('authentication.nmae != null')), [
        "Unknown member 'nmae' of Authentication. Did you mean 'name'?",
      ]);
    });

    test('a screen has no arguments, target or return value', () {
      expect(messagesOf(screen('#id != null')), ["Unknown variable '#id'"]);
      for (final name in ['this', 'returnObject', 'filterObject']) {
        expect(
          messagesOf(screen('$name != null')),
          [startsWith("Unknown name '$name'")],
          reason: name,
        );
      }
    });

    test('the method security names and the extensions are clean', () {
      for (final expression in [
        "isAuthenticated() and hasRole('ADMIN')",
        'authentication.name != null and principal != null',
        "tenant == 'acme' and region != null",
      ]) {
        expect(
          messagesOf('${screen(expression)}$_extension'),
          isEmpty,
          reason: expression,
        );
      }
    });

    test("a method's @PreAuthorize stays method security", () {
      expect(
        messagesOf("""
@ScreenRoute('/admin')
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});
}

@Service()
class Orders {
  @PreAuthorize('#id != null and isAuthenticatd()')
  void cancel(String id) {}
}
"""),
        [
          _isAuthenticatdInSecurity,
        ],
      );
    });

    test('completion offers what a screen can read; a hover explains a '
        'function', () {
      final text = screen('has');
      final offered = labels(text, '"has|');
      expect(offered, containsAll(['hasRole', 'isAuthenticated']));
      expect(offered, isNot(contains('returnObject')));
      expect(
        hover(screen("hasRole('ADMIN')"), '"has|Role'),
        contains('Whether the user has the role'),
      );
    });
  });
}
