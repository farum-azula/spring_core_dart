import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mcp_client_autoconfigure/mcp_client_autoconfigure.spring.dart';

/// The MCP client's module, scanned in this folder: in the build only
/// when `spring.ai.mcp.client.enabled` is `true`.
@ComponentScan()
final BeanModule mcpClientAutoconfigureBeans = $mcpClientAutoconfigureBeans;
