import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/toolsearch_autoconfigure/toolsearch_autoconfigure.spring.dart';

/// The tool search module, scanned in this folder: in the build only when
/// `spring.ai.chat.client.tool-search-advisor.enabled` is `true`.
@ComponentScan()
final BeanModule toolSearchBeans = $toolSearchBeans;
