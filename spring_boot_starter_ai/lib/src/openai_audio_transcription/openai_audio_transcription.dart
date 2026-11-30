import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_audio_transcription/openai_audio_transcription.spring.dart';

/// OpenAI's transcription module, scanned in this folder: in the build
/// only when `spring.ai.model.audio.transcription` names `openai`.
@ComponentScan()
final BeanModule openAiAudioTranscriptionBeans = $openAiAudioTranscriptionBeans;
