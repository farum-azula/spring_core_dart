import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// A repository method that reads through the database's REST API
/// (PostgREST) with the API's own query string: the columns, the rows of
/// other tables embedded through their foreign keys, the filters, the
/// order and the window, as `GET /rest/v1/<table>` of the repository's
/// entity reads them. It is to the `supabase` store what `@Query` is to
/// SQL.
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
/// - `select` and `order` name columns, and an argument is no column: a
///   parameter in them is refused.
/// - Every `:name` names a parameter, and every parameter is used: else
///   the application fails to start, naming the method, as Spring Data's
///   named parameters do.
///
/// **The result** is read as the rows of a `@Query` are:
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
/// that fails when there is none), or a `Stream`; not a `Page` or a
/// `Slice`: the window is the text's (`limit=:size&offset=:offset`). An
/// answer the API cuts at its most rows (`spring.supabase.db.max-rows`)
/// is read on, as a derived find is, up to the text's `limit` when it
/// has one.
///
/// It runs only on the `supabase` store: a repository on another one (the
/// SQL store of `spring.supabase.db.url`) fails to start, naming the
/// method. It reads, as `GET` does: a write goes through `save`, a derived
/// `deleteBy…`, or a database function called with `@Procedure`.
///
/// Spring (Java): the `@Query` of a store module, as Spring Data
/// MongoDB's `@Query` holds a query in MongoDB's own language.
@QueryAnnotation('supabase')
class PostgrestQuery {
  /// A read with the query string [value]:
  /// `select=*&title=eq.:title&order=created_at.desc`.
  const PostgrestQuery(this.value);

  /// The query string, as the REST API reads it.
  final String value;
}
