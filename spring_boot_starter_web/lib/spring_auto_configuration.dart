/// The beans the web starter adds to an application: the server, the
/// dispatcher, the controller mapping, sessions and uploads.
///
/// The generator finds this library in every dependency that has one and
/// registers its module, so listing the starter in `pubspec.yaml` is
/// enough; Spring Boot finds its auto-configurations through
/// `AutoConfiguration.imports` the same way. Applications do not import
/// it; a test that builds a context by hand may name
/// [springBootStarterWebAutoConfiguration].
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_web/src/api_versioning.dart';
import 'package:spring_boot_starter_web/src/config/config.dart';
import 'package:spring_boot_starter_web/src/config/web_properties.dart';
import 'package:spring_boot_starter_web/src/debug/request_rate.dart';
import 'package:spring_boot_starter_web/src/dispatcher.dart';
import 'package:spring_boot_starter_web/src/ratelimit/rate_limit_auto_configuration.dart';
import 'package:spring_boot_starter_web/src/web_auto_configuration.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

// The auto-configurations this starter builds on (logging, and through it
// spring_boot_dart's), so a test of an application that lists only this
// starter can name them.
export 'package:spring_boot_starter_logging/spring_auto_configuration.dart';

/// The web starter's auto-configuration module: the bean definitions of
/// `webMvcAutoConfiguration`. Only where a server can run
/// ([ModulePlatform.native]): a browser build has none of it.
@AutoConfigurationModule(platform: ModulePlatform.native)
final BeanModule springBootStarterWebAutoConfiguration = BeanModule(
  'springBootStarterWebAutoConfiguration',
  [...webMvcAutoConfiguration],
  imports: [webConfigBeans],
);

/// The rate limiter (`spring.web.rate-limit.*`, `@RateLimiter`): the
/// beans of `rateLimitAutoConfiguration`, registered when it is on.
///
/// It comes after the starters that bring a store of their own (the
/// database function of the Supabase starter, the SQL store of the data
/// starter), so that its stores (the first isolate's for a pool of
/// isolates, else memory) are the default only when the application has
/// none of those.
@AutoConfigurationModule(
  after: [
    'springBootStarterDataAutoConfiguration',
    'springBootStarterSupabaseAutoConfiguration',
  ],
  platform: ModulePlatform.native,
)
final BeanModule springBootStarterWebRateLimitAutoConfiguration = BeanModule(
  'springBootStarterWebRateLimitAutoConfiguration',
  [...rateLimitAutoConfiguration],
);

/// The API version routing (`spring.mvc.apiversion.*`,
/// `WebMvcConfigurer.configureApiVersioning`, `version:` on the mapping
/// annotations): the `mvcApiVersionStrategy` bean ([ApiVersionStrategy]),
/// which the controllers' router reads to choose a mapping by the
/// request's version.
///
/// In the build only with `spring.mvc.apiversion.enabled: true`: without
/// it the application has no code that reads, checks or routes by a
/// version, and a mapping with `version:` or another
/// `spring.mvc.apiversion.*` key stops the start naming the switch.
@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'spring.mvc.apiversion.enabled',
    whenMissing: BuildInclusion.never,
  ),
  platform: ModulePlatform.native,
)
final BeanModule springBootStarterWebApiVersionAutoConfiguration = BeanModule(
  'springBootStarterWebApiVersionAutoConfiguration',
  [...apiVersionAutoConfiguration],
);

const _resilience =
    'package:spring_boot_starter_web#WebResilienceAutoConfiguration';

/// The retries of `@Retryable` methods that return an `EventStream` (a
/// service a controller streams from): the `eventStreamRetryAdapter`
/// ([EventStreamRetryAdapter]), so the retried stream stays an
/// `EventStream` with its whole events. The RestClient starter declares
/// the same bean; the first one registered is kept.
///
/// In the build with `spring.resilience.enabled: true`, as the retries:
/// without it the application has none of it.
@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'spring.resilience.enabled',
    whenMissing: BuildInclusion.never,
  ),
  platform: ModulePlatform.native,
)
final BeanModule springBootStarterWebResilienceAutoConfiguration = BeanModule(
  'springBootStarterWebResilienceAutoConfiguration',
  [
    BeanDefinition<EventStreamRetryAdapter>(
      name: 'eventStreamRetryAdapter',
      types: const [EventStreamRetryAdapter, RetryStreamAdapter],
      source: _resilience,
      conditions: const [
        ConditionGroup('$_resilience.eventStreamRetryAdapter', [
          ConditionalOnMissingBean(EventStreamRetryAdapter),
        ]),
      ],
      create: (_) => const EventStreamRetryAdapter(),
    ),
  ],
);

const _qps = 'package:spring_boot_starter_web#RequestRateAutoConfiguration';

/// The debug feature `qps`: requests per second, logged and answered by
/// the actuator's `qps` endpoint. In the build only with
/// `spring.web.debug.qps.enabled: true`: without it the application has
/// no code that counts its requests.
///
/// - `requestRateFilter` ([RequestRateFilter]): the first filter, counts
///   the requests of its isolate;
/// - `requestRates` ([RequestRates]), in the application's first isolate:
///   the rate of every isolate and of all together, each
///   `spring.web.debug.qps.log-interval`.
@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'spring.web.debug.qps.enabled',
    whenMissing: BuildInclusion.never,
  ),
  platform: ModulePlatform.native,
)
final BeanModule springBootStarterWebDebugQpsAutoConfiguration = BeanModule(
  'springBootStarterWebDebugQpsAutoConfiguration',
  [
    BeanDefinition<RequestRateFilter>(
      name: 'requestRateFilter',
      types: const [RequestRateFilter, WebFilter, Ordered, IsolateReporter],
      source: _qps,
      create: (_) => RequestRateFilter(),
    ),
    BeanDefinition<RequestRates>(
      name: 'requestRates',
      types: const [
        RequestRates,
        SmartLifecycle,
        Lifecycle,
        PrimaryIsolateHandler,
      ],
      source: _qps,
      conditions: const [
        ConditionGroup('$_qps.requestRates', [ConditionalOnPrimaryIsolate()]),
      ],
      create: (r) => RequestRates(
        r.dependency<RequestRateFilter>(),
        r.dependency<IsolateReports>(),
        interval: r.dependency<WebDebugSettings>().qps.logInterval,
      ),
    ),
  ],
);
