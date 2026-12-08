import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/chat_client_completion_logging/chat_client_completion_logging.spring.dart';

/// The module that logs the answers of the `ChatClient` calls, scanned in this
/// folder: in the build only when
/// `spring.ai.chat.client.observations.log-completion` is `true`.
@ComponentScan()
final BeanModule chatClientCompletionLoggingBeans =
    $chatClientCompletionLoggingBeans;
