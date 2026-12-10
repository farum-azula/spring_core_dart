## Unreleased

- **Added:** `@JsonRootName('data')` names the property that wraps an object of the class at the root of a document, for an API that answers `{"data": {...}}`. `DeserializationFeature.unwrapRootValue` takes a root object of an introspected class out of its wrapper (`readValue`, `treeToValue`); `SerializationFeature.wrapRootValue` puts it in one (`writeValueAsString`); both off, as Jackson's `UNWRAP_ROOT_VALUE` and `WRAP_ROOT_VALUE`. Without the annotation the wrapper is the class's name. Lists, maps and plain values are read and written as they are; for a wrapped list, a class whose `@JsonValue` is the list. JSON of another shape fails naming the wrapper it expected. `valueToTree` and `convertValue` never wrap or unwrap. `ObjectMapper.reader()` / `writer()` give an `ObjectReader` / `ObjectWriter` whose `withRootName('data')` wraps and unwraps any root value, the features aside (Jackson's `withRootName`). `writeValueAsString` takes the declared type as `valueToTree` does, which also names the wrapper. There are no `spring.json.*` keys for the features: the application's mapper reads and writes JSON that is not wrapped, so they go on a mapper of its own (`rebuild()`).
- **Breaking:** `ScopedProxyMode.interfaces` makes a proxy of the interfaces the bean's class declares, as Spring's `INTERFACES` does: the bean is found and injected by those interfaces only, and asking for its class fails at startup with `No bean of type SessionCart ... The bean 'sessionCart' is a SessionCart behind a scoped proxy of its interfaces (@Scope(proxyMode: ScopedProxyMode.interfaces)): inject it by Cart.` It made the same proxy as `targetClass`. With it, a `final`, `base` or `sealed` class, or one with private members, can have a scoped proxy: `targetClass` cannot implement such a class.
- **Added:** `BeanDefinition.scopedProxy` takes a proxy that is not a `T`: one of the bean's interfaces (with `types` listing them), whose constructor takes an `Object Function()`, gets the instance as the container made it, an AOP proxy of the interfaces included. `NoSuchBeanDefinitionException` takes a `hint`, added to the message.
- **Breaking:** `AdvisorOrder.cache` is outside `AdvisorOrder.transaction` (`cache` is `Ordered.lowestPrecedence - 600`, was `- 500`; `transaction` is `- 500`, was `- 600`): the order is now method security, `@Observed` and the notifications, `@ConcurrencyLimit`, `@Retryable`, the cache, `@Transactional`, method validation. A cache hit opens no transaction (no connection, no `BEGIN` and `COMMIT`), and a result is stored once its transaction has committed, not before. An application advisor ordered from one of the two keeps its place beside that one only: at `AdvisorOrder.transaction + 10` (inside the transaction) it ran outside the cache and now runs inside it, so cache hits no longer reach it. `TransactionLifecycleRegistry`'s documentation names the cache starter among the packages that hold writes until a commit.
- Docs: `TransactionLifecycleRegistry` states what an implementation does at the end of a transaction: `transactionKey` is `null` from the moment the outcome is decided, so what the code that still runs then (the transaction's `afterCommit` and `afterCompletion`) writes is not held for a commit that has happened; `registerListener` fails whenever `transactionKey` is `null`; every listener is told, even when one before it throws, and the listeners hear of the end before the application's callbacks run. The data starter's registry does all of this.
- **Added:** `PlatformConsole`, the console of the platform the program runs on, which `printLogHandler` and the console of spring_boot_starter_logging write to, in any isolate, with each record's level where the platform keeps levels: standard output (or standard error) on the Dart VM; `print` in a Flutter debug or profile build (with colours, not on iOS, whose log shows the codes as text); in a Flutter release build, logcat through liblog's `__android_log_write` with each record's priority (tag `flutter`) on Android, the unified system log through libSystem's `syslog` on iOS and macOS (trace and debug as its Info type, the rest as Default: `syslog` cannot reach the Error type, and `os_log` is a C macro out of reach of `dart:ffi`), `print` elsewhere; on the web `console.debug`, `console.info`, `console.warn` and `console.error` by level, with ANSI colours as `%c` CSS in a browser and plain text in an edge function. No plugin and no package: `dart:ffi` looks the functions up in the process, `dart:js_interop` calls the console. Each isolate takes its console once from the first of `PlatformConsole.factories` (`PlatformConsoleFactory`) that supports `ConsolePlatform.current`: insert one before the built-in ones for a platform or a log of your own; `PlatformConsole.select(platform)` tells a test which console a described platform gets. `writeAll` writes a batch (one write on standard output); `supportsAnsi`, `escapesAnsi`; `inAnotherIsolate` makes the same console in another isolate (the logging starter's log isolate), `null` for a console that writes with a function of yours.
- **Breaking:** `printLogHandlerOut` is `null` by default, which writes to `PlatformConsole.current` with each record's level; it was a function writing to standard output, or `print` in Flutter and on the web. Set it to send the lines elsewhere, as before. `printLogHandlerColours` defaults to `PlatformConsole.current.supportsAnsi`: now also in a Flutter debug or profile build (not on iOS) and in a browser's console.
- **Added:** `IsolateHandoff`: values a library hands every isolate a pool starts, without the pool knowing the library. `contribute(name, value)` in the first isolate, `collect()` when an isolate is started (the web starter's `server.isolates.*` does), `receive(map)` first thing in the new isolate, `received(name)` there; `withdraw(name)`. The logging starter hands the port of its log isolate, so the isolates of a pool write through it.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).
- **Breaking:** the logger of a `@Log` class is in the `spring_gen/log.spring.dart` of the top directory that holds the class (`lib/spring_gen/log.spring.dart` for a class of `lib/`, `bin/spring_gen/log.spring.dart` for one of `bin/`), not in the `.spring.dart` of the `@ComponentScan` or `@SpringBootApplication` that scans it, so a class of `lib/` can log in an application started from `bin/`, and a class no scan reaches gets a logger too. Static code reads it as `<Class>Log.log` (`<Class>Log.<fieldName>` with a `fieldName`), the same logger as the instances' `log`. Change the import kept for `log` to `import 'package:my_app/spring_gen/log.spring.dart';` in `lib/` (`import 'spring_gen/log.spring.dart';` in `bin/main.dart`); the documentation of `Log` says so.
- **Added:** `EvaluationContextExtension` (Spring Data's SPI) is the one way to add names to the framework's SpEL: every bean of this type gives its names to the keys and conditions of the cache annotations, the method security annotations, the `#{...}` of the Supabase interfaces, the `:#{...}` of repository queries and the rate limit keys. Its `extensionId` reaches it alone (`security.principal`), its `properties` are read and its `functions` called by a bare name, the properties and methods of its `rootObject` are bare names too, and `customize` adds what reads the members of other classes (Spring reads them by reflection). A bare name is looked for in the extensions before the root of the expression (a property of another value, `#book.name`, stays that value's); a name two extensions give (a property, a function, a member of the root, or the one's id and the other's name) is refused whatever the order of their beans, at the evaluation (`EL1021E` for a property), and the expression names the one it means by its id (`security.principal`), as which extension an expression reads, the current user above all, must not depend on the order of the beans; another arity of a function is no clash. An id that is also a property of its own extension (an extension `tenant` that gives `tenant`) is refused the same way, as a bare `tenant` could mean either (Spring reads the extension, so a cache key `tenant + ':' + #isbn` would be one key for every tenant): give the extension an id of its own. Each extension is asked once per evaluation, so the current user is never kept from one call to the next. `applyEvaluationContextExtensions(context, extensions, rootNames:)` applies them to an evaluation context (Spring's `ExtensionAwareEvaluationContextProvider`; the `rootNames` keep the root's meaning), and `lazyEvaluationContextExtensions(provider)` reads the beans at the first evaluation, so an advice made early does not make them, and the beans they need, before the advices that wrap those.
- **Added:** `ambiguousExtensionNames(expression, extensions, {introspector, rootNames})` lists the bare names of an expression that more than one of the extensions gives, and the ids that are also properties of their own extension, each problem naming them and the ids that reach each, without evaluating it; the data starter checks every query expression with it once the application has started. `checkSpelContributions` takes the extension's `extensionId` among the declared `names`: declared, the id lets the build leave `tenant.principal` to the interpreter while another extension gives `principal` too.
- **Added:** `SpelAttribute`: a package puts it on a field of its annotation that holds SpEL, saying what the expressions see (`root`, `rootValues` such as the target, `variables` such as `#result`, `elementsOf`, `extendedBy`, the text's `form`), and the build compiles the expressions of every bean member that carries the annotation, with the member's types, into Dart functions of a `SpelInput` (`CompiledExpressionFunction`; the input holds the arguments, the root, the result, the element being tested, the target, the beans, the environment, the advice's variables and the extensions, `extension(id)`). The member's generated `MethodSignature` lists them (`expressions`, `compiledExpression(annotation, attribute, text)`), as an interface proxy's `ProxyMethod` does (`ProxyMethod.expressions`), each a `CompiledExpression`. Every programmatic API that takes an expression's text takes this function too, and the annotations compile onto it. A function that throws is not the answer: the advice interprets the text again, and the interpreter's value or error is final, as in Spring's mixed compiler mode. Spring compiles to bytecode at run time, after a number of interpreted calls; here the build compiles.
- **Added:** `SpelContributes`, on an `EvaluationContextExtension` class, declares the names it adds (`names`, `variables`, and the `members` it makes readable on other classes): the build compiles every expression that uses none of them, leaves those that do to the interpreter, and a misspelled name is still a build error. Without it, the build knows the names the declared type of the extension's `rootObject` shows, and an extension that overrides `properties`, `functions` or `customize` may give any name, so every name the build does not know is interpreted instead of failing the build. `checkSpelContributions(extension, declared)` stops the start of an extension that does not give a name it declares, or whose id is one of its properties; the generated bean definition of a class with the annotation makes it through that check.
- **Added:** `SpelParserConfiguration.allowsCompiledExpressions`: the build compiles only expressions the default operation limit can never refuse, so an advice whose parser has a lower `maximumOperations` interprets them all and its limit refuses what it must. `SpelOperations.synchronous`, through which compiled code reads a member typed `Object` or `dynamic`: a `Future` there throws, and the interpreter decides.
- **Breaking:** an `http:` or `https:` config data location (`spring.config.import=https://config.example.com/app.properties`) is a missing file only when its server answers 404 or 410. Any other status of 400 or above (a 503, a 401, a 403) fails the start with a `ConfigDataLoadException` naming the location and the status, never the answer's body, `optional:` or not and for a `-{profile}` variant too, where it was skipped as missing: a 503 for `app-prod.properties` started a `prod` application on the values of `app.properties` alone. A server that gives no answer at all (a connection refused or timed out, a host that does not resolve, a TLS failure) is skipped, with a warning, only for a location written with `optional:` and its variants; a required location and each of its variants fail with a `ConfigDataLoadException`, where a required one failed as not found and a variant was skipped. `spring.config.on-not-found=ignore` is about missing files and skips neither. This is stricter than Spring Boot, whose `UrlResource.exists()` takes an error answer without a body, and no answer, for a missing file.
- **Breaking:** `UrlResource.existsAsync()` is `false` only for a 404, a 410 or a server that gives no answer; another error status (a 503, a 403) is `true`, where any status of 400 or above was `false`. `@PropertySource(ignoreResourceNotFound: true)` therefore skips such a file no longer: the refresh fails with the `HttpException` of the read, naming the URL and the status, as Spring's `PropertySourceProcessor` skips only a missing file and a host it cannot reach.

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- `IntrospectedMethod.declaringTypeAnnotations`: the annotations marked `@BeanMethodAnnotation()` on the interface or class that declares a method of a bean's supertype (an HTTP service interface's `@HttpExchange('/notes')` for the controller implementing it), as Spring's `MergedAnnotations` reads the type hierarchy.
- `IsolateInfo.processSecret`: random bytes drawn once for the process, the same in every isolate of a pool (the `IsolateTaskExecutor`'s and the web server's give theirs to each isolate they start), for a key that must open in one isolate what another sealed when no secret is configured. `IsolateLocalState.isolateLocalState` may be empty: a bean that keeps nothing in its configuration is left out of the warnings.
- `IdGenerator` (Spring's `org.springframework.util.IdGenerator`): `generateId()` gives a new id as the text of a UUID. `RandomIdGenerator` makes random version 4 UUIDs from `Random.secure()` (Spring's `JdkIdGenerator`, named after what it does), `SimpleIdGenerator` counts up from `00000000-0000-0000-0000-000000000001` for tests. `${random.uuid}` draws from the same generator.
- **Breaking:** `ObjectMapper` reads JSON within Jackson 3's `StreamReadConstraints`, now a value of the mapper (`ObjectMapper.streamReadConstraints`, `StreamReadConstraints`, `JsonMapperBuilder.streamReadConstraints`): the default nesting depth is 500 (was 1000), as Jackson 3 and Spring Boot 4.1; the static `ObjectMapper.maxNestingDepth` and `ObjectMapper.maxNumberLength` are gone (`StreamReadConstraints.defaultMaxNestingDepth`, `defaultMaxNumberLength`). New limits, off or high by default as in Jackson 3: `maxDocumentLength` and `maxTokenCount` (none), `maxStringLength` (100 000 000) and `maxNameLength` (50 000), checked in the same pass before the text is decoded.
- **Breaking:** writing an object graph nested deeper than `StreamWriteConstraints.maxNestingDepth` (500) fails with a `JsonMappingException` naming the place (`ObjectMapper.streamWriteConstraints`, `JsonMapperBuilder.streamWriteConstraints`), as Jackson 3's `StreamWriteConstraints`.
- `BeanRegistry.containsBean(name)` and `BeanRegistry.containsBeanOfType(type)`, Spring Framework 7.1's `containsBean`: a `BeanRegistrar` sees what is registered already (here and in a parent).

## 0.11.0

- **Breaking:** the validation constraint `Size` is `Length` (Jakarta's `@Size`; one name in Dart and Flutter apps, since Flutter's `dart:ui` has a `Size`); its codes and message key follow (`Length.<object>.<field>`, `jakarta.validation.constraints.Length.message`), and its default message is `length must be between {min} and {max}`.
- `JsonSchemaGenerator.schemaOfType(TypeInfo)`: the schema of any type the mappers read (`List<Book>`, an enum, a scalar), and `schemaOfProperties(List<JsonSchemaProperty>)`: the schema of an object made of named properties with their types, constraints and descriptions (a method's arguments, as a tool's). The AI starter's `entity<T>()` and `@Tool` schemas use them.
- `@JsonPropertyDescription` and `@JsonClassDescription`, as Jackson's: the `description` of a property and of a class in their JSON schema, which a model reads (structured output, tools, MCP, A2UI components); a parameter of `schemaOfProperties` takes its annotation when it has no description of its own.

## 0.10.1

- The documentation of `@InterfaceProxy`, `InvocationHandler`, `InvocationHandlerFactory` and `ObjectMapper` uses the WebSocket starter's client as the example; the error for an interface proxy without a handler names `spring_boot_starter_websocket`.
- Method retries and concurrency limits, as Spring Framework 7 (`resilience.dart`, exported by the main library): `@Retryable` (`includes`, `excludes`, `predicate`, `maxRetries` 3, `delay` 1 s, `jitter`, `multiplier`, `maxDelay`, `timeout`, each with a `*String` form for `${...}`) and `@ConcurrencyLimit(limit, policy: ThrottlePolicy.block | reject)`, with `RetryablePointcut` / `RetryInterceptor`, `ConcurrencyLimitPointcut` / `ConcurrencyLimitInterceptor`, `MethodRetryEvent`, `MethodRetryPredicate` and `InvocationRejectedException`. The retry re-runs the rest of the advice chain; a `Future` is retried when it fails as well as when the method throws; each attempt gets a copy of its `List`, `Set` and `Map` arguments; the caller gets the last original failure. A `Stream` is retried into the stream the caller holds, its type kept by a `RetryStreamAdapter` (`StreamAttempts`). A `MethodRetryVeto` may forbid a retry (the data starter's for a joined transaction); a debug build logs its reason once per method. Spring Boot puts them into effect with `spring.resilience.enabled: true`.
- `RetryTemplate` (`execute`: `RetryException` with every failure; `invoke`: the last failure itself), `RetryPolicy` and `RetryPolicyBuilder` (`include<E>()` / `exclude<E>()` besides `includes` / `excludes`), `RetryListener` and `CompositeRetryListener`, `BackOff`, `FixedBackOff` and `ExponentialBackOff` (with jitter), in `core.dart`: the same retries in code, without the switch.
- Never retried, whatever is included: Dart `Error`s and a `NonRetryableException`, a marker that the validation's `ConstraintViolationException`, `BindException` and `ValidationException` implement (and the security's and the data starter's exceptions that a new attempt cannot cure). `NestedException` and `NestedExceptionUtils`: the cause of an exception that wraps another, implemented by `BeansException`, `ConversionFailedException`, `JsonMappingException`, `ExpressionException` and `AccessException`; the retries match along it.
- `RequestDeadline` and `RequestDeadlineExceededException` move here from `spring_web_dart` (which still exports them), so that the retries and code without the web packages read the same deadline: a retry whose pause would end after the deadline is not made.
- `AdvisorOrder`: the one place that orders the framework's advice, from the outside in: method security, `@Observed` and the Flutter starter's notifications, `@ConcurrencyLimit`, `@Retryable`, `@Transactional`, the cache, method validation. **Breaking:** `MethodValidationPostProcessor.order` is `AdvisorOrder.methodValidation` (was `Ordered.lowestPrecedence`): an application advisor or aspect without an order now runs inside method validation.

## 0.10.0

- **Breaking:** `@ProxyTargetClass()` is renamed `@AccessHook()`: it marks an annotation whose members get access hooks in a generated subclass of the bean (a public field is an implicit getter and setter pair, so the bean's own `this.items` reaches the hook too). Only the annotations of `spring_boot_starter_flutter_signals` have hooks the generator writes; a member with any other annotation marked `@AccessHook()` fails the build.
- **Breaking:** `TransactionSynchronizationRegistry` is renamed `TransactionLifecycleRegistry` (it borrowed JTA's name with another API, next to the data starter's `TransactionSynchronizationManager`), and `TransactionLifecycleListener.afterRollback` is `afterRollbackOrUnknown`: it is also called when the transaction's end is unknown (a failed commit or rollback).
- `DefaultListableBeanFactory.dependencyCandidateNames(dependency, requester:)`: the beans an injection point points to, as the container chooses them, without creating any (for tools drawing the bean graph); `removeBeanPostProcessor`, for a tool that watches the beans only while used. `ProfileCondition` reads `@Profile (dev)` in the condition evaluation report.
- **Breaking:** `AopProxyFactory.adviseSelfCalls`, `ProxyInvoker.adviseSelfCalls` and `ownChainFor`, `SelfCallInterceptor`, `MethodInvocation.isSelfCall` and `runOutsideProxyBodies` are gone: nothing advises a bean's calls on itself any more (the signals starter makes such a bean as a generated subclass instead). `@AccessHook()` now marks an annotation whose members that subclass handles.
- `CallerContextPropagation` and `CallerContexts`: capture who the caller is and run code later as that caller (the signals starter runs an effect again as the user it was made for).
- `TransactionLifecycleRegistry` and `TransactionLifecycleListener`: what code that keeps state learns of the running transaction (which one, savepoints, commit, rollback) without depending on the package that runs it; the data starter registers one.
- `CallerBoundReads` and `CallerIdentitySource`: a neutral hook for code that keeps values to know that a value depended on the caller. `DerivedFutures`: finds the future advice keeps from the one the caller holds. `MapTypes` and `MethodSignature.resultMapTypes` / `parameterMapTypes`: the types of a `Map` a filter copies. `ProxyInvoker.prependAdvisor`: outermost advice for the members a proxy already intercepts.
- `ErrorHandler`, as in Spring's core (it was in `spring_boot_starter_scheduling`, which still exports it), and `TypedErrorHandler<E>` for the errors of one type; a typed handler is deliberately no `ErrorHandler`, so a component asking for any handler never gets it.
- `IntrospectionPropertyAccessor` takes an optional `checkRead`, which sees each value read and may refuse it by throwing; `StandardEvaluationContext.equalityOperandCheck` does the same for the operands of `==` and `!=`.
- **Breaking:** `Introspector.byClassName` is gone; `Introspector.byQualifiedName` finds a class by `Introspection.qualifiedName` (`<library>#<class>`, from the new `Introspection.library` the generator writes), and gives `null` when two classes share the name, instead of the first one registered.
- Self-calls of a subclass proxy are decided by the innermost running code: a callback another advised bean makes through the bean's reference is advised, as in Spring where the reference is the proxy (it was taken for a self-call while the bean's code was anywhere on the stack or in the zone).
- `ObjectMapper` applies Jackson's `StreamReadConstraints`: a JSON text nested deeper than `maxNestingDepth` (1000) or with a number of more than `maxNumberLength` (1000) digits is a `JsonMappingException` before it is decoded; a `BigInt` is parsed once.
- `SecretNames` knows more secret names: `passcode`, `sessionid`, `connectionstring`, `mnemonic`, `seedphrase`, `clientassertion`, `codeverifier` anywhere in a name; `jwt`, `bearer`, `authorization`, `cookie`, `session`, `dsn`, `otp`, `pin`, `cvv`, `cvc`, `hmac`, `assertion`, `verifier` as its last word. `SecretNames.maskedUrl` masks the password and the secret query parameters of a URL. The documentation says that only names are looked at, never the entries of a collection or the fields of a record.
- `doubleEquals` and `doubleHash`: doubles compared as Lombok's `@EqualsAndHashCode` and Java's `Double.equals` do (`NaN` equals `NaN`, `0.0` not `-0.0`); `deepEquals` and `deepHash` use them for doubles.
- `BeanDefinition.factoryMethodReturnType`: the declared return type of a `@Bean` method, which a bare `@ConditionalOnMissingBean()` looks for.
- Fixed: a condition can read members of an `@Introspected` bean (`@ConditionalOnExpression('@flags.on')` failed with `EL1008E` or `EL1004E`). The context registers the modules' class descriptions before it runs any condition, whichever module holds them; beans keep their order, so a bean registered after the condition is still not found, as in Spring.
- SpEL's `Set.union` takes any set: the new set keeps the element type when every element fits and is a `Set<Object?>` otherwise (it reported a method not found, `EL1004E`). `addAll` and `putAll` take a wider collection whose elements fit (`#ints.addAll({1, 2})`). A method that stores a value a typed collection cannot hold (`add`, `addAll`, `insert`, `set`, `put`, `putIfAbsent`, `putAll`) now fails with `EL1029E`, which names the collection's type and the value's, instead of `EL1004E`, and changes nothing.

## 0.9.0

- Renamed: the introspection classes are named from `@Introspected`, not from beans (they describe classes, what the generator writes for an `@Introspected` class or for one the build finds in use, not the container's beans): `BeanIntrospection` → `Introspection`, `BeanIntrospector` → `Introspector`, `BeanProperty` → `IntrospectedProperty`, `BeanMethod` → `IntrospectedMethod`, `BeanConstructor` → `IntrospectedConstructor`, `BeanParameter` → `IntrospectedParameter`; their `toString()` says the new names. The context's introspector is the bean `introspector` (was `beanIntrospector`; `ApplicationContext.introspectorBeanName`, was `beanIntrospectorBeanName`). `BeanWrapper` keeps its name (Spring's own). The described class is `Introspection.type` (was `beanType`) and `IntrospectionPartError.type` (was `beanType`), and the examples name the described object `object`, not `bean`.
- Renamed: `ProxyInvoker.invoke`, `invokeAsync` and `invokeFutureOr` take named arguments, `invoke(proxy: this, target: this._target, methodIndex: 0, arguments: [a, b], original: (args) => ...)` (were positional: `invoke(this, this._target, 0, [a, b], (args) => ...)`); regenerate the `.spring.dart` files, and a proxy written by hand names them. Measured with `benchmark/proxy_invoker_benchmark.dart` (Apple M5, AOT, ns per call, positional / named): a wrapper proxy 32.3 / 32.3 with advice and 19.8 / 19.8 without, a subclass proxy 44.4 / 44.0 and 28.0 / 27.3: the same.
- **Object methods on introspection:** `@EqualsAndHashCode(include, exclude, callSuper)`, `@ToString(include, exclude, includeNames, callSuper, mask, reveal)` and `@CopyWith(include, exclude, constructor)`, Lombok's annotations, options as parameters only; each makes the class described (no `@Introspected` needed). `==`, `hashCode` and `toString()` are typed functions the generator writes into the class's description, `Introspection.objectMethods` (`ObjectMethods<T>`: the fields chosen, `List`/`Set`/`Map` by content, the superclass's part with `callSuper` from its description or its own methods, `SuperMethod`); the class mixes in `IntrospectedObject`, written once by hand, whose `==` (`identical`, or the same runtime type and equal fields), `hashCode` and `toString()` find them through `Introspector.objectMethodsOf` (by runtime type, cached per type and for the last type; a subclass without a description of its own uses its closest described superclass's, a generic class's parameterizations its description). Without a registered description they throw a `StateError` that says how to register it (start the context, or `Introspector.shared.registerAll($<module>Introspections)` in a unit test), never a silent comparison by identity. `copyWith` (a getter of a function type, so `copyWith(x: null)` clears without a lint) is written into the module's `<library>.spring.introspection.dart`. Measured (`benchmark/object_methods_benchmark.dart`, Apple M5, ns per call, AOT / JIT, hand-written in parentheses): `==` 14 / 14 (8 / 9), `hashCode` 17 / 28 (11 / 16), a lookup in a set of 1,000 33 / 49 (19 / 25), `toString()` 199 / 153 (195 / 143); the cache of the last type saves 4-5 ns a call over the map alone. No build key: the methods are the application's behaviour at run time.
- `SecretNames` (moved here from the data starter's statement logging): the one rule for names whose values are masked (`password`, `apiKey`, `refresh_token`, ... as `******`), shared by `@ToString` (decided at build time, the value never read) and the data starter's trace lines.
- `deepEquals` and `deepHash`: equality and hash by content of lists, sets, maps and other iterables, nested ones too; the generated `==` and `hashCode` use them for collection fields.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- `CacheStore`, where a cache keeps what it may lose: bytes by a path, read and written asynchronously, kept across restarts when the store can (a folder, the browser's IndexedDB); `InMemoryCacheStore` for tests. The cache starter keeps `@Cacheable` results of `spring.cache.type: disk` in one, the Flutter starter the resources it downloads; an app with both shares the place, each in a folder of its own with a limit of its own.
- `VersionedResource`, a resource that knows the version of its content (a digest of the file it holds): with `spring.cache.resource-version` a cache key made of one is its address and that version.
- `BeanIntrospection.classType`, `listOf`, `setOf` and `mapOf`, and `BeanIntrospector.byClassName` (the class's name in its source, the same in a minified build): a value kept on disk by the name of its class is read back as that class.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- `@ProxyTargetClass()` (`package:spring_core_dart/spring_core_dart.dart`), for an annotation class: a bean with a member that carries such an annotation gets a proxy that extends its class, with every member in it, and the calls the bean makes on itself run the advice that asks for them: a `SelfCallInterceptor` (`package:spring_core_dart/aop.dart`; `AopProxyFactory.subclass(adviseSelfCalls: true)`, `ProxyInvoker.adviseSelfCalls` and `ownChainFor`). For advice that follows a bean's own state (reactive fields), where a method of the bean assigns a field another member is computed from. Every other advice on such a bean, and every other bean, is as before: a call on `this` skips the advice, as in Spring.
- A bean with such a member that no advice matches (the starter of the annotation left out of the application) is said so once in a warning of the logger `spring_core_dart.aop`, instead of the annotation doing nothing without a word.
- AOP: the call of an advised synchronous member is about two and a half times faster (a getter through one interceptor: 124 to 48 ns, debug build): the chains are kept by member index, the call makes one object and no closure of its own, and a zone is looked into only once a `Future` member of a subclass proxy has run. Advice sees an empty unmodifiable `args` for a member without arguments.
- `TypeCapture<T>` and `MethodSignature.returnTypeArguments` (`package:spring_core_dart/aop.dart`): the type arguments of a getter's type, kept so that advice can use them as types again (`List<Book>` gives `TypeCapture<Book>()`, opened with `run(<E>() => ...)`). Written by the generator for the getters of a `@ProxyTargetClass` bean.

## 0.8.0

- `TimerDrivenWork` (`package:spring_core_dart/core.dart`): a bean that runs work on timers names it (`timerDrivenWork`), for whoever runs the application where timers do not fire between requests (the edge starter's warning list), as `IsolateLocalState` names state kept in memory.
- `Sha256` (`package:spring_core_dart/core.dart`): SHA-256 and HMAC-SHA-256 in plain Dart (`digest`, `hmac`, `hex`), on every platform and without a dependency; the web starter's rate limiter hashes addresses with it.
- **Fixed:** `JsonSchema`: `uniqueItems` takes time in the size of the array, not in its square (a hash table of the items instead of every pair compared): 50,000 items in milliseconds where 20,000 took a second of the isolate. What is equal is as before: `1` and `1.0`, objects with their keys in any order, and the pair reported.

## 0.7.4

- Isolates (`package:spring_core_dart/core.dart`): `IsolateInfo` (the isolate the code runs in: its name as the logs show it, its number in a pool, whether it is the application's first), `IsolateLoad` and `IsolateLoadSource` (how busy an isolate or a thread is: one row of a task manager; rows of one name are merged), `IsolateLoads` (every source asked, and `track` for an isolate the application starts itself), `IsolateLoadSampler` (the event-loop lag and busy share of the current isolate and the process's memory, measured only while someone reads, the platform's own timer lateness taken off), `IsolateReporter` and `IsolateReports` (what each isolate of a pool tells the first one), `IsolateLocalState` (a bean that keeps state per isolate, named in the pool's warning), `PrimaryIsolate` and `PrimaryIsolateHandler` (a question any isolate asks, answered by a bean of the application's first isolate: for what exists once, such as the pool or a number added up from every isolate).
- `IsolateTaskExecutor`: work that would block run in a pool of isolates (`submit`, `submitWith`), started on demand up to `coreSize`, then a queue, then up to `maxSize`, idle ones leaving after `keepAlive`; `IsolateTaskRejectedException` when full. In a browser, where no isolate can be started, the task runs in the calling isolate with the same API, and the build has no isolate code. Its isolates are `task-1`, … in the logs and rows of the task manager.
- The default log line (`printLogHandler`) starts with the isolate's name in an isolate other than the application's first: `[isolate-2] [logger] INFO: …`.
- `ApplicationEvent.eventName`: an event's name in logs and the debug timeline, its class's name by default; the framework's events give theirs (`ContextRefreshedEvent`, …), which a release build would otherwise show shortened (`minified:Class12`).
- `BufferingApplicationStartup.record`: a step that already ran (from a time, for a length, with tags), kept in the order the steps began: what happened before the startup existed, or an event.
- Observations (Micrometer's Observation API, `package:spring_core_dart/observation.dart`): an `ObservationRegistry` creates `Observation`s (name, contextual name, low-cardinality tags, error, start and stop on a monotonic clock) and tells its `ObservationHandler`s (`onStart` and `onError` in order, `onStop` in reverse, `supportsContext`) through an `ObservationContext`; `observe` stops the observation when the work returns or, for a `Future`, completes, and records the error. The current observation is kept in a `Zone`, so one created inside another, after an `await` too, is its child. `ObservationRegistry.noop` (and a registry without handlers) records nothing. `@Observed` on a method or a class (its methods, not getters or setters) and the `ObservedAspect` (`@Around('@annotation(Observed) || (@within(Observed) && execution(* *(..)))')`) measure the calls: name `method.observed` and contextual name `Class#method` unless given, tags `class` and `method`.

## 0.7.3

- `ResourceRoot`, `Resources.addRoot` and `Resources.addProtocolRoot`: a set of files that is no directory and not embedded joins `resources:` (a path not embedded is looked up there, before `lib/resources/` on disk, and its patterns `**/*.md` list them) or gives a protocol of its own patterns (`asset:docs/**/*.md`).
- `BracePlaceholders`: `{{key}}` in a text that is not configuration (Markdown pages) replaced by a value of the key; one without a value stays as it is, `\{{` writes `{{`, and `${...}` is left alone.
- `JsonSchemaRegistry.schemas`: the schemas added, by the URI each is known by (read only), for the actuator's `jsonschemas` endpoint.
- JSON Schema (draft 2020-12): `JsonSchema` checks decoded JSON and lists each `JsonSchemaViolation` with its JSON pointer (`/items/2/price: must be at least 1`), `$ref` across documents through a `JsonSchemaRegistry`; `JsonSchemaGenerator` writes the schema of `@Introspected` classes as `ObjectMapper` writes them (JSON names, `readOnly` / `writeOnly`, constraints as keywords, nested classes in `$defs`); `@JsonSchemaSource('resources:...' | 'https://...' | 'github:...')` names the schema of a class, `JsonSchemaLocations.resourceOf` the place of a downloaded copy below `lib/resources/`, and `ObjectMapper(schemaResolver:)` (also `JsonMapperBuilder.schemaResolver`) checks the JSON of such a class before reading it, throwing `JsonSchemaValidationException`.
- An embedded resource (`EmbeddedResource.text`) gives its text as it is and makes its bytes only when they are read: a pattern over many files (`resources:content/**/*.md`) encoded every one of them to UTF-8 to list it, and `readAsString` decoded them back (47 ms for 834 Markdown files, now 2 ms).

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- `ContextResource` (`pathWithinContext`): a `resources:` file knows its path below `lib/resources/`, embedded or read from disk (`ClasspathFileResource`), so a feature that lists files by a pattern can name them.
- `ApplicationStartup` and `StartupStep` (Spring's startup metrics; `ApplicationStartup.none` by default) and `BufferingApplicationStartup`, which keeps the ended steps (`RecordedStartupStep`). The bean factory records each eager bean as `spring.beans.instantiate` with its `beanName`.
- `StartupPacer` (`DefaultListableBeanFactory.startupPacer`): asked between eager beans, it may make the start wait (for a frame of a splash, say).
- `RemoteAddressResolver` and `RemoteAddresses`: the addresses are read by a chain of resolvers, the application's first (by `Ordered`), then the built-in `GitHubAddressResolver` and `UrlAddressResolver`; a new kind of address (`cdn:`) is a resolver, not a change of the others.
- `RemoteAddress` and `RemoteAddressPolicy`: every address the configuration downloads from is read one way (`https://`, `http://`, `github:owner/repo/path@ref`) and checked one way: an insecure one stops the start with `InsecureConnectionException`, naming it and its property, unless `spring.remote.allow-insecure=true`, which logs a warning listing them.

## 0.7.1

- No changes of its own; released with the family version 0.7.1.

## 0.7.0

### Changes

- For smaller generated code (all additive; code generated before keeps compiling): `BeanProperty`, `BeanMethod`, `BeanConstructor` and `BeanIntrospection` have const constructors (their lists are kept as given, no longer copied; an introspection indexes its properties and methods by name on first use), and `BeanProperty.type` may be left out when `typeInfo` is given. New `AdvisedWrapper` and `AdvisedSubclass` mixins implement `Advised` for generated proxies through `aopInvoker`. New `AopTarget` and `MethodSignature.of(name, target, ...)`: the bean class part of the signatures, shared by a proxy's members; the `targetType`, `targetTypes`, `targetAnnotations`, `targetAnnotationTypes`, `declaringType` and `declaringTypes` of `MethodSignature` are getters now (same values). `AopProxyFactory.pruned()` takes an optional `reason`, `AopProxyFactory.prunedReason` by default. `NamedArguments.argumentOr` / `PositionalArguments.argumentOr`: an argument as `Function.apply` would pass it, or the parameter's default.
- `AopProxyFactory.deferred(signatures:)`: a bean of a library package whose proxy class the application writes; `BeanModule.aopProxies` (by definition `source`) brings those factories, and the context uses each in its definition's place, whichever module loads first, also for a definition an `ImportBeanDefinitionRegistrar` registers (`DefaultListableBeanFactory.registerAopProxies`; the definition itself, which other contexts of the process may share, is not changed). New `ConfigurableListableBeanFactory.aopProxyOf(definition)`: the proxy factory a bean factory uses for a definition (a custom implementation of the interface must add it). Without the factory, advice matching the bean fails the startup with `AopProxyFactory.deferredReason`, which names the cause (a context built without the application's generated module, such as an `ApplicationContextRunner`) and the fixes; the check runs before the singletons are created (after the application's `conversionService` is set, so the advisors it creates convert their values with it), so a lazy bean fails at startup too, not on first use (`AspectAutoProxyCreator.checkDeferredProxies`); a bean it found no advice for is not checked again when created.
- Proxies the build pruned fail closed. `AopProxyFactory.pruned` and the main and `subclass` constructors take `knownAdvisors`: the sources of the aspect and advisor beans the build accounted for (an entry without `#` covers a package); a factory with it and a class is partial (`AopProxyFactory.isPartial`: only the members the build found advice for are intercepted). When such a factory is in use, the startup check (`AspectAutoProxyCreator.checkDeferredProxies`) fails with an `AopConfigException` naming `aop_prune: false` if an aspect or advisor bean of the context or an ancestor is not among them (one an `ImportBeanDefinitionRegistrar` registers, or a `registerSingleton` advisor). A pruned factory without `knownAdvisors` knows none. `Advised.addAdvisor` / `addAdvice` on a partial proxy (`ProxyInvoker.partial`) and `ProxyFactory.getProxy` for a partial factory throw an `AopConfigException`.
- `DefaultListableBeanFactory.registerAopProxies` throws an `AopConfigException` for a factory that cannot proxy (a placeholder, `pruned`, `unavailable`) and for a source that already has a factory proxying other members (the same one again is ignored; the first stays). The startup check covers every definition whose own factory is a placeholder: advice matching a member that the factory in use does not intercept fails the startup, also when a factory was registered for it. `AspectAutoProxyCreator.advisors` is unmodifiable.

## 0.6.3

### Changes

- Test: `core_properties_drift_test.dart` keeps the properties classes of `core_properties.dart` (`spring.config.*`, `spring.profiles.*`, `spring.main.cloud-platform`) and the code that reads them by name together: same keys, same defaults. The generated metadata now names the map keys `spring.profiles.group.*`.
- Removed: `classpath:` and `classpath*:` are gone (use `resources:` and `resources*:`); a `classpath:` location is an unsupported protocol like any other unknown prefix. `ClasspathResources.migrate`, `migrateOptional`, `legacyPrefix`, `legacyAllPrefix` and `resetLegacyWarnings` are gone with the warning.
- Renamed: `ClasspathResources` is now `Resources` (file `resources.dart`).

## 0.6.2

### Changes

- `resources:` replaces `classpath:` (and `resources*:` replaces `classpath*:`) everywhere a location is read: `ResourceLoader`, `ResourcePatternResolver`, `spring.config.import`, `spring.config.location`, `@PropertySource`, `@Value`, `BeanModule`. The default config locations are `optional:resources:/;optional:resources:/config/`. `classpath:` still works in 0.6.2 and logs one warning per location (`'classpath:x' uses the prefix classpath:, which is now resources: (classpath: is refused in the next minor release)`); the next minor release refuses it. New: `ClasspathResources.migrate` / `migrateOptional`.

## 0.6.1

### Changes

- `BeanModule.typeDepths` and `BeanIntrospector.typeDepth(type)`: for each type of `typeTests`, the length of the longest chain of supertypes up to `Object`. Of two types a value is an instance of, the greater depth is the closer one; `@Transactional(rollbackFor:, noRollbackFor:)` uses it to let the closest entry decide, as Spring does.

## 0.6.0

### Breaking

- Without `spring_boot_starter_logging` the default log level is now `info` (it was `warning`), as Spring's with or without Boot: `log.info` lines of an application of `spring_boot_dart` alone appear, and so do the framework's own `info` lines. Set `logging.level.root=warn` (or `SpringLog.level`) to get the old output.

### Changes

- `SpelOperations`: the operators of SpEL as plain functions (`divideInts`, `modulus`, `power`, `concat`, `equals`, `compare`, `toBool`, `listElement`, ...). The interpreter runs them for `/`, `%`, `^`, `==`, `<`, `+` on text and the conditions, and so does the code the generator writes when it compiles an expression to Dart (the `:#{...}` of the data starter's `@Query`), so both give the same answer, errors included. The interpreter's behaviour is unchanged.
- `BeanIntrospector.register` merges a description that holds fewer parts than the one it would replace (two modules of one package describe a class for their own uses: one writes it out, the other reads it in): getters and setters, the constructor, `instantiate`, `fromJson`, `toJson`, methods and annotations of both are kept, the new one winning where both have one, and the parts are the union (a `specialize` of a generic class merges what both specialize to). A description that holds every part of the old one replaces it as before.
- A `BeanIntrospection` may leave out the parts of a class that nothing uses, as the generator now does (see `spring_core_dart_generator`): `BeanProperty`'s getter is optional like its setter (`isReadable`, `getValue` throws), and `BeanIntrospection.parts` (`IntrospectionPart.read`: the getters, `write`: the constructor, `instantiate`, setters and `fromJson`, `methods`: the methods; all of them by default, so hand-written descriptions are unchanged) says what a description holds (`describesPart`, `requirePart`). Using a part that was left out throws an `IntrospectionPartError` (a `StateError`) that names the class and the part and says to add `@Introspected()`, never an empty object: `Book is described without its getters, but it is written out as JSON. The build described only what it saw used, and did not see that: add @Introspected() to Book.` `ObjectMapper` (writing without getters, reading without a constructor and setters, a class-level `@JsonInclude(nonDefault)` without a way to create an instance; the mapper-wide `default-property-inclusion=non_default` falls back to the defaults of the types), `BeanWrapper` (`NotReadablePropertyException` and `NotWritablePropertyException` carry the reason), `DataBinder.construct` and `bind` (before any field is bound), and expressions (a property without a getter) fail this way; a method of a class described without methods is the usual `SpelEvaluationException` (`EL1004E`, method not found, with the expression and position) that adds the reason. `BeanValidator` reads only the properties that have constraints, `@Valid()` or `@Each()`, and fails when one of those has no getter. The methods `ObjectMapper` needs (`@JsonValue`, `@JsonAnyGetter`, `@JsonAnySetter`) are still described when the method list is left out.
- `BeanParameter.hasDefaultValue` / `defaultValue` and `BeanProperty.hasInitialValue` / `initialValue`: the default of an optional constructor parameter and the constant initial value of a field, for code that writes defaults without reflection (`spring_boot_starter_data`'s `DEFAULT` clauses: `bool inStock = true`). Only constants the generator can write are described (`null`, `bool`, `int`, `double`, `String`, enum values, `const` collections, `const` objects); anything else, such as `DateTime.now()` or a non-const `[]`, leaves `has...` `false`. The generator writes them for introspected classes.
- The container logs its main steps with Spring's texts, at `debug`: `Creating shared instance of singleton bean 'x'`, `Refreshing ...`, `Closing ...`, `Loaded config file ...`, `Activating profiles [...]`, `Overriding bean definition for bean 'x' with a different definition`; and at `trace`: `Creating instance of bean 'x'`, `Finished creating instance of bean 'x'`, `Pre-instantiating singletons in ...`, `Destroying singletons in ...`, `Invoking destroy() on bean with name 'x'`, `Publishing event in ...: Type` (the event's type only), `Skipping missing resource ...`. The loggers are `spring_core_dart.beans`, `.context`, `.context.config` and `.core.env`. Values of properties are never logged.
- `AopProxyFactory.pruned(reason:)`: what the generator writes for a bean no pointcut it can read matches, with no signatures (smaller generated code than a full proxy that never advises); `unavailableReason` says why. Advice an application registers at run time without the build seeing it is not applied to such a bean; the option `aop_prune: false` keeps every proxy.
- `printLogHandlerOut`: where `printLogHandler` writes its lines (standard output on the VM, `print` in Flutter and on the web); replace it to send them elsewhere.
- `ProxyMethod`'s `call` is optional: the generator leaves it out of a method no real implementation exists for, and `callOn` then throws a `StateError`.
- `BeanModule.typeTests` and `BeanIntrospector.isInstanceOf(type, value)`: whether a value is of a `Type` or a subtype of it. The generator writes a `value is T` test for every type written in an annotation (`@Transactional(noRollbackFor: [OutOfStock])`); without one, the exact runtime type is compared.

## 0.5.0

### Breaking

- A required config location or import that finds nothing fails the start wherever it is written, as in Boot: a wildcard location without a match (`file:./config/*/`, `configtree:/etc/*/`, `file:./config/*/app.yml`), and an import in a profile-specific file or in a file it imports (0.4.3 loaded them).
- Whether a location found anything is decided once the profile files are read, as Boot's `checkMandatoryLocations` decides it: a location whose `-{profile}` variant is found counts as found, and a `classpath:` directory counts only when a file is found in it (no longer because `lib/resources/` has it on disk).
- A `configtree:` location must end with `/`, also an `optional:` one, as in Boot.
- A file named at several places is read once, at the place Boot keeps: the later item of a list (`x,y,x` puts `x` above `y`), the command line's `spring.config.import` before `additional-location` before `location` (so `--spring.config.additional-location=file:./config/` wins over `./config/*/`); it is not read at the other places, so only the encoding hint written where it counts applies.
- The `-{profile}` variants of an imported file win over the importing file's own profile files, in Boot's order (`x-dev.yml` beats `application-dev.yml` when `application.yml` imports `x.yml`).
- A profile file may not set `spring.profiles.active`, `.default` or `.include`, in any of its documents and under any relaxed spelling (`spring.profiles.Active`), as in Boot; in files that a profile file or an on-profile document imports, the profile keys are ignored.
- Profile group names are matched exactly, as Boot's map keys are (`spring.profiles.group.Prod` is no group of `prod`).
- A bracketed list element other than `[0]`, `[1]`, ... (`spring.config.import[x]`, `[1]` without `[0]`) fails the start, as Boot's "left unbound"; `spring.config.activate.on-cloud-platform` and `spring.main.cloud-platform` ignore list forms.
- A `;` group of locations is one location, also in a file's `spring.config.import` (`x.yaml;y.yaml` loads both): optional when its first entry is, found when any entry finds something.
- Not-found errors name the location as written: the whole `;` group, a relative import as written, the extension hint kept.
- `.properties` config files are read as Boot's `OriginTrackedPropertiesLoader` reads them: `#---` right after a `#` comment line is a comment, a line continued with `\` runs into a following `#---`, `key[]=a,b` sets `key[0]` and `key[1]`, and empty keys are skipped.
- Brackets in a file location are removed from its path (`conf[x]/app.yml` reads `conf/app.yml`), and an unknown `[encoding=…]` charset fails the start, even for an `optional:` location.
- `PropertiesParser` (`@PropertySource` files, message bundles) reads exactly as `java.util.Properties`: only a space, a tab or a form feed is whitespace, a line holding only `\` joins nothing, and a byte order mark is part of the first key.
- Resource patterns are cleaned as Spring's `StringUtils.cleanPath` cleans them, the whole pattern: `\\` is one `/`, each other `\` a `/`, and `.` and `..` segments are resolved. So a `{name:regex}` must not use `\` (write `[0-9]`, not `\d`).
- In a `file:` pattern only the directory before the first wildcard is percent-decoded, as in Spring: `file:mail/%2A.txt` is the one file named `*.txt`.
- A `classpath:` path whose `..` climbs above `lib/resources/` finds nothing, as Java's class loader refuses such a name.

### Changes

- The config processing follows Boot's contributor tree: lists, nested and repeated imports, `;` groups, profile files and on-profile documents are read in Boot's order.
- Spring Boot 4.1 file hints: `[encoding=…]` names a `.properties` file's charset (UTF-8, ISO-8859-1 and US-ASCII, by Java's names and aliases such as `latin1`; YAML stays UTF-8, as in Boot), and several hints go in any order (`x.conf[.properties][encoding=utf-8]`).
- `ConfigDataEnvironment.fileHints(location)` reads a location's path, extension hint and encoding hint as the app does; `PropertySourceLoader.encodingFor` says whether a format uses the encoding hint.
- Extensions and extension hints are matched without case (`x.YAML` reads `x.yaml`), as in Boot.
- A wildcard file location with an extension hint (`file:./conf/*/app[.yml]`) finds its files (it read nothing).
- A config file that is not valid in its encoding fails with a `ConfigDataLoadException` naming the file and the encoding (was a bare `FormatException`).
- YAML nested too deeply to read fails with a `FormatException` instead of a stack overflow.
- An `.xml` import fails with "XML properties files are not supported" (an `optional:` one is skipped); `application.xml` is not looked for.
- `printLogHandler` colours its lines only when standard output is a terminal that shows ANSI colours (not in a file or a pipe, in Flutter or in a browser), as Spring Boot detects one; `printLogHandlerColours` turns the colours on or off.
- `ClasspathResources.normalize` cleans a classpath path as Spring's `cleanPath` does (`null` when it climbs above the root).

## 0.4.3

- Flutter security (#15)
- feat: single sign-on with OAuth 2.0 / OpenID Connect (spring_boot_sta… (#11)
- docs: the READMEs and docs/ rewritten: what it is, why and when you need it, an example, then Spring (#10)

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs
- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- `Principal` (who acts, like `java.security.Principal`) moved here from `spring_web_dart`, which still exports it: the web layer and Spring Security share it without depending on each other.

## 0.3.2

- feat: hot reload on the Dart VM, flutter_notes example, fixes for example resources and workspace builds
- feat: spring_boot_starter_web, WebSocket server endpoints, uploads and downloads

## 0.3.1

- The example is a small Spring Boot application written by the generator (beans, `@Value`, SpEL, events) instead of hand-written bean definitions.
- README: loggers come from `@Log` (the logging section starts with it).

## 0.3.0

- feat(spring_boot_starter_flutter): themes from properties, free reads in Spring widgets

## 0.2.3

- add spring application handling
- docs(spring_boot_starter_flutter): add an example for pub.dev

## 0.2.2

- ci: run only the tests of the packages a change affects

## 0.2.1

- `@Log(topic:, fieldName:)`: a `log` getter generated for the class, like Lombok's `@Slf4j` (needs the matching generator)

## 0.2.0

- AOP: `MethodSignature.mergedAnnotations`: the annotations of the member and of every declaration it overrides or implements (superclasses, mixins, interfaces), most specific first, like Spring's `AnnotatedElementUtils` find semantics (`annotations` stays what `@annotation(...)` matches); method validation reads `@Validated` groups on a method from it, so those on an overridden superclass method apply (needs the matching `spring_core_dart_generator`)
- resources: `UrlResource.existsAsync()` sends a `HEAD` request (a `GET` when the server rejects `HEAD`), like Spring's `exists()`; config data (`spring.config.import=http://…`, its `-<profile>` variants, `optional:`) and `@PropertySource(ignoreResourceNotFound: true)` use it, so a 404 is a missing resource instead of a failed read
- `@Import` order per configuration class, like Spring's `ConfigurationClassParser` and `ConfigurationClassBeanDefinitionReader` (was per module): parsing (only parse-phase conditions count) loads a class's `@PropertySource`s and runs its `ImportSelector`s, whose modules are parsed at once (their `@PropertySource`s are visible to later parse-phase conditions) and whose classes are read before the importing class; the reader then goes class by class in parse order and decides each class once — skipped when every class importing it was skipped (Spring's `TrackedConditionEvaluator`), else by its `registerBean`-phase conditions — for the class, its `@Bean` methods and its imports alike: a kept class registers its `@Bean` methods (each one's own `registerBean`-phase conditions decided at that moment), then runs its registrars, so every later class sees their beans (a later `@ConditionalOnMissingBean` `@Bean` backs off for the beans of an earlier class's registrar); a skipped class registers nothing and runs no registrar, while its `@PropertySource`s still load; a class whose condition looks for the bean its imported class defines stays registered (one decision, cached per class key); a module selected by several classes is skipped only when all of them are, and no longer imported once registered directly; a class with `@Bean` methods or imports is a (lite) configuration class, decided in the reader like `@Configuration`, and so is any class-sourced definition (a scanned `@Component` or an `@Import`ed class) with a `registerBean`-phase condition, at its place in class order (Spring's lite configuration candidates; it was decided while parsing, so it missed earlier classes' `@Bean` and registrar beans); only a hand-written definition with neither a `source` nor a `factoryMethodName` is still decided at once; the condition evaluation report lists an outcome once per source; new `ImportDeclaration.importer` (the importing class, emitted by the matching `spring_core_dart_generator`)
- AOP: `MethodSignature.superclassAnnotations` (the annotations of each superclass and mixin of the class whose body runs for the member, nearest first) and `implementingTypeHierarchyAnnotations` (that class's, then those), the class hierarchy Spring's `AnnotationUtils.findAnnotation` searches (needs the matching `spring_core_dart_generator`)
- events: lazy `GenericApplicationListener` / `SmartApplicationListener` beans (`@Lazy`, `spring.main.lazy-initialization`) are created by the first event and receive it (they never received events); the `applicationListeners` doc says which listeners it lists
- logging: `SpringLog.hold()` / `SpringLogHold.release()` hold back every record (any level) and emit those that pass the levels of release time, like Boot's `DeferredLog`
- AOP: an `Advisor` registered with `registerSingleton` (e.g. by a `BeanFactoryPostProcessor`) is applied; it is found by instance, like Spring's `getBeanNamesForType(Advisor.class)` (was never applied)
- AOP: a call through a `@Lazy` reference to a bean that is a subclass proxy is advised also while the bean's own code runs (`@Lazy` self-injection, as in Spring); it was skipped like a `this.` call
- AOP: an unbound `this(Type)` matches the interfaces `@DeclareParents` adds to the proxy (new `introducedTypes:` on `pointcutMatchesBean`, `ExpressionPointcut.matchesBean` / `bind` and `ComposablePointcut.matchesBean`; `ProxyInvoker.introducedTypes`)
- AOP: an `execution(...)` return type pattern may have type arguments with spaces (`Map<String, int>`) and be a negated group (`!(String || int)`); both were rejected
- breaking: SpEL safe navigation follows Spring 7's `CompoundExpression`: a `?.` step on `null` gives `null` and the chain goes on, so `a?.b.c` with a `null` `a` fails with EL1007E on `.c` (was `null`); write `a?.b?.c`
- SpEL: inline lists and maps of literals are unmodifiable, like Spring's (`{1, 2}.add(3)` throws; `{1, 1 + 1}` is still a new mutable list)
- SpEL: the AST's `toString()` is Spring's `toStringAST` (`(a > b)`, `a?.b`, `a[0]`, `-x`, `!a`, `(a ? b : c)`, `(a ?: b)`; was `(a gt b)`, `a.b`, `a.[0]`, `minus(x)`)
- SpEL: a negative index reports the size (`EL1025E: The collection has '2' elements, index '-1' is invalid`, was `'?'`; EL1026E for strings)
- SpEL on the web: real literals keep their kind in `instanceof` (`2.0 instanceof T(Integer)` and `2 instanceof T(Double)` are false), and `T(String).valueOf` / `format` / `join`, `'...'.formatted(...)` and `{2.0}.toString()` print them like Java (`2.0`, `[2.0]`)
- JSON: an enum with an int `@JsonValue` is read by value (`20` or `"20"`), never by index, and an unmatched number fails (Jackson's `isFromIntValue`); other enums also accept an index as a string (`"1"`)
- JSON: a map key of a class with `@JsonValue` is written as that value (was `Instance of ...`)
- JSON: a negative `Duration` is written like Java's `Duration.toString` (`PT-1M-30S`, `PT-0.5S`; was `-PT1M30S`)
- JSON: a read-only (`access: readOnly`) property that a constructor requires is reported as such (was "missing property" although present)
- breaking: `JsonNode` follows Jackson 3: `NullNode` and `MissingNode` are not equal; `intValue()` throws for a fraction, NaN or infinity; `asString()`, `asInt()`, `asDouble()` and `asBoolean()` without a default throw a `JsonNodeException` for what cannot be converted (`"abc"` or `"1.5"` for `asInt()`, objects and arrays), with a default return it (the parameters are nullable now); `asString()` of `null` and a missing node is `''` (was `'null'`)
- beans: a `BeanWrapper` write past the end of a list fills the gap with `null`, like Spring (`tags[1]` into an empty `List<String?>` gives `[null, t]`), also without `autoGrowNestedPaths`; a list that cannot hold `null` gets, with `autoGrowNestedPaths` (on in `DataBinder`), the element type's empty value (`tags[2]` into a `List<String>` gives `['', '', z]`, `''` being Spring's `new String()`; new introspected objects, lists, sets, maps), else fails with Spring's "List does not support filling up gaps with null elements" (`List<int>`), which `DataBinder` no longer reports as a `typeMismatch` of the bound value; auto-growing a nested path through a `String` creates `''`
- validation: `DataBinder.construct` keeps list elements at their index (`tags[1]` alone gives `[null, t]`; was `[t]`); for non-nullable elements a gap is a `typeMismatch` error (`tags[0]`)
- validation: `DataBinder.construct` pads a list only below `autoGrowCollectionLimit` (256), like Spring's `createList`: a higher index (`notes[50000000]`) throws an `InvalidPropertyException` before anything is allocated (it allocated a list up to that index)
- config data: `spring.config.activate.on-cloud-platform` documents are active only on that platform (they were always active); new `CloudPlatform` (Boot's: Kubernetes from `KUBERNETES_SERVICE_HOST` / `_PORT` or any `*_SERVICE_HOST` + `*_SERVICE_PORT`, Heroku `DYNO`, Cloud Foundry `VCAP_APPLICATION` / `VCAP_SERVICES`, SAP, Nomad, Azure App Service, Amazon ECS), `spring.main.cloud-platform` enforces one or `none`
- conversion: a single value converts to a one-element `List` / `Set` (`ObjectToCollectionConverter`); `Map` → `Map<K, V>` (new `ConverterRegistry.addMapConverters<K, V>()`, defaults for `Map<String, V>`); `String` ↔ `Encoding`; `BigInt` → `int` (failing on overflow) / `double`, `num` → `BigInt`; an enum converts to its name (`red`, was `Color.red`), also in `${...}` placeholders; `addEnum` adds the `List<E>` / `Set<E>` converters
- resources: `http:` / `https:` locations are a new `UrlResource` (read asynchronously; was a missing resource); embedded classpath resources have a `filename` and `createRelative`
- `@PropertySource` locations with a pattern (`file:conf/*.properties`, `classpath*:`) load every match, none being fine (Spring 6.1)
- YAML integers beyond `int` are `BigInt` (were doubles)
- events: `EventListenerMethod(resultType:)` / `EventResultType<R>`: listener results are published as their declared type, so `PayloadApplicationEvent<R>` listeners get them (needs the matching `spring_core_dart_generator`)
- `ConfigurableApplicationContext.applicationListeners` (Spring's `getApplicationListeners`); `ConfigurableBeanFactory.registerAlias`
- `ReloadableResourceBundleMessageSource.defaultEncoding`
- `DynamicType.forVoid()` / `DynamicType.isVoid`: a `void` type argument (`ResponseEntity<void>`), so a handler can ignore the value.
- AOP: a generated subclass proxy no longer advises the calls the bean makes on itself (Spring: `[outer]`, was `[outer, inner]`): while one of its advised members runs (zone-aware for `Future` / `FutureOr` members), calls on the bean go straight to its code; `AopContext.currentProxy()` advises the one call made right after it
- AOP: `@DeclareParents` on subclass proxies (`AopProxyFactory.subclass(introductions:)`, `ProxyInvoker.notIntroduced`; needs the matching `spring_core_dart_generator`)
- AOP: `execution(...)` return and parameter type patterns: qualified names (`java.lang.String`), `Object+` (and `num+`, `Iterable+`, `Pattern+`), `!Type`, parenthesized `&&` / `||` (`(String || int)`), type arguments with spaces; `String||int` without parentheses and `Type+` of other types are errors with the reason
- AOP: new `AnnotationPointcut` marker for pointcuts that match by annotation (`AnnotationMatchingPointcut` and `MethodValidationPostProcessor.pointcut` are ones); the build keeps proxy pruning on for starters whose advisor beans use one
- SpEL on the web: integral doubles stay real through selection, projection, `#this`, `@Introspected` properties declared `double`, map entries SpEL built and `new Double(2)`; `2.0.toString()` is `'2.0'`; integer literals beyond 64 bits (`99999999999999999999`) fail with EL1035E there too
- SpEL: `{2.0} == {2}` is `false` like Java's `List.equals` (also maps and sets); `T(Objects)` (`isNull`, `requireNonNull`, `hash`, ...), `T(System)` (`currentTimeMillis`, `nanoTime`, `getenv`; `getProperty` gives its default), `new StringBuilder()` / `StringBuffer` (Dart's `StringBuffer` with Java's methods); a failed element write names the element type (`String` to `int`, was `List<int>`); new `ExpressionState.activeContextObjectIsReal` / `scopeRootIsReal` and `real:` on `pushActive` / `pushScope` / `withThis`
- SpEL: `StandardEvaluationContext` and `SimpleEvaluationContext` read the properties (and, `withInstanceMethods()`, the methods) of `@Introspected` classes of `BeanIntrospector.shared` by default
- JSON: enums without an `EnumType` at hand (`readValue<Color>`, `readList`, `readMap`, top-level values, `Object?` properties, map values and keys) use the one registered for the enum, so `@JsonValue` applies; introspections register the enums they use (new `BeanIntrospector.registerEnum`, `enumTypeFor`, `enumTypeOf`); an unknown enum is a clear error
- JSON: an unknown type id falls back to `@JsonTypeInfo(defaultImpl:)` like Jackson; `@JsonValue` on class properties, getters and methods (the object is written as that value, read back through a one-parameter constructor); `@JsonProperty` on enum constants; `JsonProperty(name, access: JsonPropertyAccess.readOnly / writeOnly, required: true)` (an empty name keeps the default one); reading a bounded generic class with type arguments is a clear error
- JSON: `DeserializationFeature.failOnNullForPrimitives` (`ObjectMapper(failOnNullForPrimitives:)`, on like Jackson 3): off reads a JSON `null` or missing constructor value for a non-nullable `int`, `double`, `num` or `bool` as `0` / `false`; `JsonNode.hashCode` no longer depends on the key order
- validation: `{jakarta.validation.constraints.X.message}` resolves to Hibernate's default messages without a message source; `\{`, `\}`, `\$` and `\\` are literal characters in messages (also `Constraint.interpolate`)
- `@Lookup([beanName])` (lookup method injection): every call of the method returns a bean of the container, by return type (`findBean` for a nullable type) or by name; an abstract `@Component` class with `@Lookup` methods is a bean; methods with parameters are not supported (needs the matching `spring_core_dart_generator`)
- beans: `create` may return `null` (a `@Bean` method declared `T?`): the bean is a `NullBean`, like Spring's: `getBeanByName` returns it, `getBean<T>()` and required injection points fail with `NoSuchBeanDefinitionException`, `findBean<T>()` and optional points get `null`, collections, `getBeansOfType` and providers leave it out, and it is neither post-processed, initialized nor destroyed; `NullBean.orNull` for inter-bean calls

- AOP: `within(Type)` / `@within(A)` match the class whose body runs (an inherited method is within its superclass, AspectJ's lexical scope); `@target` keeps the bean class; new `MethodSignature.implementingTypes`, `implementingTypeAnnotations`, `implementingTypeAnnotationTypes` (needs the matching `spring_core_dart_generator`)
- AOP: `args(Type)` tests the runtime argument (`ExpressionPointcut(typeTests:)`, `AspectMetadata.typeTests`); `@args(Annotation)` / `@args(name)` (`argumentAnnotations:`); `this(t)` / `target(t)` bound to `Object` (or a type only the proxy has) are decided by the parameter's type check per call instead of never matching
- AOP: `execution(public|protected|private ...)` (`protected`: `@protected` members, `MethodSignature.isProtected`); a `throws` clause is rejected with the reason (Dart declares no exceptions)
- AOP: `@Aspect('perthis(...)')` / `'pertarget(...)'` (`AspectMetadata.perClause`): one prototype aspect instance per proxy / target; a singleton per-instance aspect and `percflow` / `pertypewithin` fail with `AopConfigException`, as in Spring
- AOP: `@DeclareParents(value, defaultImpl:)` introductions: `Introduction`, `AopProxyFactory(introductions:)`, `ProxyInvoker.introduction(index)`; a registered declaring aspect proxies matching beans
- AOP: `ComposablePointcut` (`union` / `intersection`), `pointcutMatchesBean`; `ProxyFactory` / `AspectJProxyFactory` (`forBean`, `addAdvice`, `addAdvisor`, `addAspect`, `getProxy`)
- breaking: `Advised` has `addAdvisor`, `removeAdvisor`, `addAdvice`, `removeAdvice` (also on `ProxyInvoker`, whose `advisors` is a live view; `ProxyInvoker.notAdvised` for unadvised subclass proxies); `Aspect` takes an optional per-clause; `AspectAdviceInterceptor.aspect` is replaced by `aspectFor(invocation)` (new `AspectAdviceInterceptor.forInvocation`). Generated proxies need the matching `spring_core_dart_generator`
- breaking: JSON timestamps follow Jackson 3: `writeDatesAsTimestamps` writes epoch seconds with the fraction (`1700000000.123456`; milliseconds with `writeDateTimestampsAsNanoseconds: false`), integer timestamps read as seconds (`readDateTimestampsAsNanoseconds`), decimals always as seconds; durations have their own `writeDurationsAsTimestamps` (seconds)
- JSON reading: out-of-range integers fail (`readValue<int>('1e20')`) instead of saturating; a fraction into an `int` truncates (`acceptFloatAsInt`, Jackson's `ACCEPT_FLOAT_AS_INT`); `""` is `null` for nullable scalars; date strings are parsed strictly and read in the mapper's time zone (UTC) when they have no offset; enum map keys use `@JsonValue`; enums also read by index; on the web infinities are written as strings
- JSON: generic `@Introspected` classes (`GenericType<Page<Book>>`), `@JsonTypeInfo` / `@JsonSubTypes` / `@JsonTypeName`, `@JsonAlias`, `@JsonFormat`, `@JsonAnyGetter` / `@JsonAnySetter`, `@JsonUnwrapped`, `@JsonNaming`, `@JsonView` (`writerWithView` / `readerWithView`), `JsonInclusion.nonAbsent` / `nonDefault`, the `JsonNode` tree model (`readTree`), `JsonMapper.builder()` / `rebuild()` with Jackson's feature enums
- container (Spring 7): a destroyed `ApplicationListener` bean leaves the multicaster (new `removeApplicationListeners(predicate)`); jakarta `@Priority` (`package:spring_core_dart/jakarta.dart`) in candidate selection (after primary, lowest value wins, a tie is a `NoUniqueBeanDefinitionException`) and ordering (after `Ordered` / `@Order`); `SmartFactoryBean.supportsType` / `getObjectForType`; `ScopeNotActiveException` (an inactive scope is missing for `getIfAvailable` / `getIfUnique` / `ifAvailable`); the default `lifecycleProcessor` singleton; `ApplicationContextException` when a lifecycle bean fails to start (was the bean's error); a dangling alias blocking a definition is a `BeanDefinitionStoreException`; `DeferredImportSelector` (after every module, by order); `ConfigurationCondition` / `ConfigurationPhase` (register-bean conditions of `@Bean` / `@Configuration` definitions are decided once everything is loaded)
- validation: `DataBinder.allowedFields = []` allows every field (Spring: empty means all); invalid constraint attributes (`Size(min: -1)`, min > max, negative `Digits`, a malformed `DecimalMin` / `DecimalMax` value or regex) throw `ConstraintDeclarationException` (new `Constraint.checkParameters()`); a built-in constraint on a value type it cannot check throws `UnexpectedTypeException` (new `Constraint.supports(value)`)
- validation: `@Valid` on a `Set` reports `lucky[].city`; `@GroupSequence` on a class redefines its default group and `BeanValidator(groupSequences:)` declares sequence groups (validation stops at the first group with a violation; `GroupDefinitionException` for invalid sequences); `@ConvertGroup`; container element constraints `@Each([...])` (iterable elements, map values) and `@EachKey([...])` with Hibernate's paths (`names[1].<list element>`); `${validatedValue}` in messages
- events: `@EventListener` methods are registered once the eager singletons exist, before the `SmartInitializingSingleton` callbacks (Spring's `EventListenerMethodProcessor`), so an event published from a `@PostConstruct` while a listener bean is being created no longer fails the refresh with `BeanCurrentlyInCreationException`; like Spring, such startup events do not reach `@EventListener` methods (`ApplicationListener` beans still get them)
- beans: `SmartInitializingSingleton` callbacks run in bean definition order (was creation order); new `DefaultListableBeanFactory.addSingletonsInstantiatedCallback`
- beans: `@PostConstruct` runs at the place of Spring's `CommonAnnotationBeanPostProcessor` (new, `PriorityOrdered`, order `lowestPrecedence - 3`, registered by the context): after the `postProcessBeforeInitialization` of the `PriorityOrdered` processors before it, before the `Ordered` and plain ones; `afterPropertiesSet` and init methods still run after all of them
- beans: `InstantiationAwareBeanPostProcessor` (`postProcessBeforeInstantiation` short-circuit, `postProcessAfterInstantiation`, `postProcessProperties`), `SmartInstantiationAwareBeanPostProcessor.predictBeanType` (answers `getType`) and `MergedBeanDefinitionPostProcessor` (`postProcessMergedBeanDefinition` once per definition, `resetBeanDefinition` when it is replaced or removed)
- context: each `registerBean` / `BeanRegistry.registerBean` call is its own definition source, so two beans of one name are an override (or `BeanDefinitionOverrideException`) instead of the second being dropped silently
- lifecycle: a `SmartLifecycle` bean asked to start while its `stopWithCallback` callback is still pending (`restart()`, `start()` right after `stop()`) is started when the callback fires instead of ending up stopped
- breaking: `registerShutdownHook()` closes with `closeAsync()` before ending the process, so asynchronous `SmartLifecycle` stops and `@PreDestroy` callbacks finish
- SpEL: arguments of registered functions, String / List / Map built-ins, `T()` static methods and constructors are converted to the parameter types through the context's `TypeConverter` (Spring's `convertAllArguments`): `#half(3)` with a `double` parameter, `'abc'.substring('1')`, `'abc'.charAt(1.0)`, `T(Math).max('1', 2)`; new `VarargsFunction.convertArguments`
- SpEL: booleans are comparable (`true > false`, Java's `Boolean` is `Comparable`); `T(Math).rint` rounds ties to even like Java; on the web real literals in inline lists, maps and arrays (`{1.0, 2.0}[0] / 2`, `new double[]{1, 2}`) stay real when indexed
- `MessageFormat`: `{0,date}` / `{0,time}` with Java's styles (`short`, `medium` by default, `long`, `full`, US English) and `SimpleDateFormat` patterns (`{0,date,yyyy-MM-dd}`); a date without a type is Java's short date-time (`10/20/26, 9:05 AM`, was ISO); malformed elements throw even when their argument is missing or of another type (unknown types, bad number / date / choice patterns, like `applyPattern`)
- programmatic registration like Spring 7: `BeanRegistrar` / `BeanRegistry.registerBean<T>(supplier, name:, scope:, lazy:, primary:, fallback:, order:, description:, ...)` (unnamed beans are `T#0`), `ImportSelector` (returns `BeanModule`s) and `ImportBeanDefinitionRegistrar`, run while the modules load, through `@Import` (`BeanModule.registrars`, `ImportDeclaration`; needs the matching `spring_core_dart_generator`) or `context.register(...)`; `AnnotationConfigApplicationContext.registerBean<T>(...)`
- breaking: `ConfigurableApplicationContext.register` takes an `Object` (a `BeanModule`, `BeanRegistrar`, `ImportSelector` or `ImportBeanDefinitionRegistrar`; anything else is an `ArgumentError`); registering after `refresh()` fails with a `StateError` naming the context and what to do
- asynchronous events: `SimpleApplicationEventMulticaster(taskExecutor:)` calls the listeners on a `TaskExecutor` (new `TaskExecutor`, `SyncTaskExecutor`, `SimpleAsyncTaskExecutor`); `@Async([executor])` on `@EventListener` methods runs them on a `TaskExecutor` bean (switched on by having one, like `@EnableAsync`; `EventListenerMethod(async:)`)
- breaking: `EventListenerMethod.supports` checks the event type only; the new `shouldHandle` checks the condition, inside the multicaster's error handling (Spring's `ApplicationListenerMethodAdapter`), so a failing condition reaches the `errorHandler`
- lifecycle: a created singleton that is a `Lifecycle` is started and stopped even when its declared type is not (Spring matches the singleton's instance)
- post-processors are created in Spring's phases (`PriorityOrdered`, `Ordered`, rest), each after the previous one ran, re-querying the names before each phase; a bean created while the `BeanPostProcessor`s are registered is logged at info level, like Spring's `BeanPostProcessorChecker`
- `EmbeddedValueResolverAware` resolves `#{...}` SpEL after `${...}` placeholders (Spring's `EmbeddedValueResolver`)
- beans: scoped proxies like Spring's `ScopedProxyMode`: `@Scope('session', proxyMode: ScopedProxyMode.targetClass)` (or `interfaces`) and `BeanDefinition(scopedProxy:)` inject one proxy that asks the scope for the current instance on every call (no warning for singletons holding it; no graph edge, so it breaks cycles); generated by `spring_core_dart_generator` from the `@Lazy` proxy class
- new `package:spring_core_dart/jakarta.dart` (kept out of the main library: the names clash with `package:provider` and the core `Resource`): JSR-330 `Provider<T>` injection points get the lazy provider (`ObjectProvider` implements `Provider`, `get()`), and JSR-250 `@Resource` on fields and setters injects by bean name (the member name falling back to the type, or exactly `name:`), like Spring's `CommonAnnotationBeanPostProcessor`; `DependencyResolver.resource` / `optionalResource`, `Dependency.resource`
- breaking: `DependencyKind` has `resource`, `Dependency` has `fallbackToType`; `ObjectProvider` has `get()`; `DependencyResolver` has `resource()` / `optionalResource()`
- beans: a collection injection point whose only candidates are the configuration's own `@Bean` products gets them (Spring's final self-reference pass), never the configuration itself; before it got none
- beans: `FactoryBean.objectType` (Spring's `getObjectType()`, `T` by default): a `FactoryBean` given to `registerSingleton` is found by its product type (`getBean<T>()`, `getBeanNamesForType`, `isTypeMatch`, `getType`)
- `context.pause()` / `pauseAsync()` / `restart()` with `ContextPausedEvent` (a `ContextStoppedEvent`) and `ContextRestartedEvent` (a `ContextStartedEvent`) and `SmartLifecycle.isPauseable` (default `true`), like Spring 7: pause stops the running lifecycle beans except non-pauseable smart ones, restart stops the pauseable ones if running and starts the auto-startup beans again
- breaking: `LifecycleProcessor` has `onPause()`, `onPauseAsync()` and `onRestart()`; `ConfigurableApplicationContext` has `pause()`, `pauseAsync()`, `restart()` and `registerShutdownHook()`
- `context.registerShutdownHook()`: SIGINT / SIGTERM close the context and end the process with `130` / `143` (once per context, released on close, a no-op without `dart:io`), like Spring's `registerShutdownHook()`
- template hooks on `AnnotationConfigApplicationContext`, like Spring's: `postProcessBeanFactory(beanFactory)` after the modules are loaded, `onRefresh()` before the listeners and eager singletons, `onClose()` last in `close()` / `closeAsync()`
- breaking: `ApplicationEventPublisher.publishEvent` is generic (`publishEvent<T extends Object>(T event)`); a payload is wrapped in a `PayloadApplicationEvent<T>` of its static type (was `PayloadApplicationEvent<Object>`), so listeners of `PayloadApplicationEvent<T>` receive it; new `EventListenerMethod.forPayload<B, P>` matches on the payload's runtime type (used by the generator); `PayloadApplicationEvent` takes an optional `timestamp`
- events: `@EventListener` methods of a `FactoryBean` are invoked on the factory (`&name`), not on its product
- breaking: `ConditionContext` has `definition`, the `BeanDefinition` whose conditions are evaluated (Spring's `AnnotatedTypeMetadata`; `null` for `@PropertySource` conditions)
- breaking: a child context's `messageSource` falls back to the parent's message source instead of the parent context (Spring's `getInternalParentMessageSource`); a `conversionService` bean of an ancestor context is used for `@Value` conversion when the child has none
- AOP: a pointcut syntax error (`FormatException`) carries the character position (`offset`) of the designator or token at fault
- `@Autowired(required: false)` on constructors: several such constructors are candidates and the one with the most parameters whose beans exist is used, like Spring (needs the matching `spring_core_dart_generator`)
- config data: placeholders in a file's `spring.config.import` and on-profile guard resolve against the command line and environment before the file's own values (Boot's contributor order); an unresolvable placeholder in an `optional:` import skips it instead of failing
- config data: lists bind like Boot's binder: indexed keys from every source (`SPRING_PROFILES_INCLUDE_0_`), and the highest source with a list wins whole (`--spring.profiles.active[0]=x` replaces a file's list instead of merging item by item)
- config data: a non-optional wildcard location (`file:./config/*/`) without subdirectories fails with `ConfigDataLocationNotFoundException` (`contains no subdirectories`), like Boot; the exception has an optional `reason`
- `RandomValuePropertySource` (`${random.int}`, `random.int(10)`, `random.int[5,10]`, `random.long`, `random.uuid`, `random.value`), like Boot's
- breaking: `PropertySourceLoader` is an abstract class with an `encoding` (UTF-8 by default): implement it with `extends`; `PropertiesPropertySourceLoader(encoding: latin1)` reads ISO-8859-1 config files
- breaking: `PropertySourceFactory.createPropertySource` takes an `EncodedResource` (new, like Spring's) instead of a `Resource`; `@PropertySource(encoding: 'ISO-8859-1')` / `PropertySourceDeclaration.encoding` / `processPropertySource(encoding:)`; `PropertiesLoaderUtils` and `ResourcePropertySource` take an `encoding`
- async `@PropertySource`: `refreshAsync()` reads async-only resources (Flutter assets behind a `ProtocolResolver`) first through the new `PropertySourceProcessor.preload`; a synchronous refresh names the problem instead of failing in the factory
- resources: `package:` URIs resolve to the package's files (VM with a package config); `file:` URLs are percent-decoded (`FileSystemResource.fromFileUrl`); `FileSystemResource` of a directory exists but is not readable (`isDirectory`), like Spring's
- breaking: `PathMatchingResourcePatternResolver` follows Spring for classpath patterns: `classpath*:` (new) searches every classpath root and resolves non-patterns in each, `classpath:` patterns search only the first root with the base directory (was: every root); matching directories are returned and the walk skips directories the pattern cannot match; `ClasspathResources.resolveEmbedded`
- `AntPathMatcher.extractUriTemplateVariables` no longer fails on paths where a `**` search backtracks (a failed attempt left its variables behind)
- placeholders follow Spring 6.2's parser: `${a:b}` is first looked up as the key `a:b`; an unclosed `${` is text and later placeholders still resolve (`${a ${b}`)
- SpEL: Java's int/double semantics also on the web: real values are tracked through literals, operators, `?:`, ternaries, assignments and `T(Math)` / `T(Double)` functions (`7.0 / 2` is `3.5`, `'x' + 7.0` is `x7.0`)
- breaking: SpEL `^` on integers follows Spring 7's `OpPower` (a long above `Integer.MAX_VALUE`, else an `int` cast that saturates at `Integer.MIN_VALUE`: `(-2) ^ 33` is `-2147483648`); `==` on numbers uses Java's double semantics (`NaN != NaN`, `0.0 == -0.0`); integer `/ 0` and `% 0` throw `UnsupportedError('/ by zero')` on the VM and the web
- breaking: SpEL selection `.?[...]` on a list or set returns a list with the source's element type (`List<int>` from a `List<int>`), not `List<Object?>`
- SpEL: `T(Character)` / `char` (`new char[2]`), `new Integer(5)` / `Long` / `Double` / `Boolean`, `T(String).format` and `'...'.formatted(...)` (Java's format syntax), `getBytes()`, `chars()`, `List.removeAll` / `retainAll` / `sort(null)`
- config data: profile groups expand depth-first like Boot's `Profiles` (a listed member moves right after its group); `spring.config.on-not-found=ignore`; extension hints (`file:./conf[.yml]`); `configtree:` imports (`ConfigDataEnvironment.configTreePrefix`); a location without a known extension (such as a directory without a trailing `/`) fails with Boot's message
- breaking: `ConfigurationPropertyName` rejects `a..b` and `a.[0]` (empty elements), like Boot
- `@PropertySource` files are added above `defaultProperties`, which stays the last source (Boot's `PropertySourceOrderingBeanFactoryPostProcessor`)
- `ReloadableResourceBundleMessageSource.cacheMillis` (Spring's `setCacheMillis`); `cacheSeconds` is stored in it
- conditions: `ConditionEvaluation` / `ConditionEvaluationRecorder`; `AnnotationConfigApplicationContext.conditionEvaluations` lists every condition outcome of the last refresh (for Boot's condition evaluation report)
- breaking: `ConversionService.canConvertType<S>(Type)` (Spring's `canConvert(Class, Class)`); `num` → `int` truncates like Spring's `NumberUtils` (`1.9` is `1`; NaN and infinity fail), so SpEL `list[1.5]` is `list[1]`
- `DataSize` / `DataUnit` (Spring's, `10MB`, `512KB`) with conversions from strings and ints; `ChronoUnit` and `DurationStyle.parse(unit:)` for numbers without a unit

## 0.1.7

- `@ComponentScan(includeFilters:, excludeFilters:, useDefaultFilters:, lazyInit:)` with `Filter` / `FilterType` (`annotation`, `assignableType`, `regex`), like Spring's `@ComponentScan.Filter`; read by the generator at build time (needs the matching `spring_core_dart_generator`)
- AOP: `ExpressionPointcut` rejects a binding the expression never uses (an advice parameter the pointcut does not bind), like AspectJ's "formal unbound in pointcut", instead of passing `null` to the advice
- `refreshAsync()` / `closeAsync()` on the context (and `ApplicationContext.runAsync`): `@PostConstruct`, `afterPropertiesSet`, init methods, `@PreDestroy`, `DisposableBean.destroy` and destroy methods may return a `Future`, awaited there (each bean's callbacks in order, the bean injectable meanwhile; `refresh()` fails for an asynchronous init callback, `close()` logs an asynchronous destroy callback and goes on); `closeAsync()` waits for `SmartLifecycle.stopWithCallback` per phase, at most `DefaultLifecycleProcessor.timeoutPerShutdownPhase` (10 s) / `timeoutsForShutdownPhases`, logging the beans still running, like Spring
- breaking: `InitializingBean.afterPropertiesSet` and `DisposableBean.destroy` return `FutureOr<void>` (a `void` override still compiles); `BeanDefinition` init/destroy callbacks are `FutureOr<void> Function(T)`; `LifecycleProcessor` has `onCloseAsync()`; `ConfigurableListableBeanFactory` has `preInstantiateSingletonsAsync()` / `destroySingletonsAsync()`
- lifecycle: a bean's dependencies start before it and its dependents stop before it, whatever the phase (Spring's `doStart` / `doStop`); a plain `Lifecycle` dependency of an auto-startup bean starts at refresh; a failed refresh stops the beans started so far
- events: `GenericApplicationListener` beans (also behind another declared type) and listener objects given to `registerSingleton` receive events (Spring's `ApplicationListenerDetector`; a non-singleton one is warned about), each registered once; new `SmartApplicationListener` mixin; a `Future`-returning `@EventListener` publishes its value when it completes and routes an error to the multicaster's error handler (else logs it)
- breaking: early events are replayed when the listeners are registered (after the bean factory post-processors), like Spring's `registerListeners`, and events published while the singletons are created reach the listeners right away (a listener bean may be created early for it); they arrived after all eager singletons before
- breaking: `validateBeanGraph()` (so `refresh()`) reports a missing or ambiguous dependency as an `UnsatisfiedDependencyException` naming the bean and the injection point, with the `NoSuchBeanDefinitionException` / `NoUniqueBeanDefinitionException` as its `cause`, like a failure while the bean is created; missing `dependsOn` beans and cycles are reported as before
- beans: an injection point that fails while its bean is created (no bean, several candidates, a dependency that fails to create) is an `UnsatisfiedDependencyException` with the bean, the point (`Greeter 'greeter'`, `collection of Greeter('x')`) and the lookup error or the nested bean's failure as `cause`
- beans: aliases from `registerAlias` match `@Qualifier` and parameter names; `autowireCandidate: false` beans are excluded from qualified injection too but still found by `getBean` (by name, or as the only bean of their type)
- beans: `Set` and `Map` injection keep registration order (only lists are sorted); an `@Order` on a `@Bean` method beats the bean's `Ordered.order`, an `@Order` on its class does not
- config data: `spring.config.import` from the command line / `SPRING_CONFIG_IMPORT` (above every location); directory imports (`file:./config/` loads `application*` files); imported files get their `-{profile}` variants; new `ConfigDataLocationNotFoundException`
- breaking: a non-optional directory location that does not exist (`spring.config.location`, `spring.config.import`) fails like Boot's `ConfigDataLocationNotFoundException`; an existing directory without config files is fine
- breaking: profiles follow Boot's `Profiles` rules: programmatic active profiles are kept and merged with a file's `spring.profiles.active` (they replaced it before); `spring.profiles.include` is collected from the highest-precedence source first; `spring.profiles.default` from config files, the command line or the environment selects the profile-specific files (groups expanded) and is set on the environment; `ConfigDataEnvironment(additionalProfiles:)` adds profiles first
- config data: a `defaultProperties` source (`ConfigDataEnvironment.defaultPropertiesSourceName`) stays below the config files, as in Boot
- `@Value` to `Resource` goes through the context's resource loader (protocol resolvers, asset loaders), like Spring's `ResourceEditor`: `DefaultListableBeanFactory.resourceLoader`, set by the context
- SpEL limits like Spring 7: `SpelParserConfiguration.builder()` with `maximumExpressionLength` (10 000), `maximumNestingDepth` (1000), `maximumOperations` (10 000 per evaluation, `SpelMessage.maxOperationsExceeded`, default from `-Dspring.expression.maxOperations`), `autoGrowNullReferences` / `autoGrowCollections` / `maximumAutoGrowSize`; `'x' * n` over 256 characters, string `+` over 100 000 characters and `matches` patterns over 1000 characters or with nested quantifiers (`(a+)+`, `SpelMessage.flawedPattern`) are errors
- SpEL in `@Value`: `systemEnvironment`, `systemProperties` (the `--key=value` command-line arguments of the `environment` bean, as Dart has no system properties), `environment['a.b']`, `environment.getProperty('a.b', 'default')` and the other `Environment` methods; the factory's `ConversionService` converts (looked up at each conversion through `StandardTypeConverter.lazy`, Spring's supplier constructor), parsed expressions are cached per resolver, `-Dspring.context.expression.maxLength` sets the `@Value` length limit
- breaking: SpEL exceptions follow Spring: `ExpressionException` → `ParseException` / `EvaluationException` → `SpelParseException` / `SpelEvaluationException` with `messageCode`, `simpleMessage` (`EL1070E: ...`), `position` and the expression (`message` is `Expression [1 + * 2] @4: EL1070E: ...`); accessors and resolvers report failures with `AccessException`; an exception thrown by a user method or constructor propagates unwrapped; safe navigation is Spring 6.2's (a `null` before a `?.` step ends the whole chain, also for `?.[i]`, `?.?[]`, `?.![]`, `?.^[]`, `?.$[]`)
- breaking: `@Configuration({name, proxyBeanMethods = true})` (the name is a named argument now): full mode by default, the generated subclass makes inter-bean `@Bean` method calls return the container's beans; `proxyBeanMethods: false` keeps the methods as written (needs the matching `spring_core_dart_generator`)
- config data: YAML out of the box (`YamlPropertySourceLoader` on `package:yaml`, flattened like Boot: `a.b`, `a.hosts[0]`, `a.servers[0].name`, `~` / empty as `''`); `application.yml` / `.yaml`, profile variants, `---` documents and YAML lists for `spring.config.import`, `spring.profiles.include` / `active` / `group.*` and `on-profile`; invalid files fail with a `ConfigDataLoadException`
- breaking: config locations come in Boot's groups (`,` separates groups, `;` joins locations into one); `defaultSearchLocations` is `optional:classpath:/;optional:classpath:/config/` and `optional:file:./;optional:file:./config/;optional:file:./config/*/`, so external non-profile files beat packaged profile files; `ConfigDataEnvironment(defaultLocations:)` entries are groups
- breaking: in one location `.properties` beats `.yml` / `.yaml` (an earlier loader's files win, like Boot's; they lost before)
- config data: `*/` wildcard locations (`file:./config/*/`, `file:./etc/*/app.properties`): each subdirectory in alphabetical order, `..x` ones skipped; classpath wildcards are rejected
- relaxed names like Boot's attached `ConfigurationPropertySources` (attached by `ConfigDataEnvironment`): `getProperty('app.read-timeout')`, `${app.read-timeout}` and `@Value` find `app.readTimeout`, `app.read_timeout`, `APP_READTIMEOUT`, `APP_HOSTS_0_`; precedence decides, not the form. New `ConfigurationPropertyName`; breaking: the environment's first property source is now `configurationProperties`
- AOP: `Type+` subtype patterns in `within` / `execution`, `@target`, `this`, `args(...)`; `bean()` also matches aliases and qualifier values
- AOP: named pointcuts resolved per aspect (`orders()` in its own aspect, `AuditAspect.orders()` for another's)
- AOP: aspects ordered by `Ordered` as well as `@Order`; plain `Advisor` beans; aspects and advisors of parent contexts apply
- AOP: `AopContext.currentProxy()`; the auto proxy creator runs first among ordered post-processors (later post-processors see the proxy)
- AOP: `JoinPoint.args` is a copy, `proceed(args)` checks the argument count; async non-around advice is awaited on `Future` methods and rejected on synchronous ones
- AOP runtime: advice binding (`@annotation(timed)`, `args(id, ..)`, `@AfterReturning(returning:)`, `@AfterThrowing(throwing:)`) and subclass proxies (`AopProxyFactory.subclass`); the generator does not emit them yet
- breaking: `@PastDate`, `@PastOrPresentDate`, `@FutureOrPresentDate` are renamed to Jakarta's `@Past`, `@PastOrPresent`, `@FutureOrPresent` (`@FutureDate` stays: `@Future` clashes with Dart's `Future`)
- validation: `DecimalMin` / `DecimalMax`, `BigInt` and numeric strings in number constraints, `@Digits` like `BigDecimal`, Hibernate's `@Email`, `@NotBlank` trimming like Java, `@Pattern` flags, date-only values and an injectable clock (`ClockProvider`)
- validation: method validation (`@Validated`, `MethodValidationPostProcessor`, `ConstraintViolationException`); class-level violations on a property; `{key}` messages from a `MessageSource`; shared `@Valid` objects validated on every path
- binding: no constraint error on top of a binding failure; `DataBinder.construct` (constructor binding); collection auto-grow and element/key conversion in `BeanWrapper`; full `DefaultMessageCodesResolver` codes and Spring's error arguments
- messages: the parent `MessageSource` gets resolved arguments; locales with a script (`zh_Hant_TW`); basename-by-basename lookup; `MessageFormat` details (quotes, lone `}`, negative subpatterns, HALF_EVEN, locale symbols)
- beans: failed destroy callbacks are logged by `spring_core_dart.beans.factory.support.DisposableBeanAdapter` (Spring's logger name)
- breaking: `DefaultLifecycleProcessor` takes a `ConfigurableListableBeanFactory` and, like Spring, does not create lazy plain `Lifecycle` beans (only created singletons and `SmartLifecycle` beans are started and stopped)
- breaking: `SmartLifecycle` is an `abstract mixin class` with Spring's defaults (`isAutoStartup` `true`, `phase` `SmartLifecycle.defaultPhase`) and `stopWithCallback(callback)` (Spring's `stop(Runnable)`), which the lifecycle processor calls; classes that `implements SmartLifecycle` must add `stopWithCallback` or use `with SmartLifecycle`
- breaking: `isActive` is `true` from the start of `refresh()` until `close()` finishes; `close()` from a `ContextRefreshedEvent` listener closes the context
- breaking: `@EventListener` methods and `addListener` / `ApplicationListener` typed `Object` (or another non-`ApplicationEvent` type) receive the payload of a `PayloadApplicationEvent`, not the wrapper; an `ApplicationListener` bean that is `Ordered` is ordered by its order
- breaking: `publishEvent` before `refresh()` or after a failed refresh no longer throws: the event is only forwarded to the parent (Spring 7)
- breaking: the default context id is unique (`AnnotationConfigApplicationContext@1b2c3d`, like Spring's `ObjectUtils.identityToString`) instead of `application`; an explicit `id` is kept
- breaking: `PropertiesMessageSource` is renamed `ReloadableResourceBundleMessageSource`; `cacheMessages` is replaced by Spring's `cacheSeconds` (`-1` forever, `0` checks on every lookup, `n` at most every n seconds; changed files are re-read) and it gets `fallbackToSystemLocale` (default `true`: without a `defaultLocale`, `Locales.systemLocale` is tried)
- breaking: `AbstractMessageSource.fallbackToDefaultLocale` is removed (an empty `defaultLocale` means no fallback); subclasses can override `fallbackLocale`
- messages: `MessageSourceAccessor`; `Locales.systemLocale` (the platform locale, settable like `Locale.setDefault`)
- config data: profile names are validated like Boot 3.5+ (letters, digits, `-_.+@`, starting and ending with a letter or digit; `spring.profiles.validate=false` turns it off); the legacy `spring.profiles` key is rejected (`InvalidConfigDataPropertyException`); an empty `spring.config.activate.on-profile` is no guard; locations without a prefix are files (Boot's `LocationResourceLoader`)
- `SimpleCommandLinePropertySource`: a lone `--` ends the options (later arguments are non-option arguments) instead of throwing
- breaking: `containsProperty` on an environment / `PropertySourcesPropertyResolver` is `true` for a key with a `null` or empty value, like Spring
- breaking: converting a list or set to `String` gives `a,b` (Spring's `CollectionToStringConverter`) and a `Duration` gives ISO-8601 `PT1H30M` (Boot's `DurationToStringConverter`; `DurationStyle.formatIso`); ISO durations accept negative parts (`P-1D`)
- enums convert leniently like Boot (`my-value`, `MY_VALUE` and `myValue` all bind to `myValue`) in `addEnum` and constructor binding
- `MethodValidationPostProcessor` takes exclude filters on the class annotations (Boot's `MethodValidationExcludeFilter`)
- breaking: plain resource locations (`app.properties`, `/x.txt`) are classpath resources (`lib/resources/`), like Spring's `getResourceByPath`, in `DefaultResourceLoader`, `PathMatchingResourcePatternResolver` (which now expands classpath patterns) and contexts; use `file:` for the file system
- breaking: SpEL `SimpleEvaluationContext` rejects variable assignment in expressions (`#v = 5`, `#v++`) with `SpelMessage.variableAssignmentNotSupported` ("Assignment to variable '#v' is not supported"), through the new `EvaluationContext.assignVariable` (custom `EvaluationContext` implementations must add it); `setVariable` from Dart still works
- breaking: SpEL selection criteria must be booleans (`SpelMessage.resultOfSelectionCriteriaIsNotBoolean`, no conversion), and first/last selection on a map with no match is `null` instead of `{}`
- SpEL: enums of the same type compare by index (Java ordinal); `+` with a String converts the other operand with the context's `TypeConverter` (`'a' + {1,2}` is `a1,2`)
- breaking: JSON: local `DateTime`s are written with their offset (`2026-01-01T12:00:00.000+02:00`, like Jackson's `OffsetDateTime`) instead of none; `ObjectMapper(timeZone:)` (`UTC` or a fixed offset) writes dates in that offset
- breaking: JSON naming strategies translate like Jackson: `snakeCase` / `upperSnakeCase` keep acronyms together (`myURLValue` → `my_urlvalue`), `upperCamelCase` only capitalizes the first letter (`MyURLValue`), `lowerCase` lowercases the name as it is
- JSON: `NaN` and infinities are written as `"NaN"`, `"Infinity"`, `"-Infinity"` (Jackson's default) instead of throwing; `readValue<Map<String, dynamic>>` / `readValue<List<dynamic>>` without a type return the decoded JSON
- breaking: `ObjectMapper` writes the properties of an object sorted by JSON name, the constructor parameters first (Jackson 3's / Spring Boot 4's `SORT_PROPERTIES_ALPHABETICALLY` and `SORT_CREATOR_PROPERTIES_FIRST`), not in declaration order; `ObjectMapper(sortPropertiesAlphabetically: false)` brings the old order back
- `@JsonPropertyOrder(['id', 'title'])` and `@JsonPropertyOrder.alphabetic()`: listed properties first (JSON or Dart names), the rest in the mapper's order

## 0.1.6

- update road map
- ci: release with a button on main, skip new packages when publishing; shorter pubspec descriptions

## 0.1.5

- add feign runner + web socket runner
- add web core + faign starter for http calling

## 0.1.4

- feat: ObjectMapper in core — JSON on generated metadata (@Introspected, @JsonProperty/@JsonIgnore/@JsonInclude/@JsonCreator/@JsonValue), spring.jackson.* in Boot

## 0.1.3

- add scheduling + cache starters
- fix extension add aop docs

## 0.1.2

- ci: release only from the release branch; fix version-dependent test; Node 24 actions
- fix tests

## 0.1.1

- `ClasspathResources.registerAll(owner:)`: a module registering again (after a hot reload) replaces its own embedded files; `BeanModule` passes its name.
- Example guide on pub.dev (`example/README.md`): every feature in short blocks with the annotations to write.

## 0.1.0

- `Advised` members are `aopTarget` and `aopAdvisors` (were `targetObject`
  and `advisors`), so domain methods named `advisors` can be proxied.
- `AopProxyFactory.unavailable` and `AopConfigException`: advice that
  matches a bean the generator could not proxy fails the startup with the
  reason instead of being skipped silently.
- `DataBinder.bind`: malformed keys (`items[`, `a..b`) are skipped like
  unknown fields (`InvalidPropertyException` when `ignoreUnknownFields` is
  off); setters that throw become `methodInvocation` field errors
  (`MethodInvocationException`), and binding continues.
- Config data: `spring.profiles.include` profiles come before the active
  ones, so `application-{active}` files override included profile files,
  as in Spring Boot.
- `@Lazy` on injection points (constructor parameters, fields, setters):
  a generated lazy proxy resolves the bean on every call, on behalf of the
  injecting bean (self-exclusion still applies). Breaks cycles and allows
  self-injection through the AOP proxy. `Dependency.lazy` is validated at
  refresh like a single dependency but is not an edge of the cycle check;
  `DependencyResolver.lazyDependency`.
- Lookups are cached per requester once the factory is frozen.
- `ClasspathResources.addDirectory`: directories searched before the
  embedded `lib/resources/` files (the test classpath).
- `SpringLog` is the logging facade of the family: per-logger levels
  inherited by dots (`setLevel`, `levelOf`), lazy messages
  (`log.debug(() => ...)`), structured `fields`, zone-scoped context
  (`SpringLog.withFields`, like MDC), `listen` for extra listeners, and
  records with `time` and `sequence`. `parseSpringLogLevel` reads property
  values.
- A bean is no longer injected into itself: `@Primary` composites and
  decorators receive the other beans of their type (Spring's
  self-reference rule).
- `@PropertySource` declarations carry the declaring class's conditions and
  are loaded only when they match.
- Config data: documents guarded by `spring.config.activate.on-profile`
  (including negated guards such as `!prod`) are evaluated only once the
  profiles are known; relative import cycles terminate.
- `close()` is exception-safe and re-entrant like Spring's `doClose`: a
  failing `ContextClosedEvent` listener or lifecycle bean is logged and the
  shutdown continues.
- Events published during `refresh()` reach the parent context once.
- Bean Validation messages are shown as written (no `MessageFormat`
  mangling of `can't` or `[A-Z]{2,3}`) unless they contain `{0}`
  placeholders; invalid `MessageFormat` patterns are returned raw.
- `DataBinder` canonicalizes property names (`roles['admin']` →
  `roles[admin]`) and matches `disallowedFields` case-insensitively, also
  against dotted map access.
- AOP: `@annotation` / `@within` match generated annotation names, so they
  work in minified and obfuscated release builds; package-qualified
  wildcards and argument binding are rejected instead of matching every or
  no bean.
- `ConditionGroup`: a configuration class's conditions are evaluated once
  for the class, its `@Bean` methods and property sources (all or nothing).
- Type index like Spring's `allBeanNamesByType` (cleared when definitions
  change) and a cache of resolved lookups once the configuration is frozen:
  `getBean<T>()` no longer scans every definition (~0.1 µs regardless of the
  number of beans).
- New `SpringLog` logger for problems the framework recovers from.
- `classpath:` resources: files of `lib/resources/` embedded by the
  generator (`BeanModule.resources`, `ClasspathResources`), read from disk
  as a fallback; config data looks in `classpath:/` and `classpath:/config/`
  first; `@Value('classpath:...') Resource` injection.


Initial release.

- IoC container: `ApplicationContext`, `DefaultListableBeanFactory`, bean
  definitions, singleton / prototype / custom scopes, lazy beans,
  `@Primary` / `@Fallback` / `@Qualifier`, collection and `ObjectProvider`
  injection, `FactoryBean`, aware and lifecycle callbacks, bean
  (factory) post-processors, `Lifecycle` / `SmartLifecycle`, parent
  contexts, bean graph validation at refresh.
- Annotations for `spring_core_dart_generator`: stereotypes,
  `@Configuration` / `@Bean`, `@Autowired`, `@Value`, `@PostConstruct` /
  `@PreDestroy`, `@Profile`, `@Conditional`, `@Import`, `@PropertySource`,
  `@EventListener`, `@Configurable`, `@Introspected`, AOP annotations.
- Environment: property sources, `${...}` placeholders, profiles and profile
  expressions, command-line arguments, `application.properties` config data
  with profile files, multi-document files and imports.
- Type conversion, resources and `AntPathMatcher`, `.properties` parser.
- Events, `MessageSource` with `MessageFormat`.
- SpEL: parser, evaluation contexts, templates, `#{...}` in `@Value`.
- Validation and data binding: constraints, `BeanValidator`, `DataBinder`,
  Spring message codes.
- AOP: aspects, advice, pointcut expressions, advisors, generated proxies.
