import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/mini_app/properties/properties.spring.dart';

/// The Mini App's properties, scanned in this folder: in its server and
/// its client modules alike.
@ComponentScan()
final BeanModule telegramMiniAppPropertiesBeans =
    $telegramMiniAppPropertiesBeans;
