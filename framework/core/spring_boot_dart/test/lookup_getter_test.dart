// @Lookup on getters and abstract final fields, end to end: a singleton that
// reads a prototype through a getter or a field gets a new instance at each
// read, a singleton gets the same one, a bean of a custom scope the same one
// within the scope; the same on beans with an AOP proxy (a wrapper and a
// subclass proxy). The generator writes
// spring_gen/lookup/app/lookup_app.spring.dart.
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

import 'lookup/app/lookup_app.dart';
import 'spring_gen/lookup/app/lookup_app.spring.dart';

void main() {
  late ConfigurableApplicationContext context;
  late Reports reports;
  late SimpleMapScope screen;

  setUpAll(() async {
    context = await springApplication.runAsync(const []);
    screen = SimpleMapScope();
    context.beanFactory.registerScope('screen', screen);
    reports = context.getBean<Reports>();
  });

  tearDownAll(() => context.close());

  group('prototype', () {
    test('a getter gives a new instance at each read', () {
      expect(reports.ticket, isA<Ticket>());
      expect(reports.ticket, isNot(same(reports.ticket)));
    });

    test('an abstract final field gives a new instance at each read', () {
      expect(reports.ticketField, isNot(same(reports.ticketField)));
    });

    test('a method gives a new instance at each call, as a getter does', () {
      expect(reports.ticketMethod(), isNot(same(reports.ticketMethod())));
    });

    test('a getter and a field of a superclass and of a mixin', () {
      expect(reports.inheritedTicket, isNot(same(reports.inheritedTicket)));
      expect(reports.mixedTicket, isNot(same(reports.mixedTicket)));
    });

    test('a getter of a generic superclass, typed by the type argument', () {
      final runner = context.getBean<TicketRunner>();
      final Ticket first = runner.next;
      expect(first, isNot(same(runner.next)));
    });
  });

  group('singleton', () {
    test('a getter by type and by name, and a field, give the bean', () {
      final clock = context.getBean<Clock>();
      expect(reports.clock, same(clock));
      expect(reports.clock, same(reports.clock));
      expect(reports.optionalClock, same(clock));
      expect(reports.inheritedClock, same(clock));
    });
  });

  group('custom scope', () {
    test('a getter and a field give the instance of the scope', () {
      final first = reports.panel;
      expect(reports.panel, same(first));
      expect(reports.panelField, same(first));
    });

    test('a new scope instance after the scope is emptied', () {
      final first = reports.panel;
      screen.destroy();
      expect(reports.panel, isNot(same(first)));
      expect(reports.panel, same(reports.panel));
    });
  });

  group('advised beans', () {
    test('behind a wrapper proxy the getters look up and the advice runs', () {
      final calls = context.getBean<CallCounter>();
      final before = calls.calls;
      expect(reports.count(), 1);
      expect(calls.calls, before + 1);
      expect(reports.ticket, isNot(same(reports.ticket)));
      expect(reports.clock, same(context.getBean<Clock>()));
    });

    test('behind a subclass proxy the getters look up and the advice '
        'runs', () {
      final counter = context.getBean<Counter>();
      final calls = context.getBean<CallCounter>();
      final before = calls.calls;
      expect(counter.next(), 1);
      expect(counter.next(), 2);
      expect(calls.calls, before + 2);
      expect(counter.ticket, isNot(same(counter.ticket)));
      expect(counter.lookedUpClock, same(context.getBean<Clock>()));
      expect(counter.clock, same(context.getBean<Clock>()));
    });
  });

  group('a bean that is missing', () {
    test('a getter fails as a method does, by type', () {
      Object? ofMethod;
      Object? ofGetter;
      try {
        reports.missingMethod();
      } on Object catch (error) {
        ofMethod = error;
      }
      try {
        reports.missing;
      } on Object catch (error) {
        ofGetter = error;
      }
      expect(ofMethod, isA<NoSuchBeanDefinitionException>());
      expect(ofGetter, isA<NoSuchBeanDefinitionException>());
      expect(ofGetter.toString(), ofMethod.toString());
    });

    test('a getter fails as a method does, by name', () {
      Object? ofMethod;
      Object? ofGetter;
      try {
        reports.nobodyMethodByName();
      } on Object catch (error) {
        ofMethod = error;
      }
      try {
        reports.nobodyByName;
      } on Object catch (error) {
        ofGetter = error;
      }
      expect(ofMethod, isA<NoSuchBeanDefinitionException>());
      expect(ofGetter, isA<NoSuchBeanDefinitionException>());
      expect(ofGetter.toString(), ofMethod.toString());
    });

    test('a nullable getter gives null', () {
      expect(reports.missingOrNull, isNull);
    });
  });
}
