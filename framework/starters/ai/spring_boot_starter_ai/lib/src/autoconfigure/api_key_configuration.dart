import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';

/// The start-up check of the AI keys of a client application: one
/// warning for each key property that is set, so whoever builds a
/// Flutter app with a key in it knows what shipping it gives away.
///
/// Spring AI (Java): no counterpart; Spring AI runs on servers.
@Configuration()
class AiApiKeyConfiguration {
  /// The check, on the keys of every module's [AiApiKeyContributor] and
  /// the key properties of [environment].
  @Bean()
  AiApiKeyStartup aiApiKeyStartup(
    List<AiApiKeyContributor>? contributors,
    Environment environment,
  ) => AiApiKeyStartup(contributors ?? const [], environment: environment);
}
