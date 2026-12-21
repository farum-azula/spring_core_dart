// Dependency policy: the packages of this repository use only each other,
// the Dart SDK and packages published by the Dart / Google teams on
// pub.dev — transitive dependencies included. Anything else needs an entry
// in [allowedPackages] with a reason (and, ideally, the workspace packages
// allowed to pull it).
//
//   dart pub get
//   dart run tool/check_dependencies.dart
//   dart run tool/check_dependencies.dart --flutter   # the Flutter packages
//
// Run in CI after `dart pub get`; it asks pub.dev who publishes each hosted
// package. The Flutter packages are outside the pub workspace (flutter_test
// pins package versions that the workspace's package:test cannot use):
// `--flutter` checks each of [flutterPackages] from its own lock file
// (after `flutter pub get` there), with the packages of this repository it
// reaches by path.
import 'dart:convert';
import 'dart:io';

import 'package_dirs.dart';
import 'version.dart' show experimental;

/// pub.dev publishers whose packages are allowed: the Dart and Google
/// teams.
const allowedPublishers = {
  'dart.dev',
  'tools.dart.dev',
  'labs.dart.dev',
  'google.dev',
  'flutter.dev',
};

/// Packages that end up in applications: their (non-dev) dependencies must
/// be packages of this repository only, not even Dart-team packages. New
/// runtime starters belong here too.
const repositoryOnly = {
  'spring_core_dart',
  'spring_boot_dart',
  'spring_boot_starter_logging',
  'spring_boot_actuator',
  'spring_boot_starter_scheduling',
  'spring_boot_starter_cache',
  'spring_boot_starter_data',
  'spring_web_dart',
  'spring_messaging_core',
  'spring_search_core',
  'spring_ffi_core',
  'spring_boot_starter_telegram',
  'spring_boot_starter_restclient',
  'spring_boot_starter_ai',
  'spring_boot_starter_websocket',
  'spring_boot_starter_supabase',
  'spring_boot_starter_web',
  'spring_boot_starter_edge',
  'spring_boot_starter_actuator',
  'spring_security_core',
  'spring_boot_starter_oauth2_client',
  'spring_boot_starter_security',
  'spring_boot_starter_flutter',
  'spring_boot_starter_flutter_material',
  'spring_boot_starter_flutter_cupertino',
  'spring_boot_starter_flutter_security',
  'spring_boot_starter_flutter_navigation',
  'spring_boot_starter_flutter_scene',
  'spring_boot_starter_flutter_signals',
  'spring_boot_starter_flutter_ai',
};

/// Packages outside the pub workspace, with their own resolution (Flutter:
/// `flutter_test` pins versions the workspace cannot use); checked with
/// `--flutter`. The Flutter SDK's packages count as the SDK.
/// Packages of the family's other repositories, taken by git (not on
/// pub.dev): the design systems of github.com/farum-azula/themes.
const familyGitPackages = {'neon_ui'};

const flutterPackages = [
  'spring_boot_starter_flutter',
  'spring_boot_starter_flutter_material',
  'spring_boot_starter_flutter_cupertino',
  'spring_boot_starter_flutter_security',
  'spring_boot_starter_flutter_navigation',
  'spring_boot_starter_flutter_scene',
  'spring_boot_starter_flutter_signals',
  'spring_boot_starter_flutter_ai',
  'example/flutter_guide',
  'example/scene',
  'example/bloc',
  'example/themes/neon_ui',
  'example/themes/neon',
  'example/themes/material',
  'example/themes/cupertino',
  'example/static_site/app',
  'example/seo_site',
  'example/supabase/app',
  'example/ai_chat',
  'example/telegram_notes_app',
  'example/debug_tour',
];

/// Dart-team packages that [repositoryOnly] packages may depend on anyway,
/// with the reason (their own dependencies must still be the Dart team's).
const repositoryOnlyExceptions = {
  'a2ui_core':
      "The Flutter team's A2UI (labs.flutter.dev): the messages and the "
      "surfaces' state of spring_boot_starter_ai's A2UI (its catalog and "
      'agent, behind spring.ai.a2ui.enabled) and of '
      'spring_boot_starter_flutter_ai (repositoryOnlyExceptionsOnlyIn: '
      'those starters alone).',
  'a2ui_flutter':
      "The Flutter team's A2UI rendering and basic catalog "
      '(labs.flutter.dev), for spring_boot_starter_flutter_ai alone.',
  'a2ui_agent':
      "The Flutter team's A2UI prompt and reply parsing (labs.flutter.dev), "
      'for spring_boot_starter_ai and spring_boot_starter_flutter_ai alone.',
  'json_schema_builder':
      "The schemas of A2UI's components (labs.flutter.dev, A2UI's own), for "
      'spring_boot_starter_ai and spring_boot_starter_flutter_ai alone.',
  'yaml':
      "application.yml config files out of the box, like Spring Boot's "
      "SnakeYAML; the Dart team's YAML parser (spring_core_dart).",
  'clock':
      'The fakeable current time (tools.dart.dev, no dependencies): the '
      "scheduling starter's TaskScheduler reads clock.now(), which "
      'fake_async and Flutter widget tests move with their fake timers.',
  'path_provider':
      "Where an app's files live (flutter.dev): the Flutter starter points "
      "the data starter's SQLite database at the app's support directory "
      '(spring_boot_starter_flutter; allowed). Its own '
      "dependencies are the Flutter and Dart teams' too.",
  'path_provider_platform_interface':
      "path_provider's platform interface (flutter.dev, the same plugin): "
      'the Flutter starter asks whether a platform implementation is '
      'registered before it reads a directory, as a widget test has none '
      'and the call would wait for ever.',
  'markdown':
      "GitHub's Markdown parser (tools.dart.dev): the Flutter starter's "
      'MarkdownView shows Markdown resources with the theme; the generator '
      "parses the same files for the site's pages, so both read them alike.",
  'material_ui':
      "Material Design (flutter.dev): the Flutter team's library that "
      'replaces package:flutter/material.dart, deprecated in Flutter 3.50; '
      'spring_boot_starter_flutter_material is built on it '
      '(repositoryOnlyExceptionsOnlyIn: that starter alone).',
  'cupertino_ui':
      "The iOS design (flutter.dev): the Flutter team's library that "
      'replaces package:flutter/cupertino.dart, deprecated in Flutter 3.50; '
      'spring_boot_starter_flutter_cupertino is built on it '
      '(repositoryOnlyExceptionsOnlyIn: that starter alone).',
  'material_color_utilities':
      "The Material 3 color math (Google's material.io, pure Dart; an "
      'exception of allowedPackages too): '
      'spring_boot_starter_flutter_cupertino makes the palette of a '
      "theme's seed color with it, without Material's widgets "
      '(repositoryOnlyExceptionsOnlyIn: that starter alone).',
  'flutter_scene':
      'THIRD-PARTY, allowed for one starter: the 3D engine on '
      'Flutter GPU (bdero.dev, an exception of allowedPackages too); '
      'spring_boot_starter_flutter_scene is built on it '
      '(repositoryOnlyExceptionsOnlyIn: that starter alone).',
  'hooks':
      "The Dart team's build hooks (dart.dev): the scene starter's "
      "build_hooks.dart builds the engine's shader bundle in an app's "
      'hook/build.dart (repositoryOnlyExceptionsOnlyIn: that starter '
      'alone).',
  'path':
      "The Dart team's paths (dart.dev): the same build hook writes the "
      "shader manifest with paths relative to the app's root "
      '(repositoryOnlyExceptionsOnlyIn: the scene starter alone).',
  'vector_math':
      "The vectors and matrices of the engine's API (flutter.dev): a "
      'position, a rotation and a colour in linear light are its types '
      '(repositoryOnlyExceptionsOnlyIn: the scene starter alone).',
  'signals_core':
      'THIRD-PARTY, allowed for one starter: reactive state '
      '(rodydavis.com, an exception of allowedPackages too); '
      'spring_boot_starter_flutter_signals is built on it '
      '(repositoryOnlyExceptionsOnlyIn: that starter alone).',
  'pointycastle':
      "THIRD-PARTY, to be removed: Bouncy Castle's Dart port "
      '(bouncycastle.org), RSA, ECDSA, Argon2, PBKDF2, scrypt and SHA-256 '
      'for the security packages and the OAuth2 client until a Dart team '
      'package has them; one file per package uses it '
      '(docs/dependencies.md).',
};

/// The [repositoryOnlyExceptions] that only some [repositoryOnly] packages
/// may depend on (the others are for any of them): the design libraries
/// belong to the two design starters, so `spring_boot_starter_flutter` and
/// the starters built on it stay without one.
const repositoryOnlyExceptionsOnlyIn = {
  'material_ui': {'spring_boot_starter_flutter_material'},
  'cupertino_ui': {'spring_boot_starter_flutter_cupertino'},
  'material_color_utilities': {'spring_boot_starter_flutter_cupertino'},
  'flutter_scene': {'spring_boot_starter_flutter_scene'},
  'hooks': {'spring_boot_starter_flutter_scene'},
  'path': {'spring_boot_starter_flutter_scene'},
  'vector_math': {'spring_boot_starter_flutter_scene'},
  'signals_core': {'spring_boot_starter_flutter_signals'},
  'a2ui_core': {'spring_boot_starter_ai', 'spring_boot_starter_flutter_ai'},
  'a2ui_flutter': {'spring_boot_starter_flutter_ai'},
  'a2ui_agent': {'spring_boot_starter_ai', 'spring_boot_starter_flutter_ai'},
  'json_schema_builder': {
    'spring_boot_starter_ai',
    'spring_boot_starter_flutter_ai',
  },
};

/// A package allowed although it is not published by the Dart team.
final class AllowedPackage {
  /// Allows a package for [reason]; only the workspace packages in [onlyIn]
  /// may pull it (any of them when `null`). What it depends on is allowed
  /// too, but only through it, unless [brings] is given: then what it
  /// depends on is checked as usual, and only the packages [brings] names
  /// skip the publisher check below it.
  const AllowedPackage(this.reason, {this.onlyIn, this.brings});

  /// Why it is allowed.
  final String reason;

  /// Workspace packages that may depend on it (directly or not).
  final Set<String>? onlyIn;

  /// The reviewed packages below it (at any depth) that are not published
  /// by the [allowedPublishers]: they skip the publisher check there, and
  /// only there. Everything else below it is checked as usual, so a new
  /// package it brings fails until it is reviewed and listed. `null`: what
  /// it depends on is not checked (it is allowed through it).
  final Set<String>? brings;
}

/// Exceptions to [allowedPublishers]: the database drivers, for example:
///
/// ```dart
/// 'sqlite3': AllowedPackage(
///   'SQLite driver of spring_boot_starter_data_sqlite',
///   onlyIn: {'spring_boot_starter_data_sqlite'},
/// ),
/// ```
const allowedPackages = {
  // The Flutter team's A2UI, allowed for spring_boot_starter_ai (A2UI
  // without widgets) and spring_boot_starter_flutter_ai (its rendering)
  // alone. Their dependencies are checked (brings): the THIRD-PARTY ones
  // were reviewed (docs/dependencies.md) and are listed, antlr4
  // (lingyu.li, through a2ui_agent), decimal, email_validator and rational
  // (no verified publisher, through json_schema_builder), preact_signals
  // (rodydavis.com, through a2ui_core); any other must be published by
  // the Dart and Flutter teams.
  'a2ui_core': AllowedPackage(
    "The Flutter team's A2UI (labs.flutter.dev) for spring_boot_starter_ai "
    'and spring_boot_starter_flutter_ai; through it THIRD-PARTY '
    'preact_signals (rodydavis.com) and json_schema_builder. Also a dev '
    'dependency of spring_boot_starter_telegram, whose tests read its A2UI '
    'catalog of a Telegram message with it; its runtime never depends on '
    'it.',
    onlyIn: {
      'spring_boot_starter_ai',
      'spring_boot_starter_flutter_ai',
      'spring_boot_starter_telegram',
    },
    brings: {'preact_signals'},
  ),
  'a2ui_flutter': AllowedPackage(
    "The Flutter team's A2UI rendering (labs.flutter.dev) for "
    'spring_boot_starter_flutter_ai; it brings only packages of the '
    'Flutter and Dart teams (video_player, path_parsing).',
    onlyIn: {'spring_boot_starter_flutter_ai'},
    brings: {},
  ),
  'a2ui_agent': AllowedPackage(
    "The Flutter team's A2UI prompt and parsing (labs.flutter.dev) for "
    'spring_boot_starter_ai and spring_boot_starter_flutter_ai; through it '
    'THIRD-PARTY antlr4 (lingyu.li), the parser of the Express format.',
    onlyIn: {'spring_boot_starter_ai', 'spring_boot_starter_flutter_ai'},
    brings: {'antlr4'},
  ),
  'json_schema_builder': AllowedPackage(
    "A2UI's schemas (labs.flutter.dev) for spring_boot_starter_ai and "
    'spring_boot_starter_flutter_ai; through it THIRD-PARTY decimal, '
    'rational and email_validator, without a verified publisher, which '
    'its validation runs in the app or the server (number, email and '
    "format checks of a model's reply). Through a2ui_core, a dev "
    'dependency of spring_boot_starter_telegram too.',
    onlyIn: {
      'spring_boot_starter_ai',
      'spring_boot_starter_flutter_ai',
      'spring_boot_starter_telegram',
    },
    brings: {'decimal', 'rational', 'email_validator'},
  ),
  'postgres': AllowedPackage(
    'The PostgreSQL driver (agilord.com; database drivers are allowed, as '
    'sqlite3): only a dev dependency of spring_boot_starter_data, '
    'to test the driver glue the generator writes into applications that '
    "list postgres themselves; the starter's runtime never depends on it. "
    'It is pure Dart: unlike sqlite3 it needs no entry for the workspace '
    'root. Its own dependencies (buffer, charcode, pool...) are allowed '
    'through it only. And a dependency of load_bench (tool/load_bench, not '
    'published): the database scenarios run on PostgreSQL too. And a dev '
    'dependency of spring_boot_starter_supabase, for the tests of its SQL '
    'path (spring.supabase.db.url). And a dependency of '
    'supabase_example_server (example/supabase/server, not published): the '
    'example shows that SQL path (transactions as the caller), and an '
    'application lists its database driver itself.',
    onlyIn: {
      'spring_boot_starter_data',
      'spring_boot_starter_supabase',
      'load_bench',
      'supabase_example_server',
    },
  ),
  'sqlite3': AllowedPackage(
    'The SQLite driver (database drivers are allowed): only a dev '
    'dependency of spring_boot_starter_data, to test the driver glue the '
    'generator writes into applications that list sqlite3 themselves; the '
    "starter's runtime never depends on it. Also a dev dependency of the "
    'workspace root: `dart test` from the root builds only the native '
    "assets of the root's dependencies. And a dependency of load_bench "
    '(tool/load_bench, not published): the application the load tests '
    'measure lists it for its database scenarios, as any application on '
    'SQLite does. And a dev dependency of spring_boot_starter_ai, for the '
    'tests of its JDBC SessionRepository on SQLite (the generator writes '
    "the same glue into its tests' application); its runtime never "
    'depends on it. And a dependency of debug_tour (example/debug_tour, '
    'not published): its notes are on SQLite, as an application on SQLite '
    'lists the driver itself. And a dependency of combination_checks '
    '(tool/combination_checks, not published): its transactions and '
    'cached queries run on SQLite.',
    onlyIn: {
      'spring_boot_starter_data',
      'spring_boot_starter_ai',
      'spring_core_dart_workspace',
      'load_bench',
      'debug_tour',
      'combination_checks',
    },
  ),
  'very_good_analysis': AllowedPackage(
    "Lint rules of analysis_options.yaml (Very Good Ventures'), the "
    'quality gate of CI; only rules, no code, and only a dev dependency of '
    'the workspace root.',
    onlyIn: {'spring_core_dart_workspace'},
  ),
  'melos': AllowedPackage(
    'Workspace scripts (`dart run melos run check`); a dev tool of the '
    'workspace root, never a dependency of a package.',
    onlyIn: {'spring_core_dart_workspace'},
  ),
  'material_color_utilities': AllowedPackage(
    "The Material 3 color math, published by Google's material.io: "
    'package:flutter still depends on it in Flutter 3.50 (the SDK pins its '
    'version), so every Flutter package gets it; material_ui depends on it '
    'too, and spring_boot_starter_flutter_cupertino lists it itself, for '
    "the palette of a theme's seed color.",
    onlyIn: {
      'spring_boot_starter_flutter',
      'spring_boot_starter_flutter_ai',
      'spring_boot_starter_flutter_material',
      'spring_boot_starter_flutter_cupertino',
      'spring_boot_starter_flutter_security',
      'spring_boot_starter_flutter_navigation',
      'spring_boot_starter_flutter_scene',
      'spring_boot_starter_flutter_signals',
      'scene_showcase',
      'bloc_showcase',
      'neon_books_app',
      'neon_ui',
      'theme_showcase_neon',
      'theme_showcase_material',
      'theme_showcase_cupertino',
      'static_site_app',
      'seo_site_app',
      'supabase_example_app',
      'ai_chat',
      'telegram_notes_app',
      'debug_tour',
    },
  ),
  'pointycastle': AllowedPackage(
    "THIRD-PARTY, to be removed: Bouncy Castle's Dart port (verified "
    'publisher bouncycastle.org), the signatures of JWTs and the password '
    'hashes of the security packages, the SHA-256 of PKCE and the ES256 '
    'DPoP proofs of the OAuth2 client; cryptography must not be written by hand (docs/security.md). '
    'The Flutter guide lists it as a dev dependency only: its '
    'integration test checks the proofs of the platform DPoP keys with a '
    'verifier that is not the code tested. See docs/dependencies.md.',
    onlyIn: {
      'spring_security_core',
      'spring_boot_starter_oauth2_client',
      'spring_boot_starter_security',
      'neon_books_app',
    },
  ),
  'flutter_scene': AllowedPackage(
    'THIRD-PARTY, allowed for one starter: the 3D engine on '
    'Flutter GPU (verified publisher bdero.dev), WebGL2 in a browser and '
    'Impeller elsewhere. spring_boot_starter_flutter_scene is built on '
    'it, and the scene showcase (example/scene, not published) uses its '
    'scene widgets. What it depends on is allowed through it only. See '
    'docs/dependencies.md.',
    onlyIn: {'spring_boot_starter_flutter_scene', 'scene_showcase'},
  ),
  'signals_core': AllowedPackage(
    'THIRD-PARTY, allowed for one starter: reactive state, a '
    'Dart port of Preact signals (verified publisher rodydavis.com). '
    'spring_boot_starter_flutter_signals is built on it; it brings '
    'preact_signals (the same publisher), allowed through it only. See '
    'docs/dependencies.md.',
    onlyIn: {'spring_boot_starter_flutter_signals'},
  ),
  'flutter_bloc': AllowedPackage(
    'THIRD-PARTY, in one example only: Bloc and Cubit (verified publisher '
    'bloclibrary.dev). The Bloc showcase (example/bloc, not published) '
    'shows them as beans of an app with no starter for them; no package '
    'of the family depends on it. What it depends on (bloc, provider, '
    'nested) is allowed through it only. See docs/dependencies.md.',
    onlyIn: {'bloc_showcase'},
  ),
  'node_preamble': AllowedPackage(
    'Pulled by package:test (Dart team) for browser tests; it has no '
    'publisher on pub.dev.',
  ),
};

Future<void> main(List<String> args) async {
  Directory.current = File.fromUri(Platform.script).parent.parent;
  if (args.contains('--flutter')) {
    for (final package in flutterPackages) {
      final directory = packageDir(package);
      // An experimental package is out of CI, which does not resolve it:
      // it is checked where it is resolved (`flutter pub get` there).
      if (experimental.contains(package) &&
          !File('$directory/.dart_tool/package_config.json').existsSync()) {
        stdout.writeln(
          '$directory: experimental and not resolved, skipped '
          '(flutter pub get there to check it).',
        );
        continue;
      }
      await _check(directory, standalone: true);
    }
  } else {
    await _check('.', standalone: false);
  }
}

/// Checks the resolution of [directory]: the workspace root, or a
/// [standalone] package whose repository packages come by path.
Future<void> _check(String directory, {required bool standalone}) async {
  final result = await Process.run(Platform.resolvedExecutable, [
    'pub',
    'deps',
    '--json',
  ], workingDirectory: directory);
  if (result.exitCode != 0) {
    stderr
      ..writeln(
        'pub deps failed in $directory '
        '(run `${standalone ? 'flutter' : 'dart'} pub get` there first):',
      )
      ..write(result.stderr);
    exit(1);
  }
  final json = jsonDecode(result.stdout as String) as Map<String, Object?>;
  final packages = {
    for (final package
        in (json['packages']! as List).cast<Map<String, Object?>>())
      package['name']! as String: package,
  };
  // The workspace packages; for a standalone package, itself and the
  // packages of this repository it reaches by path (checked by the
  // workspace run themselves).
  final workspace = {
    for (final MapEntry(:key, :value) in packages.entries)
      if (value['kind'] == 'root' ||
          (standalone && value['source'] == 'path') ||
          (value['source'] == 'git' && familyGitPackages.contains(key)))
        key,
  };

  // Exceptions only for the Flutter packages are reported by those runs.
  // By package name (the guide's folder is not its name).
  final flutterNames = {
    for (final path in flutterPackages)
      RegExp(
            r'^name:\s*(\S+)',
            multiLine: true,
          )
          .firstMatch(
            File('${packageDir(path)}/pubspec.yaml').readAsStringSync(),
          )!
          .group(1)!,
  };
  final unusedExceptions = {
    for (final MapEntry(:key, :value) in allowedPackages.entries)
      if (standalone == (value.onlyIn?.every(flutterNames.contains) ?? false))
        key,
  };
  final walk = walkDependencies(packages, workspace);
  unusedExceptions.removeAll(walk.exceptions);
  final reached = walk.reached;

  final problems = <String>[];
  for (final name in repositoryOnly) {
    final package = packages[name];
    final here = standalone
        ? (package != null && package['kind'] == 'root')
        : !flutterPackages.contains(name);
    if (!here) {
      continue; // checked with (or without) --flutter
    }
    if (package == null) {
      problems.add('$name: listed in repositoryOnly but not in the workspace');
      continue;
    }
    for (final dependency
        in ((package['directDependencies'] as List?) ?? const [])
            .cast<String>()) {
      // The Flutter SDK (`flutter: sdk: flutter`) counts as the SDK.
      if (!workspace.contains(dependency) &&
          packages[dependency]?['source'] != 'sdk' &&
          !_repositoryOnlyException(dependency, of: name)) {
        problems.add(
          '$dependency: a dependency of $name, which may depend only on '
          'packages of this repository (repositoryOnly)',
        );
      }
    }
  }
  final hosted = hostedPackages(reached, packages);
  problems.addAll(
    publisherProblems(
      reached,
      packages,
      await _publishers(hosted),
      brought: walk.brought,
    ),
  );

  if (problems.isNotEmpty) {
    final scope = standalone ? '$directory: ' : '';
    stderr
      ..writeln(
        '${scope}Dependencies outside the policy (this repository, the Dart '
        'SDK and packages published by ${allowedPublishers.join(', ')}):',
      )
      ..writeln(problems.map((problem) => '  - $problem').join('\n'))
      ..writeln(
        'Remove them, or add an exception with a reason to allowedPackages '
        'in tool/check_dependencies.dart.',
      );
    exit(1);
  }
  if (standalone) {
    final brought = (walk.brought.keys.toList()..sort()).join(', ');
    stdout.writeln(
      '$directory: dependencies ok (${hosted.length} packages from pub.dev, '
      'all published by the Dart and Flutter teams'
      '${brought.isEmpty ? '' : '; reviewed, through an exception: $brought'}'
      ').',
    );
    _reportUnbrought(walk, directory);
    return;
  }
  stdout.writeln(
    'Dependencies ok: ${repositoryOnly.join(', ')} depend only on this '
    'repository (and ${repositoryOnlyExceptions.keys.join(', ')}); '
    '${hosted.length} packages from pub.dev, all published by '
    'the Dart team; exceptions: ${allowedPackages.keys.join(', ')}.',
  );
  if (unusedExceptions.isNotEmpty) {
    stdout.writeln(
      'Exceptions no longer needed: ${unusedExceptions.join(', ')} '
      '(remove them from allowedPackages).',
    );
  }
  _reportUnbrought(walk, directory);
}

// The names of [AllowedPackage.brings] of the exceptions the [walk] went
// through that it did not meet below them: no longer needed.
void _reportUnbrought(DependencyWalk walk, String directory) {
  for (final name in walk.exceptions) {
    final stale = {...?allowedPackages[name]!.brings}
      ..removeAll(walk.brought.keys);
    if (stale.isNotEmpty) {
      stdout.writeln(
        '$directory: $name no longer brings ${stale.join(', ')} '
        '(remove them from its brings in allowedPackages).',
      );
    }
  }
}

/// What [walkDependencies] found.
final class DependencyWalk {
  /// Every package reached outside the exceptions, with one path to it
  /// from a workspace package: each one is checked.
  final Map<String, List<String>> reached = {};

  /// The packages that skipped the publisher check because an exception
  /// above them names them in [AllowedPackage.brings], with one path to
  /// each.
  final Map<String, List<String>> brought = {};

  /// The exceptions the walk went through.
  final Set<String> exceptions = {};
}

/// Walks the resolution [packages] (`pub deps --json`'s, by name) from each
/// of the [workspace] packages.
///
/// An exception of [allowed] that the workspace package may pull is not
/// checked itself; without [AllowedPackage.brings] nothing below it is
/// either. With it, the walk goes on below it: a package it names is
/// [DependencyWalk.brought] (its own dependencies are walked as well),
/// any other is [DependencyWalk.reached] and checked. A package named by a
/// `brings` but reached by another path is checked there.
DependencyWalk walkDependencies(
  Map<String, Map<String, Object?>> packages,
  Set<String> workspace, {
  Map<String, AllowedPackage> allowed = allowedPackages,
}) {
  final walk = DependencyWalk();
  for (final root in workspace) {
    // A path, and the exceptions with `brings` it went through.
    final pending = <(List<String>, Set<String>)>[
      for (final dependency in _dependencies(packages[root]!))
        ([root, dependency], const {}),
    ];
    // A package once for each set of exceptions above it: one reached
    // below an exception may be reached outside it too.
    final seen = <String>{};
    void walkBelow(List<String> path, Set<String> above) {
      final package = packages[path.last];
      if (package != null) {
        for (final dependency in _dependencies(package)) {
          pending.add(([...path, dependency], above));
        }
      }
    }

    while (pending.isNotEmpty) {
      final (path, above) = pending.removeLast();
      final name = path.last;
      if (workspace.contains(name) ||
          !seen.add('$name ${(above.toList()..sort()).join(' ')}')) {
        continue; // workspace packages are checked as roots themselves
      }
      final exception = allowed[name];
      if (exception != null &&
          (exception.onlyIn == null || exception.onlyIn!.contains(root))) {
        walk.exceptions.add(name);
        if (exception.brings != null) {
          walkBelow(path, {...above, name});
        }
        continue;
      }
      if (above.any((owner) => allowed[owner]!.brings!.contains(name))) {
        walk.brought.putIfAbsent(name, () => path);
      } else {
        walk.reached.putIfAbsent(name, () => path);
      }
      walkBelow(path, above);
    }
  }
  return walk;
}

/// The [reached] packages ([DependencyWalk.reached]) to ask pub.dev about:
/// those it hosts, sorted.
List<String> hostedPackages(
  Map<String, List<String>> reached,
  Map<String, Map<String, Object?>> packages,
) => [
  for (final name in reached.keys)
    if (packages[name]?['source'] == 'hosted') name,
]..sort();

/// What is wrong with the [reached] packages: one that is neither of the
/// SDK nor from pub.dev, or one that none of the [allowedPublishers]
/// publishes ([publishers]: pub.dev's answer for each hosted one, `null`
/// for no verified publisher). The [brought] packages (reviewed, through an
/// exception's `brings`) skip the publisher check only: one of them taken
/// from git or a path instead of pub.dev is a problem too. Each problem
/// shows the path to it.
List<String> publisherProblems(
  Map<String, List<String>> reached,
  Map<String, Map<String, Object?>> packages,
  Map<String, String?> publishers, {
  Map<String, List<String>> brought = const {},
}) {
  String path(String name) => (reached[name] ?? brought[name])!.join(' → ');
  const nobody = 'nobody (no verified publisher)';
  return [
    for (final name in [...reached.keys, ...brought.keys])
      if (packages[name]?['source'] case final source
          when source != 'sdk' && source != 'hosted')
        '$name: from $source, not pub.dev (${path(name)})',
    for (final name in hostedPackages(reached, packages))
      if (publishers[name] case final publisher
          when !allowedPublishers.contains(publisher))
        '$name: published by ${publisher ?? nobody} (${path(name)})',
  ];
}

// Whether the [repositoryOnly] package [of] may depend on [dependency]:
// one of [repositoryOnlyExceptions], and one for this package when
// [repositoryOnlyExceptionsOnlyIn] names its packages.
bool _repositoryOnlyException(String dependency, {required String of}) =>
    repositoryOnlyExceptions.containsKey(dependency) &&
    (repositoryOnlyExceptionsOnlyIn[dependency]?.contains(of) ?? true);

List<String> _dependencies(Map<String, Object?> package) => [
  ...((package['dependencies'] as List?) ?? const []).cast<String>(),
];

// The pub.dev publisher of each package (`null`: none), a few requests at
// a time, with retries.
Future<Map<String, String?>> _publishers(List<String> names) async {
  final client = HttpClient();
  final result = <String, String?>{};
  try {
    final queue = [...names];
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final name = queue.removeLast();
        result[name] = await _publisher(client, name);
      }
    }

    await Future.wait([for (var i = 0; i < 8; i++) worker()]);
  } finally {
    client.close();
  }
  return result;
}

Future<String?> _publisher(HttpClient client, String name) async {
  final url = Uri.https('pub.dev', '/api/packages/$name/publisher');
  Object? lastError;
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 200) {
        return (jsonDecode(body) as Map)['publisherId'] as String?;
      }
      lastError = 'HTTP ${response.statusCode}';
    } on Object catch (error) {
      lastError = error;
    }
    await Future<void>.delayed(Duration(seconds: attempt + 1));
  }
  stderr.writeln('Could not ask pub.dev who publishes $name: $lastError');
  exit(1);
}
