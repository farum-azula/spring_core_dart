import 'package:spring_core_dart/src/core/order.dart';
import 'package:spring_core_dart/src/expression/evaluation_context_extension.dart';
import 'package:spring_core_dart/src/expression/spel_type.dart';

/// The extensions of one list in the order Spring Data asks them for a
/// bare name, and by id.
///
/// They are sorted by their order (`PriorityOrdered` first, then
/// `Ordered.order`, the others last, each keeping its place among equals),
/// then reversed: the last of the sorted extensions is asked first, so of
/// two that give a name, the one sorted later answers. An extension's id
/// is looked for before any property. Two extensions of one id fail every
/// lookup with a [StateError], as Spring's `Collectors.toMap` of the
/// adapters fails the evaluation.
///
/// Spring (Java): `ExtensionAwareEvaluationContextProvider.toAdapters` and
/// the constructor of its `ExtensionAwarePropertyAccessor`.
final class ExtensionLookup {
  ExtensionLookup._(this._source, this._order, this._byId, this._duplicate);

  /// The lookup of [extensions], made once for a list and made again when
  /// its elements change.
  factory ExtensionLookup.of(List<EvaluationContextExtension> extensions) {
    final known = _lookups[extensions];
    if (known != null && known._describes(extensions)) {
      return known;
    }
    final source = List<EvaluationContextExtension>.of(extensions);
    final sorted = OrderComparator.sort(source);
    final byId = <String, EvaluationContextExtension>{};
    String? duplicate;
    for (final extension in sorted) {
      final id = extension.extensionId;
      if (byId[id] case final earlier?) {
        duplicate ??=
            'Duplicate key $id (attempted merging values '
            '${_shown(earlier)} and ${_shown(extension)}): two '
            "EvaluationContextExtensions have the id '$id'. Give each an "
            'id of its own';
        continue;
      }
      byId[id] = extension;
    }
    final made = ExtensionLookup._(
      source,
      List.unmodifiable(sorted.reversed),
      byId,
      duplicate,
    );
    _lookups[extensions] = made;
    return made;
  }

  static final _lookups = Expando<ExtensionLookup>();

  static String _shown(EvaluationContextExtension extension) =>
      "EvaluationContextExtension '${extension.extensionId}' "
      '(${extension.runtimeType})';

  final List<EvaluationContextExtension> _source;
  final List<EvaluationContextExtension> _order;
  final Map<String, EvaluationContextExtension> _byId;
  final String? _duplicate;

  bool _describes(List<EvaluationContextExtension> extensions) {
    if (extensions.length != _source.length) {
      return false;
    }
    for (var i = 0; i < _source.length; i++) {
      if (!identical(extensions[i], _source[i])) {
        return false;
      }
    }
    return true;
  }

  void _checkIds() {
    if (_duplicate case final problem?) {
      throw StateError(problem);
    }
  }

  /// The extensions in the order a bare name is looked for in them: the
  /// last of the sorted ones first.
  List<EvaluationContextExtension> get askedInOrder {
    _checkIds();
    return _order;
  }

  /// The extension whose id is [id]; null when none has it.
  EvaluationContextExtension? withId(String id) {
    _checkIds();
    return _byId[id];
  }

  /// Whether an extension's id is [name]: a bare [name] is then that
  /// extension, whatever property another one gives.
  bool isId(String name) {
    _checkIds();
    return _byId.containsKey(name);
  }

  /// The extension of id [id], when the lookup answers [name] (a property;
  /// a method taking [arguments] arguments when that is given) with a
  /// member of that extension's root object; null when it may answer
  /// otherwise, or when no extension has the id [id].
  ///
  /// The bare [name] is the root's member when no extension's id is the
  /// property [name], the extension gives no [name] of its own (a property,
  /// a function), and each extension asked before it certainly gives none:
  /// it has no root object (whose members only an evaluation reads) and
  /// neither a property nor a function of that name. When [qualified], the
  /// expression reaches the extension by its id (`security.principal`):
  /// only the extension's own [name] comes before its root's.
  EvaluationContextExtension? rootOf(
    String name,
    String id, {
    int? arguments,
    bool qualified = false,
  }) {
    if (qualified) {
      final extension = withId(id);
      return extension == null || _gives(extension, name, arguments)
          ? null
          : extension;
    }
    if (arguments == null && isId(name)) {
      return null;
    }
    for (final extension in askedInOrder) {
      if (extension.extensionId == id) {
        return _gives(extension, name, arguments) ? null : extension;
      }
      if (_gives(extension, name, arguments) || extension.rootObject != null) {
        return null;
      }
    }
    return null;
  }

  // Whether [extension] gives [name] of its own (a property, or a function
  // that takes [arguments]), before its root object.
  static bool _gives(
    EvaluationContextExtension extension,
    String name,
    int? arguments,
  ) {
    if (arguments == null) {
      return extension.properties.containsKey(name);
    }
    final function = extension.functions[name];
    return function != null && VarargsFunction.accepts(function, arguments);
  }
}
