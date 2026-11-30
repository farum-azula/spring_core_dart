import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mcp_server_autoconfigure/mcp_server_autoconfigure.spring.dart';

/// The MCP server's module, scanned in this folder: in the build only
/// when `spring.ai.mcp.server.enabled` is `true`.
@ComponentScan()
final BeanModule mcpServerAutoconfigureBeans = $mcpServerAutoconfigureBeans;
