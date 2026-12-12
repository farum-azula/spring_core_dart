// The beans of a context whose singletons read beans through @Lookup
// getters and abstract final fields; the generator writes
// test/spring_gen/lookup/app/lookup_app.spring.dart, from
// `dart run build_runner build`.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../../spring_gen/lookup/app/lookup_app.spring.dart';

@ComponentScan()
final BeanModule lookupBeans = $lookupBeans;

@Component()
@Scope(ScopeType.prototype)
class Ticket {}

@Component()
class DeskClock {}

/// A bean of the custom scope 'screen', registered by the test.
@Component()
@Scope('screen')
class Panel {}

/// Not a bean: what a lookup of it fails with.
class Missing {}

abstract class Desk {
  @Lookup('deskClock')
  abstract final DeskClock inheritedClock;

  @Lookup()
  Ticket get inheritedTicket;
}

mixin TicketSource {
  @Lookup()
  abstract final Ticket mixedTicket;
}

@Component()
abstract class Reports extends Desk with TicketSource {
  @Lookup()
  Ticket get ticket;

  @Lookup()
  abstract final Ticket ticketField;

  @Lookup('deskClock')
  DeskClock get clock;

  @Lookup()
  DeskClock? get optionalClock;

  @Lookup()
  Ticket ticketMethod();

  @Lookup()
  Panel get panel;

  @Lookup('panel')
  abstract final Panel panelField;

  @Lookup()
  Missing get missing;

  @Lookup()
  Missing missingMethod();

  @Lookup()
  Missing? get missingOrNull;

  @Lookup('nobody')
  Missing get nobodyByName;

  @Lookup('nobody')
  Missing nobodyMethodByName();

  int count() => 1;
}

abstract class Source<T extends Object> {
  @Lookup()
  T get next;
}

@Component()
abstract class TicketRunner extends Source<Ticket> {}

/// Advised through a subclass proxy: it has a constructor parameter.
@Component()
abstract class Counter {
  Counter(this.clock);

  final DeskClock clock;
  int _n = 0;

  int next() => ++_n;

  @Lookup()
  Ticket get ticket;

  @Lookup()
  abstract final DeskClock lookedUpClock;
}

@Aspect()
@Component()
class CallCounter {
  int calls = 0;

  @Around('execution(* Reports.count(..))')
  Object? countReports(ProceedingJoinPoint join) {
    calls++;
    return join.proceed();
  }

  @Around('execution(* Counter.next(..))')
  Object? countNext(ProceedingJoinPoint join) {
    calls++;
    return join.proceed();
  }
}
