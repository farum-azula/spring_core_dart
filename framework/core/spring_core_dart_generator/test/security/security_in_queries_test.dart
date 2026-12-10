// The current user in the SpEL of repository queries: an application that
// depends on the data starter and spring_security_core gets Spring
// Security's extension (the bean of spring_security_core's
// auto-configuration), and its `@Query` expressions read `authentication`,
// `principal` and the functions of `@PreAuthorize` at each call, compiled or
// interpreted, over a real store. Without spring_security_core's
// auto-configuration there is no extension: with the startup checks the
// start fails naming it; without them the context starts, and a query that
// uses it fails its call with the interpreter's error. The application is
// built, written out and run in its own process.
@TestOn('vm')
@Tags(['integration'])
library;

import 'package:test/test.dart';

import '../support/generated_app.dart';

const _pubspec = '''
name: pkg
publish_to: none
environment:
  sdk: ^3.13.0
dependencies:
  spring_boot_starter_data: any
  spring_security_core: any
  sqlite3: any
''';

const _library = '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('notes')
class Note {
  Note({this.id, required this.owner, required this.text});

  @Id()
  int? id;

  String owner;
  String text;
}

@Repository()
abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  // Compiled: the user's name.
  @Query('select * from notes where owner = :#{authentication?.name} '
      'order by id')
  Future<List<Note>> mine();

  // Compiled: a function of @PreAuthorize decides.
  @Query("select * from notes where :#{hasRole('ADMIN')} "
      'or owner = :#{authentication?.name} order by id')
  Future<List<Note>> visible();

  // Interpreted: the principal is an Object to the build.
  @Query('select * from notes where owner = :#{principal.username} '
      'order by id')
  Future<List<Note>> byPrincipal();

  // Interpreted: hasAnyRole takes any number of names.
  @Query("select * from notes where :#{hasAnyRole('ADMIN', 'AUDITOR')} "
      'order by id')
  Future<List<Note>> audited();
}
''';

const _main = r'''
import 'dart:convert';
import 'dart:io';

import 'package:pkg/app.dart';
import 'package:spring_boot_dart/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_security_core.dart';

import 'spring_gen/main.spring.dart';

Future<String> owners(Future<List<Note>> Function() body) async {
  try {
    return [for (final note in await body()) note.owner].join(',');
  } on Object catch (error) {
    // The repository's InvalidDataAccessApiUsageException says why.
    return '$error'.contains("'authentication'")
        ? 'no authentication'
        : 'error';
  }
}


Future<T> as<T>(String? name, List<String> roles, Future<T> Function() body) {
  if (name == null) {
    return SecurityContextHolder.runWithContext(body, SecurityContextImpl());
  }
  final user = User.withUsername(name).password(null).roles(roles).build();
  return SecurityContextHolder.runWithContext(
    body,
    SecurityContextImpl(
      UsernamePasswordAuthenticationToken.authenticated(
        user,
        null,
        user.authorities,
      ),
    ),
  );
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final database = await Directory.systemTemp.createTemp('spring_query_user_');
  final context = await runApplicationAsync([
    '--spring.main.banner-mode=off',
    '--logging.level.root=off',
    '--spring.main.web-application-type=none',
    '--spring.datasource.url=sqlite:file:${database.path}/notes.db',
    '--spring.data.jdbc.schema=create',
    ...args,
  ]);
  final notes = context.getBean<NoteRepository>();
  await notes.save(Note(owner: 'ada', text: 'a'));
  await notes.save(Note(owner: 'bob', text: 'b'));
  Future<Map<String, String>> all() async => {
    'mine': await owners(notes.mine),
    'visible': await owners(notes.visible),
    'byPrincipal': await owners(notes.byPrincipal),
    'audited': await owners(notes.audited),
  };
  final result = {
    'ada': await as('ada', ['USER'], all),
    'bob': await as('bob', ['USER'], all),
    'root': await as('root', ['ADMIN'], all),
    'auditor': await as('auditor', ['AUDITOR'], all),
    'nobody': await as(null, const [], all),
    'extension': context.containsBean('securityEvaluationContextExtension'),
  };
  context.close();

  // The application's module without spring_security_core's
  // auto-configuration: no MethodSecurityExpressionHandler.
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterDataAutoConfiguration)
      .withUserConfiguration($application)
      .withPropertyValues([
        'logging.level.root=off',
        'spring.datasource.url=sqlite:file:${database.path}/excluded.db',
        'spring.data.jdbc.schema=create',
      ])
      .runAsync((started) async {
        final notes = started.getBean<NoteRepository>();
        result['excluded'] = {
          'extensions': started.context
              .getBeansOfType<EvaluationContextExtension>()
              .length,
          'mine': await as('ada', ['USER'], () => owners(notes.mine)),
          'byPrincipal': await as(
            'ada',
            ['USER'],
            () => owners(notes.byPrincipal),
          ),
        };
      });
  // The same with the startup checks: the start fails naming the
  // extension the compiled queries read.
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterDataAutoConfiguration)
      .withAutoConfiguration(springBootStarterDataStartupChecksAutoConfiguration)
      .withUserConfiguration($application)
      .withPropertyValues([
        'logging.level.root=off',
        'spring.datasource.url=sqlite:file:${database.path}/checked.db',
        'spring.data.jdbc.schema=create',
      ])
      .runAsync((started) async {
        final failure = '${started.startupFailure}';
        result['checked'] = {
          'failed': started.hasFailed,
          'named': failure.contains(
            'NoteRepository.mine: its compiled expressions read the '
            'EvaluationContextExtension "security"',
          ),
        };
      });
  print('RESULT ${jsonEncode(result)}');
  await database.delete(recursive: true);
  exit(0);
}
''';

void main() {
  test('each user reads their own rows, at each call', () async {
    expect(
      await runGeneratedApp({
        'pubspec.yaml': _pubspec,
        'lib/app.dart': _library,
        'bin/main.dart': _main,
      }, sqlite: true),
      {
        'ada': {
          'mine': 'ada',
          'visible': 'ada',
          'byPrincipal': 'ada',
          'audited': '',
        },
        'bob': {
          'mine': 'bob',
          'visible': 'bob',
          'byPrincipal': 'bob',
          'audited': '',
        },
        'root': {
          'mine': '',
          'visible': 'ada,bob',
          'byPrincipal': '',
          'audited': 'ada,bob',
        },
        'auditor': {
          'mine': '',
          'visible': '',
          'byPrincipal': '',
          'audited': 'ada,bob',
        },
        // No user: no name to compare, and no principal to read.
        'nobody': {
          'mine': '',
          'visible': '',
          'byPrincipal': 'error',
          'audited': '',
        },
        'extension': true,
        // spring_security_core's auto-configuration left out: no
        // extension. The context starts; a query compiled for it fails, and
        // the interpreter's error (no 'authentication' on the arguments) is
        // its answer; an interpreted one cannot read the principal.
        'excluded': {
          'extensions': 0,
          'mine': 'no authentication',
          'byPrincipal': 'error',
        },
        // With the startup checks, the start fails naming the extension.
        'checked': {'failed': true, 'named': true},
      },
    );
  }, timeout: const Timeout(Duration(minutes: 25)));
}
