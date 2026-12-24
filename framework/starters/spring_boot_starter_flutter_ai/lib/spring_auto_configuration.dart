/// The beans the A2UI starter adds to an application: `a2uiCatalog`, the
/// catalog of its `A2uiComponent`, `A2uiActionHandler` and `A2uiFunction`
/// beans and its beans' `@A2uiFunctionMapping` methods, and
/// `a2uiCatalogSchema`, that catalog without its widgets; and what the
/// catalog draws and converses with, from the libraries the starter's main
/// one does not import: `a2uiBasicWidgets`, the widgets of A2UI's basic
/// catalog, and `a2uiReplyFormat`, how the model writes its surfaces.
///
/// The generator finds this library in every dependency that has one and
/// registers its module (marked `@AutoConfigurationModule()`). A test
/// that builds a context by hand imports it to name the module.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/a2ui.dart'
    show
        A2uiActionHandler,
        A2uiCatalogSchema,
        A2uiComponentSchema,
        A2uiFunction,
        A2uiMediaProperties,
        A2uiProperties;
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart'
    show a2uiBeans, a2uiFunctionMethods;
import 'package:spring_boot_starter_flutter_ai/src/a2ui_agent_reply_format.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_catalog.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_component.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_material_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_reply_format.dart';

export 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
export 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';

const _source =
    'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';

/// The starter's module: `a2uiCatalog`, unless the app has an
/// `A2uiCatalog` bean, and `a2uiCatalogSchema`, its schema, unless the app
/// has an `A2uiCatalogSchema` bean. The catalog's components are the
/// `A2uiComponent` beans (and the `A2uiComponentSchema` beans without a
/// widget), its handlers the `A2uiActionHandler` beans, its functions the
/// `A2uiFunction` beans and the beans' `@A2uiFunctionMapping` methods,
/// its mapper the `ObjectMapper` bean, its id `spring.ai.a2ui.catalog-id`
/// (default `spring.ai.a2ui.catalog-url`, else
/// `<spring.application.name>:a2ui/v1`), its media origins
/// `spring.ai.a2ui.media.allowed-origins` (default none).
///
/// In the build unless `spring.ai.a2ui.enabled` is `false`: an app of this
/// starter has its catalog without a word of configuration. With
/// `spring.ai.a2ui.enabled: true` the AI starter's A2UI module is in the
/// build too (an `A2uiAgent` in the app), on this module's schema.
@AutoConfigurationModule(
  before: ['springBootStarterAiA2uiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.a2ui.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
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
        schemas: [
          ...?r.optionalDependencyList<A2uiComponentSchema<Object>>()?.where(
            (schema) => schema is! A2uiComponent<Object>,
          ),
        ],
        handlers:
            r.optionalDependencyList<A2uiActionHandler<Object>>() ?? const [],
        functions: [
          ...?r.optionalDependencyList<A2uiFunction<Object, Object?>>(),
          ...a2uiFunctionMethods(r),
        ],
        validator: r.optionalDependency<BeanValidator>(),
        basicWidgets: r.dependency<A2uiBasicWidgets>(),
        replyFormat: r.dependency<A2uiReplyFormat>(),
        id: r.dependency<A2uiProperties>().catalogIdOf(
          r.dependency<Environment>().getProperty('spring.application.name'),
        ),
        allowedMediaOrigins: r.dependency<A2uiMediaProperties>().allowedOrigins,
      ),
    ),
    BeanDefinition<A2uiCatalogSchema>(
      name: 'a2uiCatalogSchema',
      types: const [A2uiCatalogSchema],
      source: _source,
      // The application's own schema replaces it.
      conditions: const [
        ConditionGroup('$_source.a2uiCatalogSchema', [
          ConditionalOnMissingBean(A2uiCatalogSchema),
        ]),
      ],
      create: (r) => r.dependency<A2uiCatalog>().schema,
    ),
    BeanDefinition<A2uiBasicWidgets>(
      name: 'a2uiBasicWidgets',
      types: const [A2uiBasicWidgets],
      source: _source,
      // The application's own widgets replace them.
      conditions: const [
        ConditionGroup('$_source.a2uiBasicWidgets', [
          ConditionalOnMissingBean(A2uiBasicWidgets),
        ]),
      ],
      create: (r) => const A2uiMaterialWidgets(),
    ),
    BeanDefinition<A2uiReplyFormat>(
      name: 'a2uiReplyFormat',
      types: const [A2uiReplyFormat],
      source: _source,
      // The application's own format replaces it.
      conditions: const [
        ConditionGroup('$_source.a2uiReplyFormat', [
          ConditionalOnMissingBean(A2uiReplyFormat),
        ]),
      ],
      create: (r) => const A2uiAgentReplyFormat(),
    ),
  ],
  imports: [a2uiBeans],
);
