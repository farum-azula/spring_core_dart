import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/bean_method_call.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';

/// A method of a bean as an endpoint: a handler method with its mapping,
/// or an exception handler method, as `MethodMessageHandler` found it.
///
/// Spring (Java): `HandlerMethod` and its `InvocableHandlerMethod`.
final class BeanMethodEndpoint(
  @override final String beanName,

  /// The definition of the bean: its class, its annotations, its scope.
  final BeanDefinition<Object> definition,

  /// The method: its parameters, its result and how to call it.
  final IntrospectedMethod<Object> method,

  /// The container the bean is looked up in.
  final BeanFactory beanFactory,
) implements MessageEndpoint {
  late final Object _singleton = beanFactory.getBeanByName(beanName);

  /// The bean the method is called for: a singleton, looked up once; one
  /// of another scope, the current one of every call. It is the bean of
  /// the container, a proxy when advice applies.
  ///
  /// A proxy that is only the bean's interfaces (a `final` or `sealed`
  /// class, or a build with `aop_proxies: interfaces`) cannot take the
  /// call of a method of the class, so [method] is called on what the
  /// proxy holds, when the proxy advises nothing of it. When it does, the
  /// call fails with an [AopConfigException]: advice (a security rule, a
  /// cache) is never skipped for a message. The proxy is asked at every
  /// call (`IntrospectedMethod.invoke`), so advice it is given later
  /// counts too.
  Object get bean =>
      definition.isSingleton ? _singleton : beanFactory.getBeanByName(beanName);

  @override
  late final String description = '${_classNameOf(definition)}.${method.name}';

  @override
  List<Object> get annotations => method.annotations;

  @override
  List<Object> get classAnnotations => definition.annotations;

  @override
  List<IntrospectedParameter> get parameters => method.parameters;

  @override
  TypeInfo<Object?>? get returnType => method.returnTypeInfo;

  @override
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  ) => method.compiledExpression(
    annotation,
    attribute,
    expression,
  );

  @override
  MessageEndpointInvoker bind(List<MessageArgument> arguments) =>
      BeanMethodCall(this, arguments).call;

  // The class without its type arguments: `Notes` of `Notes<String>`.
  static String _classNameOf(BeanDefinition<Object> definition) {
    final type = '${definition.beanType}';
    final typeArgumentsAt = type.indexOf('<');
    return typeArgumentsAt < 0 ? type : type.substring(0, typeArgumentsAt);
  }

  @override
  String toString() => description;
}
