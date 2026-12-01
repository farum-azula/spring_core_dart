/// The beans the A2UI starter adds to an application: `a2uiCatalog`, the
/// catalog of its `A2uiComponent` beans.
///
/// The generator finds this library in every dependency that has one and
/// registers its module (marked `@AutoConfigurationModule()`). A test
/// that builds a context by hand imports it to name the module.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_actions.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_catalog.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_component.dart';
import 'package:spring_boot_starter_flutter_ai/src/properties/a2ui_properties.dart';
import 'package:spring_boot_starter_flutter_ai/src/properties/properties_beans.dart';

export 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
export 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';

const _source =
    'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';

/// The starter's module: `a2uiCatalog` (unless the application has its
/// own `A2uiCatalog` bean), of every `A2uiComponent` bean,
/// its id `spring.ai.a2ui.catalog-id` (by default
/// `<spring.application.name>:a2ui/v1`), the origins its media components
/// load `spring.ai.a2ui.media.allowed-origins` (none by default).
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
