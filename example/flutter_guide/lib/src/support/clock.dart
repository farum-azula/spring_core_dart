import 'package:spring_boot_starter_flutter_security/spring_boot_starter_flutter_security.dart';

/// The time, as a bean: tests replace it with a fixed one.
abstract interface class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}

@Configuration()
class ClockConfig {
  /// Backs off when another `Clock` bean exists (a test's fixed clock).
  @Bean()
  @ConditionalOnMissingBean(Clock)
  Clock clock() => const SystemClock();
}
