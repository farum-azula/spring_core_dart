import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/client/client.spring.dart';

/// The client module, scanned in this folder: the `telegram` group's
/// `TelegramApi`, the transport and the `TelegramClient`.
@ComponentScan()
final BeanModule telegramClientBeans = $telegramClientBeans;
