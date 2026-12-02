import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_client_handlers.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_spec.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_clients.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_stdio_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_tool_callbacks.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp_client_autoconfigure/mcp_client_properties.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show AllowedAddressesContributor, HttpTransport;

/// The MCP client's beans: a client per connection of
/// `spring.ai.mcp.client.streamable-http.connections` (on the
/// application's `HttpTransport`), `stdio.connections` and
/// `stdio.servers-configuration` (a process each), set by the beans'
/// `@McpSampling`, `@McpElicitation`, ... methods and the application's
/// `McpClientCustomizer` beans; and the servers' tools as
/// `mcpToolCallbacks`.
///
/// Spring AI (Java): `McpClientAutoConfiguration`,
/// `McpClientModernAutoConfiguration`,
/// `StreamableHttpHttpClientTransportAutoConfiguration`,
/// `StdioTransportAutoConfiguration`,
/// `McpClientAnnotationScannerAutoConfiguration` and
/// `McpToolCallbackAutoConfiguration`.
@Configuration()
@ConditionalOnProperty('spring.ai.mcp.client.enabled', havingValue: 'true')
class McpClientConfiguration {
  static const _log = SpringLog('spring.ai.mcp.client');

  /// The `@McpSampling`, `@McpElicitation`, `@McpLogging`, `@McpProgress`
  /// and list-changed methods of the beans, unless
  /// `annotation-scanner.enabled` is `false`.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnProperty(
    'spring.ai.mcp.client.annotation-scanner.enabled',
    havingValue: 'true',
    matchIfMissing: true,
  )
  McpClientHandlerRegistry mcpClientHandlerRegistry() =>
      McpClientHandlerRegistry();

  /// The clients; the application's own `McpClients` bean replaces them.
  /// A `modern` connection's client is the application's (outside any
  /// request); the clients of its requests are made as its `client-scope`
  /// says, each with the handlers and the customizers, all on one
  /// transport configuration (the headers of its tools' arguments
  /// shared). A `custom` scope without an `McpModernClientScope` bean
  /// stops the startup.
  ///
  /// Spring AI (Java): `McpClientModernAutoConfiguration
  /// .modernMcpSyncConnections`.
  @Bean()
  @ConditionalOnMissingBean()
  McpClients mcpClients(
    McpClientProperties properties,
    McpStreamableHttpClientProperties http,
    McpStdioClientProperties stdio,
    McpClientModernProperties modern,
    HttpTransport transport,
    ResourceLoader? resources,
    McpClientHandlerRegistry? handlers,
    List<McpClientCustomizer>? customizers,
    McpModernClientScope? clientScope,
  ) {
    McpClient client(
      String name,
      McpClientTransport on, [
      McpClientProtocol protocol = McpClientProtocol.legacy,
    ]) {
      final isModern = protocol == McpClientProtocol.modern;
      final spec = McpClientSpec(
        name,
        on,
        clientInfo: isModern
            ? McpImplementation(
                name: properties.name,
                version: properties.version,
              )
            : McpImplementation(
                name: '${properties.name} - $name',
                title: name,
                version: properties.version,
              ),
        protocol: protocol,
        requestTimeout: properties.requestTimeout,
        callTimeout: isModern ? modern.callTimeout : null,
        rootChangeNotification: properties.rootChangeNotification,
      );
      handlers?.apply(spec);
      for (final customizer in customizers ?? const <McpClientCustomizer>[]) {
        customizer.customize(name, spec);
      }
      return spec.build();
    }

    final processes = {
      ..._serversConfiguration(stdio.serversConfiguration, resources),
      ...stdio.connections,
    };
    final modernConnections = <McpModernConnection>[];
    McpClient httpClient(String name, McpStreamableHttpConnection connection) {
      final isModern = connection.protocol == McpClientProtocol.modern;
      final headers = McpToolParamHeaders();
      McpStreamableHttpClientTransport on({required bool listen}) =>
          McpStreamableHttpClientTransport(
            connection.uri,
            transport,
            modern: isModern,
            listen: listen,
            maxMessageSize: properties.maxMessageSize,
            toolParamHeaders: headers,
          );
      final application = client(
        name,
        on(listen: connection.listen),
        connection.protocol,
      );
      if (isModern) {
        if (connection.clientScope == McpClientScope.custom &&
            clientScope == null) {
          throw StateError(
            "The MCP connection '$name' sets client-scope=custom, but no "
            'McpModernClientScope bean is defined to select its clients.',
          );
        }
        modernConnections.add(
          connection.clientScope == McpClientScope.shared
              ? McpModernConnection.shared(application)
              : McpModernConnection(
                  application,
                  newClient: () =>
                      client(name, on(listen: false), connection.protocol),
                  scope: connection.clientScope,
                ),
        );
      }
      return application;
    }

    return McpClients(
      [
        for (final MapEntry(key: name, value: connection)
            in http.connections.entries)
          httpClient(name, connection),
        for (final MapEntry(key: name, value: connection) in processes.entries)
          client(
            name,
            McpStdioClientTransport(
              connection.command ??
                  (throw StateError(
                    'spring.ai.mcp.client.stdio.connections.$name.command is '
                    'not set',
                  )),
              arguments: connection.args,
              environment: connection.env,
              inheritEnvironment: stdio.inheritEnvironment,
              maxMessageSize: properties.maxMessageSize,
              onStderr: (line) => _log.info('[$name] $line'),
            ),
          ),
      ],
      initializeAtStart: properties.initialized,
      modernConnections: modernConnections,
    );
  }

  /// The HTTP servers' hosts, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor mcpClientAddresses(
    McpStreamableHttpClientProperties http,
  ) => AllowedAddressesContributor.of([
    for (final connection in http.connections.values) '${connection.uri}',
  ]);

  /// The servers' tools as tools of the chat models: those of the
  /// revisions before 2026-07-28 picked by the application's
  /// `McpToolFilter` and named by its `McpToolNamePrefixGenerator`, those
  /// of 2026-07-28 by its `McpModernToolFilter` and
  /// `McpModernToolNamePrefixGenerator` (`<connection>_<tool>` unless),
  /// the tool context sent as its `ToolContextToMcpMetaConverter` says;
  /// the 2026-07-28 connections' resolved for each request, through the
  /// client their `client-scope` gives it (an `McpModernClientScope` bean
  /// picks those of `custom`). An `McpToolFilter` without an
  /// `McpModernToolFilter` and a 2026-07-28 connection fail the startup:
  /// that connection's tools would not be filtered.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnProperty(
    'spring.ai.mcp.client.toolcallback.enabled',
    havingValue: 'true',
    matchIfMissing: true,
  )
  McpToolCallbackProvider mcpToolCallbacks(
    McpClients clients,
    McpClientModernProperties modern,
    McpToolFilter? filter,
    McpToolNamePrefixGenerator? names,
    McpModernToolFilter? modernFilter,
    McpModernToolNamePrefixGenerator? modernNames,
    ToolContextToMcpMetaConverter? metaConverter,
    McpModernClientScope? clientScope,
  ) {
    // Nothing of the tool context unless the application's converter bean
    // says what to share (Spring AI sends all of it).
    final converter = metaConverter ?? ToolContextToMcpMetaConverter.noOp;
    final modernConnections = clients.modernConnections;
    if (modernConnections.isNotEmpty) {
      final connections = [for (final c in modernConnections) c.name];
      if (filter != null && modernFilter == null) {
        throw StateError(
          'A McpToolFilter bean is defined, but it does not filter the tools '
          'of the MCP connections that use the MODERN protocol $connections. '
          'Define a McpModernToolFilter bean for them, for example '
          'McpModernToolFilter.acceptAll to expose all their tools.',
        );
      }
      if (names != null &&
          names is! DefaultMcpToolNamePrefixGenerator &&
          modernNames == null) {
        _log.warning(
          'The McpToolNamePrefixGenerator bean does not name the tools of '
          'the MCP connections that use the MODERN protocol $connections. '
          'They are named <connection>_<tool> unless a '
          'McpModernToolNamePrefixGenerator bean is defined.',
        );
      }
    }
    return McpToolCallbackProvider(
      [
        for (final client in clients.clients)
          if (client.protocol == McpClientProtocol.legacy) client,
      ],
      filter: filter,
      names: names,
      metaConverter: converter,
      unreachableCoolDown: modern.unreachableCoolDown,
      modern: modernConnections.isEmpty
          ? null
          : McpModernToolCallbackProvider(
              modernConnections,
              filter: modernFilter ?? McpModernToolFilter.acceptAll,
              names:
                  modernNames ??
                  McpModernToolNamePrefixGenerator.connectionPrefix,
              metaConverter: converter,
              unreachableCoolDown: modern.unreachableCoolDown,
              clientScope: clientScope,
            ),
    );
  }

  // The servers of a Claude Desktop JSON file ({"mcpServers": {name:
  // {command, args, env}}}, its first entry's servers), by name.
  //
  // Spring AI (Java): `McpStdioClientProperties.toServerParameters`.
  static Map<String, McpStdioConnection> _serversConfiguration(
    String? location,
    ResourceLoader? resources,
  ) {
    if (location == null || location.isEmpty) {
      return const {};
    }
    final resource =
        (resources ??
                (throw StateError(
                  'spring.ai.mcp.client.stdio.servers-configuration needs a '
                  'ResourceLoader',
                )))
            .getResource(location);
    if (!resource.supportsSyncRead) {
      throw StateError(
        'spring.ai.mcp.client.stdio.servers-configuration is a file or an '
        'embedded resource (resources:), not $location',
      );
    }
    final json = jsonDecode(resource.readAsStringSync());
    final servers = switch (json) {
      final Map<String, Object?> top when top.isNotEmpty => top.values.first,
      _ => null,
    };
    if (servers is! Map<String, Object?>) {
      throw StateError(
        'Failed to read stdio connection resource $location: no servers',
      );
    }
    return {
      for (final MapEntry(key: name, value: server) in servers.entries)
        if (server case final Map<String, Object?> parameters)
          name: McpStdioConnection()
            ..command = parameters['command'] as String?
            ..args = [...?(parameters['args'] as List<Object?>?)?.cast()]
            ..env = {
              ...?(parameters['env'] as Map<String, Object?>?)
                  ?.cast<String, String>(),
            },
    };
  }
}
