import 'package:spring_core_dart/spring_core_dart.dart';

import '../spring_gen/broken/broken_handlers.spring.dart';

/// Handlers with the mistakes only a start can see. The beans are those
/// of this directory.
@ComponentScan()
final BeanModule brokenHandlers = $brokenHandlers;
