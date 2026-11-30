import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_audio_speech/openai_audio_speech.spring.dart';

/// OpenAI's speech module, scanned in this folder: in the build only
/// when `spring.ai.model.audio.speech` names `openai`.
@ComponentScan()
final BeanModule openAiAudioSpeechBeans = $openAiAudioSpeechBeans;
