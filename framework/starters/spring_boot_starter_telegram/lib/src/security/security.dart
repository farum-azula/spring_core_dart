import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/src/security/security.spring.dart';

/// The security module, scanned in this folder: the authentication of
/// each update and `isChatAdmin()`.
@ComponentScan()
final BeanModule telegramSecurityBeans = $telegramSecurityBeans;
