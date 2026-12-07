import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/anthropic/anthropic.spring.dart';

/// Anthropic's module, scanned in this folder: in the build only when
/// `spring.ai.model.chat` names `anthropic`.
@ComponentScan()
final BeanModule anthropicBeans = $anthropicBeans;
