import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/mini_app/client/client.spring.dart';

/// The Mini App's client module, scanned in this folder.
@ComponentScan()
final BeanModule telegramMiniAppClientBeans = $telegramMiniAppClientBeans;
