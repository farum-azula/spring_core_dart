import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';

/// A tool that failed while it ran, with what it failed with.
///
/// Spring AI (Java): `ToolExecutionException`.
final class ToolExecutionException implements Exception {
  /// The failure of the tool of [definition], caused by [cause].
  const ToolExecutionException(this.definition, this.cause, [this.stackTrace]);

  /// The tool that failed.
  final ToolDefinition definition;

  /// What it threw.
  final Object cause;

  /// Where it threw it.
  final StackTrace? stackTrace;

  @override
  String toString() =>
      'ToolExecutionException: tool "${definition.name}" failed: $cause';
}

/// Decides what a failed tool call becomes: a message for the model (it
/// may try another way), or a failure of the whole call.
///
/// Spring AI (Java): `ToolExecutionExceptionProcessor`.
abstract interface class ToolExecutionExceptionProcessor {
  /// The text sent to the model as the call's result, or a throw that
  /// fails the call.
  String process(ToolExecutionException exception);
}

/// The default: an `Exception` of the tool goes to the model as its
/// message (without its type: `Exception: no stock` is `no stock`; none,
/// or only Dart's `Instance of '<type>'` of a class without a `toString`,
/// `Exception occurred in tool: <name> (<type>)`), an `Error` (a bug)
/// fails the call in a [ToolExecutionException]; with [alwaysThrow] every
/// failure fails it (`spring.ai.tools.throw-exception-on-error`), and the
/// `Exception`s [rethrowIf] picks are thrown as they are.
///
/// An application's processor bean replaces the starter's:
///
/// ```dart
/// class QuotaExceededException implements Exception {}
///
/// @Configuration()
/// class ToolSetup {
///   @Bean()
///   ToolExecutionExceptionProcessor toolFailures() =>
///       DefaultToolExecutionExceptionProcessor(
///         rethrowIf: (error) => error is QuotaExceededException,
///       );
/// }
/// ```
///
/// Spring AI (Java): `DefaultToolExecutionExceptionProcessor` (a
/// `RuntimeException` to the model, the `rethrowExceptions` classes
/// rethrown, checked exceptions and `Error`s rethrown in the tool's
/// exception).
final class DefaultToolExecutionExceptionProcessor
    implements ToolExecutionExceptionProcessor {
  /// The processor; [alwaysThrow] fails the call on any failure.
  const DefaultToolExecutionExceptionProcessor({
    this.alwaysThrow = false,
    this.rethrowIf,
  });

  /// Whether every failure fails the call.
  final bool alwaysThrow;

  /// The failures thrown as they are (not in a [ToolExecutionException]).
  final bool Function(Object error)? rethrowIf;

  @override
  String process(ToolExecutionException exception) {
    final cause = exception.cause;
    if (cause is Error) {
      throw exception;
    }
    if (rethrowIf?.call(cause) ?? false) {
      Error.throwWithStackTrace(
        cause,
        exception.stackTrace ?? StackTrace.current,
      );
    }
    if (alwaysThrow) {
      throw exception;
    }
    final message = messageOf(cause);
    return message.trim().isEmpty
        ? 'Exception occurred in tool: ${exception.definition.name} '
              '(${cause.runtimeType})'
        : message;
  }

  /// The message of [cause]: its text without the `Exception: ` (or
  /// `<type>: `) it starts with; empty when it has none of its own
  /// (Dart's `Instance of '<type>'` of a class without a `toString`).
  static String messageOf(Object cause) {
    final text = '$cause';
    for (final prefix in ['${cause.runtimeType}: ', 'Exception: ']) {
      if (text.startsWith(prefix)) {
        return text.substring(prefix.length);
      }
    }
    return text == 'Exception' ||
            text == '${cause.runtimeType}' ||
            (text.startsWith("Instance of '") && text.endsWith("'"))
        ? ''
        : text;
  }
}
