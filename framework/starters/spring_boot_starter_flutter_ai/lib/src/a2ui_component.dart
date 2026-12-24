import 'package:a2ui_core/a2ui_core.dart' show ComponentNode;
import 'package:a2ui_flutter/a2ui_flutter.dart'
    show ChildWidgetBuilder, ComponentImplementation, NodeKey;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_ai/a2ui.dart'
    show A2uiCatalogSchema, A2uiComponentSchema;

/// A component of the application's A2UI catalog: one kind of widget the
/// model may put on a surface. The model writes its data, an
/// `@Introspected` class [T], and [builder] makes the widget of it: the
/// catalog reads what the model wrote into an instance of [T], checks its
/// constraints, and only then calls [builder] with it, typed.
///
/// The name the model writes is [name] when given, else [T]'s class name
/// as the generated introspection keeps it (so a minified release build
/// keeps it too); `A2uiCatalog.nameOf` gives it. What the model is told
/// is [T]'s JSON schema: [description] (else [T]'s `@JsonClassDescription`)
/// describes the component, and each field's `@JsonPropertyDescription`
/// its property. A2UI's types carry no JSON Schema keywords, so each
/// field's constraints are added to its description instead: `@Max(60)`
/// on a field described as "The temperature in degrees Celsius" gives
/// `The temperature in degrees Celsius. It must satisfy {"maximum":60}.`
///
/// A field whose type is another component's class
/// (`final BookCard featured;`) holds one child, and a list of them
/// (`final List<BookEdition> editions;`) its children: the model writes
/// their ids, [builder] gets their data, and places their widgets with
/// [A2uiComponentContext.child] and [A2uiComponentContext.children].
///
/// [T] must be an `@Introspected` class with a constructor, which the
/// catalog makes the data with; another class fails the catalog at start
/// with a `StateError`.
///
/// ```dart
/// @Introspected()
/// @JsonClassDescription('A book the library has, with its editions')
/// class BookCard {
///   const BookCard({required this.title, required this.editions});
///
///   @JsonPropertyDescription('The title of the book')
///   @NotBlank()
///   final String title;
///
///   @JsonPropertyDescription('The ids of its BookEdition components')
///   @Length(min: 1, max: 4)
///   final List<BookEdition> editions;
/// }
///
/// @Introspected()
/// @JsonClassDescription('One edition of a BookCard')
/// class BookEdition {
///   const BookEdition({required this.format});
///
///   @JsonPropertyDescription('The format: hardcover, paperback, e-book')
///   @NotBlank()
///   final String format;
/// }
///
/// // Declarative: each component a bean; the starter's a2uiCatalog bean
/// // gathers them.
/// @Configuration()
/// class LibraryComponents {
///   @Bean()
///   A2uiComponent<BookCard> bookCard() => A2uiComponent(
///     (card, ui) => Column(
///       children: [Text(card.title), ...ui.children(card.editions)],
///     ),
///   );
///
///   @Bean()
///   A2uiComponent<BookEdition> bookEdition() =>
///       A2uiComponent((edition, ui) => Text(edition.format));
/// }
///
/// // Programmatic: the same components in a catalog of its own; the mapper
/// // must know both classes.
/// A2uiCatalog libraryCatalog(ObjectMapper mapper) => A2uiCatalog(
///   [
///     A2uiComponent<BookCard>(
///       (card, ui) => Column(
///         children: [Text(card.title), ...ui.children(card.editions)],
///       ),
///     ),
///     A2uiComponent<BookEdition>((edition, ui) => Text(edition.format)),
///   ],
///   mapper,
///   id: 'library:a2ui/v1',
///   basicWidgets: const A2uiMaterialWidgets(),
///   replyFormat: const A2uiAgentReplyFormat(),
/// );
/// ```
///
/// A component is its schema, an `A2uiComponentSchema<T>` of the AI
/// starter (what the model is told, what its replies are checked against,
/// the same on a server), and [builder]. A schema shared with a server
/// gets its widget with [A2uiComponent.of]: `A2uiComponent.of(bookCard,
/// (card, ui) => Text(card.title))`.
///
/// The mapper of a catalog built in code is the `ObjectMapper` bean, or
/// one of the generated introspection:
/// `ObjectMapper(introspector: Introspector(introspections: $applicationIntrospections))`,
/// with `$applicationIntrospections` from the generated
/// `lib/spring_gen/main.spring.introspection.dart` (named after the file
/// of `main`). More, with what the model writes for these classes: the
/// README's "Components and children".
final class A2uiComponent<T extends Object> extends A2uiComponentSchema<T> {
  /// The component of [T] that [builder] draws. [name] replaces [T]'s
  /// class name as the name the model writes, and must be an A2UI
  /// identifier (a letter or `_` first, then letters, digits or `_`);
  /// [description] replaces [T]'s `@JsonClassDescription` as what the
  /// model is told the component is.
  const A2uiComponent(this.builder, {super.name, super.description});

  /// The component of [schema] (its name and description) that [builder]
  /// draws: the widget of a schema the app shares with a server.
  ///
  /// ```dart
  /// const bookCardSchema = A2uiComponentSchema<BookCard>();
  ///
  /// A2uiComponent<BookCard> bookCard() => A2uiComponent.of(
  ///   bookCardSchema,
  ///   (card, ui) => Text(card.title),
  /// );
  /// ```
  A2uiComponent.of(A2uiComponentSchema<T> schema, this.builder)
    : super(name: schema.name, description: schema.description);

  /// Makes the widget of the component's data: gets the data, an instance
  /// of [T] made from what the model wrote and checked against [T]'s
  /// constraints, and `ui`, the [A2uiComponentContext] that places its
  /// children, runs its actions, writes its bindings and gives its
  /// `BuildContext`.
  final Widget Function(T data, A2uiComponentContext ui) builder;

  /// The widget of [data], which must be a [T]: [builder] called with it
  /// and [ui]. The catalog calls it once [data] is made and checked.
  Widget build(Object data, A2uiComponentContext ui) => builder(data as T, ui);
}

/// What a component's builder can do besides reading its data, as its
/// second parameter `ui`: place its children's widgets ([children],
/// [child]), read its parent's data ([parent]), run its actions ([run]),
/// write its bound fields back ([write]), and reach the [context] it is
/// built in.
///
/// ```dart
/// @Introspected()
/// class Shelf {
///   const Shelf({required this.label, required this.featured});
///
///   final String label;
///
///   // One child: the model writes the id of a BookCard component.
///   final BookCard featured;
/// }
///
/// @Introspected()
/// class BookCard {
///   const BookCard({required this.title, required this.editions});
///
///   final String title;
///
///   // Children: the model writes the ids of BookEdition components.
///   final List<BookEdition> editions;
/// }
///
/// @Introspected()
/// class BookEdition {
///   const BookEdition({required this.format});
///
///   final String format;
/// }
///
/// @Configuration()
/// class LibraryComponents {
///   @Bean()
///   A2uiComponent<Shelf> shelf() => A2uiComponent(
///     (shelf, ui) =>
///         Column(children: [Text(shelf.label), ui.child(shelf.featured)]),
///   );
///
///   @Bean()
///   A2uiComponent<BookCard> bookCard() => A2uiComponent(
///     (card, ui) =>
///         Column(children: [Text(card.title), ...ui.children(card.editions)]),
///   );
///
///   @Bean()
///   A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
///     (edition, ui) => Text(
///       '${edition.format} of ${ui.parent<BookCard>()?.title ?? 'a book'}',
///       style: DefaultTextStyle.of(ui.context).style,
///     ),
///   );
/// }
/// ```
///
/// [run] in a builder: see `A2uiAction`; [write]: see `A2uiBinding`.
final class A2uiComponentContext {
  /// The context of a component built in [context] of [_schema]'s data
  /// [_owner]. The catalog makes it for each build of a component; an
  /// application does not.
  @internal
  A2uiComponentContext(
    this.context,
    this._buildChild,
    this._schema, {
    required this._owner,
    this._parent,
  });

  /// The `BuildContext` the widget is built in, for `Theme.of(ui.context)`,
  /// `MediaQuery.of(ui.context)` and the like.
  final BuildContext context;

  final ChildWidgetBuilder _buildChild;

  // What made the data: its nodes, the parent data of each node, the
  // actions of the contexts, the bindings.
  final A2uiCatalogSchema _schema;
  final Object? _parent;

  // The data of the component built: what tells this component's children
  // from other components' data.
  final Object _owner;

  /// Writes the `@A2uiBinding` fields of [data] that changed since the
  /// component was built to the paths the model bound them to in the
  /// surface's data model. [data] is this component's data, changed by
  /// the widget: `ui.write(rating..stars = star)` in the example of
  /// `A2uiBinding`.
  ///
  /// Each changed field is checked alone by the catalog's `BeanValidator`
  /// first. A valid value is written, and every component bound to its
  /// path is built again, this one included. A refused value is not
  /// written: it goes to the surface as `VALIDATION_FAILED` at
  /// `/components/<id>/<property>`, at every write (a conversation sends
  /// each one to the model).
  ///
  /// Returns `true` when every changed value was written (also when none
  /// changed), and `false` when one was refused, or when [data] holds no
  /// binding: no `@A2uiBinding` field the model bound, or data the catalog
  /// did not build.
  bool write(Object data) => _schema.write(data);

  /// What runs [action] from a gesture: [action] is the value of one of
  /// this component's `@A2uiAction` fields, the context the model gave:
  /// `onTap: ui.run(edition.onReserve)` in the example of `A2uiAction`.
  ///
  /// The function it returns runs the action synchronously, as A2UI's
  /// user activation needs. The `A2uiActionHandler` of the context's class
  /// handles it in the app; without one, the action goes to the
  /// processor's `unhandled` and `outbound`, and a conversation sends it
  /// to the model. An action A2UI refuses to send is `INVALID_ACTION` on
  /// the surface.
  ///
  /// `null` when [action] is `null` (the model gave the component no
  /// action), so the widget is not tappable; also for an object the
  /// catalog did not build as an action's context.
  void Function()? run(Object? action) =>
      action == null ? null : _schema.actionOf(action);

  /// The widgets of [children], in order: [children] is the value of one
  /// of this component's fields that list another component's data
  /// (`ui.children(card.editions)` in the class's example). Each widget is
  /// drawn by its own component's builder and keyed by its node, so it
  /// keeps its state when the list changes. Throws as [child] does.
  List<Widget> children(Iterable<Object> children) => [
    for (final data in children) child(data),
  ];

  /// The widget of [child], the value of one of this component's fields
  /// of another component's class (`ui.child(shelf.featured)` in the
  /// class's example), drawn by that component's builder and keyed by its
  /// node. [child] must be the data of one of this component's children:
  /// any other object (one the catalog did not build, the data of this
  /// component's parent or of a component elsewhere) throws an
  /// [ArgumentError], instead of drawing that component inside this one.
  Widget child(Object child) {
    final node = _schema.nodeOf(child);
    if (node is! ComponentNode<ComponentImplementation> ||
        !identical(_schema.parentOf(node), _owner)) {
      throw ArgumentError.value(
        child,
        'child',
        "is not the data of one of this component's children",
      );
    }
    return KeyedSubtree(
      key: NodeKey(node.instanceId),
      child: _buildChild(node),
    );
  }

  /// The data of the component whose child this one is, when it is a [P]:
  /// an edition's card (`ui.parent<BookCard>()` in the class's example).
  /// In a template, each item's parent is the component that holds the
  /// template. `null` when the parent's data is no [P], and for a
  /// component whose parent is no application component (a surface's
  /// root, a child of a basic `Column`).
  P? parent<P extends Object>() => switch (_parent) {
    final P parent => parent,
    _ => null,
  };
}
