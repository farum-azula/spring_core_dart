import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/a2ui/a2ui.spring.dart';

/// A2UI's module, scanned in this folder: its properties
/// (`spring.ai.a2ui.*`). In the build only when `spring.ai.a2ui.enabled`
/// is true in the AI starter; the Flutter AI starter imports it unless
/// false.
@ComponentScan()
final BeanModule a2uiBeans = $a2uiBeans;
