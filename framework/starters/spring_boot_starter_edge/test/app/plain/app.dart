// A generated @EventListener returning a Future (the generator writes
// ../../spring_gen/app/plain/app.spring.dart, from
// `dart run build_runner build`): its handler hands the Future back, so
// the work after the first await reaches the platform's waitUntil.
import 'dart:async';

import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';

import '../../spring_gen/app/plain/app.spring.dart';
import '../listener_events.dart';

@ComponentScan()
final BeanModule plainListenerBeans = $plainListenerBeans;

@Component()
final class Janitor {
  final done = <String>[];
  final gate = Completer<void>();

  @EventListener()
  Future<void> cleanup(SomethingIssued event) async {
    await gate.future;
    if (event.fail) {
      throw StateError('cleanup failed');
    }
    done.add('cleanup');
  }
}
