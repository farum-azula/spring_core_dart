import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mcp_server_stdio/mcp_server_stdio.spring.dart';

/// The MCP server's stdio module, scanned in this folder: in the build
/// only when `spring.ai.mcp.server.stdio` is `true`.
@ComponentScan()
final BeanModule mcpServerStdioBeans = $mcpServerStdioBeans;
