import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mistral_ai/mistral_ai.spring.dart';

/// Mistral AI's chat module, scanned in this folder: in the build only
/// when `spring.ai.model.chat` names `mistral`.
@ComponentScan()
final BeanModule mistralAiBeans = $mistralAiBeans;
