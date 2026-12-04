import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter_ai/spring_gen/src/properties/properties_beans.spring.dart';

/// The beans of the starter's `@ConfigurationProperties` classes
/// (`spring.ai.a2ui.*`), found by `@ComponentScan` in this folder; the
/// starter's module imports them.
@ComponentScan()
final BeanModule a2uiConfigBeans = $a2uiConfigBeans;
