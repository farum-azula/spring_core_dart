/// Generative UI in Spring Boot Flutter apps: A2UI
/// components as beans over introspected data, and the application's
/// catalog of them for the renderer and the model.
library;

// Of the A2UI packages, the types this package's API takes and returns:
// an app lists this package alone.
export 'package:a2ui_agent/a2ui_agent.dart'
    show DirectJsonFormatFactory, ExpressFormatFactory, InferenceFormatFactory;
export 'package:a2ui_core/a2ui_core.dart'
    show
        A2uiError,
        A2uiErrorDetail,
        A2uiRendererAction,
        A2uiRendererError,
        A2uiValidationError,
        MessageProcessor,
        OpenUrlCallback,
        RendererToAgentMessage,
        SurfaceModel;
export 'package:a2ui_flutter/a2ui_flutter.dart'
    show A2uiSurface, CatalogImplementation, ComponentImplementation;
// The AI starter's `Image` (a generated image) and `TextInput` (a decision
// model's input) are hidden: Flutter has an `Image` widget
// (`package:flutter/widgets.dart`) and a `TextInput` service
// (`package:flutter/services.dart`). The AI starter's are reached through
// an import with a prefix:
// `import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;`
// then `ai.Image`, `ai.TextInput`.
export 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    hide Image, TextInput;
// The core's AOP `Advisor` is hidden, as in the AI starter: `Advisor`
// here is Spring AI's.
export 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart'
    hide Advisor;

export 'src/a2ui_actions.dart';
export 'src/a2ui_catalog.dart';
export 'src/a2ui_component.dart';
export 'src/a2ui_conversation.dart';
export 'src/a2ui_conversation_view.dart';
