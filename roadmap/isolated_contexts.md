# Isolated contexts: beans in worker isolates, and a supervisor

**Status: an idea, not planned** (the owner, 11 December 2026). Nothing
here is scheduled; it is written down so that the design is not lost.
Spring has no counterpart: a JVM shares one heap between its threads.

Neighbours: Spring Cloud solves the same problems between services over a
network (discovery, load balancing, circuit breakers, restarts by the
platform); Spring Modulith splits one application into modules with
checked boundaries that talk through events, in one heap; Erlang/OTP is
the closest model (processes without shared memory, messages only,
supervisors that restart what failed). Here: isolates as such processes,
the primary isolate as their supervisor, boundaries enforced by memory,
the protocol generated and checked at build time.

## The problem

`IsolateTaskExecutor.submitWith(fn, arg)` runs a top-level or static
function in a pool of isolates. A bean method cannot go there: an isolate
shares no memory, so the bean would have to be copied, and a bean that
holds a repository, a client, a socket or a timer cannot be copied (and a
copy's changes would be lost). An annotation that "moves a method to an
isolate" therefore only works for beans without resources, which is
`submitWith` behind an annotation.

## Calls, not copies: a context in each worker isolate

1. **The worker isolate starts its own context.** `Isolate.spawn` passes a
   message, and isolates of one group run the same program, so a function
   reference crosses: the web server's isolate pool already sends
   `ApplicationLaunch` (the generated `() => springApplication` and
   property overrides) and each isolate calls `launch.start(...)`. A worker
   creates its own beans (its own database pool, its own clients): nothing
   with a resource is copied.
2. **What it starts**, from the simplest to the most precise:
   - the same application with its own properties (a `worker` profile,
     `spring.main.web-application-type: none`): the conditions
     (`@Profile`, `@ConditionalOnProperty`) leave out what it does not need;
   - lazy initialization in the worker: only the beans it is asked for and
     their dependencies are created;
   - a generated module: the build knows the bean graph, takes the closure
     of the isolated beans' dependencies and the auto-configurations they
     need, and writes a module with only those. A dependency that cannot
     start in a worker (the server, UI) is a build error.
3. **A sealed protocol per isolated bean, generated.** Each method becomes
   a message class (`SummarizeCall(csv)`), the replies are `Done(id, value)`
   and `Failed(id, error, stack)`. The bean's proxy in the calling isolate
   sends the call to the worker's port and completes the `Future` from the
   reply; the worker's dispatcher is a generated exhaustive `switch` on the
   sealed type that calls its own instance of the bean. No reflection;
   the arguments and the result are checked at build time to cross a port.

```dart
@Service()
@Isolated()
class Reports {
  Reports(this.store);
  final ReportStore store;

  Future<Summary> summarize(String csv) async =>
      store.save(Summary.parse(csv));
}
```

Limits: the state of such a bean is per isolate (each worker has its own
instance), so it should be stateless; each worker pays for its context
(memory, start time), so it pays off for heavy work. Where there are no
isolates (a browser, an edge function compiled to JS or wasm) the proxy
calls the method in place.

## The supervisor

The primary isolate as the supervisor of the contexts (the name is
Erlang/OTP's), the way a cluster's control plane runs workloads (only the
parts that make sense in one process):

- **Desired state:** "N workers of the payments context, M of the storage
  context", from configuration; the supervisor starts and keeps them.
- **Health and restarts:** `Isolate.ping` for liveness, `onExit` and
  `onError` ports to notice a crash, a restart with back-off, a drain
  before a stop (requests finish, `@PreDestroy` runs), rolling restarts.
- **Routing:** the supervisor knows each context's ports and hands the
  callers' proxies a route; the load of each worker (`IsolateLoads`)
  chooses among replicas.
- **Separation of concerns and secrets:** the database credentials exist
  only in the database context, the payment keys only in the payments
  context. Another context cannot reach an object it was never sent, so a
  flaw in one context does not hand over the others' secrets.
- **Quotas:** per context, the number of workers, the queue length, the
  calls in flight, timeouts; refusal and back-pressure when exceeded.

## What the Dart VM lets us control

- Yes: how many isolates run (each a unit of concurrency on the VM's
  thread pool), queues and concurrency per context, timeouts, `pause` /
  `resume` / `kill`, liveness, restarts.
- No per-isolate CPU or memory limits: there is no API for a CPU share or
  a priority, and isolates started with `Isolate.spawn` share the heap and
  the garbage collector of their group. `Isolate.spawnUri` gives a
  separate group but is not available in AOT executables and sends only
  plain messages.
- Isolation inside one process is a capability boundary, not an operating
  system one: Dart code cannot reach another isolate's objects, but
  `dart:ffi` in the same process can read its memory. Hard limits (cgroups,
  memory caps) and a real security boundary need a context in another
  process (`Process.start` of the same executable in a worker mode, the
  same protocol over a socket), which the supervisor could also run.

  Where a process can be started: a server and a desktop application
  (`dart:io`'s `Process.start(Platform.resolvedExecutable, ['--worker',
  'payments'])`, `main` choosing the context by the argument, the calls
  serialized over stdin/stdout or a Unix socket since objects do not cross
  processes). Not on iOS (the sandbox forbids it), not in a browser or an
  edge function; on Android only as a workaround. A worker does not die
  with its parent by itself (it should end when its stdin closes), and its
  limits are set by the system (`systemd-run -p MemoryMax=...`, `prlimit`,
  cgroups on Linux). On phones and in browsers only isolates remain, with
  their capability boundary.

## What it gives

- A failure stays in its context: a crash, or code that blocks its event
  loop, stops one context; the others (the server's answers, a Flutter
  app's frames) go on, and the supervisor restarts it.
- A smaller blast radius: a secret exists only in the context that needs
  it, and a flaw elsewhere cannot reach objects it was never sent.
- Parallelism without `submitWith` at every call, where isolates exist
  (servers, desktop, mobile).
- Resources by context: workers, queues and calls in flight per context,
  so a slow context does not take the others' share.
- Boundaries that hold: the build checks what crosses them, and a context
  can later move to another process or service with the same protocol.

## What it costs

- Memory: each worker has its own context, beans and caches.
- Connections multiply: a database pool per worker (workers x pool size).
- Every call between contexts is a message and a copy (a serialization
  between processes); a chatty interface becomes slow, so the methods
  must be coarse.
- No shared state: in-memory caches and sessions are per worker (the same
  open question as balancing `server.isolates`), and a transaction does
  not span contexts (an outbox or a saga instead).
- One heap per group: an out-of-memory error ends the whole process, and
  the garbage collector's pauses are shared.
- Harder debugging: stack traces and traces must follow the messages.
- A start per worker (a context each).
- Where there are no isolates (a browser, an edge function) a context runs
  in place, with one instance instead of one per worker: the tests must
  cover both.
- A large piece of work: the generated protocol and modules, the
  supervisor, the misuse checks, the combinations' tests, the language
  server, the debug tools and the docs.
