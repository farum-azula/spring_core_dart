import 'dart:io';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show CloudPlatform, Sha256;
import 'package:spring_boot_starter_edge/src/edge_platform.dart';
import 'package:spring_boot_starter_edge/src/function_build/edge_build_checks.dart';
import 'package:spring_boot_starter_edge/src/function_build/entry_templates.dart';

/// What the application is compiled to.
enum EdgeTarget {
  /// `dart compile js`: one script; runs on every platform.
  js,

  /// `dart compile wasm` (WasmGC): `app.wasm` with its `app.mjs`, and a
  /// loader in place of the script. The platform's runtime must have
  /// WasmGC.
  wasm,
}

/// What a build wrote.
final class EdgeBuildResult {
  /// The files in [directory], the size of the compiled application, and
  /// what the build could not check ([warnings]).
  const EdgeBuildResult(
    this.directory,
    this.files,
    this.scriptBytes, {
    this.warnings = const [],
  });

  /// The directory of the function.
  final Directory directory;

  /// The names of the files written there.
  final List<String> files;

  /// The size of the compiled application (`main.js`, or `app.wasm`), in
  /// bytes.
  final int scriptBytes;

  /// What the checks before the compiler could not decide: beans of
  /// another platform whose conditions the configuration alone does not
  /// decide, a configuration or metadata that could not be read. The
  /// function may still fail to start for them.
  final List<String> warnings;
}

/// Compiles an application to JavaScript and writes the entry file of a
/// platform next to it.
///
/// ```dart
/// final result = await EdgeBuild(
///   platform: EdgePlatform.supabase,
///   name: 'api',
/// ).run();
/// ```
///
/// The compile command is `dart compile js -O<n>` with
/// `-DSPRING_ALL_PLATFORMS=true`, `-Ddart.vm.product=true` and
/// `-Dspring.main.cloud-platform=<platform>`: the first definition keeps the
/// modules of a server (the web and the security starters), which a
/// JavaScript build otherwise leaves out as code for a browser; the second
/// makes it a release build for the build switches, as `dart compile exe`
/// and `flutter build --release` are (`dart compile js` and `wasm` do not
/// define it), so the debug part (the startup checks, the statement
/// logging of a profile, the hot-reload entry points) is left out. [debug]
/// keeps it. The third is the platform ([EdgePlatform.cloudPlatform]):
/// `CloudPlatform.getActive` gives it in the function, where most
/// platforms set no variable to detect it by.
///
/// Before it compiles, the build checks the function against its platform
/// and stops with an [EdgeBuildCheckException] that reports every problem
/// at once: a `spring.main.cloud-platform` of another platform in the
/// configuration (the files below `lib/resources/` and the profiles that
/// [defines] activate) or in [defines], and a bean of the application or
/// of a module its build keeps that requires another platform
/// (`@RequiresCloudPlatform`) and that the configuration brings in.
final class EdgeBuild {
  /// A build of [entry] (from [application], the application's directory)
  /// for [platform].
  EdgeBuild({
    required this.platform,
    this.name = 'api',
    this.entry = 'bin/main.dart',
    this.output,
    this.optimization = 2,
    this.streaming = false,
    this.target = EdgeTarget.js,
    this.path = '/*',
    this.defines = const {},
    this.debug = false,
    Directory? application,
    this.dart = 'dart',
  }) : application = application ?? Directory.current;

  /// The platform.
  final EdgePlatform platform;

  /// The name of the function: its directory on Supabase, where it is
  /// also the first segment of every path; the Worker's name in a new
  /// `wrangler.toml`.
  final String name;

  /// The Dart file with `main`, from [application].
  final String entry;

  /// The directory of the function, from [application]; `null` for the
  /// platform's default.
  final String? output;

  /// The `-O` level of `dart compile js`, 0 to 4.
  final int optimization;

  /// On AWS: a response-streaming handler.
  final bool streaming;

  /// JavaScript, or WebAssembly.
  final EdgeTarget target;

  /// On Netlify: the paths the function answers.
  final String path;

  /// More `-D` definitions for the compiler.
  final Map<String, String> defines;

  /// Whether the function keeps the debug part of the application (no
  /// `-Ddart.vm.product=true`): the startup checks and the other modules
  /// a release build leaves out.
  final bool debug;

  /// The application's directory.
  final Directory application;

  /// The `dart` executable.
  final String dart;

  /// The definitions the compiler gets besides the build's own: [defines]
  /// and the platform as `spring.main.cloud-platform`, unless a definition
  /// names it in some spelling (the checks refuse one of another
  /// platform).
  Map<String, String> get compiledDefines {
    String lenient(String name) =>
        name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
    final named = defines.keys.any(
      (key) => lenient(key) == lenient(CloudPlatform.propertyName),
    );
    return {
      if (!named)
        CloudPlatform.propertyName: platform.cloudPlatform.propertyValue,
      ...defines,
    };
  }

  /// The directory the function is written to.
  Directory get directory {
    final path =
        output ??
        (platform.namedDirectory
            ? '${platform.defaultOutput}/$name'
            : platform.defaultOutput);
    return Directory(
      path.startsWith('/') ? path : '${application.path}/$path',
    );
  }

  // A WebAssembly build of a platform that runs only that of an older
  // Dart than [dart]: refused, before anything is compiled, with what
  // works instead.
  Future<void> _checkWasmDart() async {
    final newest = platform.newestWasmDart;
    if (newest == null) {
      return;
    }
    final version = await _dartVersion();
    if (version == null || !_newerMinor(version, newest)) {
      return;
    }
    final minor = newest.split('.').take(2).join('.');
    throw UnsupportedError(
      'A WebAssembly build for ${platform.name} works only when Dart '
      '$minor compiles it, until Supabase updates its Edge Runtime: '
      "${platform.wasmLimit}. This build's Dart is $version. Build it "
      'with Dart $minor (--dart <the dart of a Dart $newest SDK>), or with '
      '--target js.',
    );
  }

  // The version of [dart] (`3.14.0`); `null` when it does not say.
  Future<String?> _dartVersion() async {
    final ProcessResult result;
    try {
      result = await Process.run(dart, const ['--version']);
    } on ProcessException {
      return null;
    }
    return RegExp(
      r'(\d+\.\d+\.\d+)',
    ).firstMatch('${result.stdout}${result.stderr}')?.group(1);
  }

  // Whether [version] is of a later minor version than [newest].
  static bool _newerMinor(String version, String newest) {
    List<int> minor(String v) => [
      for (final part in v.split('.').take(2)) int.parse(part),
    ];
    final (a, b) = (minor(version), minor(newest));
    return a[0] != b[0] ? a[0] > b[0] : a[1] > b[1];
  }

  // The `.wasm` files of the application's lib/resources/, copied under
  // modules/ of the Worker: their paths there and their sha256. A Worker
  // compiles no WebAssembly at run time; wrangler compiles what it
  // imports when the Worker is deployed.
  Future<Map<String, String>> _wasmModules(Directory out) async {
    final resources = Directory('${application.path}/lib/resources');
    if (!resources.existsSync()) {
      return const {};
    }
    final found = [
      for (final entity in resources.listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.wasm')) entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
    final modules = <String, String>{};
    for (final file in found) {
      final relative = file.path
          .substring(resources.path.length + 1)
          .replaceAll(r'\', '/');
      final bytes = await file.readAsBytes();
      final copy = File('${out.path}/modules/$relative');
      await copy.parent.create(recursive: true);
      await copy.writeAsBytes(bytes);
      modules['modules/$relative'] = Sha256.hex(Sha256.digest(bytes));
    }
    return modules;
  }

  /// Checks, compiles and writes. Throws an [EdgeBuildCheckException]
  /// with every problem of the function on its platform before anything
  /// is compiled or written, a [ProcessException] with the compiler's
  /// output when the application does not compile, and an
  /// [UnsupportedError] for a WebAssembly build that [dart] is too new
  /// for on the platform ([EdgePlatform.newestWasmDart]).
  Future<EdgeBuildResult> run() async {
    final definitions = compiledDefines;
    final checks = EdgeBuildChecks(
      platform: platform,
      application: application,
      defines: definitions,
    )..run();
    if (checks.problems.isNotEmpty) {
      throw EdgeBuildCheckException(platform, checks.problems);
    }
    if (target == EdgeTarget.wasm) {
      await _checkWasmDart();
    }
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$').hasMatch(name)) {
      throw ArgumentError.value(
        name,
        'name',
        'Letters, digits, "-" and "_" only',
      );
    }
    await directory.create(recursive: true);
    final node = platform.runtime == 'node';
    // What the entry file imports: the program, or the loader of the
    // WebAssembly module.
    final script = switch (target) {
      EdgeTarget.js => node ? 'main.cjs' : 'main.js',
      EdgeTarget.wasm => node ? 'main.mjs' : 'main.js',
    };
    final compiled = target == EdgeTarget.js ? script : 'app.wasm';
    final arguments = [
      'compile',
      target.name,
      '-O$optimization',
      '-DSPRING_ALL_PLATFORMS=true',
      if (!debug) '-Ddart.vm.product=true',
      for (final MapEntry(:key, :value) in definitions.entries) '-D$key=$value',
      if (target == EdgeTarget.js) '--no-source-maps',
      '-o',
      '${directory.path}/$compiled',
      entry,
    ];
    final out = directory;
    final compile = await Process.run(
      dart,
      arguments,
      workingDirectory: application.path,
    );
    if (compile.exitCode != 0) {
      throw ProcessException(
        dart,
        arguments,
        '${compile.stdout}\n${compile.stderr}',
        compile.exitCode,
      );
    }
    // What the compiler writes besides the program.
    for (final extra in [
      '$compiled.deps',
      'app.wasm.map',
      'app.support.js',
    ]) {
      final file = File('${out.path}/$extra');
      if (file.existsSync()) {
        await file.delete();
      }
    }
    final files = <String>[compiled, 'prelude.js'];
    await File('${out.path}/prelude.js').writeAsString(preludeScript);
    if (target == EdgeTarget.wasm) {
      await File(
        '${out.path}/$script',
      ).writeAsString(wasmLoader(platform.runtime));
      files.addAll(['app.mjs', script]);
    }
    // The entry imports the program under its name.
    String entryOf(String template) => node
        ? template.replaceFirst('import "./main.cjs";', 'import "./$script";')
        : template;
    Future<void> write(String name, String content) async {
      await File('${out.path}/$name').writeAsString(content);
      files.add(name);
    }

    switch (platform) {
      case EdgePlatform.supabase:
        await write('index.ts', supabaseEntry(name));
      case EdgePlatform.cloudflare:
        final modules = await _wasmModules(out);
        if (modules.isEmpty) {
          await write('worker.mjs', cloudflareEntry);
        } else {
          files.addAll(modules.keys);
          await write('modules.js', wasmModulesScript(modules));
          await write(
            'worker.mjs',
            cloudflareEntry.replaceFirst(
              'import "./main.js";',
              'import "./modules.js";\nimport "./main.js";',
            ),
          );
        }
        // The Worker's configuration is the application's: next to its
        // pubspec.yaml (or, when someone put one there, next to the
        // Worker). Written once.
        final config = File('${application.path}/wrangler.toml');
        if (!config.existsSync() &&
            !File('${out.path}/wrangler.toml').existsSync()) {
          final today = DateTime.now().toUtc().toIso8601String();
          final root = '${application.absolute.path}/';
          final worker = '${out.absolute.path}/worker.mjs';
          await config.writeAsString(
            wranglerConfig(
              name,
              today.substring(0, 10),
              main: worker.startsWith(root)
                  ? worker.substring(root.length)
                  : worker,
            ),
          );
          files.add('wrangler.toml (in the application)');
        }
      case EdgePlatform.aws:
        await write('index.mjs', entryOf(awsEntry(streaming: streaming)));
      case EdgePlatform.deno:
        await write('main.ts', denoEntry);
      case EdgePlatform.netlify:
        await write('index.js', netlifyEntry(path));
      case EdgePlatform.vercel:
        await write('index.mjs', entryOf(vercelEntry));
    }
    return EdgeBuildResult(
      out,
      files,
      File('${out.path}/$compiled').lengthSync(),
      warnings: checks.warnings,
    );
  }
}
