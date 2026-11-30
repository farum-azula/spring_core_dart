// The AI guide: one Spring Boot application, a chapter per profile. The
// generator finds the rest: every chapter's beans under lib/src/
// (lib/src/app.dart), the files of lib/resources/ and the starter's
// auto-configuration.
//
//   dart run build_runner build                          # after changing beans
//   dart run bin/main.dart                               # the chapters
//   dart run bin/main.dart --spring.profiles.active=chat
//
// A chapter's runner logs what it shows, and the application ends. The
// MCP server's chapter has no runner: it serves on stdin and stdout until
// its client closes them.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await runApplicationAsync(args);
  if (!context.environment.matchesProfiles(['mcp-server'])) {
    await context.closeAsync();
  }
}
