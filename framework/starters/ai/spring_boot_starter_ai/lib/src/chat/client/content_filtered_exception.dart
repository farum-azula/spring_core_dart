import 'package:spring_boot_starter_ai/src/chat/model/guardrail_refusal.dart';

/// An answer a safety filter stopped, or a refusal, where a value was
/// expected (`entity<T>()`).
///
/// Spring AI (Java): `ContentFilteredException` (2.1).
class ContentFilteredException implements Exception {
  /// The answer stopped for [finishReason], with what [text] it has.
  const ContentFilteredException(this.finishReason, this.text);

  /// The provider's reason.
  final String? finishReason;

  /// What the answer said, often nothing.
  final String text;

  @override
  String toString() =>
      'ContentFilteredException: the answer was filtered ($finishReason)';
}

/// An answer a guard refused (`SafeGuardAdvisor`), where a value was
/// expected.
///
/// Spring AI (Java): `GuardrailRefusalException` (2.1).
class GuardrailRefusalException extends ContentFilteredException {
  /// The refusal saying [text].
  const GuardrailRefusalException(String text)
    : super(GuardrailRefusal.finishReason, text);

  @override
  String toString() => 'GuardrailRefusalException: $text';
}
