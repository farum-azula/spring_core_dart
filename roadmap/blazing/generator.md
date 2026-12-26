# Generated code: written directly

The build knows the routes, the types, the advice and the queries. What it
knows, it writes as plain code; the general path of the runtime stays for
what is added at run time.

The new structure of the generator comes first
([generator_rewrite.md](../generator_rewrite.md)), with its output
unchanged. Every item here is then a processor of its own and a change of
the output of its own, with a benchmark. The wider plan for size and
incremental builds is
[generated_code_performance.md](../generated_code_performance.md).

## Where a request spends its time

A `GET` that answers a short text, 41 routes, 32 connections:

| | Processor time per request | Requests per second |
|---|---|---|
| a bare `dart:io` server | 20 µs | about 71,000 |
| `spring_boot_starter_web` | 34 µs | about 37,000 |

By a profile of `dart run`, so the shares are approximate: the search of the
route 14 %, reading the head of the request 12–17 %, writing the response
about 22 % (much of it is `dart:io`'s own), the dispatcher and the handler's
own code 1–3 % each. Fewer layers would gain little; the work inside them is
what costs.

## Items

| Item | Now | Prototype |
|---|---|---|
| the route of a request, 40 routes | 5.4 µs | 0.024 µs |
| 20 objects to JSON | 14–20 µs | 3.1 µs |
| a call through an AOP proxy, with one interceptor | 33–45 ns | not measured |

1. **Routes.** The router asks every pattern in turn, and each one splits
   and decodes the same path again.
   - First, in the runtime: the split path is a value kept with the request,
     as Spring's `PathContainer`, and the patterns are a tree of segments.
     Interceptors, CORS rules, resource handlers, the rate limiter and the
     security rules match paths as well and share the value.
   - The found route is kept for the request too: with the security
     starter's `CorsFilter` the whole search runs twice today. The dispatcher
     can keep it, so the security packages stay untouched.
   - Then the generator writes the comparison for routes without a `${...}`
     placeholder; the others are known only at the start.
   - Every mapping that matches must be found, in today's order, not only
     the first: the method, `consumes`, `produces`, headers and version, and
     the 405 with its `Allow`, are decided among all of them.
   - The prototype read neither percent-encoded segments nor matrix
     parameters; those go to the general path.
2. **JSON.** Now an object becomes a map, the map a string, the string
   bytes. The time in the table is Dart's own way through `toJson()`;
   `ObjectMapper` is still to be measured.
   - First, in the runtime: `ObjectMapper` builds the text of the path of
     every value it writes, with a regular expression for each property,
     and only an exception reads it. It also decides again for every object
     which properties are written. The text can be made when it is asked
     for, and the list of properties prepared once per class.
   - `Introspector.findIntrospection` passes over all registered classes
     for an object of an unregistered subclass; the answer can be kept by
     type.
   - Then the generator writes the fields of an `@Introspected` class into a
     byte buffer, and is measured against the improved mapper.
   - Views, custom serializers and a mapper with other settings than the
     code was written for (naming, inclusion, order, dates, time zone) take
     the general path, as do `@JsonUnwrapped`, `@JsonAnyGetter`,
     `@JsonValue` and `@JsonTypeInfo` until the generator writes them. The
     check for cycles and the limit of nesting stay.
3. **AOP.** A chain known at the build is written out: open the transaction,
   call the method. Now each advised call makes a list of arguments and a
   closure, copies the list and makes an invocation object per interceptor.
   A method that returns a `Future`, as every `@Transactional` one does, also
   runs in a new zone: 206 ns for an awaited call with one interceptor. The
   zone is what gives `AopContext.currentProxy()` and lets a bean's call to
   itself skip the advice, and both must stay. Advisors added at run time
   keep the generic invoker.
4. **Queries of the in-memory store.** A derived query
   (`findByTitleAndYear`) becomes a loop over typed columns
   ([in_memory_store.md](in_memory_store.md)). `@Query` is SQL, which this
   store refuses at the start.
5. **Beans.** Slots and the check of the graph
   ([bean_container.md](bean_container.md)).

## Functions or classes

A method of a class and a top-level function compile to the same call:
2.2–3.1 ns in two runs, the difference within the noise. A function kept in
a variable took 4.7–5.0 ns, because the compiler cannot see what is called.
So generated code calls by name and passes closures only where the target is
not known.
