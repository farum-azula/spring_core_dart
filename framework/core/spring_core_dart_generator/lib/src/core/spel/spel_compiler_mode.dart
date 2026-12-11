// Whether the build writes the compiled form of the SpEL of annotations:
// `spring.expression.compiler.mode` of the application's configuration,
// Spring's key. `mixed`, the default, writes it, and the run time
// interprets an expression only when its compiled form throws (Spring's
// mixed mode); `off` writes none, so the generated code holds no compiled
// expression and every one is interpreted, as Spring's default. The build
// checks the expressions either way.
//
// ```yaml
// spring:
//   expression:
//     compiler:
//       mode: off
// ```

import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';

/// The key of the switch.
const spelCompilerModeKey = 'spring.expression.compiler.mode';

/// How the build treats the SpEL of annotations
/// ([spelCompilerModeKey]).
enum SpelCompilerMode {
  /// No compiled form is written: the run time interprets every
  /// expression.
  off,

  /// The compiled form is written; the run time interprets an expression
  /// when it throws. The default.
  mixed;

  /// Whether the build writes the compiled form.
  bool get compiles => this == mixed;

  static final _modes = Expando<SpelCompilerMode>('SpEL compiler mode');

  /// The mode the configuration [resources] (the module's files by path
  /// below `lib/resources/`) sets, read once for them. Throws an
  /// [InvalidGenerationSource] for a value that is no mode (Spring's
  /// `immediate` included: a compiled expression here always leaves a
  /// failure to the interpreter).
  static SpelCompilerMode of(Map<String, String> resources) =>
      _modes[resources] ??= _read(resources);

  static SpelCompilerMode _read(Map<String, String> resources) {
    final value = BuildKeys(() => resources).property(spelCompilerModeKey);
    if (value == null) {
      return mixed;
    }
    return values.where((mode) => mode.name == value).firstOrNull ??
        (throw InvalidGenerationSource(
          '$spelCompilerModeKey: "$value" is no mode of the build: use '
          'mixed (the default: the SpEL of annotations is compiled, and '
          'interpreted when its compiled form fails) or off (every '
          'expression is interpreted).',
        ));
  }
}
