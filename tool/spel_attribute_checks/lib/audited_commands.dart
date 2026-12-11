import 'package:spel_attribute_checks/annotations.dart';
import 'package:spel_attribute_checks/aspects.dart';
import 'package:spel_attribute_checks/method_expressions.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Calls the `@Audited` methods of the beans by name (`ledger.post`) and
/// records them as the aspect does, without a proxy: it finds them in
/// `BeanDefinition.annotatedMethods` and the compiled form of their
/// expressions in each `IntrospectedMethod`.
@Component()
class AuditedCommands extends BeanPostProcessor implements BeanFactoryAware {
  AuditedCommands(this.expressions, this.log);

  final MethodExpressions expressions;
  final AuditLog log;

  BeanFactory? _beanFactory;
  final _commands = <String, (Object, IntrospectedMethod<Object>)>{};

  /// The commands found, by name.
  Iterable<String> get names => _commands.keys;

  @override
  void setBeanFactory(BeanFactory beanFactory) => _beanFactory = beanFactory;

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    if (_beanFactory case final BeanDefinitionRegistry registry
        when registry.containsBeanDefinition(beanName)) {
      for (final method
          in registry.getBeanDefinition(beanName).annotatedMethods) {
        if (method.annotation<Audited>() != null) {
          _commands['$beanName.${method.name}'] = (bean, method);
        }
      }
    }
    return bean;
  }

  /// Calls the command [name] with [arguments].
  Object? run(String name, List<Object?> arguments) {
    final (bean, method) =
        _commands[name] ?? (throw ArgumentError.value(name, 'name'));
    final audited = method.annotation<Audited>()!;
    final parameterNames = [
      for (final parameter in method.parameters) parameter.name,
    ];
    bool holds(String attribute, String text, {Object? result}) =>
        expressions.evaluate(
          text,
          method.compiledExpression(Audited, attribute, text),
          arguments: arguments,
          parameterNames: parameterNames,
          result: result,
          variables: {'result': result},
        ) ==
        true;

    final condition = audited.condition;
    if (condition != null && !holds('condition', condition)) {
      return method.invoke(bean, arguments);
    }
    final result = method.invoke(bean, arguments);
    final unless = audited.unless;
    if (unless != null && holds('unless', unless, result: result)) {
      return result;
    }
    log.entries.add('$name(${arguments.join(', ')})');
    return result;
  }
}
