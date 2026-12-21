import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/ffi_module.dart';
import 'package:spring_ffi_core/src/ffi_modules.dart';

/// Registers a bean for each module of `spring.ffi.modules`: an
/// [FfiModule] named `ffiModule.<name>`, found by the qualifier `<name>`,
/// so `@Qualifier('codec') FfiModule codec` gets the module `codec`. The
/// module itself is [FfiModules]' own; the bean hands it out.
///
/// Spring (Java): a `BeanDefinitionRegistryPostProcessor` that registers
/// one bean per configured entry, as Spring Cloud's binders do.
final class FfiModuleRegistrar
    implements BeanDefinitionRegistryPostProcessor, EnvironmentAware {
  /// The registrar; it reads the module names from the environment.
  FfiModuleRegistrar();

  Environment? _environment;

  @override
  void setEnvironment(Environment environment) => _environment = environment;

  /// The name of the bean of the module [module].
  static String beanName(String module) => 'ffiModule.$module';

  @override
  void postProcessBeanDefinitionRegistry(BeanDefinitionRegistry registry) {
    final environment = _environment;
    if (environment is! ConfigurableEnvironment) {
      return;
    }
    final modules = Binder.get(environment)
        .bind(
          'spring.ffi.modules',
          const MapType<String, Map<String, Object?>>(
            ClassType<String>(),
            MapType<String, Object?>(ClassType<String>(), ClassType<Object?>()),
          ),
        )
        .orElse(const {});
    for (final name in modules.keys) {
      registry.registerBeanDefinition(
        BeanDefinition<FfiModule>(
          name: beanName(name),
          qualifiers: {name},
          description: 'the compiled module $name (spring.ffi.modules.$name)',
          source: 'package:spring_ffi_core/spring_auto_configuration.dart',
          create: (r) => r.dependency<FfiModules>().module(name),
        ),
      );
    }
  }

  @override
  void postProcessBeanFactory(ConfigurableListableBeanFactory beanFactory) {}
}
