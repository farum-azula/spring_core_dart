// spring_messaging_core's part (MessagingGeneration): where the messaging
// annotations may go, the destination patterns and variables the build
// refuses (as the start would), and, in a bot's build, that the Telegram
// starter's part speaks first and nothing is reported twice.
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:spring_core_dart_generator/src/telegram/telegram_generation.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _imports = '''
import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;
''';

const _telegramImports = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
''';

// The parts an application without the Telegram starter starts: the
// in-memory build reads no pubspec of the packages, so it would start
// every part.
final List<PackageGeneration> _withoutTelegram = [
  for (final generation in packageGenerations)
    if (generation is! TelegramGeneration) generation,
];

Future<({bool succeeded, String errors})> _build(
  String source, {
  String imports = _imports,
  bool telegram = false,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  final result = await testBuilder(
    SpringBuilder(
      generations: telegram ? packageGenerations : _withoutTelegram,
    ),
    {
      'pkg|lib/src/beans.dart': scanRoot,
      'pkg|lib/src/service.dart': '$imports$source',
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
  return (succeeded: result.succeeded, errors: result.errors.join('\n'));
}

// The module the build writes for [source], as `normalize` leaves it.
Future<String> _generated(String source) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$_imports$source',
  });
  expect(result.errors, isEmpty);
  return normalize(moduleText(result));
}

void _fails(String name, String source, List<String> messages) {
  test(name, () async {
    final result = await _build(source);
    expect(result.succeeded, isFalse, reason: source);
    for (final message in messages) {
      expect(result.errors, contains(message));
    }
  });
}

void main() {
  group('placements', () {
    test('a controller, its advice and their parameters build', () async {
      final result = await _build(r'''
@Controller()
class Notes {
  @MessageMapping('notes/{id}/done')
  String done(@DestinationVariable() int id, @Header('user') String? user) =>
      '$id';

  @MessageMapping('notes')
  void add(@Payload() String text, @Headers() Map<String, Object?> all) {}

  @MessageExceptionHandler()
  String failed(StateError error) => 'failed';
}

@ControllerAdvice()
class Errors {
  @MessageExceptionHandler<ArgumentError>()
  String invalid() => 'invalid';
}
''');
      expect(result.errors, isEmpty);
      expect(result.succeeded, isTrue);
    });
    _fails(
      'a mapping on a class that is no controller',
      "@Service() class Notes { @MessageMapping('notes') void add() {} }",
      [
        'Notes.add: Notes is no @Controller',
        'Add @Controller() to Notes',
      ],
    );
    _fails(
      'a mapping on a private method and on the class',
      "@MessageMapping('all') @Controller() class Notes { "
          "@MessageMapping('notes') void _add() {} void call() => _add(); }",
      [
        '@MessageMapping on Notes._add: it must be a public instance method',
        '@MessageMapping on class Notes: it goes on a method of the class',
      ],
    );
    _fails(
      'an exception handler of a service',
      '@Service() class Notes { @MessageExceptionHandler() String '
          "failed(StateError error) => ''; }",
      ['Notes is no @Controller or @ControllerAdvice'],
    );
    _fails(
      'a payload off a handler',
      '@Service() class Notes { void save(@Payload() String text) {} }',
      [
        '@Payload on parameter text of Notes.save: only a message handler',
        '(@MessageMapping, or @MessageExceptionHandler) gets the value',
      ],
    );
  });

  group('routes', () {
    _fails(
      'a malformed destination pattern',
      "@Controller() class Notes { @MessageMapping('notes/{id') void a() {} "
          "@MessageMapping('notes/*/done') void b() {} "
          "@MessageMapping('notes/{id}/{id}') void c() {} }",
      [
        'Notes.a: an unclosed { in "notes/{id"',
        'Notes.b: * is only allowed at the end of "notes/*/done"',
        'Notes.c: the variable {id} twice in "notes/{id}/{id}"',
      ],
    );
    _fails(
      'a destination variable not in the pattern',
      "@Controller() class Notes { @MessageMapping('notes/{id}') void "
          'a(@DestinationVariable() int note) {} '
          "@MessageMapping() void b(@DestinationVariable('id') int id) {} }",
      [
        'Notes.a: @DestinationVariable note is not a variable of its route',
        'route (id)',
        'Notes.b: @DestinationVariable id is not a variable of its route',
        'route (it has none)',
      ],
    );
    test('a pattern with a regular expression and the rest builds', () async {
      final result = await _build('''
@Controller()
class Files {
  @MessageMapping('files/{name:[a-z]{2,8}}/*')
  void read(@DestinationVariable() String name) {}
}
''');
      expect(result.errors, isEmpty);
    });
  });

  group("in a bot's build", () {
    test("a plain mapping's mistake is reported once, the bot's words for "
        'its place', () async {
      final result = await _build(
        "@BotController() class Notes { @MessageMapping('notes/{id') "
        "void a() {} @MessageMapping('notes/{id}') void "
        'b(@DestinationVariable() int note) {} } '
        "@Service() class Others { @MessageMapping('x') void c() {} }",
        imports: _telegramImports,
        telegram: true,
      );
      expect(result.succeeded, isFalse);
      expect(
        'an unclosed {'.allMatches(result.errors),
        hasLength(1),
        reason: result.errors,
      );
      expect(
        '@DestinationVariable note is not a variable'.allMatches(
          result.errors,
        ),
        hasLength(1),
        reason: result.errors,
      );
      expect(
        result.errors,
        contains('Others.c: Others is no @BotController (or @Controller)'),
      );
    });

    test("@SendTo on a bot's command and on its controller builds", () async {
      final result = await _build(
        "@BotController() @SendTo(['notes/changed']) class Notes { "
        "@CommandMapping('/note') @SendTo(['notes/added']) "
        'String note(@Payload() String text) => text; }',
        imports: _telegramImports,
        telegram: true,
      );
      expect(result.succeeded, isTrue, reason: result.errors);
    });
  });

  group('@SendTo', () {
    test('on a handler, or on a controller class, builds', () async {
      final result = await _build('''
@Controller()
@SendTo(['notes/changed'])
class Notes {
  @MessageMapping('notes/add')
  @SendTo(['notes/added'])
  String add(String text) => text;

  @MessageMapping('notes/count')
  int count() => 0;
}
''');
      expect(result.succeeded, isTrue, reason: result.errors);
    });

    _fails(
      'on a method that is no message handler',
      '''
@Controller()
class Notes {
  @SendTo(['notes/added'])
  String add(String text) => text;
}
''',
      ['@SendTo on Notes.add: it goes on a message handler'],
    );

    _fails(
      'on a handler that returns nothing',
      '''
@Controller()
class Notes {
  @SendTo(['notes/added'])
  @MessageMapping('notes/add')
  Future<void> add(String text) async {}
}
''',
      ['@SendTo on Notes.add: it returns nothing, so nothing would be sent on'],
    );

    _fails(
      'on a class that is no controller',
      '''
@Service()
@SendTo(['notes/added'])
class Notes {}
''',
      ['@SendTo on Notes: it is no @Controller'],
    );

    test('a variable of the route in a destination builds', () async {
      final result = await _build('''
@Controller()
@SendTo(['notes/{id}/changed'])
class Notes {
  @MessageMapping('notes/{id}/rename')
  String rename(@DestinationVariable() int id) => 'renamed';

  @MessageMapping('notes/{id}/{field:[a-z]+}')
  @SendTo(['notes/{id}/{field}', 'audit'])
  String change() => 'changed';

  @MessageMapping('notes/clear')
  void clear() {}

  @MessageMapping('notes/flush')
  Future<void> flush() async {}
}
''');
      expect(result.succeeded, isTrue, reason: result.errors);
    });

    _fails(
      'a variable that is none of the route',
      '''
@Controller()
@SendTo(['notes/{id}/changed'])
class Notes {
  @MessageMapping('notes/{note}/rename')
  String rename() => 'renamed';

  @MessageMapping('notes/add')
  @SendTo(['notes/{id}/added', 'audit/{user}'])
  String add() => 'added';

  @MessageMapping('notes/{id}/drop')
  @SendTo(['notes/{id}/dropped'])
  String drop() => 'dropped';
}
''',
      [
        "Notes.rename: @SendTo('notes/{id}/changed') takes the variable {id}",
        '{id}, which is not a variable of its route (note)',
        "Notes.add: @SendTo('notes/{id}/added') takes the variable {id}",
        '{id}, which is not a variable of its route (it has none)',
        "Notes.add: @SendTo('audit/{user}') takes the variable {user}",
      ],
    );

    _fails(
      'whatever stands in braces is a variable, a property placeholder too',
      r'''
@Controller()
class Notes {
  @MessageMapping('notes/add')
  @SendTo([r'${app.feed}', 'feeds/{}'])
  String add() => 'added';
}
''',
      [
        r"Notes.add: @SendTo('${app.feed}') takes the variable {app.feed}",
        "Notes.add: @SendTo('feeds/{}') takes the variable {}",
      ],
    );

    test("a variable of a bot's callback builds, another fails", () async {
      final built = await _build(
        "@BotController() class Notes { @CallbackMapping('note:{id}') "
        "@SendTo(['notes/{id}/opened']) String open() => 'opened'; }",
        imports: _telegramImports,
        telegram: true,
      );
      expect(built.succeeded, isTrue, reason: built.errors);

      final failed = await _build(
        "@BotController() class Notes { @CommandMapping('/note') "
        "@SendTo(['notes/{id}/opened']) String open() => 'opened'; }",
        imports: _telegramImports,
        telegram: true,
      );
      expect(failed.succeeded, isFalse);
      expect(
        "@SendTo('notes/{id}/opened') takes the variable {id}".allMatches(
          failed.errors,
        ),
        hasLength(1),
        reason: failed.errors,
      );
    });
  });

  group('a mapping of its own kind', () {
    test('marked @BeanMethodAnnotation() builds, and its methods are '
        'written', () async {
      final generated = await _generated('''
@BeanMethodAnnotation()
class ChatCommand extends MessageMapping {
  const ChatCommand(super.destination);
}

@Controller()
class Chat {
  @ChatCommand('hello')
  void hello() {}
}
''');
      expect(generated, hasCode("annotations: [ChatCommand(r'hello')]"));
    });

    _fails(
      'without the mark, its methods would never be found',
      '''
class ChatCommand extends MessageMapping {
  const ChatCommand(super.destination);
}

@Controller()
class Chat {
  @ChatCommand('hello')
  void hello() {}
}
''',
      [
        'Chat.hello: @ChatCommand is a kind of @MessageMapping, but its',
        'Add @BeanMethodAnnotation() to the class ChatCommand.',
      ],
    );
  });

  group('@Headers', () {
    test('a parameter a MessageHeaders can be given to builds', () async {
      final result = await _build('''
@Controller()
class Notes {
  @MessageMapping('notes/a')
  void a(@Headers() MessageHeaders headers) {}

  @MessageMapping('notes/b')
  void b(@Headers() Map<String, Object?> headers) {}

  @MessageMapping('notes/c')
  void c(@Headers() Map<String, dynamic>? headers) {}

  @MessageMapping('notes/d')
  void d(@Headers() Object headers) {}
}
''');
      expect(result.succeeded, isTrue, reason: result.errors);
    });

    _fails(
      'a parameter that takes no MessageHeaders',
      '''
@Controller()
class Notes {
  @MessageMapping('notes/a')
  void a(@Headers() Map<String, String> headers) {}

  @MessageExceptionHandler<StateError>()
  void b(@Headers() List<String> headers) {}
}
''',
      [
        'Notes.a: @Headers() Map<String, String> headers takes no',
        'Notes.b: @Headers() List<String> headers takes no MessageHeaders.',
        'Declare it as MessageHeaders or Map<String, Object?>.',
      ],
    );
  });

  group('@MessageExceptionHandler', () {
    test('its type argument is kept, each of a repeated one', () async {
      final generated = await _generated('''
@Controller()
class Notes {
  @MessageExceptionHandler<FormatException>()
  @MessageExceptionHandler<StateError>()
  String failed(Object error) => 'failed';

  @MessageExceptionHandler()
  String timedOut(TimeoutException exception) => 'timed out';
}
''');
      expect(
        generated,
        hasCode(
          'annotations: [MessageExceptionHandler<FormatException>(), '
          'MessageExceptionHandler<StateError>()]',
        ),
      );
      expect(
        generated,
        hasCode('annotations: [MessageExceptionHandler<Object>()]'),
      );
    });

    test('a type its exception parameter takes builds', () async {
      final result = await _build('''
@Controller()
class Notes {
  @MessageExceptionHandler<FormatException>()
  @MessageExceptionHandler<TimeoutException>()
  String failed(Exception exception) => 'failed';

  @MessageExceptionHandler<StateError>()
  String broken(GenericMessage<String> message, StateError error) => 'broken';

  @MessageExceptionHandler<ArgumentError>()
  String told(@Payload() String text) => text;
}
''');
      expect(result.succeeded, isTrue, reason: result.errors);
    });

    _fails(
      'no type named, and no parameter for the exception',
      '''
@Controller()
class Notes {
  @MessageExceptionHandler()
  String failed() => 'failed';

  @MessageExceptionHandler()
  String told(@Payload() String text, GenericMessage<String> message) => text;
}
''',
      [
        'Notes.failed: @MessageExceptionHandler() names no type of exceptions',
        'Notes.told: @MessageExceptionHandler() names no type of exceptions',
        'Name it (@MessageExceptionHandler<MyException>()), or take the',
      ],
    );

    _fails(
      'a type its exception parameter cannot take',
      '''
@Controller()
class Notes {
  @MessageExceptionHandler<FormatException>()
  @MessageExceptionHandler<StateError>()
  String failed(FormatException exception) => 'failed';
}

@ControllerAdvice()
class Errors {
  @MessageExceptionHandler<TimeoutException>()
  String invalid(@Header('user') String user, ArgumentError error) => 'invalid';
}
''',
      [
        'Notes.failed: @MessageExceptionHandler<StateError>() handles',
        'handles what its parameter FormatException exception cannot take',
        'Errors.invalid: @MessageExceptionHandler<TimeoutException>() handles',
        'handles what its parameter ArgumentError error cannot take',
      ],
    );

    _fails(
      'two handlers of one class for the same type',
      '''
@Controller()
class Notes {
  @MessageExceptionHandler<StateError>()
  @MessageExceptionHandler<FormatException>()
  String failed() => 'failed';

  @MessageExceptionHandler()
  String closed(StateError error) => 'closed';

  @MessageExceptionHandler()
  String malformed(String text, FormatException exception) => 'malformed';
}
''',
      [
        'Ambiguous exception handlers: Notes.failed and Notes.closed both',
        'Notes.failed and Notes.closed both handle StateError',
        'Notes.failed and Notes.malformed both handle FormatException',
      ],
    );

    test(
      'the same type in two classes, and its subtype in one, build',
      () async {
        final result = await _build('''
@Controller()
class Notes {
  @MessageExceptionHandler()
  String failed(Exception exception) => 'failed';

  @MessageExceptionHandler()
  String malformed(FormatException exception) => 'malformed';
}

@ControllerAdvice()
class Errors {
  @MessageExceptionHandler<FormatException>()
  String malformed() => 'malformed';
}
''');
        expect(result.succeeded, isTrue, reason: result.errors);
      },
    );
  });
}
