import 'package:a2ui_core/a2ui_core.dart' show ComponentNode;
import 'package:a2ui_flutter/a2ui_flutter.dart'
    show ChildWidgetBuilder, ComponentImplementation, NodeKey;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// A component of the application's A2UI catalog: the model writes its
/// data, an `@Introspected` class [T], and [builder] makes it a widget.
///
/// The component's name is [T]'s class name, as the generated
/// introspection keeps it (so a minified release build keeps it too), or
/// [name]; `A2uiCatalog.nameOf` gives it. Its schema for the model is
/// [T]'s: `@JsonClassDescription` and `@JsonPropertyDescription` its
/// descriptions, the constraints its keywords. A field whose type is another component's
/// class (`BookEdition?`) or a list of them (`List<BookEdition>`) holds its
/// children: the model gives their ids, the builder gets their data and
/// builds them with [A2uiComponentContext.children].
///
/// Declarative, a bean:
///
/// ```dart
/// @Bean()
/// A2uiComponent<BookCard> bookCard() => A2uiComponent(
///   (card, ui) => BookCardView(card, editions: ui.children(card.editions)),
/// );
/// ```
///
/// Programmatic, a catalog of its own:
///
/// ```dart
/// final catalog = A2uiCatalog([A2uiComponent<BookCard>(...)], mapper);
/// ```
final class A2uiComponent<T extends Object> {
  /// The component of [T] that [builder] draws.
  const A2uiComponent(this.builder, {this.name, this.description});

  /// Makes the widget of the component's data.
  final Widget Function(T data, A2uiComponentContext ui) builder;

  /// The component's name, or `null` for [T]'s class name.
  final String? name;

  /// What it is, for the model, or `null` for [T]'s
  /// `@JsonClassDescription`.
  final String? description;

  /// The class of its data.
  Type get dataType => T;

  /// Whether [data] is this component's.
  bool accepts(Object? data) => data is T;

  /// The widget of [data].
  Widget build(Object data, A2uiComponentContext ui) => builder(data as T, ui);
}

/// What a component's builder can do: build its children from their data,
/// and find its parent's data.
final class A2uiComponentContext {
  /// The context of a component built in [context]; the catalog makes
  /// it.
  @internal
  A2uiComponentContext(
    this.context,
    this._buildChild,
    this._nodes, {
    void Function()? Function(Object action)? run,
    bool Function(Object data)? write,
    this._parent,
  }) : _runner = run,
       _writer = write;

  /// Where the widget is built.
  final BuildContext context;

  final ChildWidgetBuilder _buildChild;
  final Expando<ComponentNode<ComponentImplementation>> _nodes;
  final void Function()? Function(Object action)? _runner;
  final bool Function(Object data)? _writer;
  final Object? _parent;

  /// Writes the changed `@A2uiBinding` fields of [data] (this component's
  /// data, changed by the widget) to the surface's data, each validated
  /// first; `false` when a value was refused (its violation goes to the
  /// surface) or [data] has no bindings.
  bool write(Object data) => _writer?.call(data) ?? false;

  /// What runs [action], the context of one of this component's
  /// `@A2uiAction` fields, from a gesture (synchronously, as A2UI's user
  /// activation needs); `null` when the model gave none, so the widget is
  /// not tappable.
  void Function()? run(Object? action) =>
      action == null ? null : _runner?.call(action);

  /// The widgets of [children], the data of this component's child
  /// fields, in order; each keyed by its node, so it keeps its state when
  /// the list changes.
  List<Widget> children(Iterable<Object> children) => [
    for (final data in children) child(data),
  ];

  /// The widget of [child], the data of one of this component's child
  /// fields.
  Widget child(Object child) {
    final node = _nodes[child];
    if (node == null) {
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

  /// The data of the component whose child this one is, when it is a [P].
  P? parent<P extends Object>() => switch (_parent) {
    final P parent => parent,
    _ => null,
  };
}
