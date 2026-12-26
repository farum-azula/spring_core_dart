# The cache: its layout stays

`InMemoryCache` (`spring_boot_starter_cache`) keeps a `HashMap` of entries,
linked in a ring from the least to the most recently used one.

A prototype kept the same data in parallel arrays: open addressing over
`Int32List`, the ring in two more, the time of writing in an `Int64List`.
Nanoseconds per hit, `int` keys:

| Entries | Now, no limits | Now, time to live and `maxSize` | Arrays, the same limits | A bare `HashMap` |
|---|---|---|---|---|
| 1,000 | 11 | 29 | 32 | 5 |
| 100,000 | 29 | 52 | 51 | 9 |
| 1,000,000 | 77 | 121 | 157 | 11 |

With `String` keys the arrays were about a tenth faster up to 100,000
entries (33 against 37, 63 against 70) and slower at 1,000,000 (235 against
171).

## Why it is left alone

- A cache finds one entry by its key. Arrays help a loop that reads many
  elements in a row, and there is no such loop here.
- A hit reads the key, the value, the time and both links of one entry. In
  one object they lie together; in five arrays each is another place in
  memory. Moving the entry to the end of the ring then writes to its
  neighbours, which are other places in both layouts.
- A read of the cache costs tens of nanoseconds up to 100,000 entries. A
  whole `@Cacheable` hit costs several times that
  (`benchmark/cache_hit_benchmark.dart`): the proxy, the interceptor and the
  key, not the layout.
- What a cache saves, a query or an HTTP call, costs from microseconds to
  milliseconds.

## What may still be tried

Small changes that keep the layout, each only with a benchmark:

- a cache without `maxSize`, which is the default, still moves the entry to
  the end of the ring on every hit, though only a full cache uses that
  order; skipping it saves writes to up to three other entries;
- reading the clock costs a part of the difference between the two "now"
  columns; a hit could use a time read once for several calls;
- the sweep of expired entries reads every entry's time. It is the one loop
  over the whole cache, and it runs rarely.
