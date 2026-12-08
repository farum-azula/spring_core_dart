import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/chats/chats.spring.dart';

/// The chats module, scanned in this folder: the chat directory.
@ComponentScan()
final BeanModule telegramChatsBeans = $telegramChatsBeans;
