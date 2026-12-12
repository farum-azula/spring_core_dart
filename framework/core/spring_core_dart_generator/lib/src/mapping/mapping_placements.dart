// Where the annotations of the object mappers may go, and the build error
// for one where nothing reads it: `@Mapper` on a class whose bean would be
// another's (a repository, an HTTP client), a `@PropertyMapping` outside a
// mapper's abstract method, a `@MappingTarget` on no parameter...
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/annotation_placement.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';

const _component = TypeChecker.typeNamedLiterally(
  'Component',
  inPackage: 'spring_core_dart',
);

const _configuration = TypeChecker.typeNamedLiterally(
  'Configuration',
  inPackage: 'spring_core_dart',
);

const _interfaceProxy = TypeChecker.typeNamedLiterally(
  'InterfaceProxy',
  inPackage: 'spring_core_dart',
);

const _dataRepository = TypeChecker.typeNamedLiterally(
  'DataRepository',
  inPackage: 'spring_boot_starter_data',
);

const _httpExchange = TypeChecker.typeNamedLiterally(
  'HttpExchange',
  inPackage: 'spring_web_dart',
);

/// The placements of the mapping annotations.
const mappingPlacements = <AnnotationPlacement>[
  _MapperPlacement(),
  _MethodOfMapperPlacement(),
  _HelperMethodPlacement(),
  _ParameterPlacement(),
  _NamedPlacement(),
  _ConstructorPlacement(),
  ClassPlacement(
    [mapperConfigChecker],
    instead:
        'Put @MapperConfig on a class of its own and name it in '
        '@Mapper(config: ...)',
  ),
];

/// What is wrong with `@Mapper` on [element]; `null` when the class can
/// be a mapper. The placement reports it; the part does not claim such a
/// class.
String? mapperClassProblem(ClassElement element) {
  final name = element.displayName;
  final what = '@Mapper on $name';
  if (_dataRepository.isAssignableFromType(element.thisType) &&
      !_dataRepository.isExactlyType(element.thisType)) {
    return '$what: $name is a repository, whose implementation the data '
        'starter generates. Declare the mapper as an abstract class of its '
        "own and call it from the repository's users.";
  }
  for (final annotation in element.metadata.annotations) {
    final type = annotation.computeConstantValue()?.type?.element;
    if (type != null && _interfaceProxy.hasAnnotationOf(type)) {
      return '$what: $name has @${type.name}, whose starter implements it. '
          'Declare the mapper as an abstract class of its own.';
    }
  }
  if (element.methods.any(_httpExchange.hasAnnotationOf) ||
      _httpExchange.hasAnnotationOf(element)) {
    return '$what: $name declares HTTP calls (exchange annotations), which '
        'the HTTP client implements. Declare the mapper as an abstract '
        'class of its own.';
  }
  if (_component.hasAnnotationOf(element) ||
      _configuration.hasAnnotationOf(element)) {
    return '$what: @Mapper makes the bean, so the stereotype on it would '
        'make a second one. Remove the stereotype; the bean is named '
        '${_decapitalize(name)} (@Qualifier, @Primary and the @Conditional '
        'annotations apply).';
  }
  if (mapperConfigChecker.hasAnnotationOf(element)) {
    return '$what: it has @MapperConfig too. Keep the shared options on a '
        'class of their own, named in @Mapper(config: ...).';
  }
  if (!element.isAbstract) {
    return '$what: the build generates its implementation, so it must be '
        'abstract. Declare it `abstract class $name` (or `abstract '
        'interface class $name`).';
  }
  if (element.isSealed || element.isFinal || element.isBase) {
    final modifier = element.isSealed
        ? 'sealed'
        : element.isFinal
        ? 'final'
        : 'base';
    return '$what: a $modifier class cannot be implemented outside its '
        'library, where the build writes the implementation. Remove '
        '`$modifier`.';
  }
  if (element.isMixinClass) {
    return '$what: a mixin class is no mapper. Declare it `abstract class '
        '$name`.';
  }
  if (element.typeParameters.isNotEmpty) {
    return '$what: a generic mapper cannot be a bean, whose type is one. '
        'Declare a mapper per type, without type parameters.';
  }
  if (element.isPrivate) {
    return '$what: the implementation lives in another library, so the '
        'mapper must be public. Rename it without `_`.';
  }
  for (final supertype in element.allSupertypes) {
    if (mapperChecker.hasAnnotationOf(supertype.element)) {
      return '$what: it extends the mapper ${supertype.element.name}, so '
          'both beans would have the type ${supertype.element.name} and an '
          'injection of it would be ambiguous. Share the methods through '
          'a class without @Mapper, or through uses:.';
    }
  }
  return null;
}

String _decapitalize(String name) =>
    name.isEmpty ? name : '${name[0].toLowerCase()}${name.substring(1)}';

final class _MapperPlacement extends CheckedPlacement {
  const _MapperPlacement() : super(const [mapperChecker]);

  @override
  String? problem(AnnotationSite site) {
    if (site.element case final ClassElement element
        when site.kind == PlaceKind.classDeclaration) {
      return mapperClassProblem(element);
    }
    return '${site.name} on ${site.subject}: it goes on an abstract class '
        'whose implementation the build generates.';
  }
}

// `@PropertyMapping`, `@BeanMapping`, `@InheritConfiguration`,
// `@InheritInverseConfiguration` and `@ValueMapping` are read on the
// abstract methods of a mapper only.
final class _MethodOfMapperPlacement extends CheckedPlacement {
  const _MethodOfMapperPlacement()
    : super(const [
        propertyMappingChecker,
        beanMappingChecker,
        inheritConfigurationChecker,
        inheritInverseChecker,
        valueMappingChecker,
      ]);

  @override
  String? problem(AnnotationSite site) {
    const where =
        'it goes on an abstract method of a @Mapper class, whose '
        'implementation the build writes';
    if (site.kind != PlaceKind.method) {
      return '${site.name} on ${site.subject}: $where.';
    }
    if (!site.ownerHas(const [mapperChecker])) {
      return '${site.name} on ${site.subject}: ${site.ownerName} has no '
          '@Mapper, so nothing reads it. Add @Mapper() to '
          '${site.ownerName}, or remove ${site.name}.';
    }
    if (site.element case final MethodElement method
        when !method.isAbstract || method.isStatic) {
      return '${site.name} on ${site.subject}: the method has a body, so '
          'the build does not write it and nothing reads ${site.name}. '
          'Make the method abstract, or remove ${site.name}.';
    }
    return null;
  }
}

// `@BeforeMapping`, `@AfterMapping`, `@TargetFactory` and
// `@MappingCondition`: a public instance method with a body, of a mapper,
// of a class a mapper uses, or of a context parameter's type.
final class _HelperMethodPlacement extends CheckedPlacement {
  const _HelperMethodPlacement() : super(helperMethodCheckers);

  @override
  String? problem(AnnotationSite site) {
    const where =
        'it goes on a public method with a body of a @Mapper class, of a '
        "class in its uses:, or of a @MappingContext() parameter's type";
    if (site.kind != PlaceKind.method) {
      return '${site.name} on ${site.subject}: $where.';
    }
    final method = site.element as MethodElement;
    if (site.isPrivate || site.isStatic) {
      return '${site.name} on ${site.subject}: it must be a public instance '
          'method; $where.';
    }
    if (method.isAbstract && site.ownerHas(const [mapperChecker])) {
      return '${site.name} on ${site.subject}: the method is abstract, so '
          'the build would have to write it. Give it a body.';
    }
    if (method.typeParameters.isNotEmpty) {
      return '${site.name} on ${site.subject}: the method is generic, so the '
          'build cannot tell which mappings it is for. Remove its type '
          'parameters.';
    }
    if (site.has(const [mappingConditionChecker]) &&
        !method.returnType.isDartCoreBool) {
      return '${site.name} on ${site.subject}: a condition returns bool.';
    }
    if (site.has(const [targetFactoryChecker]) &&
        (method.returnType is VoidType ||
            method.returnType is! InterfaceType)) {
      return '${site.name} on ${site.subject}: a factory returns the target '
          'it makes.';
    }
    return null;
  }
}

final class _ParameterPlacement extends CheckedPlacement {
  const _ParameterPlacement()
    : super(const [mappingTargetChecker, mappingContextChecker]);

  @override
  String? problem(AnnotationSite site) {
    if (site.kind != PlaceKind.parameter ||
        site.executable is ConstructorElement ||
        site.executable?.enclosingElement is! InstanceElement) {
      return '${site.name} on ${site.subject}: it goes on a parameter of a '
          'mapping method (or of a @BeforeMapping, @AfterMapping, '
          '@TargetFactory or @MappingCondition method).';
    }
    return null;
  }
}

final class _NamedPlacement extends CheckedPlacement {
  const _NamedPlacement() : super(const [namedMappingChecker]);

  @override
  String? problem(AnnotationSite site) => switch (site.kind) {
    PlaceKind.classDeclaration || PlaceKind.method => null,
    _ =>
      '${site.name} on ${site.subject}: it names a method (or every method '
          'of a class) that qualifiedByName chooses.',
  };
}

final class _ConstructorPlacement extends CheckedPlacement {
  const _ConstructorPlacement() : super(const [mappingConstructorChecker]);

  @override
  String? problem(AnnotationSite site) => site.kind == PlaceKind.constructor
      ? null
      : '${site.name} on ${site.subject}: it marks the constructor a '
            'mapping calls to make the class.';
}
