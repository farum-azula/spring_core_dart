import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        BeanFactory,
        ClassType,
        ConfigurableListableBeanFactory,
        DefaultListableBeanFactory,
        ListableBeanFactory,
        OrderComparator,
        Ordered,
        TypeInfo;
import 'package:spring_boot_starter_data/src/exceptions.dart';

/// A bean the repositories call at a step of an aggregate's life: before
/// it is converted to rows ([BeforeConvertCallback]), before and after it
/// is saved ([BeforeSaveCallback], [AfterSaveCallback]), after it is read
/// ([AfterConvertCallback]), before and after it is deleted
/// ([BeforeDeleteCallback], [AfterDeleteCallback]).
///
/// A callback is called for the aggregates that are instances of its type
/// argument, as Spring Data decides by the aggregate's class: one of
/// `Note` for `Note` aggregates (and those of its subclasses), one of
/// `Object` for every aggregate, whether it is a class or made with a
/// function constructor (see [EntityCallbacks] for how a class's type
/// argument is known). A callback may return another instance (an
/// immutable entity is copied); the next callback, and the repository, go
/// on with what it returns.
///
/// Several callbacks of one step run in their order: an [Ordered] callback
/// by its `order` (the `order` of the function constructors), a `@Bean`
/// with `@Order` by that, the others last, in the order of their beans.
/// The auditing of `@EnableDataAuditing` is a [BeforeConvertCallback] of
/// order 100: a callback with a lower order runs before it.
///
/// ```dart
/// @Configuration()
/// class NoteCallbacks {
///   @Bean()
///   IdGenerator idGenerator() => RandomIdGenerator();
///
///   // The id of a new note, made by the application.
///   @Bean()
///   BeforeConvertCallback<Note> noteIds(IdGenerator ids) =>
///       BeforeConvertCallback((note) => note..id ??= ids.generateId());
/// }
/// ```
///
/// The callbacks are looked up when the first aggregate needs them, so a
/// callback may depend on a repository.
///
/// Spring (Java): `org.springframework.data.mapping.callback.EntityCallback`
/// and Spring Data JDBC's callbacks of
/// `org.springframework.data.relational.core.mapping.event`. Spring's
/// `onBeforeSave` and `onBeforeDelete` also get the `AggregateChange`, which
/// the port does not have.
abstract interface class EntityCallback<T extends Object> {}

/// Called before an aggregate is converted to rows, on every save (and
/// `JdbcAggregateTemplate.insert` and `update`): the place to set what the
/// rows need, such as the id of a new aggregate the application makes.
/// Whether the aggregate is new was decided before: an id set here is
/// inserted.
///
/// Spring (Java): `BeforeConvertCallback`.
abstract interface class BeforeConvertCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory BeforeConvertCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _BeforeConvertFunction<T>;

  /// What [aggregate] is to be saved as.
  FutureOr<T> onBeforeConvert(T aggregate);
}

/// Called before an aggregate is written, after it was converted (and
/// after a `@Sequence` id was set).
///
/// Spring (Java): `BeforeSaveCallback`.
abstract interface class BeforeSaveCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory BeforeSaveCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _BeforeSaveFunction<T>;

  /// What [aggregate] is to be written as.
  FutureOr<T> onBeforeSave(T aggregate);
}

/// Called after an aggregate was written, with its id and version as the
/// store gave them; what it returns is what the save returns.
///
/// Spring (Java): `AfterSaveCallback`.
abstract interface class AfterSaveCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory AfterSaveCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _AfterSaveFunction<T>;

  /// What the save of [aggregate] returns.
  FutureOr<T> onAfterSave(T aggregate);
}

/// Called after an aggregate was read from its rows, by every repository
/// method that returns aggregates (finds, derived queries, pages, streams,
/// `@Query` methods that return the entity); what it returns is what the
/// method returns.
///
/// Spring (Java): `AfterConvertCallback`.
abstract interface class AfterConvertCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory AfterConvertCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _AfterConvertFunction<T>;

  /// What the read [aggregate] is returned as.
  FutureOr<T> onAfterConvert(T aggregate);
}

/// Called before an aggregate given as an instance is deleted (`delete`,
/// `deleteAllOf`); a delete by id knows no instance and calls none (its
/// `BeforeDeleteEvent` carries the id).
///
/// Spring (Java): `BeforeDeleteCallback`.
abstract interface class BeforeDeleteCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory BeforeDeleteCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _BeforeDeleteFunction<T>;

  /// Called before [aggregate] is deleted. The row deleted is the one of
  /// the instance given to the delete, with its id and version, as Spring
  /// Data JDBC decides it before the callbacks run; what this returns goes
  /// on to the `AfterDeleteEvent` and the [AfterDeleteCallback]s.
  FutureOr<T> onBeforeDelete(T aggregate);
}

/// Called after an aggregate given as an instance was deleted.
///
/// Spring (Java): `AfterDeleteCallback`.
abstract interface class AfterDeleteCallback<T extends Object>
    implements EntityCallback<T> {
  /// A callback that calls [callback], at [order] among the others.
  factory AfterDeleteCallback(
    FutureOr<T> Function(T aggregate) callback, {
    int order,
  }) = _AfterDeleteFunction<T>;

  /// Called with the deleted [aggregate].
  FutureOr<T> onAfterDelete(T aggregate);
}

/// The [EntityCallback] beans of an application, found when first needed
/// and kept in their order.
///
/// Each callback is called for the aggregates that are instances of its
/// entity type, its type argument, as Spring Data decides by the
/// aggregate's class. A function constructor keeps the type it was given.
/// A class's is read by the build, as Dart cannot read the type argument
/// of a class at run time: for the public, non-generic classes of a
/// generated library that implement a callback interface, the module has
/// an [EntityCallbackTypes] bean. A callback of an unknown class (one of a
/// library the build does not read, a private one, a generic one) is
/// refused when the callbacks are first looked up, with what to change.
///
/// Spring (Java): `org.springframework.data.mapping.callback.EntityCallbacks`.
final class EntityCallbacks {
  /// The callbacks [lookup] gives, as `(order, callback)` pairs, with the
  /// entity types of their classes in [types].
  EntityCallbacks(
    List<(int, EntityCallback<Object>)> Function() lookup, {
    Iterable<EntityCallbackTypes> Function()? types,
  }) : _lookup = lookup,
       _types = types ?? (() => const []);

  /// The callback beans of [beanFactory], with the [EntityCallbackTypes]
  /// beans of its modules.
  factory EntityCallbacks.of(BeanFactory beanFactory) => EntityCallbacks(
    () => _beansOf(beanFactory),
    types: () => beanFactory is ListableBeanFactory
        ? beanFactory.getBeansOfType<EntityCallbackTypes>().values
        : const [],
  );

  /// The callbacks [callbacks], in their order; the entity types of their
  /// classes in [types].
  factory EntityCallbacks.from(
    List<EntityCallback<Object>> callbacks, {
    List<EntityCallbackTypes> types = const [],
  }) => EntityCallbacks(
    () => [
      for (final callback in callbacks)
        (OrderComparator.orderOf(callback), callback),
    ],
    types: () => types,
  );

  /// No callbacks.
  static final EntityCallbacks none = EntityCallbacks(() => const []);

  final List<(int, EntityCallback<Object>)> Function() _lookup;
  final Iterable<EntityCallbackTypes> Function() _types;

  // Each callback of a step with its order and entity type; a bean that
  // implements EntityCallback only is called at no step.
  late final List<(int, EntityCallback<Object>, TypeInfo<Object>)> _all = () {
    final types = _types().toList();
    return [
      for (final (order, callback) in _sorted(_lookup()))
        if (_kindOf(callback) case final kind?)
          (order, callback, _entityTypeOf(callback, kind, types)),
    ];
  }();

  /// The callbacks of kind [C] (`BeforeSaveCallback<Object>`) for the
  /// aggregates of a repository of [A], in order: each with its order, and
  /// the type an aggregate must be an instance of to be given to it (null
  /// when every aggregate of [A] is one). A callback whose entity type is
  /// neither a supertype nor a subtype of [A] is not among them.
  List<(int, C, TypeInfo<Object>?)>
  forAggregates<C extends Object, A extends Object>() => [
    for (final (order, callback, type) in _all)
      if (callback is C)
        if (type.capture(<X>() => <A>[] is List<X>))
          (order, callback as C, null)
        else if (type.capture(<X>() => <X>[] is List<A>))
          (order, callback as C, type),
  ];

  static String? _kindOf(EntityCallback<Object> callback) => switch (callback) {
    BeforeConvertCallback<Object>() => 'BeforeConvertCallback',
    BeforeSaveCallback<Object>() => 'BeforeSaveCallback',
    AfterSaveCallback<Object>() => 'AfterSaveCallback',
    AfterConvertCallback<Object>() => 'AfterConvertCallback',
    BeforeDeleteCallback<Object>() => 'BeforeDeleteCallback',
    AfterDeleteCallback<Object>() => 'AfterDeleteCallback',
    _ => null,
  };

  static TypeInfo<Object> _entityTypeOf(
    EntityCallback<Object> callback,
    String kind,
    List<EntityCallbackTypes> types,
  ) {
    if (callback case final _TypedCallback typed) {
      return typed.entityType;
    }
    for (final module in types) {
      if (module.entityTypeOf(callback) case final type?) {
        return type;
      }
    }
    throw InvalidDataAccessApiUsageException(
      'The entity callback ${callback.runtimeType} has no known entity '
      'type: Dart cannot read the type argument of a class at run time, '
      'and the build writes it for the public, non-generic classes of the '
      'libraries it reads only. Declare the class in such a library (a '
      '@Component, or the class a @Bean method returns), or make the '
      'callback with the function constructor, which keeps its type: '
      '$kind<Book>(callback.on${kind.replaceFirst('Callback', '')})',
    );
  }

  static List<(int, EntityCallback<Object>)> _sorted(
    List<(int, EntityCallback<Object>)> callbacks,
  ) {
    final indexed = callbacks.indexed.toList()
      ..sort((a, b) {
        final byOrder = a.$2.$1.compareTo(b.$2.$1);
        return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
      });
    return [for (final (_, entry) in indexed) entry];
  }

  // The callback beans with the order the container sorts them by: a
  // @Bean method's @Order, else Ordered, else @Order or @Priority of the
  // class, else the lowest.
  static List<(int, EntityCallback<Object>)> _beansOf(BeanFactory factory) {
    if (factory is! ListableBeanFactory) {
      return const [];
    }
    final beans = factory.getBeansOfType<EntityCallback<Object>>();
    return [
      for (final MapEntry(key: name, value: bean) in beans.entries)
        (_orderOf(factory, name, bean), bean),
    ];
  }

  static int _orderOf(BeanFactory factory, String name, Object bean) {
    if (factory is ConfigurableListableBeanFactory) {
      try {
        final definition = factory.getBeanDefinition(name);
        final order = definition.order;
        if (order != null && definition.factoryMethodName != null) {
          return order;
        }
        return OrderComparator.orderOf(
          bean,
          DefaultListableBeanFactory.annotatedOrderOf(definition),
        );
      } on Object {
        // A singleton registered without a definition.
      }
    }
    return OrderComparator.orderOf(bean);
  }
}

/// The entity type of each entity callback class of a module: the type
/// argument of the callback interface it implements, which Dart cannot
/// read from a class at run time.
///
/// The build writes one bean of it for each module with public,
/// non-generic classes that implement a callback interface; [EntityCallbacks]
/// asks them. Nothing else needs it.
///
/// ```dart
/// // Output (in the module), for `class TrimTitles implements
/// // BeforeSaveCallback<Book>`:
/// BeanDefinition<EntityCallbackTypes>(
///   name: r'entityCallbackTypes#application',
///   create: (r) => EntityCallbackTypes(
///     (callback) => callback is TrimTitles ? const ClassType<Book>() : null,
///   ),
/// ),
/// ```
///
/// Spring (Java): none; Spring reads the type argument by reflection
/// (`ResolvableType`).
final class EntityCallbackTypes {
  /// The entity types [entityTypeOf] gives.
  const EntityCallbackTypes(this.entityTypeOf);

  /// The entity type of `callback` when its class is one of the module's
  /// (or extends one), else null.
  final TypeInfo<Object>? Function(EntityCallback<Object> callback)
  entityTypeOf;
}

// A callback made by a function constructor: it keeps its type argument.
abstract interface class _TypedCallback {
  TypeInfo<Object> get entityType;
}

final class _BeforeConvertFunction<T extends Object>
    implements BeforeConvertCallback<T>, Ordered, _TypedCallback {
  _BeforeConvertFunction(
    this._callback, {
    this.order = Ordered.lowestPrecedence,
  });

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onBeforeConvert(T aggregate) => _callback(aggregate);
}

final class _BeforeSaveFunction<T extends Object>
    implements BeforeSaveCallback<T>, Ordered, _TypedCallback {
  _BeforeSaveFunction(this._callback, {this.order = Ordered.lowestPrecedence});

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onBeforeSave(T aggregate) => _callback(aggregate);
}

final class _AfterSaveFunction<T extends Object>
    implements AfterSaveCallback<T>, Ordered, _TypedCallback {
  _AfterSaveFunction(this._callback, {this.order = Ordered.lowestPrecedence});

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onAfterSave(T aggregate) => _callback(aggregate);
}

final class _AfterConvertFunction<T extends Object>
    implements AfterConvertCallback<T>, Ordered, _TypedCallback {
  _AfterConvertFunction(
    this._callback, {
    this.order = Ordered.lowestPrecedence,
  });

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onAfterConvert(T aggregate) => _callback(aggregate);
}

final class _BeforeDeleteFunction<T extends Object>
    implements BeforeDeleteCallback<T>, Ordered, _TypedCallback {
  _BeforeDeleteFunction(
    this._callback, {
    this.order = Ordered.lowestPrecedence,
  });

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onBeforeDelete(T aggregate) => _callback(aggregate);
}

final class _AfterDeleteFunction<T extends Object>
    implements AfterDeleteCallback<T>, Ordered, _TypedCallback {
  _AfterDeleteFunction(this._callback, {this.order = Ordered.lowestPrecedence});

  final FutureOr<T> Function(T) _callback;

  @override
  final int order;

  @override
  TypeInfo<Object> get entityType => ClassType<T>();

  @override
  FutureOr<T> onAfterDelete(T aggregate) => _callback(aggregate);
}
