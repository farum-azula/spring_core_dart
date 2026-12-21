// Writes what the scan of the `@FfiExchange` interfaces planned: each
// interface's class of calls on `FfiTemplate`, and the creation of its
// bean.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_model.dart';

/// Writes the `@FfiExchange` interfaces of one module.
final class FfiExchangeEmitter {
  /// The writer of [model] in [emission].
  const FfiExchangeEmitter(this.emission, this.model);

  /// The module's emission.
  final ModuleEmission emission;

  /// The module's interfaces.
  final FfiExchangeModuleModel model;

  static const _library = 'package:spring_ffi_core/spring_ffi_core.dart';

  static const _template = '_ffi';

  /// The generated classes.
  Iterable<Spec> classes() => [
    for (final exchange in model.exchanges) _class(exchange),
  ];

  /// `_$EffectsFfiExchange(r.dependency<FfiTemplate>())`.
  Expression creation(FfiExchangeModel exchange) =>
      refer(exchange.className).newInstance([
        refer('r').property('dependency').call([], {}, [
          refer('FfiTemplate', _library),
        ]),
      ]);

  Class _class(FfiExchangeModel exchange) {
    final element = exchange.element;
    final name = element.displayName;
    return Class(
      (c) => c
        ..docs.addAll([
          '/// The calls of [$name] on the functions of the module',
          "/// '${exchange.module}', through `FfiTemplate`.",
        ])
        ..modifier = ClassModifier.final$
        ..name = exchange.className
        ..implements.add(emission.type(element.thisType, element))
        ..constructors.add(
          Constructor(
            (k) => k
              ..docs.addAll([
                '/// The calls on [$_template]; its module must exist, so a',
                '/// missing one fails the start.',
              ])
              ..requiredParameters.add(
                Parameter(
                  (p) => p
                    ..name = _template
                    ..toThis = true,
                ),
              )
              ..body = refer(_template)
                  .property('modules')
                  .property('module')
                  .call([emission.string(exchange.module)])
                  .statement,
          ),
        )
        ..fields.add(
          Field(
            (f) => f
              ..modifier = FieldModifier.final$
              ..name = _template
              ..type = refer('FfiTemplate', _library),
          ),
        )
        ..methods.addAll([
          for (final call in exchange.calls) _method(exchange, call),
        ]),
    );
  }

  Method _method(FfiExchangeModel exchange, FfiCall call) {
    final element = exchange.element;
    final member = call.member;
    final arguments = [
      for (final argument in call.arguments)
        if (!argument.isPart) argument,
    ];
    final parts = [
      for (final argument in call.arguments)
        if (argument.isPart) argument,
    ];
    final type = _typeInfo(call, element);
    final valueType = switch (call.result) {
      FfiResult.none => refer('void'),
      _ => emission.anyType(call.value, element),
    };
    final body = refer(_template)
        .property(call.stream ? 'stream' : 'call')
        .call(
          [emission.string(exchange.module), emission.string(call.function)],
          {
            if (arguments.isNotEmpty)
              'arguments': literalMap(
                {
                  for (final argument in arguments)
                    emission.string(argument.wireName): refer(
                      argument.parameter,
                    ),
                },
                refer('String'),
                refer('Object?'),
              ),
            if (parts.isNotEmpty)
              'parts': literalMap(
                {
                  for (final part in parts)
                    emission.string(part.wireName): refer(part.parameter),
                },
                refer('String'),
                refer('Uint8List', 'dart:typed_data'),
              ),
            'type': ?type,
          },
          [valueType],
        );
    return Method(
      (m) => m
        ..annotations.add(refer('override'))
        ..name = member.name
        ..returns = emission.anyType(member.returnType, element)
        ..requiredParameters.addAll([
          for (final parameter in member.parameters)
            if (!parameter.isNamed && parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..optionalParameters.addAll([
          for (final parameter in member.parameters)
            if (parameter.isNamed || !parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..lambda = true
        ..body = body.code,
    );
  }

  // The `TypeInfo` of a JSON result that its type argument alone does not
  // describe: a generic type, an enum, `Object`.
  Expression? _typeInfo(FfiCall call, Element element) {
    if (call.result != FfiResult.json) {
      return null;
    }
    final type = call.value;
    if (type is InterfaceType &&
        type.typeArguments.isEmpty &&
        type.element is! EnumElement &&
        !type.isDartCoreObject) {
      return null;
    }
    return emission.typeInfo(type, element).$1;
  }
}
