import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObservationContext;
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// The context of a tool call's observation: the tool, the call's id and
/// arguments, and its result once it ran.
///
/// The arguments and the result are in the observation's keys only with
/// [ToolCallingContentObservationFilter]
/// (`spring.ai.tools.observations.include-content: true`).
///
/// Spring AI (Java): `ToolCallingObservationContext`.
final class ToolCallingObservationContext extends AiObservationContext {
  /// The context of the call [toolCallId] of the tool of [toolDefinition]
  /// with [toolCallArguments] (`{}` when empty).
  ToolCallingObservationContext(
    this.toolDefinition, {
    this.toolMetadata = const ToolMetadata(),
    this.toolType = 'function',
    this.toolCallId = '',
    String toolCallArguments = '{}',
  }) : toolCallArguments = toolCallArguments.trim().isEmpty
           ? '{}'
           : toolCallArguments;

  /// What the model was told about the tool.
  final ToolDefinition toolDefinition;

  /// What the tool loop needs besides the definition.
  final ToolMetadata toolMetadata;

  /// The kind of tool, `function`.
  final String toolType;

  /// The call's id.
  final String toolCallId;

  /// The call's arguments, JSON.
  final String toolCallArguments;

  /// What the tool gave back; `null` before it did.
  String? toolCallResult;

  /// The operation and the provider: a tool call of Spring AI.
  AiOperationMetadata get operationMetadata => AiOperationMetadata(
    AiOperationType.executeTool.value,
    AiProvider.springAi.value,
  );

  /// The tool call context of the observation of [context]; `null` for
  /// another observation.
  static ToolCallingObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final ToolCallingObservationContext tool => tool,
        _ => null,
      };
}

/// The low-cardinality keys of a tool call's observation.
///
/// Spring AI (Java): `ToolCallingObservationDocumentation.
/// LowCardinalityKeyNames`.
enum ToolCallingLowCardinalityKeyNames {
  /// The operation, `execute_tool`.
  aiOperationType('gen_ai.operation.name'),

  /// The provider, `spring_ai`.
  aiProvider('gen_ai.system'),

  /// The kind of Spring AI's work, `tool_call`.
  springAiKind('spring.ai.kind'),

  /// The tool's name.
  toolDefinitionName('spring.ai.tool.definition.name'),

  /// The kind of tool, `function`.
  toolType('spring.ai.tool.type');

  ToolCallingLowCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// The high-cardinality keys of a tool call's observation.
///
/// Spring AI (Java): `ToolCallingObservationDocumentation.
/// HighCardinalityKeyNames`.
enum ToolCallingHighCardinalityKeyNames {
  /// The tool's description.
  toolDefinitionDescription('spring.ai.tool.definition.description'),

  /// The JSON Schema of the tool's input.
  toolDefinitionSchema('spring.ai.tool.definition.schema'),

  /// The call's id.
  toolCallId('spring.ai.tool.call.id'),

  /// The call's arguments, with the content filter only.
  toolCallArguments('spring.ai.tool.call.arguments'),

  /// The call's result, with the content filter only.
  toolCallResult('spring.ai.tool.call.result');

  ToolCallingHighCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// What a tool call's observation is called and tagged with.
///
/// Spring AI (Java): `ToolCallingObservationConvention`.
abstract interface class ToolCallingObservationConvention
    implements AiObservationConvention<ToolCallingObservationContext> {}

/// Spring AI's names and tags of a tool call's observation:
/// `spring.ai.tool`, contextual name `execute_tool <tool>`.
///
/// - Low cardinality: `gen_ai.operation.name` (`execute_tool`),
///   `gen_ai.system` (`spring_ai`), `spring.ai.kind` (`tool_call`),
///   `spring.ai.tool.type`, `spring.ai.tool.definition.name`.
/// - High cardinality: the tool's description and input schema, the
///   call's id. Never the arguments or the result: see
///   [ToolCallingContentObservationFilter].
///
/// Spring AI (Java): `DefaultToolCallingObservationConvention`.
class DefaultToolCallingObservationConvention
    implements ToolCallingObservationConvention {
  /// The convention of observations named [name].
  const DefaultToolCallingObservationConvention({this.name = defaultName});

  /// The observation's name by default.
  static const defaultName = 'spring.ai.tool';

  @override
  final String name;

  @override
  String? contextualName(ToolCallingObservationContext context) =>
      '${AiOperationType.executeTool.value} ${context.toolDefinition.name}';

  @override
  Map<String, String> lowCardinalityKeyValues(
    ToolCallingObservationContext context,
  ) => {
    ToolCallingLowCardinalityKeyNames.aiOperationType.value:
        context.operationMetadata.operationType,
    ToolCallingLowCardinalityKeyNames.aiProvider.value:
        context.operationMetadata.provider,
    ToolCallingLowCardinalityKeyNames.springAiKind.value:
        SpringAiKind.toolCall.value,
    ToolCallingLowCardinalityKeyNames.toolType.value: context.toolType,
    ToolCallingLowCardinalityKeyNames.toolDefinitionName.value:
        context.toolDefinition.name,
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    ToolCallingObservationContext context,
  ) => {
    ToolCallingHighCardinalityKeyNames.toolDefinitionDescription.value:
        context.toolDefinition.description,
    ToolCallingHighCardinalityKeyNames.toolDefinitionSchema.value: jsonEncode(
      context.toolDefinition.inputSchema,
    ),
    ToolCallingHighCardinalityKeyNames.toolCallId.value: context.toolCallId,
  };
}

/// Puts a tool call's arguments and result into its observation's
/// high-cardinality keys: on with
/// `spring.ai.tools.observations.include-content: true` (a warning says
/// so at the start), never in production (they may be private).
///
/// Spring AI (Java): `ToolCallingContentObservationFilter`.
final class ToolCallingContentObservationFilter
    implements AiObservationFilter<ToolCallingObservationContext> {
  /// The filter.
  const ToolCallingContentObservationFilter();

  @override
  void map(ToolCallingObservationContext context) {
    final keys = context.highCardinalityKeyValues;
    keys[ToolCallingHighCardinalityKeyNames.toolCallArguments.value] =
        context.toolCallArguments;
    if (context.toolCallResult case final result?) {
      keys[ToolCallingHighCardinalityKeyNames.toolCallResult.value] = result;
    }
  }
}
