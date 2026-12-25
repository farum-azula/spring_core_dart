/// The foundations under the container: the environment (properties,
/// profiles, config files, placeholders), type conversion, resources,
/// ordering and logging.
///
/// Import it for code that reads configuration or files without needing
/// the container, such as a command-line tool, a test or a library; most
/// applications import `spring_core_dart.dart` (or a starter), which
/// includes it. What it holds:
///
/// - `Environment`, `StandardEnvironment` and the property sources: where
///   properties come from and which one wins; `Profiles` for profile
///   conditions.
/// - `ConfigDataEnvironment`: reads `application.properties` and
///   `application.yml` (with profiles, imports and config trees) into an
///   environment, as Spring Boot does.
/// - `ConversionService` and `DefaultConversionService`: turn text into
///   `int`, `Duration`, `DataSize`, lists, enums and your own types.
/// - `Resource`, `ResourceLoader` and `ResourcePatternResolver`: read
///   `resources:` (`lib/resources/`), `file:`, `http:` and custom
///   locations; `AntPathMatcher` for wildcards.
/// - `Ordered`, `Order` and `OrderComparator`: the order of beans run or
///   injected in turn.
/// - `SpringLog` and `@Log()`: logging for the framework and applications;
///   `PlatformConsole`, where log lines go on each platform; `SecretNames`,
///   the rule for names whose values are masked.
/// - `ErrorHandler` and `TypedErrorHandler`: receive the errors of work
///   that has no caller, as a scheduled task.
/// - `deepEquals` and `deepHash`: equality and hash of collections by
///   content.
/// - `RetryTemplate`, `RetryPolicy` and `RetryListener`: run an operation
///   again when it fails; `RequestDeadline`, the time limit that follows a
///   request through the code it calls; `NestedException`, the cause of an
///   exception that wraps another.
/// - `LockRegistry` and `DistributedLock`: locks by key with a lease,
///   shared by every process on the registry's store, so work runs on one
///   server at a time; `DefaultLockRegistry`, the locks of this process.
///
/// ```dart
/// // A tool that reads the application's configuration without a
/// // container.
/// Future<void> main(List<String> args) async {
///   final environment = StandardEnvironment()
///     ..propertySources.addFirst(SimpleCommandLinePropertySource(args));
///   await ConfigDataEnvironment(environment).processAndApply();
///   final port = environment.getPropertyAs<int>('server.port') ?? 8080;
///   final dev = environment.matchesProfiles(['dev']);
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// ConfigurableEnvironment environment = new StandardEnvironment();
/// // Spring Boot loads application.properties into it on startup.
/// int port = environment.getProperty("server.port", Integer.class, 8080);
/// boolean dev = environment.matchesProfiles("dev");
/// ```
///
/// This is Spring's `spring-core` plus Spring Boot's config data.
library;

export 'package:spring_core_dart/src/core/convert/conversion_exceptions.dart';
export 'package:spring_core_dart/src/core/convert/conversion_service.dart';
export 'package:spring_core_dart/src/core/convert/data_size.dart';
export 'package:spring_core_dart/src/core/convert/default_conversion_service.dart';
export 'package:spring_core_dart/src/core/convert/duration_style.dart';
export 'package:spring_core_dart/src/core/convert/generic_conversion_service.dart';
export 'package:spring_core_dart/src/core/convert/value_converter.dart';
export 'package:spring_core_dart/src/core/crypto/sha256.dart';
export 'package:spring_core_dart/src/core/deep_equality.dart';
export 'package:spring_core_dart/src/core/env/brace_placeholders.dart';
export 'package:spring_core_dart/src/core/env/cloud_platform.dart';
export 'package:spring_core_dart/src/core/env/command_line_property_source.dart';
export 'package:spring_core_dart/src/core/env/config/config_data_environment.dart';
export 'package:spring_core_dart/src/core/env/config/config_data_exceptions.dart';
export 'package:spring_core_dart/src/core/env/config/property_source_factory.dart';
export 'package:spring_core_dart/src/core/env/config/property_source_loader.dart';
export 'package:spring_core_dart/src/core/env/config/yaml_property_source_loader.dart';
export 'package:spring_core_dart/src/core/env/configuration_property_name.dart';
export 'package:spring_core_dart/src/core/env/configuration_property_sources.dart';
export 'package:spring_core_dart/src/core/env/env_exceptions.dart';
export 'package:spring_core_dart/src/core/env/environment.dart';
export 'package:spring_core_dart/src/core/env/mutable_property_sources.dart';
export 'package:spring_core_dart/src/core/env/profiles.dart';
export 'package:spring_core_dart/src/core/env/property_placeholder_helper.dart';
export 'package:spring_core_dart/src/core/env/property_resolver.dart';
export 'package:spring_core_dart/src/core/env/property_source.dart';
export 'package:spring_core_dart/src/core/env/random_value_property_source.dart';
export 'package:spring_core_dart/src/core/env/system_environment_property_source.dart';
export 'package:spring_core_dart/src/core/error_handler.dart';
export 'package:spring_core_dart/src/core/id_generator.dart';
export 'package:spring_core_dart/src/core/io/cache_store.dart';
export 'package:spring_core_dart/src/core/io/file_system_resource.dart';
export 'package:spring_core_dart/src/core/io/page_instead_of_file.dart';
export 'package:spring_core_dart/src/core/io/path_matcher.dart';
export 'package:spring_core_dart/src/core/io/properties_parser.dart';
export 'package:spring_core_dart/src/core/io/remote_address_policy.dart';
export 'package:spring_core_dart/src/core/io/resource.dart';
export 'package:spring_core_dart/src/core/io/resource_loader.dart';
export 'package:spring_core_dart/src/core/io/resource_pattern_resolver.dart';
export 'package:spring_core_dart/src/core/io/resource_property_source.dart';
export 'package:spring_core_dart/src/core/io/resources.dart';
export 'package:spring_core_dart/src/core/io/url_fetcher.dart';
export 'package:spring_core_dart/src/core/io/url_resource.dart';
export 'package:spring_core_dart/src/core/io/utf8_lines.dart';
export 'package:spring_core_dart/src/core/io/versioned_resource.dart';
export 'package:spring_core_dart/src/core/isolate/isolate_handoff.dart';
export 'package:spring_core_dart/src/core/isolate/isolate_info.dart';
export 'package:spring_core_dart/src/core/isolate/isolate_load.dart';
export 'package:spring_core_dart/src/core/isolate/isolate_reports.dart';
export 'package:spring_core_dart/src/core/isolate/isolate_task_executor.dart';
export 'package:spring_core_dart/src/core/isolate/primary_isolate.dart';
export 'package:spring_core_dart/src/core/lock/default_lock_registry.dart';
export 'package:spring_core_dart/src/core/lock/lock_registry.dart';
export 'package:spring_core_dart/src/core/log.dart';
export 'package:spring_core_dart/src/core/log_console.dart' hide ansiToCss;
export 'package:spring_core_dart/src/core/log_format.dart';
export 'package:spring_core_dart/src/core/metrics/application_startup.dart';
export 'package:spring_core_dart/src/core/nested_exception.dart';
export 'package:spring_core_dart/src/core/order.dart';
export 'package:spring_core_dart/src/core/principal.dart';
export 'package:spring_core_dart/src/core/request_deadline.dart';
export 'package:spring_core_dart/src/core/retry/back_off.dart';
export 'package:spring_core_dart/src/core/retry/retry_exception.dart';
export 'package:spring_core_dart/src/core/retry/retry_listener.dart';
export 'package:spring_core_dart/src/core/retry/retry_policy.dart';
export 'package:spring_core_dart/src/core/retry/retry_template.dart';
export 'package:spring_core_dart/src/core/secret_names.dart';
export 'package:spring_core_dart/src/core/transaction_lifecycle_registry.dart';
