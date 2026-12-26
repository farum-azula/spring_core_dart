# The bean container: an index by type, slots from the generator

An application can have thousands of beans: its own, the starters', and a
generated definition for each. The container was measured with up to 11,000
beans of as many classes, three in four with one dependency on another
bean.

## Now

| Beans | Start | One `getBeansOfType` of a new type, measured alone |
|---|---|---|
| 100 | 2.4 ms | 2 µs |
| 300 | 3.3 ms | 17 µs |
| 1,000 | 10 ms | 43 µs |
| 3,000 | 50 ms | 89 µs |
| 11,000 | 585 ms | 329 µs |

The start grows with the square of the number of beans. The first lookup of
a type passes over every definition
(`DefaultListableBeanFactory._definitionsOf`) and keeps the answer, and the
number of types asked grows with the number of beans. Inside the start the
loop is warm, and one pass over 11,000 definitions takes about 0.08 ms.

The same question answered with one index built beforehand (a map from a
type to its definitions, filled in one pass):

| Beans | Types asked | A pass per type | One index |
|---|---|---|---|
| 300 | 115 | 0.20 ms | 0.01 ms |
| 1,000 | 383 | 2.2 ms | 0.05 ms |
| 3,000 | 1,149 | 20 ms | 0.16 ms |
| 11,000 | 4,211 | 322 ms | 0.59 ms |

So the passes explain 322 of the 585 ms. With 11,000 beans that all depended
on one type the start took 21 ms, so the rest also comes with the number of
types; what it is, the benchmark of step 1 has to show.

For an application of today's size (the web starter's test application has
77 definitions and starts in 12 ms) the index gains little. It decides how
far an application can grow.

After the start:

| Call | Time |
|---|---|
| `getBeanByName` | 31 ns |
| `getBean<T>()` | 113 ns |
| `beanDefinitionNames`, 11,000 beans | 85 µs, a copy of all names each time |

## More repeated work, read in the code and not measured

- Each registration clears every answer by type, so
  `@ConditionalOnMissingBean` and the other conditions on beans pass over
  all definitions again. The measured graph had no conditions.
- Each injection point is resolved twice: by the check of the graph, which
  throws the answer away, and when the bean is created.
- While an advisor's own dependencies are created, the list of advisors is
  built again for each of those beans, with a pass over all definitions.
- Every bean, also every new prototype, is matched against every advisor
  and method, and a name pattern makes a new `RegExp` each time.
- Every published event sorts a copy of all listeners and asks each one
  whether it supports the event. This one is paid after the start too.

## Steps

1. A benchmark in `spring_core_dart/benchmark/`: the start and the lookups
   at 100, 1,000 and 11,000 beans, with conditions, an aspect and events.
2. **The index by type** in the container, updated at each registration, not
   thrown away: conditions ask between registrations. What is derived from
   it changes with it. The order stays: definitions in the order of
   registration, a replaced one at its old place, registered singletons
   last. `Object` is every bean. A created `SmartFactoryBean` can serve types
   it did not declare, so those factories are asked apart and merged at
   their place.
3. **Work done once**: the bean chosen by the check of the graph is kept for
   its creation; the advisors of a definition are kept while the list of
   advisors is the same; the listeners stay sorted until one is added or
   removed.
4. **`beanDefinitionNames`** as one unmodifiable list, replaced by a new one
   when a definition changes. Not a live view: a post-processor may register
   definitions while it walks the names. Under a millisecond in all, so not
   first.
5. **Slots from the generator.** The build can number the application's own
   unconditional singletons and write a dependency between two of them as
   the read of a list element. Overrides in tests, conditions, definitions
   added or changed at run time, other scopes and the starters' beans take
   the general way. The call must still create a bean that does not exist
   yet, record the dependency (the order of destruction and of `Lifecycle`
   beans reads it) and name the injection point in an error.
6. **The graph checked by the build**, with item 4 of
   [generated_code_performance.md](../generated_code_performance.md): missing
   beans, ambiguity and cycles among the application's own unconditional
   beans. The start still checks `@Value` placeholders, conditional beans,
   starters and a parent context. The order in which beans are created and
   destroyed stays.
7. **The definitions themselves.** Creating the 11,000 objects took about
   40 ms, before the start measured above. Each one copies ten collections,
   also empty and constant ones; not copying them for generated definitions
   is to be measured. Constant definitions are not possible as the class is:
   a `BeanFactoryPostProcessor` may change some of its fields.

## Not planned

- **Definitions as a structure of arrays.** One pass over 11,000 beans takes
  0.08 ms. The cost is the number of passes, and the index removes them.
- **Fewer `is` checks per bean** (`Lifecycle`, `DisposableBean` and the
  like). They looked expensive in a profile of `dart run`; compiled, one
  kind of check over 11,000 beans takes 0.08 ms.
