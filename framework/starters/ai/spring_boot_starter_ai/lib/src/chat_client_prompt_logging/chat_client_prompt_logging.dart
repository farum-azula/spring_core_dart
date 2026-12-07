import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/chat_client_prompt_logging/chat_client_prompt_logging.spring.dart';

/// The module that logs the prompts of the `ChatClient` calls, scanned in this
/// folder: in the build only when
/// `spring.ai.chat.client.observations.log-prompt` is `true`.
@ComponentScan()
final BeanModule chatClientPromptLoggingBeans = $chatClientPromptLoggingBeans;
