import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.session.*` properties.
///
/// ```yaml
/// spring:
///   ai:
///     session:
///       enabled: true
///       time-to-live: 30d
/// ```
///
/// Spring AI (Java): `SessionServiceProperties` (`time-to-live` 60 days,
/// `allow-system-messages` false). `enabled` is this starter's build
/// switch: Spring adds the module as a dependency instead.
@ConfigurationProperties('spring.ai.session')
class SessionProperties {
  /// Whether the sessions' module is in the build and makes the
  /// `SessionService` bean (with a single `SessionRepository` bean).
  /// Default: `false`.
  bool enabled = false;

  /// How long a session lives unless its request says. Default: 60 days.
  Duration timeToLive = const Duration(days: 60);

  /// Whether system messages may be stored in a session's log (a system
  /// prompt is configuration, given on every request); without it,
  /// appending one fails. Default: `false`.
  bool allowSystemMessages = false;
}
