import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.a2ui.*` properties: the application's A2UI catalog.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       catalog-id: library:a2ui/v1
/// ```
@ConfigurationProperties('spring.ai.a2ui')
class A2uiProperties {
  /// The id of the application's catalog, named by each surface the model
  /// writes (its `catalogId`). Default: `<spring.application.name>:a2ui/v1`
  /// (`app:a2ui/v1` without a name).
  String? catalogId;
}

/// The `spring.ai.a2ui.media.*` properties: which URLs A2UI's media
/// components (the basic catalog's `Image`, `Video` and `AudioPlayer`)
/// may load.
///
/// A security control. A media component loads its URL as soon as it is
/// drawn, with no tap, so a model (or a prompt injected into what it
/// reads) could make the app call any server, with what the conversation
/// holds in the URL. Off by default: the media components are left out of
/// the model's prompt and refused in its replies, and the renderer draws
/// an empty placeholder for any URL. An origin listed here (https only)
/// enables them for the URLs of that origin.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       media:
///         allowed-origins:
///           - https://covers.example.org
/// ```
@ConfigurationProperties('spring.ai.a2ui.media')
class A2uiMediaProperties {
  /// The origins (`https://host`, or `https://host:port`) whose URLs the
  /// media components load. Empty by default: no media.
  List<String> allowedOrigins = [];
}
