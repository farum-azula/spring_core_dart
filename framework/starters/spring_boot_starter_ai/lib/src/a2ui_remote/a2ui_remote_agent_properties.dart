import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.a2ui.remote-agent.*` properties: the client of an
/// A2UI agent on a server (`A2uiAgentClient`), an HTTP service of the group
/// `a2ui`, its base URL `spring.http.serviceclient.a2ui.base-url`.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       remote-agent:
///         enabled: true
///   http:
///     serviceclient:
///       a2ui:
///         base-url: https://weather.example.org/assistant
/// ```
@ConfigurationProperties('spring.ai.a2ui.remote-agent')
class A2uiRemoteAgentProperties {
  /// Whether the client is in the build and the context. A build key too:
  /// without it, none of the client's code is in the application. `false`
  /// by default.
  bool enabled = false;
}
