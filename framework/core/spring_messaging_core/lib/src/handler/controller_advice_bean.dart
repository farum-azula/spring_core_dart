import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/exception_handler_method.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;

/// A `@ControllerAdvice()` bean that takes the exceptions of message
/// handlers: the controllers it applies to, and its exception handlers.
///
/// Spring (Java): `MessagingAdviceBean`, which adapts spring-web's
/// `ControllerAdviceBean`.
final class ControllerAdviceBean(
  final ControllerAdvice? _annotation,
  @override final int order,
  final List<ExceptionHandlerMethod> Function() _readExceptionHandlers,
) implements Ordered {
  /// Its exception handlers, those of the most specific types first;
  /// read when first asked for, so a bean that applies to no endpoint of
  /// a handler is never read by it.
  late final List<ExceptionHandlerMethod> exceptionHandlers =
      _readExceptionHandlers();

  /// Whether the bean takes the exceptions of the handlers of
  /// [controller] (`null`: of a function, which only an advice of every
  /// controller takes).
  bool appliesTo(BeanDefinition<Object>? controller) {
    final annotation = _annotation;
    if (annotation == null ||
        (annotation.basePackages.isEmpty &&
            annotation.assignableTypes.isEmpty &&
            annotation.annotations.isEmpty)) {
      return true;
    }
    if (controller == null) {
      return false;
    }
    final source = controller.source ?? '';
    return annotation.basePackages.any(source.startsWith) ||
        annotation.assignableTypes.any(controller.types.contains) ||
        controller.annotations.any(
          (controllerAnnotation) =>
              annotation.annotations.contains(controllerAnnotation.runtimeType),
        );
  }
}
