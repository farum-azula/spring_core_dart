import 'package:spring_core_dart/spring_core_dart.dart';

import 'journal.dart';

/// Writes the name of a `@Journaled()` method into the journal before the
/// method runs: advice of the application, run by the proxy of the bean.
@Aspect()
@Component()
class JournalAspect(final Journal _journal) {
  @Before('@annotation(Journaled)')
  void journal(JoinPoint call) =>
      _journal.entries.add('journaled ${call.signature.name}');
}
