# The in-memory data store: rewritten

`InMemoryDataStore` (`spring_boot_starter_data`,
`lib/src/store/in_memory_data_store.dart`) answers the repositories when no
database is configured: tests, demos, small applications.

## Now

A row is a `StoredAggregate` with a `Map<String, Object?>` of its columns;
a table is a map of rows by id. Every condition reads its column from that
map by name and compares two values of unknown type.

Microseconds per call, a `Book` with 12 columns:

| Rows | Call | Now | Prototype | How the prototype does it |
|---|---|---|---|---|
| 1,000 | `findById` | 1.06 | 0.011 | row number by id, columns |
| 1,000 | find by title | 43.9 | 0.82 | pass over a column |
| 1,000 | count by year | 43.1 | 0.59 | pass over an `Int64List` |
| 1,000 | first 20 by price | 380 | 2.2 | the 20 smallest, no sort |
| 100,000 | `findById` | 1.16 | 0.017 | row number by id, columns |
| 100,000 | find by title | 4,584 | 109 | pass over a column |
| 100,000 | find by title | 4,584 | 0.011 | index |
| 100,000 | count by year | 4,610 | 53 | pass over an `Int64List` |
| 100,000 | first 20 by price | 104,434 | 118 | the 20 smallest, no sort |

A pass over typed objects took 88 microseconds where the `Int64List` took
53. So most of the gain is the types and the indexes, and the arrays add
1.7 times at 100,000 rows and nothing at 1,000.

The prototype filled three of the columns when it made a `Book`, returned no
`Future`, and knew no transactions, nulls or child tables.

## Why it is worth it

- The cost grows with the table. Every query but `findById` pays it, and so
  do an insert or update of an entity with a unique constraint and a delete
  of an aggregate that others reference.
- The loops are the kind arrays are good at: one column, all rows.
- The generator knows every column's type, so nothing has to be found out
  at run time.

## Steps

1. A benchmark of the store in `benchmark/`: the calls of the table above,
   `saveAll` with a unique column, and a delete of referenced rows.
2. Repeated work, without a new layout:
   - every query first copies the whole table into a list (`_rows`); a pass
     needs a copy only where rows are held across an `await`;
   - `exists` collects all matching rows; it can stop at the first one;
   - `count` collects the rows it counts; without a condition the size of
     the table answers it, with the transaction's own writes added;
   - `existsById` and `findAllById` pass over the table, though the rows are
     in a map by id;
   - `find` with a limit and no sort tests every row; it can stop after
     `offset + limit` matches;
   - `find` with a sort and a limit sorts every matching row; it needs the
     first `offset + limit`, equal keys in the table's order;
   - the text of the `debug` log is built for every call, with the log off.

   `distinct` removes duplicates after the sort and before the limit, and a
   read with `skipLocked` goes past locked rows, so those two keep the full
   way.
3. Indexes from what the entity already says: `@Unique`,
   `@UniqueConstraint` and references to other tables. They serve the
   queries, the check of a unique constraint and the delete actions. An
   index on any other column needs an annotation that does not exist yet,
   and it would mean the schema of the SQL stores too: a decision of its
   own.
4. Typed columns: `Int64List` for `int`, `Float64List` for `double`, bits for
   `bool`, a list of strings for text and enums, microseconds with the UTC
   flag for `DateTime`, and a bit set for nulls. `BigInt`, bytes, collections
   and JSON trees stay in a list of objects. The rows of children live
   inside their root today and need a decision of their own.
5. Conditions compiled by the generator against the columns
   ([generator.md](generator.md)).

On the web compiled to JavaScript there is no `Int64List`, so an integer
column is a plain list there.

## Must stay

Transactions, savepoints and row locks, optimistic locking, unique
constraints, foreign keys with their delete actions, insertion order without
a sort, the order of nulls, `distinct`, copies of binary values, and the
stream of changes with the row before and after each commit.

A row that was read stays as it was, also when it is changed or removed
later and across an `await`: `deleteWhereAndReturn` and the locking reads
rely on it.

The store's tests pass unchanged. There is none for the copies of binary
values; it is written first.
