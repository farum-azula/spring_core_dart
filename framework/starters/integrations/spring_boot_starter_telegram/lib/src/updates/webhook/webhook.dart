import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/updates/webhook/webhook.spring.dart';

/// The webhook module, scanned in this folder.
@ComponentScan()
final BeanModule telegramWebhookBeans = $telegramWebhookBeans;
