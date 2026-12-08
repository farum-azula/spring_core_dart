import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';

/// The protocol revisions, the newest first.
///
/// MCP: `LATEST_PROTOCOL_VERSION` of each revision's schema.
abstract final class McpProtocolVersions {
  /// The stateless revision: `server/discover`, no sessions, multi
  /// round-trip requests.
  static const v2026_07_28 = '2026-07-28';

  /// The last revision with `initialize` and sessions.
  static const v2025_11_25 = '2025-11-25';

  /// The revision before it.
  static const v2025_06_18 = '2025-06-18';

  /// The first revision of Streamable HTTP.
  static const v2025_03_26 = '2025-03-26';

  /// The revisions with `initialize`, the newest first.
  static const List<String> initialized = [
    v2025_11_25,
    v2025_06_18,
    v2025_03_26,
  ];
}

/// Who may keep a result of the 2026-07-28 revision that may be cached
/// (its `cacheScope`).
///
/// MCP: `CacheScope`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.CacheScope`.
enum McpCacheScope {
  /// The client that asked, in the same authorization context only.
  private,

  /// Any client: the result holds nothing of one user.
  public;

  /// The scope named [name] (`private` unless it is `public`).
  static McpCacheScope of(Object? name) =>
      '$name'.toLowerCase() == 'public' ? public : private;
}

/// Who a party is: its [name], [title], [version], [description],
/// [websiteUrl] and [icons].
///
/// MCP: `Implementation`.
final class McpImplementation {
  /// The party [name] of [version].
  const McpImplementation({
    required this.name,
    required this.version,
    this.title,
    this.description,
    this.websiteUrl,
    this.icons = const [],
  });

  /// The party of [json].
  factory McpImplementation.fromJson(Map<String, Object?> json) =>
      McpImplementation(
        name: McpJsonFields.requiredString(json, 'name'),
        version: McpJsonFields.requiredString(json, 'version'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        websiteUrl: McpJsonFields.string(json, 'websiteUrl'),
        icons: McpIcon._list(json),
      );

  /// The programmatic name.
  final String name;

  /// The version.
  final String version;

  /// The name for people, or `null`.
  final String? title;

  /// What it is, or `null`.
  final String? description;

  /// Its site, or `null`.
  final String? websiteUrl;

  /// Its icons.
  final List<McpIcon> icons;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': ?title,
    'version': version,
    'description': ?description,
    'websiteUrl': ?websiteUrl,
    if (icons.isNotEmpty) 'icons': [for (final icon in icons) icon.toJson()],
  };
}

/// An icon: its [src] (an `https:` or `data:` URL), [mimeType], [sizes]
/// and [theme].
///
/// MCP: `Icon`. Spring AI (Java): `@McpIcon`.
final class McpIcon {
  /// The icon at [src].
  const McpIcon(this.src, {this.mimeType, this.sizes = const [], this.theme});

  /// The icon of [json].
  factory McpIcon.fromJson(Map<String, Object?> json) => McpIcon(
    McpJsonFields.requiredString(json, 'src'),
    mimeType: McpJsonFields.string(json, 'mimeType'),
    sizes: McpJsonFields.strings(json, 'sizes'),
    theme: McpJsonFields.string(json, 'theme'),
  );

  /// Where it is.
  final String src;

  /// Its type, or `null`.
  final String? mimeType;

  /// Its sizes, such as `48x48` or `any`.
  final List<String> sizes;

  /// `light` or `dark`, or `null`.
  final String? theme;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'src': src,
    'mimeType': ?mimeType,
    if (sizes.isNotEmpty) 'sizes': sizes,
    'theme': ?theme,
  };

  static List<McpIcon> _list(Map<String, Object?> json) => [
    for (final icon in McpJsonFields.objects(json, 'icons'))
      McpIcon.fromJson(icon),
  ];
}

/// What a server offers: [tools], [resources] (with [resourcesSubscribe]),
/// [prompts], [completions], [logging], and whether each list says it
/// changed.
///
/// MCP: `ServerCapabilities`.
final class McpServerCapabilities {
  /// The capabilities.
  const McpServerCapabilities({
    this.tools = false,
    this.toolsListChanged = false,
    this.resources = false,
    this.resourcesSubscribe = false,
    this.resourcesListChanged = false,
    this.prompts = false,
    this.promptsListChanged = false,
    this.completions = false,
    this.logging = false,
    this.experimental = const {},
    this.extensions = const {},
  });

  /// The capabilities of [json].
  factory McpServerCapabilities.fromJson(Map<String, Object?> json) {
    bool flag(String feature, String name) => switch (json[feature]) {
      final Map<String, Object?> map => map[name] == true,
      _ => false,
    };
    return McpServerCapabilities(
      tools: json['tools'] != null,
      toolsListChanged: flag('tools', 'listChanged'),
      resources: json['resources'] != null,
      resourcesSubscribe: flag('resources', 'subscribe'),
      resourcesListChanged: flag('resources', 'listChanged'),
      prompts: json['prompts'] != null,
      promptsListChanged: flag('prompts', 'listChanged'),
      completions: json['completions'] != null,
      logging: json['logging'] != null,
      experimental: _object(json['experimental']),
      extensions: _object(json['extensions']),
    );
  }

  /// Whether it has tools.
  final bool tools;

  /// Whether it says when its tools change.
  final bool toolsListChanged;

  /// Whether it has resources.
  final bool resources;

  /// Whether a client may subscribe to a resource.
  final bool resourcesSubscribe;

  /// Whether it says when its resources change.
  final bool resourcesListChanged;

  /// Whether it has prompts.
  final bool prompts;

  /// Whether it says when its prompts change.
  final bool promptsListChanged;

  /// Whether it completes arguments.
  final bool completions;

  /// Whether it sends log messages.
  final bool logging;

  /// Experimental capabilities by name.
  final Map<String, Object?> experimental;

  /// Extensions by name, such as `io.modelcontextprotocol/tasks`.
  final Map<String, Object?> extensions;

  /// As JSON.
  Map<String, Object?> toJson() => {
    if (experimental.isNotEmpty) 'experimental': experimental,
    if (logging) 'logging': const <String, Object?>{},
    if (completions) 'completions': const <String, Object?>{},
    if (prompts) 'prompts': {if (promptsListChanged) 'listChanged': true},
    if (resources)
      'resources': {
        if (resourcesSubscribe) 'subscribe': true,
        if (resourcesListChanged) 'listChanged': true,
      },
    if (tools) 'tools': {if (toolsListChanged) 'listChanged': true},
    if (extensions.isNotEmpty) 'extensions': extensions,
  };
}

/// What a client offers, as it sent it: roots, sampling, elicitation,
/// experimental capabilities and extensions.
///
/// MCP: `ClientCapabilities`.
final class McpClientCapabilities {
  /// The capabilities of [json].
  const McpClientCapabilities([this.json = const {}]);

  /// The capabilities as sent.
  final Map<String, Object?> json;

  /// Whether the client lists its roots.
  bool get roots => json['roots'] != null;

  /// Whether the client samples its model.
  bool get sampling => json['sampling'] != null;

  /// Whether the client asks its user.
  bool get elicitation => json['elicitation'] != null;

  /// Whether the client asks its user with a form: `elicitation` without
  /// modes (before 2025-11-25) or with `form`.
  bool get elicitationForm => switch (json['elicitation']) {
    final Map<String, Object?> modes =>
      modes['form'] != null || modes['url'] == null,
    _ => false,
  };

  /// Whether the client sends its user to a page (`elicitation.url`,
  /// 2025-11-25).
  bool get elicitationUrl => switch (json['elicitation']) {
    final Map<String, Object?> modes => modes['url'] != null,
    _ => false,
  };

  /// As JSON.
  Map<String, Object?> toJson() => json;
}

/// Hints about what a tool does.
///
/// MCP: `ToolAnnotations`.
final class McpToolAnnotations {
  /// The hints.
  const McpToolAnnotations({
    this.title,
    this.readOnlyHint,
    this.destructiveHint,
    this.idempotentHint,
    this.openWorldHint,
  });

  /// The hints of [json].
  factory McpToolAnnotations.fromJson(Map<String, Object?> json) =>
      McpToolAnnotations(
        title: McpJsonFields.string(json, 'title'),
        readOnlyHint: McpJsonFields.boolean(json, 'readOnlyHint'),
        destructiveHint: McpJsonFields.boolean(json, 'destructiveHint'),
        idempotentHint: McpJsonFields.boolean(json, 'idempotentHint'),
        openWorldHint: McpJsonFields.boolean(json, 'openWorldHint'),
      );

  /// The tool's name for people.
  final String? title;

  /// It changes nothing.
  final bool? readOnlyHint;

  /// It may destroy (when not read-only).
  final bool? destructiveHint;

  /// Calling it again with the same arguments does nothing more.
  final bool? idempotentHint;

  /// It reaches outside the server.
  final bool? openWorldHint;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'title': ?title,
    'readOnlyHint': ?readOnlyHint,
    'destructiveHint': ?destructiveHint,
    'idempotentHint': ?idempotentHint,
    'openWorldHint': ?openWorldHint,
  };
}

/// A tool as a server lists it: its [name], [description], the JSON
/// schema of its arguments ([inputSchema]) and of its result
/// ([outputSchema]).
///
/// MCP: `Tool`. Spring AI (Java): the MCP Java SDK's `McpSchema.Tool`.
final class McpToolDefinition {
  /// The tool [name] of [inputSchema].
  const McpToolDefinition({
    required this.name,
    required this.inputSchema,
    this.title,
    this.description,
    this.outputSchema,
    this.annotations,
    this.icons = const [],
    this.meta,
  });

  /// The tool of [json].
  factory McpToolDefinition.fromJson(Map<String, Object?> json) =>
      McpToolDefinition(
        name: McpJsonFields.requiredString(json, 'name'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        inputSchema: McpJsonFields.object(json, 'inputSchema') ?? const {},
        outputSchema: McpJsonFields.object(json, 'outputSchema'),
        annotations: switch (json['annotations']) {
          final Map<String, Object?> map => McpToolAnnotations.fromJson(map),
          _ => null,
        },
        icons: McpIcon._list(json),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// The programmatic name.
  final String name;

  /// The name for people, or `null`.
  final String? title;

  /// What it does, for the model.
  final String? description;

  /// The arguments' JSON schema (an object).
  final Map<String, Object?> inputSchema;

  /// The structured result's JSON schema, or `null`.
  final Map<String, Object?>? outputSchema;

  /// Hints about it, or `null`.
  final McpToolAnnotations? annotations;

  /// Its icons.
  final List<McpIcon> icons;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': ?title,
    'description': ?description,
    'inputSchema': inputSchema,
    'outputSchema': ?outputSchema,
    if (annotations case final annotations?)
      'annotations': annotations.toJson(),
    if (icons.isNotEmpty) 'icons': [for (final icon in icons) icon.toJson()],
    '_meta': ?meta,
  };
}

/// Who a content is for, how much it matters and when it changed.
///
/// MCP: `Annotations`.
final class McpAnnotations {
  /// The annotations.
  const McpAnnotations({
    this.audience = const [],
    this.priority,
    this.lastModified,
  });

  /// The annotations of [json].
  factory McpAnnotations.fromJson(Map<String, Object?> json) => McpAnnotations(
    audience: [
      for (final role in McpJsonFields.strings(json, 'audience'))
        McpRole.of(role),
    ],
    priority: McpJsonFields.number(json, 'priority')?.toDouble(),
    lastModified: McpJsonFields.string(json, 'lastModified'),
  );

  /// Who it is for.
  final List<McpRole> audience;

  /// From 0 (optional) to 1 (required), or `null`.
  final double? priority;

  /// When it last changed, in ISO 8601 (`2026-11-29T10:00:00Z`), or
  /// `null`.
  final String? lastModified;

  /// As JSON.
  Map<String, Object?> toJson() => {
    if (audience.isNotEmpty) 'audience': [for (final r in audience) r.name],
    'priority': ?priority,
    'lastModified': ?lastModified,
  };

  static McpAnnotations? _of(Object? json) => switch (json) {
    final Map<String, Object?> map => McpAnnotations.fromJson(map),
    _ => null,
  };
}

/// The two sides of a conversation.
///
/// MCP: `Role`.
enum McpRole {
  /// The person.
  user,

  /// The model.
  assistant;

  /// The role named [name].
  static McpRole of(String name) => switch (name) {
    'assistant' => assistant,
    _ => user,
  };
}

/// What a tool returns, a prompt says or a resource embeds: text, an
/// image, audio, a link to a resource or a resource itself.
///
/// MCP: `ContentBlock`.
sealed class McpContent {
  const McpContent({this.annotations, this.meta});

  /// The content of [json], by its `type`.
  factory McpContent.fromJson(Map<String, Object?> json) {
    final annotations = McpAnnotations._of(json['annotations']);
    final meta = McpJsonFields.object(json, '_meta');
    return switch (json['type']) {
      'text' => McpTextContent(
        McpJsonFields.requiredString(json, 'text'),
        annotations: annotations,
        meta: meta,
      ),
      'image' => McpImageContent(
        McpJsonFields.requiredString(json, 'data'),
        McpJsonFields.requiredString(json, 'mimeType'),
        annotations: annotations,
        meta: meta,
      ),
      'audio' => McpAudioContent(
        McpJsonFields.requiredString(json, 'data'),
        McpJsonFields.requiredString(json, 'mimeType'),
        annotations: annotations,
        meta: meta,
      ),
      'resource_link' => McpResourceLink(McpResourceDefinition.fromJson(json)),
      'resource' => McpEmbeddedResource(
        McpResourceContents.fromJson(
          McpJsonFields.object(json, 'resource') ?? const {},
        ),
        annotations: annotations,
        meta: meta,
      ),
      final type => throw McpError(
        McpError.invalidParams,
        'Unknown content type: $type',
      ),
    };
  }

  /// Who it is for, or `null`.
  final McpAnnotations? annotations;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson();

  Map<String, Object?> _common() => {
    if (annotations case final annotations?)
      'annotations': annotations.toJson(),
    '_meta': ?meta,
  };
}

/// Text.
///
/// MCP: `TextContent`.
final class McpTextContent extends McpContent {
  /// The content of [text].
  const McpTextContent(this.text, {super.annotations, super.meta});

  /// The text.
  final String text;

  @override
  Map<String, Object?> toJson() => {
    'type': 'text',
    'text': text,
    ..._common(),
  };
}

/// An image, its bytes in base64.
///
/// MCP: `ImageContent`.
final class McpImageContent extends McpContent {
  /// The image of [data] (base64) and [mimeType].
  const McpImageContent(
    this.data,
    this.mimeType, {
    super.annotations,
    super.meta,
  });

  /// The bytes in base64.
  final String data;

  /// Such as `image/png`.
  final String mimeType;

  @override
  Map<String, Object?> toJson() => {
    'type': 'image',
    'data': data,
    'mimeType': mimeType,
    ..._common(),
  };
}

/// Audio, its bytes in base64.
///
/// MCP: `AudioContent`.
final class McpAudioContent extends McpContent {
  /// The audio of [data] (base64) and [mimeType].
  const McpAudioContent(
    this.data,
    this.mimeType, {
    super.annotations,
    super.meta,
  });

  /// The bytes in base64.
  final String data;

  /// Such as `audio/wav`.
  final String mimeType;

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'data': data,
    'mimeType': mimeType,
    ..._common(),
  };
}

/// A link to a [resource] the client may read.
///
/// MCP: `ResourceLink`.
final class McpResourceLink extends McpContent {
  /// The link to [resource].
  McpResourceLink(this.resource)
    : super(annotations: resource.annotations, meta: resource.meta);

  /// The resource.
  final McpResourceDefinition resource;

  @override
  Map<String, Object?> toJson() => {
    'type': 'resource_link',
    ...resource.toJson(),
  };
}

/// A resource's [contents] in the content itself.
///
/// MCP: `EmbeddedResource`.
final class McpEmbeddedResource extends McpContent {
  /// The resource of [contents].
  const McpEmbeddedResource(this.contents, {super.annotations, super.meta});

  /// The contents.
  final McpResourceContents contents;

  @override
  Map<String, Object?> toJson() => {
    'type': 'resource',
    'resource': contents.toJson(),
    ..._common(),
  };
}

/// A resource as a server lists it: its [uri], [name], [description],
/// [mimeType] and [size].
///
/// MCP: `Resource`.
final class McpResourceDefinition {
  /// The resource [name] at [uri].
  const McpResourceDefinition({
    required this.uri,
    required this.name,
    this.title,
    this.description,
    this.mimeType,
    this.size,
    this.annotations,
    this.icons = const [],
    this.meta,
  });

  /// The resource of [json].
  factory McpResourceDefinition.fromJson(Map<String, Object?> json) =>
      McpResourceDefinition(
        uri: McpJsonFields.requiredString(json, 'uri'),
        name: McpJsonFields.requiredString(json, 'name'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        mimeType: McpJsonFields.string(json, 'mimeType'),
        size: McpJsonFields.number(json, 'size')?.toInt(),
        annotations: McpAnnotations._of(json['annotations']),
        icons: McpIcon._list(json),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// Where it is.
  final String uri;

  /// The programmatic name.
  final String name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is, or `null`.
  final String? description;

  /// Its type, or `null`.
  final String? mimeType;

  /// Its size in bytes, or `null`.
  final int? size;

  /// Who it is for, or `null`.
  final McpAnnotations? annotations;

  /// Its icons.
  final List<McpIcon> icons;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'uri': uri,
    'name': name,
    'title': ?title,
    'description': ?description,
    'mimeType': ?mimeType,
    'size': ?size,
    if (annotations case final annotations?)
      'annotations': annotations.toJson(),
    if (icons.isNotEmpty) 'icons': [for (final icon in icons) icon.toJson()],
    '_meta': ?meta,
  };
}

/// Resources a URI template describes, such as `books://{isbn}`.
///
/// MCP: `ResourceTemplate`.
final class McpResourceTemplateDefinition {
  /// The template [name] of [uriTemplate] (RFC 6570).
  const McpResourceTemplateDefinition({
    required this.uriTemplate,
    required this.name,
    this.title,
    this.description,
    this.mimeType,
    this.annotations,
    this.icons = const [],
    this.meta,
  });

  /// The template of [json].
  factory McpResourceTemplateDefinition.fromJson(Map<String, Object?> json) =>
      McpResourceTemplateDefinition(
        uriTemplate: McpJsonFields.requiredString(json, 'uriTemplate'),
        name: McpJsonFields.requiredString(json, 'name'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        mimeType: McpJsonFields.string(json, 'mimeType'),
        annotations: McpAnnotations._of(json['annotations']),
        icons: McpIcon._list(json),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// The URI template.
  final String uriTemplate;

  /// The programmatic name.
  final String name;

  /// The name for people, or `null`.
  final String? title;

  /// What they are, or `null`.
  final String? description;

  /// Their type, or `null`.
  final String? mimeType;

  /// Who they are for, or `null`.
  final McpAnnotations? annotations;

  /// Their icons.
  final List<McpIcon> icons;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'uriTemplate': uriTemplate,
    'name': name,
    'title': ?title,
    'description': ?description,
    'mimeType': ?mimeType,
    if (annotations case final annotations?)
      'annotations': annotations.toJson(),
    if (icons.isNotEmpty) 'icons': [for (final icon in icons) icon.toJson()],
    '_meta': ?meta,
  };
}

/// What a resource holds: text or bytes.
///
/// MCP: `TextResourceContents`, `BlobResourceContents`.
sealed class McpResourceContents {
  const McpResourceContents(this.uri, {this.mimeType, this.meta});

  /// The contents of [json]: text when it has `text`, else bytes.
  factory McpResourceContents.fromJson(Map<String, Object?> json) {
    final uri = McpJsonFields.requiredString(json, 'uri');
    final mimeType = McpJsonFields.string(json, 'mimeType');
    final meta = McpJsonFields.object(json, '_meta');
    return switch (json) {
      {'text': final String text} => McpTextResourceContents(
        uri,
        text,
        mimeType: mimeType,
        meta: meta,
      ),
      {'blob': final String blob} => McpBlobResourceContents(
        uri,
        blob,
        mimeType: mimeType,
        meta: meta,
      ),
      _ => throw const McpError(
        McpError.invalidParams,
        'Resource contents have neither text nor blob',
      ),
    };
  }

  /// The resource's URI.
  final String uri;

  /// Its type, or `null`.
  final String? mimeType;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson();
}

/// A resource's text.
///
/// MCP: `TextResourceContents`.
final class McpTextResourceContents extends McpResourceContents {
  /// The [text] of [uri].
  const McpTextResourceContents(
    super.uri,
    this.text, {
    super.mimeType,
    super.meta,
  });

  /// The text.
  final String text;

  @override
  Map<String, Object?> toJson() => {
    'uri': uri,
    'mimeType': ?mimeType,
    'text': text,
    '_meta': ?meta,
  };
}

/// A resource's bytes, in base64.
///
/// MCP: `BlobResourceContents`.
final class McpBlobResourceContents extends McpResourceContents {
  /// The bytes [blob] (base64) of [uri].
  const McpBlobResourceContents(
    super.uri,
    this.blob, {
    super.mimeType,
    super.meta,
  });

  /// The bytes of [bytes].
  factory McpBlobResourceContents.ofBytes(
    String uri,
    List<int> bytes, {
    String? mimeType,
  }) => McpBlobResourceContents(uri, base64Encode(bytes), mimeType: mimeType);

  /// The bytes in base64.
  final String blob;

  @override
  Map<String, Object?> toJson() => {
    'uri': uri,
    'mimeType': ?mimeType,
    'blob': blob,
    '_meta': ?meta,
  };
}

/// A prompt as a server lists it: its [name], [description] and
/// [arguments].
///
/// MCP: `Prompt`.
final class McpPromptDefinition {
  /// The prompt [name].
  const McpPromptDefinition({
    required this.name,
    this.title,
    this.description,
    this.arguments = const [],
    this.icons = const [],
    this.meta,
  });

  /// The prompt of [json].
  factory McpPromptDefinition.fromJson(Map<String, Object?> json) =>
      McpPromptDefinition(
        name: McpJsonFields.requiredString(json, 'name'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        arguments: [
          for (final argument in McpJsonFields.objects(json, 'arguments'))
            McpPromptArgument.fromJson(argument),
        ],
        icons: McpIcon._list(json),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// The programmatic name.
  final String name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is for, or `null`.
  final String? description;

  /// Its arguments.
  final List<McpPromptArgument> arguments;

  /// Its icons.
  final List<McpIcon> icons;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': ?title,
    'description': ?description,
    if (arguments.isNotEmpty)
      'arguments': [for (final argument in arguments) argument.toJson()],
    if (icons.isNotEmpty) 'icons': [for (final icon in icons) icon.toJson()],
    '_meta': ?meta,
  };
}

/// An argument of a prompt.
///
/// MCP: `PromptArgument`.
final class McpPromptArgument {
  /// The argument [name].
  const McpPromptArgument({
    required this.name,
    this.title,
    this.description,
    this.required = false,
  });

  /// The argument of [json].
  factory McpPromptArgument.fromJson(Map<String, Object?> json) =>
      McpPromptArgument(
        name: McpJsonFields.requiredString(json, 'name'),
        title: McpJsonFields.string(json, 'title'),
        description: McpJsonFields.string(json, 'description'),
        required: json['required'] == true,
      );

  /// The programmatic name.
  final String name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is, or `null`.
  final String? description;

  /// Whether it must be given.
  final bool required;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': ?title,
    'description': ?description,
    if (required) 'required': true,
  };
}

/// One message of a prompt: its [role] and [content].
///
/// MCP: `PromptMessage`.
final class McpPromptMessage {
  /// The message of [content] by [role].
  const McpPromptMessage(this.role, this.content);

  /// A user's text.
  McpPromptMessage.user(String text) : this(McpRole.user, McpTextContent(text));

  /// The model's text.
  McpPromptMessage.assistant(String text)
    : this(McpRole.assistant, McpTextContent(text));

  /// The message of [json].
  factory McpPromptMessage.fromJson(Map<String, Object?> json) =>
      McpPromptMessage(
        McpRole.of('${json['role']}'),
        McpContent.fromJson(McpJsonFields.object(json, 'content') ?? const {}),
      );

  /// Who says it.
  final McpRole role;

  /// What is said.
  final McpContent content;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'role': role.name,
    'content': content.toJson(),
  };
}

/// What a tool call returns: its [content], its [structuredContent] (of
/// the tool's output schema) and whether it failed ([isError]).
///
/// MCP: `CallToolResult`.
final class McpCallToolResult implements McpCallToolOutcome {
  /// The result of [content].
  const McpCallToolResult(
    this.content, {
    this.structuredContent,
    this.isError = false,
    this.meta,
  });

  /// A result of [text].
  McpCallToolResult.text(String text, {bool isError = false})
    : this([McpTextContent(text)], isError: isError);

  /// The result of [json].
  factory McpCallToolResult.fromJson(Map<String, Object?> json) =>
      McpCallToolResult(
        [
          for (final content in McpJsonFields.objects(json, 'content'))
            McpContent.fromJson(content),
        ],
        structuredContent: json['structuredContent'],
        isError: json['isError'] == true,
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// What it returns.
  final List<McpContent> content;

  /// The JSON of the output schema, or `null`.
  final Object? structuredContent;

  /// Whether the tool failed (an error the model sees, not a protocol
  /// error).
  final bool isError;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  @override
  Map<String, Object?> toJson() => {
    'content': [for (final block in content) block.toJson()],
    'structuredContent': ?structuredContent,
    if (isError) 'isError': true,
    '_meta': ?meta,
  };
}

/// What a tool's handler answers a call with: its [McpCallToolResult], or,
/// in the 2026-07-28 revision, an `McpInputRequiredResult` that asks the
/// client for input first.
///
/// MCP: `CallToolResult | InputRequiredResult`. Spring AI (Java): the MCP
/// Java SDK's `CallToolOutcome`.
abstract interface class McpCallToolOutcome {
  /// As JSON.
  Map<String, Object?> toJson();
}

/// What a resource's handler answers a read with: its
/// [McpReadResourceResult], or an `McpInputRequiredResult`.
///
/// MCP: `ReadResourceResult | InputRequiredResult`. Spring AI (Java): the
/// MCP Java SDK's `ReadResourceOutcome`.
abstract interface class McpReadResourceOutcome {
  /// As JSON.
  Map<String, Object?> toJson();
}

/// What a prompt's handler answers with: its [McpGetPromptResult], or an
/// `McpInputRequiredResult`.
///
/// MCP: `GetPromptResult | InputRequiredResult`. Spring AI (Java): the MCP
/// Java SDK's `GetPromptOutcome`.
abstract interface class McpGetPromptOutcome {
  /// As JSON.
  Map<String, Object?> toJson();
}

/// What a prompt says: its [messages], with a [description].
///
/// MCP: `GetPromptResult`.
final class McpGetPromptResult implements McpGetPromptOutcome {
  /// The result of [messages].
  const McpGetPromptResult(this.messages, {this.description, this.meta});

  /// The result of [json].
  factory McpGetPromptResult.fromJson(Map<String, Object?> json) =>
      McpGetPromptResult(
        [
          for (final message in McpJsonFields.objects(json, 'messages'))
            McpPromptMessage.fromJson(message),
        ],
        description: McpJsonFields.string(json, 'description'),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// The messages.
  final List<McpPromptMessage> messages;

  /// What it is, or `null`.
  final String? description;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  @override
  Map<String, Object?> toJson() => {
    'description': ?description,
    'messages': [for (final message in messages) message.toJson()],
    '_meta': ?meta,
  };
}

/// What a resource holds: its [contents].
///
/// MCP: `ReadResourceResult`.
final class McpReadResourceResult implements McpReadResourceOutcome {
  /// The result of [contents].
  const McpReadResourceResult(this.contents, {this.meta});

  /// The result of [json].
  factory McpReadResourceResult.fromJson(Map<String, Object?> json) =>
      McpReadResourceResult([
        for (final contents in McpJsonFields.objects(json, 'contents'))
          McpResourceContents.fromJson(contents),
      ], meta: McpJsonFields.object(json, '_meta'));

  /// The contents.
  final List<McpResourceContents> contents;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  @override
  Map<String, Object?> toJson() => {
    'contents': [for (final c in contents) c.toJson()],
    '_meta': ?meta,
  };
}

/// What an argument may be: its [values] (at most 100), how many there
/// are ([total]) and whether there are more ([hasMore]).
///
/// MCP: `CompleteResult`.
final class McpCompleteResult {
  /// The completion of [values].
  const McpCompleteResult(this.values, {this.total, this.hasMore});

  /// The completion of [json].
  factory McpCompleteResult.fromJson(Map<String, Object?> json) {
    final completion = McpJsonFields.object(json, 'completion') ?? const {};
    return McpCompleteResult(
      McpJsonFields.strings(completion, 'values'),
      total: McpJsonFields.number(completion, 'total')?.toInt(),
      hasMore: McpJsonFields.boolean(completion, 'hasMore'),
    );
  }

  /// The most values a completion sends.
  static const maxValues = 100;

  /// The values.
  final List<String> values;

  /// How many there are, or `null`.
  final int? total;

  /// Whether there are more, or `null`.
  final bool? hasMore;

  /// As JSON: at most [maxValues] values, `hasMore` when there were more.
  Map<String, Object?> toJson() => {
    'completion': {
      'values': values.length > maxValues
          ? values.sublist(0, maxValues)
          : values,
      'total': ?(total ?? (values.length > maxValues ? values.length : null)),
      'hasMore': ?(hasMore ?? (values.length > maxValues ? true : null)),
    },
  };
}

/// The levels of a log message, the least severe first.
///
/// MCP: `LoggingLevel`.
enum McpLoggingLevel {
  /// Details for debugging.
  debug,

  /// Information.
  info,

  /// Normal but significant.
  notice,

  /// A warning.
  warning,

  /// An error.
  error,

  /// A critical condition.
  critical,

  /// Action must be taken now.
  alert,

  /// The system is unusable.
  emergency;

  /// The level named [name], or `null`.
  static McpLoggingLevel? of(Object? name) => [
    for (final level in values)
      if (level.name == name) level,
  ].firstOrNull;
}

Map<String, Object?> _object(Object? json) => switch (json) {
  final Map<String, Object?> map => map,
  _ => const {},
};
