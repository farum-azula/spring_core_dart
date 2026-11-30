import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mistral_ai_ocr/mistral_ai_ocr.spring.dart';

/// Mistral AI's OCR module, scanned in this folder: in the build only when
/// `spring.ai.model.ocr` names `mistral`.
@ComponentScan()
final BeanModule mistralAiOcrBeans = $mistralAiOcrBeans;
