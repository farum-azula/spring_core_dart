// Handler methods of a controller and of an advice whose proxy is only their
// interfaces (a final class): the request is served by the bean behind the
// proxy, and refused when that would skip advice of the method. The beans are
// described by hand (no generated code); the container makes the proxies.
import 'dart:convert';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

// The methods that ran on a bean, and the ones advice ran around.
final _ran = <String>[];
final _advised = <String>[];

// The errors no @ExceptionHandler took.
final _refused = <Object>[];

class _NoteMissing implements Exception {}

abstract interface class _Listing {
  String list();

  String count();

  String fail();
}

final class _Notes implements _Listing {
  @override
  String list() {
    _ran.add('list');
    return 'first, second';
  }

  @override
  String count() {
    _ran.add('count');
    return '2';
  }

  @override
  String fail() => throw _NoteMissing();
}

final class _NotesProxy with AdvisedWrapper implements _Listing {
  _NotesProxy(this._target, this.aopInvoker);

  final _Listing _target;

  @override
  final ProxyInvoker aopInvoker;

  @override
  Object get aopTarget => _target;

  @override
  String list() => _target.list();

  @override
  String count() => _target.count();

  @override
  String fail() => _target.fail();
}

abstract interface class _Answering {
  ResponseEntity<String> missing(_NoteMissing error);

  void reset();
}

final class _Errors implements _Answering {
  @override
  ResponseEntity<String> missing(_NoteMissing error) {
    _ran.add('missing');
    return ResponseEntity.status(HttpStatus.notFound).body('no such note');
  }

  @override
  void reset() {}
}

final class _ErrorsProxy with AdvisedWrapper implements _Answering {
  _ErrorsProxy(this._target, this.aopInvoker);

  final _Answering _target;

  @override
  final ProxyInvoker aopInvoker;

  @override
  Object get aopTarget => _target;

  @override
  ResponseEntity<String> missing(_NoteMissing error) => _target.missing(error);

  @override
  void reset() => _target.reset();
}

final class _Recording implements MethodInterceptor {
  _Recording(this.methodName);

  final String methodName;

  @override
  Object? invoke(MethodInvocation invocation) {
    _advised.add(methodName);
    return invocation.proceed();
  }
}

final class _Unclaimed implements HandlerExceptionResolver {
  @override
  ErrorResponse? resolveException(
    ServerHttpRequest request,
    Object error, {
    HandlerMethod? handler,
  }) {
    _refused.add(error);
    return null;
  }
}

MethodSignature _signature(String name, String declaringType, String target) =>
    MethodSignature(
      name: name,
      declaringType: declaringType,
      targetType: target,
    );

IntrospectedMethod<_Notes> _route(
  String path,
  String Function(_Notes notes) call,
) => IntrospectedMethod<_Notes>(
  path,
  returnTypeInfo: const ClassType<String>(),
  invoke: (notes, arguments) => call(notes),
  annotations: [GetMapping('/notes/$path')],
);

// A module whose beans are advised on the method [advisedMethod] only.
BeanModule _module(String advisedMethod) =>
    BeanModule('interface_proxy_handler', [
      BeanDefinition<_Notes>(
        name: 'notes',
        types: const [_Notes, _Listing],
        create: (_) => _Notes(),
        aopProxy: AopProxyFactory(
          signatures: [
            _signature('list', '_Listing', '_Notes'),
            _signature('count', '_Listing', '_Notes'),
            _signature('fail', '_Listing', '_Notes'),
          ],
          create: (target, invoker) => _NotesProxy(target as _Listing, invoker),
        ),
        annotatedMethods: [
          _route('list', (notes) => notes.list()),
          _route('count', (notes) => notes.count()),
          _route('fail', (notes) => notes.fail()),
        ],
        annotations: const [RestController()],
      ),
      BeanDefinition<_Errors>(
        name: 'errors',
        types: const [_Errors, _Answering],
        create: (_) => _Errors(),
        aopProxy: AopProxyFactory(
          signatures: [
            _signature('missing', '_Answering', '_Errors'),
            _signature('reset', '_Answering', '_Errors'),
          ],
          create: (target, invoker) =>
              _ErrorsProxy(target as _Answering, invoker),
        ),
        annotatedMethods: [
          IntrospectedMethod<_Errors>(
            'missing',
            parameterTypes: [_NoteMissing],
            parameters: const [
              IntrospectedParameter(
                'error',
                type: ClassType<_NoteMissing>(),
                isRequired: true,
              ),
            ],
            returnTypeInfo: const GenericType<ResponseEntity<String>>([
              ClassType<String>(),
            ]),
            invoke: (errors, arguments) =>
                errors.missing(arguments.first! as _NoteMissing),
            annotations: const [ExceptionHandler()],
          ),
        ],
        annotations: const [RestControllerAdvice()],
      ),
      // `reset`, which no request calls, is advised as well: the advice bean
      // is a proxy whatever [advisedMethod] is.
      BeanDefinition<DefaultPointcutAdvisor>(
        name: 'advisor',
        types: const [DefaultPointcutAdvisor, PointcutAdvisor, Advisor],
        create: (_) => DefaultPointcutAdvisor(
          NameMatchMethodPointcut([advisedMethod, 'reset']),
          _Recording(advisedMethod),
        ),
      ),
      BeanDefinition<_Unclaimed>(
        name: 'unclaimed',
        types: const [_Unclaimed, HandlerExceptionResolver],
        create: (_) => _Unclaimed(),
      ),
    ]);

SpringApplication _application(String advisedMethod) => SpringApplication(
  [_module(advisedMethod)],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterLoggingAutoConfiguration,
    springBootStarterWebAutoConfiguration,
  ],
);

void main() {
  setUp(() {
    _ran.clear();
    _advised.clear();
    _refused.clear();
  });

  group('a proxy that advises another member of its bean', () {
    final app = springBootTest(
      _application('list'),
      properties: {'logging.level.root': 'off'},
    );

    Future<MockServerHttpResponse> get(String path) async {
      final request = MockRequestBuilder(HttpMethod.get, path);
      final result = await app.mockMvc.perform(request);
      return result.response;
    }

    test('lets a request run the handler method on the bean behind '
        'it', () async {
      expect(app.context.getBeanByName('notes'), isA<_NotesProxy>());
      final response = await get('/notes/count');
      expect(response.statusCode, 200);
      expect(response.bodyText, '2');
      expect(_ran, ['count']);
      expect(_advised, isEmpty);
      expect(_refused, isEmpty);
    });

    test('lets an @ExceptionHandler method of an advice answer from the bean '
        'behind it', () async {
      expect(app.context.getBeanByName('errors'), isA<_ErrorsProxy>());
      final response = await get('/notes/fail');
      expect(response.statusCode, 404);
      expect(response.bodyText, 'no such note');
      expect(_ran, ['missing']);
      expect(_advised, isEmpty);
    });
  });

  group('a proxy that advises the handler method itself', () {
    final app = springBootTest(
      _application('count'),
      properties: {'logging.level.root': 'off'},
    );

    test('has the request answered with a 500 without details, and the method '
        'does not run', () async {
      final request = MockRequestBuilder(HttpMethod.get, '/notes/count');
      final result = await app.mockMvc.perform(request);
      final response = result.response;
      expect(response.statusCode, 500);
      expect(response.headers.contentType, MediaType.applicationProblemJson);
      expect(jsonDecode(response.bodyText), {
        'type': 'about:blank',
        'title': 'Internal Server Error',
        'status': 500,
      });
      expect(
        _refused.single,
        isA<AopConfigException>().having(
          (exception) => exception.message,
          'message',
          startsWith('Cannot call _Notes.count past its proxy _NotesProxy'),
        ),
      );
      expect(_ran, isEmpty);
      expect(_advised, isEmpty);
    });
  });

  group('a proxy that advises the @ExceptionHandler method', () {
    final app = springBootTest(
      _application('missing'),
      properties: {'logging.level.root': 'off'},
    );

    test('has the refusal logged and the request answered with a 500, and the '
        'method does not run', () async {
      const name = 'spring.web.mvc';
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen((record) {
        if (record.loggerName == name) {
          records.add(record);
        }
      });
      final previous = SpringLog.configuredLevels[name];
      final handler = SpringLog.handler;
      SpringLog.setLevel(name, SpringLogLevel.warning);
      SpringLog.handler = (_) {};
      final MockServerHttpResponse response;
      try {
        final request = MockRequestBuilder(HttpMethod.get, '/notes/fail');
        final result = await app.mockMvc.perform(request);
        response = result.response;
      } finally {
        SpringLog.handler = handler;
        SpringLog.setLevel(name, previous);
        stop();
      }
      expect(response.statusCode, 500);
      expect(response.bodyText, isNot(contains('past its proxy')));
      final warning = records.firstWhere(
        (record) => record.error is AopConfigException,
      );
      expect(warning.message, contains('_Errors.missing'));
      expect(
        warning.error,
        isA<AopConfigException>().having(
          (exception) => exception.message,
          'message',
          startsWith('Cannot call _Errors.missing past its proxy _ErrorsProxy'),
        ),
      );
      expect(_ran, isEmpty);
      expect(_advised, isEmpty);
    });
  });
}
