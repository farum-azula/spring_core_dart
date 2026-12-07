import 'package:spring_boot_dart/src/properties/rate_limit_properties.dart';

/// Limits how often a handler is called, per user or per client: on a
/// method, or on a class for all its methods together (both apply when
/// both are there). The web starter reads it on controller methods, the
/// Telegram starter on a bot's handlers.
///
/// [limit] reads `<count>/<duration>` and may be a `${...}` placeholder.
/// In the web starter, a request past it is answered with a 429
/// (`TooManyRequestsException`) and `Retry-After` before its body is read
/// and its arguments are bound; the buckets live in the application's
/// `RateLimitStore`, as those of the rules of
/// `spring.web.rate-limit.rules`, and rate limiting must be on
/// (`spring.web.rate-limit.enabled: true`, or a rule). The Telegram
/// starter answers the sender instead (`spring.telegram.bot.rate-limit
/// .*`).
///
/// ```dart
/// @RestController()
/// @RateLimiter('120/1m')
/// class ReportController {
///   // Ten exports a minute for each user, whatever the rest allows.
///   @PostMapping('/reports/export')
///   @RateLimiter('10/1m', key: '#{authentication.name}')
///   Future<Report> export() => reports.export();
/// }
/// ```
///
/// Spring has none in its core. Resilience4j (Java):
/// ```java
/// @RateLimiter(name = "export")
/// public Report export() { ... }
/// ```
/// whose limit is in `resilience4j.ratelimiter.instances.export.*` and is
/// one for all callers; this one is per key.
class RateLimiter {
  /// A limit of [limit] for each [key].
  const RateLimiter(
    this.limit, {
    this.key,
    this.burst,
    this.name,
    this.onStoreFailure,
  });

  /// The limit as `<count>/<duration>` (`10/1m`), or a placeholder
  /// (`r'${export.limit}'`).
  final String limit;

  /// Who a bucket belongs to: `user` (the default), `ip` (web), `chat`
  /// (Telegram), or a SpEL expression in `#{...}`.
  final String? key;

  /// The most calls at once when it is not the count of [limit].
  final int? burst;

  /// The name in the store's keys and in the logs; default: the class
  /// and method (`ReportController.export`), or the class.
  final String? name;

  /// What happens when the store cannot be reached; default:
  /// `spring.web.rate-limit.on-store-failure` (web),
  /// `spring.telegram.bot.rate-limit.on-store-failure` (Telegram).
  final RateLimitStoreFailure? onStoreFailure;
}
