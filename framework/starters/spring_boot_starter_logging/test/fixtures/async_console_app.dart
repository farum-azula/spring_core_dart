// Logs [count] lines with logging.async.enabled and lets main end at
// once: the log isolate writes the console, and the process must not end
// before it has. `stderr` as the second argument sets
// logging.console.target=stderr.
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

const log = SpringLog('neon.shop');

void main(List<String> arguments) {
  final count = int.parse(arguments.first);
  final environment = StandardEnvironment(systemEnvironment: const {})
    ..propertySources.addFirst(
      MapPropertySource('fixture', {
        'logging.pattern.console': '%t %m',
        'spring.output.ansi.enabled': 'never',
        if (arguments.contains('stderr')) 'logging.console.target': 'stderr',
      }),
    );
  LoggingSystem.instance
    ..asyncEnabled = true
    ..configure(environment)
    ..install();
  for (var i = 0; i < count; i++) {
    log.info('line $i');
  }
  log.error('last');
}
