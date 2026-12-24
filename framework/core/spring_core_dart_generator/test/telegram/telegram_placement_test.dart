// The Telegram starter's part (TelegramGeneration): where the bot's
// annotations may go, the routes the build refuses (as the start would),
// the configuration it checks (a webhook without the web starter, from:
// without the bot's security), and what the handlers' values need.
import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _imports = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
''';

const _application = """
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
""";

Future<({bool succeeded, String errors, String introspection})> _build(
  String source, {
  String? configuration,
  String? pubspec,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$_imports$source',
    'lib/resources/application.yml': ?configuration,
    'pubspec.yaml': ?pubspec,
    if (pubspec != null) 'lib/main.dart': _application,
  }, proxyMode: ProxyMode.all);
  final introspection = AssetId(
    'pkg',
    'lib/spring_gen/src/beans.spring.introspection.dart',
  );
  return (
    succeeded: result.succeeded,
    errors: result.errors.join('\n'),
    introspection: result.readerWriter.testing.exists(introspection)
        ? result.readerWriter.testing.readString(introspection)
        : '',
  );
}

void _fails(
  String name,
  String source,
  List<String> messages, {
  String? configuration,
}) {
  test(name, () async {
    final result = await _build(source, configuration: configuration);
    expect(result.succeeded, isFalse, reason: source);
    for (final message in messages) {
      expect(result.errors, contains(message));
    }
  });
}

void main() {
  group('placements', () {
    _fails(
      'a route on a class that is no controller',
      "@Service() class Notes { @CommandMapping('/note') String note() => "
          "''; }",
      [
        'Notes.note: Notes is no @BotController (or @Controller)',
        'Add @BotController() to Notes',
      ],
    );
    _fails(
      'a route on a private method',
      "@BotController() class Notes { @CommandMapping('/note') String "
          "_note() => ''; String call() => _note(); }",
      ['@CommandMapping on Notes._note: it must be a public instance method'],
    );
    _fails(
      'a route on the class',
      "@CommandMapping('/note') @BotController() class Notes {}",
      ['@CommandMapping on class Notes: it goes on a method of the class'],
    );
    _fails(
      'a route on a static method, a field, a top-level function',
      "@BotController() class Notes { @CommandMapping('/a') static String "
          "a() => ''; @TextMapping('b') String b = ''; } "
          "@CommandMapping('/c') String c() => '';",
      [
        '@CommandMapping on Notes.a: it must be a public instance method',
        '@TextMapping on the field Notes.b: it goes on a method',
        '@CommandMapping on c, in',
      ],
    );
    _fails(
      'a route on an HTTP client or a repository',
      "@HttpExchange('/x') abstract interface class Api { "
          "@CommandMapping('/a') @GetExchange('/a') Future<String> a(); } "
          '@Configuration() @ImportHttpServices(types: [Api]) class Clients '
          '{}',
      ['@CommandMapping on Api.a: the build writes this interface'],
    );
    _fails(
      'a payload on a constructor or a field',
      '@BotController() class Notes { Notes(@Payload() String text); '
          '@LinkedChannel() Chat? channel; }',
      [
        '@Payload on parameter text of the constructor Notes: only a bot',
        '@LinkedChannel on the field Notes.channel: it goes on a parameter',
      ],
    );
    _fails(
      'an exception handler of a service',
      '@Service() class Notes { @MessageExceptionHandler<StateError>() '
          "String failed() => ''; }",
      ['Notes is no @BotController or @BotControllerAdvice'],
    );
    _fails(
      'a payload off a handler',
      '@Service() class Notes { void save(@Payload() String text) {} }',
      ['@Payload on parameter text of Notes.save: only a bot handler'],
    );
    _fails(
      'a linked channel off a handler',
      '@Service() class Notes { void save(@LinkedChannel() Chat? c) {} }',
      ['@LinkedChannel on parameter c of Notes.save: only a bot handler'],
    );
    test('a controller, its advice and their parameters build', () async {
      final result = await _build(r'''
@BotController(chats: [ChatType.private], callbackPrefix: 'notes')
class Notes {
  @CommandMapping('/note', description: 'Add a note')
  String note(@Payload() String text) => text;

  @CallbackMapping('done:{id}')
  String done(@DestinationVariable() int id) => '$id';

  @MessageExceptionHandler()
  String failed(StateError error) => 'Failed';

  @CallbackMapping.game('tetris')
  void play() {}

  @WidgetQueryMapping(data: 'vote:{option}')
  void vote(@DestinationVariable() String option) {}
}

@BotController()
class Search {
  @InlineQueryMapping(query: 'find {term}')
  void find(@DestinationVariable() String term) {}
}

@BotController(chats: [ChatType.discussion])
class Comments {
  @CommandMapping('/source')
  String source(@LinkedChannel() Chat channel) => channel.title ?? '';
}

@BotControllerAdvice()
class Failures {
  @MessageExceptionHandler<StateError>()
  String failed() => 'Failed';
}
''');
      expect(result.errors, isEmpty);
    });
    test('@RateLimiter on a handler and its controller builds', () async {
      final result = await _build('''
@BotController()
@RateLimiter('30/1m', key: 'chat')
class Exports {
  @CommandMapping('/export')
  @RateLimiter('2/1m')
  String export() => 'Done';
}
''');
      expect(result.errors, isEmpty);
    });
  });

  group('routes', () {
    _fails(
      'a filter on chats over updates without a chat',
      '''
@BotController(chats: [ChatType.private])
class Payments {
  @UpdateMapping()
  PreCheckoutAnswer check(PreCheckoutQuery query) =>
      const PreCheckoutAnswer.ok();

  @InlineQueryMapping()
  void find() {}
}
''',
      [
        'Payments.check: PreCheckoutQuery updates come from no chat',
        'Payments.find: InlineQuery updates come from no chat',
      ],
    );
    _fails(
      "a command that breaks Telegram's syntax",
      "@BotController() class Notes { @CommandMapping('/Note') String "
          "note() => ''; }",
      ['Notes.note: "/Note" is no command: a / and 1 to 32 of a-z, 0-9'],
    );
    _fails(
      'a callback pattern that cannot fit in callback_data',
      "@BotController(callbackPrefix: 'notes') class Notes { "
          "@CallbackMapping('${'x' * 60}:{id}') String done() => ''; }",
      ['cannot fit in callback_data, which holds 64 bytes'],
    );
    _fails(
      'a malformed callback pattern',
      "@BotController() class Notes { @CallbackMapping('a:*:{id}') String "
          "done() => ''; }",
      ['Notes.done: * is only allowed at the end of "a:*:{id}"'],
    );
    _fails(
      'a destination variable not in the route',
      "@BotController() class Notes { @CallbackMapping('done:{id}') String "
          "done(@DestinationVariable() int note) => ''; "
          "@CommandMapping('/note') String add(@DestinationVariable('id') "
          "int id) => ''; }",
      [
        'Notes.done: @DestinationVariable note is not a variable',
        'route (id)',
        'Notes.add: @DestinationVariable id is not a variable',
        'route (it has none)',
      ],
    );
    _fails(
      "chats that are none of the class's",
      '@BotController(chats: [ChatType.private]) class Notes { '
          "@CommandMapping('/note', chats: [ChatType.group]) String note() "
          "=> ''; }",
      ["Notes.note: its chats ([group]) are none of its class's ([private])"],
    );
    _fails(
      'two handlers of one route',
      "@BotController() class Notes { @CommandMapping('/note') String "
          "a() => ''; } "
          "@BotController() class Others { @CommandMapping('/note') String "
          "b() => ''; }",
      ["take the same updates (@CommandMapping('/note'))"],
    );
    _fails(
      'two presses that differ only in the names of their variables',
      '@BotController() class Notes { '
          "@CallbackMapping('open:{id}') String a() => ''; "
          "@CallbackMapping('open:{note}') String b() => ''; }",
      ["take the same updates (@CallbackMapping('open:{}'))"],
    );
    test("one command with filters of the application's own builds; "
        'with the same ones, it fails', () async {
      const filters = '''
class Weekdays { const Weekdays(); }
class Weekends { const Weekends(); }
''';
      final result = await _build(
        '$filters@BotController() class Notes { '
        "@Weekdays() @CommandMapping('/plan') String work() => ''; "
        "@Weekends() @CommandMapping('/plan') String rest() => ''; }",
      );
      expect(result.errors, isEmpty);
      final same = await _build(
        '$filters@BotController() class Notes { '
        "@Weekdays() @CommandMapping('/plan') String work() => ''; "
        "@Weekdays() @CommandMapping('/plan') String rest() => ''; }",
      );
      expect(
        same.errors,
        contains(
          "take the same updates (@CommandMapping('/plan'), with "
          '@Weekdays())',
        ),
      );
    });
    test('one command in two kinds of chat builds', () async {
      final result = await _build(
        '@BotController() class Notes { '
        "@CommandMapping('/list', chats: [ChatType.private]) String "
        "mine() => ''; "
        "@CommandMapping('/list', chats: [ChatType.group]) String "
        "ours() => ''; }",
      );
      expect(result.errors, isEmpty);
    });
    _fails(
      'a linked channel that is no Chat, or not filled outside comments',
      "@BotController() class Notes { @CommandMapping('/a') String a( "
          "@LinkedChannel() String c) => ''; "
          "@CommandMapping('/b') String b(@LinkedChannel() Chat c) => ''; }",
      [
        'Notes.a: @LinkedChannel() c is a String; the channel of the',
        'Notes.b: @LinkedChannel() c has no channel outside comments',
      ],
    );
    _fails(
      'from: on the class of a channel post',
      '@BotController(from: "hasRole(\'ADMIN\')") class News { '
          '@ChannelPostMapping() void post() {} }',
      ['News.post: a channel post has no sender, so from:'],
    );
  });

  group('configuration', () {
    _fails(
      "from: and the principal without the bot's security",
      "@BotController() class Admin { @CommandMapping('/ban', from: "
          '"hasRole(\'ADMIN\')") String ban(@AuthenticationPrincipal() '
          "TelegramUser? me) => ''; }",
      [
        "Admin.ban: from: (hasRole('ADMIN')) needs the bot's security",
        "Admin.ban: me reads the update's user",
      ],
      configuration:
          'spring:\n  telegram:\n    bot:\n      security:\n'
          '        enabled: false\n',
    );

    const webhook = 'spring:\n  telegram:\n    bot:\n      updates: webhook\n';
    const bot =
        "@BotController() class Notes { @CommandMapping('/note') "
        "String note() => ''; }";

    test('a webhook without the web starter fails the build', () async {
      final result = await _build(
        bot,
        configuration: webhook,
        pubspec:
            'name: pkg\npublish_to: none\ndependencies:\n'
            '  spring_boot_starter_telegram: any\n',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains('spring.telegram.bot.updates: webhook needs a web server'),
      );
    });

    test('the Mini App without the web starter fails the build', () async {
      final result = await _build(
        bot,
        configuration:
            'spring:\n  telegram:\n    mini-app:\n      enabled: true\n',
        pubspec:
            'name: pkg\npublish_to: none\ndependencies:\n'
            '  spring_boot_starter_telegram: any\n',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains('spring.telegram.mini-app.enabled: true needs a web server'),
      );
    });

    test('hosting: telegram fails the build until phase 4', () async {
      final result = await _build(
        bot,
        configuration:
            'spring:\n  telegram:\n    bot:\n      hosting: telegram\n',
        pubspec:
            'name: pkg\npublish_to: none\ndependencies:\n'
            '  spring_boot_starter_telegram: any\n',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains('spring.telegram.bot.hosting: telegram (Telegram Serverless)'),
      );
    });

    test('a webhook with the web starter builds', () async {
      final result = await _build(
        bot,
        configuration: webhook,
        pubspec:
            'name: pkg\npublish_to: none\ndependencies:\n'
            '  spring_boot_starter_telegram: any\n'
            '  spring_boot_starter_web: any\n',
      );
      expect(result.errors, isEmpty);
    });
  });

  test(
    "a handler's values are no JSON; a valid payload is validated",
    () async {
      final result = await _build('''
class Note {
  Note(this.text);
  @NotBlank()
  final String text;
}

class Draft {
  Draft(this.text);
  @NotBlank()
  final String text;
}

class Reply {
  Reply(this.text);
  final String text;
}

@BotController()
class Notes {
  @CommandMapping('/note')
  Reply note(@Payload() @Valid() Note note) => Reply(note.text);

  @CommandMapping('/draft')
  Reply draft(@Valid() Draft draft) => Reply(draft.text);
}
''');
      expect(result.errors, isEmpty);
      expect(
        result.introspection,
        contains(RegExp(r'Introspection<(\w+\.)?Note>')),
      );
      expect(
        result.introspection,
        contains(RegExp(r'Introspection<(\w+\.)?Draft>')),
      );
      expect(
        result.introspection,
        isNot(contains(RegExp(r'Introspection<(\w+\.)?Reply>'))),
      );
    },
  );

  group("the SpEL of a bot's handlers, compiled", () {
    // The module of [source], normalized; the build's errors.
    Future<({String errors, String module})> compiled(
      String source, {
      String? configuration,
    }) async {
      final result = await buildPackage({
        'lib/src/beans.dart': scanRoot,
        'lib/src/service.dart': '$_imports$source',
        'lib/resources/application.yml': ?configuration,
      }, proxyMode: ProxyMode.all);
      return (
        errors: result.errors.join('\n'),
        module: result.succeeded ? normalize(moduleText(result)) : '',
      );
    }

    const admin = """
@BotController(from: "hasRole('ADMIN')")
class Admin {
  @CommandMapping('/ban', from: 'principal != null')
  @RateLimiter('5/1m', key: '#{authentication.name}')
  String ban() => '';
}
""";

    test('from: of the class and the method, and the rate key, go into the '
        "handler's IntrospectedMethod", () async {
      final result = await compiled(admin);
      expect(result.errors, isEmpty);
      for (final code in [
        "CompiledExpression(BotController, r'from', \"hasRole('ADMIN')\"",
        "CompiledExpression(CommandMapping, r'from', r'principal != null'",
        "CompiledExpression(RateLimiter, r'key', r'authentication.name'",
        'MethodSecurityExpressionRoot',
      ]) {
        expect(result.module, contains(normalize(code)), reason: code);
      }
    });

    test('the generated code compiles', () async {
      final errors = await compileErrors({
        'lib/src/service.dart': '$_imports$admin',
      });
      expect(errors, isEmpty);
    });

    test('misspelled names are build errors, all in one report', () async {
      final result = await compiled("""
@BotController(from: "hasRol('ADMIN')")
class Admin {
  @CommandMapping('/ban', from: 'isAuthenticatd()')
  @RateLimiter('5/1m', key: '#{authentication.nmae}')
  String ban() => '';
}
""");
      expect(
        result.errors,
        allOf([
          contains(
            '@BotController on Admin.ban: the from expression '
            "'hasRol('ADMIN')' is invalid",
          ),
          contains(
            '@CommandMapping on Admin.ban: the from expression '
            "'isAuthenticatd()' is invalid",
          ),
          contains("did you mean 'isAuthenticated'?"),
          contains(
            '@RateLimiter on Admin.ban: the key expression '
            '#{authentication.nmae} is invalid',
          ),
          contains("did you mean 'name'?"),
        ]),
      );
    });

    test('a handler has no arguments in from:', () async {
      final result = await compiled("""
@BotController()
class Admin {
  @CommandMapping('/ban', from: '#chatId == 1')
  String ban(int chatId) => '';
}
""");
      expect(
        result.errors,
        contains(
          "@CommandMapping on Admin.ban: the from expression '#chatId == 1'",
        ),
      );
    });

    test('with the rate limiting off, the keys are not compiled', () async {
      final result = await compiled(
        """
@BotController()
class Notes {
  @CommandMapping('/note', from: 'principal != null')
  String note() => '';
}
""",
        configuration:
            'spring:\n  telegram:\n    bot:\n      rate-limit:\n'
            '        enabled: false\n',
      );
      expect(result.errors, isEmpty);
      expect(
        result.module,
        contains(normalize("CompiledExpression(CommandMapping, r'from'")),
      );
      expect(result.module, isNot(contains('CompiledExpression(RateLimiter')));
    });

    test('spring.expression.compiler.mode: off compiles none', () async {
      final result = await compiled(
        admin,
        configuration: 'spring.expression.compiler.mode: off\n',
      );
      expect(result.errors, isEmpty);
      expect(result.module, isNot(contains('CompiledExpression(')));
    });
  });
}
