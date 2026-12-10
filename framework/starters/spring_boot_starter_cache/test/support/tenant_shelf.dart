// A cached bean whose key reads a name of an EvaluationContextExtension
// bean (`tenant`), and the extension, which reads a cached bean of its own:
// with their proxies written like the generator writes them. The build
// leaves an expression with a name of an extension to the interpreter, so
// the signature has no compiled form.
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// Books per tenant: the key is `tenant:isbn`.
class Shelf {
  int loads = 0;

  @Cacheable('books', key: "tenant + ':' + #isbn")
  String find(String isbn) {
    loads++;
    return 'book $isbn';
  }
}

/// Says which tenant a user belongs to; cached itself.
class Directory {
  int lookups = 0;

  @Cacheable('books')
  String tenantOf(String user) {
    lookups++;
    return 'acme';
  }
}

/// Gives expressions the tenant of the current user: `tenant`.
@SpelContributes(names: {'tenant'})
final class TenantExtension extends EvaluationContextExtension {
  TenantExtension(this.directory);

  final Directory directory;

  @override
  String get extensionId => 'tenants';

  @override
  Map<String, Object?> get properties => {
    'tenant': directory.tenantOf('current'),
  };
}

const _shelf = AopTarget('Shelf', types: ['Shelf']);
const _directory = AopTarget('Directory', types: ['Directory']);

final _shelfProxies = AopProxyFactory(
  signatures: const [
    MethodSignature.of(
      'find',
      _shelf,
      returnType: 'String',
      parameterTypes: ['String'],
      parameterNames: ['isbn'],
      annotations: [Cacheable('books', key: "tenant + ':' + #isbn")],
      annotationTypes: ['Cacheable'],
    ),
  ],
  create: (target, invoker) => _ShelfProxy(target as Shelf, invoker),
);

final _directoryProxies = AopProxyFactory(
  signatures: const [
    MethodSignature.of(
      'tenantOf',
      _directory,
      returnType: 'String',
      parameterTypes: ['String'],
      parameterNames: ['user'],
      annotations: [Cacheable('books')],
      annotationTypes: ['Cacheable'],
    ),
  ],
  create: (target, invoker) => _DirectoryProxy(target as Directory, invoker),
);

class _ShelfProxy implements Shelf {
  _ShelfProxy(this._target, this._invoker);

  final Shelf _target;
  final ProxyInvoker _invoker;

  @override
  int get loads => _target.loads;

  @override
  set loads(int value) => _target.loads = value;

  @override
  String find(String isbn) =>
      _invoker.invoke(
            proxy: this,
            target: _target,
            methodIndex: 0,
            arguments: [isbn],
            original: (args) => _target.find(args[0]! as String),
          )!
          as String;
}

class _DirectoryProxy implements Directory {
  _DirectoryProxy(this._target, this._invoker);

  final Directory _target;
  final ProxyInvoker _invoker;

  @override
  int get lookups => _target.lookups;

  @override
  set lookups(int value) => _target.lookups = value;

  @override
  String tenantOf(String user) =>
      _invoker.invoke(
            proxy: this,
            target: _target,
            methodIndex: 0,
            arguments: [user],
            original: (args) => _target.tenantOf(args[0]! as String),
          )!
          as String;
}

/// The shelf, the directory and the extension, as a module.
final shelfModule = BeanModule('shelf', [
  BeanDefinition<Shelf>(
    name: 'shelf',
    create: (_) => Shelf(),
    aopProxy: _shelfProxies,
  ),
  BeanDefinition<Directory>(
    name: 'directory',
    create: (_) => Directory(),
    aopProxy: _directoryProxies,
  ),
  BeanDefinition<TenantExtension>(
    name: 'tenantExtension',
    types: const [TenantExtension, EvaluationContextExtension],
    create: (r) => TenantExtension(r.dependency<Directory>()),
  ),
]);
