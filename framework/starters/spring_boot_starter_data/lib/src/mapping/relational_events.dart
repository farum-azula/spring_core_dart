import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ApplicationEvent, ApplicationEventPublisher;
import 'package:spring_boot_starter_data/src/mapping/entity_callbacks.dart';

/// An event of an aggregate's life the repositories publish, before the
/// [EntityCallback]s of the same step run: [BeforeConvertEvent],
/// [BeforeSaveEvent], [AfterSaveEvent], [AfterConvertEvent],
/// [BeforeDeleteEvent], [AfterDeleteEvent].
///
/// A listener takes the events of one entity by its type argument:
///
/// ```dart
/// @Component()
/// class BookAudit {
///   @EventListener()
///   void saved(AfterSaveEvent<Book> event) =>
///       print('saved ${event.entity.id}');
/// }
/// ```
///
/// Listeners run as any `@EventListener`: by default before the
/// repository call goes on, in the caller's transaction; an error of one
/// reaches the caller. What a listener changes on the entity is not
/// undone, but only a callback can replace the instance.
///
/// Spring (Java): `org.springframework.data.relational.core.mapping.event.
/// RelationalEvent`. Spring's save and delete events also carry the
/// `AggregateChange`, which the port does not have.
abstract class RelationalEvent<E extends Object> extends ApplicationEvent {
  /// An event raised by [source] (the aggregate, or its id).
  RelationalEvent(super.source);

  /// The aggregate, when the event has one.
  E? get entity;

  /// The type of the aggregate.
  Type get type => E;
}

/// A [RelationalEvent] that always has its aggregate.
///
/// Spring (Java): `RelationalEventWithEntity`.
abstract class RelationalEventWithEntity<E extends Object>
    extends RelationalEvent<E> {
  /// An event of [entity].
  RelationalEventWithEntity(this.entity) : super(entity);

  @override
  final E entity;
}

/// A save event: [BeforeSaveEvent], [AfterSaveEvent].
///
/// Spring (Java): `RelationalSaveEvent`.
abstract class RelationalSaveEvent<E extends Object>
    extends RelationalEventWithEntity<E> {
  /// A save event of [entity].
  RelationalSaveEvent(super.entity);
}

/// A delete event: the id of the aggregate, and the aggregate when the
/// delete was given an instance (`delete`), null for a delete by id.
///
/// Spring (Java): `RelationalDeleteEvent` (the id is Spring's
/// `Identifier`).
abstract class RelationalDeleteEvent<E extends Object>
    extends RelationalEvent<E> {
  /// A delete event of the aggregate with [id], [entity] when known.
  RelationalDeleteEvent(this.id, this.entity) : super(entity ?? id);

  /// The id of the aggregate.
  final Object id;

  @override
  final E? entity;
}

/// Published before an aggregate is converted to rows (on every save),
/// before the [BeforeConvertCallback]s.
///
/// Spring (Java): `BeforeConvertEvent`.
class BeforeConvertEvent<E extends Object>
    extends RelationalEventWithEntity<E> {
  /// The event of [entity].
  BeforeConvertEvent(super.entity);
}

/// Published before an aggregate is written, before the
/// [BeforeSaveCallback]s.
///
/// Spring (Java): `BeforeSaveEvent`.
class BeforeSaveEvent<E extends Object> extends RelationalSaveEvent<E> {
  /// The event of [entity].
  BeforeSaveEvent(super.entity);
}

/// Published after an aggregate was written, with its id and version as
/// the store gave them, before the [AfterSaveCallback]s.
///
/// Spring (Java): `AfterSaveEvent`.
class AfterSaveEvent<E extends Object> extends RelationalSaveEvent<E> {
  /// The event of [entity].
  AfterSaveEvent(super.entity);
}

/// Published after an aggregate was read, before the
/// [AfterConvertCallback]s.
///
/// Spring (Java): `AfterConvertEvent`.
class AfterConvertEvent<E extends Object> extends RelationalEventWithEntity<E> {
  /// The event of [entity].
  AfterConvertEvent(super.entity);
}

/// Published before an aggregate is deleted (by instance or by id).
///
/// Spring (Java): `BeforeDeleteEvent`.
class BeforeDeleteEvent<E extends Object> extends RelationalDeleteEvent<E> {
  /// The event of the aggregate with [id], [entity] when known.
  BeforeDeleteEvent(super.id, super.entity);
}

/// Published after an aggregate was deleted (by instance or by id).
///
/// Spring (Java): `AfterDeleteEvent`.
class AfterDeleteEvent<E extends Object> extends RelationalDeleteEvent<E> {
  /// The event of the aggregate with [id], [entity] when known.
  AfterDeleteEvent(super.id, super.entity);
}

/// Publishes the [RelationalEvent]s of the repositories, unless
/// [eventsEnabled] is false.
///
/// Spring (Java): `org.springframework.data.relational.core.
/// EntityLifecycleEventDelegate`.
final class EntityLifecycleEventDelegate {
  /// A delegate publishing to what [publisher] gives (looked up when the
  /// first event is published; null publishes nothing).
  EntityLifecycleEventDelegate(
    ApplicationEventPublisher? Function() publisher, {
    this.eventsEnabled = true,
  }) : _lookup = publisher;

  /// A delegate that publishes nothing.
  static final EntityLifecycleEventDelegate none = EntityLifecycleEventDelegate(
    () => null,
    eventsEnabled: false,
  );

  final ApplicationEventPublisher? Function() _lookup;

  late final ApplicationEventPublisher? _publisher = _lookup();

  /// Whether events are published.
  bool eventsEnabled;

  /// Publishes the event [event] makes (called only when it is published).
  void publishEvent(RelationalEvent<Object> Function() event) {
    if (!eventsEnabled) {
      return;
    }
    _publisher?.publishEvent(event());
  }
}
