import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        IntrospectedMethod,
        IntrospectedParameter,
        JsonSchemaGenerator,
        JsonSchemaProperty,
        ObjectMapper;
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotations.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';

/// The MCP features of a bean's `@McpTool`, `@McpResource`, `@McpPrompt`
/// and `@McpComplete` methods.
///
/// Spring AI (Java): the specifications `AsyncMcpAnnotationProviders`
/// makes of annotated beans.
final class McpAnnotatedSpecifications {
  /// The features of [bean]'s annotated [methods], their arguments read
  /// and results written with [mapper].
  factory McpAnnotatedSpecifications.of(
    Object bean,
    Iterable<IntrospectedMethod<Object>> methods,
    ObjectMapper mapper,
  ) {
    final schemas = JsonSchemaGenerator(introspector: mapper.introspector);
    final specifications = McpAnnotatedSpecifications._();
    for (final method in methods) {
      if (method.annotation<McpTool>() case final tool?) {
        specifications.tools.add(_tool(bean, method, tool, mapper, schemas));
      }
      if (method.annotation<McpResource>() case final resource?) {
        if (McpUriTemplate(resource.uri).variables.isEmpty) {
          specifications.resources.add(
            _resource(bean, method, resource, mapper),
          );
        } else {
          specifications.resourceTemplates.add(
            _template(bean, method, resource, mapper),
          );
        }
      }
      if (method.annotation<McpPrompt>() case final prompt?) {
        specifications.prompts.add(_prompt(bean, method, prompt));
      }
      if (method.annotation<McpComplete>() case final complete?) {
        specifications.completions.add(_completion(bean, method, complete));
      }
    }
    return specifications;
  }

  McpAnnotatedSpecifications._();

  /// The tools.
  final List<McpToolSpecification> tools = [];

  /// The resources.
  final List<McpResourceSpecification> resources = [];

  /// The resource templates.
  final List<McpResourceTemplateSpecification> resourceTemplates = [];

  /// The prompts.
  final List<McpPromptSpecification> prompts = [];

  /// The completions.
  final List<McpCompletionSpecification> completions = [];

  /// Whether there are none.
  bool get isEmpty =>
      tools.isEmpty &&
      resources.isEmpty &&
      resourceTemplates.isEmpty &&
      prompts.isEmpty &&
      completions.isEmpty;

  static McpToolSpecification _tool(
    Object bean,
    IntrospectedMethod<Object> method,
    McpTool tool,
    ObjectMapper mapper,
    JsonSchemaGenerator schemas,
  ) {
    final outputSchema = switch (method.returnTypeInfo) {
      final type? when tool.generateOutputSchema && !method.isVoid =>
        _objectAtRoot(schemas.schemaOfType(type)),
      _ => null,
    };
    final arguments = [
      for (final parameter in method.parameters)
        if (!_isSpecial(parameter)) parameter,
    ];
    return McpToolSpecification(
      McpToolDefinition(
        name: tool.name ?? method.name,
        title: tool.title,
        description: tool.description.isEmpty ? method.name : tool.description,
        inputSchema: _withHeaders(
          tool.name ?? method.name,
          schemas.schemaOfProperties([
            for (final parameter in arguments) _property(parameter),
          ]),
          arguments,
        ),
        outputSchema: outputSchema,
        annotations: tool.annotations,
        icons: tool.icons,
        meta: tool.meta,
      ),
      (context, arguments) async {
        final result = await _invoke(bean, method, context, (parameter) {
          if (arguments.containsKey(parameter.name)) {
            return (
              mapper.treeToValue<Object?>(
                arguments[parameter.name],
                parameter.type,
              ),
            );
          }
          return null;
        });
        return switch (result) {
          final McpCallToolOutcome outcome => outcome,
          final String text => McpCallToolResult.text(text),
          null => McpCallToolResult.text('Done'),
          _ => McpCallToolResult(
            [McpTextContent(mapper.writeValueAsString(result))],
            structuredContent: outputSchema == null
                ? null
                : mapper.valueToTree(result),
          ),
        };
      },
      requiredCapabilities: tool.requiredCapabilities,
    );
  }

  // The schema with `x-mcp-header` on each property of a parameter of
  // `@McpToolParam(header: true)`, its value the parameter's name; a
  // parameter whose schema is not a string, an integer or a boolean is an
  // ArgumentError.
  static Map<String, Object?> _withHeaders(
    String tool,
    Map<String, Object?> schema,
    List<IntrospectedParameter> parameters,
  ) {
    final headers = [
      for (final parameter in parameters)
        if (parameter.annotations.whereType<McpToolParam>().firstOrNull
            case McpToolParam(header: true))
          parameter.name,
    ];
    if (headers.isEmpty) {
      return schema;
    }
    final properties = {
      ...?(schema['properties'] as Map<String, Object?>?),
    };
    for (final name in headers) {
      final property = {...?(properties[name] as Map<String, Object?>?)};
      if (!_mirrorable(property['type'])) {
        throw ArgumentError(
          'The parameter $name of the MCP tool $tool is a header '
          '(@McpToolParam(header: true)), which only a string, an integer or '
          'a boolean can be',
        );
      }
      properties[name] = {...property, 'x-mcp-header': name};
    }
    return {...schema, 'properties': properties};
  }

  static bool _mirrorable(Object? type) => switch (type) {
    'string' || 'integer' || 'boolean' => true,
    final List<Object?> types => types.any(_mirrorable),
    _ => false,
  };

  static McpResourceSpecification _resource(
    Object bean,
    IntrospectedMethod<Object> method,
    McpResource resource,
    ObjectMapper mapper,
  ) => McpResourceSpecification(
    McpResourceDefinition(
      uri: resource.uri,
      name: resource.name ?? method.name,
      title: resource.title,
      description: resource.description,
      mimeType: resource.mimeType,
      size: resource.size,
      annotations: resource.annotations,
      icons: resource.icons,
      meta: resource.meta,
    ),
    (context, uri) async => _contents(
      uri,
      resource.mimeType,
      await _invoke(bean, method, context, (parameter) => null),
      mapper,
    ),
    requiredCapabilities: resource.requiredCapabilities,
    ttl: Duration(milliseconds: resource.ttlMs),
    cacheScope: resource.cacheScope,
  );

  static McpResourceTemplateSpecification _template(
    Object bean,
    IntrospectedMethod<Object> method,
    McpResource resource,
    ObjectMapper mapper,
  ) => McpResourceTemplateSpecification(
    McpResourceTemplateDefinition(
      uriTemplate: resource.uri,
      name: resource.name ?? method.name,
      title: resource.title,
      description: resource.description,
      mimeType: resource.mimeType,
      annotations: resource.annotations,
      icons: resource.icons,
      meta: resource.meta,
    ),
    (context, uri, variables) async => _contents(
      uri,
      resource.mimeType,
      await _invoke(bean, method, context, (parameter) {
        if (variables[parameter.name] case final value?) {
          return (
            mapper.treeToValue<Object?>(
              parameter.type.type == String ? value : _scalar(value),
              parameter.type,
            ),
          );
        }
        return null;
      }),
      mapper,
    ),
    requiredCapabilities: resource.requiredCapabilities,
    ttl: Duration(milliseconds: resource.ttlMs),
    cacheScope: resource.cacheScope,
  );

  static McpPromptSpecification _prompt(
    Object bean,
    IntrospectedMethod<Object> method,
    McpPrompt prompt,
  ) {
    String nameOf(IntrospectedParameter parameter) =>
        _arg(parameter)?.name ?? parameter.name;
    return McpPromptSpecification(
      McpPromptDefinition(
        name: prompt.name ?? method.name,
        title: prompt.title,
        description: prompt.description,
        arguments: [
          for (final parameter in method.parameters)
            if (!_isSpecial(parameter))
              McpPromptArgument(
                name: nameOf(parameter),
                title: _arg(parameter)?.title,
                description: _arg(parameter)?.description,
                required: _arg(parameter)?.required ?? false,
              ),
        ],
        icons: prompt.icons,
        meta: prompt.meta,
      ),
      (context, arguments) async {
        final result = await _invoke(bean, method, context, (parameter) {
          if (arguments[nameOf(parameter)] case final value?) {
            return (value,);
          }
          return null;
        });
        return switch (result) {
          final McpGetPromptOutcome outcome => outcome,
          final List<McpPromptMessage> messages => McpGetPromptResult(
            messages,
            description: prompt.description,
          ),
          final McpPromptMessage message => McpGetPromptResult([
            message,
          ], description: prompt.description),
          _ => McpGetPromptResult([
            McpPromptMessage.user('${result ?? ''}'),
          ], description: prompt.description),
        };
      },
      requiredCapabilities: prompt.requiredCapabilities,
    );
  }

  static McpCompletionSpecification _completion(
    Object bean,
    IntrospectedMethod<Object> method,
    McpComplete complete,
  ) => McpCompletionSpecification(
    switch (complete.prompt) {
      final prompt? => McpCompletionReference.prompt(prompt),
      null => McpCompletionReference.resource(complete.uri!),
    },
    (context, request) async {
      final result = await _invoke(bean, method, context, (parameter) {
        if (parameter.type.type == McpCompleteRequest) {
          return (request,);
        }
        if (parameter.type.type == String) {
          return (request.value,);
        }
        return null;
      });
      return switch (result) {
        final McpCompleteResult result => result,
        final List<Object?> values => McpCompleteResult([
          for (final value in values) '$value',
        ]),
        _ => const McpCompleteResult([]),
      };
    },
  );

  static McpReadResourceOutcome _contents(
    String uri,
    String mimeType,
    Object? result,
    ObjectMapper mapper,
  ) => switch (result) {
    final McpReadResourceOutcome outcome => outcome,
    final McpResourceContents contents => McpReadResourceResult([contents]),
    final String text => McpReadResourceResult([
      McpTextResourceContents(uri, text, mimeType: mimeType),
    ]),
    final List<int> bytes => McpReadResourceResult([
      McpBlobResourceContents.ofBytes(uri, bytes, mimeType: mimeType),
    ]),
    _ => McpReadResourceResult([
      McpTextResourceContents(
        uri,
        mapper.writeValueAsString(result),
        mimeType: 'application/json',
      ),
    ]),
  };

  // Calls [method] of [bean]: a parameter of type McpRequestContext gets
  // [context], one of type McpMeta its _meta, one marked @McpProgressToken
  // its token, any other the value [valueOf] gives (a record, so a null is
  // a value), else its default, else null when nullable.
  static Future<Object?> _invoke(
    Object bean,
    IntrospectedMethod<Object> method,
    McpRequestContext context,
    (Object?,)? Function(IntrospectedParameter parameter) valueOf,
  ) async {
    final positional = <Object?>[];
    final named = <Symbol, Object?>{};
    for (final parameter in method.parameters) {
      final Object? value;
      if (parameter.type.type == McpRequestContext) {
        value = context;
      } else if (parameter.type.type == McpMeta) {
        value = McpMeta(context.meta);
      } else if (_isProgressToken(parameter)) {
        value = context.progressToken;
      } else if (valueOf(parameter) case (final given,)) {
        value = given;
      } else if (parameter.isNamed && !parameter.isRequired) {
        continue;
      } else if (parameter.hasDefaultValue) {
        value = parameter.defaultValue;
      } else if (parameter.type.nullable) {
        value = null;
      } else {
        throw McpError(
          McpError.invalidParams,
          'Missing argument: ${parameter.name}',
        );
      }
      if (parameter.symbol case final symbol?) {
        named[symbol] = value;
      } else {
        positional.add(value);
      }
    }
    final result = method.invoke(bean, positional, named);
    return result is Future<Object?> ? await result : result;
  }

  static bool _isSpecial(IntrospectedParameter parameter) =>
      parameter.type.type == McpRequestContext ||
      parameter.type.type == McpMeta ||
      parameter.type.type == McpCompleteRequest ||
      _isProgressToken(parameter);

  static bool _isProgressToken(IntrospectedParameter parameter) =>
      parameter.annotations.any((a) => a is McpProgressToken);

  static McpArg? _arg(IntrospectedParameter parameter) =>
      parameter.annotations.whereType<McpArg>().firstOrNull;

  // A template variable as JSON, for a parameter that is not a String: a
  // number or a boolean as it reads, else the text.
  static Object? _scalar(String value) {
    try {
      return jsonDecode(value);
    } on FormatException {
      return value;
    }
  }

  // The schema with its root `$ref` replaced by the definition it names,
  // so its root is the object MCP's revisions before 2026-07-28 ask for;
  // the other definitions stay for the nested references.
  static Map<String, Object?> _objectAtRoot(Map<String, Object?> schema) {
    final ref = schema[r'$ref'];
    final definitions = schema[r'$defs'];
    if (ref is! String ||
        !ref.startsWith(r'#/$defs/') ||
        definitions is! Map<String, Object?>) {
      return schema;
    }
    final name = ref.substring(r'#/$defs/'.length);
    final root = definitions[name];
    if (root is! Map<String, Object?>) {
      return schema;
    }
    final others = {...definitions}..remove(name);
    return {
      r'$schema': ?schema[r'$schema'],
      ...root,
      if (others.isNotEmpty) r'$defs': others,
    };
  }

  static JsonSchemaProperty _property(IntrospectedParameter parameter) {
    final param = parameter.annotations.whereType<McpToolParam>().firstOrNull;
    final nullable = parameter.type.nullable;
    return JsonSchemaProperty(
      parameter.name,
      parameter.type,
      required:
          (param?.required ?? true) &&
          parameter.isRequired &&
          !parameter.hasDefaultValue &&
          !nullable,
      nullable: nullable,
      annotations: [
        for (final annotation in parameter.annotations)
          if (annotation is! McpToolParam) annotation,
      ],
      description: switch (param?.description) {
        final description? when description.isNotEmpty => description,
        _ => null,
      },
    );
  }
}
