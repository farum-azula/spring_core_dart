/// The A2UI agent of a server (`A2uiAgent`): the turns of a conversation
/// with a model that answers with surfaces, for a client elsewhere that
/// draws them, and the formats the model writes them in.
///
/// ```dart
/// import 'package:spring_boot_starter_ai/a2ui.dart';
/// import 'package:spring_boot_starter_ai/a2ui_agent.dart';
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// ```
///
/// The catalog, the actions, the functions and the messages are
/// `package:spring_boot_starter_ai/a2ui.dart`, which has nothing of A2UI's
/// agent package (`a2ui_agent`, and through it `antlr4`) behind it.
library;

// Of A2UI's agent package, the types the agent's API takes and returns, so
// an application lists the starter alone.
export 'package:a2ui_agent/a2ui_agent.dart'
    show
        CatalogConfig,
        DirectJsonFormatFactory,
        ExpressFormatFactory,
        InferenceFormatFactory;

export 'src/a2ui/a2ui_agent.dart';
