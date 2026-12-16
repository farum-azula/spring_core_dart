/// The build of a function, as code: what
/// `dart run spring_boot_starter_edge:build` does. For build scripts and
/// tests; an application's code does not import it (it needs `dart:io`).
library;

export 'src/edge_platform.dart';
export 'src/function_build/deploy_workflow.dart';
export 'src/function_build/edge_build.dart';
export 'src/function_build/edge_build_checks.dart' show EdgeBuildCheckException;
export 'src/function_build/entry_templates.dart';
