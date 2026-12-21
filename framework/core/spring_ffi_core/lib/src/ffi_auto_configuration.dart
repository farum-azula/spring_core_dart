import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/config/ffi_properties.dart';
import 'package:spring_ffi_core/src/engine/host_wasm_engine.dart';
import 'package:spring_ffi_core/src/engine/wasm_engine.dart';
import 'package:spring_ffi_core/src/ffi_module.dart';
import 'package:spring_ffi_core/src/ffi_module_registrar.dart';
import 'package:spring_ffi_core/src/ffi_modules.dart';
import 'package:spring_ffi_core/src/ffi_template.dart';

const _source = 'package:spring_ffi_core/spring_auto_configuration.dart';

const _enabled = ConditionalOnProperty(
  'enabled',
  prefix: 'spring.ffi',
  havingValue: 'true',
  matchIfMissing: true,
);

/// The beans of `spring_ffi_core`, unless `spring.ffi.enabled` is `false`:
///
/// - `wasmEngine`: the host's own engine, unless the application has a
///   `WasmEngine` bean;
/// - `ffiModules`: the modules of `spring.ffi.modules`, loaded at the
///   start unless lazy, their JSON in `snake_case` (Rust's) through the
///   application's `ObjectMapper`;
/// - `ffiTemplate`: calls by module and function name;
/// - `ffiModuleRegistrar`: a bean `ffiModule.<name>` per module, found by
///   the qualifier `<name>`.
final ffiAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<WasmEngine>(
    name: 'wasmEngine',
    source: _source,
    conditions: const [
      ConditionGroup('$_source#wasmEngine', [
        _enabled,
        ConditionalOnMissingBean(WasmEngine),
      ]),
    ],
    create: (_) => hostWasmEngine(),
  ),
  BeanDefinition<FfiModules>(
    name: 'ffiModules',
    types: const [FfiModules, InitializingBean, DisposableBean],
    source: _source,
    conditions: const [
      ConditionGroup('$_source#ffiModules', [_enabled]),
    ],
    create: (r) {
      final properties = r.dependency<FfiProperties>();
      final engine = r.dependency<WasmEngine>();
      final locations =
          r.optionalDependency<ResourceLocations>() ??
          ResourceLocations(
            r.dependency<ResourceLoader>(),
            policy: RemoteAddressPolicy.of(
              r.dependency<ConfigurableEnvironment>(),
            ),
          );
      final objectMapper = r
          .dependency<ObjectMapper>()
          .rebuild()
          .propertyNamingStrategy(PropertyNamingStrategy.snakeCase)
          .build();
      return FfiModules([
        for (final name in properties.modules.keys)
          FfiModule(
            name,
            properties.settingsOf(name),
            engine: engine,
            locations: locations,
            objectMapper: objectMapper,
          ),
      ], totalMemory: properties.totalMemory);
    },
  ),
  BeanDefinition<FfiTemplate>(
    name: 'ffiTemplate',
    source: _source,
    conditions: const [
      ConditionGroup('$_source#ffiTemplate', [
        _enabled,
        ConditionalOnMissingBean(FfiTemplate),
      ]),
    ],
    create: (r) => FfiTemplate(r.dependency<FfiModules>()),
  ),
  BeanDefinition<FfiModuleRegistrar>(
    name: 'ffiModuleRegistrar',
    types: const [
      FfiModuleRegistrar,
      BeanDefinitionRegistryPostProcessor,
      BeanFactoryPostProcessor,
    ],
    source: _source,
    conditions: const [
      ConditionGroup('$_source#ffiModuleRegistrar', [_enabled]),
    ],
    create: (_) => FfiModuleRegistrar(),
  ),
];
