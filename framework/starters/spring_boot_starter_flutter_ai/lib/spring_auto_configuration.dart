/// The beans the A2UI starter adds to an application: `a2uiCatalog`, the
/// catalog of its `A2uiComponent`, `A2uiActionHandler` and `A2uiFunction`
/// beans and its beans' `@A2uiFunctionMapping` methods.
///
/// The generator finds this library in every dependency that has one and
/// registers its module (marked `@AutoConfigurationModule()`). A test
/// that builds a context by hand imports it to name the module.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_actions.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_catalog.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_component.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_function.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_function_methods.dart';
import 'package:spring_boot_starter_flutter_ai/src/properties/a2ui_properties.dart';
import 'package:spring_boot_starter_flutter_ai/src/properties/properties_beans.dart';

export 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
export 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';

const _source =
    'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';

/// The starter's module: `a2uiCatalog`, unless the app has an `A2uiCatalog`
/// bean. Its components and handlers are the `A2uiComponent` and
/// `A2uiActionHandler` beans, its functions the `A2uiFunction` beans and
/// the beans' `@A2uiFunctionMapping` methods, its mapper the
/// `ObjectMapper` bean, its id `spring.ai.a2ui.catalog-id` (default `<spring.application.name>:a2ui/v1`),
/// its media origins `spring.ai.a2ui.media.allowed-origins` (default none).
@AutoConfigurationModule()
final BeanModule springBootStarterFlutterAiAutoConfiguration = BeanModule(
  'springBootStarterFlutterAiAutoConfiguration',
  [
    BeanDefinition<A2uiCatalog>(
      name: 'a2uiCatalog',
      types: const [A2uiCatalog],
      source: _source,
      // The application's own catalog replaces it.
      conditions: const [
        ConditionGroup('$_source.a2uiCatalog', [
          ConditionalOnMissingBean(A2uiCatalog),
        ]),
      ],
      create: (r) => A2uiCatalog(
        r.optionalDependencyList<A2uiComponent<Object>>() ?? const [],
        r.dependency<ObjectMapper>(),
        handlers:
            r.optionalDependencyList<A2uiActionHandler<Object>>() ?? const [],
        functions: [
          ...?r.optionalDependencyList<A2uiFunction<Object, Object?>>(),
          ...a2uiFunctionMethods(r),
        ],
        validator: r.optionalDependency<BeanValidator>(),
        id:
            r.dependency<A2uiProperties>().catalogId ??
            '${r.dependency<Environment>().getProperty('spring.application.name') ?? 'app'}'
                ':a2ui/v1',
        allowedMediaOrigins: r.dependency<A2uiMediaProperties>().allowedOrigins,
      ),
    ),
  ],
  imports: [a2uiConfigBeans],
);
