import 'dart:async';

import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// A tool a model may call: its [definition], its [metadata], and [call],
/// which runs it on the arguments the model wrote.
///
/// `@Tool` methods of beans become tool callbacks (the generator writes
/// them); a function becomes one with `FunctionToolCallback`. Models only
/// read the definitions: the `ToolCallingAdvisor` runs the calls.
///
/// Spring AI (Java): `ToolCallback` (`getToolDefinition()`,
/// `getToolMetadata()`, `call(String)`, `call(String, ToolContext)`).
abstract interface class ToolCallback {
  /// What the model is told about the tool.
  ToolDefinition get definition;

  /// What the tool loop needs besides the definition.
  ToolMetadata get metadata;

  /// Runs the tool on [arguments] (JSON text) with [context] (values of
  /// the application, never sent to the model); the result as text,
  /// usually JSON.
  FutureOr<String> call(String arguments, [ToolContext? context]);
}

/// Values a tool receives from the application with a call and the model
/// never sees: the user, a tenant, a session.
///
/// Spring AI (Java): `ToolContext` (`getContext()`).
final class ToolContext {
  /// The context of [values].
  const ToolContext(this.values);

  /// The values, by name.
  final Map<String, Object?> values;
}
