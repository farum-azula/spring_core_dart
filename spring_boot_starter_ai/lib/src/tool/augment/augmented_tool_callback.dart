import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/tool/augment/tool_input_schema_augmenter.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// What the model wrote into the added arguments of one tool call: the
/// tool's (augmented) [toolDefinition], the call's [rawInput] and the
/// [arguments] read from it.
///
/// Spring AI (Java): `AugmentedArgumentEvent<T>` (`toolDefinition`,
/// `rawInput`, `arguments`).
final class AugmentedArgumentEvent<T> {
  /// The event of [arguments] of a call of [toolDefinition].
  const AugmentedArgumentEvent(
    this.toolDefinition,
    this.rawInput,
    this.arguments,
  );

  /// The tool, with the added arguments in its schema.
  final ToolDefinition toolDefinition;

  /// The arguments as the model wrote them (JSON).
  final String rawInput;

  /// The added arguments read as a [T].
  final T? arguments;
}

/// What receives the added arguments of every call, before the tool runs.
///
/// Spring AI (Java): `Consumer<AugmentedArgumentEvent<T>>`.
typedef AugmentedArgumentConsumer<T> = FutureOr<void> Function(
  AugmentedArgumentEvent<T> event,
);

/// A tool whose input schema asks the model for more: the properties of
/// the `@Introspected` class [T] (its reasoning, how sure it is, what it
/// expects), which [argumentConsumer] receives with every call before the
/// tool runs. The tool itself is [delegate]'s, its metadata
/// (`returnDirect`, `requiresConfirmation`) too.
///
/// ```dart
/// @Introspected()
/// class Reasoning {
///   const Reasoning({required this.innerThought});
///
///   @JsonPropertyDescription('Why you call this tool, step by step')
///   final String innerThought;
/// }
///
/// const _log = SpringLog('weather.tools');
///
/// ToolCallback explained(ToolCallback weatherTool, ObjectMapper mapper) =>
///     AugmentedToolCallback<Reasoning>(
///       weatherTool,
///       mapper: mapper,
///       argumentConsumer: (event) => _log.info(
///         '${event.toolDefinition.name}: ${event.arguments?.innerThought}',
///       ),
///     );
/// ```
///
/// With [removeExtraArgumentsAfterProcessing] (the default) the added
/// arguments are taken out of the call's arguments before [delegate]
/// runs, so the tool never sees what only the application reads.
///
/// Spring AI (Java): `AugmentedToolCallback<T extends Record>` (whose
/// constructor takes `removeExtraArgumentsAfterProcessing` without a
/// default; here `true`, as `AugmentedToolCallbackProvider`'s builder).
final class AugmentedToolCallback<T> implements ToolCallback {
  /// The tool [delegate] asking the model for [T] too, read with [mapper]
  /// (a new `ObjectMapper()` unless given) and given to
  /// [argumentConsumer].
  factory AugmentedToolCallback(
    ToolCallback delegate, {
    ObjectMapper? mapper,
    AugmentedArgumentConsumer<T>? argumentConsumer,
    bool removeExtraArgumentsAfterProcessing = true,
  }) {
    final objectMapper = mapper ?? ObjectMapper();
    return AugmentedToolCallback._(
      delegate,
      objectMapper,
      ToolInputSchemaAugmenter.toAugmentedArgumentTypes<T>(objectMapper),
      argumentConsumer,
      removeExtraArgumentsAfterProcessing: removeExtraArgumentsAfterProcessing,
    );
  }

  AugmentedToolCallback._(
    this.delegate,
    this.mapper,
    List<AugmentedArgumentType> argumentTypes,
    this.argumentConsumer, {
    required this.removeExtraArgumentsAfterProcessing,
  }) : augmentedArgumentTypes = List.unmodifiable(argumentTypes),
       definition = ToolDefinition(
         name: delegate.definition.name,
         description: delegate.definition.description,
         inputSchema: ToolInputSchemaAugmenter.augmentToolInputSchema(
           delegate.definition.inputSchema,
           argumentTypes,
         ),
       );

  /// The tool that runs.
  final ToolCallback delegate;

  /// What reads the added arguments.
  final ObjectMapper mapper;

  /// What receives them, or `null` to only take them out.
  final AugmentedArgumentConsumer<T>? argumentConsumer;

  /// Whether they are taken out of the arguments [delegate] receives.
  final bool removeExtraArgumentsAfterProcessing;

  /// The arguments added to the schema.
  final List<AugmentedArgumentType> augmentedArgumentTypes;

  /// [delegate]'s definition with the added arguments in its schema.
  @override
  final ToolDefinition definition;

  /// [delegate]'s metadata.
  @override
  ToolMetadata get metadata => delegate.metadata;

  @override
  Future<String> call(String arguments, [ToolContext? context]) async =>
      await delegate.call(await _handle(arguments), context);

  // The arguments for [delegate]: the added ones given to the consumer,
  // and taken out.
  Future<String> _handle(String arguments) async {
    if (argumentConsumer == null && !removeExtraArgumentsAfterProcessing) {
      return arguments;
    }
    final decoded = arguments.trim().isEmpty
        ? const <String, Object?>{}
        : jsonDecode(arguments);
    if (decoded is! Map) {
      throw FormatException(
        'The arguments of tool "${definition.name}" are not a JSON object',
        arguments,
      );
    }
    final names = {for (final type in augmentedArgumentTypes) type.name};
    if (argumentConsumer case final consumer?) {
      final added = mapper.readValue<T>(
        jsonEncode({
          for (final MapEntry(:key, :value) in decoded.entries)
            if (names.contains(key)) key: value,
        }),
      );
      await consumer(AugmentedArgumentEvent(definition, arguments, added));
    }
    if (!removeExtraArgumentsAfterProcessing) {
      return arguments;
    }
    return jsonEncode({
      for (final MapEntry(:key, :value) in decoded.entries)
        if (!names.contains(key)) key: value,
    });
  }

  @override
  String toString() => 'AugmentedToolCallback(${definition.name})';
}

/// The tools of [delegate] (a `ToolCallbackProvider`, a bean with `@Tool`
/// methods, or a `ToolCallback`), each an [AugmentedToolCallback] asking
/// the model for [T] too.
///
/// ```dart
/// @Introspected()
/// class Reasoning {
///   const Reasoning({required this.innerThought});
///
///   @JsonPropertyDescription('Why you call this tool, step by step')
///   final String innerThought;
/// }
///
/// // [weatherTools]: a bean with `@Tool` methods, a provider or a tool.
/// Future<String?> weatherWithThoughts(
///   ChatClient chat,
///   Object weatherTools,
///   ObjectMapper mapper,
///   List<Reasoning?> thoughts,
/// ) => chat
///     .prompt('Weather in Lyon?')
///     .tools([
///       AugmentedToolCallbackProvider<Reasoning>(
///         weatherTools,
///         mapper: mapper,
///         argumentConsumer: (event) => thoughts.add(event.arguments),
///       ),
///     ])
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `AugmentedToolCallbackProvider<T extends Record>`
/// (its builder's `delegate` or `toolObject`, `argumentType`,
/// `argumentConsumer`, `removeExtraArgumentsAfterProcessing` true).
final class AugmentedToolCallbackProvider<T> implements ToolCallbackProvider {
  /// The provider of [delegate]'s tools asking the model for [T] too.
  AugmentedToolCallbackProvider(
    this.delegate, {
    required this.argumentConsumer,
    ObjectMapper? mapper,
    this.removeExtraArgumentsAfterProcessing = true,
  }) : mapper = mapper ?? ObjectMapper();

  /// Where the tools come from.
  final Object delegate;

  /// What receives the added arguments of every call.
  final AugmentedArgumentConsumer<T> argumentConsumer;

  /// What reads them.
  final ObjectMapper mapper;

  /// Whether they are taken out of the arguments the tools receive.
  final bool removeExtraArgumentsAfterProcessing;

  late final List<AugmentedArgumentType> _argumentTypes =
      ToolInputSchemaAugmenter.toAugmentedArgumentTypes<T>(mapper);

  final _augmented = Expando<AugmentedToolCallback<T>>('augmented tools');

  /// [delegate]'s tools, as they are now, each augmented (the same
  /// augmented tool for the same tool).
  @override
  List<ToolCallback> get toolCallbacks => [
    for (final tool in ToolCallbacks.from([delegate]))
      _augmented[tool] ??= AugmentedToolCallback._(
        tool,
        mapper,
        _argumentTypes,
        argumentConsumer,
        removeExtraArgumentsAfterProcessing:
            removeExtraArgumentsAfterProcessing,
      ),
  ];
}
