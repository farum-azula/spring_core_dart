import 'package:spring_core_dart/spring_core_dart.dart';

import '../spring_gen/protocol/chat_protocol.spring.dart';

/// A chat protocol made for the tests, with what a protocol adds to the
/// core: a mapping of its own, its route compiler, an argument resolver, a
/// return value handler and an advice of its own. The beans are those of
/// this directory.
@ComponentScan()
final BeanModule chatProtocolBeans = $chatProtocolBeans;
