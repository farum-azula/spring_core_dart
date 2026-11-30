import 'dart:async';

/// Marks a field of a component's data as an action of the component: the
/// field's type, an `@Introspected` class, is the action's context. The
/// event is named after the class (its name in the generated
/// introspection, which a minified build keeps); the model writes it with
/// that name and a context of that class's properties.
///
/// ```dart
/// @Introspected()
/// class BookEdition {
///   const BookEdition({required this.format, this.onReserve});
///   final String format;
///
///   /// What a tap on the edition does.
///   @A2uiAction()
///   final ReserveEdition? onReserve;
/// }
///
/// @Introspected()
/// class ReserveEdition {
///   const ReserveEdition();
/// }
/// ```
///
/// The builder runs it with `ui.run(edition.onReserve)`, from a gesture; an
/// `A2uiActionHandler<ReserveEdition>` bean handles it, or, without one, the
/// action goes to the model. Only this field's action reaches the handler:
/// an event of the same name from another component (a basic `Button` the
/// model wrote) goes to the model.
class A2uiAction {
  /// The marker.
  const A2uiAction();
}

/// The handling of an action of context [C] in the application: [handler]
/// gets the typed context and the event, which finds the typed data of
/// the tapped component and of its parent.
///
/// It runs for the action of an application component's `@A2uiAction`
/// field of type [C], tapped by the user, and only once the context passed
/// [C]'s constraints (a violation goes to the surface as
/// `VALIDATION_FAILED`, for the model to correct). A failure of [handler]
/// is reported to `FlutterError.reportError` and to the processor's
/// `handlerFailed`: the conversation shows the user a failure entry ("The
/// action ReserveEdition failed."), its details in an error entry (a
/// diagnostic); it is not sent to the model.
///
/// Declarative, a bean:
///
/// ```dart
/// @Bean()
/// A2uiActionHandler<ReserveEdition> reserveEdition(Reservations reservations) =>
///     A2uiActionHandler(
///       (reserve, event) => reservations.reserve(
///         event.parent<BookCard>()!,
///         event.source<BookEdition>()!,
///       ),
///     );
/// ```
///
/// Programmatic: `A2uiCatalog(components, mapper, handlers: [...])`.
final class A2uiActionHandler<C extends Object> {
  /// The handling of [C] by [handler].
  const A2uiActionHandler(this.handler);

  /// Handles the action.
  final FutureOr<void> Function(C context, A2uiActionEvent event) handler;

  /// The context's class.
  Type get contextType => C;

  /// Handles [context] (a [C]) of [event].
  FutureOr<void> handle(Object context, A2uiActionEvent event) =>
      handler(context as C, event);
}

/// An action that ran: its [name], its surface and its source component,
/// whose typed data [source] gives, and its parent's [parent].
final class A2uiActionEvent {
  /// The event of the action [name] of [sourceComponentId] on
  /// [surfaceId].
  A2uiActionEvent(
    this.name,
    this.surfaceId,
    this.sourceComponentId, {
    this._source,
    this._parent,
  });

  /// The action's name (its context's class name).
  final String name;

  /// The surface it ran on.
  final String surfaceId;

  /// The component that ran it.
  final String sourceComponentId;

  final Object? _source;
  final Object? _parent;

  /// The typed data of the component that ran it, when it is a [T].
  T? source<T extends Object>() => switch (_source) {
    final T source => source,
    _ => null,
  };

  /// The typed data of that component's parent, when it is a [T].
  T? parent<T extends Object>() => switch (_parent) {
    final T parent => parent,
    _ => null,
  };
}

/// Marks a mutable field of a component's data as bound two ways: the
/// model must give a data binding (`{"@path": "/rating"}`), the builder
/// changes the field and writes it back with `ui.write(data)`, which
/// validates the changed fields and writes them to the surface's data
/// (as Spring's `DataBinder` binds a form to a mutable object).
///
/// ```dart
/// @Introspected()
/// class Rating {
///   Rating({required this.stars});
///
///   @A2uiBinding()
///   @Min(0)
///   @Max(5)
///   int stars;
/// }
///
/// // In the builder:
/// onChanged: (value) => ui.write(rating..stars = value),
/// ```
class A2uiBinding {
  /// The marker.
  const A2uiBinding();
}
