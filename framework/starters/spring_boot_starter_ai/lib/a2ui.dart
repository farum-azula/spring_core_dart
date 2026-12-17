/// A2UI without widgets (`spring.ai.a2ui.*`): the catalog of the
/// application's components and its checks, the actions, bindings and
/// functions, the agent of a server and the client of such an agent, with
/// the A2UI types their API takes and returns.
///
/// ```dart
/// import 'package:spring_boot_starter_ai/a2ui.dart';
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// ```
///
/// A library of its own: A2UI's agent package (`a2ui_agent`) brings
/// `antlr4`, which does not compile to JavaScript, so the starter's main
/// library leaves A2UI out and a function built to JavaScript compiles with
/// the rest of the starter. `spring_boot_starter_flutter_ai` exports this
/// library with the main one.
library;

// Of the A2UI packages, the types this library's API takes and returns,
// so an application lists the starter alone. A2UI's `Catalog` itself is
// not exported (a common name): its typedef `CatalogApi` is.
export 'package:a2ui_agent/a2ui_agent.dart'
    show
        CatalogConfig,
        DirectJsonFormatFactory,
        ExpressFormatFactory,
        InferenceFormatFactory;
export 'package:a2ui_core/a2ui_core.dart'
    show
        A2uiError,
        A2uiErrorDetail,
        A2uiRendererAction,
        A2uiRendererError,
        A2uiReturnType,
        A2uiValidationError,
        AllowedCallers,
        CatalogApi,
        ComponentApi,
        ComponentNode,
        FunctionImplementation,
        MessageProcessor,
        OpenUrlCallback,
        RendererToAgentMessage,
        SurfaceModel,
        ValidationResult;

export 'src/a2ui/a2ui_actions.dart';
export 'src/a2ui/a2ui_agent.dart';
export 'src/a2ui/a2ui_catalog_documents.dart';
export 'src/a2ui/a2ui_catalog_schema.dart';
export 'src/a2ui/a2ui_component_schema.dart';
export 'src/a2ui/a2ui_function.dart';
export 'src/a2ui/a2ui_properties.dart';
export 'src/a2ui_protocol/a2ui_messages.dart';
export 'src/a2ui_remote/a2ui_agent_client.dart';
export 'src/a2ui_remote/a2ui_remote_agent_properties.dart';
