import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// What an insert of [PostgrestInsert] does with a row whose key
/// (`PostgrestInsert.onConflict`) is already in the table.
///
/// Spring (Java): none; Spring Data MongoDB's `insert` fails on a
/// duplicate and its `upsert` merges.
enum Duplicates {
  /// The row already there stays as it is and the new one is left out
  /// (`Prefer: resolution=ignore-duplicates`, `ON CONFLICT DO NOTHING`):
  /// only the rows inserted come back.
  ignore,

  /// The row already there takes the values of the new one, every column
  /// sent (`Prefer: resolution=merge-duplicates`,
  /// `ON CONFLICT DO UPDATE`): every row comes back, inserted or merged.
  /// The caller needs a policy of update on the rows already there.
  merge,
}

/// A repository method that inserts its one parameter, an entity or a
/// `List` (an `Iterable`) of them, in one request of the database's REST
/// API, skipping or merging the rows whose key is already there:
/// `POST /rest/v1/<table>?on_conflict=<columns>` with a JSON array of the
/// rows and `Prefer: resolution=ignore-duplicates` or
/// `resolution=merge-duplicates`. The rows are one statement: all of them
/// are written, or none.
///
/// ```dart
/// @UseStore('supabase')
/// abstract interface class Readings
///     implements CrudRepository<Reading, String> {
///   // A page from the source: the readings already there are skipped,
///   // the new ones come back.
///   @PostgrestInsert()
///   Future<List<Reading>> insertNew(List<Reading> readings);
///
///   // A sensor reads once at a time: a reading of a time already read
///   // is skipped, whatever its id.
///   @PostgrestInsert(onConflict: ['sensor', 'taken_at'])
///   Future<int> insertTaken(List<Reading> readings);
///
///   // Corrections: the row already there takes the new values.
///   @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
///   Future<List<Reading>> record(List<Reading> readings);
///
///   // One reading: null when it was already there.
///   @PostgrestInsert()
///   Future<Reading?> insertOne(Reading reading);
/// }
/// ```
///
/// Each row is what `insert` writes: it goes through the steps of an
/// insert (the entity callbacks and events, the auditing, the id of a
/// `@Sequence`), an id left null is the database's to give, a `@Version`
/// starts at its first value, an enum is its name, a `DateTime` is in
/// UTC, a `@Json` property its JSON. Only the rows written get the
/// `AfterSave` event and callbacks. No row is no request.
///
/// **Results.** For a list: `Future<void>`, `Future<List<T>>` (the rows
/// written) or `Future<int>` (how many). For one entity: `Future<void>`,
/// `Future<T?>` (null when it was not written) or `Future<bool>`. Every
/// form asks for the rows written (`Prefer: return=representation`), the
/// steps after the write need them, `Future<void>` too: an answer with no
/// body (a proxy that drops it) fails with a
/// `DataRetrievalFailureException`.
///
/// **[onConflict]** names the columns of the key the rows are told apart
/// by, as the keys of a `@PostgrestUpdate` do: a unique constraint or the
/// primary key of the table must be on exactly them. Empty, it is the
/// primary key (the REST API's own default), with [Duplicates.ignore]
/// only: a merge names its key. A row that is already there by another
/// unique key of the table is no duplicate: the insert fails with a
/// `DuplicateKeyException` (and so may two writers of the same new rows
/// at once, when the table has a second unique key).
///
/// The build refuses, each with the fix: a column the entity does not
/// have (with the closest one), a merge without [onConflict], a merge into
/// an entity with `@Version` (the merge cannot raise the version), with
/// `@CreatedDate` or `@CreatedBy` (the merge would overwrite when and by
/// whom the row already there was created), an aggregate root with a
/// `@MappedCollection`, a parameter or a result it cannot take or give,
/// and the annotation beside `@PostgrestQuery`, `@Query` or `@Procedure`,
/// on a repository of another store or outside a repository.
///
/// Spring (Java): none for a repository; Spring Data MongoDB's
/// `MongoTemplate.insert` and `upsert`, and `BulkOperations` for many
/// documents, are the closest.
@QueryAnnotation('supabase', inserts: true)
class PostgrestInsert {
  /// An insert that does [duplicates] with a row whose [onConflict]
  /// columns are already in the table.
  const PostgrestInsert({
    this.onConflict = const [],
    this.duplicates = Duplicates.ignore,
  });

  /// The columns of the key a row already there is found by
  /// (`on_conflict=`); empty for the primary key.
  final List<String> onConflict;

  /// What is done with a row already there.
  final Duplicates duplicates;
}
