// What the scan of the mappers decides, for the emitter: each mapper's
// class (its dependencies, its fields, its methods) with the code of each
// method as functions of the writer, so the scan checks everything and the
// emitter only names types and local variables.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';

/// What the code of a mapper is written with: the module's emission (types
/// and imports, seen from the mapper's [element]) and the local names of
/// the method being written.
final class MappingCode {
  /// The code of a method of the mapper [element], named in [names].
  MappingCode(this.emission, this.element, this.names);

  /// The module's emission.
  final ModuleEmission emission;

  /// The mapper class.
  final Element element;

  /// The names the method's code has taken.
  final LocalNames names;

  /// [type] as written in the generated code.
  Reference type(DartType type) => emission.anyType(type, element);

  /// The public type [name] of `spring_core_dart`.
  Reference spring(String name) => emission.spring(name);

  /// `MappingConversions.[name]`.
  Expression conversion(String name) =>
      spring('MappingConversions').property(name);

  /// A new local name made of [base].
  String local(String base) => names.take(base);
}

/// The local names of one generated method: its parameters' and those it
/// takes for its own variables, each once.
final class LocalNames {
  /// Names besides [taken].
  LocalNames(Iterable<String> taken) : _taken = {...taken};

  final Set<String> _taken;

  /// [base], or `base2`, `base3`... when taken; taken from now on.
  String take(String base) {
    if (_taken.add(base)) {
      return base;
    }
    for (var i = 2; ; i++) {
      final name = '$base$i';
      if (_taken.add(name)) {
        return name;
      }
    }
  }
}

/// The code of a value.
typedef ValueCode = Expression Function(MappingCode code);

/// The code turning [value] (of a known type, never `null`) into a value of
/// another type.
typedef Convert = Expression Function(MappingCode code, Expression value);

/// The statements of a method's body.
typedef BodyCode = List<Code> Function(MappingCode code);

/// One field the generated mapper gets from the container: a mapper it
/// uses, a bean its expressions name, a property placeholder resolved when
/// it is made.
final class MapperDependency {
  /// The private field [name] of [type] (an `ObjectProvider` of it when
  /// [provider]), set from [point] by a positional constructor parameter.
  const MapperDependency(
    this.name,
    this.point,
    this.type, {
    this.provider = false,
  });

  /// The field's name (`_customerMapper`).
  final String name;

  /// What the container injects.
  final InjectionPoint point;

  /// The field's type, or the type its `ObjectProvider` provides.
  final DartType type;

  /// Whether the field is an `ObjectProvider` of [type], asked at the call.
  final bool provider;
}

/// A static field of the generated mapper set once: a compiled pattern, a
/// constant that is no Dart constant.
final class MapperField {
  /// The field [name] of [type], set to [value].
  const MapperField(this.name, this.type, this.value);

  /// The field's name (private).
  final String name;

  /// The field's type.
  final Reference Function(MappingCode code) type;

  /// The value, computed once.
  final ValueCode value;
}

/// One method the generated mapper implements.
final class MapperMethodPlan {
  /// The implementation of [member] (from [method]) with [body].
  const MapperMethodPlan(this.method, this.member, this.body);

  /// The abstract method.
  final MethodElement method;

  /// Its signature as the override repeats it.
  final ProxyMember member;

  /// The statements of its body.
  final BodyCode body;
}

/// A mapper method that is also a `ValueConverter<source, target>` bean.
final class MapperConverter {
  /// [method], from [source] to [target].
  const MapperConverter(this.method, this.source, this.target);

  /// The method's name.
  final String method;

  /// Its source type.
  final DartType source;

  /// Its result type.
  final DartType target;
}

/// A `@Mapper` class of the module and what its generated class needs.
final class MapperModel {
  /// The mapper [element], implemented by [className].
  MapperModel(this.element, this.className);

  /// The `@Mapper` class.
  final ClassElement element;

  /// The generated class (`_$OrderMapperImpl`).
  final String className;

  /// The constructor of [element] the generated class calls; `null` for an
  /// interface, which it implements.
  ConstructorElement? superConstructor;

  /// The parameters of [superConstructor], which the generated
  /// constructor forwards after its own.
  List<ProxyParameter> superParameters = const [];

  /// What the container passes to [superConstructor].
  List<Argument> superArguments = const [];

  /// The mappers it uses, the beans and placeholders its expressions
  /// read, in the order of the constructor's first parameters.
  final dependencies = <MapperDependency>[];

  /// The fields set once.
  final fields = <MapperField>[];

  /// The methods it implements, in the order of the class.
  final methods = <MapperMethodPlan>[];

  /// Its methods that are converters too.
  final converters = <MapperConverter>[];
}

/// The bean of a `@Mapper` class, made as its generated class.
final class MapperCreation extends PackageCreation {
  /// The creation of [model]'s bean.
  MapperCreation(this.model);

  /// The mapper.
  final MapperModel model;

  @override
  List<Argument> get arguments => [
    for (final dependency in model.dependencies) Argument(dependency.point),
    ...model.superArguments,
  ];
}

/// The mappers of one module, in the order of their classes.
final class MappingModuleModel {
  /// The model of [module].
  static MappingModuleModel of(ModuleModel module) =>
      module.packageModel(MappingModuleModel.new);

  /// The mappers.
  final mappers = <MapperModel>[];
}
