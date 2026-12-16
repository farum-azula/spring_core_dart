// What the build of a function knows of the platform before it compiles:
// it compiles the platform in (spring.main.cloud-platform), and it refuses,
// in one report, a configuration that names another platform and the beans
// of the application and its dependencies that require another platform
// and that its configuration brings in (spring_metadata.json), the AI
// starter's Supabase embedding model of this workspace among them.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_edge/build.dart';
import 'package:test/test.dart';

// A dart that compiles nothing: a build that gets past its checks fails
// with a ProcessException carrying the compiler's arguments.
String _fakeDart() {
  final directory = Directory.systemTemp.createTempSync('spring_dart_');
  addTearDown(() => directory.deleteSync(recursive: true));
  final file = File('${directory.path}/dart')
    ..writeAsStringSync(
      '#!/bin/sh\n'
      'if [ "\$1" = "--version" ]; then\n'
      '  echo "Dart SDK version: 3.13.0 (stable)"; exit 0\n'
      'fi\n'
      'echo "not compiled" >&2; exit 3\n',
    );
  Process.runSync('chmod', ['+x', file.path]);
  return file.path;
}

Map<String, Object?> _bean(
  String name, {
  List<String> platforms = const [],
  List<String> conditions = const [],
  List<String> profiles = const [],
  List<String>? modules,
  String package = 'app',
}) => {
  'name': name,
  'type': 'Object',
  'types': ['Object'],
  'scope': 'singleton',
  'primary': false,
  'qualifiers': <String>[],
  'profiles': profiles,
  'conditions': conditions,
  'requiredCloudPlatforms': ?(platforms.isEmpty ? null : platforms),
  'modules': ?modules,
  'source': 'package:$package/src/$name.dart',
  'line': 7,
  'injects': <Object?>[],
  'members': <Object?>[],
};

// The embedding model of a starter that only the Supabase Edge Runtime
// has, chosen by a property.
final Map<String, Object?> _edgeEmbeddings = _bean(
  'edgeEmbeddingModel',
  package: 'ai_starter',
  platforms: ['supabase'],
  conditions: [
    "@ConditionalOnProperty('app.ai.embedding', havingValue: 'edge')",
    '@ConditionalOnMissingBean(EmbeddingModel)',
  ],
  modules: ['aiStarterAutoConfiguration'],
);

/// An application in a temporary workspace: its configuration files
/// (below `lib/resources/`), its metadata's beans, and a dependency
/// `ai_starter` with [starterBeans].
Directory _application({
  Map<String, String> resources = const {},
  List<Map<String, Object?>> beans = const [],
  List<Map<String, Object?>> starterBeans = const [],
  List<String>? autoConfigurations = const ['aiStarterAutoConfiguration'],
}) {
  final root = Directory.systemTemp.createTempSync('spring_edge_app_');
  addTearDown(() => root.deleteSync(recursive: true));
  void write(String path, String text) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  write(
    '.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        {'name': 'app', 'rootUri': '../app', 'packageUri': 'lib/'},
        {
          'name': 'ai_starter',
          'rootUri': '../ai_starter',
          'packageUri': 'lib/',
        },
        {'name': 'no_metadata', 'rootUri': '../none', 'packageUri': 'lib/'},
      ],
    }),
  );
  write('app/pubspec.yaml', 'name: app\n');
  for (final MapEntry(key: path, value: text) in resources.entries) {
    write('app/lib/resources/$path', text);
  }
  write(
    'app/lib/spring_gen/spring_metadata.json',
    jsonEncode({
      'version': 1,
      'package': 'app',
      'properties': <Object?>[],
      'hints': <Object?>[],
      'beans': beans,
      'profiles': <String>[],
      'autoConfigurations': ?autoConfigurations,
    }),
  );
  write(
    'ai_starter/lib/spring_gen/spring_metadata.json',
    jsonEncode({
      'version': 1,
      'package': 'ai_starter',
      'properties': <Object?>[],
      'hints': <Object?>[],
      'beans': starterBeans,
      'profiles': <String>[],
    }),
  );
  return Directory('${root.path}/app');
}

/// An application whose build keeps the Supabase embedding module of the
/// AI starter of this workspace, read from that starter's own
/// `spring_metadata.json`, with [applicationYml] as its configuration;
/// `null` outside the workspace, where the starter is not resolved.
Directory? _applicationOnAiStarter(String applicationYml) {
  final library = Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_boot_starter_ai/'),
  );
  if (library == null) {
    return null;
  }
  final starter = library.resolve('..');
  final root = Directory.systemTemp.createTempSync('spring_edge_ai_app_');
  addTearDown(() => root.deleteSync(recursive: true));
  void write(String path, String text) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  write(
    '.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        {'name': 'app', 'rootUri': '../app', 'packageUri': 'lib/'},
        {
          'name': 'spring_boot_starter_ai',
          'rootUri': '$starter',
          'packageUri': 'lib/',
        },
      ],
    }),
  );
  write('app/pubspec.yaml', 'name: app\n');
  write('app/lib/resources/application.yml', applicationYml);
  write(
    'app/lib/spring_gen/spring_metadata.json',
    jsonEncode({
      'version': 1,
      'package': 'app',
      'properties': <Object?>[],
      'hints': <Object?>[],
      'beans': <Object?>[],
      'profiles': <String>[],
      'autoConfigurations': [
        'springBootStarterAiSupabaseEmbeddingAutoConfiguration',
      ],
    }),
  );
  return Directory('${root.path}/app');
}

EdgeBuild _build(
  Directory application,
  EdgePlatform platform, {
  Map<String, String> defines = const {},
}) {
  final output = Directory.systemTemp.createTempSync('spring_edge_out_');
  addTearDown(() => output.deleteSync(recursive: true));
  return EdgeBuild(
    platform: platform,
    application: application,
    output: output.path,
    defines: defines,
    dart: _fakeDart(),
  );
}

// The problems of the build's report, or `null` when it got past its
// checks to the compiler.
Future<List<String>?> _problems(EdgeBuild build) async {
  try {
    await build.run();
  } on EdgeBuildCheckException catch (error) {
    return error.problems;
  } on ProcessException {
    return null;
  }
  fail('the fake compiles nothing');
}

void main() {
  test('each platform of the build is a cloud platform', () {
    expect(
      {for (final p in EdgePlatform.values) p: p.cloudPlatform},
      {
        EdgePlatform.supabase: CloudPlatform.supabase,
        EdgePlatform.cloudflare: CloudPlatform.cloudflare,
        EdgePlatform.aws: CloudPlatform.awsLambda,
        EdgePlatform.deno: CloudPlatform.denoDeploy,
        EdgePlatform.netlify: CloudPlatform.netlify,
        EdgePlatform.vercel: CloudPlatform.vercel,
      },
    );
  });

  test('the build compiles the platform in', () async {
    for (final (platform, value) in [
      (EdgePlatform.supabase, 'supabase'),
      (EdgePlatform.aws, 'aws-lambda'),
      (EdgePlatform.deno, 'deno-deploy'),
    ]) {
      try {
        await _build(_application(), platform).run();
        fail('the fake compiles nothing');
      } on ProcessException catch (error) {
        expect(
          error.arguments,
          contains('-Dspring.main.cloud-platform=$value'),
          reason: platform.name,
        );
      }
    }
  }, testOn: 'posix');

  group('the configuration', () {
    test('naming another platform stops the build before it compiles, '
        'naming both', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.yml':
                  'spring:\n  main:\n    cloud-platform: kubernetes\n',
            },
          ),
          EdgePlatform.supabase,
        ),
      );
      expect(problems, [
        allOf(
          contains("spring.main.cloud-platform is 'kubernetes'"),
          contains('application.yml'),
          contains('--platform supabase'),
          contains('spring.main.cloud-platform=supabase'),
        ),
      ]);
    }, testOn: 'posix');

    test('naming the platform of the build builds', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.properties':
                  'spring.main.cloud-platform=AWS_LAMBDA\n',
            },
          ),
          EdgePlatform.aws,
        ),
      );
      expect(problems, isNull);
    }, testOn: 'posix');

    test('a definition of another platform stops the build too', () async {
      final problems = await _problems(
        _build(
          _application(),
          EdgePlatform.cloudflare,
          defines: {'SPRING_MAIN_CLOUDPLATFORM': 'vercel'},
        ),
      );
      expect(problems, [
        allOf(
          contains('-DSPRING_MAIN_CLOUDPLATFORM=vercel'),
          contains('--platform cloudflare'),
        ),
      ]);
    }, testOn: 'posix');
  });

  group('the beans', () {
    test("a dependency's bean of another platform that the configuration "
        'selects stops the build, naming the bean, the platforms and the '
        'property', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.yml': 'app:\n  ai:\n    embedding: edge\n',
            },
            starterBeans: [_edgeEmbeddings],
          ),
          EdgePlatform.cloudflare,
        ),
      );
      expect(problems, [
        allOf(
          contains("'edgeEmbeddingModel'"),
          contains('package:ai_starter/src/edgeEmbeddingModel.dart'),
          contains('works only on supabase'),
          contains('--platform cloudflare'),
          contains('app.ai.embedding=edge'),
        ),
      ]);
    }, testOn: 'posix');

    test('one the configuration does not select is no problem', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.yml': 'app:\n  ai:\n    embedding: local\n',
            },
            starterBeans: [_edgeEmbeddings],
          ),
          EdgePlatform.cloudflare,
        ),
      );
      expect(problems, isNull);
    }, testOn: 'posix');

    test('on its own platform it builds', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.yml': 'app:\n  ai:\n    embedding: edge\n',
            },
            starterBeans: [_edgeEmbeddings],
          ),
          EdgePlatform.supabase,
        ),
      );
      expect(problems, isNull);
    }, testOn: 'posix');

    test('one of a module the build leaves out is no problem', () async {
      final problems = await _problems(
        _build(
          _application(
            resources: {
              'application.yml': 'app:\n  ai:\n    embedding: edge\n',
            },
            starterBeans: [_edgeEmbeddings],
            autoConfigurations: const [],
          ),
          EdgePlatform.cloudflare,
        ),
      );
      expect(problems, isNull);
    }, testOn: 'posix');

    test('one conditional on its own platform is never in the build of '
        'another', () async {
      final problems = await _problems(
        _build(
          _application(
            beans: [
              _bean(
                'cronEndpoint',
                platforms: ['supabase'],
                conditions: [
                  '@ConditionalOnCloudPlatform(CloudPlatform.supabase)',
                ],
              ),
            ],
          ),
          EdgePlatform.vercel,
        ),
      );
      expect(problems, isNull);
    }, testOn: 'posix');

    test('a profile the build activates counts', () async {
      final application = _application(
        resources: {
          'application-prod.yml': 'app:\n  ai:\n    embedding: edge\n',
        },
        starterBeans: [_edgeEmbeddings],
      );
      expect(
        await _problems(_build(application, EdgePlatform.netlify)),
        isNull,
      );
      expect(
        await _problems(
          _build(
            application,
            EdgePlatform.netlify,
            defines: {'SPRING_PROFILES_ACTIVE': 'prod'},
          ),
        ),
        [contains("'edgeEmbeddingModel'")],
      );
    }, testOn: 'posix');

    test(
      "the application's own bean without a condition stops the build",
      () async {
        final problems = await _problems(
          _build(
            _application(
              beans: [
                _bean('denoKv', platforms: ['deno-deploy']),
              ],
            ),
            EdgePlatform.vercel,
          ),
        );
        expect(problems, [
          allOf(
            contains("'denoKv'"),
            contains('works only on deno-deploy'),
            contains('--platform vercel'),
            contains('@ConditionalOnCloudPlatform'),
          ),
        ]);
      },
      testOn: 'posix',
    );

    test("the AI starter's Supabase embedding model, which "
        'spring.ai.model.embedding: supabase brings in, stops a build for '
        'another platform, naming the property', () async {
      final application = _applicationOnAiStarter(
        'spring:\n  ai:\n    model:\n      embedding: supabase\n',
      );
      if (application == null) {
        markTestSkipped('spring_boot_starter_ai is not in this workspace');
        return;
      }
      final problems = await _problems(
        _build(application, EdgePlatform.cloudflare),
      );
      expect(problems, [
        allOf(
          contains("'supabaseEmbeddingModel'"),
          contains('works only on supabase'),
          contains('--platform cloudflare'),
          contains('spring.ai.model.embedding=supabase'),
          contains('--platform supabase'),
        ),
      ]);
      expect(
        await _problems(_build(application, EdgePlatform.supabase)),
        isNull,
      );
    }, testOn: 'posix');
  });

  test('every problem is in one report', () async {
    final problems = await _problems(
      _build(
        _application(
          resources: {
            'application.yml':
                'spring.main.cloud-platform: heroku\n'
                'app:\n  ai:\n    embedding: edge\n',
          },
          beans: [
            _bean('denoKv', platforms: ['deno-deploy']),
          ],
          starterBeans: [_edgeEmbeddings],
        ),
        EdgePlatform.cloudflare,
      ),
    );
    expect(problems, hasLength(3));
    try {
      await _build(
        _application(
          beans: [
            _bean('denoKv', platforms: ['deno-deploy']),
            _bean('cronEndpoint', platforms: ['supabase']),
          ],
        ),
        EdgePlatform.vercel,
      ).run();
      fail('the build must stop');
    } on EdgeBuildCheckException catch (error) {
      expect(
        error.message,
        allOf(
          startsWith('The function cannot be built for vercel'),
          contains("'denoKv'"),
          contains("'cronEndpoint'"),
        ),
      );
    }
  }, testOn: 'posix');

  test('the command prints the report and builds nothing', () async {
    final output = Directory.systemTemp.createTempSync('spring_edge_cmd_');
    addTearDown(() => output.deleteSync(recursive: true));
    final result = await Process.run(Platform.resolvedExecutable, [
      'run',
      'spring_boot_starter_edge:build',
      '--platform',
      'supabase',
      '--dart',
      _fakeDart(),
      '--output',
      output.path,
      '-Dspring.main.cloud-platform=kubernetes',
    ]);
    expect(result.exitCode, 1);
    expect(
      '${result.stderr}',
      allOf(
        contains('The function cannot be built for supabase'),
        contains('-Dspring.main.cloud-platform=kubernetes'),
        isNot(contains('not compiled')),
      ),
    );
    expect(output.listSync(), isEmpty);
  }, testOn: 'posix');
}
