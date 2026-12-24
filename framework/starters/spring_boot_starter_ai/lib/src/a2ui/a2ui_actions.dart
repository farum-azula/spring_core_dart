import 'dart:async';

/// Marks a field of a component's data as an action of the component:
/// what a tap on it does. The field's type, an `@Introspected` class with
/// a constructor, is the action's context: what the model may say with
/// it. The model writes an event named after that class (its name in the
/// generated introspection, which a minified build keeps) with a context
/// of the class's properties, named as the catalog's `ObjectMapper` names
/// them; the schema allows no other event name, and no key it does not
/// name.
///
/// Make the field nullable: a component the model wrote without the
/// action is then still valid, and not tappable. A non-nullable action
/// field makes the action required.
///
/// The builder runs the action from a gesture with `ui.run`. An
/// `A2uiActionHandler` of the context class handles it in the app;
/// without one, the action goes to the model, with its context (and the
/// data model of the surfaces that send it). Only this field's action
/// reaches the handler: an event of the same name from another component
/// (a basic `Button` the model wrote) goes to the model, so a model
/// cannot run the handler with a context it made up on a component of
/// its own.
///
/// ```dart
/// @Introspected()
/// class BookEdition {
///   const BookEdition({required this.format, this.onReserve});
///
///   final String format;
///
///   @A2uiAction()
///   @JsonPropertyDescription('What a tap on the edition does')
///   final ReserveEdition? onReserve;
/// }
///
/// // The action's context: what the model may say with it.
/// @Introspected()
/// class ReserveEdition {
///   const ReserveEdition({this.note});
///
///   @Length(max: 20)
///   final String? note;
/// }
///
/// @Configuration()
/// class EditionComponents {
///   @Bean()
///   A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
///     (edition, ui) => GestureDetector(
///       // null, so not tappable, when the model gave no action.
///       onTap: ui.run(edition.onReserve),
///       child: Text(edition.format),
///     ),
///   );
/// }
/// ```
///
/// For `onReserve` the model writes
/// `{"event": {"name": "ReserveEdition", "context": {"note": "for Friday"}}}`.
/// A field whose type is no `@Introspected` class with a constructor, and
/// two context classes of one name, fail the catalog at start with a
/// `StateError`. More: the README's "Actions and action handlers".
class A2uiAction {
  /// Marks the field as an action.
  const A2uiAction();
}

/// The handling, in the application and without asking the model, of the
/// actions whose context is a [C]: [handler] gets the context, read as a
/// [C] and checked, and the [A2uiActionEvent], which gives the typed data
/// of the tapped component and of its parent.
///
/// It runs for the action of an application component's `@A2uiAction`
/// field of type [C], run by `ui.run` from the user's gesture, and only
/// once the context passed [C]'s constraints. A violation goes to the
/// surface as `VALIDATION_FAILED` at
/// `/components/<id>/<field>/event/context/<property>` (a conversation
/// sends it to the model to correct), and the handler does not run. An
/// action that no handler handles goes to the model.
///
/// [handler] may return a `Future`. A failure of it, thrown or of its
/// future, is reported to the catalog's `reportFailure` (the log, or
/// `FlutterError.reportError` in a Flutter app) and to the processor's
/// `handlerFailed`: a conversation shows the user a failure
/// entry ("The action ReserveEdition failed.") and the details in an
/// error entry (a diagnostic), and sends the model nothing.
///
/// One handler per context class: two fail the catalog at start with a
/// `StateError`.
///
/// ```dart
/// @Introspected()
/// class BookEdition {
///   const BookEdition({required this.format, this.onReserve});
///
///   final String format;
///
///   @A2uiAction()
///   final ReserveEdition? onReserve;
/// }
///
/// @Introspected()
/// class ReserveEdition {
///   const ReserveEdition();
/// }
///
/// // The application's state the handler changes.
/// @Component()
/// class Reservations {
///   final formats = <String>[];
/// }
///
/// // Declarative: a bean, which the starter's a2uiCatalog bean takes.
/// @Configuration()
/// class LibraryActions {
///   @Bean()
///   A2uiActionHandler<ReserveEdition> reserveEdition(
///     Reservations reservations,
///   ) => A2uiActionHandler((reserve, event) {
///     if (event.source<BookEdition>() case final edition?) {
///       reservations.formats.add(edition.format);
///     }
///   });
/// }
///
/// // Programmatic: a handler of a catalog of its own.
/// A2uiCatalog libraryCatalog(
///   List<A2uiComponent<Object>> components,
///   ObjectMapper mapper,
///   Reservations reservations,
/// ) => A2uiCatalog(
///   components,
///   mapper,
///   handlers: [
///     A2uiActionHandler<ReserveEdition>((reserve, event) {
///       if (event.source<BookEdition>() case final edition?) {
///         reservations.formats.add(edition.format);
///       }
///     }),
///   ],
///   basicWidgets: const A2uiMaterialWidgets(),
///   replyFormat: const A2uiAgentReplyFormat(),
/// );
/// ```
///
/// More: the README's "Actions and action handlers".
final class A2uiActionHandler<C extends Object> {
  /// The handling of the actions of context [C] by [handler].
  const A2uiActionHandler(this.handler);

  /// Handles an action: gets its context, read as a [C] and checked, and
  /// its event. It may return a `Future`; a failure, thrown or of the
  /// future, is reported (see [A2uiActionHandler]), not sent to the model.
  final FutureOr<void> Function(C context, A2uiActionEvent event) handler;

  /// [C], the class of the contexts it handles: the type of the
  /// `@A2uiAction` fields whose actions reach it.
  Type get contextType => C;

  /// Calls [handler] with [context], which must be a [C], and [event]. The
  /// catalog calls it.
  FutureOr<void> handle(Object context, A2uiActionEvent event) =>
      handler(context as C, event);
}

/// An action that ran, as its `A2uiActionHandler` gets it: its [name],
/// the surface it ran on, the component that ran it, whose typed data
/// [source] gives, and that component's parent's data, which [parent]
/// gives.
///
/// [source] and [parent] are the data of the very instance tapped: in a
/// template list, where one component is built once per item, a tap on
/// the second item gives the second item's data, and the data of the
/// component that holds the template as its parent.
final class A2uiActionEvent {
  /// The event of the action [name] run by the component
  /// [sourceComponentId] on the surface [surfaceId]; `source:` and
  /// `parent:` are the typed data of that component and of its parent.
  /// The catalog makes it.
  A2uiActionEvent(
    this.name,
    this.surfaceId,
    this.sourceComponentId, {
    this._source,
    this._parent,
  });

  /// The action's name: its context class's name, from the generated
  /// introspection.
  final String name;

  /// The id of the surface it ran on.
  final String surfaceId;

  /// The id of the component that ran it.
  final String sourceComponentId;

  final Object? _source;
  final Object? _parent;

  /// The typed data of the component that ran it, when it is a [T];
  /// otherwise `null`.
  T? source<T extends Object>() => switch (_source) {
    final T source => source,
    _ => null,
  };

  /// The typed data of that component's parent, when it is a [T];
  /// otherwise `null`, also for a component whose parent is no
  /// application component.
  T? parent<T extends Object>() => switch (_parent) {
    final T parent => parent,
    _ => null,
  };
}

/// Marks a mutable field of a component's data as bound two ways, for an
/// input the user sets (stars, a quantity, a choice). The model must give
/// the property as a data binding, a path into the surface's data model
/// (`{"@path": "/stars"}`), not a literal. The builder changes the field
/// and writes it back with `ui.write` (`A2uiComponentContext.write`),
/// which checks each changed field with the catalog's `BeanValidator` and
/// writes the valid values to the data model (as Spring's `DataBinder`
/// binds a form to a mutable object). A refused value is not written: it
/// goes to the surface as `VALIDATION_FAILED`, and a conversation sends it
/// to the model.
///
/// The property's schema is A2UI's `DataBinding`, its description the
/// field's `@JsonPropertyDescription` followed by "A data binding: the
/// user changes it." With `"sendDataModel": true` on the surface, a
/// conversation sends the data model with the next turn, so the model
/// reads what the user set.
///
/// The field must not be `final`: a final one fails the catalog at start
/// with a `StateError` ("@A2uiBinding Rating.stars: the field is final,
/// so the widget cannot change it").
///
/// ```dart
/// @Introspected()
/// class Rating {
///   Rating({required this.label, this.stars = 0});
///
///   @NotBlank()
///   final String label;
///
///   // Bound two ways: mutable, never final.
///   @A2uiBinding()
///   @Min(0)
///   @Max(5)
///   int stars;
/// }
///
/// @Configuration()
/// class RatingComponents {
///   @Bean()
///   A2uiComponent<Rating> rating() => A2uiComponent(
///     (rating, ui) => Row(
///       children: [
///         Text(rating.label),
///         for (var star = 1; star <= 5; star++)
///           GestureDetector(
///             // Checked by @Min and @Max, then written.
///             onTap: () => ui.write(rating..stars = star),
///             child: Text(star <= rating.stars ? '★' : '☆'),
///           ),
///       ],
///     ),
///   );
/// }
/// ```
///
/// More: the README's "Bindings".
class A2uiBinding {
  /// Marks the field as bound two ways.
  const A2uiBinding();
}
