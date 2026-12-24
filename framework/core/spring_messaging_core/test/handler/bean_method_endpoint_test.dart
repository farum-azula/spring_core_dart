import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  group('a proxy that is only the interfaces of its bean', () {
    test('is called on its target when it advises nothing of the method', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('clear')]);
      final endpoint = _endpointOf(proxy);
      expect(endpoint.bean, same(proxy));
      expect(endpoint.bind(const [])(GenericMessage(null)), 2);
    });

    test('is asked at every call, so advice it is given later counts', () {
      final proxy = _proxyOf(_Notes(), advisors: const []);
      final call = _endpointOf(proxy).bind(const []);
      expect(call(GenericMessage(null)), 2);
      proxy.addAdvisor(_adviceOf('count'));
      expect(
        () => call(GenericMessage(null)),
        throwsA(isA<AopConfigException>()),
      );
    });

    test('refuses a call that would go past its advice of the method', () {
      final endpoint = _endpointOf(
        _proxyOf(_Notes(), advisors: [_adviceOf('count')]),
      );
      expect(
        () => endpoint.bind(const [])(GenericMessage(null)),
        throwsA(
          isA<AopConfigException>().having(
            (exception) => exception.message,
            'message',
            'Cannot call _Notes.count past its proxy _CountingProxy: the '
                'proxy is only the interfaces of the bean and advises count, '
                'so a call of the bean itself would skip that advice. Let '
                'the proxy take the call (declare the class without final or '
                'sealed, and build without aop_proxies: interfaces), or move '
                'the advised work to a bean this one calls.',
          ),
        ),
      );
    });

    test('refuses the call when it cannot say what its advisors match', () {
      final endpoint = _endpointOf(
        _OpaqueProxy(_Notes(), [_adviceOf('clear')]),
      );
      expect(
        () => endpoint.bind(const [])(GenericMessage(null)),
        throwsA(isA<AopConfigException>()),
      );
    });

    test('without advisors is called on its target', () {
      final endpoint = _endpointOf(_OpaqueProxy(_Notes(), const []));
      expect(endpoint.bind(const [])(GenericMessage(null)), 2);
    });
  });
}

BeanMethodEndpoint _endpointOf(Object bean) {
  final definition = BeanDefinition<Object>(
    name: 'notes',
    create: (resolver) => bean,
  );
  return BeanMethodEndpoint(
    'notes',
    definition,
    IntrospectedMethod<_Notes>(
      'count',
      invoke: (notes, arguments) => notes.count(),
    ),
    DefaultListableBeanFactory()..registerBeanDefinition(definition),
  );
}

_CountingProxy _proxyOf(
  _Counting notes, {
  required List<PointcutAdvisor> advisors,
}) => _CountingProxy(
  notes,
  ProxyInvoker(
    const [
      MethodSignature(
        name: 'count',
        declaringType: '_Counting',
        targetType: '_Notes',
      ),
      MethodSignature(
        name: 'clear',
        declaringType: '_Counting',
        targetType: '_Notes',
      ),
    ],
    advisors,
    'notes',
  ),
);

PointcutAdvisor _adviceOf(String methodName) => DefaultPointcutAdvisor(
  NameMatchMethodPointcut([methodName]),
  _Proceeds(),
);

final class _Proceeds() implements MethodInterceptor {
  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}

abstract interface class _Counting() {
  int count();

  void clear();
}

final class _Notes() implements _Counting {
  @override
  int count() => 2;

  @override
  void clear() {}
}

// What the build makes of a bean whose class a proxy cannot implement:
// its interfaces, never its class.
final class _CountingProxy(
  final _Counting _target,
  @override final ProxyInvoker aopInvoker,
) with AdvisedWrapper implements _Counting {
  @override
  Object get aopTarget => _target;

  @override
  int count() => _target.count();

  @override
  void clear() => _target.clear();
}

// A proxy made by hand, which says only which advisors it has.
final class _OpaqueProxy(
  @override final _Counting aopTarget,
  @override final List<PointcutAdvisor> aopAdvisors,
) implements Advised, _Counting {
  @override
  int count() => aopTarget.count();

  @override
  void clear() => aopTarget.clear();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
