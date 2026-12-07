import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// Spring AI's tools as MCP tools.
///
/// Spring AI (Java): `McpToolUtils`.
abstract final class McpToolUtils {
  /// The key of the request's [McpRequestContext] in the [ToolContext] a
  /// tool gets.
  ///
  /// Spring AI (Java): `McpToolUtils.TOOL_CONTEXT_MCP_EXCHANGE_KEY`.
  static const exchangeKey = 'exchange';

  /// [callback] as an MCP tool: its definition listed, a call's arguments
  /// sent to it as JSON, its text the call's content (an image's base64
  /// when [mimeType] is an image type). With [destructive] it is marked
  /// destructive (`destructiveHint`), so a client asks its user before it
  /// calls it; by default a tool that requires confirmation (its
  /// metadata) is.
  ///
  /// Spring AI (Java): `McpToolUtils.toAsyncToolSpecification`.
  static McpToolSpecification toToolSpecification(
    ToolCallback callback, {
    String? mimeType,
    bool? destructive,
  }) => McpToolSpecification(
    McpToolDefinition(
      name: callback.definition.name,
      description: callback.definition.description,
      inputSchema: callback.definition.inputSchema,
      annotations: destructive ?? callback.metadata.requiresConfirmation
          ? const McpToolAnnotations(
              readOnlyHint: false,
              destructiveHint: true,
            )
          : null,
    ),
    (context, arguments) async {
      final result = await callback.call(
        jsonEncode(arguments),
        ToolContext({exchangeKey: context}),
      );
      return switch (mimeType) {
        final type? when type.startsWith('image') => McpCallToolResult([
          McpImageContent(result, type),
        ]),
        _ => McpCallToolResult.text(result),
      };
    },
  );
}
