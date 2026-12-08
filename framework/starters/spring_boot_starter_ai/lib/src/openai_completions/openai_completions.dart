import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_completions/openai_completions.spring.dart';

/// The module of OpenAI's chat model on Chat Completions, scanned in this
/// folder: in the build when `spring.ai.model.chat` names `openai` and
/// `spring.ai.openai.chat.api` is `chat-completions` or not set.
@ComponentScan()
final BeanModule openAiCompletionsBeans = $openAiCompletionsBeans;
