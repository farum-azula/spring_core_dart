# dart_spring for Zed

Editor support in Zed for applications built with
[`spring_core_dart`](https://pub.dev/packages/spring_core_dart),
[`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart) and the
`spring_boot_starter_*` packages, in the spirit of IntelliJ IDEA's Spring
support.

In such an application much of the wiring lives in annotations and
strings: which bean an injection point gets, which property a
`${shop.name}` reads, what a SpEL expression or a pointcut means. The
Dart analyzer sees none of that. This extension adds a second language
server that does: it jumps from an injection point to its beans and from a
placeholder to the property, shows values on hover, reports broken
expressions while you type, colours SpEL and placeholders, and brings
snippets.

The extension's version always equals the version of the framework it
supports.

## Features

**Navigation** (Go to Definition, `F12` / `Cmd`-click). Its results are
added to those of the Dart language server:

| Click on | Goes to |
|---|---|
| the type of an injection point: constructor parameter, field, `@Autowired` setter or method, `@Bean` method parameter | every bean of that type (`@Primary` first); `List<T>`, `Set<T>`, `ObjectProvider<T>` → beans of `T` |
| `this.payments` in a bean constructor | the beans of the field's type |
| a parameter or field with `@Qualifier('cash')`, or the `'cash'` string itself | the bean named / qualified `cash` |
| `@DependsOn`, `@ConditionalOnBean`, `@ConditionalOnMissingBean.named` strings | those beans |
| `getBean<Clock>()`, `getBeanProvider<T>()`, `context.bean<T>()`, ... | the beans of that type |
| `context.basket` (a getter generated for a `@BuildContextAccess` bean) | that bean |
| a type in the bean record of a widget: `SpringStatelessWidget<(Basket, {Clock utc})>`, `SpringStatefulWidget<...>`, `SpringState<W, (...)>` | the beans of that type (a named field picks by its name) |
| `${shop.name}` in `@Value` (and `getProperty('shop.name')`, `@ConditionalOnProperty`) | the key in every `application*.properties` that defines it |
| `@ConfigurationProperties('shop')` | the `shop.*` keys |
| a bean name in SpEL: `#{appConfig.name}`, `#{@clock.now()}` | that bean |
| `resources:legacy.properties` (in `@PropertySource`, `@Value`, `getResource`), `file:config/app.properties`, `asset:assets/logo.png` | the file: `lib/resources/` of the package (`test/resources/` first in tests), `file:` and `asset:` relative to the package |
| in a pointcut (`@Pointcut`, `@Before`, `@Around`, ...): a type in `within(...)` / `execution(...)`, `@annotation(Timed)` | the class (wildcards like `*Service` give every match) |
| `pricing()`, `AuditAspect.pricing()` in a pointcut | the `@Pointcut` method |
| `#isbn` in a cache key or condition: `@Cacheable('books', key: '#isbn')` | the method parameter |
| `bean(order*)`, the method of `execution(* OrderService.place*(..))` | the matching beans, methods |
| a path of a screen: `context.route.go('/catalog/books/978-0')`, `push`, `RouteLocation.parse`/`expand`, a branch of `@RouteShell(branches: [...])` or of `@ScreenRoute(branch: '/more')` (a branch no shell has is underlined), `@RouteInfo(paths: [...])`, `spring.flutter.navigation.initial` / `login` / `redirects` in a config file | the `@ScreenRoute` class (or `ScreenRoutes` screen) whose pattern matches it, variables and `{*rest}` included |
| `#{nav.catalog}` in `@ScreenRoute(title:)`, `@RouteInfo(description:)` or `ScreenRoutes...screen(title:)` | the key in `messages*.properties` (hover shows the message; keys are completed after `#{`; an unknown key is a warning) |

Navigation puts the cursor at the target without selecting it.

**Hover** shows the value of a property in every profile file, the
candidate beans of an injection point, the file a `resources:` location
resolves to, and the expression of a named pointcut.

**Values in the code** (inlay hints): after `${shop.name}` in an
annotation string, after the key of `getProperty('shop.name')` and of
`@ConditionalOnProperty('cache', prefix: 'shop')`, and after each field of
a `@ConfigurationProperties` class, the value the property has for the active profiles, as the
framework resolves it: a profile's file (`application-dev.yaml`) or
document (`spring.config.activate.on-profile: dev`) over `application.yaml`,
a later active profile over an earlier one, a test's own properties over
both, placeholders in the value resolved (`http://${host}:${port:80}` →
`http://farum.org:80`). A placeholder that no file sets shows its default
(`= 8080 (default)`), as does a `getProperty` key with its `defaultValue:`
and a field with its initializer. Cmd-click on the value goes to the entry it comes
from; its tooltip names the file and profile. Only keys of the package's
own config files count, so an example app's keys are not shown in your
code.

The active profiles are, in this order: the `activeProfiles` setting, a
test's `@ActiveProfiles(...)`, the `spring.profiles.active` of the
package's config, else the framework's `default`:

```json
{
  "inlay_hints": { "enabled": true },
  "lsp": { "dart-spring": { "settings": { "activeProfiles": ["dev"] } } }
}
```

Changing the setting shows the values again at once.

**Find references and rename of a property key** (`Shift-F12`, `F2`): at a
key of a config file, a `${key}` in a value or in code, or the key of
`getProperty` or `@ConditionalOnProperty`, every place of the package that
names it: the entries of its config files (a nested YAML key too), the
`${key}` of their values, and what its Dart files read. A rename edits them
all; a nested YAML key or a name under a `prefix:` gets the new key's last
part, so the new key keeps that prefix. It is refused, with the reason,
where it would leave code reading the old key: a field of a
`@ConfigurationProperties` class binds it (rename the field), or a place
writes it in another form (`maxBasketSize` for `max-basket-size`).

**Quick fixes** (`Cmd-.`): a `${key}` that nothing defines gets "Add
'key' to application.yaml" (the package's main config file, `key: ` at its
end) and "Give the placeholder a default"; a misspelt profile, config key,
config value, loader or bean (`#{@clok.now()}`) gets "Change to 'clock'",
the name the warning suggests.

**Checks**, while you type:

- invalid SpEL (`#{1 +}`): an error at the position the parser reports;
- invalid pointcuts, checked by the runtime's own parser with the
  project's `@Pointcut` methods: an unknown `ordrs()` is underlined;
- cache keys and conditions (`key:`, `condition:`, `unless:` of
  `@Cacheable`, `@CachePut` and `@CacheEvict`, also inside `@Caching`):
  the SpEL syntax, and a `#isbm` that is not a parameter (nor `#root`,
  `#result`, `#p0`) is a warning that lists the parameters; `#result` in
  the `key` or `condition` of `@Cacheable`, which run before the call, is
  an error, as in the build;
- a member that gives a `Future` or a `Stream` in a cache key, a method
  security expression or a query's `:#{...}` (`this.owner()` on an HTTP
  client): an error, as in the build, since an expression runs
  synchronously and cannot wait for it;
- `@SpelContributes(names: {...})` on an `EvaluationContextExtension`: a
  name of Spring Security's method security expressions (`hasRole`,
  `principal`, ...) or of the cache expressions' root (`methodName`,
  `args`, ...) is an error, as the build reports it: an extension must not
  shadow it; a name another extension of the project declares too is a
  warning naming it, since which extension a bare read takes depends on
  the order of the beans, as in Spring Data: an expression reads it by the
  id of the extension it means where the order must not decide;
- the SpEL the build compiles on the methods and classes a starter calls
  itself, where a misspelled name fails the build: the `key` of a
  `@RateLimiter` on a controller's handler (the names of the request:
  `address`, `path`, `headers`, `authentication`...; what is read through
  `request` is not checked, it is interpreted) and on a bot's handler (the
  sender, as in `@PreAuthorize`), the `from:` of `@BotController` and of
  the bot mappings (`@CommandMapping`, `@TextMapping`...; `isChatAdmin()`
  included), and `@PreAuthorize` on a `@ScreenRoute` class (the guard of
  the screen's route, with no arguments, target or return value): an
  unknown name or a misspelled member of the user
  (`authentication.nmae`) is a warning with the name it means, and a
  `#variable` is one too, since none of these places has arguments. A name
  an `EvaluationContextExtension` gives is known: Spring Security's (with
  `spring_security_core`), the Telegram starter's, and those of your
  extension classes (the literal `extensionId`, the literal keys of
  `properties`, `functions` and `rootObject`, `@SpelContributes(names:)`);
- a `${key}` without a default that no properties file and no property of
  the metadata defines: a warning;
- `@Value('${key}')` in a normal (non-raw) string: an error, because in
  Dart that is string interpolation; write `r'${key}'`;
- containers in tests (`spring_boot_starter_test/containers.dart`): a
  `@Container` field that is not `static`, and `@ServiceConnection` on a
  `GenericContainer` (it cannot say how to connect) are errors; the
  properties of a `@ServiceConnection` `PostgresContainer` or
  `KeycloakContainer` count as defined in that test file, and their hover
  says which container provides them;
- `@Value('asset:...')` (`spring_boot_starter_flutter`): a missing file,
  or one not declared under `flutter: assets:` in `pubspec.yaml`, is a
  warning with the entry to add, as the generator's build error says.

**SpEL, placeholder and pointcut highlighting** inside annotation
strings: keywords, operators, numbers, strings, `#variables`, `@beans`,
methods, properties, `T(Types)` and placeholder keys (also in `@Scheduled`
cron and interval strings, and the plain-SpEL cache keys); in pointcuts the
designators (`execution`, `within`, `@annotation`, ...), `&&`/`||`/`!`,
types, annotations, bean patterns, method names and named pointcuts
(needs the `semantic_tokens` setting below).

**SpEL in every annotation that evaluates it:** `@PreAuthorize`,
`@PostAuthorize`, `@PreFilter`, `@PostFilter`, the cache annotations,
`@Value`, `@Query`, `@ConditionalOnExpression`, the Supabase storage and
Realtime annotations (`@SignedUrl`, `@RealtimeChannel`...), `@RateLimiter`
(read as the request on a controller and as the sender on a bot), the
`from:` of the bot mappings, `PrincipalView` and
`RouteSecurity.preAuthorize`: highlighting, syntax
errors, completion and hovers of what that annotation can read, and, after
`#order.`, `returnObject.`, `filterObject.` or `this.`, completion, hover and
go to definition of the fields of your classes, with a warning for an unknown
member when the type is known.

**Spring Data repositories** (`spring_boot_starter_data`), inside the
`@Query('...')` of a repository method (adjacent string literals count as
one text) and in derived query names:

- highlighting of the SQL: keywords, names (tables, columns, aliases),
  numbers, strings, comments, `:params`, `{Entity.property}` and
  `:#{...}` SpEL (needs the `semantic_tokens` setting below; Zed shows the
  tree-sitter colours of the Dart string until then);
- go to definition: `{Book}` to the entity class, `{Book.author}` to the
  field, `:year` and `#year` to the method parameter, a bean in SpEL to the
  bean, a derived name's property part (`findBy`**`Title`**) to the field;
- hovers: the entity with its table, id and properties, a property with its
  column, type and reference, a parameter with its type, a table name,
  alias or `b.title` in the SQL, and for a derived query name the SQL it
  stands for;
- completion after `{` (entities), `{Book.` (the stored properties) and `:`
  (the method's parameters), and in `:#{` the `#parameters`, beans and
  members;
- checks: an unknown `{Entity}` or `{Entity.property}` (with "did you mean";
  `@Transient` and `@MappedCollection` properties have no column), a
  `:name` that is no parameter (error), a parameter the query never uses
  (warning; `Pageable` and `Sort` excepted), invalid SpEL in `:#{...}` with
  the parameters as `#name` variables, a name of Spring Security's
  (`authentication`, `hasRole(...)`) in a package without
  `spring_security_core` (the build's error, which says to add it; a bare
  name that Spring Security's extension and an extension bean of the
  project both give, `:#{principal}`, is no error: the extension sorted
  later answers, as in Spring Data, and `security.principal` reads the one
  meant), a `@Cacheable` or `@CachePut` on a query that reads the current user with
  a key that does not (the build's error on the annotation, with the key
  to write: one user would get the rows cached for another), a
  plain `?`, unbalanced quotes,
  parentheses and braces; in a derived query name an unknown property
  (with "did you mean"), a collection or nested path, and a parameter count
  that does not fit the name. The entities come from your sources and from
  the `entities` of the Spring metadata; a table or column the database
  has but no entity declares is not checked.

**Supabase REST queries** (`spring_boot_starter_supabase`), inside the
`@PostgrestQuery('...')` of a repository method (adjacent string literals
count as one text):

- highlighting: the API's parameters (`select`, `order`, `limit`...), its
  operators (`eq`, `in`, `fts`...) and the order words as keywords, columns
  and `!hints` as properties, embedded tables as types, aliases and
  `:params` as variables, and the SpEL of `:#{...}` and `#{#entityName}`;
- go to definition: `:year` and `#year` to the method parameter, a column
  to the entity's field (inside embedded tables too), an embedded table or
  `#{#entityName}` to the entity class;
- hovers: a column with its property, column and type, what an operator or
  an API parameter does, a parameter with its type, the table of
  `#{#entityName}`;
- completion of the columns where a column goes (the name of a filter,
  `select` and inside `table(`, `order`, the conditions of `or` and `and`),
  the operators after `column=`, the values of `is.`, `asc`, `desc`,
  `nullsfirst` and `nullslast`, the method's parameters after `:` and SpEL
  in `:#{`; the entity's columns come first, then those the migrations add;
- checks in the build's own words: the text's mistakes (an argument where
  no value goes or in the name of a parameter, a `#{...}` other than
  `#{#entityName}`, an expression that is not closed), a `:name` that is no
  parameter, a parameter the text leaves out, invalid SpEL in `:#{...}`,
  and a column or embedded table the schema lacks (with "did you mean").
  The schema is that of the SQL in `lib/resources/` and of the migrations
  of the package's Supabase project (`supabase/migrations/`,
  `supabase/schemas/`), read again when a `.sql` file changes, with the
  entities' columns; without migrations only names close to the entities'
  are reported, as by the build, and with a naming strategy of the
  application's the schema is left to the build. The checks of the method
  itself (a `Pageable`, a `Page` result, the store it reads) are the
  build's.

**A closure's parameters** get a semantic token of their own
(`closureParameter`), where they are declared and everywhere the
closure's body uses them (`(alert) => heard.add('${alert.isbn}')`), so a
rule can give them a colour (setup step 3). A name declared again inside
the closure (a local variable, a loop variable, a nested function's
parameter) hides it; parameters of functions and methods are left as they
are.

**Config files**: `${key}`, `${key:default}` and `#{...}` in the values of
`application*.yml` / `.yaml`, of YAML under `resources/` and of
`.properties` files are highlighted like in annotations (comments left
out; in YAML, SpEL counts only in quotes, as YAML reads an unquoted `#` as a
comment). Unsaved keys of an open config file count for navigation and
the unknown-key check.

**Spring metadata** (`lib/spring_gen/spring_metadata.json`, written by the
generator for every package with Spring code). The server reads the file of
your package and of all its dependencies (found through
`.dart_tool/package_config.json`) and reloads it when a build changes it.
From it, in `application*.yml`, `.properties` and YAML under
`lib/resources/`:

- **completion** of keys (nested YAML aware: the keys below the ones
  above the cursor, also dotted keys and list/map patterns) and of values:
  the enum hints of the metadata, `true` / `false`, the profiles for
  `spring.profiles.active`, `$colors.<role>` and the declared colors and
  tokens (`$neon.cyan`) in a theme, the parts of a color object
  (`color`, `alpha`, `mix`);
- **hovers** with the description, type, default and the class and file
  that declare the key; the values and range of a hint; for a theme key the
  Flutter field it sets and whether it takes a value per state; for a `${key}`
  the value in each profile file;
- **checks**: an unknown key with "did you mean", a wrong type (`port: abc`),
  a number out of range, a value the metadata warns about (a port the
  browsers refuse), the theme (`spring.flutter.theme.*`: unknown keys,
  colors, the color object `color` / `alpha` / `mix: { with, amount }`, the
  one-line forms that are gone) and a broken `$` reference;
- **loaders and the splash** (`loaders.<name>`, `splash`): the `kind` values
  (the built-in ones and the `@ThemeLoaderKind` classes of the workspace,
  from `loaderKinds` of the metadata), the keys each kind takes (a typo is
  an error with "did you mean"), `splash.loader` and `splash.animation`
  checked and completed from the declared names, and the `web:` file of a
  loader checked for existence and completed from the `.html` files;
- **go to definition** of a `$` reference to where it is declared, also in a
  dependency's theme (`$neon.cyan` in `neon_ui`'s `themes/neon.yml`), of
  `splash.loader: name` to `loaders.<name>` (and `splash.animation` to
  `animations.<name>`), of `web:` to the file, and of a `${key}` to every
  profile file that sets it;
- **SpEL** `#{@bean.member}` in config values and in Dart strings:
  completion of beans after `@` and of members after a `.`, hovers with
  the type, go to a bean, and an error for an unknown bean or member (with
  "did you mean");
- **injection points** (constructor, `@Bean` and `@Autowired` parameters)
  use the beans of your dependencies as well: go to definition, a hover with
  the candidates and their profiles, an error when there is none, a warning
  when several can be injected and none is `@Primary` (the message says
  which profiles were considered); `@Profile('x')` with a profile that no
  `application-x` file or metadata knows is a warning.

A package without a metadata file shows one information line at the top of
its files: "run build_runner to get Spring metadata". Until then the editor
does not guess: keys that dependencies may define are not reported as
unknown, and the theme components are accepted as written.

**`.properties` files**: the extension brings the Properties language
(tree-sitter-properties, as Zed's Java extension uses it): keys, values,
`#` / `!` comments, escapes and `\` line continuations, Spring's
`${key}` / `${key:default}` placeholders (environment variables like
`${PORT:8080}` in another color, the default as `string.default`, nested
ones like `${a:${b}}` too), a value that is one SpEL expression
(`#{@clock.now()}`, as `string.special`), list indexes
(`servers[0].host`); `cmd-/` comments lines out.

**Snippets**: type the prefix in a Dart file and press Tab.

| Prefix | Inserts |
|---|---|
| `spboot` | `main` with `@SpringBootApplication` |
| `spscan` | a `@ComponentScan` module (without Boot) |
| `spservice`, `spcomponent`, `sprepository` | a bean class |
| `spiface` | an interface and its `@Service` implementation |
| `spconfig`, `spbean` | a `@Configuration` class, a `@Bean` method |
| `spvalue`, `spvalueparam` | `@Value(r'${key:default}')` field or parameter |
| `spautowired`, `spsetter` | field or setter injection |
| `spqualifier`, `spprimary`, `spprofile` | choosing between beans |
| `spself` | `@Lazy` self-injection (advice applies to self-calls) |
| `sppost`, `sppre` | `@PostConstruct`, `@PreDestroy` |
| `splistener`, `sppublish` | `@EventListener`, publishing an event |
| `spaspect` | an annotation and an `@Around` aspect for it |
| `spprops`, `spcondprop`, `sprunner` | `@ConfigurationProperties`, `@ConditionalOnProperty`, `CommandLineRunner` |
| `splog`, `splogger` | `@Log` (a generated `log` getter), a `SpringLog` constant |
| `sptest` | a test file with `springBootTest` and a `BeanOverride` |

Starters:

| Prefix | Inserts |
|---|---|
| `sprest`, `spget`, `sppostmapping` | a `@RestController`, a `@GetMapping` / `@PostMapping` method (web) |
| `sphttpservice` | an `@HttpExchange` interface, an HTTP service client (restclient) |
| `spentity`, `spdatarepo`, `sptransactional` | a `@Table` entity, a `ListCrudRepository` interface, a `@Transactional` method (data) |
| `sppreauthorize`, `spsecured` | a `@PreAuthorize` / `@Secured` method (security) |
| `spscheduled`, `spcron` | a `@Scheduled` method, its interval or cron from the configuration (scheduling) |
| `spcacheable`, `spcacheevict` | a `@Cacheable` / `@CacheEvict` method (cache) |
| `spwebsocket` | a `@WebSocketEndpoint` with `@OnOpen` and `@OnMessage` (websocket) |

`python3 tests/check_snippets.py` checks the snippets: unique prefixes, bodies Zed can parse (a
literal `$` written `\\$`), the same defaults for every occurrence of a tab stop, the YAML and
properties snippets in step, and each Dart one parsing where it is meant to be typed.

Flutter (`spring_boot_starter_flutter`):

| Prefix | Inserts |
|---|---|
| `spflutter` | `main` with `@SpringBootApplication` under `SpringApplicationWidget` |
| `spstateless`, `spstateful` | a `SpringStatelessWidget<(...)>`, a `SpringStatefulWidget` with its `SpringState`, reading `beans` |
| `spnotifier` | a `@ChangeNotifierComponent` with `@BuildContextAccess` (state in a bean, `context.<name>`) |
| `spaccess`, `spnotify` | `@BuildContextAccess(name: ...)`, a `ChangeNotifier` bean with `@NotifyListeners` |
| `spasset` | a `@Value('asset:...')` parameter |
| `splifecycle` | an `@EventListener` for `AppLifecycleStateEvent` |
| `spwidgettest` | a widget test with `springBootTest` and `SpringScope` |
| `sploaderpainter` | a `@ThemeLoaderKind` painter (`ThemeLoaderPainter<P>`) |

Themes and the app widget, in `application.yml` and in `.properties` files
(the same prefixes in both):

| Prefix | Inserts |
|---|---|
| `spapp` | `spring.flutter.app`: type, title, debug banner |
| `sptheme` | `spring.flutter.theme`: active theme, seed color, fonts, shapes, components, the dark theme |
| `spthemeall` | (YAML) every theme property, commented out, with its values |
| `spthemenew` | a custom theme (`themes.<name>`, `extends`), in its own file in YAML |
| `spcolors`, `sptypography`, `spshape` | color roles, fonts per text role, the shape scale |
| `spcolorobject` | a color with `alpha` and/or `mix: { with, amount }`, the object form |
| `spcomponents`, `sptokens` | Material components from the tokens, the app's own tokens |
| `spfonts` | `spring.flutter.fonts`: auto-load, exclude |
| `sploader`, `sploaderkind` | a built-in loader (`loaders.<name>`), a loader of a `@ThemeLoaderKind` class with phases and `web:` |
| `spsplash` | `splash`: background, logo, title, loader, minimum time, exit |

## New project

The language server also creates Spring Boot applications, like Spring
Initializr. Run it in a terminal (Zed's too: `` ctrl-` ``):

```sh
# macOS
"$HOME/Library/Application Support/Zed/extensions/work/dart-spring/bin/dart_spring_lsp" create my_app

# Linux
~/.local/share/zed/extensions/work/dart-spring/bin/dart_spring_lsp create my_app

# Windows (PowerShell)
& "$env:LOCALAPPDATA\Zed\extensions\work\dart-spring\bin\dart_spring_lsp.exe" create my_app

# a server on the PATH (dart run tool/install_language_server.dart)
dart_spring_lsp create my_app
```

The extension keeps the server it downloaded at that path; it is there
once a Dart file has been opened with the extension installed.

| Command | Does |
|---|---|
| `create my_app` | a new folder `my_app` with the project |
| `create .` | the project in the current, empty folder |
| `--name=shop` | the package name (default: from the folder name) |
| `--no-pub` | skip `dart pub get` and `build_runner build` |
| `--force` | write into a folder that is not empty |
| `--help` | the options |

What you get:

```text
my_app/
  bin/main.dart                               @SpringBootApplication + runApplication
  bin/spring_gen/main.spring.dart                         generated
  lib/src/greeting/app_properties.dart        @ConfigurationProperties('app')
  lib/src/greeting/greeting_service.dart      @Service
  lib/src/greeting/greeting_runner.dart       ApplicationRunner
  lib/resources/application.properties        configuration (the classpath)
  lib/resources/application-dev.properties    --spring.profiles.active=dev
  test/main_test.dart                         springBootTest
  test/resources/application-test.properties  test-only settings
  pubspec.yaml                                spring_boot_dart, logging and test starters, the generator
```

Then:

```sh
cd my_app
dart run bin/main.dart     # my_app says: Hello, world!
dart test
```

Zed extensions cannot add commands to the command palette yet, so there
is no palette entry for this.

## Setup

1. **Install the extension** in Zed: command palette →
   `zed: install dev extension` → choose `extensions/zed/dart_spring`
   (Zed builds the Rust part itself; it needs Rust from rustup).
2. **Turn on semantic highlighting** (the SpEL and placeholder colours) in
   Zed's `settings.json`, for Dart and the config files:
   ```json
   {
     "languages": {
       "Dart": { "semantic_tokens": "combined" },
       "YAML": { "semantic_tokens": "combined" },
       "Properties": { "semantic_tokens": "combined" }
     }
   }
   ```
3. **A colour for a closure's parameters** (optional): a rule mapping the
   server's `closureParameter` token to a theme style, for example
   `variable.parameter.closure` (the Farum Azula themes colour it; any
   style of your theme works, such as `variable.special`). The Flutter
   extension for Zed (`flutter-tools`) ships these rules with its Dart
   language; with another Dart extension, put them in Zed's
   `settings.json`:
   ```json
   {
     "global_lsp_settings": {
       "semantic_token_rules": [
         { "token_type": "class", "token_modifiers": ["annotation"] },
         { "token_type": "property", "token_modifiers": ["annotation"] },
         { "token_type": "method", "token_modifiers": ["annotation"] },
         { "token_type": "annotation" },
         { "token_type": "parameter" },
         {
           "token_type": "closureParameter",
           "style": ["variable.parameter.closure"]
         }
       ]
     }
   }
   ```
   With `semantic_tokens` on for Dart, Zed also shows the Dart analysis
   server's tokens over the tree-sitter colours. A rule without a style
   takes a token's colour away, leaving it to the tree-sitter colours:
   - the analysis server marks every parameter `parameter`, a closure's
     too; without that rule its token would hide `closureParameter`;
   - it marks an annotation's name as a class, a property or a
     constructor (`@Autowired`, `@override`, `@RequestParam.of`), and
     `@ . ( )` as `annotation`: the first four rules keep annotations in
     their own colour.

   Zed honours a rule without a style only when it is the first rule that
   applies to the token's type, so give each type at most one, before the
   type's other rules, and give each a `token_type` (a rule without one
   applies to every type and would come first for all of them).

The language server is downloaded automatically the first time a Dart
file is opened. The extension takes the native binary of its own version
from the GitHub release `v<version>` (macOS Apple Silicon, Linux x64 and
arm64, Windows x64), checks that its SHA-256 is the one the release wrote
into the extension (`server.sha256`), and keeps it in its own folder; Zed
shows the download in the status bar. A binary of another release is never
taken: while the release has no binaries yet, the server does not start
(use step 2 meanwhile). Navigation, hover and checks work without step 2.

The server is looked up in this order, so a local build wins during
development:

1. `lsp.dart-spring.binary.path` in Zed settings (with
   `binary.arguments` if needed), whatever its version;
2. `dart_spring_lsp` on the PATH, when `dart_spring_lsp --version` prints
   the extension's version (a stale build is passed over) — build it from
   this repository with `dart run tool/install_language_server.dart` (into
   `~/.pub-cache/bin`; also the way to go on platforms without a prebuilt
   binary, such as Intel Macs);
3. the downloaded binary.

What was passed over on the way (a build on the PATH of another version,
an old version's folder that could not be deleted) shows as the server's status
in Zed's status bar; a click on it shows the message.

```json
{
  "lsp": {
    "dart-spring": {
      "binary": { "path": "/path/to/dart_spring_lsp" }
    }
  }
}
```

Trust: Zed reads `lsp.dart-spring.binary` from a project's
`.zed/settings.json` as well as from your own settings, and an extension
cannot tell the two apart, so a cloned repository can name the program that
starts as the language server; the PATH of step 2 is the project's shell
environment (direnv). Open only repositories you trust, or look at their
`.zed/settings.json` first.

Problems show up in Zed's log (command palette → `zed: open log`) and in
the language server log (`dev: open language server logs`).

## How it works

The language server (`extensions/language_server`) parses the project's
Dart files (syntax only, so it works before `pub get` and stays fast),
finds beans — classes with `@Component`, `@Service`, `@Repository`,
`@Controller`, `@Configuration`, `@ConfigurationProperties` or a custom
stereotype extending `Component`, and `@Bean` methods — and reads every
`*.properties` file. SpEL is tokenized and parsed by `spring_core_dart`
itself, so the editor reports exactly what the runtime would reject.
Beans declared by hand (`BeanDefinition(...)`) and beans of dependencies
(starters) are not indexed yet.
