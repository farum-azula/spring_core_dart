import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/deepseek/deepseek.spring.dart';

/// DeepSeek's chat module, scanned in this folder: in the build only when
/// `spring.ai.model.chat` names `deepseek`.
@ComponentScan()
final BeanModule deepSeekBeans = $deepSeekBeans;
