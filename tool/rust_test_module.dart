// Builds the Rust test module of framework/rust/ (the crate
// `spring_ffi_test_module`) for wasm32-wasip1 and copies it to
// spring_ffi_core's example, where the example and the package's tests
// load it (example/lib/resources/modules/greeter.wasm).
//
//   dart run tool/rust_test_module.dart          # build and copy
//   dart run tool/rust_test_module.dart --check  # build, fail if it differs
//
// A panic's location is a path in the binary. The build maps the paths of
// the machine (the toolchain's sources, cargo's registry, the repository)
// to fixed ones, the standard library's to the `/rustc/<commit>` rustc
// writes without its sources installed, so the module holds no home
// directory and two machines with the toolchain of
// framework/rust/rust-toolchain.toml build the same bytes.
import 'dart:io';

const _workspace = 'framework/rust';
const _crate = 'spring_ffi_test_module';
const _target = 'wasm32-wasip1';
const _module =
    'framework/core/spring_ffi_core/example/lib/resources/modules/greeter.wasm';

Future<void> main(List<String> args) async {
  Directory.current = File.fromUri(Platform.script).parent.parent;
  final check = args.contains('--check');
  final sysroot = await _output('rustc', ['--print', 'sysroot']);
  final version = await _output('rustc', ['-vV']);
  final commit = RegExp(
    r'^commit-hash: (\S+)$',
    multiLine: true,
  ).firstMatch(version)?.group(1);
  final cargoHome =
      Platform.environment['CARGO_HOME'] ??
      '${Platform.environment['HOME']}/.cargo';
  final workspace = Directory(_workspace).absolute.path;
  final remaps = {
    '$sysroot/lib/rustlib/src/rust': '/rustc/$commit',
    cargoHome: '/cargo',
    workspace: '/spring_ffi',
  };
  final build = await Process.start(
    'cargo',
    ['build', '--release', '--target', _target, '-p', _crate],
    workingDirectory: _workspace,
    environment: {
      'RUSTFLAGS': [
        for (final MapEntry(:key, :value) in remaps.entries)
          '--remap-path-prefix=$key=$value',
      ].join(' '),
    },
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await build.exitCode;
  if (code != 0) {
    stderr.writeln('cargo build failed ($code)');
    exit(code);
  }
  final built = File('$_workspace/target/$_target/release/$_crate.wasm');
  final bytes = built.readAsBytesSync();
  final text = String.fromCharCodes(bytes);
  final leaked = [
    for (final path in remaps.keys)
      if (text.contains(path)) path,
  ];
  if (leaked.isNotEmpty) {
    stderr.writeln('the module holds paths of this machine: $leaked');
    exit(1);
  }
  final module = File(_module);
  if (check) {
    final same = module.existsSync() && _equal(module.readAsBytesSync(), bytes);
    if (!same) {
      stderr.writeln(
        '$_module differs from the module the Rust sources build: run '
        'dart run tool/rust_test_module.dart and commit it',
      );
      exit(1);
    }
    stdout.writeln('$_module is the module the Rust sources build');
    return;
  }
  module.writeAsBytesSync(bytes);
  stdout.writeln('$_module: ${bytes.length} bytes');
}

Future<String> _output(String executable, List<String> arguments) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: _workspace,
  );
  if (result.exitCode != 0) {
    stderr.writeln('$executable ${arguments.join(' ')} failed');
    exit(result.exitCode);
  }
  final output = result.stdout as String;
  return output.trim();
}

bool _equal(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) {
      return false;
    }
  }
  return true;
}
