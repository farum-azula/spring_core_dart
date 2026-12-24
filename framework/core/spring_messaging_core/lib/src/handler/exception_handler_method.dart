import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/bean_method_call.dart';
import 'package:spring_messaging_core/src/handler/bean_method_endpoint.dart';
import 'package:spring_messaging_core/src/handler/endpoint_binder.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_value_handler.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// One `@MessageExceptionHandler()` of a method: the type of the
/// exceptions it takes, and the call of the method. A method with the
/// annotation several times is as many of these, which share the call.
///
/// Spring (Java): an entry of `AbstractExceptionHandlerMethodResolver`.
final class ExceptionHandlerMethod._(
  /// The method.
  final BeanMethodEndpoint endpoint,

  /// The type of the exceptions the method takes, with its subtypes.
  final TypeInfo<Object?> exceptionType,
  final FutureOr<Object?> Function(_HandlingFailure failure) _call,
  final MessageReturnValueAction? _returnValueAction,
) {
  /// The exception handlers [endpoint] is, one for each type it names:
  /// those of its annotations, else that of its exception parameter. The
  /// exception parameter is, among the parameters no resolver takes and
  /// that are no `@Payload()`, the first declared as an `Exception` or an
  /// `Error`, else the first; the others take the payload. A method that
  /// names no type, or a type its exception parameter does not take, is a
  /// problem.
  static List<ExceptionHandlerMethod> allOf(
    BeanMethodEndpoint endpoint,
    EndpointBinder binder,
    List<String> problems,
  ) {
    final parameters = endpoint.parameters;
    final resolverArguments = [
      for (final parameter in parameters)
        binder.resolverArgumentOf(parameter, problems),
    ];
    final exceptionParameter = _exceptionParameterOf(
      parameters,
      resolverArguments,
    );
    final arguments = <FutureOr<Object?> Function(_HandlingFailure failure)>[];
    for (var index = 0; index < parameters.length; index++) {
      final parameter = parameters[index];
      final argument = resolverArguments[index];
      if (argument != null) {
        arguments.add((failure) => argument(failure.message));
      } else if (identical(parameter, exceptionParameter)) {
        arguments.add(_errorOf);
      } else {
        final payload = binder.payloadArgumentOf(parameter, problems);
        arguments.add((failure) => payload(failure.message));
      }
    }
    final call = BeanMethodCall(endpoint, arguments).call;
    final returnValueAction = binder.returnValueActionOf(endpoint, problems);
    return [
      for (final type in _exceptionTypesOf(
        endpoint.annotations,
        exceptionParameter,
        problems,
      ))
        ExceptionHandlerMethod._(
          endpoint,
          type,
          call,
          returnValueAction,
        ),
    ];
  }

  /// [handlers] with those of the most specific types first: one whose
  /// type is a subtype of another's comes before it, so the first of the
  /// list that [handles] an error is the nearest to it.
  ///
  /// Spring (Java): `ExceptionDepthComparator`, which sorts the matches
  /// of every exception; here the list is sorted once.
  static List<ExceptionHandlerMethod> mostSpecificFirst(
    List<ExceptionHandlerMethod> handlers,
  ) {
    final sorted = <ExceptionHandlerMethod>[];
    for (final handler in handlers) {
      final supertypeAt = sorted.indexWhere(
        (other) =>
            _isSubtype(handler.exceptionType, other.exceptionType) &&
            !_isSubtype(other.exceptionType, handler.exceptionType),
      );
      sorted.insert(supertypeAt < 0 ? sorted.length : supertypeAt, handler);
    }
    return sorted;
  }

  /// Whether [error] is of [exceptionType].
  bool handles(Object error) => exceptionType.isInstance(error);

  /// Calls the method for [error], thrown while [message] was handled,
  /// and handles its result.
  Future<void> handle(Object error, GenericMessage<Object?> message) async {
    final result = await _call(_HandlingFailure(error, message));
    await _returnValueAction?.call(result, message);
  }

  static Object? _errorOf(_HandlingFailure failure) => failure.error;

  // Of [parameters], the one the exception goes to; `null` when a
  // resolver takes every one, or the payload does.
  static IntrospectedParameter? _exceptionParameterOf(
    List<IntrospectedParameter> parameters,
    List<MessageArgument?> resolverArguments,
  ) {
    IntrospectedParameter? first;
    for (var index = 0; index < parameters.length; index++) {
      final parameter = parameters[index];
      if (resolverArguments[index] != null ||
          parameter.annotations.any((annotation) => annotation is Payload)) {
        continue;
      }
      if (_isSubtype(parameter.type, _exception) ||
          _isSubtype(parameter.type, _error)) {
        return parameter;
      }
      first ??= parameter;
    }
    return first;
  }

  static const TypeInfo<Object?> _exception = ClassType<Exception?>();

  static const TypeInfo<Object?> _error = ClassType<Error?>();

  static List<TypeInfo<Object?>> _exceptionTypesOf(
    List<Object> annotations,
    IntrospectedParameter? exceptionParameter,
    List<String> problems,
  ) {
    final annotatedTypes = [
      for (final annotation in annotations.whereType<MessageExceptionHandler>())
        if (annotation.exceptionType.type != Object) annotation.exceptionType,
    ];
    if (annotatedTypes.isEmpty) {
      if (exceptionParameter == null) {
        problems.add(
          '@MessageExceptionHandler() names no type of exceptions: name it '
          '(@MessageExceptionHandler<MyException>()), or take the exception '
          'as a parameter',
        );
      }
      return [?exceptionParameter?.type];
    }
    if (exceptionParameter != null) {
      problems.addAll([
        for (final type in annotatedTypes)
          if (!_isSubtype(type, exceptionParameter.type))
            _mismatch(type, exceptionParameter),
      ]);
    }
    return annotatedTypes;
  }

  static String _mismatch(
    TypeInfo<Object?> exceptionType,
    IntrospectedParameter exceptionParameter,
  ) =>
      '@MessageExceptionHandler<$exceptionType>() handles what its '
      'parameter ${exceptionParameter.type} ${exceptionParameter.name} '
      'cannot take: declare the parameter as a supertype of '
      '$exceptionType, or mark it @Payload() when it is the payload';

  static bool _isSubtype(TypeInfo<Object?> type, TypeInfo<Object?> supertype) =>
      type.capture(
        <T>() => supertype.capture(<S>() => <T>[] is List<S>),
      );
}

// What an exception handler method reads its arguments from: the error,
// and the message whose handling threw it.
final class const _HandlingFailure(
  final Object error,
  final GenericMessage<Object?> message,
);
