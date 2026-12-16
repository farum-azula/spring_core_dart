// What the scan of one mapper keeps while it plans the methods: the
// mapper's options, the methods a value may go through, the helper
// methods, and the fields the generated class gets (the mappers it uses,
// the beans and properties its expressions read, compiled patterns and
// constants).
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_provider.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:code_builder/code_builder.dart';
// The build checks the texts with the runtime's own parsers.
import 'package:spring_core_dart/context.dart' show DecimalPattern;
import 'package:spring_core_dart/mapping.dart' show MappingDateFormat;
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// The scan of one `@Mapper` class.
final class MapperScope {
  /// The scan of [model]'s class with [options], in [scan]; [beans] are the
  /// module's beans by name, which expressions may name, and [otherBeans]
  /// those of the context and of the starters they may name too.
  MapperScope({
    required this.scan,
    required this.model,
    required this.options,
    required this.beans,
    this.otherBeans = const {},
  });

  /// The module's scan.
  final ModuleScan scan;

  /// What the emitter writes.
  final MapperModel model;

  /// The mapper's options, its configuration's beneath.
  final MapperOptions options;

  /// The module's beans by name.
  final Map<String, BeanModel> beans;

  /// The beans of the context and of the starters by name (`environment`,
  /// `jacksonJsonMapper`), which the module's beans hide.
  final Map<String, SpelBean> otherBeans;

  /// The mapper class.
  ClassElement get element => model.element;

  /// Its type.
  InterfaceType get type => element.thisType;

  /// The type system of its library.
  TypeSystem get typeSystem => element.library.typeSystem;

  /// The types of its library.
  TypeProvider get typeProvider => element.library.typeProvider;

  /// The methods a value may go through: the mapper's (its abstract
  /// mapping methods and those with a body) and those of the classes it
  /// uses.
  final methods = <MappingMethod>[];

  /// The helper methods (`@BeforeMapping`, `@AfterMapping`,
  /// `@TargetFactory`, `@MappingCondition`) of the mapper and of the
  /// classes it uses.
  final helpers = <MappingMethod>[];

  /// The warnings of the plans (unmapped properties), logged once the
  /// mapper is scanned.
  final warnings = <String>[];

  final _fieldNames = LocalNames(const []);
  final _patterns = <(String, String), String>{};
  final _uses = <InterfaceType, String>{};
  final _beans = <String, String>{};
  final _providers = <String, String>{};
  final _placeholders = <String, String>{};

  /// The mapper's name, for messages.
  String get name => element.displayName;

  /// The field of the compiled pattern of [kind] (`date` or `number`), a
  /// static field made the first time one is asked for. Throws a
  /// [MappingProblem] for a pattern the formats refuse.
  String pattern(String kind, String pattern) =>
      _patterns.putIfAbsent((kind, pattern), () {
        final formatClass = kind == 'date'
            ? 'MappingDateFormat'
            : 'MappingNumberFormat';
        kind == 'date' ? dateFormat(pattern) : numberFormat(pattern);
        final field = staticField(
          '${kind}Format',
          (code) => code.spring(formatClass),
          (code) => code.spring(formatClass).newInstance([
            code.emission.string(pattern),
          ]),
        );
        return field;
      });

  /// The `dateFormat` [pattern] compiled as the generated mapper compiles
  /// it. Throws a [MappingProblem] for a pattern it refuses.
  MappingDateFormat dateFormat(String pattern) => parsedAtBuild(
    () => MappingDateFormat(pattern),
    (reason) => _noPattern('dateFormat', pattern, reason),
  );

  /// The `numberFormat` [pattern] compiled as the generated mapper compiles
  /// it. Throws a [MappingProblem] for a pattern it refuses.
  DecimalPattern numberFormat(String pattern) => parsedAtBuild(
    () => DecimalPattern(pattern),
    (reason) => _noPattern('numberFormat', pattern, reason),
  );

  static Never _noPattern(String attribute, String pattern, String reason) =>
      throw MappingProblem("the $attribute '$pattern' is no pattern: $reason.");

  /// A static final field of the generated class named after [base],
  /// holding [value].
  String staticField(
    String base,
    Reference Function(MappingCode code) type,
    ValueCode value,
  ) {
    final name = _fieldNames.take('_$base');
    model.fields.add(MapperField(name, type, value));
    return name;
  }

  /// The field of the class [used] of `uses:`, injected by type.
  String useField(InterfaceType used) => _uses.putIfAbsent(used, () {
    final element = used.element;
    final name = _fieldNames.take('_${_decapitalize(element.displayName)}');
    model.dependencies.add(
      MapperDependency(
        name,
        InjectionPoint(kind: PointKind.single, type: used, optional: false),
        used,
      ),
    );
    return name;
  });

  /// The field of the bean [beanName] of [type], which an expression
  /// names.
  String beanField(String beanName, InterfaceType type) =>
      _beans.putIfAbsent(beanName, () {
        final name = _fieldNames.take('_${_identifier(beanName)}');
        model.dependencies.add(
          MapperDependency(
            name,
            InjectionPoint(
              kind: PointKind.single,
              type: type,
              optional: false,
              qualifier: beanName,
            ),
            type,
          ),
        );
        return name;
      });

  /// The field of an `ObjectProvider` of the bean [beanName] of [type],
  /// which an expression names and an auto-configuration registers only
  /// under a condition: looked up at the call.
  String providerField(String beanName, InterfaceType type) =>
      _providers.putIfAbsent(beanName, () {
        final name = _fieldNames.take('_${_identifier(beanName)}');
        model.dependencies.add(
          MapperDependency(
            name,
            InjectionPoint(
              kind: PointKind.provider,
              type: type,
              optional: false,
              qualifier: beanName,
            ),
            type,
            provider: true,
          ),
        );
        return name;
      });

  /// The field holding the property placeholder [text] (`${app.currency}`)
  /// resolved when the mapper is made.
  String placeholderField(String text) => _placeholders.putIfAbsent(text, () {
    final key = text.substring(2, text.length - 1).split(':').first;
    final name = _fieldNames.take('_${_identifier(key)}');
    final string = typeProvider.stringType;
    model.dependencies.add(
      MapperDependency(
        name,
        InjectionPoint(
          kind: PointKind.value,
          type: string,
          optional: false,
          expression: text,
        ),
        string,
      ),
    );
    return name;
  });

  /// The type [type] without `?`.
  DartType nonNull(DartType type) => typeSystem.promoteToNonNull(type);
}

/// What [parse] returns, run while the build runs with a parser of the
/// runtime (a pattern, a constant); [refuse] gets the reason of whatever
/// the parser throws, so a text the runtime refuses fails the build in its
/// report instead of stopping it with a stack trace.
T parsedAtBuild<T>(T Function() parse, Never Function(String reason) refuse) {
  try {
    return parse();
  } on MappingProblem {
    rethrow;
  } on FormatException catch (error) {
    refuse(error.message);
  } on ArgumentError catch (error) {
    refuse('${error.message}');
  } on Object catch (error) {
    refuse('$error');
  }
}

String _decapitalize(String name) =>
    name.isEmpty ? name : '${name[0].toLowerCase()}${name.substring(1)}';

// A Dart identifier of [text] (`app.currency-code` -> `appCurrencyCode`).
String _identifier(String text) {
  final words = text
      .split(RegExp('[^A-Za-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) {
    return 'value';
  }
  final buffer = StringBuffer(_decapitalize(words.first));
  for (final word in words.skip(1)) {
    buffer.write('${word[0].toUpperCase()}${word.substring(1)}');
  }
  final name = buffer.toString();
  return RegExp('^[0-9]').hasMatch(name) ? 'v$name' : name;
}
