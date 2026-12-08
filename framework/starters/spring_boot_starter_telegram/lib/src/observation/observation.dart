import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/observation/observation.spring.dart';

/// The observations module, scanned in this folder.
@ComponentScan()
final BeanModule telegramObservationBeans = $telegramObservationBeans;
