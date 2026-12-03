import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/ratelimit/rate_limit.spring.dart';

/// The rate limits module, scanned in this folder.
@ComponentScan()
final BeanModule telegramRateLimitBeans = $telegramRateLimitBeans;
