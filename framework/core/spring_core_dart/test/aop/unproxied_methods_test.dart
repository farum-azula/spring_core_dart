import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

const _source = 'package:notes/src/notes.dart#_Notes';

void main() {
  group('advice that matches a method the proxy of a bean has not', () {
    test('fails the start of a bean nothing else advises', () {
      final context = _contextOf([_notes(), _advisor('purge')]);
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('fails the start of a bean other advice proxies', () {
      final context = _contextOf([
        _notes(),
        _advisor('find'),
        _advisor('purge'),
      ]);
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('fails the start for a lazy bean too, not on its first use', () {
      final context = _contextOf([_notes(lazy: true), _advisor('purge')]);
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('fails the creation of a bean registered after the start', () {
      final context = _contextOf([_advisor('purge')])..refresh();
      (context.beanFactory as BeanDefinitionRegistry).registerBeanDefinition(
        _notes(lazy: true),
      );
      expect(
        () => context.getBean<_NotesApi>(),
        throwsA(
          isA<BeanCreationException>().having(
            (exception) => exception.cause,
            'cause',
            isA<AopConfigException>(),
          ),
        ),
      );
      context.close();
    });

    test('fails the start for a bean left with its placeholder', () {
      final context = _contextOf([
        _notes(aopProxy: _placeholder),
        _advisor('purge'),
      ]);
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('fails the start for a bean whose proxy class the application '
        'brings', () {
      final context = AnnotationConfigApplicationContext([
        BeanModule('library', [_notes(aopProxy: _placeholder)]),
        BeanModule(
          'application',
          [_advisor('find'), _advisor('purge')],
          aopProxies: {_source: _factory},
        ),
      ], environment: StandardEnvironment(systemEnvironment: {}));
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('is named, not the pruning of the proxy, when the placeholder of '
        'the bean lists the method as a member', () {
      final context = AnnotationConfigApplicationContext([
        BeanModule('library', [
          _notes(
            aopProxy: const AopProxyFactory.deferred(
              signatures: [_find, MethodSignature.of('purge', _target)],
            ),
          ),
        ]),
        BeanModule(
          'application',
          [_advisor('purge')],
          aopProxies: {_source: _factory},
        ),
      ], environment: StandardEnvironment(systemEnvironment: {}));
      expect(context.refresh, _losesTheAdviceOfPurge);
    });

    test('fails the start when the advisor is a bean of the parent '
        'context', () {
      final parent = _contextOf([_advisor('purge')])..refresh();
      final context = AnnotationConfigApplicationContext(
        [
          BeanModule('notes', [_notes()]),
        ],
        parent: parent,
        environment: StandardEnvironment(systemEnvironment: {}),
      );
      expect(context.refresh, _losesTheAdviceOfPurge);
      parent.close();
    });

    test('fails the creation of a bean whose alias, given after the start, '
        'the advice names', () {
      final context = _contextOf([
        _notes(lazy: true),
        _advisorOf(ExpressionPointcut('bean(journal)')),
      ])..refresh();
      context.beanFactory.registerAlias('notes', 'journal');
      expect(
        () => context.getBean<_NotesApi>(),
        throwsA(
          isA<BeanCreationException>().having(
            (exception) => exception.cause,
            'cause',
            isA<AopConfigException>().having(
              (exception) => exception.message,
              'message',
              startsWith("Advice matches _Notes.purge of bean 'notes' ("),
            ),
          ),
        ),
      );
      context.close();
    });
  });

  group('a method the proxy of a bean has not, which no advice matches', () {
    test('is called on the bean behind its proxy', () {
      final context = _contextOf([_notes(), _advisor('find')])..refresh();
      final notes = context.getBean<_NotesApi>();
      expect(notes, isA<Advised>());
      expect(_purge.invoke(notes, const []), 'purged');
      context.close();
    });

    test('is called on the bean that needs no proxy', () {
      final context = _contextOf([_notes(), _advisor('rename')])..refresh();
      final notes = context.getBean<_NotesApi>();
      expect(notes, isNot(isA<Advised>()));
      expect(_purge.invoke(notes, const []), 'purged');
      context.close();
    });

    test('is checked once for a prototype, each instance with a proxy of '
        'its own', () {
      final pointcut = _FindPointcut();
      final context = _contextOf([
        _notes(scope: ScopeType.prototype),
        _advisorOf(pointcut),
      ])..refresh();
      final first = context.getBean<_NotesApi>();
      final second = context.getBean<_NotesApi>();
      expect(first, isA<Advised>());
      expect(second, allOf(isA<Advised>(), isNot(same(first))));
      expect(pointcut.asked, {'find': 2, 'purge': 1});
      expect(_purge.invoke(second, const []), 'purged');
      context.close();
    });

    test('is refused once advice added to the proxy matches it', () {
      final context = _contextOf([_notes(), _advisor('find')])..refresh();
      final notes = context.getBean<_NotesApi>();
      (notes as Advised).addAdvisor(
        DefaultPointcutAdvisor(
          const NameMatchMethodPointcut(['purge']),
          _Proceeds(),
        ),
      );
      expect(
        () => _purge.invoke(notes, const []),
        throwsA(
          isA<AopConfigException>().having(
            (exception) => exception.message,
            'message',
            contains('its advice matches purge, which none of them declares'),
          ),
        ),
      );
      context.close();
    });
  });
}

final Matcher _losesTheAdviceOfPurge = throwsA(
  isA<AopConfigException>().having(
    (exception) => exception.message,
    'message',
    allOf(
      startsWith("Advice matches _Notes.purge of bean 'notes' ("),
      endsWith(
        '), a method that is called by its description (a handler, an event '
        'listener, a scheduled task), but it would never run: the proxy of '
        'the bean is only its interfaces, none of them declares the method, '
        'and such a call goes to the bean itself. Let the proxy be the class '
        '(declare _Notes without final or sealed, and build without '
        'aop_proxies: interfaces), move the advised work to a bean this one '
        'calls, or keep the advice from matching the method.',
      ),
    ),
  ),
);

AnnotationConfigApplicationContext _contextOf(
  List<BeanDefinition<Object>> definitions,
) => AnnotationConfigApplicationContext([
  BeanModule('notes', definitions),
], environment: StandardEnvironment(systemEnvironment: {}));

BeanDefinition<_Notes> _notes({
  bool lazy = false,
  String scope = ScopeType.singleton,
  AopProxyFactory? aopProxy,
}) => BeanDefinition<_Notes>(
  name: 'notes',
  source: _source,
  types: const [_Notes, _NotesApi],
  lazy: lazy,
  scope: scope,
  aopProxy: aopProxy ?? _factory,
  create: (_) => _Notes(),
);

BeanDefinition<DefaultPointcutAdvisor> _advisor(String methodName) =>
    _advisorOf(NameMatchMethodPointcut([methodName]), name: methodName);

BeanDefinition<DefaultPointcutAdvisor> _advisorOf(
  AopPointcut pointcut, {
  String name = 'audit',
}) => BeanDefinition<DefaultPointcutAdvisor>(
  name: '${name}Advisor',
  types: const [DefaultPointcutAdvisor, PointcutAdvisor, Advisor],
  create: (_) => DefaultPointcutAdvisor(pointcut, _Proceeds()),
);

const _target = AopTarget('_Notes', types: ['_Notes', '_NotesApi']);

const _find = MethodSignature.of('find', _target, declaringType: '_NotesApi');

// What the generator writes for `final class _Notes implements _NotesApi`
// with a handler `purge` that _NotesApi does not declare.
final _factory = AopProxyFactory(
  signatures: const [_find],
  unproxied: const [MethodSignature.of('purge', _target)],
  create: (target, invoker) => _NotesProxy(target as _Notes, invoker),
);

const _placeholder = AopProxyFactory.deferred(
  signatures: [_find],
  unproxied: [MethodSignature.of('purge', _target)],
);

final _purge = IntrospectedMethod<_Notes>(
  'purge',
  invoke: (notes, arguments) => notes.purge(),
);

final class _Proceeds implements MethodInterceptor {
  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}

// Matches `find`, and counts how often it is asked about each method.
final class _FindPointcut implements AopPointcut {
  final asked = <String, int>{};

  @override
  bool matches(MethodSignature signature, String beanName) {
    asked.update(signature.name, (count) => count + 1, ifAbsent: () => 1);
    return signature.name == 'find';
  }
}

abstract interface class _NotesApi {
  String find();
}

final class _Notes implements _NotesApi {
  @override
  String find() => 'found';

  String purge() => 'purged';
}

final class _NotesProxy with AdvisedWrapper implements _NotesApi {
  _NotesProxy(this._target, this.aopInvoker);

  final _Notes _target;

  @override
  final ProxyInvoker aopInvoker;

  @override
  Object get aopTarget => _target;

  @override
  String find() =>
      aopInvoker.invoke(
            proxy: this,
            target: _target,
            methodIndex: 0,
            arguments: const [],
            original: (arguments) => _target.find(),
          )!
          as String;
}
