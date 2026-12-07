import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/google_genai_tts/google_genai_tts.spring.dart';

/// Google GenAI's speech module (Gemini-TTS), scanned in this folder: in
/// the build only when `spring.ai.model.audio.speech` names
/// `google-genai`.
@ComponentScan()
final BeanModule googleGenAiTextToSpeechBeans = $googleGenAiTextToSpeechBeans;
