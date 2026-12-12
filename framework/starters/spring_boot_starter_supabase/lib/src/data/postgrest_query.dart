import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// A repository method that runs on the rows of the database's REST API
/// (PostgREST) with the API's own query string: the columns, the rows of
/// other tables embedded through their foreign keys, the filters, the
/// order and the window, as `GET /rest/v1/<table>` of the repository's
/// entity reads them. It is to the `supabase` store what `@Query` is to
/// SQL, and as Spring Data MongoDB's `@Query` it also counts ([count]),
/// tells whether a row matches ([exists]), removes the rows its filters
/// match ([delete]) or, with [PostgrestUpdate], changes them.
///
/// ```dart
/// @Repository()
/// abstract interface class InstrumentRepository
///     implements CrudRepository<Instrument, int> {
///   @PostgrestQuery(
///     'select=id,name,section:sections!section_id(name)'
///     '&section_id=eq.:section&order=name.asc',
///   )
///   Future<List<InstrumentCard>> bySection(int section);
///
///   @PostgrestQuery('section_id=eq.:section', count: true)
///   Future<int> countInSection(int section);
///
///   @PostgrestQuery('retired=is.true', delete: true)
///   Future<int> deleteRetired();
/// }
///
/// class InstrumentCard {
///   InstrumentCard(this.id, this.name, this.section);
///
///   final int id;
///   final String name;
///   final SectionName section;
/// }
///
/// class SectionName {
///   SectionName(this.name);
///
///   final String name;
/// }
/// ```
///
/// The text is written as the API reads it, without the `?` and not
/// percent-encoded: the store encodes it. A `&` always separates two
/// parameters, so text with one in it is passed as an argument.
///
/// **Parameters.** `:name` is the argument of the method's parameter
/// `name`, put where a value goes: after an operator (`title=eq.:title`),
/// in a logical group (`or=(title.eq.:title,tag.eq.:tag)`), as `limit` and
/// `offset`. An argument is always data, never syntax: text in a group or
/// a list is quoted, so a comma or a parenthesis in it stays text.
///
/// - A collection is a list: `id=in.:ids` gives `id=in.(1,2,3)`. Inside
///   the brackets the text writes (`in.(:ids)`, `tags=cs.{:tags}` for an
///   array) it gives its items.
/// - A null goes only after `is.` (`archived_at=is.:archivedAt`): anywhere
///   else it is refused, since `eq.null` compares with the text `null`.
/// - After `like` and `ilike` an argument is text, not a pattern: its `%`,
///   `_` and `\` match themselves, and the wildcards are the text's
///   (`title=ilike.*:q*` finds the titles that hold the argument). A `*` in
///   it is refused with an `InvalidDataArgumentException`: the API reads
///   every `*` there as a wildcard and has no way to say one as a
///   character. A pattern the caller writes is a derived query's `Like`.
/// - After `match` and `imatch` an argument is a regular expression that
///   matches only itself (`name=imatch.^:prefix`: the names that start
///   with it), and after `fts` each of its words is a word to find, never
///   an operator.
/// - Wildcards before a place (`*:q`, `%:q`, `^:q`) go only in the value
///   of a filter: in a group or a list the argument is quoted, and the
///   build refuses them there.
/// - `select` and `order` name columns, and an argument is no column: a
///   parameter in them is refused.
/// - Every `:name` names a parameter, and every parameter is used (in the
///   text or in the [PostgrestUpdate]): else the build fails, naming the
///   method, as Spring Data's named parameters do.
///
/// **A read** returns the rows as the rows of a `@Query` are read:
///
/// - the entity, with the children of its `@MappedCollection`s: embedded
///   under the name of the property
///   (`select=*,lines:order_lines!order_id(*)`), or, when the text does
///   not embed them, read for all the rows at once, one more request per
///   collection;
/// - a class of the application by the names of its properties, as a DTO
///   projection: an embedded row (a foreign key of this table) is a class,
///   embedded rows (a foreign key to this table) a `List` of it;
/// - a simple type (`String`, `int`, ...) from the single column.
///
/// It returns a `Future` of a `List`, a `Set`, one result (`T?`, or `T`
/// that fails when there is none), or a `Stream`. The window is the
/// text's (`limit=:size&offset=:offset`), or a `Pageable` parameter's: it
/// adds its order, its offset and its limit, a `Page` gets its total from
/// a count of the same filters (`Prefer: count=exact`) and a `Slice` reads
/// one row more, as a derived find does. `limit`, `offset` or `order` in
/// the text beside a `Pageable` is a build error. An answer the API cuts
/// at its most rows (`spring.supabase.db.max-rows`) is read on, as a
/// derived find is, up to the window's `limit` when it has one.
///
/// **[count]** returns `Future<int>`: the rows the filters match, from a
/// read of no row with `Prefer: count=exact`. **[exists]** returns
/// `Future<bool>`: whether a row matches, from a read of at most one.
/// Neither takes an order or a window.
///
/// **A write** ([delete], or a [PostgrestUpdate] on the method) changes
/// the rows the filters match, in one request (`DELETE` or `PATCH` with
/// the same query string). It needs a filter: a write of every row of a
/// table is refused by the build. Its result follows the method's type:
///
/// - `Future<void>`: nothing comes back (`Prefer: return=minimal`);
/// - `Future<int>`: the number of rows changed (`count=exact`);
/// - `Future<List<T>>`: the rows (`return=representation`), the entity as
///   it was removed or as it is after the change, or a DTO, the one case
///   where a write may have a `select`.
///
/// A write takes no `order`, `limit` or `offset`, a build error: the REST
/// API leaves them out of a `DELETE` or a `PATCH` (PostgREST 16.5, as
/// Supabase runs it), so "the 100 oldest" would be every row the filters
/// match. [maxAffected] bounds a write instead: when more rows match, the
/// request fails and nothing is changed.
///
/// What the REST API cannot do in one request stays out of reach: a delete
/// of an aggregate root, or a change of its `@MappedCollection` (the root
/// and its children change together, in a transaction; a change of the
/// root's own columns is one request and builds), an expression in a change
/// (`count = count + 1`), several statements in one transaction. Those go
/// into a database function called with `@Procedure`, or the SQL path
/// (`spring.supabase.db.url`).
///
/// It runs only on the `supabase` store: a repository on another one (the
/// SQL store of `spring.supabase.db.url`) fails the build, naming the
/// method.
///
/// Spring (Java): the `@Query` of a store module, as Spring Data
/// MongoDB's `@Query` (with its `count`, `exists` and `delete`) holds a
/// query in MongoDB's own language.
@QueryAnnotation('supabase')
class PostgrestQuery {
  /// The query string [value] (`select=*&title=eq.:title`): a read, or
  /// with [count], [exists] or [delete] (one of them) a count, a test or a
  /// removal of the rows it matches. [maxAffected] bounds a write.
  const PostgrestQuery(
    this.value, {
    this.count = false,
    this.exists = false,
    this.delete = false,
    this.maxAffected,
  });

  /// The query string, as the REST API reads it.
  final String value;

  /// Counts the rows the filters match: the method returns `Future<int>`.
  final bool count;

  /// Tells whether a row matches the filters: the method returns
  /// `Future<bool>`.
  final bool exists;

  /// Removes the rows the filters match (`DELETE`), as Spring Data
  /// MongoDB's `@Query(delete = true)` does: the method returns
  /// `Future<void>`, `Future<int>` or `Future<List<T>>`.
  final bool delete;

  /// The most rows a write ([delete], [PostgrestUpdate]) may change, null
  /// for no bound: a change that touches more is rolled back and fails
  /// with an `IncorrectUpdateSemanticsDataAccessException`
  /// (`Prefer: max-affected=n, handling=strict`, PostgREST 12). Only on a
  /// write.
  final int? maxAffected;
}

/// The change of the rows a [PostgrestQuery] on the same method matches:
/// a `PATCH` with a JSON body, the columns and their new values, as
/// Spring Data MongoDB's `@Update` changes the documents of its `@Query`.
///
/// ```dart
/// @UseStore('supabase')
/// abstract interface class Notes implements CrudRepository<Note, int> {
///   @PostgrestUpdate('{"pinned": false, "updated_at": :#{@clock.now()}}')
///   @PostgrestQuery('owner_id=eq.:ownerId&pinned=is.true')
///   Future<int> unpinAll(String ownerId);
///
///   @PostgrestUpdate(':patch')
///   @PostgrestQuery('id=eq.:id')
///   Future<void> edit(int id, NotePatch patch);
/// }
///
/// @JsonInclude(JsonInclusion.nonNull)
/// class NotePatch {
///   NotePatch({this.title, this.body});
///
///   final String? title;
///   final String? body;
/// }
/// ```
///
/// The text is one of two:
///
/// - **a JSON object**, its keys columns of the entity's table, its values
///   JSON (`false`, `"draft"`, `{"theme": "dark"}`) or the places of the
///   method's arguments: `:name` for a parameter, `:#{...}` for a SpEL
///   expression (compiled by the build, as those of the filters are);
/// - **one parameter** (`:patch`), a class of the application whose
///   properties are written to the columns of the entity's properties of
///   the same names: every property, `null` written as `NULL`, unless
///   `@JsonInclude(JsonInclusion.nonNull)` on the class or the property
///   leaves a `null` out, a partial change with one class. A whole object
///   and single values do not mix in one text.
///
/// A value is written as `save` writes it: an enum by its name, a
/// `DateTime` in UTC, a `@Json` property as its JSON, the whole column
/// replaced (a key inside it needs `jsonb_set` in a `@Procedure`).
///
/// The build checks every key and property against the entity: a column
/// it does not have fails the build, with the closest one. It refuses the
/// change of an entity with `@Version` (the body cannot say
/// `version = version + 1`, so the optimistic lock would be bypassed: use
/// `save`, or a database function with `@Procedure`) and of the
/// `@MappedCollection` property of an aggregate root (its children are rows
/// of another table); the root's own columns change as any others. What
/// comes back follows
/// the method's type, as for any write of a [PostgrestQuery].
///
/// Spring (Java): `org.springframework.data.mongodb.repository.Update`.
@QueryAnnotationPart('supabase')
class PostgrestUpdate {
  /// The change [value]: a JSON object of columns
  /// (`{"done": true, "closed_at": :at}`), or one parameter (`:patch`).
  const PostgrestUpdate(this.value);

  /// The change, as the body of the `PATCH`.
  final String value;
}
