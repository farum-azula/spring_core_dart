import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/updates/polling/polling.spring.dart';

/// The long polling module, scanned in this folder.
@ComponentScan()
final BeanModule telegramPollingBeans = $telegramPollingBeans;
