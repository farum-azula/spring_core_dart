/// The model's side of A2UI, for an app that asks the model itself: the
/// formats it writes its surfaces in (`A2uiAgentReplyFormat`), for an
/// `A2uiCatalog` built in code or a conversation in one format, and the
/// `A2uiAgent` of a server run inside the app. The `a2uiCatalog` bean has
/// its format already.
///
/// ```dart
/// import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
/// import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
/// import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
///
/// A2uiCatalog weatherCatalog(
///   List<A2uiComponent<Object>> components,
///   ObjectMapper mapper,
/// ) => A2uiCatalog(
///   components,
///   mapper,
///   basicWidgets: const A2uiMaterialWidgets(),
///   replyFormat: const A2uiAgentReplyFormat(),
/// );
/// ```
///
/// A library apart from the starter's main one: A2UI's agent package
/// brings `antlr4`, which keeps a package whose main library imports it
/// from being listed for WebAssembly on pub.dev (it does compile to it).
library;

export 'package:spring_boot_starter_ai/a2ui_agent.dart';

export 'src/a2ui_agent_reply_format.dart';
