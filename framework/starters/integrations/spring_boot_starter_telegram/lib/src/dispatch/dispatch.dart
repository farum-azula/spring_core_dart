import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/dispatch/dispatch.spring.dart';

/// The bot's module, scanned in this folder: the handlers and the
/// dispatcher.
@ComponentScan()
final BeanModule telegramDispatchBeans = $telegramDispatchBeans;
