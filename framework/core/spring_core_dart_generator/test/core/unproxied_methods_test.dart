// The methods of a bean that are called by their description and that its
// proxy has not, being only the bean's interfaces: the factory lists them,
// and advice the build knows on one of them fails the build.
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _annotations = '''
@BeanMethodAnnotation()
class Handles {
  const Handles();
}

abstract interface class NotesApi {
  @Handles()
  String find();
}
''';

String _notes({
  String modifier = 'final ',
  String onClass = '',
  String onPurge = '',
}) =>
    '''
$_annotations
@Service()
$onClass
${modifier}class Notes implements NotesApi {
  @override
  String find() => 'found';

  @Handles()
  $onPurge
  String purge(int id, {bool hard = false}) => 'purged';

  @EventListener()
  void onText(String text) {}

  void plain() {}
}
''';

const _whyTheAdviceIsLost =
    'but the advice would never run: the proxy of Notes is only its '
    'interfaces, none of them declares purge, and such a call goes to the '
    'bean itself. Let the proxy be the class (declare Notes without final or '
    'sealed, and build without aop_proxies: interfaces), or move the advised '
    'work to a bean this one calls.';

// `Notes` written on a base class no generated class can implement (its
// private field): `onText` is inherited from it, and [onBase] and [onClass]
// stand on the two classes.
String _inheritingNotes({String onBase = '', String onClass = ''}) =>
    '''
$_annotations
$onBase
abstract class Listening {
  final _heard = <String>[];

  @EventListener()
  void onText(String text) => _heard.add(text);
}

@Service()
$onClass
final class Notes extends Listening implements NotesApi {
  @override
  String find() => 'found';
}
''';

// `Notes` as what a `@Bean` method returns, with a private field: no
// generated class implements it, and none extends it either.
String _producedNotes({String onPurge = ''}) =>
    '''
$_annotations
class Notes implements NotesApi {
  final _purged = <int>[];

  @override
  String find() => 'found';

  @Handles()
  $onPurge
  String purge(int id) {
    _purged.add(id);
    return 'purged';
  }
}

@Configuration()
class NotesConfiguration {
  @Bean()
  Notes notes() => Notes();
}
''';

const _asAProducedClass =
    'Let the proxy be the class (a generated class implements Notes when it '
    'is public, not base and without private instance members, or extends '
    'it when it is a component class with a generative constructor and no '
    'type parameters, not what a @Bean method returns)';

const _passing = '''
class Passing implements MethodInterceptor {
  const Passing();

  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}
''';

void main() {
  group('a bean proxied through its interfaces only', () {
    test('lists the described methods none of them declares', () async {
      final output = await generateModule(_notes(), proxyMode: ProxyMode.all);
      expect(
        output,
        contains(r'class_$NotesProxywithAdvisedWrapperimplementsNotesApi{'),
      );
      expect(
        output,
        hasCode(r'''
unproxied: const [
  MethodSignature.of(
    r'purge',
    _$target3,
    returnType: r'String',
    parameterTypes: [r'int', r'bool'],
    parameterNames: [r'id', r'hard'],
    annotations: [Handles()],
    annotationTypes: [r'Handles'],
  ),
  MethodSignature.of(
    r'onText',
    _$target3,
    returnType: r'void',
    parameterTypes: [r'String'],
    parameterNames: [r'text'],
  ),
],'''),
      );
      expect(output, isNot(contains("r'plain'")));
      expect(
        output.replaceAll('///', ''),
        hasCode(
          'Called on the bean itself, past this proxy: `purge`, `onText`; '
          'advice that matches one of them fails the startup.',
        ),
      );
    });

    test('lists them with aop_proxies: interfaces too', () async {
      final output = await generateModule(
        _notes(modifier: ''),
        proxyMode: ProxyMode.interfaces,
      );
      expect(
        output,
        contains(r'class_$NotesProxywithAdvisedWrapperimplementsNotesApi{'),
      );
      expect(
        output,
        hasCode("unproxied: const [MethodSignature.of(r'purge',"),
      );
    });

    test('lists them in the proxy the application build prunes to the '
        'advised members', () async {
      final output = await generateApplication('''
${_notes()}
@Aspect()
@Component()
class Audit {
  @Before('execution(* NotesApi.find(..))')
  void before() {}
}
''');
      expect(
        output,
        hasCode("unproxied: const [MethodSignature.of(r'purge',"),
      );
    });

    test('lists a method it inherits, with the class it is written '
        'in', () async {
      final output = await generateModule(
        _inheritingNotes(onClass: '@Observed()'),
        proxyMode: ProxyMode.all,
      );
      expect(
        output,
        contains(r'class_$NotesProxywithAdvisedWrapperimplementsNotesApi{'),
      );
      expect(
        output,
        hasCode(r'''
unproxied: const [
  MethodSignature.of(
    r'onText',
    _$target1,
    declaringType: r'Listening',
    returnType: r'void',
    parameterTypes: [r'String'],
    parameterNames: [r'text'],
    implementingTypes: [r'Listening'],
    implementingTypeAnnotations: [],
    implementingTypeAnnotationTypes: [],
  ),
],'''),
      );
    });

    test('keeps its proxy, with the list, when only an advisor read by its '
        'annotation matches such a method', () async {
      final output = await generateApplication('''
class Audited {
  const Audited();
}

${_notes(onPurge: '@Audited()')}
$_passing
@Configuration()
class AuditConfiguration {
  @Bean()
  Advisor audit() => DefaultPointcutAdvisor(
    const AnnotationMatchingPointcut<Audited>(),
    const Passing(),
  );
}
''');
      expect(output, isNot(contains('AopProxyFactory.pruned(')));
      expect(
        output,
        hasCode("unproxied: const [MethodSignature.of(r'purge',"),
      );
    });
  });

  test('a bean whose proxy is its class lists none', () async {
    final output = await generateModule(
      _notes(modifier: ''),
      proxyMode: ProxyMode.all,
    );
    expect(
      output,
      contains(r'class_$NotesProxywithAdvisedWrapperimplementsNotes,NotesApi{'),
    );
    expect(output, isNot(contains('unproxied')));
  });

  test('a bean no advice of the application matches lists none', () async {
    final output = await generateApplication(_notes());
    expect(output, hasCode('aopProxy: const AopProxyFactory.pruned('));
    expect(output, isNot(contains('unproxied')));
  });

  group('advice on a described method the proxy has not fails the build', () {
    test('for an annotation on the method', () async {
      await expectBuildError(
        _notes(onPurge: '@Observed()'),
        '@Observed advises Notes.purge, which is called by its description '
        '(@Handles), $_whyTheAdviceIsLost',
        proxyMode: ProxyMode.all,
      );
    });

    test('for an annotation on the class, every such method at once', () async {
      final result = await buildPackage({
        'lib/src/beans.dart': scanRoot,
        'lib/src/service.dart': '$coreImport${_notes(onClass: '@Observed()')}',
      }, proxyMode: ProxyMode.all);
      final errors = result.errors.join('\n');
      expect(
        errors,
        contains(
          '@Observed on Notes advises Notes.purge, which is called by its '
          'description (@Handles), $_whyTheAdviceIsLost',
        ),
      );
      expect(
        errors,
        contains(
          '@Observed on Notes advises Notes.onText, which is called by its '
          'description (@EventListener), but the advice would never run',
        ),
      );
    });

    test('for a pointcut of an aspect', () async {
      await expectBuildError(
        '''
${_notes()}
@Aspect()
@Component()
class Audit {
  @Before('execution(* Notes.purge(..))')
  void before() {}
}
''',
        'The advice @Before Audit.before matches Notes.purge, which is called '
            'by its description (a handler, an event listener, a scheduled '
            'task), but it would never run: the proxy of Notes is only its '
            'interfaces, none of them declares purge, and such a call goes to '
            'the bean itself. Let the proxy be the class (declare Notes '
            'without final or sealed, and build without aop_proxies: '
            'interfaces), move the advised work to a bean this one calls, or '
            'write the pointcut so that it does not match purge.',
        proxyMode: ProxyMode.all,
      );
    });

    test('for the pointcut of an advisor bean', () async {
      await expectBuildError(
        '''
${_notes()}
$_passing
@Configuration()
class AuditConfiguration {
  @Bean()
  Advisor audit() => DefaultPointcutAdvisor(
    ExpressionPointcut('execution(* Notes.purge(..))'),
    const Passing(),
  );
}
''',
        'The advisor audit matches Notes.purge, which is called by its '
            'description (a handler, an event listener, a scheduled task), but '
            'it would never run',
        proxyMode: ProxyMode.all,
      );
    });

    test('and says how the class of a @Bean method gets a proxy of its '
        'own', () async {
      await expectBuildError(
        _producedNotes(onPurge: '@Observed()'),
        '@Observed advises Notes.purge, which is called by its description '
        '(@Handles), but the advice would never run: the proxy of Notes is '
        'only its interfaces, none of them declares purge, and such a call '
        'goes to the bean itself. $_asAProducedClass, or move the advised '
        'work to a bean this one calls.',
        proxyMode: ProxyMode.all,
      );
      await expectBuildError(
        '''
${_producedNotes()}
@Aspect()
@Component()
class Audit {
  @Before('execution(* Notes.purge(..))')
  void before() {}
}
''',
        'such a call goes to the bean itself. $_asAProducedClass, move the '
            'advised work to a bean this one calls, or write the pointcut so '
            'that it does not match purge.',
        proxyMode: ProxyMode.all,
      );
    });
  });

  group('an annotation its advisor reads in its own way is left to the '
      'start', () {
    test('on the bean class, for a method written in a base class', () async {
      final output = await generateModule(
        _inheritingNotes(onClass: '@Observed()'),
        proxyMode: ProxyMode.all,
      );
      expect(
        output,
        hasCode("unproxied: const [MethodSignature.of(r'onText',"),
      );
    });

    test('on a base class of the bean, for a method written in the '
        'bean class', () async {
      final output = await generateModule('''
$_annotations
@Retryable(delay: Duration.zero)
abstract class Remote {
  final _calls = <String>[];

  void called(String name) => _calls.add(name);
}

@Service()
final class Notes extends Remote implements NotesApi {
  @override
  String find() => 'found';

  @Handles()
  String purge(int id) => 'purged';
}
''', proxyMode: ProxyMode.all);
      expect(
        output,
        hasCode("unproxied: const [MethodSignature.of(r'purge',"),
      );
    });

    test('on a @protected method, which some advisors leave out', () async {
      final output = await generateModule(
        "import 'package:meta/meta.dart';\n"
        "${_notes(onPurge: '@protected\n  @Observed()')}",
        proxyMode: ProxyMode.all,
      );
      expect(output, hasCode("unproxied: const [MethodSignature.of(r'purge',"));
    });
  });
}
