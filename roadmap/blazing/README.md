# Blazing: where the framework gets faster, and where it does not

The owner, 25 December 2026: the framework and above all the code it
generates are written for the most speed they can have. A limit elsewhere
(the HTTP server of `dart:io`, a database) is no reason to leave our part
slow. This folder says what is changed, what is left alone, and the numbers
behind both.

| File | Subject | Decision |
|---|---|---|
| [in_memory_store.md](in_memory_store.md) | `InMemoryDataStore` | rewritten: typed columns, indexes |
| [bean_container.md](bean_container.md) | bean lookups and the start | an index by type; slots from the generator |
| [generator.md](generator.md) | routes, JSON, AOP, queries | written directly, without maps and argument lists |
| [cache.md](cache.md) | `InMemoryCache` | its layout stays as it is |
| [shared_memory.md](shared_memory.md) | native memory shared by isolates | rules against false sharing, for the isolate executor and FFI |

The AI starter (vectors, embeddings, token counting) gets a file of its own
when its turn comes.

## Rules

- **Measure, change, measure again.** A change without a better number is
  not kept. Its benchmark stays in the package's `benchmark/`.
- **Look for repeated work first.** The large gains below come from work
  done once instead of for every row, route or type. The layout of the data
  comes after that.
- **Structure of arrays where a loop reads one or two fields of very many
  elements.** Not for a lookup by key, and not for tens of elements.
- **Behaviour stays.** The existing tests pass unchanged; a faster path
  that cannot do a case hands it to the general one.
- **Generated code may be long, not unreadable.** The speed comes from
  fewer objects and direct calls, and names cost nothing.

## Structure of arrays, measured

`price * quantity` summed over all elements, nanoseconds per element:

| Elements | Objects | Objects in mixed order | Arrays | Arrays with SIMD |
|---|---|---|---|---|
| 40 | 0.77 | 0.79 | 0.78 | 0.40 |
| 1,000 | 0.65 | 0.65 | 0.71 | 0.35 |
| 100,000 | 0.67 | 0.72 | 0.70 | 0.35 |
| 4,000,000 | 0.72 | 4.21 | 0.69 | 0.37 |

Arrays win when the objects no longer fit into the processor's cache and
are read in another order than they were created in, and when the loop can
use SIMD. They also win earlier when the objects are wide and the loop needs
one field: 1.7 times for one column of 100,000 books
([in_memory_store.md](in_memory_store.md)).

## Order of work

Repeated work in the runtime comes first: it needs no new layout and no
generator, and every application gains.

1. The first steps of the store: stop at the first match, answer by id from
   the map, no text for a log that is off.
2. The path of a request split once, routes in a tree, the found route kept
   for the request.
3. The container's index by type.
4. JSON without a text for the path of every value, and the properties of a
   class prepared once.
5. Typed columns and indexes in the store.
6. The generated code, after the generator's new structure.

## About the numbers

25 December 2026, Apple M5, `dart compile exe`, medians, with other
programs running on the machine. "Now" is the framework's own code.
"Prototype" is a small program that does only the case measured, so the
real change will gain less. The prototypes were not kept; every change here
starts from a benchmark in the repository. Two exist:
`spring_boot_starter_web/benchmark/routing_benchmark.dart` for routes and
`spring_core_dart/benchmark/proxy_invoker_benchmark.dart` for AOP. The
store, the container and the writing of JSON need one.
