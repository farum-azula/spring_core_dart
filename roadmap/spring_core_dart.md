# spring_core_dart

The runtime: container, AOP, SpEL, validation, `ObjectMapper`. Open
differences from Spring found in reviews: [fix_plan.md](fix_plan.md).

## Logging like Spring's

Done (October 2026): the root level is INFO with or without the logging
starter, the console writes to stdout on the VM (`print` in Flutter and on
the web), `LogFormatUtils.formatValue`, the `web` and `sql` groups, and
`--debug` / `--trace` selecting the framework's loggers
(`SpringApplication.debugLoggers`: `spring_core_dart`, `spring_boot_dart`,
`spring.web.server`). The container logs with Spring's texts: at debug
`Creating shared instance of singleton bean 'x'`, `Refreshing ...`,
`Closing ...`, `Loaded config file ...`, `Activating profiles [...]`,
`Running with Spring Boot v...`; at trace `Creating instance of bean 'x'`,
`Finished creating instance of bean 'x'`, `Pre-instantiating singletons`,
`Destroying singletons`, `Invoking destroy() on bean with name 'x'`,
`Publishing event in ...` (the type only), `Skipping missing resource ...`.
Values of properties are never logged.

Left:

- **The other packages' lines.** The web starter (`GET "/api/books",
  parameters={}`, `Mapped to BookController#list()`, `Completed 200 OK`),
  security (`Securing GET /api/books`, `Secured GET /api/books`, `Set
  SecurityContextHolder to anonymous`, the chain's filters at startup),
  cache, scheduling, `RestClient`, WebSocket, the OAuth2 client.
- **More container lines**, where Spring has them: autowiring by type at
  trace, `Filtered N auto configuration class`, the property lookups of
  `PropertySourcesPropertyResolver` (`Found key 'x' in PropertySource 'y'
  with value of type String`, left out: they would run before the levels
  are known and fill the startup hold).
- The `sql` group names loggers (`spring.jdbc.core.JdbcTemplate`,
  `spring.jdbc.core.StatementCreatorUtils`) that exist when the data
  starter does.

## JSON, next steps

Polymorphic types (`sealed` hierarchies with `@JsonTypeInfo` /
`@JsonSubTypes`), date and number patterns (`@JsonFormat`), `@JsonAlias`,
getters as properties, streaming of large documents, editor checks of
`@JsonProperty` names.

## Generator: incremental output per library

Moved to the release of the generated code
([generated_code_performance.md](generated_code_performance.md#incremental-output-per-library)).

## Jakarta annotations: keep or remove (open)

The JSR-330 / JSR-250 names Spring accepts besides its own are here only
for Java EE compatibility, which a Dart application has no use for, and
each duplicates a Spring one:

| Jakarta | Spring's own |
|---|---|
| `@Inject` | `@Autowired` |
| `@Named` (class / parameter) | `@Component('name')` / `@Qualifier('name')` |
| `Provider<T>` | `ObjectProvider<T>` |
| `@Resource` (a bean by name, not a file) | `@Autowired` + `@Qualifier` |
| `@Priority` | `@Order` |

`@Inject` and `@Named` are in the main library, the other three in
`package:spring_core_dart/jakarta.dart` (their names clash with `Resource`
and with other packages' `Provider`). Two ways for a reader to do one
thing, and `@Resource` next to the file type `Resource` confuses.

**Under question:** remove them all (annotations, `jakarta.dart`, their
handling in the bean factory and the generator, tests, docs, language
server) as a breaking change before 1.0. Stays for now. Not affected:
`@PostConstruct` / `@PreDestroy` and the validation constraints
(`@NotBlank`, `@Min`, ...), which Spring applications use every day.

## Bug: a stray error in a pool isolate fails another task (the patch after 0.12.0)

Found 11 December 2026. In `IsolateTaskExecutor` (isolate_task_pool_io.dart),
an error that reaches a worker isolate outside a task (a `Future` the task
left unawaited and that fails after the task answered, a timer's callback)
comes through the isolate's `onError` port; the pool takes the worker for
lost (`_lost`) and fails the task the worker runs at that moment, which can
be the next, unrelated task, with `IsolateTaskException('the isolate ...
ended')`. The error of the first task is only logged.

Expected: an error outside a task is logged with the worker's name and does
not fail the task that runs then (`errorsAreFatal: false` keeps the isolate
alive), or the worker is retired only once its current task has answered;
the task that leaked it cannot be told apart once it answered, so the log
line names the worker and the error. A regression test: task A leaves a
failing `Future`, task B on the same worker completes normally.

## `@Lookup` on getters (the patch after 0.12.0)

The owner, 12 December 2026. The build refuses `@Lookup` on a getter
("only methods can be lookup methods"), a rule taken from Spring, where
Java has no properties. A getter is overridden in the generated subclass
as easily as a method:

```dart
@Component()
abstract class Reports {
  @Lookup()
  Clock get clock; // generated: @override Clock get clock => ...getBean<Clock>()
}
```

Planned: `@Lookup` allowed on abstract getters and on `abstract final`
fields; a setter and a field with storage stay build errors with a clear
message. The docs say that a getter on a prototype bean gives a new
instance at each read (`reports.clock == reports.clock` is false), as the
method does; a deliberate departure from Spring (getters are Dart's form).
Misuse tests, the language server and the docs updated with it.

## Deferred: the post-processor chain per prototype (not in 0.12.x)

The owner, 12 December 2026: deferred, maybe later; no departure from
Spring for now. A report measured ~2–8 µs per prototype creation after
warm-up (the full `BeanPostProcessor` chain) against 0.04 µs for the
work itself (`DateTime.now()`), the same through a full-mode
`@Configuration` proxy call, while a singleton lookup by name costs
0.03 µs. If taken up: measure first (AOT benchmarks in
framework/core/spring_core_dart/benchmark/); a design correct by
construction (each framework post-processor declares the definitions it
can apply to, the context caches the list per definition, a post-processor
that declares nothing always applies), not "the chain returned the bean
unchanged once"; and first what Spring itself caches on this path
(`BeanPostProcessorCache` by kind, `beforeInstantiationResolved`, the
auto-proxy creator's `advisedBeans`, `InjectionMetadata` per class, the
resolved factory method, the by-type name caches, the per-method advice
chain).
