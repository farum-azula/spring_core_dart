import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/commands/commands.spring.dart';

/// The command menu module, scanned in this folder.
@ComponentScan()
final BeanModule telegramCommandsBeans = $telegramCommandsBeans;
