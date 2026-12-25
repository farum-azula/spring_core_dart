// tool/publish.dart: a dry run passes with the one warning a package new
// since the last release gets (its changelog has no section of the current
// version, only `## Unreleased`), and fails with any other.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../package_dirs.dart';
import '../publish.dart'
    show
        acceptedDryRun,
        invalidTopics,
        markdownBudget,
        notPublished,
        oversizedMarkdown,
        unrepeatedFormatterOptions;
import '../version.dart' as family;

const _versionWarning =
    "* /x/CHANGELOG.md doesn't mention current version (0.7.0).\n"
    'Package has 1 warning and 5 hints.';

// The repository: the tests run from it, or from tool/.
final String _repository = Directory('tool').existsSync()
    ? Directory.current.path
    : Directory.current.parent.path;

void main() {
  late Directory package;

  setUp(() => package = Directory.systemTemp.createTempSync('publish_'));
  tearDown(() => package.deleteSync(recursive: true));

  void changelog(String text) =>
      File(p.join(package.path, 'CHANGELOG.md')).writeAsStringSync(text);

  // publish.yml names its packages by hand, a job or a matrix entry each, so a
  // package without one stays at its old version and no job fails.
  test('publish.yml publishes every package of the family once, but those '
      'kept off pub.dev', () {
    final workflow = File(
      p.join(_repository, '.github', 'workflows', 'publish.yml'),
    ).readAsStringSync();
    final named = [
      for (final line in workflow.split('\n'))
        if (RegExp(
          r'^\s+- spring_|^\s+package: \[|--package spring_',
        ).hasMatch(line))
          for (final name in RegExp(r'\bspring_\w+').allMatches(line)) name[0]!,
    ];

    expect(
      named,
      unorderedEquals(family.family.where((it) => !notPublished.contains(it))),
    );
  });

  group('the topics pub.dev refuses at the upload, not in a dry run', () {
    test('a topic must start with a letter', () {
      expect(
        invalidTopics('name: x\ntopics:\n  - flutter\n  - 3d\n  - scene\n'),
        ['3d'],
      );
    });

    test('lowercase, no double dash, no dash at the end, two letters at '
        'least, five topics at most', () {
      expect(
        invalidTopics(
          'topics:\n  - State\n  - a--b\n  - web-\n  - x\n'
          '  - spring\n  - dart\n  - one-too-many\n\nenvironment:\n',
        ),
        ['State', 'a--b', 'web-', 'x', 'dart', 'one-too-many'],
      );
    });

    test('good topics, and a pubspec without any', () {
      expect(
        invalidTopics('topics:\n  - dependency-injection\n  - http2\n'),
        isEmpty,
      );
      expect(invalidTopics('name: x\nversion: 1.0.0\n'), isEmpty);
    });

    test('every package of the family has topics pub.dev takes', () {
      for (final package in family.family) {
        final pubspec = File(
          p.join(
            _repository,
            packageDir(package, root: _repository),
            'pubspec.yaml',
          ),
        );
        expect(
          invalidTopics(pubspec.readAsStringSync()),
          isEmpty,
          reason: package,
        );
      }
    });
  });

  group('the markdown pub.dev refuses at the upload, not in a dry run', () {
    void markdown(String name, int bytes) => File(
      p.join(package.path, name),
    ).writeAsStringSync('#' * bytes);

    test('a README or a CHANGELOG over the budget is named with its size', () {
      markdown('README.md', markdownBudget + 1);
      markdown('CHANGELOG.md', markdownBudget + 2);
      expect(oversizedMarkdown(package.path), [
        'README.md (${markdownBudget + 1} bytes)',
        'CHANGELOG.md (${markdownBudget + 2} bytes)',
      ]);
    });

    test('files within the budget, or missing, pass', () {
      markdown('README.md', markdownBudget);
      expect(oversizedMarkdown(package.path), isEmpty);
    });

    test('every package of the family is within the budget', () {
      for (final package in family.family) {
        expect(
          oversizedMarkdown(
            p.join(_repository, packageDir(package, root: _repository)),
          ),
          isEmpty,
          reason: package,
        );
      }
    });
  });

  group('the formatter pub.dev formats a package with', () {
    const workspace =
        'include: package:lints/recommended.yaml\n'
        'formatter:\n'
        '  page_width: 80\n'
        '  trailing_commas: preserve\n';
    void options(String text) => File(
      p.join(package.path, 'analysis_options.yaml'),
    ).writeAsStringSync(text);

    test("a package repeating the workspace's options passes", () {
      options(
        'include: ../../../analysis_options.yaml\n'
        'formatter:\n'
        '  page_width: 80\n'
        '  trailing_commas: preserve\n',
      );
      expect(
        unrepeatedFormatterOptions(package.path, workspaceOptions: workspace),
        isEmpty,
      );
    });

    test('a package without its own options misses them all', () {
      expect(
        unrepeatedFormatterOptions(package.path, workspaceOptions: workspace),
        ['page_width: 80', 'trailing_commas: preserve'],
      );
    });

    test('an include alone, or another value, is named', () {
      options('include: ../../../analysis_options.yaml\n');
      expect(
        unrepeatedFormatterOptions(package.path, workspaceOptions: workspace),
        ['page_width: 80', 'trailing_commas: preserve'],
      );
      options('formatter:\n  page_width: 80\n  trailing_commas: automate\n');
      expect(
        unrepeatedFormatterOptions(package.path, workspaceOptions: workspace),
        ['trailing_commas: preserve'],
      );
    });

    test("every package of the family repeats the workspace's", () {
      final workspaceOptions = File(
        p.join(_repository, 'analysis_options.yaml'),
      ).readAsStringSync();
      for (final package in family.family) {
        expect(
          unrepeatedFormatterOptions(
            p.join(_repository, packageDir(package, root: _repository)),
            workspaceOptions: workspaceOptions,
          ),
          isEmpty,
          reason: package,
        );
      }
    });
  });

  test('a new package with an Unreleased section passes', () {
    changelog('## Unreleased\n\n- First version.\n');
    expect(acceptedDryRun(_versionWarning, package.path), isTrue);
  });

  test('without an Unreleased section the warning fails', () {
    changelog('## 0.6.3\n\n- Old.\n');
    expect(acceptedDryRun(_versionWarning, package.path), isFalse);
  });

  test('another warning fails', () {
    changelog('## Unreleased\n\n- First version.\n');
    expect(
      acceptedDryRun(
        "* /x/CHANGELOG.md doesn't mention current version (0.7.0).\n"
        '* 6 checked-in files are modified in git.\n'
        'Package has 2 warnings and 5 hints.',
        package.path,
      ),
      isFalse,
    );
    expect(
      acceptedDryRun(
        '* 6 checked-in files are modified in git.\nPackage has 1 warning.',
        package.path,
      ),
      isFalse,
    );
  });
}
