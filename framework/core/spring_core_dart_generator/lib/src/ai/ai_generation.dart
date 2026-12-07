// spring_boot_starter_ai's part of the module build: a `@Tool` method's
// parameters are read from the model's JSON arguments (and described in
// the tool's schema), its result written as JSON.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

// Matched by URL (the generator does not depend on the starter).
const _tool = TypeChecker.fromUrl(
  'package:spring_boot_starter_ai/src/tool/tool_annotations.dart#Tool',
);
const _toolParam = TypeChecker.fromUrl(
  'package:spring_boot_starter_ai/src/tool/tool_annotations.dart#ToolParam',
);
const _mcpAnnotations =
    'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotations.dart';
const _mcpTool = TypeChecker.fromUrl('$_mcpAnnotations#McpTool');
const _mcpToolParam = TypeChecker.fromUrl('$_mcpAnnotations#McpToolParam');
const _mcpResource = TypeChecker.fromUrl('$_mcpAnnotations#McpResource');
const _mcpPrompt = TypeChecker.fromUrl('$_mcpAnnotations#McpPrompt');
const _mcpArg = TypeChecker.fromUrl('$_mcpAnnotations#McpArg');
const _mcpComplete = TypeChecker.fromUrl('$_mcpAnnotations#McpComplete');
const _mcpProgressToken = TypeChecker.fromUrl(
  '$_mcpAnnotations#McpProgressToken',
);
const _mcpSampling = TypeChecker.fromUrl('$_mcpAnnotations#McpSampling');
const _mcpElicitation = TypeChecker.fromUrl('$_mcpAnnotations#McpElicitation');
const _mcpLogging = TypeChecker.fromUrl('$_mcpAnnotations#McpLogging');
const _mcpProgress = TypeChecker.fromUrl('$_mcpAnnotations#McpProgress');
const _mcpToolListChanged = TypeChecker.fromUrl(
  '$_mcpAnnotations#McpToolListChanged',
);
const _mcpResourceListChanged = TypeChecker.fromUrl(
  '$_mcpAnnotations#McpResourceListChanged',
);
const _mcpPromptListChanged = TypeChecker.fromUrl(
  '$_mcpAnnotations#McpPromptListChanged',
);

// The MCP client's handlers: their one parameter and their result are the
// starter's own MCP types, which need no introspection.
const List<TypeChecker> _mcpClientHandlers = [
  _mcpSampling,
  _mcpElicitation,
  _mcpLogging,
  _mcpProgress,
  _mcpToolListChanged,
  _mcpResourceListChanged,
  _mcpPromptListChanged,
];

/// The part of `spring_boot_starter_ai` in the module build.
///
/// `@Tool` is a `@BeanMethodAnnotation()`: the core writes each `@Tool`
/// method into its bean's `annotatedMethods` (the parameters with their
/// types, defaults and annotations, a closure that calls it), from which
/// the starter makes the method's tool callback and its JSON Schema at
/// start, without reflection. This part says what that needs: each
/// parameter's class described both ways (read from the model's
/// arguments, and its properties for the schema), the result's written
/// out. And where the annotations go: `@Tool` on a public method of a
/// bean, `@ToolParam` on a parameter of a `@Tool` method. The MCP
/// server's `@McpTool`, `@McpResource`, `@McpPrompt` and `@McpComplete`
/// are the same kind, with `@McpToolParam`, `@McpArg` and
/// `@McpProgressToken` on their parameters; so are the MCP client's
/// `@McpSampling`, `@McpElicitation`, `@McpLogging`, `@McpProgress` and
/// list-changed handlers, whose types (the starter's MCP types) need no
/// introspection. It writes nothing of its own.
final class AiGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const AiGeneration();

  @override
  String get package => 'spring_boot_starter_ai';

  @override
  List<AnnotationPlacement> get placements => const [
    MethodPlacement([_tool], does: 'a model calls it as a tool'),
    ParameterPlacement(
      [_toolParam],
      methodNoun: 'a @Tool method',
      methodsWith: [_tool],
    ),
    MethodPlacement([_mcpTool], does: 'an MCP client calls it as a tool'),
    MethodPlacement([_mcpResource], does: 'an MCP client reads it'),
    MethodPlacement([_mcpPrompt], does: 'an MCP client gets it as a prompt'),
    MethodPlacement(
      [_mcpComplete],
      does: "it completes an MCP prompt's arguments",
    ),
    ParameterPlacement(
      [_mcpToolParam],
      methodNoun: 'an @McpTool method',
      methodsWith: [_mcpTool],
    ),
    ParameterPlacement(
      [_mcpArg],
      methodNoun: 'an @McpPrompt method',
      methodsWith: [_mcpPrompt],
    ),
    ParameterPlacement(
      [_mcpProgressToken],
      methodNoun: 'an MCP method',
      methodsWith: [_mcpTool, _mcpResource, _mcpPrompt],
    ),
    MethodPlacement(
      [_mcpSampling],
      does: "an MCP client answers a server's sampling with it",
    ),
    MethodPlacement(
      [_mcpElicitation],
      does: "an MCP client answers a server's elicitation with it",
    ),
    MethodPlacement(
      [_mcpLogging],
      does: "it gets an MCP server's log messages",
    ),
    MethodPlacement([_mcpProgress], does: "it gets an MCP server's progress"),
    MethodPlacement(
      [_mcpToolListChanged],
      does: "it gets an MCP server's changed tools",
    ),
    MethodPlacement(
      [_mcpResourceListChanged],
      does: "it gets an MCP server's changed resources",
    ),
    MethodPlacement(
      [_mcpPromptListChanged],
      does: "it gets an MCP server's changed prompts",
    ),
  ];

  @override
  AnnotatedMethodNeeds? methodNeeds(
    InterfaceType annotation,
    MethodElement method,
    ModuleScan scan,
  ) => _tool.isExactlyType(annotation) || _mcpTool.isExactlyType(annotation)
      ? (
          result: IntrospectionNeed.read,
          parameters: [
            for (final _ in method.formalParameters)
              IntrospectionNeed.read |
                  IntrospectionNeed.write |
                  IntrospectionNeed.validate,
          ],
        )
      : _mcpResource.isExactlyType(annotation) ||
            _mcpPrompt.isExactlyType(annotation) ||
            _mcpComplete.isExactlyType(annotation)
      ? (
          result: IntrospectionNeed.read,
          parameters: [
            for (final _ in method.formalParameters) IntrospectionNeed.write,
          ],
        )
      : _mcpClientHandlers.any((type) => type.isExactlyType(annotation))
      ? (
          result: IntrospectionNeed.none,
          parameters: [
            for (final _ in method.formalParameters) IntrospectionNeed.none,
          ],
        )
      : null;
}
