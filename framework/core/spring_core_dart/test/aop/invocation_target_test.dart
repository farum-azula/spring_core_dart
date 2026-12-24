import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

const _refusal =
    'Cannot call _Notes.count past its proxy _CountingProxy: the proxy is '
    'only the interfaces of the bean and advises count, so a call of the '
    'bean itself would skip that advice. Let the proxy take the call '
    '(declare the class without final or sealed, and build without '
    'aop_proxies: interfaces), or move the advised work to a bean this one '
    'calls.';

void main() {
  group('AopUtils.getInvocationTarget', () {
    test('a bean that takes the call is the receiver', () {
      final notes = _Notes();
      expect(_receiverOf(notes, 'count'), same(notes));
    });

    test('a proxy that takes the call is the receiver, with its advice', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('count')]);
      final receiver = AopUtils.getInvocationTarget(
        proxy,
        'count',
        takesTheCall: (object) => object is _Counting,
      );
      expect(receiver, same(proxy));
    });

    test('a proxy of the interfaces gives its target for a method it does '
        'not advise', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: [_adviceOf('clear')]);
      expect(_receiverOf(proxy, 'count'), same(notes));
    });

    test('a proxy of the interfaces refuses a method it advises', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('count')]);
      expect(() => _receiverOf(proxy, 'count'), _refuses(_refusal));
    });

    test('a method the proxy has not, which its factory lists, is called on '
        'the target when no advice matches it', () {
      final notes = _Notes();
      final proxy = _proxyOf(
        notes,
        advisors: [_adviceOf('count'), _adviceOf('clear')],
        unproxied: const [_rename],
      );
      expect(_receiverOf(proxy, 'rename'), same(notes));
    });

    test('a method the proxy has not is refused when advice matches it', () {
      final proxy = _proxyOf(
        _Notes(),
        advisors: [_adviceOf('rename')],
        unproxied: const [_rename],
      );
      expect(
        () => _receiverOf(proxy, 'rename'),
        _refuses(
          'Cannot call _Notes.rename past its proxy _CountingProxy: the '
          'proxy is only the interfaces of the bean, and its advice matches '
          'rename, which none of them declares, so a call of the bean itself '
          'would skip that advice. Let the proxy take the call (declare the '
          'class without final or sealed, and build without aop_proxies: '
          'interfaces), or move the advised work to a bean this one calls.',
        ),
      );
      expect(_receiverOf(proxy, 'count'), isA<_Notes>());
    });

    test('a method neither the proxy nor its factory knows is refused by any '
        'advice', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('clear')]);
      expect(
        () => _receiverOf(proxy, 'rename'),
        _refuses(
          'Cannot call _Notes.rename past its proxy _CountingProxy: the '
          'proxy is only the interfaces of the bean and has advice, and '
          'nothing tells whether that advice applies to rename (no interface '
          'of the bean declares it, and the factory of the proxy does not '
          'list it: AopProxyFactory.unproxied), so the call is refused '
          'rather than made past that advice. Let the proxy take the call '
          '(declare the class without final or sealed, and build without '
          'aop_proxies: interfaces), or move the advised work to a bean this '
          'one calls.',
        ),
      );
    });

    test('a method neither knows is called on the target of a proxy without '
        'advice', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: const []);
      expect(_receiverOf(proxy, 'rename'), same(notes));
    });

    test('a proxy the build pruned gives its target for what it left out', () {
      final notes = _Notes();
      final proxy = _proxyOf(
        notes,
        advisors: [_adviceOf('count')],
        partial: true,
      );
      expect(_receiverOf(proxy, 'rename'), same(notes));
      expect(() => _receiverOf(proxy, 'count'), _refuses(_refusal));
    });

    test('a method that is not named is refused by any advice', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('clear')]);
      expect(
        () => _receiverOf(proxy, null),
        _refuses(
          'Cannot call a method of _Notes past its proxy _CountingProxy: the '
          'proxy is only the interfaces of the bean and has advice, and the '
          'caller does not say which method it calls, so the call is refused '
          'rather than made past that advice. Name the method that is called '
          '(for an event listener, EventListenerMethod.methodName, which the '
          'generator writes: build again), let the proxy take the call '
          '(declare the class without final or sealed, and build without '
          'aop_proxies: interfaces), or move the advised work to a bean this '
          'one calls.',
        ),
      );
    });

    test('a method that is not named is refused by advice that matches no '
        'member of the proxy', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('rename')]);
      expect(
        () => _receiverOf(proxy, null),
        _refuses(
          startsWith(
            'Cannot call a method of _Notes past its proxy _CountingProxy: '
            'the proxy is only the interfaces of the bean and has advice, and '
            'the caller does not say which method it calls, so the call is '
            'refused rather than made past that advice. Name the method that '
            'is called',
          ),
        ),
      );
    });

    test('a method that is not named is called on the target of a proxy '
        'without advice', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: const []);
      expect(_receiverOf(proxy, null), same(notes));
    });

    test('a proxy that does not say what its advisors match refuses with '
        'advisors, and gives its target without', () {
      final notes = _Notes();
      expect(
        () => _receiverOf(_OpaqueProxy(notes, [_adviceOf('clear')]), 'count'),
        _refuses(
          'Cannot call _Notes.count past its proxy _OpaqueProxy: the proxy is '
          'only the interfaces of the bean and has advice, and it does not '
          'say which members that advice applies to (it is no '
          'AdvisedWrapper), so the call is refused rather than made past '
          'that advice. Let the proxy take the call (declare the class '
          'without final or sealed, and build without aop_proxies: '
          'interfaces), or move the advised work to a bean this one calls.',
        ),
      );
      expect(_receiverOf(_OpaqueProxy(notes, const []), 'count'), same(notes));
    });

    test('a proxy of a proxy is asked too', () {
      final notes = _Notes();
      final inner = _proxyOf(notes, advisors: [_adviceOf('count')]);
      final outer = _proxyOf(inner, advisors: const []);
      expect(
        () => _receiverOf(outer, 'count'),
        throwsA(isA<AopConfigException>()),
      );
      expect(_receiverOf(outer, 'clear'), same(notes));
    });

    test('a proxy of a proxy names the class of the bean when it refuses', () {
      final inner = _proxyOf(_Notes(), advisors: const []);
      final outer = _proxyOf(inner, advisors: [_adviceOf('count')]);
      expect(
        () => _receiverOf(outer, 'count'),
        _refuses(
          startsWith('Cannot call _Notes.count past its proxy _CountingProxy:'),
        ),
      );
    });

    test('advice a proxy is given or loses later counts from the next '
        'call', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: const []);
      final advice = _adviceOf('count');
      expect(_receiverOf(proxy, 'count'), same(notes));
      expect(_receiverOf(proxy, null), same(notes));

      proxy.addAdvisor(advice);
      expect(() => _receiverOf(proxy, 'count'), _refuses(_refusal));
      expect(
        () => _receiverOf(proxy, null),
        throwsA(isA<AopConfigException>()),
      );
      expect(_receiverOf(proxy, 'clear'), same(notes));

      proxy.removeAdvisor(advice);
      expect(_receiverOf(proxy, 'count'), same(notes));
      expect(_receiverOf(proxy, null), same(notes));
    });

    test('advice a proxy is given later counts for a method it has not', () {
      final notes = _Notes();
      final proxy = _proxyOf(
        notes,
        advisors: [_adviceOf('count')],
        unproxied: const [_rename],
      );
      final advice = _adviceOf('rename');
      expect(_receiverOf(proxy, 'rename'), same(notes));

      proxy.addAdvisor(advice);
      expect(
        () => _receiverOf(proxy, 'rename'),
        throwsA(isA<AopConfigException>()),
      );

      proxy.removeAdvisor(advice);
      expect(_receiverOf(proxy, 'rename'), same(notes));
    });
  });

  group('ProxyInvoker.advises', () {
    test('says which members advice applies to', () {
      final invoker = _proxyOf(
        _Notes(),
        advisors: [_adviceOf('count')],
      ).aopInvoker;
      expect(invoker.advises('count'), isTrue);
      expect(invoker.advises('clear'), isFalse);
      expect(invoker.advises(null), isTrue);
    });

    test('says which methods the proxy has not advice matches', () {
      final invoker = _proxyOf(
        _Notes(),
        advisors: [_adviceOf('rename')],
        unproxied: const [_rename, _archive],
      ).aopInvoker;
      expect(invoker.advises('rename'), isTrue);
      expect(invoker.advises('archive'), isFalse);
      expect(invoker.advises('count'), isFalse);
      expect(invoker.advises(null), isTrue);
    });

    test('says yes of a name it does not know as soon as it has advice', () {
      final advised = _proxyOf(_Notes(), advisors: [_adviceOf('count')]);
      expect(advised.aopInvoker.advises('rename'), isTrue);
      final pruned = _proxyOf(
        _Notes(),
        advisors: [_adviceOf('count')],
        partial: true,
      );
      expect(pruned.aopInvoker.advises('rename'), isFalse);
    });

    test('says no of every name without advisors', () {
      final invoker = _proxyOf(
        _Notes(),
        advisors: const [],
        unproxied: const [_rename],
      ).aopInvoker;
      expect(invoker.advises('count'), isFalse);
      expect(invoker.advises('rename'), isFalse);
      expect(invoker.advises('archive'), isFalse);
      expect(invoker.advises(null), isFalse);
    });
  });

  group('IntrospectedMethod', () {
    final count = IntrospectedMethod<_Notes>(
      'count',
      invoke: (notes, arguments) => notes.count(),
    );

    test('is called on the target of a proxy of the interfaces that does '
        'not advise it', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: [_adviceOf('clear')]);
      expect(count.receiverOf(proxy), same(notes));
      expect(count.invoke(proxy, const []), 2);
    });

    test('is not called past the advice of a proxy of the interfaces', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: [_adviceOf('count')]);
      expect(() => count.invoke(proxy, const []), _refuses(_refusal));
      expect(() => count.receiverOf(proxy), _refuses(_refusal));
      expect(notes.counted, 0);
    });

    test('is called on the bean that is of its class', () {
      final notes = _Notes();
      expect(count.receiverOf(notes), same(notes));
      expect(count.invoke(notes, const []), 2);
    });
  });

  group('EventListenerMethod', () {
    EventListenerMethod<_Notes> listener({String? methodName}) =>
        EventListenerMethod.of<_Notes, String>(
          'notes.counted',
          (notes, event) => notes.count(),
          methodName: methodName,
        );

    test('is called on the target of a proxy of the interfaces that does '
        'not advise its method', () {
      final proxy = _proxyOf(_Notes(), advisors: [_adviceOf('clear')]);
      expect(listener(methodName: 'count').invoke(proxy, 'added'), 2);
    });

    test('is not called past the advice of its method', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: [_adviceOf('count')]);
      expect(
        () => listener(methodName: 'count').invoke(proxy, 'added'),
        _refuses(_refusal),
      );
      expect(notes.counted, 0);
    });

    test('without the name of its method is not called past any advice', () {
      final notes = _Notes();
      final proxy = _proxyOf(notes, advisors: [_adviceOf('clear')]);
      expect(
        () => listener().invoke(proxy, 'added'),
        throwsA(isA<AopConfigException>()),
      );
      expect(notes.counted, 0);
    });

    test('without the name of its method is called on the target of a '
        'proxy that advises nothing', () {
      final proxy = _proxyOf(_Notes(), advisors: const []);
      expect(listener().invoke(proxy, 'added'), 2);
    });
  });
}

Object _receiverOf(Object bean, String? methodName) =>
    AopUtils.getInvocationTarget(
      bean,
      methodName,
      takesTheCall: (object) => object is _Notes,
    );

// [message]: the whole message, or a matcher of it.
Matcher _refuses(Object message) => throwsA(
  isA<AopConfigException>().having(
    (exception) => exception.message,
    'message',
    message,
  ),
);

_CountingProxy _proxyOf(
  _Counting target, {
  required List<PointcutAdvisor> advisors,
  List<MethodSignature> unproxied = const [],
  bool partial = false,
}) => _CountingProxy(
  target,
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
    partial: partial,
    unproxied: unproxied,
  ),
);

// The methods of _Notes that _Counting does not declare.
const _rename = MethodSignature(
  name: 'rename',
  declaringType: '_Notes',
  targetType: '_Notes',
);

const _archive = MethodSignature(
  name: 'archive',
  declaringType: '_Notes',
  targetType: '_Notes',
);

PointcutAdvisor _adviceOf(String methodName) => DefaultPointcutAdvisor(
  NameMatchMethodPointcut([methodName]),
  _Proceeds(),
);

final class _Proceeds implements MethodInterceptor {
  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}

abstract interface class _Counting {
  int count();

  void clear();
}

final class _Notes implements _Counting {
  int counted = 0;

  @override
  int count() {
    counted++;
    return 2;
  }

  @override
  void clear() {}

  void rename() {}

  void archive() {}
}

// What the build makes of a bean whose class a proxy cannot implement: its
// interfaces, never its class.
final class _CountingProxy with AdvisedWrapper implements _Counting {
  _CountingProxy(this._target, this.aopInvoker);

  final _Counting _target;

  @override
  final ProxyInvoker aopInvoker;

  @override
  Object get aopTarget => _target;

  @override
  int count() => _target.count();

  @override
  void clear() => _target.clear();
}

// A proxy made by hand, which says only which advisors it has.
final class _OpaqueProxy implements Advised, _Counting {
  _OpaqueProxy(this.aopTarget, this.aopAdvisors);

  @override
  final _Counting aopTarget;

  @override
  final List<PointcutAdvisor> aopAdvisors;

  @override
  int count() => aopTarget.count();

  @override
  void clear() => aopTarget.clear();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
