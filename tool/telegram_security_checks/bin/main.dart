// An application with the Telegram starter's Mini App and the web
// security starter: its endpoints under /api are the Mini App's (init
// data), its /admin pages need a login (Spring Security).
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);

/// The Mini App's endpoint: who the request is from.
@RestController()
@RequestMapping('/api/me')
class MeController {
  @GetMapping()
  Map<String, Object?> me(@AuthenticationPrincipal() TelegramUser user) => {
    'id': user.id,
  };

  @PostMapping()
  Map<String, Object?> post(@AuthenticationPrincipal() TelegramUser user) => {
    'id': user.id,
  };
}

/// A page of the site's administrators, behind Spring Security's login.
@RestController()
@RequestMapping('/admin')
class AdminController {
  @GetMapping()
  String admin() => 'admin';
}
