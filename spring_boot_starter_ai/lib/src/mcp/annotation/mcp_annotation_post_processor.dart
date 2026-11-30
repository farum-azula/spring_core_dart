import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        BeanDefinitionRegistry,
        BeanFactory,
        BeanFactoryAware,
        BeanPostProcessor,
        IntrospectedMethod,
        ObjectMapper;
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotated_methods.dart';
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotations.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';

/// Makes the `@McpTool`, `@McpResource`, `@McpPrompt` and `@McpComplete`
/// methods of every bean features of the application's [McpServer], as
/// the beans are made: those made before the server join it when it is
/// made, those after at once.
///
/// Spring AI (Java): `McpServerAnnotationScannerAutoConfiguration`
/// (`ServerMcpAnnotatedBeans`).
final class McpAnnotationPostProcessor extends BeanPostProcessor
    implements BeanFactoryAware {
  BeanFactory? _beanFactory;
  McpServer? _server;
  final _pending = <McpAnnotatedSpecifications>[];

  @override
  void setBeanFactory(BeanFactory beanFactory) => _beanFactory = beanFactory;

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    if (bean is McpServer) {
      _server = bean;
      _pending.forEach(_register);
      _pending.clear();
      return bean;
    }
    final factory = _beanFactory;
    if (factory == null || factory is! BeanDefinitionRegistry) {
      return bean;
    }
    final registry = factory as BeanDefinitionRegistry;
    if (!registry.containsBeanDefinition(beanName)) {
      return bean;
    }
    final methods = <IntrospectedMethod<Object>>[
      for (final method
          in registry.getBeanDefinition(beanName).annotatedMethods)
        if (method.annotation<McpTool>() != null ||
            method.annotation<McpResource>() != null ||
            method.annotation<McpPrompt>() != null ||
            method.annotation<McpComplete>() != null)
          method,
    ];
    if (methods.isEmpty) {
      return bean;
    }
    final specifications = McpAnnotatedSpecifications.of(
      bean,
      methods,
      factory.getBean<ObjectMapper>(),
    );
    if (_server == null) {
      _pending.add(specifications);
    } else {
      _register(specifications);
    }
    return bean;
  }

  void _register(McpAnnotatedSpecifications specifications) {
    final server = _server!;
    specifications.tools.forEach(server.addTool);
    specifications.resources.forEach(server.addResource);
    specifications.resourceTemplates.forEach(server.addResourceTemplate);
    specifications.prompts.forEach(server.addPrompt);
    specifications.completions.forEach(server.addCompletion);
  }
}
