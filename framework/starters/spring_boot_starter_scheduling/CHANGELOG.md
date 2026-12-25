## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Fixed:** a `@Scheduled` method of a bean behind a proxy of its interfaces only (a `final` or `sealed` class, or a build with `aop_proxies: interfaces`) is not run past the advice of that proxy: a `@Transactional` or another advice of a method an interface declares was skipped. The run now fails with an `AopConfigException` that says what to change; a method the proxy advises nothing of runs as before. Advice that matches a `@Scheduled` method none of the interfaces declares, which such a proxy has no member for, fails the build, or the start when the build cannot read it. **Breaking** for an application that ran such a task without its advice.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- One run on all servers: with `spring.task.scheduling.lock.enabled: true` each `@Scheduled` run first takes a lock named after its task (`<bean name>.<method>`, then `#1`, `#2`... for a method with several `@Scheduled`) in the `LockRegistry` the servers share, and is skipped, logged at debug to `spring.scheduling.lock`, when another server holds it. The lease lasts until the task's next run is due (at least a second, at most `spring.task.scheduling.lock.max-hold`, `10m` by default), is renewed at half its length while a run goes on, so a long run is never overlapped, and is kept after the run, so a server whose timer fires later does not run the same slot again; a server that died frees its tasks when the leases run out. A run whose store fails fails with its error; it never goes on without its lock.
- `spring.task.scheduling.lock.registry` names where the locks are: `jdbc` (a table of the primary `DataSource`, registered by `spring_boot_starter_data`; the scheduling starter does not depend on it), `supabase` (`SupabaseLockRegistry`, registered by `spring_boot_starter_supabase`) or `memory` (`DefaultLockRegistry`, this process only, with a start-up line at info saying that every other server runs the tasks too). The application's own `LockRegistry` bean is used as it is. The start fails, naming the property, when the locks are on and no registry is named or none provides the one named, and when `max-hold` is not positive.
- Build switches: the locks are in the build only when `spring.task.scheduling.lock.enabled: true` is set in `application.yml` or `application.properties` without a profile; switched on in a profile alone, the start fails saying to set it without a profile and run build_runner. The registry is read without a profile and in every profile of the configuration (`application-<profile>.yml`, an `on-profile` document): each registry one of them names is in the build, and the active profile chooses among them at the start, so `memory` in `application-debug.yml` and `jdbc` in `application.yml` both run.
- The `spring.task.scheduling.lock.*` properties are `SchedulingLockProperties` of `spring_boot_dart`, where the starters that offer a registry read them without depending on this starter (as `RateLimitProperties`); the keys and their defaults are as before.
- `ScheduledTaskDecorator` (`decorate(run, task)`): the beans of this type wrap every `@Scheduled` run, in their order, told which task they wrap (`ScheduledTaskDefinition`: `id`, `name`, `beanName`, `methodName`, `trigger`, `scheduler`); `ScheduledTaskLockDecorator` is the one of the locks. `ScheduledAnnotationBeanPostProcessor` takes them as `decorators:` (`.lazy`: a function returning them).
- `ExternallyTriggeredScheduler`: a `TaskScheduler` whose `@Scheduled` tasks are run from outside the process (the Supabase starter's pg_cron mode). The processor hands it each task through `register(run, task)`, with its `ScheduledTaskDefinition` and the decorators applied, instead of `schedule`, in every isolate whatever `spring.task.scheduling.isolates` says; `ScheduledTaskLockDecorator` leaves its tasks to it, and they are not listed as work on timers.
- Docs: the README's section "One run on all servers: locks" shows the properties, the registries, the errors and `LockRegistry` in code.
- Docs: the `supabase` registry is the Supabase starter's `SupabaseLockRegistry`.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- No changes of its own; released with the family version 0.11.1.

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- Documentation: the dartdoc of `@Scheduled` reads `Duration` values, an inline code span no longer glued to a plural.

## 0.10.0

- `scheduledAnnotationBeanPostProcessor` takes the `TaskScheduler` and the properties on first use (`ScheduledAnnotationBeanPostProcessor.lazy`): made with it, they and what they need (`defaultValidator`, the advice of other starters) were made before the other post-processors and skipped by them ("not eligible for getting processed by all BeanPostProcessors").
- `ErrorHandler` moved to `spring_core_dart`; this library still exports it, and the scheduler picks it as before.

## 0.9.0

- Its code names the introspection classes by their new names (`Introspector`, `Introspection`, `IntrospectedProperty`, `IntrospectedMethod`, `IntrospectedConstructor`, `IntrospectedParameter`; spring_core_dart's renames); nothing changes for its users.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- `ScheduledAnnotationBeanPostProcessor` is a `TimerDrivenWork`: it names every `@Scheduled` method with its trigger. The class in that name, in the task's name and in the messages about a method is the one the generator wrote, so a minified JavaScript build shows `BooksJobs.refresh`, not a shortened name.

## 0.7.4

- `spring.task.scheduling.isolates`: with a pool of server isolates the `@Scheduled` methods run in the application's first isolate only (`primary`, the default), or in every isolate (`all`).

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- No changes of its own; released with the family version 0.7.1.

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

### Changes

- The editor metadata of `spring.task.scheduling.*` is made from code and the starter reads the same class: `SchedulingProperties` is bound by the Binder. The hand-written `spring_metadata_additional.json` is gone.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

- No changes of its own; released with the family version 0.6.0 (its generated example was regenerated with the generator's smaller output).

## 0.5.0

### Breaking

- Cron and daylight saving time, as in Spring: a time inside the hour skipped when clocks go forward does not exist and is skipped (a daily `0 30 2 * * *` does not run that day; it was moved to 03:30), and a time inside the hour repeated when clocks go back runs twice.
- A fixed-rate task catches up, as Spring's `ThreadPoolTaskScheduler`: the runs that came due during a long run, or while the process was paused, start one after the other until the rate is caught up (it ran once right after). `PeriodicTrigger(fixedRate: true).nextExecution` can then be before the completion. Use `fixedDelay` for polls and UI ticks.
- `fixedRate` and `fixedDelay` run on a timeline their timers move, as Spring's executor counts on a monotonic clock, never on the wall clock: setting the clock moves none of their runs.

### Changes

- In browsers and on JavaScript, a wait longer than 24.8 days no longer fires at once and repeats: no single timer waits more than a day, and a cron or `scheduleAt` wait checks the wall clock at each step.
- `TimerTaskScheduler` reads the current time from `package:clock` by default, so `fake_async` and Flutter widget tests (`tester.pump`) run schedules as real time would: a cron at each of its times, one fixed-rate run per period, also under `withClock(Clock.fixed(...))`.
- Fixed rate no longer runs twice after the wall clock jumps forward, and no longer slows down or drifts under a clock of its own that stands still or runs fast.

## 0.4.3

- Flutter security (#15)
- feat: single sign-on with OAuth 2.0 / OpenID Connect (spring_boot_sta… (#11)
- docs: the READMEs and docs/ rewritten: what it is, why and when you need it, an example, then Spring (#10)

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- feat: spring_security_core, spring_boot_starter_security and a CI quality gate

## 0.3.2

- feat: hot reload on the Dart VM, flutter_notes example, fixes for example resources and workspace builds
- feat: spring_boot_starter_web, WebSocket server endpoints, uploads and downloads

## 0.3.1

- **Brings logging, like every Spring Boot starter:** depends on and re-exports `spring_boot_starter_logging` (and through it `spring_boot_dart` and `spring_core_dart`), so the starter is the only dependency an application lists, and one import gives everything. An application using it now gets the logging system (Boot's console format, `logging.*` properties) without adding the logging starter; `logging.enabled=false` turns it off.
- The example is a Spring Boot application (`@Scheduled` bean, a one-off task from the `TaskScheduler` bean), written by the generator.
- `spring_auto_configuration.dart` re-exports the logging starter's (and through it `spring_boot_dart`'s) auto-configuration, so a test naming `springBootAutoConfiguration` (`ApplicationContextRunner`) needs no other dependency.

## 0.3.0

- feat(spring_boot_starter_flutter): themes from properties, free reads in Spring widgets

## 0.2.3

- add spring application handling
- docs(spring_boot_starter_flutter): add an example for pub.dev

## 0.2.2

- ci: run only the tests of the packages a change affects

## 0.2.1

- feat: spring_boot_starter_flutter, @Log, --dart-define properties, Flutter counter example

## 0.2.0

- the auto-configured `applicationTaskExecutor` and `taskScheduler` back off for beans registered by an `@Import`ed `BeanRegistrar` / `ImportBeanDefinitionRegistrar` of the application; their conditions are decided when the auto-configuration is read, like Boot's `OnBeanCondition`
- `fixedRateString`, `fixedDelayString` and `initialDelayString` that are or resolve to blank (`r'${jobs.rate:}'`) count as not set, like Spring (they failed as not a duration).
- Two `ErrorHandler` beans no longer fail the start: the scheduler takes the unique or primary one, else none (`getIfUnique`).
- `ErrorHandler` for the errors of scheduled tasks (`TimerTaskScheduler(errorHandler:)`; the auto-configured scheduler uses the `ErrorHandler` bean); a handler that throws stops the task, like Spring's `LOG_AND_PROPAGATE`.
- `@Scheduled(initialDelay: ...)` (or `initialDelayString`) alone runs the method once after the delay, like Spring 6.1.
- `TaskScheduler.scheduleAt(task, DateTime)` runs a task once at that time, like Spring's `schedule(Runnable, Instant)`.
- cron on the web: fields with values of 32 and above (`0 45 * * * *`, `50 * * * * *`) fire under dart2js (the field sets were 64-bit int bit masks, shifted modulo 32 there)
- an `applicationTaskExecutor` bean (alias `taskExecutor`, a `SimpleAsyncTaskExecutor`) unless the application has a `TaskExecutor`, like Spring Boot's `TaskExecutionAutoConfiguration`; it switches `@Async` event listeners on

## 0.1.7

- `spring.task.scheduling.shutdown.await-termination` / `await-termination-period`: the context's `closeAsync()` waits for the runs going on (`TimerTaskScheduler(awaitTermination:, awaitTerminationPeriod:)`, `runningTasks`; `destroy()` returns the `Future`)
- cron day of week like Spring's: MON-SUN are 1-7 and Sunday at the start of a range is 0, so `SAT-SUN`, `MON-SUN`, `FRI-SUN` parse
- breaking: `*` and `?` in the cron day of week are 1-7, so `*/2` is MON, WED, FRI, SUN (was SUN, TUE, THU, SAT); `L-0` is rejected
- cron lists of Quartz specials and values: `MON#1,MON#3`, `1,L`, `MON-FRI,SATL`
- `@Scheduled(scheduler:)` picks a `TaskScheduler` bean by qualifier or name; with several schedulers the default is the primary one or `taskScheduler`

## 0.1.6

- update road map
- ci: release with a button on main, skip new packages when publishing; shorter pubspec descriptions

## 0.1.5

- add feign runner + web socket runner
- add web core + faign starter for http calling

## 0.1.4

- feat: ObjectMapper in core — JSON on generated metadata (@Introspected, @JsonProperty/@JsonIgnore/@JsonInclude/@JsonCreator/@JsonValue), spring.jackson.* in Boot

## 0.1.3

- Initial version: @Scheduled methods (fixed rate, fixed delay, cron), TaskScheduler.
