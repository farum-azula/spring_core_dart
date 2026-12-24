import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/bean_method_endpoint.dart';

/// The call of a method of a bean with arguments read from an input of
/// `I`: a message for a handler method, a failure for an exception
/// handler method. Made once at start, so a call only reads the
/// arguments and puts each in its place.
final class BeanMethodCall<I>(
  final BeanMethodEndpoint _endpoint,
  final List<FutureOr<Object?> Function(I input)> _arguments,
) {
  final List<_ArgumentSlot> _slots = _slotsOf(_endpoint.parameters);

  final int _positionalCount = _endpoint.parameters
      .where((parameter) => !parameter.isNamed)
      .length;

  static List<_ArgumentSlot> _slotsOf(List<IntrospectedParameter> parameters) {
    var position = 0;
    return [
      for (final parameter in parameters)
        switch (parameter.symbol) {
          null => _PositionalSlot(position++),
          final symbol => _NamedSlot(symbol, isRequired: parameter.isRequired),
        },
    ];
  }

  /// Calls the method with the arguments of [input]; in the call itself,
  /// unless an argument comes later.
  FutureOr<Object?> call(I input) {
    final positional = List<Object?>.filled(_positionalCount, null);
    final named = _positionalCount == _slots.length
        ? const <Symbol, Object?>{}
        : <Symbol, Object?>{};
    for (var index = 0; index < _slots.length; index++) {
      final value = _arguments[index](input);
      if (value is Future<Object?>) {
        return _callFrom(
          index,
          value,
          input,
          positional,
          named,
        );
      }
      _slots[index].put(
        value,
        positional,
        named,
      );
    }
    return _endpoint.method.invoke(
      _endpoint.bean,
      positional,
      named,
    );
  }

  // The rest of [call], from the first argument that comes later.
  Future<Object?> _callFrom(
    int pendingIndex,
    Future<Object?> pendingValue,
    I input,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  ) async {
    _slots[pendingIndex].put(
      await pendingValue,
      positional,
      named,
    );
    for (var index = pendingIndex + 1; index < _slots.length; index++) {
      _slots[index].put(
        await _arguments[index](input),
        positional,
        named,
      );
    }
    return _endpoint.method.invoke(
      _endpoint.bean,
      positional,
      named,
    );
  }
}

/// Where the argument of one parameter goes in a call.
sealed class const _ArgumentSlot() {
  void put(
    Object? value,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  );
}

final class const _PositionalSlot(final int _position) extends _ArgumentSlot {
  @override
  void put(
    Object? value,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  ) => positional[_position] = value;
}

// A `null` leaves an optional named parameter out, which keeps its
// default.
final class const _NamedSlot(
  final Symbol _name, {
  required final bool isRequired,
}) extends _ArgumentSlot {
  @override
  void put(
    Object? value,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  ) {
    if (value != null || isRequired) {
      named[_name] = value;
    }
  }
}
