import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/session_autoconfigure/session_autoconfigure.spring.dart';

/// The sessions' module, scanned in this folder: in the build only when
/// `spring.ai.session.enabled` is `true`.
@ComponentScan()
final BeanModule sessionBeans = $sessionBeans;
