import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/google_genai_transcription/google_genai_transcription.spring.dart';

/// Google GenAI's transcription module, scanned in this folder: in the
/// build only when `spring.ai.model.audio.transcription` names
/// `google-genai`.
@ComponentScan()
final BeanModule googleGenAiTranscriptionBeans = $googleGenAiTranscriptionBeans;
