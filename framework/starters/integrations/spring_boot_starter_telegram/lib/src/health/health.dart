import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/health/health.spring.dart';

/// The health module, scanned in this folder.
@ComponentScan()
final BeanModule telegramHealthBeans = $telegramHealthBeans;
