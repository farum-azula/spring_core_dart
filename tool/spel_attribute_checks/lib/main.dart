// An application that declares annotations of its own whose fields hold
// SpEL (annotations.dart), applies them with aspects (aspects.dart) and
// with a bean post-processor that calls the methods itself
// (audited_commands.dart), on the beans of shop.dart. The tests (test/)
// run it.
import 'package:spel_attribute_checks/spring_gen/main.spring.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
Future<void> main(List<String> args) async {
  await springApplication.runAsync(args);
}
