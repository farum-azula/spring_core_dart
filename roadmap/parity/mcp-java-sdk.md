# MCP Java SDK

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

The version Spring AI 2.1.0 uses.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `mcp` | out (fact), decided (a fact): The SDK's dependencies only (mcp-core and a JSON binding). |  |  |  |  |  |
| `mcp-core` | in | 151 / 176 | 25 | 0 | 383 / 809 | 0 / 0 |
| `mcp-json-jackson2` | out (fact), decided (a fact): The SDK's binding to a Java JSON library. |  |  |  |  |  |
| `mcp-json-jackson3` | out (fact), decided (a fact): The SDK's binding to a Java JSON library. |  |  |  |  |  |
| `mcp-test` | out (internal), proposed: The SDK's own JUnit test bases. |  |  |  |  |  |

## mcp-core

### Gap `io.modelcontextprotocol.client.transport.customizer.*RequestCustomizer*`, planned in unplanned: A customizer of each HTTP request of the MCP client (headers per request, such as a token); the transport sends fixed headers through the application's HttpTransport. (4)

- `io.modelcontextprotocol.client.transport.customizer`: `DelegatingMcpAsyncHttpClientRequestCustomizer`, `DelegatingMcpSyncHttpClientRequestCustomizer`, `McpAsyncHttpClientRequestCustomizer`, `McpAsyncHttpClientRequestCustomizer.Noop`

### Gap `io.modelcontextprotocol.client.transport.customizer.McpSync*`, planned in unplanned: A customizer of each HTTP request of the MCP client (synchronous form); the transport sends fixed headers through the application's HttpTransport. (1)

- `io.modelcontextprotocol.client.transport.customizer`: `McpSyncHttpClientRequestCustomizer`

### Gap `io.modelcontextprotocol.json.schema`, planned in unplanned: Validating a tool's arguments and structured result against its inputSchema and outputSchema; @McpTool arguments are read by the ObjectMapper and checked by their validation constraints, a specification written in code checks nothing. (3)

- `io.modelcontextprotocol.json.schema`: `JsonSchemaValidator`, `JsonSchemaValidator.ValidationResponse`, `JsonSchemaValidatorSupplier`

### Gap `io.modelcontextprotocol.modern.McpSchema$CancelledNotificationParams`, planned in unplanned: Cancelling a request (notifications/cancelled); neither the server nor the client sends or reads it. (1)

- `io.modelcontextprotocol.modern`: `McpSchema.CancelledNotificationParams`

### Gap `io.modelcontextprotocol.modern.McpSchema$DiscoverResult`, planned in unplanned: The client's server/discover; McpServer answers it, McpClient never asks (a 2026-07-28 client does not read the server's capabilities, info and instructions). (1)

- `io.modelcontextprotocol.modern`: `McpSchema.DiscoverResult`

### Gap `io.modelcontextprotocol.modern.McpSchema$ResourceUpdatedParams`, planned in unplanned: A typed resource update on the client (notifications/resources/updated); McpServer.notifyResourceUpdated sends it, the client passes it to its notifications stream only. (1)

- `io.modelcontextprotocol.modern`: `McpSchema.ResourceUpdatedParams`

### Gap `io.modelcontextprotocol.modern.client.SubscriptionEvent$ResourceUpdated`, planned in unplanned: A typed consumer of a resource's updates on the client (notifications/resources/updated); they reach the client's notifications stream only. (1)

- `io.modelcontextprotocol.modern.client`: `SubscriptionEvent.ResourceUpdated`

### Gap `io.modelcontextprotocol.modern.client.transport.McpHttpRequest*`, planned in unplanned: A customizer of each 2026-07-28 HTTP request of the MCP client and the request it sees; the transport sends fixed headers through the application's HttpTransport. (5)

- `io.modelcontextprotocol.modern.client.transport`: `McpHttpRequest`, `McpHttpRequest.Builder`, `McpHttpRequestCustomizer`, `McpHttpRequestCustomizer.Sync`, `McpHttpRequestHeaders`

### Gap `io.modelcontextprotocol.modern.server.SubscriptionRestriction`, planned in unplanned: Restricting per request what a subscriptions/listen stream may subscribe to; max-resource-subscriptions bounds the count only. (1)

- `io.modelcontextprotocol.modern.server`: `SubscriptionRestriction`

### Gap `io.modelcontextprotocol.server.McpAsyncListFilter`, planned in unplanned: Filtering what tools/list, resources/list and prompts/list show per request (by the transport context); the lists show every feature, as README "MCP servers and Spring Security" says. (1)

- `io.modelcontextprotocol.server`: `McpAsyncListFilter`

### Gap `io.modelcontextprotocol.server.McpSyncListFilter`, planned in unplanned: Filtering what tools/list, resources/list and prompts/list show per request (synchronous form); the lists show every feature. (1)

- `io.modelcontextprotocol.server`: `McpSyncListFilter`

### Gap `io.modelcontextprotocol.spec.JsonSchemaValidator$ValidationResponse`, planned in unplanned: The result of validating a tool's arguments or structured result against its JSON Schema (see io.modelcontextprotocol.json.schema). (1)

- `io.modelcontextprotocol.spec`: `JsonSchemaValidator.ValidationResponse`

### Gap `io.modelcontextprotocol.*McpSchema$ElicitationCompleteNotification`, planned in unplanned: The server's notifications/elicitation/complete after a URL elicitation; neither the server sends it nor the client reads it. (1)

- `io.modelcontextprotocol.spec`: `McpSchema.ElicitationCompleteNotification`

### Gap `io.modelcontextprotocol.*McpSchema$ResourcesUpdatedNotification`, planned in unplanned: A typed resource update on the client (notifications/resources/updated); McpServer.notifyResourceUpdated sends it, the client passes it to its notifications stream only. (1)

- `io.modelcontextprotocol.spec`: `McpSchema.ResourcesUpdatedNotification`

### Gap `io.modelcontextprotocol.util.ToolInputValidator`, planned in unplanned: Validating a tool's arguments against its inputSchema (see io.modelcontextprotocol.json.schema). (1)

- `io.modelcontextprotocol.util`: `ToolInputValidator`

### Gap `io.modelcontextprotocol.util.ToolNameValidator`, planned in unplanned: Checking a tool's name against the specification's rule (1 to 128 characters of letters, digits, _, - and .); neither the server nor the generator checks it. (1)

- `io.modelcontextprotocol.util`: `ToolNameValidator`

### Found types with members missing (131)

- `io.modelcontextprotocol.client.McpAsyncClient` (Dart `McpClient`), 16 of 29: `CREATE_MESSAGE_REQUEST_TYPE_REF`, `ELICITATION_COMPLETE_NOTIFICATION_TYPE_REF`, `INITIALIZE_RESULT_TYPE_REF`, `LOGGING_MESSAGE_NOTIFICATION_TYPE_REF`, `NEGOTIATED_PROTOCOL_VERSION`, `OBJECT_TYPE_REF`, `PAGINATED_REQUEST_TYPE_REF`, `PROGRESS_NOTIFICATION_TYPE_REF`, `closeGracefully`, `completeCompletion`, `getClientCapabilities`, `getCurrentInitializationResult`, `getServerInstructions`, `ping`, `subscribeResource`, `unsubscribeResource`
- `io.modelcontextprotocol.client.McpClient`, 2 of 2: `async`, `sync`
- `io.modelcontextprotocol.client.McpClient$AsyncSpec` (Dart `McpClientSpec`), 13 of 22: `applyElicitationDefaults`, `elicitationCompleteConsumer`, `elicitationCompleteConsumers`, `enableCallToolSchemaCaching`, `initializationTimeout`, `jsonSchemaValidator`, `loggingConsumer`, `progressConsumer`, `promptsChangeConsumer`, `resourcesChangeConsumer`, `resourcesUpdateConsumer`, `toolsChangeConsumer`, `urlElicitation`
- `io.modelcontextprotocol.client.transport.HttpClientStreamableHttpTransport` (Dart `McpStreamableHttpClientTransport`), 10 of 10: `BAD_REQUEST`, `METHOD_NOT_ALLOWED`, `NOT_FOUND`, `builder`, `closeGracefully`, `connect`, `protocolVersions`, `sendMessage`, `setExceptionHandler`, `unmarshalFrom`
- `io.modelcontextprotocol.client.transport.StdioClientTransport` (Dart `McpStdioClientTransport`), 9 of 9: `awaitForExit`, `closeGracefully`, `connect`, `getErrorSink`, `getProcessBuilder`, `handleOutbound`, `sendMessage`, `setStdErrorHandler`, `unmarshalFrom`
- `io.modelcontextprotocol.common.McpTransportContext` (Dart `McpRequestContext`), 5 of 5: `EMPTY`, `KEY`, `create`, `get`, `putAll`
- `io.modelcontextprotocol.modern.JsonRpc$JSONRPCMessage` (Dart `McpJsonRpcMessage`), 1 of 1: `jsonrpc`
- `io.modelcontextprotocol.modern.JsonRpc$JSONRPCNotification` (Dart `McpJsonRpcNotification`), 1 of 3: `jsonrpc`
- `io.modelcontextprotocol.modern.JsonRpc$JSONRPCRequest` (Dart `McpJsonRpcRequest`), 1 of 4: `jsonrpc`
- `io.modelcontextprotocol.modern.JsonRpc$JSONRPCResponse` (Dart `McpJsonRpcResponse`), 2 of 4: `error`, `jsonrpc`
- `io.modelcontextprotocol.modern.McpException` (Dart `McpError`), 2 of 3: `error`, `missingClientCapability`
- `io.modelcontextprotocol.modern.McpSchema$Annotations` (Dart `McpAnnotations`), 1 of 4: `builder`
- `io.modelcontextprotocol.modern.McpSchema$AudioContent` (Dart `McpAudioContent`), 3 of 7: `TYPE`, `builder`, `type`
- `io.modelcontextprotocol.modern.McpSchema$BlobResourceContents` (Dart `McpBlobResourceContents`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$CallToolResult` (Dart `McpCallToolResult`), 2 of 6: `builder`, `resultType`
- `io.modelcontextprotocol.modern.McpSchema$ClientCapabilities` (Dart `McpClientCapabilities`), 8 of 11: `NONE`, `builder`, `experimental`, `extensions`, `supportsElicitationForm`, `supportsElicitationUrl`, `supportsRoots`, `supportsSampling`
- `io.modelcontextprotocol.modern.McpSchema$CompleteRequest` (Dart `McpCompleteRequest`), 5 of 5: `argument`, `builder`, `context`, `meta`, `ref`
- `io.modelcontextprotocol.modern.McpSchema$CompleteResult` (Dart `McpCompleteResult`), 4 of 4: `completion`, `meta`, `of`, `resultType`
- `io.modelcontextprotocol.modern.McpSchema$Content` (Dart `McpContent`), 1 of 2: `type`
- `io.modelcontextprotocol.modern.McpSchema$CreateMessageRequest` (Dart `McpCreateMessageRequest`), 1 of 10: `builder`
- `io.modelcontextprotocol.modern.McpSchema$CreateMessageResult` (Dart `McpCreateMessageResult`), 4 of 9: `STOP_REASON_END_TURN`, `STOP_REASON_MAX_TOKENS`, `STOP_REASON_STOP_SEQUENCE`, `builder`
- `io.modelcontextprotocol.modern.McpSchema$ElicitResult` (Dart `McpElicitResult`), 4 of 6: `accept`, `builder`, `cancel`, `decline`
- `io.modelcontextprotocol.modern.McpSchema$EmbeddedResource` (Dart `McpEmbeddedResource`), 4 of 6: `TYPE`, `builder`, `resource`, `type`
- `io.modelcontextprotocol.modern.McpSchema$GetPromptResult` (Dart `McpGetPromptResult`), 2 of 5: `builder`, `resultType`
- `io.modelcontextprotocol.modern.McpSchema$Icon` (Dart `McpIcon`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ImageContent` (Dart `McpImageContent`), 3 of 7: `TYPE`, `builder`, `type`
- `io.modelcontextprotocol.modern.McpSchema$Implementation` (Dart `McpImplementation`), 1 of 7: `builder`
- `io.modelcontextprotocol.modern.McpSchema$InputRequest` (Dart `McpInputRequest`), 1 of 5: `elicitUrl`
- `io.modelcontextprotocol.modern.McpSchema$InputRequiredResult` (Dart `McpInputRequiredResult`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ListToolsResult` (Dart `McpToolListing`), 5 of 7: `builder`, `meta`, `nextCursor`, `resultType`, `ttlMs`
- `io.modelcontextprotocol.modern.McpSchema$LoggingLevel` (Dart `McpLoggingLevel`), 2 of 10: `fromValue`, `level`
- `io.modelcontextprotocol.modern.McpSchema$ModelPreferences` (Dart `McpModelPreferences`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ProgressParams` (Dart `McpProgressNotification`), 1 of 5: `meta`
- `io.modelcontextprotocol.modern.McpSchema$Prompt` (Dart `McpPromptDefinition`), 1 of 7: `builder`
- `io.modelcontextprotocol.modern.McpSchema$PromptArgument` (Dart `McpPromptArgument`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$PromptMessage` (Dart `McpPromptMessage`), 1 of 3: `builder`
- `io.modelcontextprotocol.modern.McpSchema$PromptReference` (Dart `McpCompletionReference`), 3 of 5: `builder`, `name`, `title`
- `io.modelcontextprotocol.modern.McpSchema$ReadResourceResult` (Dart `McpReadResourceResult`), 4 of 6: `builder`, `cacheScope`, `resultType`, `ttlMs`
- `io.modelcontextprotocol.modern.McpSchema$Resource` (Dart `McpResourceDefinition`), 1 of 10: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ResourceLink` (Dart `McpResourceLink`), 9 of 11: `TYPE`, `builder`, `description`, `mimeType`, `name`, `size`, `title`, `type`, `uri`
- `io.modelcontextprotocol.modern.McpSchema$ResourceReference` (Dart `McpCompletionReference`), 1 of 3: `uri`
- `io.modelcontextprotocol.modern.McpSchema$ResourceTemplate` (Dart `McpResourceTemplateDefinition`), 1 of 9: `builder`
- `io.modelcontextprotocol.modern.McpSchema$Root` (Dart `McpRoot`), 1 of 4: `builder`
- `io.modelcontextprotocol.modern.McpSchema$SamplingMessage` (Dart `McpSamplingMessage`), 1 of 3: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ServerCapabilities` (Dart `McpServerCapabilities`), 1 of 8: `builder`
- `io.modelcontextprotocol.modern.McpSchema$TextContent` (Dart `McpTextContent`), 3 of 6: `TYPE`, `builder`, `type`
- `io.modelcontextprotocol.modern.McpSchema$TextResourceContents` (Dart `McpTextResourceContents`), 1 of 5: `builder`
- `io.modelcontextprotocol.modern.McpSchema$Tool` (Dart `McpToolDefinition`), 1 of 9: `builder`
- `io.modelcontextprotocol.modern.McpSchema$ToolAnnotations` (Dart `McpToolAnnotations`), 1 of 6: `builder`
- `io.modelcontextprotocol.modern.client.McpAsyncClient` (Dart `McpClient`), 10 of 11: `completion`, `discover`, `listen`, `prompt`, `prompts`, `resource`, `resourceTemplates`, `resources`, `tool`, `tools`
- `io.modelcontextprotocol.modern.client.McpAsyncElicitationHandler` (Dart `McpElicitationHandler`), 1 of 1: `elicit`
- `io.modelcontextprotocol.modern.client.McpClient`, 4 of 5: `DEFAULT_MAX_LIST_PAGES`, `DEFAULT_ROUND_TIMEOUT`, `async`, `sync`
- `io.modelcontextprotocol.modern.client.transport.HttpClientMcpTransport` (Dart `McpStreamableHttpClientTransport`), 3 of 3: `builder`, `exchange`, `mirrorsToolParams`
- `io.modelcontextprotocol.modern.client.transport.McpClientTransport`, 2 of 2: `exchange`, `mirrorsToolParams`
- `io.modelcontextprotocol.modern.client.transport.StdioMcpClientTransport` (Dart `McpStdioClientTransport`), 2 of 3: `builder`, `exchange`
- `io.modelcontextprotocol.modern.server.HmacRequestStateCodec` (Dart `McpHmacRequestStateCodec`), 1 of 3: `builder`
- `io.modelcontextprotocol.modern.server.McpRequestContext`, 5 of 11: `isBlocking`, `method`, `primitiveName`, `requestId`, `transportContext`
- `io.modelcontextprotocol.modern.server.McpServer`, 4 of 5: `builder`, `closeGracefully`, `handleBlocking`, `handleNotification`
- `io.modelcontextprotocol.modern.server.feature.McpAsyncPrompt` (Dart `McpPromptSpecification`), 3 of 6: `completionHandler`, `of`, `withCompletionHandler`
- `io.modelcontextprotocol.modern.server.feature.McpAsyncResource` (Dart `McpResourceSpecification`), 1 of 3: `of`
- `io.modelcontextprotocol.modern.server.feature.McpAsyncResourceTemplate` (Dart `McpResourceTemplateSpecification`), 3 of 4: `completionHandler`, `of`, `withCompletionHandler`
- `io.modelcontextprotocol.modern.server.feature.McpAsyncTool` (Dart `McpToolSpecification`), 1 of 4: `of`
- `io.modelcontextprotocol.modern.server.feature.ToolsPage` (Dart `McpToolListing`), 3 of 5: `nextCursor`, `of`, `ttlMs`
- `io.modelcontextprotocol.modern.server.transport.HttpServletMcpTransport` (Dart `McpHttpServerTransport`), 6 of 6: `builder`, `closeGracefully`, `destroy`, `doDelete`, `doGet`, `doPost`
- `io.modelcontextprotocol.modern.server.transport.McpHeaderDecoder` (Dart `McpHeaderValues`), 2 of 2: `decodeValue`, `headers`
- `io.modelcontextprotocol.modern.server.transport.StdioMcpTransport` (Dart `McpStdioServerTransport`), 2 of 2: `closeGracefully`, `start`
- `io.modelcontextprotocol.server.McpAsyncServer` (Dart `McpServer`), 11 of 21: `closeGracefully`, `getServerCapabilities`, `listPrompts`, `listResourceTemplates`, `listResources`, `listTools`, `notifyPromptsListChanged`, `notifyResourcesListChanged`, `notifyResourcesUpdated`, `notifyToolsListChanged`, `sendElicitationComplete`
- `io.modelcontextprotocol.server.McpAsyncServerExchange` (Dart `McpRequestContext`), 4 of 8: `OBJECT_TYPE_REF`, `createElicitation`, `progressNotification`, `transportContext`
- `io.modelcontextprotocol.server.McpServer`, 3 of 3: `DEFAULT_SERVER_INFO`, `async`, `sync`
- `io.modelcontextprotocol.server.McpServer$AsyncSpecification` (Dart `McpServerSpec`), 10 of 20: `addToolFilter`, `capabilities`, `jsonMapper`, `jsonSchemaValidator`, `rootsChangeHandler`, `strictToolNameValidation`, `toolCall`, `toolFilters`, `uriTemplateManagerFactory`, `validateToolInputs`
- `io.modelcontextprotocol.server.McpServerFeatures$AsyncCompletionSpecification` (Dart `McpCompletionSpecification`), 2 of 2: `completionHandler`, `referenceKey`
- `io.modelcontextprotocol.server.McpServerFeatures$AsyncPromptSpecification` (Dart `McpPromptSpecification`), 2 of 2: `prompt`, `promptHandler`
- `io.modelcontextprotocol.server.McpServerFeatures$AsyncResourceSpecification` (Dart `McpResourceSpecification`), 2 of 2: `readHandler`, `resource`
- `io.modelcontextprotocol.server.McpServerFeatures$AsyncResourceTemplateSpecification` (Dart `McpResourceTemplateSpecification`), 2 of 2: `readHandler`, `resourceTemplate`
- `io.modelcontextprotocol.server.McpServerFeatures$AsyncToolSpecification` (Dart `McpToolSpecification`), 3 of 3: `builder`, `callHandler`, `tool`
- `io.modelcontextprotocol.server.McpStatelessAsyncServer` (Dart `McpServer`), 6 of 16: `closeGracefully`, `getServerCapabilities`, `listPrompts`, `listResourceTemplates`, `listResources`, `listTools`
- `io.modelcontextprotocol.server.McpStatelessServerFeatures$AsyncCompletionSpecification` (Dart `McpCompletionSpecification`), 2 of 2: `completionHandler`, `referenceKey`
- `io.modelcontextprotocol.server.McpStatelessServerFeatures$AsyncPromptSpecification` (Dart `McpPromptSpecification`), 2 of 2: `prompt`, `promptHandler`
- `io.modelcontextprotocol.server.McpStatelessServerFeatures$AsyncResourceSpecification` (Dart `McpResourceSpecification`), 2 of 2: `readHandler`, `resource`
- `io.modelcontextprotocol.server.McpStatelessServerFeatures$AsyncResourceTemplateSpecification` (Dart `McpResourceTemplateSpecification`), 2 of 2: `readHandler`, `resourceTemplate`
- `io.modelcontextprotocol.server.McpStatelessServerFeatures$AsyncToolSpecification` (Dart `McpToolSpecification`), 3 of 3: `builder`, `callHandler`, `tool`
- `io.modelcontextprotocol.server.transport.HttpServletStatelessServerTransport` (Dart `McpHttpServerTransport`), 11 of 11: `ACCEPT`, `APPLICATION_JSON`, `FAILED_TO_SEND_ERROR_RESPONSE`, `TEXT_EVENT_STREAM`, `UTF_8`, `builder`, `closeGracefully`, `destroy`, `doGet`, `doPost`, `setMcpHandler`
- `io.modelcontextprotocol.server.transport.HttpServletStreamableServerTransportProvider` (Dart `McpHttpServerTransport`), 17 of 17: `APPLICATION_JSON`, `ENDPOINT_EVENT_TYPE`, `FAILED_TO_SEND_ERROR_RESPONSE`, `MESSAGE_EVENT_TYPE`, `TEXT_EVENT_STREAM`, `UTF_8`, `builder`, `closeGracefully`, `destroy`, `doDelete`, `doGet`, `doPost`, `notifyClient`, `notifyClients`, `protocolVersions`, `responseError`, `setSessionFactory`
- `io.modelcontextprotocol.server.transport.StdioServerTransportProvider` (Dart `McpStdioServerTransport`), 4 of 4: `closeGracefully`, `notifyClient`, `notifyClients`, `setSessionFactory`
- `io.modelcontextprotocol.spec.McpClientTransport`, 2 of 2: `connect`, `setExceptionHandler`
- `io.modelcontextprotocol.spec.McpError`, 5 of 6: `URL_ELICITATION_REQUIRED`, `aggregateExceptionMessages`, `builder`, `findRootCause`, `getJsonRpcError`
- `io.modelcontextprotocol.spec.McpSchema$Annotations` (Dart `McpAnnotations`), 1 of 4: `builder`
- `io.modelcontextprotocol.spec.McpSchema$AudioContent` (Dart `McpAudioContent`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$BlobResourceContents` (Dart `McpBlobResourceContents`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$CallToolResult` (Dart `McpCallToolResult`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ClientCapabilities` (Dart `McpClientCapabilities`), 3 of 6: `builder`, `experimental`, `extensions`
- `io.modelcontextprotocol.spec.McpSchema$CompleteRequest` (Dart `McpCompleteRequest`), 5 of 5: `argument`, `builder`, `context`, `meta`, `ref`
- `io.modelcontextprotocol.spec.McpSchema$CompleteResult` (Dart `McpCompleteResult`), 2 of 2: `completion`, `meta`
- `io.modelcontextprotocol.spec.McpSchema$Content` (Dart `McpContent`), 1 of 1: `type`
- `io.modelcontextprotocol.spec.McpSchema$CreateMessageRequest` (Dart `McpCreateMessageRequest`), 1 of 10: `builder`
- `io.modelcontextprotocol.spec.McpSchema$CreateMessageResult` (Dart `McpCreateMessageResult`), 1 of 6: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ElicitResult` (Dart `McpElicitResult`), 1 of 4: `builder`
- `io.modelcontextprotocol.spec.McpSchema$EmbeddedResource` (Dart `McpEmbeddedResource`), 2 of 4: `builder`, `resource`
- `io.modelcontextprotocol.spec.McpSchema$GetPromptResult` (Dart `McpGetPromptResult`), 1 of 4: `builder`
- `io.modelcontextprotocol.spec.McpSchema$Icon` (Dart `McpIcon`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ImageContent` (Dart `McpImageContent`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$Implementation` (Dart `McpImplementation`), 1 of 7: `builder`
- `io.modelcontextprotocol.spec.McpSchema$JSONRPCMessage` (Dart `McpJsonRpcMessage`), 1 of 1: `jsonrpc`
- `io.modelcontextprotocol.spec.McpSchema$JSONRPCNotification` (Dart `McpJsonRpcNotification`), 1 of 3: `jsonrpc`
- `io.modelcontextprotocol.spec.McpSchema$JSONRPCRequest` (Dart `McpJsonRpcRequest`), 1 of 4: `jsonrpc`
- `io.modelcontextprotocol.spec.McpSchema$JSONRPCResponse` (Dart `McpJsonRpcResponse`), 2 of 4: `error`, `jsonrpc`
- `io.modelcontextprotocol.spec.McpSchema$ListToolsResult` (Dart `McpToolListing`), 3 of 4: `builder`, `meta`, `nextCursor`
- `io.modelcontextprotocol.spec.McpSchema$LoggingLevel` (Dart `McpLoggingLevel`), 2 of 10: `fromValue`, `level`
- `io.modelcontextprotocol.spec.McpSchema$LoggingMessageNotification` (Dart `McpLoggingMessage`), 2 of 5: `builder`, `meta`
- `io.modelcontextprotocol.spec.McpSchema$ModelPreferences` (Dart `McpModelPreferences`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ProgressNotification` (Dart `McpProgressNotification`), 2 of 6: `builder`, `meta`
- `io.modelcontextprotocol.spec.McpSchema$Prompt` (Dart `McpPromptDefinition`), 1 of 7: `builder`
- `io.modelcontextprotocol.spec.McpSchema$PromptArgument` (Dart `McpPromptArgument`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$PromptMessage` (Dart `McpPromptMessage`), 1 of 3: `builder`
- `io.modelcontextprotocol.spec.McpSchema$PromptReference` (Dart `McpCompletionReference`), 4 of 6: `builder`, `identifier`, `name`, `title`
- `io.modelcontextprotocol.spec.McpSchema$ReadResourceResult` (Dart `McpReadResourceResult`), 1 of 3: `builder`
- `io.modelcontextprotocol.spec.McpSchema$Resource` (Dart `McpResourceDefinition`), 1 of 10: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ResourceLink` (Dart `McpResourceLink`), 7 of 9: `builder`, `description`, `mimeType`, `name`, `size`, `title`, `uri`
- `io.modelcontextprotocol.spec.McpSchema$ResourceReference` (Dart `McpCompletionReference`), 2 of 4: `identifier`, `uri`
- `io.modelcontextprotocol.spec.McpSchema$ResourceTemplate` (Dart `McpResourceTemplateDefinition`), 1 of 9: `builder`
- `io.modelcontextprotocol.spec.McpSchema$Root` (Dart `McpRoot`), 1 of 4: `builder`
- `io.modelcontextprotocol.spec.McpSchema$SamplingMessage` (Dart `McpSamplingMessage`), 1 of 3: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ServerCapabilities` (Dart `McpServerCapabilities`), 2 of 9: `builder`, `mutate`
- `io.modelcontextprotocol.spec.McpSchema$TextContent` (Dart `McpTextContent`), 1 of 4: `builder`
- `io.modelcontextprotocol.spec.McpSchema$TextResourceContents` (Dart `McpTextResourceContents`), 1 of 5: `builder`
- `io.modelcontextprotocol.spec.McpSchema$Tool` (Dart `McpToolDefinition`), 1 of 9: `builder`
- `io.modelcontextprotocol.spec.McpSchema$ToolAnnotations` (Dart `McpToolAnnotations`), 2 of 7: `builder`, `returnDirect`
- `io.modelcontextprotocol.spec.McpServerSession`, 7 of 9: `closeGracefully`, `handle`, `init`, `isNotificationForLevelAllowed`, `sendNotification`, `sendRequest`, `setMinLoggingLevel`
- `io.modelcontextprotocol.spec.ProtocolVersions` (Dart `McpProtocolVersions`), 4 of 4: `MCP_2024_11_05`, `MCP_2025_03_26`, `MCP_2025_06_18`, `MCP_2025_11_25`
- `io.modelcontextprotocol.util.DefaultMcpUriTemplateManager` (Dart `McpUriTemplate`), 4 of 4: `extractVariableValues`, `getVariableNames`, `isUriTemplate`, `matches`
- `io.modelcontextprotocol.util.McpUriTemplateManager` (Dart `McpUriTemplate`), 4 of 4: `extractVariableValues`, `getVariableNames`, `isUriTemplate`, `matches`

### Left out

- **differs** (346)
  - `io.modelcontextprotocol.client.McpClient$SyncSpec` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous client's spec; the port is asynchronous everywhere (McpClientSpec).
  - `io.modelcontextprotocol.client.McpClientFeatures$Sync` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous client's features; the port is asynchronous everywhere (McpClientSpec's handlers and consumers).
  - `io.modelcontextprotocol.*McpSyncClient*` (10, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous client and its specs; the port is asynchronous everywhere (McpClient).
  - `io.modelcontextprotocol.*Sse*` (7, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP (with sessions, stateless, 2026-07-28) and stdio.
  - `io.modelcontextprotocol.*Transport$Builder` (5, proposed): A builder of a transport; the Dart transport takes its options as named constructor parameters.
  - `io.modelcontextprotocol.client.transport.HttpRequestSnapshot` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The request the authorization error handler sees; there is no such handler.
  - `io.modelcontextprotocol.client.transport.McpHttpClientTransportAuthorizationException` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The error a 401 or 403 throws to the authorization error handler; there is no such handler.
  - `io.modelcontextprotocol.client.transport.ServerParameters*` (2, proposed): The command, arguments and environment of a stdio server; McpStdioClientTransport takes them as parameters (spring.ai.mcp.client.stdio.connections.*).
  - `io.modelcontextprotocol.client.transport.customizer.*AuthorizationErrorHandler*` (6, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The handler of a 401 or 403 (to get a token and retry); there is none, a server that does not answer, for any reason, is left out and tried again after unreachable-cool-down.
  - `io.modelcontextprotocol.modern.JsonRpc` (1, proposed): The holder of the JSON-RPC records; McpJsonRpcMessage and its subclasses are top-level.
  - `io.modelcontextprotocol.modern.JsonRpc$InvalidMessageException` (1, proposed): A message that is not JSON-RPC; the server answers parseError or invalidRequest (McpError), the client drops and logs it.
  - `io.modelcontextprotocol.*McpSchema` (2, proposed): The holder of the schema's records; the port's schema types are top-level Mcp* classes.
  - `io.modelcontextprotocol.*McpSchema$*$Builder` (103, proposed): A builder; the schema type takes its fields as named constructor parameters.
  - `io.modelcontextprotocol.modern.McpSchema$CacheableResult` (1, proposed): A result with cache hints; McpToolListing, McpReadResourceResult and the server's lists carry ttlMs and cacheScope.
  - `io.modelcontextprotocol.*McpSchema$CallToolRequest` (2, proposed): The params of tools/call; McpClient.callTool(name, arguments, meta:) takes them, McpServer reads them into the handler's arguments.
  - `io.modelcontextprotocol.*McpSchema$ClientCapabilities$*` (10, proposed): The parts of the client's capabilities (elicitation form and url, roots, sampling); McpClientCapabilities has them as fields.
  - `io.modelcontextprotocol.*McpSchema$Complete*$*` (6, proposed): The parts of a completion request and result (argument, context, values); McpCompleteRequest and McpCompleteResult have them as fields.
  - `io.modelcontextprotocol.*McpSchema$CreateMessageInputRequest` (1, proposed): A sampling input request; McpInputRequest.createMessage.
  - `io.modelcontextprotocol.*McpSchema$CreateMessageRequest$ContextInclusionStrategy` (2, proposed): The context a sampling includes; McpCreateMessageRequest holds includeContext as a String.
  - `io.modelcontextprotocol.*McpSchema$ElicitFormRequest` (2, proposed): A form elicitation; McpElicitRequest with the form mode.
  - `io.modelcontextprotocol.*McpSchema$ElicitInputRequest` (1, proposed): An elicitation input request; McpInputRequest.elicit.
  - `io.modelcontextprotocol.*McpSchema$ElicitUrlRequest` (2, proposed): A URL elicitation; McpElicitRequest with the url mode.
  - `io.modelcontextprotocol.*McpSchema$ErrorCodes` (2, proposed): The JSON-RPC and MCP error codes; McpError's constants (parseError, invalidRequest, methodNotFound, invalidParams, internalError and the MCP ones).
  - `io.modelcontextprotocol.*McpSchema$GetPromptRequest` (2, proposed): The params of prompts/get; McpClient.getPrompt(name, arguments) takes them, McpServer reads them into the handler's arguments.
  - `io.modelcontextprotocol.modern.McpSchema$InputRequired` (1, proposed): The interface of an input-required result; McpInputRequiredResult.
  - `io.modelcontextprotocol.modern.McpSchema$ListChangedParams` (1, proposed): The params of a list_changed notification; the server writes it, the client passes it to its change consumers.
  - `io.modelcontextprotocol.*McpSchema$ListPromptsResult` (2, proposed): The result of prompts/list; McpClient.listPrompts returns the prompts of every page, McpServer writes the result.
  - `io.modelcontextprotocol.*McpSchema$ListResourceTemplatesResult` (2, proposed): The result of resources/templates/list; McpClient.listResourceTemplates returns the templates of every page, McpServer writes the result.
  - `io.modelcontextprotocol.*McpSchema$ListResourcesResult` (2, proposed): The result of resources/list; McpClient.listResources returns the resources of every page, McpServer writes the result.
  - `io.modelcontextprotocol.*McpSchema$ListRootsInputRequest` (1, proposed): A roots input request; McpInputRequest.listRoots.
  - `io.modelcontextprotocol.*McpSchema$ListRootsResult` (2, proposed): The result of roots/list; McpRequestContext.listRoots returns the roots, McpClient answers with its own.
  - `io.modelcontextprotocol.*McpSchema$*Data` (2, proposed): The data of an error (a missing capability, an unsupported version); McpError.data holds it as JSON.
  - `io.modelcontextprotocol.*McpSchema$ModelHint` (2, proposed): A model hint of a sampling; McpModelPreferences holds the hints' names.
  - `io.modelcontextprotocol.*McpSchema$Paginated*` (3, proposed): A paged request or result; McpServer pages its lists (page-size) and McpClient reads every page (maxPages).
  - `io.modelcontextprotocol.*McpSchema$ReadResourceRequest` (2, proposed): The params of resources/read; McpClient.readResource(uri) takes them, McpServer reads them for the handler.
  - `io.modelcontextprotocol.*McpSchema$Result` (2, proposed): The interface of a result; each result is its own Mcp* class.
  - `io.modelcontextprotocol.modern.McpSchema$ResultType` (1, proposed): complete or input_required; a handler returns McpCallToolResult or McpInputRequiredResult (McpCallToolOutcome and the other outcomes).
  - `io.modelcontextprotocol.*McpSchema$ServerCapabilities$*` (10, proposed): The parts of the server's capabilities (tools, resources, prompts, completions, logging); McpServerCapabilities has them as fields.
  - `io.modelcontextprotocol.*McpSchema$SubscriptionFilter` (1, proposed): What a listen stream asks for; the client's listenFilter is a JSON map, the server reads it.
  - `io.modelcontextprotocol.modern.McpSchema$SubscriptionsAcknowledgedParams` (1, proposed): The acknowledgement of a listen stream; McpHttpServerTransport sends notifications/subscriptions/acknowledged itself.
  - `io.modelcontextprotocol.*McpSchema$SubscriptionsListen*` (2, proposed): The subscriptions/listen request and result; the client's listen stream sends its listenFilter, McpHttpServerTransport serves the stream.
  - `io.modelcontextprotocol.*McpSchema$UnknownInputRequest` (1, proposed): An input request of an unknown kind; McpInputRequest keeps its method and params.
  - `io.modelcontextprotocol.modern.ToolParamHeaderAnnotations*` (4, proposed): Parses the x-mcp-header annotations of a tool's schema; McpToolParamHeaders learns them from tools/list on the client, the generator writes them from @McpToolParam(header) on the server.
  - `io.modelcontextprotocol.modern.client.McpAsyncClient$*Spec` (7, proposed): Fluent specs of a call (arguments, meta, progress, timeouts, a call's own elicitation handlers, callOnce); McpClient's methods take the request's fields (callTool(name, arguments, meta:, onProgress:)), the client's handlers answer input requests within its timeouts.
  - `io.modelcontextprotocol.modern.client.McpClient$*Builder` (2, proposed): A builder of the client; McpClient takes its name, transport, info, timeouts, maxInputRounds and handlers as named parameters (McpClientSpec in an application).
  - `io.modelcontextprotocol.modern.client.McpClient$SyncBuilder` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous client's builder; the port is asynchronous everywhere (McpClient).
  - `io.modelcontextprotocol.modern.client.Mcp*Exception` (7, proposed): The 2026-07-28 client's errors (a missing input handler, too many input rounds, an invalid result, a missing capability, a lost answer or subscription); the client throws an McpError with the JSON-RPC code and a message naming the server.
  - `io.modelcontextprotocol.modern.client.McpSync*` (2, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): A synchronous handler or listener of the client; the port is asynchronous everywhere (McpElicitationHandler, McpClientSpec's consumers).
  - `io.modelcontextprotocol.modern.client.McpTimeoutException*` (2, proposed): A timeout of a call or a round; the client throws a TimeoutException naming the server and the method.
  - `io.modelcontextprotocol.modern.client.SubscriptionEvent*` (5, proposed): The events of a listen stream; with listen true a connection passes the list changes to McpClientSpec's change consumers and the @Mcp*ListChanged methods, every notification to McpClient.notifications.
  - `io.modelcontextprotocol.modern.client.transport.McpHttpAuthorizationErrorHandler*` (2, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The handler of a 401 or 403 (to get a token and retry); there is none, a server that does not answer, for any reason, is left out and tried again after unreachable-cool-down.
  - `io.modelcontextprotocol.modern.client.transport.McpHttpResponseInfo` (1, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The response the authorization error handler sees; there is no such handler.
  - `io.modelcontextprotocol.modern.client.transport.McpHttpStatusException` (1, proposed): An HTTP status the transport did not expect; the client fails the request with an McpError naming the server.
  - `io.modelcontextprotocol.modern.server.HmacRequestStateCodec$Builder` (1, proposed): A builder of the codec; McpHmacRequestStateCodec.ofSecret with the secret and the time to live.
  - `io.modelcontextprotocol.modern.server.InputResponses` (1, proposed): Reads a typed input response; McpRequestContext.inputResponse, elicitResult, createMessageResult and listRootsResult.
  - `io.modelcontextprotocol.modern.server.McpAsyncNotifier` (1, proposed): Progress and notifications from a handler; McpRequestContext.progress and log.
  - `io.modelcontextprotocol.modern.server.McpFeature` (1, proposed): A pluggable feature of the server (its methods, capabilities, completions); McpServer serves the specification's methods itself.
  - `io.modelcontextprotocol.modern.server.McpHeader*` (3, proposed): The 2026-07-28 headers a handler reads (Mcp-Param-*); McpRequestContext.transport has the request's headers, decoded as McpHeaderValues says.
  - `io.modelcontextprotocol.modern.server.McpServer$Builder` (1, proposed): A builder of the server; McpServer takes its info, features, capabilities and limits as named parameters (McpServerSpec in an application).
  - `io.modelcontextprotocol.modern.server.McpSync*` (5, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous notifier and response; the port is asynchronous everywhere (McpRequestContext.progress and log).
  - `io.modelcontextprotocol.modern.server.feature.McpAsyncCompletionHandler` (1, proposed): The completion handler; McpCompletionSpecification takes it as a function.
  - `io.modelcontextprotocol.modern.server.feature.McpAsync*$Handler` (3, proposed): The handler of a feature; McpToolSpecification, McpResourceSpecification and McpPromptSpecification take it as a function.
  - `io.modelcontextprotocol.modern.server.feature.*Repository` (3, proposed): The repositories of a server's tools, resources and prompts; McpServer holds them, changed at runtime with addTool, removeTool, addResource, addPrompt and the others.
  - `io.modelcontextprotocol.modern.server.feature.McpChange*` (3, proposed): The server's change feed; addTool and the others send the list changes, notifyResourceUpdated a resource's update, to the sessions and listen streams that asked.
  - `io.modelcontextprotocol.modern.server.feature.McpSync*` (11, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): A synchronous feature, handler or repository; the port is asynchronous everywhere (McpToolSpecification and the others, held by McpServer).
  - `io.modelcontextprotocol.modern.server.feature.*Feature` (3, proposed): The tools, resources and prompts features of the server; McpServer serves them from its specifications.
  - `io.modelcontextprotocol.modern.server.feature.PromptsPage` (1, proposed): A page of a list; McpServer pages its lists (page-size) and McpClient reads every page (maxPages).
  - `io.modelcontextprotocol.modern.server.feature.Resource*Page` (2, proposed): A page of a list; McpServer pages its lists (page-size) and McpClient reads every page (maxPages).
  - `io.modelcontextprotocol.modern.server.feature.ServerChange*` (5, proposed): A change the feed sends; the server writes the notifications (list_changed, resources/updated) itself.
  - `io.modelcontextprotocol.server.McpServer$SingleSession*Specification` (1, proposed): A spec per transport kind (single session, streamable, stateless); one McpServerSpec and one McpServer serve every transport and revision.
  - `io.modelcontextprotocol.server.McpServer$*Sync*Specification` (4, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): A synchronous server's spec; the port is asynchronous everywhere (McpServerSpec).
  - `io.modelcontextprotocol.server.McpServer$Stat*Specification` (1, proposed): A spec per transport kind (single session, streamable, stateless); one McpServerSpec and one McpServer serve every transport and revision.
  - `io.modelcontextprotocol.server.McpServer$StreamableServerAsyncSpecification` (1, proposed): A spec per transport kind (single session, streamable, stateless); one McpServerSpec and one McpServer serve every transport and revision.
  - `io.modelcontextprotocol.server.McpServerFeatures` (1, proposed): The holder of the feature specifications; McpToolSpecification, McpResourceSpecification and the others are top-level classes.
  - `io.modelcontextprotocol.server.*Features$AsyncToolSpecification$Builder` (2, proposed): A builder; McpToolSpecification takes the definition and the handler.
  - `io.modelcontextprotocol.server.McpServerFeatures$Sync*` (6, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): A synchronous feature specification; the port is asynchronous everywhere (McpToolSpecification and the others).
  - `io.modelcontextprotocol.server.McpStatelessServerFeatures` (1, proposed): The holder of the stateless feature specifications; the same McpToolSpecification and the others serve stateless requests.
  - `io.modelcontextprotocol.server.McpStatelessServerFeatures$Sync*` (6, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): A synchronous feature specification; the port is asynchronous everywhere (McpToolSpecification and the others).
  - `io.modelcontextprotocol.server.Mcp*SyncServer*` (3, decided (framework/starters/ai/spring_boot_starter_ai/README.md)): The synchronous server and its exchange; the port is asynchronous everywhere (McpServer, McpRequestContext).
  - `io.modelcontextprotocol.server.McpTransportContextExtractor` (1, proposed): Reads what the handlers get from the HTTP request; McpHttpServerTransport puts the request's headers and principal in McpRequestContext.transport.
  - `io.modelcontextprotocol.server.transport.*SecurityValidator*` (3, proposed): The check of a request's Origin and Host; McpHttpServerTransport refuses a browser Origin that allowed-origins and allowed-origin-patterns do not name (the Host check is a gap recorded in scope/mcp-security.yaml).
  - `io.modelcontextprotocol.*TransportProvider$Builder` (1, proposed): A builder of a transport; McpHttpServerTransport takes its options as named constructor parameters.
  - `io.modelcontextprotocol.server.transport.ServerTransportSecurityException` (1, proposed): The error of the Origin and Host check; McpHttpServerTransport answers 403.
  - `io.modelcontextprotocol.spec.McpError$Builder` (1, proposed): A builder; McpError takes the code, message and data.
  - `io.modelcontextprotocol.spec.McpSchema$Annotated` (1, proposed): The interface of a content with annotations; McpContent has its annotations.
  - `io.modelcontextprotocol.*McpSchema$BooleanSchema` (1, proposed): The boolean schema of an elicitation's requestedSchema; requestedSchema is a JSON map.
  - `io.modelcontextprotocol.*McpSchema$CreateMessageResult$StopReason` (1, proposed): Why a sampling stopped; McpCreateMessageResult holds stopReason as a String.
  - `io.modelcontextprotocol.spec.McpSchema$EnumSchemaOption` (1, proposed): An option of an elicitation's enum schema; requestedSchema is a JSON map.
  - `io.modelcontextprotocol.spec.McpSchema$Identifier` (1, proposed): The interface of a named feature (name, title); each definition has its name and title.
  - `io.modelcontextprotocol.*McpSchema$Initialize*` (2, proposed): The initialize request and result; McpClient.initialize sends and reads them, McpServer answers.
  - `io.modelcontextprotocol.*McpSchema$*EnumSchema` (5, proposed): The enum schemas of an elicitation's requestedSchema; requestedSchema is a JSON map.
  - `io.modelcontextprotocol.spec.McpSchema$Notification` (1, proposed): The interface of a notification's params; notifications are McpJsonRpcNotification with their params.
  - `io.modelcontextprotocol.*McpSchema$NumberSchema` (1, proposed): The number schema of an elicitation's requestedSchema; requestedSchema is a JSON map.
  - `io.modelcontextprotocol.*McpSchema$Request` (1, proposed): The interface of a request's params; requests are McpJsonRpcRequest with their params.
  - `io.modelcontextprotocol.spec.McpSchema$ResourceContent` (1, proposed): The interface of a resource's fields shared by Resource and ResourceLink; McpResourceDefinition and McpResourceLink have them each.
  - `io.modelcontextprotocol.*McpSchema$SetLevelRequest` (1, proposed): The params of logging/setLevel; McpClient.setLoggingLevel(level) takes them.
  - `io.modelcontextprotocol.*McpSchema$StringSchema` (1, proposed): The primitive schemas of an elicitation's requestedSchema (boolean, number, string, the enums); requestedSchema is a JSON map.
  - `io.modelcontextprotocol.*McpSchema$*ubscribeRequest` (2, proposed): The params of resources/subscribe and unsubscribe; McpServer reads them (the client side is a member of McpClient).
  - `io.modelcontextprotocol.*McpSchema$*Items` (2, proposed): The items of an elicitation's multi-select enum schema; requestedSchema is a JSON map.
  - `io.modelcontextprotocol.util.*UriTemplateManagerFactory` (2, proposed): A factory of URI template managers; an McpUriTemplate is made from its template.
- **jvm** (4)
  - `io.modelcontextprotocol.client.transport.ResponseBodyHandlers` (1, proposed): Body handlers of the JDK's HttpClient.
  - `io.modelcontextprotocol.server.transport.HeaderAccessor` (1, proposed): Reads the headers of a servlet request.
  - `io.modelcontextprotocol.server.transport.HttpServletRequestUtils` (1, proposed): Helpers of servlet requests.
  - `io.modelcontextprotocol.util.McpServiceLoader` (1, proposed): Java's ServiceLoader for the JSON mapper and schema validator.
- **internal** (60)
  - `io.modelcontextprotocol.json` (4, proposed): The SDK's JSON mapper abstraction (McpJsonMapper, TypeRef, its suppliers); the schema types read and write their JSON themselves (fromJson, toJson).
  - `io.modelcontextprotocol.modern.McpHttp*` (3, proposed): Constants of the MCP HTTP headers and media types; the transports write them themselves.
  - `io.modelcontextprotocol.modern.McpSchema$MetaKeys` (1, proposed): The _meta keys of the 2026-07-28 revision; the client and server write them themselves.
  - `io.modelcontextprotocol.modern.McpStdio` (1, proposed): Constants of the stdio transport; McpStdioClientTransport and McpStdioServerTransport.
  - `io.modelcontextprotocol.modern.client.transport.McpTransportRequest*` (2, proposed): A request handed to the 2026-07-28 transport with its headers and timeouts; McpStreamableHttpClientTransport writes them itself.
  - `io.modelcontextprotocol.modern.server.Mcp*Response*` (8, proposed): The responses the request manager gives the transport (a result or a stream); McpServer.handle and the transports do that.
  - `io.modelcontextprotocol.modern.server.McpRequestManager` (1, proposed): The 2026-07-28 server's dispatch of requests; McpServer.handle does it.
  - `io.modelcontextprotocol.server.Mcp*Handler` (6, proposed): The server's dispatch of requests and notifications by method; McpServer.handle does it.
  - `io.modelcontextprotocol.server.transport.ServerHttpHeaderValidator` (1, proposed): The checks of the MCP headers; McpHttpServerTransport does them.
  - `io.modelcontextprotocol.spec.*McpTransportSession` (4, proposed): The client transport's session bookkeeping; McpStreamableHttpClientTransport keeps its Mcp-Session-Id itself.
  - `io.modelcontextprotocol.spec.*StreamableServerSession*` (6, proposed): The Streamable HTTP server sessions and their streams; McpHttpServerTransport and McpServerSession do that.
  - `io.modelcontextprotocol.spec.*TransportStream` (2, proposed): The client transport's stream bookkeeping; McpStreamableHttpClientTransport reads its streams itself.
  - `io.modelcontextprotocol.spec.HttpHeaders` (1, proposed): Constants of the MCP HTTP header names (Mcp-Session-Id, Last-Event-ID, MCP-Protocol-Version); the transports write them themselves.
  - `io.modelcontextprotocol.spec.McpClientSession*` (3, proposed): The client's session and its handlers; McpClient answers and consumes the server's messages itself.
  - `io.modelcontextprotocol.spec.McpLoggableSession` (1, proposed): A session that keeps the client's log level; McpServerSession keeps it.
  - `io.modelcontextprotocol.spec.McpServerSession$*` (2, proposed): The server session's factory and init handler; McpServer makes its sessions (McpServerSession).
  - `io.modelcontextprotocol.spec.Mcp*ServerTransport*` (6, proposed): The SDK's server transport interfaces; McpHttpServerTransport and McpStdioServerTransport hand messages to McpServer.handle.
  - `io.modelcontextprotocol.spec.McpSession` (1, proposed): The SDK's session interface; McpServerSession and McpClient.
  - `io.modelcontextprotocol.spec.McpTransport` (1, proposed): The SDK's transport interface; McpClientTransport on the client, the server transports on the server.
  - `io.modelcontextprotocol.spec.McpTransportException` (1, proposed): A transport's failure; the client fails the request with an McpError or the HTTP transport's error.
  - `io.modelcontextprotocol.spec.McpTransportSessionClosedException` (1, proposed): The error of a closed transport session; McpClient fails every request once closed (McpError).
  - `io.modelcontextprotocol.util.Assert` (1, proposed): Argument checks.
  - `io.modelcontextprotocol.util.KeepAliveScheduler*` (2, proposed): Schedules keep-alive pings; the transports send them themselves (streamable-http.keep-alive-interval, modern.keep-alive-interval).
  - `io.modelcontextprotocol.util.Utils` (1, proposed): String and collection helpers.
