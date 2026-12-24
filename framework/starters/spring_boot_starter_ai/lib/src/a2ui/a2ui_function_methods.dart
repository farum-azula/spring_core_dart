import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ConfigurableListableBeanFactory, IntrospectedMethod;
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_function.dart';

/// The `A2uiFunction` of each `@A2uiFunctionMapping` method of the beans
/// of [beans], in the order of their definitions: the generator lists
/// such methods in their bean's definition (`annotatedMethods`). Each call
/// gets the bean from [beans] (once for a singleton, at the first call),
/// so a bean whose function the catalog has may itself take the catalog.
///
/// A method without exactly one required positional parameter throws a
/// `StateError` (the build refuses it first).
List<A2uiFunction<Object, Object?>> a2uiFunctionMethods(
  ConfigurableListableBeanFactory beans,
) => [
  for (final beanName in beans.beanDefinitionNames)
    for (final method in beans.getBeanDefinition(beanName).annotatedMethods)
      if (method.annotation<A2uiFunctionMapping>() case final mapping?)
        _function(beans, beanName, method, mapping),
];

A2uiFunction<Object, Object?> _function(
  ConfigurableListableBeanFactory beans,
  String beanName,
  IntrospectedMethod<Object> method,
  A2uiFunctionMapping mapping,
) {
  final parameters = method.parameters;
  if (parameters.length != 1 ||
      parameters.single.symbol != null ||
      !parameters.single.isRequired) {
    throw StateError(
      '@A2uiFunctionMapping $beanName.${method.name}: the method takes one '
      'required positional parameter, the arguments of the function',
    );
  }
  final singleton = beans.getBeanDefinition(beanName).isSingleton;
  Object? bean;
  // The bean of the container, a proxy when advice applies. A proxy that
  // is only the interfaces of the bean is called past when it advises
  // nothing of the method, and refuses the call when it does
  // (`IntrospectedMethod.invoke`).
  Object target() => singleton
      ? bean ??= beans.getBeanByName(beanName)
      : beans.getBeanByName(beanName);

  return A2uiFunction<Object, Object?>.method(
    mapping.name ?? method.name,
    (args) => method.invoke(target(), [args]) as FutureOr<Object?>,
    argsType: parameters.single.type.type,
    resultType: method.returnTypeInfo,
    returnsVoid: method.isVoid,
    description: mapping.description,
    returnType: mapping.returnType,
    allowedCallers: mapping.allowedCallers,
  );
}
