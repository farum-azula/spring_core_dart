// spring_core_dart's object mappers in the module build: each `@Mapper`
// class becomes a bean made as a generated class whose methods are the
// mappings written out, checked while the build runs.
import 'package:analyzer/dart/element/element.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_emitter.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scanner.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_placements.dart';

/// The object mappers' part of the module build.
///
/// - A `@Mapper` abstract class (or abstract interface class) is a bean,
///   made as the generated class `_$<Mapper>Impl`, which extends it (or
///   implements an interface) and writes each abstract method out: the
///   target's constructor called with the source's properties, its
///   setters, the conversions between their types, the expressions
///   compiled to Dart. A mapper it uses and a bean an expression names
///   come through the generated constructor.
/// - Each method from one source of the application's own types is a
///   `ValueConverter` bean as well (unless `@Mapper(converters: false)`),
///   which the context adds to its `ConversionService`.
/// - What a mapping cannot do fails the build, all problems in one
///   report: an unknown property (with the closest name), a value with no
///   conversion, two methods that fit, a required constructor parameter
///   nothing fills. A target property nothing fills is a warning
///   (`unmappedTargetPolicy`).
///
/// ```dart
/// // Input:
/// @Mapper()
/// abstract class OrderMapper {
///   @PropertyMapping(target: 'customerName', source: 'customer.name')
///   OrderView toView(Order order);
/// }
///
/// // Output (in the module):
/// final class _$OrderMapperImpl extends OrderMapper {
///   @override
///   OrderView toView(Order order) {
///     return OrderView(id: order.id, customerName: order.customer.name);
///   }
/// }
/// BeanDefinition<OrderMapper>(
///   name: r'orderMapper',
///   create: (r) => _$OrderMapperImpl(),
///   ...),
/// BeanDefinition<ValueConverter<Order, OrderView>>(
///   name: r'orderMapper#toView',
///   create: (r) => ValueConverter<Order, OrderView>.of(
///     r.dependency<OrderMapper>(qualifier: r'orderMapper').toView,
///   ), ...),
/// ```
///
/// Spring (Java): none; MapStruct's annotation processor with
/// `componentModel = "spring"`, whose generated `@Component` class Spring
/// scans.
final class MappingGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const MappingGeneration();

  @override
  String get package => 'spring_core_dart';

  @override
  List<AnnotationPlacement> get placements => mappingPlacements;

  @override
  bool claimClass(ClassElement element, ModuleScan scan) =>
      MapperScanner(scan).claim(element);

  @override
  Future<void> scanModule(ModuleBuild build) async {
    final model = MappingModuleModel.of(build.module);
    if (model.mappers.isEmpty) {
      return;
    }
    final beans = await SpelBeans.of(build);
    MapperScanner(build).planModule(beans.forModule(build.module));
  }

  @override
  Iterable<Spec> classes(ModuleEmission emission) =>
      _emitter(emission).classes();

  @override
  Expression? beanCreation(BeanModel bean, ModuleEmission emission) =>
      switch (bean.creation) {
        MapperCreation(:final model) => _emitter(emission).creation(model),
        _ => null,
      };

  @override
  Iterable<Expression> beanDefinitions(ModuleEmission emission) =>
      _emitter(emission).converterDefinitions();

  static MapperEmitter _emitter(ModuleEmission emission) =>
      MapperEmitter(emission, MappingModuleModel.of(emission.module));
}
