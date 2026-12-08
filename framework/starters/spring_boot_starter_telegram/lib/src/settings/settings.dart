import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/settings/settings.spring.dart';

/// The profile and settings module, scanned in this folder.
@ComponentScan()
final BeanModule telegramSettingsBeans = $telegramSettingsBeans;
