# spring_boot_starter_supabase

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-boot-starter-supabase](https://farum-azula.org/components/spring-boot-starter-supabase)

[Supabase](https://supabase.com) for
[`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart)
applications, on a server and in Flutter apps: the project's database
through Spring Data repositories, its Auth through Spring Security,
Realtime as streams, Storage as a template and as declared buckets, Edge
Functions as declared interfaces.

The client is the starter's own, on the `RestClient` of
[`spring_boot_starter_restclient`](../spring_boot_starter_restclient/README.md)
and the WebSocket starter: it adds no third-party
package (none of Supabase's; `spring_security_core` brings the family's
one temporary exception, `pointycastle`), and it compiles to
WebAssembly. Every call is made as the same user: one
bean, `SupabaseCredentials`, gives each call its key and its token, and
what a user may read and write is decided by the database (row-level
security).

## Install

```yaml
dependencies:
  spring_boot_starter_supabase: ^0.12.4

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.4   # required: writes the repositories and the declared interfaces
```

```bash
dart run build_runner build
```

One import is enough:
`package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart`
re-exports the data, cache, RestClient, scheduling, WebSocket and logging
starters, `spring_security_core` and `spring_web_dart`. It does not
re-export the AI starter, an optional dependency: Spring AI's stores are
in `package:spring_boot_starter_supabase/ai.dart`
([Spring AI on the project](#spring-ai-on-the-project-sessions-and-a-vector-store)).
The starter does not depend
on the security starters: a server that accepts the project's tokens adds
`spring_boot_starter_security`, a Flutter app that opens a provider's
login window adds `spring_boot_starter_flutter_security`.

## A first example

```yaml
# lib/resources/application.yml
spring:
  supabase:
    url: https://abcd.supabase.co
    anon-key: ${SUPABASE_ANON_KEY}
```

```dart
@Table('todos')
class Todo {
  Todo({required this.title, this.done = false, this.id, this.createdAt});

  @Id()
  int? id;

  String title;
  bool done;
  DateTime? createdAt;
}

// A Spring Data repository: on the project's REST API, as the current user.
abstract interface class Todos implements ListCrudRepository<Todo, int> {
  Future<List<Todo>> findByDoneOrderByCreatedAtDesc(bool done);
}

@StorageBucket('avatars')
abstract interface class Avatars {
  @Upload('#{authentication.name}/avatar.png', upsert: true)
  Future<void> put(Uint8List bytes);

  @SignedUrl('{userId}/avatar.png', expiresIn: Duration(minutes: 5))
  Future<Uri> link(String userId);
}

@EdgeFunctions()
abstract interface class Functions {
  @EdgeFunction('send-invite')
  Future<InviteResult> sendInvite(@RequestBody() Invite invite);
}

@Service()
class Account {
  Account(this.auth, this.todos);

  final SupabaseAuth auth;
  final Todos todos;

  Future<List<Todo>> open(String email, String password) async {
    await auth.signInWithPassword(email: email, password: password);
    // From here every call is made with the user's token.
    return todos.findByDoneOrderByCreatedAtDesc(false);
  }
}
```

The generator writes the beans of `Todos`, `Avatars` and `Functions`. The
repository's query is one request,
`GET /rest/v1/todos?done=eq.false&order=created_at.desc`, with the anon
key as `apikey` and the user's token as the bearer token.

## Configuration

```yaml
spring:
  supabase:
    url: https://abcd.supabase.co
    anon-key: ${SUPABASE_ANON_KEY}
    service-role-key: ${SUPABASE_SERVICE_ROLE_KEY}   # a server only
    db:
      url: ${SUPABASE_DB_URL}                         # optional: SQL instead of the REST API
      rls: user
    auth:
      redirect-urls: [com.example.app://login]
```

| Key | Type | Default | Meaning |
|---|---|---|---|
| `spring.supabase.url` | string | none | The project's address (`https://<ref>.supabase.co`, or the local stack's `http://127.0.0.1:54321`): `http` or `https`, no trailing slash, user, query or fragment (the start fails otherwise). Every service is called under it, and a key or a token is only ever sent to it |
| `spring.supabase.anon-key` | string | none | The anon (publishable) key: `apikey` of every call, and the bearer token while nobody is signed in. Meant to be public |
| `spring.supabase.service-role-key` | string | none | The service role (secret) key, used only inside `SupabaseCredentials.asServiceRole`. It passes row-level security: keep it on a server |
| `spring.supabase.connect-timeout` | duration | `10s` | How long the Realtime connection may take to open, unless the WebSocket client `supabase-realtime` (or `default`) sets its own `connect-timeout`. An HTTP call is limited by `timeout` |
| `spring.supabase.timeout` | duration | `30s` | How long a call may take, the answer's body included; a `RequestDeadline` of the caller that ends earlier (a server's `server.request-timeout`) ends it earlier. The bodies of Storage downloads are not limited by it |
| `spring.supabase.db.url` | string | none | The PostgreSQL address of the project (`postgresql://postgres:<password>@db.<ref>.supabase.co:5432/postgres`, or a pooler's). Set: the repositories use SQL over it. Not set: they use the REST API |
| `spring.supabase.db.rls` | `off`, `user` | `off` | As whom SQL runs: the user of `db.url` (`off`), or the current user, with the role `authenticated` (or `anon`) and the token's claims (`user`) |
| `spring.supabase.db.schema` | string | the API's (`public`) | The schema the REST API reads and writes (`Accept-Profile` / `Content-Profile`) |
| `spring.supabase.db.max-rows` | int | `1000` | The most rows the REST API returns in one answer (the project's "Max rows"); an answer that long is read on in further calls |
| `spring.supabase.auth.enabled` | bool | `true` | Whether the starter plugs Supabase Auth into Spring Security: the server's defaults, and the `supabaseAuth` and `supabaseAuthAdmin` (on a server only) beans |
| `spring.supabase.auth.redirect-urls` | list | empty | The addresses a login through a provider or the link of an email (a magic link, a sign-up's confirmation, a password reset, an email change) may come back to; the first is the default. Any other `redirectTo` is refused before a request is made |
| `spring.supabase.auth.issuer` | string | `<url>/auth/v1` | The issuer of the project's tokens (their `iss`) |
| `spring.supabase.auth.jwt-secret` | string | none | The legacy JWT secret of a project that still signs with HS256. Server only: with it tokens can be forged for any user |
| `spring.supabase.auth.persist-session` | bool | `true` | Whether the session is kept across restarts, in the application's `SecretStore` (in memory without one) |
| `spring.supabase.auth.auto-refresh` | bool | `true` | Whether the access token is refreshed by a timer before it expires; without it, when the next call needs it |
| `spring.supabase.auth.refresh-margin` | duration | `30s` | How long before its expiry an access token counts as expired |
| `spring.supabase.realtime.heartbeat-interval` | duration | `25s` | How often the Realtime connection says it is alive |
| `spring.supabase.realtime.timeout` | duration | `10s` | How long a join or a message waits for its answer |
| `spring.supabase.realtime.max-message-size` | data size | `4MB` | The largest message read from Realtime; a larger one closes the connection |
| `spring.supabase.storage.signed-url-expiry` | duration | `1h` | How long a signed URL is valid when the call does not say |
| `spring.supabase.storage.locations.enabled` | boolean | `true` | Whether `supabase-storage:<bucket>/<path>` locations read objects of Storage; `false` without a profile leaves the resolver out of the build |
| `spring.supabase.functions.region` | string | none | The region the functions run in (the `x-region` header); the nearest one when not set |
| `spring.supabase.functions.timeout` | duration | `spring.supabase.timeout` | How long a call of a function may take, its retries included |
| `spring.supabase.cache.shared` | list | empty | The caches whose entries are the same for every user; every other cache keeps the entries of each caller apart |
| `spring.supabase.lock-registry.table` | string | `spring_lock` | The table of `SupabaseLockRegistry` ([Locks across servers](#locks-across-servers-supabaselockregistry)) |
| `spring.supabase.scheduling.mode` | `timers`, `pg-cron` | `timers` | Who runs the `@Scheduled` methods: the scheduling starter's timers, or pg_cron calling the application ([Scheduling on Supabase](#scheduling-on-supabase)). A build switch: `pg-cron` is in the build only when set without a profile |
| `spring.supabase.scheduling.secret` | string | none | What pg_cron signs its calls with, at least 32 characters; required with `pg-cron`. From the environment, never in a file |
| `spring.supabase.scheduling.path` | string | `/_spring/scheduled` | Where pg_cron's calls come: `POST <path>/<task>`. Letters, digits and `/ _ . -` only (the migration writes it into SQL); another character fails the start and the command |
| `spring.supabase.scheduling.window` | duration | `5m` | How old the slot of a call may be; an older call (or one sent again later) is answered 404 |
| `spring.supabase.scheduling.clock-skew` | duration | `30s` | How far ahead of the application's clock the slot of a call may be, and how far apart the clocks of its instances may be: a slot's lock lasts the window and the skew |

Two more places take settings of the starter's parts:

- `spring.websocket.client.config.supabase-realtime.*` tunes the Realtime
  connection (`reconnect.*`, `connect-timeout`, `max-text-message-size`,
  `phoenix.*`); what is set there wins over `spring.supabase.realtime.*`.
- `spring.http.serviceclient.supabase-functions.*` tunes the Edge
  Functions interfaces (their HTTP service group): `read-timeout`,
  `connect-timeout`, `default-header`; not `base-url` (the project's,
  always) or `redirects` (never followed).
- `spring.http.clients.*` (the RestClient starter) applies to every call:
  `connect-timeout`, `read-timeout`. Its transport calls only the
  addresses allowed by hand, and the host of `spring.supabase.url` is
  allowed on its port by the starter itself (the bean
  `supabaseAllowedAddresses`, an `AllowedAddressesContributor`), so a
  configured project needs nothing in
  `spring.http.clients.allowed-addresses`; any other host or port the
  application calls does.

At startup the starter says once how the repositories reach the database,
without any password:

```text
Supabase: the repositories use the REST API of abcd.supabase.co, as the current user (row-level security applies); no transactions, locks or SQL (spring.supabase.db.url for those)
```

## Who a call is made as: `SupabaseCredentials`

The repositories, Storage, Edge Functions and Realtime all ask one bean,
`supabaseCredentials`, for the key and the token of a call. The first
that applies:

1. inside `asServiceRole`: the service role key;
2. in a client application with a signed-in user (the `LoginSession`
   bean, which is `SupabaseAuth`): the user's access token, refreshed
   before it expires;
3. on a server handling a request with a bearer token: that token, when
   it is a user's token of this project (its `iss` is the project's
   issuer, its `role` is `authenticated`, it has a `sub`). A token of
   another issuer (Keycloak, a test user) is never sent to Supabase;
4. else the anon key.

```dart
// On a server, a job that must see every row:
await credentials.asServiceRole(() => todos.deleteByDone(true));
```

`asServiceRole` holds for the body and for what it starts (it is kept in
the `Zone`), and throws a `StateError` before the body runs when
`spring.supabase.service-role-key` is not set. `credentials.caller` says
who the next call is made as: `anon`, `user:<id>` or `service`.

The server does not check a token here: the resource server of
`spring_boot_starter_security` has refused anything invalid before a
controller runs ([Security on a server](#security-on-a-server)).

**Keys in a client application.** Nothing is forbidden; it is warned
about. When the application is a Flutter app, each of
`spring.supabase.service-role-key`, `spring.supabase.db.url` and
`spring.supabase.auth.jwt-secret` that is set is logged once at startup
as a warning that says what whoever has the app can do with it (read and
write every table past row-level security; the database password; sign a
token for any user). The warning is at startup only, not in the build's
log.

## Data

The data is reached only through Spring Data: entities, repositories,
derived queries, `Pageable` and `Sort` of `spring_boot_starter_data`.
There are two paths, decided by the configuration:

| | `spring.supabase.db.url` not set (default) | `spring.supabase.db.url` set |
|---|---|---|
| The store | `supabase` (`PostgrestDataStore`): one HTTP request per call to `/rest/v1` | `jdbc`: SQL over PostgreSQL |
| Made as | the current user (`SupabaseCredentials`): row-level security applies | the user of the address (usually `postgres`, who passes row-level security), or the current user with `db.rls: user` |
| `@Transactional`, `@Lock`, SQL `@Query`, `JdbcClient` | no | yes |
| `@MappedCollection` | read, the children embedded in the same request; written in a database function | yes |
| `@PostgrestQuery` (the REST API's own query string) | yes | no |
| How it is set | the starter sets `spring.data.store=supabase` | the starter sets `spring.datasource.url` to `db.url`; the application lists the `postgres` driver package, as for any PostgreSQL data source (the generator writes the driver's glue for the driver package an application lists itself; the data starter comes with this one) |

Both are defaults of the lowest precedence: what the application sets
itself wins. With a `spring.datasource.url` of its own and no `db.url`,
the application's default store stays its own, and a repository goes to
the REST API with `@UseStore('supabase')`.

### The REST store

A derived query becomes filters of PostgREST:

| In the method name | Sent as |
|---|---|
| `findByDone(false)` | `done=eq.false` |
| `Not` | `neq`; with `null`, `not.is.null` |
| `IsNull`, `IsNotNull`, `True`, `False` | `is.null`, `not.is.null`, `is.true`, `is.false` |
| `LessThan`, `LessThanEqual`, `GreaterThan`, `GreaterThanEqual` | `lt`, `lte`, `gt`, `gte` |
| `Between` | `gte` and `lte` |
| `In`, `NotIn` | `in.(…)`, `not.in.(…)`, text values quoted |
| `Like`, `NotLike`, `StartingWith`, `EndingWith`, `Containing`, `NotContaining` | `match` (`imatch` with `IgnoreCase`): an anchored regular expression with the text escaped, so a `*` or a `(` of the value is only text |
| `IgnoreCase` on an equality | `imatch.^text$` |
| `And` | one parameter per condition |
| `Or` | one `or=(…)` parameter, groups as `and(…)`, text values quoted |
| `OrderBy…`, `Sort` | `order=column.asc`, `.desc`, `.nullsfirst`, `.nullslast` |
| `Pageable`, `First`, `Top` | `offset` and `limit` (ordered by the id when no order is given), and for a `Page` a `GET` of no rows (`limit=0`) with `Prefer: count=exact`, as for `count` |

- **`save`.** A new entity is a `POST` (an id that is `null` is left to
  the database); an existing one a `PATCH` filtered on its id. Both ask
  for the row back (`Prefer: return=representation`).
- **`@Version`** works: the update is also filtered on the version it
  read, and no row updated is an `OptimisticLockingFailureException`.
  Without a version it is an
  `IncorrectUpdateSemanticsDataAccessException`.
- **Deleting every row** is sent as `id=not.is.null`: a project's
  database refuses a `DELETE` without a condition.
- **The schema** is `spring.supabase.db.schema`, or the entity's own.

What the REST store cannot do, each refused with the reason and the fix:

- transactions and locks (`@Transactional`, `@Lock`) and the SQL of
  `@Query`: the store says so in its `capabilities`. A repository on
  this store that uses them fails the build, with the fix in the message
  (`spring.supabase.db.url`), and so does a `@Transactional` bean when
  the build's default store is `supabase`. The build reads
  `spring.supabase.url` from `application.yml` (or
  `application.properties`) without a profile; with only
  `spring.supabase.db.url` set it cannot tell the default store, and
  the check happens when the application starts;
- writing an entity with a `@MappedCollection`: the rows of an aggregate
  are written together, in a transaction (see
  [Aggregates](#aggregates-mappedcollection) for what to write instead);
  reading one works, and a reference to another aggregate is a plain
  column and works;
- `Distinct`, an order that ignores case, and `IgnoreCase` on a
  comparison other than equality and the text patterns.

For work that must be atomic, write a database function (`@Procedure`), or set
`spring.supabase.db.url`.

A property marked `@Json` (a class of the application, a list or a map
of them) goes into a `jsonb` or `json` column: the store sends it as
nested JSON in the body and reads the answer back into the class through
the application's `ObjectMapper`, with no `@Introspected` to add.
Derived queries cannot filter or sort by it; for a condition on what is
inside, write a database function and call it with `@Procedure`, or use
`@Query` over `spring.supabase.db.url`. The table is yours to create
(`packaging jsonb not null`).

Without `@Json`, the REST store sends a plain `Map` or `List` as JSON as it
is and reads it back. Over `spring.supabase.db.url` the store is the data
starter's SQL store, which refuses such a property when the repository is
created, with the fix (`add @Json() …`); a `List` of simple values in an
array column (`tags text[]`) stays.

### Aggregates: `@MappedCollection`

An aggregate is read whole, its children in the same request: the REST
API embeds the rows of the children's table through its foreign key to
the root. The model is the data starter's (Spring Data JDBC's): the
children's table holds the root's id (`idColumn`, by default
`<root table>_id`) and, for a `List` or a `Map`, the position or the key
(`keyColumn`, by default `<root table>_key`); a `Set` has neither.

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

@Table('sections')
class Section {
  Section({required this.name, this.instruments = const [], this.id});

  @Id()
  int? id;

  String name;

  @MappedCollection(idColumn: 'section_id', keyColumn: 'position')
  List<Instrument> instruments;
}

@Table('instruments')
class Instrument {
  Instrument({required this.name, required this.family});

  String name;
  String family;
}

// Reads: the CRUD reads it redeclares and derived finds. Writes: database
// functions. No ListCrudRepository: its save would write the aggregate.
abstract interface class Sections implements DataRepository<Section, int> {
  Future<Section?> findById(int id);

  Future<List<Section>> findByNameStartingWithOrderByName(String prefix);

  // A child written by a database function, at the end of its list.
  @Procedure('add_instrument')
  Future<void> addInstrument(int sectionId, String name, String family);
}
```

```sql
create table sections (
  id bigint generated by default as identity primary key,
  name text not null
);
create table instruments (
  section_id bigint not null references sections (id) on delete cascade,
  position integer not null,
  name text not null,
  family text not null,
  primary key (section_id, position)
);

create function add_instrument(section_id bigint, name text, family text)
returns void
language sql
as $$
  insert into instruments (section_id, position, name, family)
  select add_instrument.section_id,
         coalesce(max(i.position) + 1, 0),
         add_instrument.name,
         add_instrument.family
  from instruments i
  where i.section_id = add_instrument.section_id
$$;
```

`findById(1)` is one request:

```text
GET /rest/v1/sections?id=eq.1&select=*,instruments:instruments!section_id(*)&instruments.order=position.asc&limit=1
```

- The children come under the name of the property, through the foreign
  key of the `idColumn` (`instruments!section_id`): the table needs that
  foreign key, as the REST API embeds only along one. A list is in the
  order of its `keyColumn`, a map by its key (converted to the map's key
  type), a set as the rows come. A root without children has an empty
  collection.
- One level of children, as on the SQL path: a child with a
  `@MappedCollection` of its own is refused when it is read.
- Every read has them: `findById`, `findAllById`, the derived finds, a
  `Page` of them.

**Writing.** The rows of an aggregate are written together, and the REST
API has no transaction across requests. So a repository whose entity has
children and that writes it (its own `save`, `delete`…, or those of
`CrudRepository` and `ListCrudRepository` it extends, a derived
`deleteBy`) fails the build, with the fixes:

```text
Invalid repository Sections:
  - Sections.save: writing Section with its children (@MappedCollection:
    save, saveAll, deleteById, delete, deleteAllById, deleteAllOf,
    deleteAll) needs a store with transactions, and the supabase store is
    none: set spring.supabase.db.url to run the repositories over SQL, or
    read it through a DataRepository<Section, int> with the finds you
    need, and write it in one database function (@Procedure)
```

When the build cannot tell the store (see above), the same problem fails
the start, and a write that still reaches the store is refused before any
request. Ways to write an aggregate:

- a database function per change, as `add_instrument` above: one request,
  atomic, under the caller's row-level security (`security invoker`, the
  default of a function), called with `@Procedure`;
- the SQL path (`spring.supabase.db.url`): `save` writes the root and its
  children in one transaction;
- the children as an aggregate of their own: an entity of the children's
  table with its own id and the root's id as a plain column (or an
  `AggregateReference`), in a repository of its own. Each write is then
  its own request, not atomic with the root's.

### DTO projections

A derived find that returns a class of yours (see the data starter's
README for the rules the build checks) asks the REST API only for what
the class takes: its columns, under the names of its properties, and the
columns of the children it takes.

```dart
// What a list of sections shows.
class SectionCard {
  SectionCard(this.name, this.instruments);

  final String name;
  final List<InstrumentName> instruments;
}

class InstrumentName {
  InstrumentName(this.name);

  final String name;
}

abstract interface class SectionCards
    implements DataRepository<Section, int> {
  Future<List<SectionCard>> findAllByOrderByName();

  Future<Page<SectionCard>> findByNameNot(String name, Pageable pageable);
}
```

```text
GET /rest/v1/sections?select=name,instruments:instruments!section_id(name)&instruments.order=position.asc&order=name.asc
```

A property whose column has another name is aliased (`createdAt:created_at`);
a list of children keeps its order by position, though the class does not
take it; a map's key column is read with its children.

### The REST API's own query: `@PostgrestQuery`

A repository method on the REST store can carry the query string of the
REST API itself (PostgREST's syntax), with `:name` where the value of a
parameter goes and `:#{...}` where the value of an expression goes:

```dart
abstract interface class SectionQueries
    implements DataRepository<Section, int> {
  // The sections of these names, with their instruments.
  @PostgrestQuery(
    'select=*,instruments:instruments!section_id(*)'
    '&name=in.:names&order=name.asc',
  )
  Future<List<Section>> named(List<String> names);

  // Each section with only its instruments of one family (an embedded
  // filter), as a class of yours.
  @PostgrestQuery(
    'select=name,instruments:instruments!section_id(name)'
    '&instruments.family=eq.:family&instruments.order=position.asc'
    '&order=name.asc',
  )
  Future<List<SectionCard>> withFamily(String family);

  // One column: a simple value.
  @PostgrestQuery('select=name&id=eq.:id')
  Future<String?> nameOf(int id);

  // No embedding: the store reads the children itself, in one more
  // request for all the sections.
  @PostgrestQuery('id=gt.:after&order=id.asc&limit=20')
  Future<List<Section>> after(int after);

  @PostgrestQuery('name=eq.:name')
  Stream<Section> streamNamed(String name);

  // The sections whose name holds the text: a % or a _ of it is only text.
  @PostgrestQuery('name=ilike.*:text*&order=name.asc')
  Future<List<Section>> nameHolds(String text);

  // Values computed at each call, as in a @Query.
  @PostgrestQuery('name=eq.:#{#name.trim()}&id=gt.:#{#after - 1}')
  Future<List<Section>> trimmed(String name, int after);
}
```

`named(['Strings', 'a,b'])` sends
`select=*,instruments:instruments!section_id(*)&name=in.("Strings","a,b")&order=name.asc`.

- **Where an argument goes.** After an operator (`eq.:title`,
  `not.in.:ids`, `fts(english).:words`), as an item of a list
  (`in.(:a,:b)`, `cs.{:tags}`), or as the whole value of `limit` and
  `offset`. Anywhere else it would be syntax (`title=:title` chooses the
  operator, `or=(:condition)` the condition), so the build refuses it, and
  the name of a query parameter (`:column=eq.1`) too. A `:` after a
  letter, a digit or a `:` is text: an alias (`section:sections`), a time
  (`10:30`), a cast (`::int`).
- **Values.** A value is written as the API reads it: after an operator
  as it is (`eq.Dune`), inside brackets quoted when it is text
  (`in.("a,b")`). A `List` or a `Set` is a list of quoted values, in
  brackets (`in.:names` sends `in.("a","b")`); already in brackets
  (`in.(:names)`, `cs.{:tags}`), the items alone. A null is only allowed
  after `is.` (`is.:value`): `eq.null` would compare with the text
  `null`, so a null there is refused before any request.
- **Patterns.** After `like` and `ilike` an argument is text, not a
  pattern: its `%`, `_` and `\` match themselves and the wildcards are
  the text's, so `name=ilike.*:text*` finds the names that hold the
  argument, whatever it holds. A `*` in the argument is refused
  (`InvalidDataArgumentException`) before any request: the API reads
  every `*` after `like` as a wildcard and has no way to say one as a
  character. After `match` and `imatch` the argument is escaped as a
  regular expression (`name=imatch.^:prefix`: the names that start with
  it), and after `fts` each of its words is quoted, so `fts.:words` finds
  the rows that hold all the words, and a `|` or a `!` of the argument is
  no operator. Wildcards before a place (`*:text`, `%:text`, `^:prefix`)
  go only in the value of a filter: in a group or a list the argument is
  quoted, and the build refuses them there. A pattern the caller writes
  is a derived query's `Like` (`findByNameLike('%str%')`).
- **Expressions.** `:#{...}` is SpEL, as in a `@Query`: the arguments are
  `#name`, `#p0` and `#a0`, a bean is `@name`, `#methodName` is the
  method's name and `#entityName` the entity's table. Bare names come from
  the `EvaluationContextExtension` beans: Spring Security's, which the
  starter brings, gives `authentication` (its name is the user's id),
  `principal` (the `SupabaseUser`) and the functions of `@PreAuthorize`
  (`hasRole('EDITOR')`), read at each call for the user of that call (see
  below). The build compiles what it can into the generated code and
  checks it (a misspelled property fails the build); the rest is
  interpreted at each call. Its value goes where an argument goes, written
  as one. A parameter read only by an expression is used.
- **The entity's table.** `#{#entityName}` in the text is the table of
  the repository's entity (`select=*,parent:#{#entityName}(*)`); any
  other `#{...}` is refused: a value is bound with `:#{...}`.
- **Columns are not values.** A parameter in `select` or `order` (or an
  embedded `instruments.select`) is refused: a parameter may not choose
  what is read.
- **Every parameter is used** (by `:name` or in an expression), every
  `:name` is a parameter, and no parameter is a `Sort`: the order and the
  window are in the text (`order`, `limit`, `offset`), or one `Pageable`
  parameter of a read gives them (see
  [Writes, counts and pages](#writes-counts-and-pages)).
- **Results** are those of a `@Query`: the entity (with its children,
  embedded or read by the store), a class of yours (embedded rows become
  its lists of your classes), one column as a simple value; a `List`, a
  `Set`, a `Stream` or one value, and a `Page` or a `Slice` with a
  `Pageable`.
- **An answer cut** at the API's maximum rows
  (`spring.supabase.db.max-rows`) is read on in windows, up to the text's
  `limit`, as for a derived find.
- **Writes** are `delete: true` and `@PostgrestUpdate`, below; what one
  request cannot do goes into a database function (`@Procedure`).

**The current user** in a query, as in the data starter's `@Query`:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

@Table('notes')
class Note {
  Note({required this.owner, required this.text, this.id});

  @Id()
  int? id;

  String owner;
  String text;
}

abstract interface class Notes implements DataRepository<Note, int> {
  // The notes of the signed-in user.
  @PostgrestQuery('owner=eq.:#{authentication?.name}&order=id.asc')
  Future<List<Note>> mine();

  // An editor reads anyone's notes, anyone else their own.
  @PostgrestQuery(
    "owner=eq.:#{hasRole('EDITOR') ? #owner : authentication?.name}",
  )
  Future<List<Note>> of(String owner);
}
```

`mine()` sends `owner=eq.<the user's id>&order=id.asc` for the user of
each call, never one kept from an earlier call. Without a user,
`authentication?.name` is null, and a null after `eq.` is refused before
any request. The filter only chooses among the rows the project's
row-level security lets the user read: it is no access rule of its own.
What the build compiles and what it interprets:
[the data starter](../spring_boot_starter_data/README.md#the-current-user-and-names-of-your-own-evaluationcontextextension).

Under the annotation, the generated method calls the repository's
operations with a constant `StoreQueryMethod`, which the store runs
(`PostgrestDataStore.runStoreQuery`). The same call without the
generator:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

const _named = StoreQueryMethod(
  'named',
  PostgrestQuery(
    'select=*,instruments:instruments!section_id(*)'
    '&name=in.:names&order=name.asc',
  ),
  store: 'supabase',
  annotationName: 'PostgrestQuery',
  parameters: ['names'],
  element: ClassType<Section>(),
);

@Component()
class SectionReader {
  SectionReader(RepositoryFactory factory)
    : _operations = factory.operations<Section, int>(
        'SectionReader',
        annotations: const [UseStore('supabase')],
        storeQueries: const [_named],
      );

  final RepositoryOperations<Section, int> _operations;

  Future<List<Section>> named(List<String> names) =>
      _operations.storeQuery<List<Section>>(_named, [names]);
}
```

The build checks each text against its method: a `:name` that is no
parameter, a parameter left out, an argument where no value goes or in
`select` or `order`, a `#{...}` other than `#{#entityName}`, an
expression that does not compile, a key given twice, brackets or quotes
left open; and the method itself: `@Query`, `@Procedure`, `@Modifying` or
`@Lock` beside it, a `Page` without a `Pageable`, a repository on another
store, and what [a write](#writes-counts-and-pages) must not do:

```text
Sections.named: @PostgrestQuery names :nams, which is no parameter of the method (its parameters: names)
Sections.named: @PostgrestQuery leaves out the parameter 'names': write :names where its value goes, or remove the parameter
Sections.byName: @PostgrestQuery puts :name where no value goes: an argument is the value after an operator (title=eq.:title) or after the wildcards of a like or a match (title=ilike.*:q*, title=imatch.^:q), an item of a list (id=in.(:ids)), or the limit or the offset
```

The columns and the embedded resources of the text are checked against
the migrations of the package's Supabase project: the nearest
`supabase/` with a `config.toml` (what `supabase init` writes) in the
package's directory or above it, up to the repository's root. Its
`migrations/*.sql` in the order of their names, and its declarative
`schemas/*.sql` when it has them, are read like the migrations of a
`@Query`, with the entities' own columns, and a name none of them has
fails the build, with the close one:

```text
Sections.named: @PostgrestQuery names the column nam, which sections does not have; did you mean 'name'?
Sections.named: @PostgrestQuery embeds instrumentz, which is no table or view the migrations create; did you mean 'instruments'?
```

A function a migration creates is a column of any table (the API's
computed fields). A table no migration creates, known only from an
entity, is checked for close names alone: it may have more columns than
the entity maps. A migration the build cannot read turns the check off,
and the foreign key of an embedding (`instruments!section_id`) is the
API's to check: a name it does not know fails the call with the API's
error, as a `DataAccessException` (see [Errors](#errors)). The build
reads the migrations when it builds the module: after a change of a
migration alone, the check runs again with the next change of the
module's Dart files (or after `dart run build_runner clean`).

### Writes, counts and pages

As Spring Data MongoDB's `@Query(delete = true)`, `count = true`,
`exists = true` and `@Update`, a `@PostgrestQuery` can delete, count or
test the rows its filters match, and a `@PostgrestUpdate` beside it
changes them, each in one request with the same query string:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

enum Priority { low, high }

/// How a ticket is packed: kept in a `jsonb` column.
class Packaging {
  Packaging({required this.box, this.fragile = false});

  String box;
  bool fragile;
}

@Table('tickets')
class Ticket {
  Ticket({
    required this.title,
    this.owner,
    this.priority = Priority.low,
    this.dueAt,
    this.packaging,
    this.id,
  });

  @Id()
  int? id;

  String title;
  String? owner;
  Priority priority;
  DateTime? dueAt;

  @Json()
  Packaging? packaging;
}

/// A change of tickets: every property is written, a null as NULL.
class TicketChange {
  TicketChange({this.owner, this.priority});

  final String? owner;
  final Priority? priority;
}

/// A change that leaves out what is null.
@JsonInclude(JsonInclusion.nonNull)
class TicketEdit {
  TicketEdit({this.title, this.owner});

  final String? title;
  final String? owner;
}

/// One column of the rows a change returns.
class TicketTitle {
  TicketTitle(this.title);

  final String title;
}

@UseStore('supabase')
abstract interface class Tickets implements ListCrudRepository<Ticket, int> {
  // DELETE ?owner=eq.<owner>, Prefer: return=minimal.
  @PostgrestQuery('owner=eq.:owner', delete: true)
  Future<void> dropOf(String owner);

  // The number of rows deleted (Prefer: count=exact).
  @PostgrestQuery('owner=eq.:owner&title=eq.:title', delete: true)
  Future<int> dropTitled(String owner, String title);

  // The rows deleted (Prefer: return=representation); more than one
  // fails, and nothing is deleted.
  @PostgrestQuery('owner=eq.:owner', delete: true, maxAffected: 1)
  Future<List<Ticket>> dropOne(String owner);

  @PostgrestQuery('owner=eq.:owner', count: true)
  Future<int> countOf(String owner);

  @PostgrestQuery('owner=eq.:owner', exists: true)
  Future<bool> hasAny(String owner);

  // PATCH ?id=eq.<id> {"owner": <owner>}: a null argument is NULL.
  @PostgrestUpdate('{"owner": :owner}')
  @PostgrestQuery('id=eq.:id')
  Future<void> assign(int id, String? owner);

  // An enum and a date written as save writes them; the rows changed.
  @PostgrestUpdate('{"priority": :priority, "due_at": :dueAt}')
  @PostgrestQuery('owner=eq.:owner', maxAffected: 20)
  Future<int> reschedule(String owner, Priority priority, DateTime dueAt);

  // A @Json column as JSON; the rows as they are after the change.
  @PostgrestUpdate('{"packaging": :packaging}')
  @PostgrestQuery('id=eq.:id')
  Future<List<Ticket>> repack(int id, Packaging packaging);

  // An expression and a JSON value of the text; select reads the rows
  // changed into a class of yours.
  @PostgrestUpdate('{"title": :#{#title.trim()}, "owner": null}')
  @PostgrestQuery('id=eq.:id&select=title')
  Future<List<TicketTitle>> retitle(int id, String title);

  // A whole object: its properties are the columns.
  @PostgrestUpdate(':change')
  @PostgrestQuery('owner=eq.:owner')
  Future<void> change(String owner, TicketChange change);

  @PostgrestUpdate(':edit')
  @PostgrestQuery('id=eq.:id')
  Future<List<Ticket>> edit(int id, TicketEdit edit);

  // The window and the order of the Pageable; the total by count=exact.
  @PostgrestQuery('owner=eq.:owner')
  Future<Page<Ticket>> pageOf(String owner, Pageable page);

  // One row more than the window tells whether another follows.
  @PostgrestQuery('select=title&owner=eq.:owner')
  Future<Slice<TicketTitle>> titlesOf(String owner, Pageable page);
}

@Service()
class Desk {
  Desk(this.tickets);

  final Tickets tickets;

  Future<void> handOver(String from, String to) async {
    if (await tickets.hasAny(from)) {
      await tickets.change(from, TicketChange(owner: to));
    }
  }

  Future<Page<Ticket>> firstPage(String owner) => tickets.pageOf(
    owner,
    PageRequest.of(0, 20, Sort.by(['dueAt']).descending()),
  );
}
```

- **The result follows the method's type.** A write returns
  `Future<void>` (`Prefer: return=minimal`), `Future<int>` (the number of
  rows, from `Content-Range` of `count=exact`) or `Future<List<T>>` (the
  rows, `return=representation`): the entity, or a class of yours with
  `select`, the one case where a write has a `select`. `count: true`
  returns `Future<int>` (a read of no row with `count=exact`),
  `exists: true` returns `Future<bool>` (a read of at most one id).
- **A write needs a filter**: one without a filter would change every row
  of the table, and fails the build. A write takes no `order`, `limit` or
  `offset`: the REST API leaves them out of a `DELETE` or a `PATCH`
  (PostgREST 16.5, as Supabase runs it), so "the 100 oldest" would be
  every row the filters match; the build refuses them.
- **`maxAffected: n`** sends `Prefer: handling=strict, max-affected=n`:
  when more rows match, the API rolls the write back and the call throws
  an `IncorrectUpdateSemanticsDataAccessException`. Only on a write.
- **The change** is a JSON object of columns and values: a JSON value as
  it is, `:name`, or `:#{...}`. A value is written as `save` writes its
  property (an enum by its name, a date in ISO 8601, a `@Json` property as
  JSON), and always as a JSON value of the body, never as text of the
  request. Or the change is one parameter, `:change`, an object whose
  properties are columns of the entity, by name: a null is written as
  NULL unless `@JsonInclude(JsonInclusion.nonNull)` (on the class or the
  property) leaves it out; an object that leaves every column out is
  refused. An object together with single values (`{"owner": :owner,
  ...:change}`) is not supported: write them in the object.
- **A `Pageable`** in a read gives the order (the id when it has none,
  the columns of its properties otherwise), the offset and the limit; a
  `Page` gets its total from a count of the same filters, a `Slice` reads
  one row more. `order`, `limit` or `offset` in the text beside it fails
  the build. `Pageable.unpaged()` reads every row, without a count.
- **An empty list in a write** (`title=in.(:titles)` with no title) is
  refused before any request (`InvalidDataAccessApiUsageException`): the
  filter would match no row. In a read it reads no row.
- **What a caller passes is data.** An argument or the value of an
  expression is the operand of its operator, quoted inside a list or a
  group, escaped in a pattern, a JSON value in a change: a title
  `x)&id=not.is.null` deletes the row of that title, and no other. Only
  the annotations' text is SpEL, compiled by the build; a value holding
  `#{...}` or `${...}` is text.
- **Row-level security** applies: a write of another user's rows changes
  none of them (`Future<int>` returns 0).

The build checks each write, all problems in one report: a write without
a filter, `count`, `exists`, `delete` and `@PostgrestUpdate` together,
`maxAffected` on a read or below 1, a result its kind cannot give, a
window in a write or beside a `Pageable`, a `select` with an entity
result, a column the entity lacks (with the close one), a parameter or a
property of the change of another type than its column, a change of an
entity with `@Version` (the change cannot raise the version), of a
`@MappedCollection`, a delete of an aggregate, and a `@PostgrestUpdate`
without a `@PostgrestQuery`:

```text
Tickets.dropAll: @PostgrestQuery: delete needs a filter, and the text has none: it would delete every row of the table. Write the filter of the rows to delete (id=eq.:id)
Tickets.rename: @PostgrestUpdate sets the column titel, which Ticket has no property for; did you mean 'title'? (its columns: id, title, owner, priority, due_at, packaging)
Drafts.retitle: @PostgrestUpdate changes Draft, which has @Version (version): the change cannot say version = version + 1, so the optimistic lock would be bypassed. Change it with save, or in a database function called with @Procedure
```

The store checks the same when the repository is created, for a
`StoreQueryMethod` written by hand. Under the annotations, the change is
a part of the method (`parts`) and the `Pageable` is named:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

const _assign = StoreQueryMethod(
  'assign',
  PostgrestQuery('id=eq.:id'),
  store: 'supabase',
  annotationName: 'PostgrestQuery',
  parameters: ['id', 'owner'],
  parts: [PostgrestUpdate('{"owner": :owner}')],
);

const _pageOf = StoreQueryMethod(
  'pageOf',
  PostgrestQuery('owner=eq.:owner'),
  store: 'supabase',
  annotationName: 'PostgrestQuery',
  parameters: ['owner', 'page'],
  shape: QueryShape.page,
  element: ClassType<Ticket>(),
  pageable: 'page',
);

@Component()
class TicketWriter {
  TicketWriter(RepositoryFactory factory)
    : _operations = factory.operations<Ticket, int>(
        'TicketWriter',
        annotations: const [UseStore('supabase')],
        storeQueries: const [_assign, _pageOf],
      );

  final RepositoryOperations<Ticket, int> _operations;

  Future<void> assign(int id, String? owner) =>
      _operations.storeQuery<void>(_assign, [id, owner]);

  Future<Page<Ticket>> pageOf(String owner, Pageable page) =>
      _operations.storeQuery<Page<Ticket>>(_pageOf, [owner, page]);
}
```

### Inserts that skip or merge: `@PostgrestInsert`

One request for many rows, `POST` with `on_conflict=` and
`Prefer: resolution=ignore-duplicates` (the rows already there stay, only
the new ones come back) or `merge-duplicates` (they take the new values).
Each row goes through the steps of an insert (callbacks, auditing, ids,
converters); only the rows written get the `AfterSave` callbacks and
events. An empty list is no request.

```dart
@UseStore('supabase')
abstract interface class Readings
    implements ListCrudRepository<Reading, String> {
  @PostgrestInsert()
  Future<List<Reading>> insertNew(List<Reading> readings);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<int> record(List<Reading> readings);
}

// Without a repository: the postgrestTemplate bean.
Future<List<Reading>> importPage(
  PostgrestTemplate postgrest,
  List<Reading> page,
) => postgrest.insertAll(page, onConflict: ['sensor', 'taken_at']);
```

`onConflict` names columns (empty is the primary key, `ignore` only). The
build refuses, each with its fix: an unknown column (with the closest
name), a merge without `onConflict`, a merge into an entity with
`@Version`, `@CreatedDate` or `@CreatedBy`, or on other columns while the
id is always set, an aggregate root, a wrong parameter or result, and the
annotation beside `@PostgrestQuery`/`@PostgrestUpdate` or off a
repository of the store. A merge into a row the caller's policies do not
let it update fails with a `PermissionDeniedDataAccessException` saying
so. More: [PostgREST inserts](https://farum-azula.org/components/spring-boot-starter-supabase/postgrest-inserts).

### Scrolling: `Window` and `ScrollPosition`

A derived find or a `@PostgrestQuery` that takes a `ScrollPosition`
returns a `Window` (the data starter's scrolling). A keyset window asks for
the rows after the keys of the last one as filters
(`or=(created_at.lt."…",and(created_at.eq."…",id.gt.41))`, text and
dates quoted, numbers and booleans as they are), `order=` with the id last and `limit=` one more than the window;
an offset window asks for `offset=` and `limit=`. A `@PostgrestQuery`
gives the order and the size in its text (`limit` may be a parameter); a
`select=` that names its columns gets those of the keys. A window by a
`Pageable` asks for the page's `order=`, `offset=` and `limit=`; a `Limit`
parameter is `limit=`.

```dart
@UseStore('supabase')
abstract interface class Posts implements ListCrudRepository<Post, int> {
  Future<Window<Post>> findFirst20ByAuthorOrderByCreatedAtDesc(
    String author,
    ScrollPosition position,
  );

  @PostgrestQuery('author=eq.:author&order=created_at.desc&limit=:size')
  Future<Window<Post>> feed(String author, int size, ScrollPosition position);
  Future<Window<Post>> findByAuthor(String author, Pageable page);
}

Stream<Post> everyPost(Posts posts) => WindowIterator.of<Post>(
  (position) => posts.feed('ada', 50, position),
).startingAt(ScrollPosition.keyset());
```

The build refuses, beside the data starter's checks, an `offset` in the
text of a scrolled `@PostgrestQuery`, a text without `order=`, an order
by a nullable column for a keyset scroll, and a `limit` in a text beside a
`Limit` parameter. More:
[farum-azula.org/components/spring-boot-starter-supabase/scrolling](https://farum-azula.org/components/spring-boot-starter-supabase/scrolling)

### Database functions and changes of rows

`@Procedure('name')` of the data starter declares a database function on a
repository method. On the REST store it is one request,
`POST /rest/v1/rpc/<name>` (`rpc` there is the REST API's own path, not
a name of this package), made as the current user, with the method's
parameters as named arguments in snake case:

```dart
abstract interface class Accounts implements CrudRepository<Account, int> {
  // POST /rest/v1/rpc/transfer   {"from_id": 1, "to_id": 2, "amount": 50}
  @Procedure('transfer')
  Future<void> transfer(int fromId, int toId, int amount);

  @Procedure('accounts_over')
  Future<List<Account>> over(int balance);
}
```

The name is a plain identifier (`@Procedure('schema.name')` is refused on this
store); the function's schema is `spring.supabase.db.schema`. Under the
annotation the store calls a function by name
(`store.callFunction('transfer', {'from_id': 1, …})`): a function that
returns rows gives them, a scalar gives one row with one column named
after the function. With `db.url` the same method calls
`select * from "transfer"(…)` in the caller's transaction.

The REST store also reports the changes of its rows, from Realtime, so a
repository on it has the data starter's two kinds of stream methods:

```dart
abstract interface class Todos implements ListCrudRepository<Todo, int> {
  // The open todos of a list, now and after every change.
  Stream<List<Todo>> watchByListIdAndDoneOrderByIdAsc(String listId, bool done);

  // Each insert, update and delete of the todos of a list.
  Stream<RowChange<Todo>> changesByListId(String listId);
}
```

Both subscribe to the whole table, without a filter of Realtime, and
apply the conditions on this side. A subscription with a filter gets no
delete at all (a delete carries only the primary key, which no filter can
test) and no update that takes a row out of the filter, so a watched list
would keep rows that are gone. What follows:

- `changesBy…` gives an insert or an update whose row matches; an update
  whose row does not match as well, since the row may have matched before
  (test `change.row` when only the rows in the condition matter); and
  **every delete of the table, as the id only**: `change.id` is set,
  `row` and `previous` are null. Realtime does not apply row-level
  security to deletes, so these are also ids of rows the user could not
  read.
- `watchBy…` runs its query again after each of those, once per burst of
  changes; its lists are always exactly the rows of the query.
- With `alter table todos replica identity full` Realtime sends the whole
  old row: `previous` is set, and only the updates and deletes of rows
  that matched before (or match now) are left.
- The cost: every change of the table the user may read travels to the
  client, and a watched query also runs after updates and deletes of rows
  it never held. All the streams of one table share one channel. For a
  large, busy table of which a client follows a small part, use
  `realtime.postgresChanges(table:, filter:)` yourself, knowing what a
  filter leaves out.
- A row that is deleted right after it was written may be reported by
  its delete alone: Realtime checks row-level security against the row as
  it is when it reads the change, and a row that is gone cannot be read.

The SQL store reports no changes: with `db.url`, such a repository takes
`@UseStore('supabase')`.

### Errors

Errors are the data starter's `DataAccessException` instances, the same as on the
SQL path:

| Answer | Exception |
|---|---|
| a PostgreSQL code (`23505`, `23503`, `42501`, …) | what the PostgreSQL dialect gives for it: `DuplicateKeyException`, `DataIntegrityViolationException`, `PermissionDeniedDataAccessException`, … |
| `PGRST301`, `PGRST302`, `PGRST303`, or status 401 / 403 | `PermissionDeniedDataAccessException` |
| `PGRST200`, `PGRST202`, `PGRST204`, `PGRST205`, or status 404 | `InvalidDataAccessResourceUsageException` |
| status 409 | `DataIntegrityViolationException` |
| status 500 and above | `DataAccessResourceFailureException` |
| anything else (a filter or a body the API cannot read) | `InvalidDataAccessApiUsageException` |
| no answer | `DataAccessResourceFailureException`; `QueryTimeoutException` for a timeout |
| status 2xx with a body that is not rows: not JSON, no body, JSON of another shape (a page that answered in place of the REST API, a proxy's, a body cut short) | `DataRetrievalFailureException`, never "no row" |

A row that was inserted but may not be read back (the policies allow the
insert and not the select) is a `PermissionDeniedDataAccessException`.

A database function (`@Procedure`, `callFunction`) of no result answers no
body or `null`, which come back as no row; one of a scalar type answers its
value (`42`, `"text"`, `[1, 2]`), which comes back as rows holding the value
under the function's name. Only a body that is not JSON is a
`DataRetrievalFailureException`.

### SQL: `spring.supabase.db.url`

The kind of connection is read from the address and said at startup:

| Address | Kind | Notes |
|---|---|---|
| `db.<ref>.supabase.co:5432` | direct connection | |
| `….pooler.supabase.com:5432` | session pooler | |
| `….pooler.supabase.com:6543` | transaction pooler | a warning at startup: it keeps no session between transactions, so prepared statements, advisory locks and `LISTEN` do not work through it |

`spring.supabase.db.rls: user` (the bean `supabaseRlsSessionHook`, a
`JdbcSessionHook`) makes every transaction, and every statement outside
one, run as the caller, the way the REST API does:

- a signed-in user: the role `authenticated` and the claims of their
  token (`request.jwt.claims`, so `auth.uid()` and `auth.jwt()` work in
  the policies);
- nobody: the role `anon`;
- inside `asServiceRole`: nothing is changed.

In a transaction they are set for that transaction only (`set local`).
Outside one they are set on the connection and reset before it goes back
to the pool; a connection whose reset fails is closed. Only the data
source of `db.url` is touched. Through the transaction pooler `rls: user`
is refused at startup: a role set outside a transaction could be used by
another client's statement.

The database protects the data: row-level security, column privileges,
constraints. The starter only makes sure the database knows who calls.

## Security on a server

On a server (`ModulePlatform.server`: the Dart VM or an AOT executable;
neither a browser build nor a Flutter app has it) the starter
sets the properties of Spring Security's resource server, so
`spring_boot_starter_security` accepts the tokens of the project's Auth
as bearer tokens. It applies when `spring.supabase.url` is set and
`spring.supabase.auth.enabled` is not `false`.

| `spring.security.oauth2.resourceserver.jwt.` | Value |
|---|---|
| `jwk-set-uri` | `<url>/auth/v1/.well-known/jwks.json` |
| `jws-algorithms` | `ES256,RS256` |
| `issuer-uri` | `spring.supabase.auth.issuer`, else `<url>/auth/v1` |
| `audiences` | `authenticated` |
| `required-claims.role` | `authenticated` |
| `require-expiry` | `true` |
| `authorities-claim-expressions` | `[app_metadata][roles]` (SpEL over the claims, Spring Boot 4.1's key) |
| `authority-prefix` | `ROLE_` |

So a token must be signed by one of the project's keys with ES256 or
RS256, carry exactly that issuer, the audience `authenticated`, the
role `authenticated` and an `exp`: a token without one is refused. The anon key and the service role key are signed
tokens too; as bearer tokens they are refused (their role is another).
Roles come from `app_metadata.roles` only, as `ROLE_<role>`:
`user_metadata` is never read, since a user can write it. An anonymous
sign-in (`is_anonymous`) is a user with the role `authenticated` and no
roles. Every token login also gets `FACTOR_BEARER`, Spring Security 7's
factor authority. DPoP-bound tokens are not accepted: DPoP is opt-in, a
chain of your own with `oauth2ResourceServer((s) => s.jwt().dPoP())`.

```dart
@PreAuthorize("hasRole('editor')")
Future<void> publish(Post post) async { ... }
```

**A legacy secret.** A project that still signs its tokens with HS256
sets `spring.supabase.auth.jwt-secret`; the defaults are then
`secret-key` (that secret) and `jws-algorithms=HS256` instead of the key
set, with the same claim checks. Whoever has the secret can sign a token
for any user: on a server only.

**Overriding.** The defaults have the lowest precedence (below the
application's files, above its `defaultProperties`): whatever the
application sets under `spring.security.oauth2.resourceserver.jwt.*`
wins, key by key. An application that reads its authorities from a
claim of its own (`authorities-claim-name` or
`authorities-claim-delimiter`, which Spring Boot refuses next to an
expression) gets no `authorities-claim-expressions` default. The filter
chain is not changed; a chain of your own works as with any resource
server.

## Rate limiting on a server: the database function

A server written with `spring_boot_starter_web` limits its requests with
`spring.web.rate-limit.*` (its
[Rate limiting](../spring_boot_starter_web/README.md#rate-limiting)
section). Where it keeps the buckets depends on how the application
reaches the database:

- **over the REST API** (no `spring.supabase.db.url`; what an edge
  function does): behind one database function, called through
  `/rest/v1/rpc` as the service role (`SupabaseRateLimitStore`;
  `spring.web.rate-limit.store: procedure`). It needs
  `spring.supabase.service-role-key`; the start says so when it is
  missing.
- **over SQL** (`spring.supabase.db.url`): in the same table, with the
  data starter's SQL store (`store: jdbc`).

Both do the whole arithmetic in one statement on the database's clock, so
every server and every function instance shares the limits. The table
and the function come from a migration of the project: the REST API
cannot create them, so the application does not start without them (it
calls the function once at startup and says what to run;
`spring.web.rate-limit.verify-store: false` skips the call). Copy
`lib/sql/rate_limit.sql` of this package
(`package:spring_boot_starter_supabase/sql/rate_limit.sql`) into
`supabase/migrations/`:

```sql
-- The rate limiter's buckets in a Supabase project, for the store that
-- calls a database function through the REST API (SupabaseRateLimitStore,
-- spring.web.rate-limit.store: procedure). Copy it into the project's
-- migrations (supabase/migrations/<timestamp>_rate_limit.sql). To use
-- other names, rename the table and the function here and set
-- spring.supabase.rate-limit.function.
--
-- One row is one bucket; the times are seconds since 1970. Unlogged: a
-- bucket lost in a crash is a full bucket, and counting writes no WAL.
create unlogged table if not exists public.rate_limit (
  key text primary key,
  tokens double precision not null,
  allowed boolean not null,
  updated_at double precision not null,
  expires_at double precision not null
);
create index if not exists rate_limit_expires_at
  on public.rate_limit (expires_at);

-- Closed to the roles of the REST API's users: row-level security with no
-- policy, and no privilege. The service role, which passes row-level
-- security, has the privileges the function needs: the function runs as
-- its caller, so only the service role counts, and nobody else reads or
-- resets a counter.
alter table public.rate_limit enable row level security;
revoke all on table public.rate_limit from public, anon, authenticated;
grant select, insert, update, delete on table public.rate_limit to service_role;

-- Takes p_permits from the bucket of p_key (capacity p_capacity, filled
-- with p_refill_per_second) when they are there, in one statement: the
-- row is locked from the read to the write, so two calls never both get
-- the last permit. The clock is the database's. It runs as its caller
-- (security invoker) on an empty search path.
create or replace function public.rate_limit_acquire(
  p_key text,
  p_capacity double precision,
  p_refill_per_second double precision,
  p_permits double precision default 1
)
returns table (allowed boolean, remaining double precision, retry_after_ms bigint)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_now double precision := extract(epoch from clock_timestamp());
  v_allowed boolean;
  v_tokens double precision;
begin
  if p_key is null
    or coalesce(p_capacity, 0) <= 0
    or coalesce(p_refill_per_second, 0) <= 0
    or coalesce(p_permits, 0) <= 0
  then
    raise exception 'rate_limit_acquire needs a key and a positive capacity, refill and permits'
      using errcode = '22023';
  end if;

  insert into public.rate_limit as b (key, tokens, allowed, updated_at, expires_at)
  values (
    p_key,
    case when p_permits <= p_capacity then p_capacity - p_permits else p_capacity end,
    p_permits <= p_capacity,
    v_now,
    v_now + p_capacity / p_refill_per_second
  )
  on conflict (key) do update set
    tokens = case
      when least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) >= p_permits
      then least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) - p_permits
      else least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second)
    end,
    allowed = least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) >= p_permits,
    updated_at = greatest(b.updated_at, v_now),
    expires_at = greatest(b.updated_at, v_now) + p_capacity / p_refill_per_second
  returning b.allowed, b.tokens into v_allowed, v_tokens;

  -- Now and then, the buckets that are full again go (a key without a
  -- row has a full bucket).
  if random() < 0.001 then
    delete from public.rate_limit as b where b.expires_at < v_now;
  end if;

  return query select
    v_allowed,
    floor(v_tokens),
    case when v_allowed then 0::bigint
      else ceil((p_permits - v_tokens) / p_refill_per_second * 1000)::bigint
    end;
end;
$$;

revoke all on function public.rate_limit_acquire(text, double precision, double precision, double precision)
  from public, anon, authenticated;
grant execute on function public.rate_limit_acquire(text, double precision, double precision, double precision)
  to service_role;
```

The table is `unlogged` and closed to `anon` and `authenticated` (row-level
security without a policy, no privilege), and so is the function: a client
with the anon key or a user's token can neither call it, nor read a
counter, nor reset one. The function runs as its caller (`security
invoker`, an empty `search_path`), and the service role alone has the
table's privileges. To use other names, rename them in the migration and
set `spring.supabase.rate-limit.function`.

A project that applied an earlier copy of this file, whose function was
`security definer`, applies it again (as a new migration): it replaces
the function and grants the table to the service role.

## Locks across servers: `SupabaseLockRegistry`

`spring.task.scheduling.lock.registry: supabase` (the scheduling
starter's locks of `@Scheduled`) puts the locks in a table of the
project: every server and every Edge Function instance shares them, over
the REST API, so it works where SQL does not.

```yaml
spring:
  task:
    scheduling:
      lock:
        enabled: true
        registry: supabase
  supabase:
    service-role-key: ${SUPABASE_SERVICE_ROLE_KEY}
```

Or in code, the same `LockRegistry` for any work one server at a time
should do:

```dart
@Configuration()
class Locks {
  @Bean()
  LockRegistry lockRegistry(
    SupabaseHttp http,
    SupabaseCredentials credentials,
  ) => SupabaseLockRegistry(http: http, credentials: credentials);
}
```

- A lock is a row of `spring_lock` (its key, its holder, the end of its
  lease). Taking and renewing it is one call of a database function
  (`spring_lock_acquire`, `spring_lock_renew`): one statement, atomic,
  on the database's clock, however many servers call at once. Giving it
  up deletes the holder's row only; a holder whose lease ran out and
  another took the lock gets a `LockLostException`.
- Every call is made as the service role, whoever is signed in: the
  start fails naming `spring.supabase.service-role-key` without it.
- The table and the functions come from a migration
  ([the migrations command](#the-migrations-command)); without them the
  first call fails naming the table, the functions and the command.
- In the build only when `registry` is `supabase` and the locks are on.

| Property | Default | Meaning |
|---|---|---|
| `spring.supabase.lock-registry.table` | `spring_lock` | The table of the locks; its functions are `<table>_acquire` and `<table>_renew` |

## Spring AI on the project: sessions and a vector store

The starter keeps two of Spring AI's stores (`spring_boot_starter_ai`) in
the project, over the REST API as the service role, each behind its own
switch and build switch (off, none of its code is in the application).
Their classes are in `package:spring_boot_starter_supabase/ai.dart`;
Spring AI's own types (`Document`, `SearchRequest`, `EmbeddingModel`,
...) in `package:spring_boot_starter_ai/spring_boot_starter_ai.dart`,
which this starter does not re-export.

The AI starter is an optional dependency of this one: an application
that does not list it itself has none of its code (no `ChatClient`, no
tool post-processor, no `spring.ai.*` properties bound). To use the
stores, add it:

```sh
dart pub add spring_boot_starter_ai
```

A store switched on without it fails the build, naming the dependency to
add.

### Sessions: `SupabaseSessionRepository`

```yaml
spring:
  ai:
    session:
      enabled: true
      repository:
        supabase:
          enabled: true
```

```dart
final sessions = SupabaseSessionRepository(
  http: http,
  credentials: credentials,
);
```

- The `SessionRepository` of Spring AI's sessions, in the tables
  `ai_sessions` and `ai_session_events`; the events are written as the
  JDBC repository writes them (the same codec).
- `appendEvents` is one insert: the version every event of the batch
  shares grows by one. A version conflict returns `false` and leaves the
  log as it was; an event id already in a log throws an `ArgumentError`.
  `appendEvent` tries a version conflict again up to three times.
- `findEvents` and `findByMetadata` read page after page
  (`spring.supabase.db.max-rows`), never a cut list; `findByMetadata`
  goes through a GIN index of the metadata's values.
- The expired sessions are deleted by `deleteExpiredSessions`, and by a
  pg_cron job the migration schedules (`cleanup-cron`).

| Property | Default | Meaning |
|---|---|---|
| `spring.ai.session.repository.supabase.enabled` | `false` | The repository, with `spring.ai.session.enabled`; a build switch too |
| `spring.ai.session.repository.supabase.cleanup-cron` | `17 * * * *` | When pg_cron deletes the expired sessions (five cron fields, or `<n> seconds`); `-` for never. Read by the migrations command only: the application schedules nothing |

### Vector store: `SupabaseVectorStore`

```yaml
spring:
  ai:
    model:
      embedding: openai
    vectorstore:
      supabase:
        enabled: true
        dimensions: 1536
```

```dart
final store = SupabaseVectorStore(
  embeddingModel,
  http: http,
  credentials: credentials,
  dimensions: 1536,
);
await store.afterPropertiesSet();
await store.add([
  Document('A harbour town by the sea', metadata: {'year': 2024}),
]);
final found = await store.similaritySearch(
  SearchRequest(
    query: 'coast',
    topK: 4,
    filterExpression: const FilterExpressionTextParser().parse('year >= 2020'),
  ),
);
```

- pgvector: a table with an HNSW index on the cosine distance, and the
  search function `match_<table>`, plain SQL that PostgreSQL inlines into
  the REST API's query, so the limit and the filters reach the index.
  The score is 1 minus the cosine distance.
- `dimensions` is checked at start against the embedding model's; more
  than 2000 (the most an HNSW index of `vector` takes) is a start error.
- Every filter expression (`==`, `!=`, `<`, `<=`, `>`, `>=`, `in`,
  `nin`, `and`, `or`, `not`, nested keys) becomes PostgREST filters, as
  `SimpleVectorStore` reads it; `deleteWhere` takes one too. Text
  compares by the database's collation.
- With a selective filter an HNSW scan may return fewer than `topK`
  documents (pgvector's `hnsw.ef_search`, 40 by default).

In an Edge Function the vectors can come from the Edge Runtime itself:
the AI starter's `SupabaseEmbeddingModel` runs gte-small through
`Supabase.ai`, with no key and no request outside the function, and its
vectors have 384 numbers
([Supabase: gte-small in the Edge Runtime](https://pub.dev/packages/spring_boot_starter_ai#supabase-gte-small-in-the-edge-runtime)):

```yaml
spring:
  ai:
    model:
      embedding: supabase
    vectorstore:
      supabase:
        enabled: true
        dimensions: 384
```

gte-small reads 510 tokens of a text and cuts the rest off (the model
logs a warning naming the documents): split them before `add` with
`TokenTextSplitter(tokenizer: TokenEncoding.bertBaseUncased, chunkSize:
510)`.

| Property | Default | Meaning |
|---|---|---|
| `spring.ai.vectorstore.supabase.enabled` | `false` | The `supabaseVectorStore` bean (a `VectorStore`); a build switch too |
| `spring.ai.vectorstore.supabase.table` | `vector_store` | The table; its search function is `match_<table>` |
| `spring.ai.vectorstore.supabase.dimensions` | the model's | The length of the embeddings, required by the migrations command |
| `spring.ai.vectorstore.supabase.extension-schema` | `extensions` | The schema pgvector is in (Supabase's) |

## The migrations command

The tables and functions of these stores are the project's: the running
application creates nothing, grants nothing and schedules nothing. A
command reads the application's configuration, as the running
application reads it (its `application.yml`, the profiles, the
placeholders of the environment), and writes one migration for what is
switched on:

```bash
dart run spring_boot_starter_supabase:migrations --output supabase/migrations --profiles prod
```

- One idempotent file, `<timestamp>_spring_<features>.sql`, with a
  comment before each part: row-level security on every table and no
  policy, everything revoked from `anon`, `authenticated` and `public`
  and granted to `service_role` only; functions `security invoker`.
- A new file only when the SQL differs from the newest file it wrote,
  always after the newest migration of the directory; run it again
  after a change of the configuration and commit what it writes.
- Then the deploy applies it as any migration (`supabase db push`); the
  command needs no project and no key.

Options: `--output` (the directory, required), `--profiles a,b`,
`--resources` (the configuration, `lib/resources` by default).

## Sign-in in a client application: `SupabaseAuth`

`SupabaseAuth` (the bean `supabaseAuth`, also the application's
`LoginSession`) signs users up and in, keeps the session fresh and across
restarts, and signs them out.

```dart
const log = SpringLog('account');

await auth.signInWithPassword(email: email, password: password);
log.info('signed in as ${auth.user?.email}');
await auth.logout();
```

| Method | What it does |
|---|---|
| `signUp(password:, email: / phone:, data:, redirectTo:)` | Creates a user: signed in, or a confirmation first (a `SupabaseSignInResult`, below) |
| `signInWithPassword(password:, email: / phone:)` | Email or phone and password |
| `signInWithOtp(email: / phone:, createUser:, redirectTo:)` | Sends a one-time code or a magic link; nobody is signed in yet |
| `verifyOtp(token:, type:, email: / phone:)` | Signs in with the code (`SupabaseOtpType`); a `SupabaseSignInResult` |
| `signInWithIdToken(provider:, idToken:, accessToken:, nonce:)` | The ID token of a provider's own SDK (native Google or Apple) |
| `signInWithProvider(provider, scopes:, redirectTo:, queryParameters:)` | Opens the provider's page in the application's `AuthorizationWindow` and exchanges the code (PKCE) |
| `authorizationUrl(provider, …)`, then `completeSignIn(redirect)` | The same for an application that opens the browser itself; `completeSignIn` also finishes the links of the emails (a `SupabaseSignInResult`) |
| `exchangeCode(code)` | Exchanges the code of the login that waits |
| `resetPassword(email, redirectTo:)` | Sends the email; `completeSignIn` signs in, `updateUser(password:)` sets the password |
| `updateUser(email:, password:, data:, redirectTo:)`, `reloadUser()` | Changes or reads again the signed-in user; a new email is confirmed first (below) |
| `refreshSession()`, `accessToken()` | A new pair of tokens now; a token that is not about to expire |
| `restore()` | The session of the last run (it runs by itself at startup) |
| `logout(scope:)` | `local` (default), `global` or `others` (`SupabaseLogoutScope`) |

**Signed in, or a confirmation first.** `signUp`, `verifyOtp` and
`completeSignIn` complete with a `SupabaseSignInResult`, a sealed class of
two: the signed-in user (a `SupabaseAuthenticationToken`), or a
`SupabaseConfirmationRequired` while Auth waits for a confirmation, its
`confirmation` saying which: `SupabaseConfirmation.signUp`, the address or
the phone of a new account, or `SupabaseConfirmation.emailChange`, the other
address of an email change. A `switch` over the result covers both, or does
not compile:

```dart
@Service()
class Registration {
  Registration(this.auth);

  final SupabaseAuth auth;

  Future<String> join(String email, String password) async {
    switch (await auth.signUp(email: email, password: password)) {
      case SupabaseAuthenticationToken(:final principal):
        return 'Welcome, ${principal.email}';
      case SupabaseConfirmationRequired():
        return 'Open the link we sent to $email';
    }
  }
}
```

**An email change** (`updateUser(email:)`) is made once it is confirmed.
With the project's secure email change (Supabase's default) the old address
and the new one each get a link and a code. The first of the two to come
back gives a `SupabaseConfirmationRequired` of
`SupabaseConfirmation.emailChange`, and the session stays as it was; the
second signs the user in with the new address. A code is checked by
`verifyOtp` (`SupabaseOtpType.emailChange`, with the address it was sent
to); a link comes back to `redirectTo` (one of `redirect-urls`, the first
by default) and is finished by `completeSignIn`, with PKCE as every link of
an email. A link Auth refuses (opened a second time, or first by a mail
scanner: a `BadCredentialsException` of `otp_expired`) leaves the verifier
to the link of the other address, which still finishes the change:

```dart
@Service()
class EmailChange {
  EmailChange(this.auth);

  final SupabaseAuth auth;

  Future<SupabaseUser> start(String email) => auth.updateUser(email: email);

  Future<String> confirm(String address, String code) async {
    switch (await auth.verifyOtp(
      email: address,
      token: code,
      type: SupabaseOtpType.emailChange,
    )) {
      case SupabaseAuthenticationToken():
        return 'Your address is ${auth.user?.email}';
      case SupabaseConfirmationRequired():
        return 'Now the code sent to the other address';
    }
  }
}
```

- **One login.** The signed-in user is Spring Security's: a
  `SupabaseAuthenticationToken` in the `SecurityContextHolder` (its name
  is the user's id, its principal the `SupabaseUser`, its authorities
  `ROLE_<role>` for each string of `app_metadata.roles`), an
  `AuthenticationSuccessEvent` at each login and restore, a
  `LogoutSuccessEvent` at `logout`, and `authenticationChanges` at every
  change.
- **The session** is kept in the application's `SecretStore`
  (`persist-session`; in memory without a store bean) and restored at
  startup. Without a network the user is restored all the same and the
  tokens are refreshed at their next use.
- **Refresh.** `accessToken()` refreshes a token that expires within
  `refresh-margin`; however many callers wait, one request is made. With
  `auto-refresh` a timer does it before the expiry. When Auth refuses the
  refresh token (`SupabaseAuth.sessionEndingCodes`) the user is signed
  out; when Auth cannot be reached the session stays and the call fails.
- **Redirects** go only to `spring.supabase.auth.redirect-urls`, exactly
  as written there: any other `redirectTo` is an `ArgumentError` before a
  request is made. The redirect that comes back must be the address that
  was asked for.
- **PKCE (S256).** Providers and email links use it. The verifier never
  leaves the application; for `authorizationUrl` and the email links it
  waits in the `SecretStore`, so the application may be restarted in
  between. One login waits at a time. An email asked for (`signUp`,
  `signInWithOtp`, `resetPassword`, `updateUser(email:)`) keeps its
  verifier after a failure of
  Auth itself or no answer at all, since the email may be on its way;
  only a refusal forgets it.
- **Logout** never depends on the network: the user is signed out here
  first, then the session is revoked at Auth.
- **Errors** are Spring Security's `AuthenticationException` instances with Auth's
  error code (`SupabaseAuthFailure.errorCode`, `statusCode`):
  `BadCredentialsException` (`invalid_credentials`, `otp_expired`, …),
  `DisabledException` (`email_not_confirmed`, …), `LockedException`
  (`user_banned`), `CredentialsExpiredException`
  (`SupabaseSessionExpiredException`: the refresh token was refused),
  `UsernameNotFoundException`, `SupabaseWeakPasswordException`
  (`reasons`), `AuthenticationServiceException`
  (`SupabaseAuthServiceException`: a status of 500 and above, or a
  successful answer that is no answer of Auth, such as a page that
  answered in its place or a body cut short; nobody is signed out because
  of it, and its message names the call, the status, the `Content-Type`
  and the size, never what the body holds). `signUp` gives a
  `SupabaseConfirmationRequired` only for the user to confirm: an answer
  with neither a session nor a user fails. A `SupabaseAuthErrorTranslator` bean gives an error code of
  your project an exception of its own. No answer at all is a
  `SupabaseUnavailableException`. No token, password or code is ever in a
  message or a log.

`signInWithProvider` needs an `AuthorizationWindow` bean
(`spring_boot_starter_flutter_security` declares one); without it, it
throws a `StateError` that names `authorizationUrl` and `completeSignIn`.

**The admin API.** `SupabaseAuthAdmin` (the bean `supabaseAuthAdmin`)
creates, reads, changes and deletes users as the service role
(`createUser`, `user`, `users`, `updateUser`, `deleteUser`). It is only
on a server: its module, `springBootStarterSupabaseAdminAutoConfiguration`,
is `ModulePlatform.server`, so a Flutter app (on a phone, a desktop or the
web) and a browser build have none of its code, and an app cannot be
made to call it. An edge function, compiled with
`-DSPRING_ALL_PLATFORMS=true`, has it. Without `service-role-key` a call
fails before any request. Roles are written there:
`appMetadata: {'roles': ['editor']}`. A page of `users` that is none of
Auth's, or holds anything but users, fails with a
`SupabaseAuthServiceException`, never "no users": a loop over the pages
does not stop early.

Not there: anonymous sign-in, multi-factor authentication, linking
identities, SSO (SAML), inviting users and generating links through the
admin API.

## Realtime

`SupabaseRealtime` (the bean `supabaseRealtime`) gives changes of rows,
messages between clients (Broadcast) and who is online (Presence), as
streams over one WebSocket connection: a Phoenix socket of the WebSocket
starter. The connection opens with the first channel that is used and
closes with the last one that is left.

```dart
@RealtimeChannel('room:{id}', presenceKey: '#{authentication.name}')
abstract interface class Room {
  @Broadcast('cursor')
  Stream<Cursor> cursors(String id);

  @Broadcast('cursor')
  Future<void> moveCursor(String id, Cursor cursor);

  @Presence()
  Stream<List<Member>> members(String id);

  @Presence()
  Future<void> join(String id, Member me);

  @PostgresChanges(table: 'messages', filter: 'room_id=eq.{id}')
  Stream<RealtimeRowChange> messages(String id);
}
```

| Method of a `@RealtimeChannel` interface | What it does |
|---|---|
| `@Broadcast('event') Stream<T> name(...)` | The broadcasts of the other clients, each payload read as `T`; one that cannot be read is an error event, and the stream goes on |
| `@Broadcast('event') Future<void> name(..., payload)` | Sends one; `{}` without a payload parameter |
| `@Presence() Stream<List<T>> name(...)` | Everyone present, now and after each change (`RealtimePresence` gives the key and the reference too) |
| `@Presence() Future<void> name(..., state)` | Makes this client present with the state; without a state parameter, ends its presence |
| `@PostgresChanges(table:, schema:, filter:, kind:) Stream<RealtimeRowChange> name(...)` | The changes of the rows of a table |

The channel's name, its `presenceKey` and a filter take `${property}`,
`{parameter}` and SpEL in `#{...}`; each name that comes out is one
channel, joined when first used and left when its last stream is
cancelled and nothing is tracked. A value put into a filter is one value
(quoted when it has a `,`, `(`, `)`, `{`, `}`, `"` or `\`, or is the
word `null`), never a part of the filter; an empty value is refused,
since a filter of Realtime cannot say it.

In code, `realtime.channel(name, private:, self:, ack:, presenceKey:)`
gives a `RealtimeChannelSession` (`postgresChanges`, `broadcast`,
`events`, `send`, `presence`, `track`, `untrack`, `leave`), and
`realtime.postgresChanges(table:, schema:, filter:, kind:)` the changes
of a table on a channel of their own.

- **Changes of rows** need the table in the publication
  `supabase_realtime`, and the user must be allowed to read the rows.
  `oldRecord` has only the primary key unless the table has
  `replica identity full`. With a `filter`, the server sends no delete
  and no update that takes a row out of the filter; deletes are not
  checked against row-level security (they carry only the key).
- **Tokens.** Every channel is joined with the access token of
  `SupabaseCredentials`. A new token of the same user is sent to the
  joined channels without joining again (a refreshed one at the next
  heartbeat). When another user signs in, or the user signs out, the
  channels are joined again with the new token (the anon key for nobody):
  the streams go on, nothing the server still sent for the user before
  arrives, and a message of that moment is missed. A channel acts as the application itself (its
  login, or the anon key): it never takes the token of a server's
  request. A channel asked inside `asServiceRole` is joined as the
  service role.
- **Reconnection.** After a lost connection every channel is joined
  again, what was tracked is tracked again, and the streams go on. When
  the server ends a channel, its streams get a `RealtimeException` and
  are done.
- **In the repositories.** The REST store reports the changes of its
  rows from Realtime, so a repository has `watch…By` and `changes…By`
  methods with entities ([Data](#database-functions-and-changes-of-rows)).

The wire format is `1.0.0` (JSON text). Realtime's binary broadcasts
(`vsn` 2.0.0) are not read. There is no REST fallback for a broadcast:
`send` joins the channel.

## Storage

`StorageTemplate` (the bean `storageTemplate`) reads and writes objects
as the current user, so the policies on `storage.objects` decide what a
call may do.

```dart
await storage.upload('avatars', 'u1/avatar.png', bytes,
    contentType: 'image/png', upsert: true);
final link = await storage.signedUrl('avatars', 'u1/avatar.png');
final settings = await storage.read<Settings>('config', 'app.json');
```

| Method | What it does |
|---|---|
| `upload(bucket, path, content, contentType:, upsert:, cacheControl:)` | Bytes, a `String` (UTF-8) or a `Stream<List<int>>` |
| `download(bucket, path)`, `downloadBytes(bucket, path)` | The bytes as they arrive; the whole object |
| `read<T>(bucket, path)`, `store(bucket, path, value, upsert:)` | JSON through the `ObjectMapper`; `read` gives `null` for no object |
| `publicUrl(bucket, path, download:)` | The address in a public bucket; nothing is asked of Storage |
| `signedUrl(bucket, path, expiresIn:)`, `signedUploadUrl(bucket, path)` | An address that reads, or takes one upload, without a token |
| `list(bucket, prefix:, limit:, offset:, sortBy:, descending:, search:)` | The objects and folders directly under a prefix |
| `delete`, `deleteAll`, `move`, `copy`, `exists`, `info` | |
| `buckets()`, `bucket(id)`, `createBucket`, `updateBucket`, `emptyBucket`, `deleteBucket` | Buckets; with `asServiceRole()` |
| `asServiceRole()` | The same template with every call as the service role |

A declared bucket keeps the paths of a bucket in one place, and its bean
takes AOP like any other (`@PreAuthorize`, `@Cacheable`):

```dart
@StorageBucket('avatars')
abstract interface class Avatars {
  @Upload('#{authentication.name}/avatar.png', upsert: true)
  Future<void> put(Uint8List bytes);

  @Download('{userId}/avatar.png')
  Stream<List<int>> get(String userId);

  @SignedUrl('{userId}/avatar.png', expiresIn: Duration(minutes: 5))
  Future<Uri> link(String userId);

  @PublicUrl('{userId}/avatar.png')
  Uri publicLink(String userId);

  @StorageObject('{userId}/settings.json')
  Future<Settings?> settings(String userId);

  @StorageObject('{userId}/settings.json')
  Future<void> saveSettings(String userId, Settings settings);

  @DeleteObject('{userId}/avatar.png')
  Future<void> remove(String userId);
}
```

| Annotation | The method |
|---|---|
| `@Upload(path, contentType:, upsert:, cacheControl:)` | takes the content (`Uint8List`, `List<int>`, `Stream<List<int>>` or `String`; the parameter the path does not use, or the one marked `@RequestBody()`) and returns `Future<void>` |
| `@Download(path)` | returns `Stream<List<int>>`, `Future<Uint8List>` or `Future<Uint8List?>` (`null` for no object) |
| `@SignedUrl(path, expiresIn:)` | returns `Future<Uri>` or `Future<String>` |
| `@PublicUrl(path, download:)` | returns `Uri` or `String` |
| `@StorageObject(path, upsert:)` | reads JSON when it returns a value, writes it when it takes one and returns `Future<void>` |
| `@DeleteObject(path)` | returns `Future<void>`; nothing there is no error |

**Path rules.** A path takes `${property}` from the configuration,
`{name}` from the method's parameter of that name, and SpEL in `#{...}`
(the parameters as `#name`, `authentication` and `principal` as in
`@PreAuthorize`, beans as `@name`, the names of the application's
`EvaluationContextExtension` beans). The build compiles each `#{...}` it
can to Dart with the method's types, so a misspelt parameter or member is
a build error; the rest, and a compiled one that throws, is interpreted at
each call. What a parameter or an expression
gives is one segment of the path: a value with a `/`, a `\`, a control
character, `.`, `..` or nothing in it is refused, so a call never leaves
its folder. `StorageTemplate` checks again: a path with an empty, `.` or
`..` segment is an `ArgumentError`. A wrongly declared interface stops
the start, with every problem of the interface in one message.

**Errors** are `StorageException` instances (a `SupabaseException`):
`StorageObjectNotFoundException` (or the caller may not see it),
`StorageObjectAlreadyExistsException`,
`StoragePermissionDeniedException`, `StorageObjectTooLargeException`. A
successful answer that is no answer of Storage (a page that answered in
its place, a proxy's, a body cut short, JSON of another shape) is a
`StorageException` that names the call, the status, the `Content-Type`
and the size, never what the body holds: never "no objects", "it
exists" or, for a write, "done".

An upload is read whole before it is sent, a stream too. There is no
resumable upload (TUS).

**Objects as resources.** A `supabase-storage:<bucket>/<path>` location
is an object of Storage, wherever a location is read: `@Value` with a
`Resource` parameter, `context.getResource(...)`, a WebAssembly module of
`spring_ffi_core`.

```yaml
spring:
  ffi:
    modules:
      thumbnails:
        location: supabase-storage:modules/thumbnails.wasm
        sha256: 9f2c...
```

The object is downloaded when it is read: as the service role when
`spring.supabase.service-role-key` is set, otherwise with the caller's
credentials. `exists()` is always `true`; a missing object fails the
read. `spring.supabase.storage.locations.enabled: false` in the
configuration without a profile leaves the resolver out of the build.

## Edge Functions

```dart
@EdgeFunctions()
abstract interface class Functions {
  @EdgeFunction('send-invite')
  Future<InviteResult> sendInvite(@RequestBody() Invite invite);

  @EdgeFunction('stats', method: HttpMethod.get)
  Future<Map<String, Object?>> stats(@RequestParam('from') String from);

  @EdgeFunction('reports/{year}', method: HttpMethod.get)
  Future<String> report(@PathVariable() int year);
}

@SpringBootApplication()
@ImportHttpServices(group: EdgeFunctions.group, types: [Functions])
void main(List<String> args) => runApplication(args);
```

An `@EdgeFunctions` interface is an HTTP service interface of the
RestClient starter, imported into the group `supabase-functions`
(`EdgeFunctions.group`; `@ImportHttpServices` goes on the application,
its `main`, a `@Configuration()` class or a `@ComponentScan` variable).
The generator writes its bean as direct `RestClient` calls, and the
starter points the group at `<spring.supabase.url>/functions/v1` with the
key and the token of `SupabaseCredentials` (the bean
`edgeFunctionsGroupConfigurer`). Parameters (`@RequestBody`,
`@RequestParam`, `@RequestHeader`, `@PathVariable`, `@CookieValue`),
results and errors are those of HTTP service interfaces: an error status
is a `RestClientResponseException` (`HttpClientErrorException` for a 4xx,
`HttpServerErrorException` for a 5xx, with the status and the body), no
answer a `ResourceAccessException`. A method without an exchange
annotation, or an interface no `@ImportHttpServices` imports, fails the
build.

What a function may answer:

| The method returns | The answer is |
|---|---|
| `Future<T>` (a class, a `Map`, a `List`), `Future<String>` | JSON, or text |
| `Future<Uint8List>` | a file, read whole |
| `EventStream<T>` | server-sent events, as they arrive |
| `Stream<List<int>>` | the body as it arrives, whatever its content type |
| `Future<ResponseEntity<T>>` | the status, the headers and the body |
| `Future<void>` | the status only |

```dart
@EdgeFunction('progress', method: HttpMethod.get)
EventStream<Map<String, Object?>> progress();

@EdgeFunction('export', method: HttpMethod.get)
Future<Uint8List> export();

@EdgeFunction('export', method: HttpMethod.get)
Stream<List<int>> exportStream();
```

A request body is read whole before it is sent.

- A function's name takes `${property}` and `{name}` filled by a
  `@PathVariable()` parameter; it takes no SpEL. `@GetExchange` and the
  other exchange annotations work on its methods too, relative to
  `/functions/v1`.
- The method is `POST` unless `method:` says otherwise.
- A call is limited as a whole by `spring.supabase.functions.timeout`,
  else `spring.supabase.timeout`, and by the `RequestDeadline` of the code
  that calls (a server's `server.request-timeout`), the earlier of them.
  The group's other settings are
  `spring.http.serviceclient.supabase-functions.*`.
- It never follows a redirect, which could carry the token to another
  host, and the key and the token go to the project's address only (a
  whole URL of another host in `@EdgeFunction` fails the call with a
  `StateError`). `spring.supabase.functions.region` is sent as
  `x-region`.
- Nothing is retried by default. `@Retryable` on a method retries it
  (with `spring.resilience.enabled: true`), or an
  `EdgeFunctionsGroupConfigurer` bean of the application's with a
  `RetryTemplate` retries every call as its policy allows: no answer (no
  connection, a timeout), or an error status with `Retry-After`, after
  the pause the server asked for; never another error status, and never a
  retry whose pause would end after the call's time limit.

  ```dart
  @Bean()
  EdgeFunctionsGroupConfigurer edgeFunctionsGroupConfigurer(
    SupabaseHttp http,
  ) => EdgeFunctionsGroupConfigurer(
    http: http,
    retryTemplate: RetryTemplate(
      retryPolicy: RetryPolicy.builder()
          .maxRetries(2)
          .delay(const Duration(milliseconds: 150))
          .build(),
    ),
  );
  ```
- Each call is an `Observation` named `supabase.functions`, with the
  function's name.

## Scheduling on Supabase

An Edge Function lives as long as a request: a `@Scheduled` method's
timer never fires between requests. With `pg-cron`, the database's
pg_cron calls the function at each time of each method instead:

```yaml
# lib/resources/application.yml (no profile: the build reads it)
spring:
  supabase:
    scheduling:
      mode: pg-cron
      secret: ${SPRING_SCHEDULE_SECRET}   # 32 characters or more
  task:
    scheduling:
      lock:
        enabled: true
        registry: supabase                # shared by every instance
```

```dart
@Component()
class ReportJobs {
  @Scheduled(cron: '0 0 3 * * *')         // pg_cron: 0 3 * * *, in UTC
  Future<void> nightly() => sendDigest();
}
```

```sh
dart run build_runner build
dart run spring_boot_starter_supabase:schedules \
  --function reports --profiles prod --output ../supabase/migrations
```

- The command reads the methods from `lib/spring_gen/spring_metadata.json`
  of the application and of the dependencies whose auto-configuration
  modules its build keeps, so a library's `@Scheduled` gets its job too,
  and resolves their `${...}` with `lib/resources` and the profiles given,
  as the function would. It writes
  `<time>_spring_schedules_reports.sql` only when the schedules changed
  since the last file it wrote; the file enables pg_cron, pg_net and
  pgcrypto, schedules a job `reports.<task>` per method, and unschedules
  the jobs of `reports` whose methods are gone. Running it again changes
  nothing. `--server <name>` is for a server instead of a function (no
  anon key).
- The deploy applies it with the other migrations and puts three secrets
  into Vault, which the jobs read by name (the file has no value, and
  says how): `spring_schedule_reports_url`
  (`https://<ref>.supabase.co/functions/v1/reports`),
  `spring_schedule_reports_secret` (the function's
  `spring.supabase.scheduling.secret`) and
  `spring_schedule_reports_anon_key`.
- Each call is `POST /_spring/scheduled/<task>` with the slot (the minute,
  or the second, it stands for) and the HMAC-SHA256 of the task and the
  slot under the secret, computed in the database: the secret never
  travels. The function answers 202 at once and runs the method in the
  background (`EdgeRuntime.waitUntil`); a call without a valid signature,
  for an unknown task, or for a slot older than `window`, is answered 404.
- Each slot runs once, on whichever instance gets the call: the run takes
  the slot's lock in the `LockRegistry` and never gives it back, so a call
  sent again runs nothing; then the task's lock, so a run never overlaps
  the one before (that slot is skipped, logged). The slot's lock lasts
  until the slot is older than `window` on an instance whose clock is
  behind by `clock-skew`. The start fails without a shared registry
  (`memory`, or a `DefaultLockRegistry` bean of the application's, holds
  in one instance only), without the secret, or with a `TaskScheduler` of
  the application's own.
- The gateway: the legacy anon key (a JWT) passes `verify_jwt = true`. A
  publishable key (`sb_publishable_...`) does not: give the function
  `verify_jwt = false` (`[functions.reports]` in `supabase/config.toml`);
  the start warns about it. The function checks each call's signature
  itself.
- After the deploy, `SUPABASE_ACCESS_TOKEN=... dart run
  spring_boot_starter_supabase:schedules --function reports --check
  --project-ref <ref>` lists the jobs, their last runs and the status of
  pg_net's last answers through the Management API (read-only queries;
  the token is never printed; no answer's content), and explains a 401 of
  the gateway or a 404 of the function. pg_net keeps no address with an
  answer, so those are of every call pg_net made in the project.

What pg_cron runs: a cron with second 0 (`0 */5 * * * *` is
`*/5 * * * *`; names as numbers; `L` alone in the day of month is `$`), a
`fixedRate` of 1 to 59 seconds, or of minutes that divide an hour or hours
that divide a day, all in UTC. pg_cron has no `L-n`, `W`, `nL`, `#`, no
`fixedDelay` or `initialDelay`, and takes a day matching either day field
where Spring wants both; such a `@Scheduled` fails the build (a literal
one, the application's and those of the dependencies whose
auto-configuration modules the build keeps, a starter's own for its
`example/`) or the start and the command
(one with `${...}`), naming the method and what to write instead. A `fixedRate` runs at the clock's multiples
(`*/10 * * * *`), not counted from the start. A run still has the
function's wall-clock limit.

The running application never changes the database's setup: no
`cron.schedule`, no Vault write, no grant. Everything is in the migration
and the deploy. With Spring Security on the server, permit
`/_spring/scheduled/**` and leave it out of CSRF
(`csrf((c) => c.ignoringRequestMatchers('/_spring/scheduled/**'))`): the
signature is the check.

## Caches

With row-level security one call answers differently per user. A cache
key made of the arguments alone would hand one user's rows to another. So
with this starter every cache key carries who the call was made as
(`anon`, `user:<id>`, `service`), with nothing to write in `@Cacheable`:

```dart
@Cacheable('todos')                      // one entry per caller and list
Future<List<Todo>> open(String listId) => todos.findByListId(listId);

@Cacheable('todos', key: '#listId')      // an explicit key is kept apart per caller too
Future<List<Todo>> again(String listId) => todos.findByListId(listId);
```

- `SupabaseKeyGenerator` (the bean `supabaseKeyGenerator`) is the default
  `KeyGenerator`: who calls, plus the arguments.
- `SupabaseCacheResolver` (the bean `supabaseCacheResolver`) is the
  default `CacheResolver`: an explicit `key:` goes past any key
  generator, so the caches it gives add the caller to such a key. No key
  is scoped twice.
- A cache named in `spring.supabase.cache.shared` has the same entries
  for everyone.
- `clear` (`@CacheEvict(allEntries: true)`) empties a cache for every
  caller.

Both come from the starter's `CachingConfigurer`
(`supabaseCachingConfigurer`), which steps back for a `CachingConfigurer`
of the application; such an application names the generator where it
wants it (`keyGenerator: 'supabaseKeyGenerator'`).

A repository method whose query reads the user in an expression
(`@PostgrestQuery('owner=eq.:#{authentication?.name}')`) and that a
`@Cacheable` or `@CachePut` caches with neither a key that reads the user
nor a named `keyGenerator` or `cacheResolver` fails the build (the data
starter's check: the build does not see which `CachingConfigurer` the
application ends up with, nor the caches of `spring.supabase.cache.shared`).
Name the starter's generator on it, or read the user in the key:

```dart
@Cacheable('todos', keyGenerator: 'supabaseKeyGenerator')
@PostgrestQuery('owner=eq.:#{authentication?.name}')
Future<List<Todo>> findMine();
```

## Tests

A test needs no project: the starter talks through the application's
`HttpTransport` (under its `RestClient`) and `WebSocketTransport` beans,
and the test starter
has fakes of both (`MockHttpTransport`, `MockWebSocketTransport` in
`package:spring_boot_starter_test/spring_boot_starter_test.dart`).

```dart
final transport = MockHttpTransport();
final properties = SupabaseProperties()
  ..url = 'https://abcd.supabase.co'
  ..anonKey = 'anon-key';
final storage = StorageTemplate(
  http: SupabaseHttp(
    properties: properties,
    transport: transport,
    credentials: DefaultSupabaseCredentials(
      properties: properties,
      authentication: () => null,
    ),
  ),
  mapper: ObjectMapper(),
);

transport
    .when(HttpMethod.post, '/storage/v1/object/avatars/u1/a b.png')
    .respond(200, json: {'Key': 'avatars/u1/a b.png'});
await storage.upload('avatars', 'u1/a b.png', Uint8List.fromList([1, 2, 3]),
    contentType: 'image/png', upsert: true);

final request = transport.requests.single;
expect('${request.url}',
    'https://abcd.supabase.co/storage/v1/object/avatars/u1/a%20b.png');
expect(request.headers['apikey'], 'anon-key');
expect(request.headers['Authorization'], 'Bearer anon-key');
```

That test builds the template by hand, without a context. An
application test starts the application and replaces its
`httpTransport` bean with the fake. As functions, with `springBootTest`:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // the generated springApplication

void main() {
  final transport = MockHttpTransport();
  final app = springBootTest(
    springApplication,
    properties: {
      'spring.supabase.url': 'https://abcd.supabase.co',
      'spring.supabase.anon-key': 'anon-key',
    },
    overrides: [BeanOverride<HttpTransport>(transport, name: 'httpTransport')],
  );

  test('a cover goes to Storage with the anon key', () async {
    transport
        .when(HttpMethod.post, '/storage/v1/object/covers/dune.png')
        .respond(200, json: {'Key': 'covers/dune.png'});
    await app.getBean<StorageTemplate>().upload('covers', 'dune.png', const [1, 2, 3]);
    expect(transport.lastRequest.headers['Authorization'], 'Bearer anon-key');
  });
}
```

The same as a test class; the `@TestBean` field replaces the bean:

```dart
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/covers.test.spring.dart'; // generated from test/covers_test.dart

@SpringBootTest(properties: {
  'spring.supabase.url': 'https://abcd.supabase.co',
  'spring.supabase.anon-key': 'anon-key',
})
class CoversTest {
  @TestBean(name: 'httpTransport')
  final transport = MockHttpTransport();

  @Autowired()
  late StorageTemplate storage;

  @Test()
  Future<void> aCoverGoesToStorageWithTheAnonKey() async {
    transport
        .when(HttpMethod.post, '/storage/v1/object/covers/dune.png')
        .respond(200, json: {'Key': 'covers/dune.png'});
    await storage.upload('covers', 'dune.png', const [1, 2, 3]);
    expect(transport.lastRequest.headers['Authorization'], 'Bearer anon-key');
  }
}

void main() => runSpringTests();
```

The package's own tests have levels, by the tags of its `dart_test.yaml`:

| Level | Tag | What | Needs |
|---|---|---|---|
| 1 | `supabase` (every test file has it) | filters, the Phoenix protocol against a fake server, Storage, Auth and functions against a fake HTTP transport, token checks, path segments, cache keys | nothing |
| 2, 3 | `supabase-docker` | the SQL path; the REST store against a real PostgREST | PostgreSQL (and PostgREST) in containers; skipped without Docker, a failure with `CONTAINERS_REQUIRED=true` |
| 4 | `supabase-stack` | what only the real services answer | the whole of Supabase, given by `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` and `SUPABASE_DB_URL`; skipped without them |

```bash
dart test --exclude-tags "supabase-docker || supabase-stack"   # level 1
dart test --tags supabase-docker                               # levels 2 and 3
dart test --tags supabase-stack                                # level 4
```

The levels run in a pipeline of their own
(`.github/workflows/supabase.yml`), not in the main one: levels 1 to 3 in
the jobs `unit` and `containers`, level 4 (`test/stack_*_test.dart`, the
Supabase CLI's configuration in `test/stack/`) in the job `stack`, against
the Supabase CLI's local stack, and in `hosted`, against a hosted project
when its address and keys are in the repository's secrets.

## An example

[`example/supabase`](https://github.com/farum-azula/spring_core_dart/tree/main/example/supabase)
is a todo list on one project: a Flutter app (sign-in and sign-up, a live
list from a watched query, an avatar in Storage, an Edge Function) and a
server (the project's tokens as bearer tokens, SQL with transactions as
the caller, a role check, a signed URL), with the project for the
Supabase CLI and tests of both, without a project and against one.

## Not there yet

- **A `SupabaseContainer`** for an application's tests.
- **Streamed uploads** and resumable uploads (TUS): an upload is read
  whole before it is sent.
- **`save` of an aggregate (`@MappedCollection`) on the REST store**: it
  is written in a database function (see
  [Aggregates](#aggregates-mappedcollection)).
- **SpEL in `@EdgeFunction` names.**
- **A warning in the build's log** for a key in a Flutter app: the
  warning is at startup only.
- **The data path in the actuator's `info`**, and Realtime channels in
  the task manager.
- **Entities checked against the project's schema** at build time, and
  the foreign key of each embedding of a `@PostgrestQuery` with them (its
  columns and resources are checked).

## Differences from Supabase's own packages

| `supabase_flutter` | Here |
|---|---|
| `Supabase.initialize(url:, anonKey:)` | `spring.supabase.url`, `spring.supabase.anon-key` |
| `supabase.from('todos').select().eq('done', false)` | a repository method, `findByDone(false)`; there is no query builder |
| `supabase.rpc('name', params: …)` | a repository method with `@Procedure('name')` |
| `supabase.from('todos').stream(primaryKey: ['id'])` | a repository method `watch…By`, a `Stream<List<Todo>>` kept up to date |
| `supabase.auth.signInWithPassword(…)` | `SupabaseAuth.signInWithPassword(…)`; the user is Spring Security's `Authentication` |
| `supabase.auth.onAuthStateChange` | `LoginSession.authenticationChanges`, `AuthenticationSuccessEvent`, `LogoutSuccessEvent` |
| `supabase.storage.from('avatars').upload(…)` | `StorageTemplate`, or a `@StorageBucket` interface |
| `supabase.functions.invoke('name')` | an `@EdgeFunctions` interface (an HTTP service interface) |
| `supabase.channel('room')…subscribe()` | `SupabaseRealtime.channel('room')` or a `@RealtimeChannel` interface: streams, joined while used, no `subscribe()` |
| `AuthException`, `PostgrestException`, `StorageException` | Spring Security's `AuthenticationException` instances, the data starter's `DataAccessException` instances, `StorageException` |

- **Its own client**: none of Supabase's packages; the HTTP transport,
  the WebSocket transport, the JSON mapper, the logs and the observations
  are the application's.
- **One session**: Spring Security's. `@PreAuthorize`, the security
  context and every call to Supabase see the same user.
- **On a server too**: a request's bearer token is passed on to the
  database, and the resource server's settings come with the starter.
- **Cache keys carry the caller**, by default.
