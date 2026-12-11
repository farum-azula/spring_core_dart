// The aspects that apply the application's annotations: each looks the
// compiled form of the annotation's expression up in the signature of the
// call (`MethodSignature.compiledExpression`) and evaluates it with
// MethodExpressions, which interprets the text when there is none.
import 'package:spel_attribute_checks/annotations.dart';
import 'package:spel_attribute_checks/method_expressions.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Applies `@KeepWhere`: filters the collection argument before the call,
/// or the collection the method returns after it.
@Aspect()
@Component()
class KeepWhereAspect {
  KeepWhereAspect(this.expressions);

  final MethodExpressions expressions;

  @Around('@annotation(keep)')
  Object? keep(ProceedingJoinPoint call, KeepWhere keep) {
    final signature = call.signature;
    bool test(String attribute, String text, Object? element) =>
        expressions.evaluate(
          text,
          signature.compiledExpression(KeepWhere, attribute, text),
          arguments: call.args,
          parameterNames: signature.parameterNames,
          root: KeepWhereRoot(element),
          element: element,
        ) ==
        true;

    if (keep.arguments case final text?) {
      final arguments = [...call.args];
      final index = switch (keep.elementsOf) {
        final name? => signature.parameterNames.indexOf(name),
        null => arguments.indexWhere((argument) => argument is Iterable),
      };
      final elements = arguments[index]! as List;
      arguments[index] = elements
          .where((element) => test('arguments', text, element))
          .toList();
      return call.proceed(arguments);
    }
    final text = keep.result!;
    final result = call.proceed()! as List;
    return result.where((element) => test('result', text, element)).toList();
  }
}

/// The calls `@Audited` recorded, in order.
@Component()
class AuditLog {
  final List<String> entries = [];
}

/// Applies `@Audited`: records the call when its condition holds and its
/// `unless` does not. The `@Audited` methods of `Ledger` are left to
/// `AuditedCommands`, which calls them itself.
@Aspect()
@Component()
class AuditAspect {
  AuditAspect(this.expressions, this.log);

  final MethodExpressions expressions;
  final AuditLog log;

  @Around('@annotation(audited) && !within(Ledger)')
  Object? audit(ProceedingJoinPoint call, Audited audited) {
    final signature = call.signature;
    bool holds(String attribute, String text, {Object? result}) =>
        expressions.evaluate(
          text,
          signature.compiledExpression(Audited, attribute, text),
          arguments: call.args,
          parameterNames: signature.parameterNames,
          result: result,
          variables: {'result': result},
        ) ==
        true;

    final condition = audited.condition;
    if (condition != null && !holds('condition', condition)) {
      return call.proceed();
    }
    final result = call.proceed();
    final unless = audited.unless;
    if (unless != null && holds('unless', unless, result: result)) {
      return result;
    }
    log.entries.add('${signature.name}(${call.args.join(', ')})');
    return result;
  }
}

/// A second call with the key of an earlier one.
class DuplicateCallException implements Exception {
  DuplicateCallException(this.key);

  final Object? key;

  @override
  String toString() => 'DuplicateCallException: $key was already handled';
}

/// Applies `@Idempotent`: refuses a call whose key an earlier call had.
@Aspect()
@Component()
class IdempotentAspect {
  IdempotentAspect(this.expressions);

  final MethodExpressions expressions;
  final Set<Object?> _keys = {};

  @Around('@annotation(idempotent)')
  Object? once(ProceedingJoinPoint call, Idempotent idempotent) {
    final signature = call.signature;
    final text = idempotent.key;
    final key = expressions.evaluate(
      text,
      signature.compiledExpression(Idempotent, 'key', text),
      arguments: call.args,
      parameterNames: signature.parameterNames,
    );
    if (!_keys.add(key)) {
      throw DuplicateCallException(key);
    }
    return call.proceed();
  }

  /// Forgets every key.
  void reset() => _keys.clear();
}
