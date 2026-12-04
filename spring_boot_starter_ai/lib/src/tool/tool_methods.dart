import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        BeanDefinitionRegistry,
        BeanFactory,
        BeanFactoryAware,
        BeanPostProcessor,
        IntrospectedMethod,
        IntrospectedParameter,
        JsonSchemaGenerator,
        JsonSchemaProperty,
        ObjectMapper;
import 'package:spring_boot_starter_ai/src/tool/method_tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_annotations.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_call_result_converter.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// The tools of the `@Tool` [methods] of [bean]: each method's definition
/// (its schema from the parameters: their types, nullability and
/// defaults, `@ToolParam`, the validation constraints) and a call that
/// reads each argument as its parameter's type with [mapper].
///
/// A parameter of type `ToolContext` receives the call's context and is
/// left out of the schema.
List<ToolCallback> toolCallbacksOf(
  Object bean,
  Iterable<IntrospectedMethod<Object>> methods,
  ObjectMapper mapper,
) {
  final schemas = JsonSchemaGenerator(introspector: mapper.introspector);
  return [
    for (final method in methods)
      if (method.annotation<Tool>() case final tool?)
        MethodToolCallback(
          definition: ToolDefinition(
            name: tool.name ?? method.name,
            description: tool.description.isEmpty
                ? method.name
                : tool.description,
            inputSchema: schemas.schemaOfProperties([
              for (final parameter in method.parameters)
                if (parameter.type.type != ToolContext) _property(parameter),
            ]),
          ),
          metadata: ToolMetadata(
            returnDirect: tool.returnDirect,
            requiresConfirmation: tool.requiresConfirmation,
          ),
          mapper: mapper,
          resultConverter:
              tool.resultConverter ?? const DefaultToolCallResultConverter(),
          returnsVoid: method.isVoid || isVoidType(method.returnType),
          invoke: (arguments, context) =>
              _invoke(bean, method, arguments, context, mapper),
        ),
  ];
}

JsonSchemaProperty _property(IntrospectedParameter parameter) {
  final param = parameter.annotations.whereType<ToolParam>().firstOrNull;
  final nullable = parameter.type.nullable;
  return JsonSchemaProperty(
    parameter.name,
    parameter.type,
    required:
        (param?.required ?? true) &&
        parameter.isRequired &&
        !parameter.hasDefaultValue &&
        !nullable,
    nullable: nullable,
    annotations: [
      for (final annotation in parameter.annotations)
        if (annotation is! ToolParam) annotation,
    ],
    description: switch (param?.description) {
      final description? when description.isNotEmpty => description,
      _ => null,
    },
  );
}

Future<Object?> _invoke(
  Object bean,
  IntrospectedMethod<Object> method,
  Map<String, Object?> arguments,
  ToolContext? context,
  ObjectMapper mapper,
) async {
  final positional = <Object?>[];
  final named = <Symbol, Object?>{};
  for (final parameter in method.parameters) {
    final Object? value;
    if (parameter.type.type == ToolContext) {
      value = context ?? const ToolContext({});
    } else if (arguments.containsKey(parameter.name)) {
      value = mapper.treeToValue<Object?>(
        arguments[parameter.name],
        parameter.type,
      );
    } else if (parameter.isNamed && !parameter.isRequired) {
      continue; // the method's own default
    } else if (parameter.hasDefaultValue) {
      value = parameter.defaultValue;
    } else if (parameter.type.nullable) {
      value = null;
    } else {
      // The model's mistake, told to it (an Exception, not an Error that
      // would fail the call).
      throw FormatException(
        'The tool "${method.name}" needs the argument "${parameter.name}"',
      );
    }
    if (parameter.symbol case final symbol?) {
      named[symbol] = value;
    } else {
      positional.add(value);
    }
  }
  final result = method.invoke(bean, positional, named);
  return result is Future<Object?> ? await result : result;
}

/// Makes the tools of every bean with `@Tool` methods, so that the bean
/// itself can be given to a request's tools (`ChatClientRequestSpec.tools`)
/// or a client's (`ChatClientBuilder.defaultTools`).
///
/// Spring AI (Java): `MethodToolCallbackProvider` and
/// `ToolCallbacks.from(Object...)`, which find the methods by reflection;
/// here the generator listed them in the bean's definition.
final class ToolMethodPostProcessor extends BeanPostProcessor
    implements BeanFactoryAware {
  BeanFactory? _beanFactory;

  @override
  void setBeanFactory(BeanFactory beanFactory) => _beanFactory = beanFactory;

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    final factory = _beanFactory;
    if (factory is! BeanDefinitionRegistry ||
        !(factory! as BeanDefinitionRegistry).containsBeanDefinition(
          beanName,
        )) {
      return bean;
    }
    final methods = [
      for (final method
          in (factory as BeanDefinitionRegistry)
              .getBeanDefinition(beanName)
              .annotatedMethods)
        if (method.annotation<Tool>() != null) method,
    ];
    if (methods.isNotEmpty) {
      ToolCallbacks.registerBeanTools(
        bean,
        toolCallbacksOf(bean, methods, factory.getBean<ObjectMapper>()),
      );
    }
    return bean;
  }
}
