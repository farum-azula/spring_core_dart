// A generated application whose bean is proxied through its interfaces
// only, run in its own process: a listener none of the interfaces declares
// is called on the bean behind the proxy when no advice matches it, and
// advice the build reads only by its annotation (an advisor bean's) stops
// the start instead of being skipped.
@Tags(['integration'])
library;

import 'package:test/test.dart';

import '../support/generated_app.dart';

const _configuration = 'spring:\n  main:\n    banner-mode: off\n';

// The shop: `Shipping` is final, so its proxy is `Parcels` only, and
// `onPlaced` is a method of the class alone. [onTrack] and [onPlaced] are
// what stands on the interface's method and on that listener, [beans] what
// the application declares besides.
String _shop({
  String onTrack = '@Audited()',
  String onPlaced = '',
  String beans = '',
}) =>
    '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

class Audited {
  const Audited();
}

class OrderPlaced {
  const OrderPlaced();
}

@Component()
class Journal {
  final List<String> entries = [];
}

abstract interface class Parcels {
  String track();
}

@Service()
final class Shipping implements Parcels {
  Shipping(this.journal);

  final Journal journal;

  @override
  $onTrack
  String track() => 'on its way';

  @EventListener()
  $onPlaced
  void onPlaced(OrderPlaced event) => journal.entries.add('placed');
}
$beans
''';

const _aspect = r'''
@Aspect()
@Component()
class AuditAspect {
  AuditAspect(this.journal);

  final Journal journal;

  @Before('@annotation(Audited)')
  void audit(JoinPoint call) =>
      journal.entries.add('audited ${call.signature.name}');
}
''';

const _advisor = '''
class AuditInterceptor implements MethodInterceptor {
  const AuditInterceptor();

  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}

@Configuration()
class AuditConfiguration {
  @Bean()
  Advisor auditAdvisor() => DefaultPointcutAdvisor(
    const AnnotationMatchingPointcut<Audited>(),
    const AuditInterceptor(),
  );
}
''';

const _runner = r'''
import 'dart:convert';

import 'package:pkg/shop.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) {
  try {
    final context = runApplication(args);
    final parcels = context.getBean<Parcels>();
    context.publishEvent(const OrderPlaced());
    final tracked = parcels.track();
    print('RESULT ${jsonEncode({
      'proxied': AopUtils.isAopProxy(parcels),
      'tracked': tracked,
      'journal': context.getBean<Journal>().entries,
    })}');
    context.close();
  } on Object catch (error) {
    print('RESULT ${jsonEncode({'failure': '$error'})}');
  }
}
''';

void main() {
  test('a listener none of the interfaces declares is called on the bean '
      'behind its proxy, whose advice runs for the others', () async {
    final result = await runGeneratedApp({
      'lib/resources/application.yml': _configuration,
      'lib/shop.dart': _shop(beans: _aspect),
      'bin/main.dart': _runner,
    });
    expect(result, {
      'proxied': true,
      'tracked': 'on its way',
      'journal': ['placed', 'audited track'],
    });
  });

  test('advice of an advisor bean on such a listener alone stops the '
      'start', () async {
    final result = await runGeneratedApp({
      'lib/resources/application.yml': _configuration,
      'lib/shop.dart': _shop(
        onTrack: '',
        onPlaced: '@Audited()',
        beans: _advisor,
      ),
      'bin/main.dart': _runner,
    });
    expect(
      result,
      isA<Map<String, Object?>>().having(
        (answer) => answer['failure'],
        'failure',
        allOf(
          contains("Advice matches Shipping.onPlaced of bean 'shipping' ("),
          contains(
            'a method that is called by its description (a handler, an event '
            'listener, a scheduled task), but it would never run: the proxy '
            'of the bean is only its interfaces, none of them declares the '
            'method, and such a call goes to the bean itself. Let the proxy '
            'be the class (declare Shipping without final or sealed, and '
            'build without aop_proxies: interfaces), move the advised work to '
            'a bean this one calls, or keep the advice from matching the '
            'method.',
          ),
        ),
      ),
    );
  });
}
