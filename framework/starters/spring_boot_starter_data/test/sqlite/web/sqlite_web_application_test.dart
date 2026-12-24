// An ordinary application (app/notes_app.dart: a migration, a repository, a
// transactional service) started in a real browser with the code the
// generator wrote for it, and the reports of the starts that fail. Run as
// sqlite_web_driver_test.dart says.
@TestOn('browser')
library;

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:test/test.dart';

import '../../spring_gen/sqlite/web/app/notes_app.spring.dart';
import 'app/notes_app.dart';
import 'support.dart';

// The generator leaves the starter's own auto-configuration out of the
// starter's test applications.
final _application = SpringApplication(
  [$application],
  autoConfigurations: [
    ...springApplication.autoConfigurations,
    springBootStarterDataAutoConfiguration,
  ],
  autoConfigurationMetadata: springApplication.autoConfigurationMetadata,
);

void main() {
  Future<T> running<T>(
    String name,
    Future<T> Function(ApplicationContext context) action, {
    List<String> arguments = const [],
    String? url,
  }) async {
    final context = await _application.runAsync([
      '--spring.main.banner-mode=off',
      '--spring.datasource.url=${url ?? 'sqlite:file:$name'}',
      '--spring.datasource.sqlite.busy-timeout=300',
      ...arguments,
    ]);
    try {
      return await action(context);
    } finally {
      await context.closeAsync();
    }
  }

  // The report of a start that fails.
  Future<FailureAnalysis> report(
    String name, {
    List<String> arguments = const [],
    String? url,
  }) async {
    final error = await failureOf(
      () => running(
        name,
        (context) async => null,
        arguments: arguments,
        url: url,
      ),
    );
    final analysis = const DataFailureAnalyzer().analyze(error);
    expect(analysis, isNotNull, reason: '$error');
    return analysis!;
  }

  test(
    'migrates, saves and queries, and finds it all at the next start',
    () async {
      final name = newName();
      await running(name, (context) async {
        final notebook = context.getBean<Notebook>();
        await notebook.writeAll(['milk', 'bread', 'mail']);
        expect(await notebook.titles('m'), ['mail', 'milk']);
      });
      await running(name, (context) async {
        expect(await context.getBean<Notebook>().count(), 3);
        final notes = await context.getBean<NoteRepository>().findAll();
        expect(notes.first.id, 1);
        expect(notes.first.writtenAt, DateTime.utc(2026));
      });
    },
  );

  test('a failed @Transactional method leaves nothing', () async {
    await running(newName(), (context) async {
      final notebook = context.getBean<Notebook>();
      final error = await failureOf(() => notebook.writeAll(['a', 'b', 'a']));
      expect(error, isA<DuplicateKeyException>());
      expect(await notebook.count(), 0);
    });
  });

  test('writers at once wait for each other', () async {
    await running(newName(), (context) async {
      final notebook = context.getBean<Notebook>();
      await [
        for (var i = 0; i < 20; i++) notebook.writeAll(['$i-a', '$i-b']),
      ].wait;
      expect(await notebook.count(), 40);
    });
  });

  test('a start without the module says which file, from where, where to put '
      'it and the property', () async {
    final analysis = await report(
      newName(),
      arguments: ['--spring.datasource.sqlite.web.module=missing.wasm'],
    );
    expect(analysis.description, contains('/missing.wasm'));
    expect(
      analysis.action,
      allOf(
        contains('https://github.com/simolus3/sqlite3.dart/releases'),
        contains('beside index.html'),
        contains('spring.datasource.sqlite.web.module'),
      ),
    );
  });

  test('a start while another tab has the database says so', () async {
    final name = newName();
    final other = await WebPage.current.lock('sqlite:$name', Duration.zero);
    final analysis = await report(name);
    expect(analysis.description, contains('open in another tab or window'));
    expect(analysis.action, contains('Close the other tab'));
    await other!.release();
    await running(name, (context) async {});
  });

  test('a start with a PostgreSQL database says a browser cannot', () async {
    final analysis = await report(
      newName(),
      url: 'postgresql://user:pass@localhost:5432/books',
    );
    expect(analysis.description, contains('opens no TCP sockets'));
    expect(analysis.action, contains('spring_boot_starter_supabase'));
  });
}
