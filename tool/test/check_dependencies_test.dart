// tool/check_dependencies.dart walks below an exception that lists what it
// brings (AllowedPackage.brings): a reviewed package skips the publisher
// check there and only there, anything new below it is checked as usual.
// An exception without `brings` still allows everything below it.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../check_dependencies.dart';

/// A `pub deps --json` resolution: `app` (the workspace package) and the
/// hosted packages with their dependencies.
Map<String, Map<String, Object?>> resolution(
  Map<String, List<String>> dependencies, {
  Map<String, String> sources = const {},
}) => {
  for (final MapEntry(key: name, value: names) in dependencies.entries)
    name: {
      'name': name,
      'kind': name == 'app' ? 'root' : 'transitive',
      'source': name == 'app' ? 'root' : sources[name] ?? 'hosted',
      'dependencies': names,
    },
};

/// The problems [resolution] has under [allowed], with [publishers] as
/// pub.dev's answer (a package missing is published by `dart.dev`).
List<String> problems(
  Map<String, Map<String, Object?>> packages,
  Map<String, AllowedPackage> allowed, {
  Map<String, String?> publishers = const {},
}) {
  final walk = walkDependencies(packages, {'app'}, allowed: allowed);
  return publisherProblems(
    walk.reached,
    packages,
    {
      for (final name in hostedPackages(walk.reached, packages))
        name: publishers.containsKey(name) ? publishers[name] : 'dart.dev',
    },
    brought: walk.brought,
  );
}

void main() {
  const agent = AllowedPackage(
    'An agent library outside the Dart team.',
    brings: {'parser', 'signals'},
  );

  test('a new package below an exception with brings fails', () {
    final packages = resolution({
      'app': ['agent'],
      'agent': ['parser', 'signals', 'newcomer', 'collection'],
      'parser': [],
      'signals': [],
      'newcomer': [],
      'collection': [],
    });
    expect(
      problems(
        packages,
        {'agent': agent},
        publishers: {
          'parser': 'parser.example',
          'signals': null,
          'newcomer': 'newcomer.example',
        },
      ),
      ['newcomer: published by newcomer.example (app → agent → newcomer)'],
    );
  });

  test('the listed packages pass below it, the Dart team packages too', () {
    final packages = resolution({
      'app': ['agent'],
      'agent': ['parser', 'collection'],
      'parser': ['signals', 'meta'],
      'signals': [],
      'collection': [],
      'meta': [],
    });
    final walk = walkDependencies(packages, {'app'}, allowed: {'agent': agent});
    expect(walk.exceptions, {'agent'});
    expect(walk.brought.keys, unorderedEquals(['parser', 'signals']));
    expect(walk.reached.keys, unorderedEquals(['collection', 'meta']));
    expect(
      problems(
        packages,
        {'agent': agent},
        publishers: {'parser': 'parser.example', 'signals': null},
      ),
      isEmpty,
    );
  });

  test("a listed package's own new dependency fails", () {
    final packages = resolution({
      'app': ['agent'],
      'agent': ['parser'],
      'parser': ['runtime'],
      'runtime': [],
    });
    const problem =
        'runtime: published by nobody (no verified publisher) '
        '(app → agent → parser → runtime)';
    expect(
      problems(
        packages,
        {'agent': agent},
        publishers: {'runtime': null},
      ),
      [problem],
    );
  });

  test('a listed package reached outside the exception fails', () {
    final packages = resolution({
      'app': ['parser', 'agent'],
      'agent': ['parser'],
      'parser': [],
    });
    expect(
      problems(
        packages,
        {'agent': agent},
        publishers: {'parser': 'parser.example'},
      ),
      ['parser: published by parser.example (app → parser)'],
    );
  });

  test('a package met below the exception first is still checked outside '
      'it', () {
    // The walk takes `agent` first: `shared` is met below it, where
    // `parser` is allowed, before `app → shared → parser`.
    final packages = resolution({
      'app': ['shared', 'agent'],
      'agent': ['shared'],
      'shared': ['parser'],
      'parser': [],
    });
    expect(
      problems(
        packages,
        {'agent': agent},
        publishers: {'parser': 'parser.example'},
      ),
      ['parser: published by parser.example (app → shared → parser)'],
    );
  });

  test('a package not from pub.dev below the exception fails', () {
    final packages = resolution(
      {
        'app': ['agent'],
        'agent': ['forked'],
        'forked': [],
      },
      sources: {'forked': 'git'},
    );
    expect(problems(packages, {'agent': agent}), [
      'forked: from git, not pub.dev (app → agent → forked)',
    ]);
  });

  test('a listed package taken from git instead of pub.dev fails', () {
    final packages = resolution(
      {
        'app': ['agent'],
        'agent': ['parser'],
        'parser': [],
      },
      sources: {'parser': 'git'},
    );
    expect(
      problems(packages, {
        'agent': const AllowedPackage('The agent.', brings: {'parser'}),
      }),
      ['parser: from git, not pub.dev (app → agent → parser)'],
    );
  });

  test('an exception without brings allows everything below it', () {
    final packages = resolution({
      'app': ['driver'],
      'driver': ['buffer'],
      'buffer': ['charcode'],
      'charcode': [],
    });
    final walk = walkDependencies(
      packages,
      {'app'},
      allowed: {'driver': const AllowedPackage('A database driver.')},
    );
    expect(walk.exceptions, {'driver'});
    expect(walk.reached, isEmpty);
    expect(walk.brought, isEmpty);
  });

  test('an exception for another workspace package is checked itself', () {
    final packages = resolution({
      'app': ['agent'],
      'agent': [],
    });
    expect(
      problems(
        packages,
        {
          'agent': const AllowedPackage(
            'For another starter.',
            onlyIn: {'other'},
            brings: {},
          ),
        },
        publishers: {'agent': 'agent.example'},
      ),
      ['agent: published by agent.example (app → agent)'],
    );
  });

  group('the A2UI exceptions', () {
    const a2ui = [
      'a2ui_core',
      'a2ui_flutter',
      'a2ui_agent',
      'json_schema_builder',
    ];

    test('list what they bring and check the rest', () {
      for (final name in a2ui) {
        expect(allowedPackages[name]!.brings, isNotNull, reason: name);
      }
      expect(allowedPackages['a2ui_core']!.brings, {'preact_signals'});
      expect(allowedPackages['a2ui_flutter']!.brings, isEmpty);
      expect(allowedPackages['a2ui_agent']!.brings, {'antlr4'});
      expect(allowedPackages['json_schema_builder']!.brings, {
        'decimal',
        'rational',
        'email_validator',
      });
    });

    test('docs/dependencies.md names what each brings', () {
      final doc = File(p.join('docs', 'dependencies.md')).readAsStringSync();
      for (final name in a2ui) {
        final row = doc
            .split('\n')
            .firstWhere((line) => line.startsWith('| `$name` |'));
        for (final brought in allowedPackages[name]!.brings!) {
          expect(row, contains('`$brought`'), reason: name);
        }
      }
    });
  });
}
