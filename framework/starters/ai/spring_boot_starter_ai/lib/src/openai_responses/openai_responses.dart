import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_responses/openai_responses.spring.dart';

/// The module of OpenAI's chat model on the Responses API, scanned in this
/// folder: in the build only when `spring.ai.model.chat` names `openai`
/// and `spring.ai.openai.chat.api` is `responses`.
@ComponentScan()
final BeanModule openAiResponsesBeans = $openAiResponsesBeans;
