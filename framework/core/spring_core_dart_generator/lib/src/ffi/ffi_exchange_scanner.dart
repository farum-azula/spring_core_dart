// Reads an `@FfiExchange` interface into its model, and fails the build,
// all problems in one report, for what no module can answer: a method that
// is not asynchronous, a parameter that cannot travel, two methods calling
// one function, a module the configuration does not name.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_model.dart';

/// Reads the `@FfiExchange` interfaces of one module.
final class FfiExchangeScanner {
  /// The reader for [scan].
  FfiExchangeScanner(this.scan);

  /// The scan of the module.
  final ModuleScan scan;

  FfiExchangeModuleModel get _model => FfiExchangeModuleModel.of(scan.module);

  /// Claims [element] when it has `@FfiExchange`: its bean is made by the
  /// generated class. A class that cannot be one is claimed too, and its
  /// placement reports why.
  bool claim(ClassElement element) {
    if (!ffiExchangeChecker.hasAnnotationOf(element)) {
      return false;
    }
    if (ffiExchangeClassProblem(element) != null) {
      return true;
    }
    final name = scan.requireName(element);
    final module = _value(element) ?? '';
    final model = FfiExchangeModel(element, module, '_\$${name}FfiExchange');
    if (module.isEmpty) {
      scan.collectErrors(
        () => throw InvalidGenerationSource(
          "@FfiExchange('') on $name: the interface names its module, a key "
          "of spring.ffi.modules: @FfiExchange('effects').",
          element: element,
        ),
      );
    }
    _readCalls(model);
    _model.exchanges.add(model);
    scan.addGeneratedBean(element, FfiExchangeCreation(model));
    return true;
  }

  void _readCalls(FfiExchangeModel model) {
    final element = model.element;
    final interface = element.displayName;
    final hierarchy = [
      element.thisType,
      ...element.thisType.allSupertypes.where(
        (type) => !type.isDartCoreObject,
      ),
    ];
    final seen = <String>{};
    final callers = <String, String>{};
    for (final type in hierarchy) {
      for (final accessor in [
        ...type.element.getters,
        ...type.element.setters,
      ]) {
        if (accessor.isStatic || !seen.add('accessor ${accessor.name}')) {
          continue;
        }
        scan.collectErrors(
          () => throw InvalidGenerationSource(
            '@FfiExchange on $interface: ${accessor.displayName} is a '
            'property, and a module answers calls. Make it a method that '
            'returns a Future: Future<T> ${accessor.displayName}().',
            element: accessor,
          ),
        );
      }
      for (final method in type.element.methods) {
        final methodName = method.name;
        if (method.isStatic || methodName == null || !seen.add(methodName)) {
          continue;
        }
        scan.collectErrors(() {
          final call = _call(model, method, hierarchy);
          final other = callers[call.function];
          if (other != null) {
            throw InvalidGenerationSource(
              '@FfiExchange on $interface: $other and $methodName both call '
              'the function ${call.function} of the module ${model.module}. '
              "Name one function of its own: @FfiExchange('<function>') on "
              'the method.',
              element: method,
            );
          }
          callers[call.function] = methodName;
          model.calls.add(call);
        });
      }
    }
  }

  FfiCall _call(
    FfiExchangeModel model,
    MethodElement method,
    List<InterfaceType> hierarchy,
  ) {
    final element = model.element;
    final where = '${element.displayName}.${method.displayName}';
    if (!method.isAbstract) {
      throw InvalidGenerationSource(
        '$where has a body, and the build writes the calls of an '
        '@FfiExchange interface. Remove the body, or move the method out of '
        'the interface.',
        element: method,
      );
    }
    if (method.typeParameters.isNotEmpty) {
      throw InvalidGenerationSource(
        '$where is generic, and a module answers one type. Remove its type '
        'parameters.',
        element: method,
      );
    }
    scan.requireDefinedSignature(method);
    final returned = method.returnType;
    final stream = returned.isDartAsyncStream;
    if (returned is! InterfaceType ||
        !(stream || returned.isDartAsyncFuture) ||
        returned.nullabilitySuffix == NullabilitySuffix.question) {
      throw InvalidGenerationSource(
        '$where returns $returned, and a call of a module is asynchronous: '
        'return a Future<T> (Future<void> for nothing, Future<Uint8List> '
        'for bytes) or, for a function whose result is a stream, a '
        'Stream<T>.',
        element: method,
      );
    }
    final value = returned.typeArguments.single;
    final result = _result(where, value, stream: stream, method: method);
    if (result == FfiResult.json) {
      scan.introspection.need(value, element, IntrospectionNeed.write);
    }
    final arguments = <FfiArgument>[];
    final wireNames = <String, String>{};
    for (final parameter in method.formalParameters) {
      final parameterName = parameter.name ?? '';
      final wireName = snakeCase(parameterName);
      final isPart = _argument(where, parameter);
      if (!isPart) {
        scan.introspection.need(
          parameter.type,
          element,
          IntrospectionNeed.read,
        );
      }
      final other = wireNames[wireName];
      if (other != null) {
        throw InvalidGenerationSource(
          '$where: the parameters $other and $parameterName are both the '
          'argument $wireName of the module. Rename one.',
          element: parameter,
        );
      }
      wireNames[wireName] = parameterName;
      arguments.add(FfiArgument(parameterName, wireName, isPart: isPart));
    }
    final member = scan.proxyMember(method, hierarchy, element.displayName);
    if (member == null) {
      throw InvalidGenerationSource(
        '$where cannot be implemented: a parameter default value is not a '
        'public constant, or its signature uses a private type.',
        element: method,
      );
    }
    final function = _value(method) ?? snakeCase(method.displayName);
    if (function.isEmpty) {
      throw InvalidGenerationSource(
        "@FfiExchange('') on $where: a method's @FfiExchange names its "
        'function. Name it, or remove the annotation to call '
        '${snakeCase(method.displayName)}.',
        element: method,
      );
    }
    return FfiCall(
      method: method,
      member: member,
      function: function,
      stream: stream,
      value: value,
      result: result,
      arguments: arguments,
    );
  }

  FfiResult _result(
    String where,
    DartType value, {
    required bool stream,
    required MethodElement method,
  }) {
    if (value is VoidType) {
      if (stream) {
        throw InvalidGenerationSource(
          '$where returns Stream<void>: a stream gives values. Return '
          'Stream<T> of what each element is, or Future<void> for a function '
          'that answers nothing.',
          element: method,
        );
      }
      return FfiResult.none;
    }
    if (value is DynamicType ||
        value.isDartAsyncFuture ||
        value.isDartAsyncFutureOr ||
        value.isDartAsyncStream ||
        value is FunctionType) {
      throw InvalidGenerationSource(
        '$where returns ${method.returnType}: the module answers a value, '
        'read from JSON or bytes. Name its type: Future<Greeting>, '
        'Future<Uint8List>, Stream<int>.',
        element: method,
      );
    }
    return _isBytes(value) ? FfiResult.bytes : FfiResult.json;
  }

  // `true`: the parameter travels as a binary part.
  bool _argument(String where, FormalParameterElement parameter) {
    final type = parameter.type;
    final name = parameter.displayName;
    if (_isBytes(type)) {
      if (type.nullabilitySuffix == NullabilitySuffix.question) {
        throw InvalidGenerationSource(
          '$where: the bytes $name are nullable, and a part is always sent. '
          'Make it Uint8List, or give the function a method without it.',
          element: parameter,
        );
      }
      return true;
    }
    if (type is FunctionType ||
        type is DynamicType ||
        type.isDartAsyncFuture ||
        type.isDartAsyncFutureOr ||
        type.isDartAsyncStream) {
      throw InvalidGenerationSource(
        '$where: the parameter $name is a $type, and an argument travels as '
        'JSON or bytes. Pass the value itself.',
        element: parameter,
      );
    }
    return false;
  }

  static bool _isBytes(DartType type) =>
      type is InterfaceType &&
      type.element.name == 'Uint8List' &&
      type.element.library.uri.toString() == 'dart:typed_data';

  static String? _value(Element element) {
    final annotation = ffiExchangeChecker.firstAnnotationOf(element);
    if (annotation == null) {
      return null;
    }
    return ConstantReader(annotation).peek('value')?.stringValue.trim();
  }

  /// In an application, the build knows the modules its configuration
  /// files name (`spring.ffi.modules.<name>`, in any profile): an
  /// interface naming another fails the build. A configuration that names
  /// none (its modules come from the environment, or a test's properties)
  /// leaves the check to the start, where the interface's bean asks for
  /// its module.
  static void checkModules(ModuleBuild build) {
    final exchanges = FfiExchangeModuleModel.of(build.module).exchanges;
    if (!build.application || exchanges.isEmpty) {
      return;
    }
    final known = _configuredModules(build.resources);
    if (known.isEmpty) {
      return;
    }
    final names = known.toList()..sort();
    for (final exchange in exchanges) {
      if (exchange.module.isEmpty || known.contains(exchange.module)) {
        continue;
      }
      build.collectErrors(
        () => throw InvalidGenerationSource(
          "@FfiExchange('${exchange.module}') on "
          '${exchange.element.displayName}: the configuration names no '
          'module ${exchange.module} (it names ${names.join(', ')}). '
          'Add spring.ffi.modules.${exchange.module}.location, or name one '
          'of those.',
          element: exchange.element,
        ),
      );
    }
  }

  static Set<String> _configuredModules(Map<String, String> files) {
    const prefix = 'spring.ffi.modules.';
    final environments = [
      readPlatformEnvironment(
        BuildKeys.baseConfiguration(files).files,
        profiles: const [],
      ),
      for (final profile in BuildKeys.profileNames(files))
        readPlatformEnvironment(files, profiles: [profile]),
    ];
    return {
      for (final environment in environments)
        for (final source in environment.propertySources)
          if (source is EnumerablePropertySource)
            for (final name in source.propertyNames)
              if (name.startsWith(prefix) &&
                  name.indexOf('.', prefix.length) > prefix.length)
                name.substring(prefix.length, name.indexOf('.', prefix.length)),
    };
  }
}

/// What is wrong with `@FfiExchange` on [element]; `null` when it can be
/// an interface of calls. The placement reports it.
String? ffiExchangeClassProblem(ClassElement element) {
  final name = element.displayName;
  final what = '@FfiExchange on $name';
  if (!element.isAbstract || element.isMixinClass) {
    return '$what: the build writes the calls of an interface. Declare it '
        '`abstract interface class $name`.';
  }
  if (element.isSealed || element.isFinal || element.isBase) {
    return '$what: the generated class implements it in another library. '
        'Declare it `abstract interface class $name`.';
  }
  if (element.typeParameters.isNotEmpty) {
    return '$what: a generic interface cannot be a bean, whose type is one. '
        'Remove its type parameters.';
  }
  if (element.isPrivate) {
    return '$what: the generated class lives in another library, so the '
        'interface must be public. Rename it without `_`.';
  }
  for (final supertype in element.allSupertypes) {
    if (ffiExchangeChecker.hasAnnotationOf(supertype.element)) {
      return '$what: it extends the interface ${supertype.element.name}, so '
          'both beans would have the type ${supertype.element.name}. Share '
          'the methods through an interface without @FfiExchange.';
    }
  }
  return null;
}
