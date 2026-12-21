// What the scan of the `@FfiExchange` interfaces decides, for the emitter:
// each interface's module and generated class, and for each of its
// methods the function it calls and how each parameter travels.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';

/// `@FfiExchange` of spring_ffi_core: on an interface its module, on a
/// method its function.
const ffiExchangeChecker = TypeChecker.typeNamedLiterally(
  'FfiExchange',
  inPackage: 'spring_ffi_core',
);

/// How a call's result comes back.
enum FfiResult {
  /// `Future<void>`: nothing.
  none,

  /// `Future<Uint8List>` or a `Stream<Uint8List>`: the binary part
  /// `result`.
  bytes,

  /// Any other `T`: the JSON, read through the `ObjectMapper`.
  json,
}

/// One parameter of a call: a binary part or a JSON argument.
final class FfiArgument {
  /// The parameter [parameter] sent under [wireName].
  const FfiArgument(this.parameter, this.wireName, {required this.isPart});

  /// The parameter's name in Dart.
  final String parameter;

  /// The argument's name in the module (`snake_case`).
  final String wireName;

  /// `true`: a `Uint8List`, sent as a part; `false`: JSON.
  final bool isPart;
}

/// One method of an interface: the function it calls.
final class FfiCall {
  /// The call of [function] that [member] writes.
  const FfiCall({
    required this.method,
    required this.member,
    required this.function,
    required this.stream,
    required this.value,
    required this.result,
    required this.arguments,
  });

  /// The interface's method.
  final MethodElement method;

  /// The signature the generated class writes.
  final ProxyMember member;

  /// The function's name in the module.
  final String function;

  /// `true`: a `Stream<T>`, called with `stream`; `false`: a `Future<T>`.
  final bool stream;

  /// The `T` of the result.
  final DartType value;

  /// How the result comes back.
  final FfiResult result;

  /// The parameters, in order.
  final List<FfiArgument> arguments;
}

/// One `@FfiExchange` interface.
final class FfiExchangeModel {
  /// The interface [element] of the module [module], implemented by the
  /// generated [className].
  FfiExchangeModel(this.element, this.module, this.className);

  /// The interface.
  final ClassElement element;

  /// The module's name, a key of `spring.ffi.modules`.
  final String module;

  /// The generated class (`_$EffectsFfiExchange`).
  final String className;

  /// Its calls, in the order of the methods.
  final calls = <FfiCall>[];
}

/// How the bean of an `@FfiExchange` interface is made: its generated
/// class over the `FfiTemplate` bean.
final class FfiExchangeCreation extends PackageCreation {
  /// The creation of [model]'s bean.
  FfiExchangeCreation(this.model);

  /// The interface.
  final FfiExchangeModel model;
}

/// The `@FfiExchange` interfaces of one module.
final class FfiExchangeModuleModel {
  /// The model of [module], made on first use.
  static FfiExchangeModuleModel of(ModuleModel module) =>
      module.packageModel(FfiExchangeModuleModel.new);

  /// The interfaces, in the order they were scanned.
  final exchanges = <FfiExchangeModel>[];
}

/// [name] in `snake_case`, as Rust names functions and parameters:
/// `countTo` → `count_to`, `readHTTPHeader` → `read_http_header`,
/// `blur2D` → `blur2_d`.
String snakeCase(String name) {
  bool isUpper(String char) =>
      char != char.toLowerCase() && char == char.toUpperCase();
  bool isLower(String char) =>
      char != char.toUpperCase() && char == char.toLowerCase();
  bool isDigit(String char) => '0123456789'.contains(char);
  final out = StringBuffer();
  for (var index = 0; index < name.length; index++) {
    final char = name[index];
    if (index > 0 && isUpper(char)) {
      final before = name[index - 1];
      final after = index + 1 < name.length ? name[index + 1] : '';
      final wordStarts = isLower(before) || isDigit(before);
      final acronymEnds = isUpper(before) && after.isNotEmpty && isLower(after);
      if (wordStarts || acronymEnds) {
        out.write('_');
      }
    }
    out.write(char.toLowerCase());
  }
  return out.toString();
}
