// The intermediate model between `BeanScanner` (reads analyzer elements)
// and `ModuleEmitter` (writes Dart code). The scanner fills one
// [ModuleModel] per output file (a `@ComponentScan` or a
// `@SpringBootApplication`); the emitter turns it into a `*.spring.dart`
// library. Examples in this file show generated code
// without its import prefixes (`_i1.`, `_i2.`).

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:spring_core_dart_generator/src/core/introspection/introspection_model.dart';
import 'package:spring_core_dart_generator/src/core/spel/member_expressions.dart';

/// What an injection point asks for: one bean, all beans of a type in some
/// collection, a provider, a property value or a named resource.
///
/// The scanner derives it from the declared type and annotations of a
/// constructor parameter, field, setter or method parameter, and the
/// emitter picks the resolver call from it:
///
/// ```dart
/// // Input:
/// @Component()
/// class Host {
///   Host(
///     Plugin single,               // PointKind.single
///     List<Plugin> list,           // PointKind.list (also Iterable)
///     Set<Plugin> set,             // PointKind.set
///     Map<String, Plugin> map,     // PointKind.map (keys: bean names)
///     ObjectProvider<Plugin> lazy, // PointKind.provider
///     @Value(r'${port:80}') int port, // PointKind.value
///   );
/// }
/// // Output (create closure):
/// create: (r) => Host(
///   r.dependency<Plugin>(name: r'single'),
///   r.dependencyList<Plugin>(),
///   r.dependencyList<Plugin>().toSet(),
///   r.dependencyMap<Plugin>(),
///   r.provider<Plugin>(),
///   r.value<int>(r'${port:80}'),
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // AutowiredAnnotationBeanPostProcessor resolves the same shapes at
/// // runtime through DependencyDescriptor and reflection:
/// @Component
/// class Host {
///   Host(Plugin single, List<Plugin> list, Set<Plugin> set,
///        Map<String, Plugin> map, ObjectProvider<Plugin> lazy,
///        @Value("${port:80}") int port) {}
/// }
/// ```
enum PointKind {
  /// One bean of the type (`r.dependency<T>()`).
  single,

  /// All beans of the element type, as a `List` or `Iterable`, in order.
  list,

  /// All beans of the element type, as a `Set`.
  set,

  /// All beans of the value type, keyed by bean name (`Map<String, T>`).
  map,

  /// An `ObjectProvider<T>` (or `ObjectFactory<T>`, `Provider<T>`): the
  /// bean is looked up when the code asks for it, not at injection.
  provider,

  /// A `@Value` expression, resolved against the environment and
  /// converted to the declared type.
  value,

  /// A `@Resource` field or setter: the bean named [InjectionPoint.name]
  /// (`r.resource<T>('name')`).
  resource,
}

/// Something the container must supply: a constructor or method argument,
/// a field or a setter.
///
/// Each injection point becomes both a resolver call in the generated
/// code and a `Dependency` entry in `BeanDefinition.dependencies`:
///
/// ```dart
/// // Input:
/// @Service()
/// class ApiImpl {
///   ApiImpl(this.dep, {@Qualifier('x') Other? other});
///   final Other dep;
/// }
/// // Output:
/// dependencies: const [
///   Dependency(Other, name: r'dep'),
///   Dependency(Other, qualifier: r'x', optional: true, name: r'other'),
/// ],
/// create: (r) => ApiImpl(
///   r.dependency<Other>(name: r'dep'),
///   other: r.optionalDependency<Other>(qualifier: r'x', name: r'other'),
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // Spring models the same thing at runtime as a DependencyDescriptor
/// // built from a reflected MethodParameter or Field:
/// var descriptor = new DependencyDescriptor(
///     MethodParameter.forExecutable(ctor, 1), /* required */ false);
/// Object other = beanFactory.resolveDependency(descriptor, "apiImpl");
/// ```
class InjectionPoint {
  /// Creates an injection point; [type] must not be nullable, since
  /// nullability is expressed by [optional].
  InjectionPoint({
    required this.kind,
    required this.type,
    required this.optional,
    this.qualifier,
    this.name,
    this.expression,
    this.defaultValue,
    this.allowEmpty = false,
    this.lazy,
    this.fallbackToType = false,
    this.exactType,
  });

  /// A copy for a constructor or `@Bean` method parameter.
  ///
  /// A Dart [defaultValue] makes the point optional: the default is used
  /// when nothing is found. With [collectionsMayBeEmpty], a required
  /// collection without a default resolves to an empty one when no bean
  /// matches, like Spring's `ConstructorResolver` fallback for single
  /// constructors.
  InjectionPoint forParameter({
    DartObject? defaultValue,
    bool collectionsMayBeEmpty = false,
  }) => InjectionPoint(
    kind: kind,
    type: type,
    optional: optional || defaultValue != null,
    qualifier: qualifier,
    name: name,
    expression: expression,
    defaultValue: defaultValue,
    lazy: lazy,
    fallbackToType: fallbackToType,
    exactType: exactType,
    allowEmpty:
        collectionsMayBeEmpty &&
        defaultValue == null &&
        !optional &&
        (kind == PointKind.list ||
            kind == PointKind.set ||
            kind == PointKind.map),
  );

  /// A copy marked [optional], for the `dependencies` metadata of a bean
  /// with alternative constructors, where no single parameter is required.
  /// The lookup in the generated code is unchanged. A `@Value` point is
  /// returned as it is.
  InjectionPoint asOptional() => kind == PointKind.value
      ? this
      : InjectionPoint(
          kind: kind,
          type: type,
          optional: true,
          qualifier: qualifier,
          name: name,
          expression: expression,
          defaultValue: defaultValue,
          lazy: lazy,
          allowEmpty: allowEmpty,
          fallbackToType: fallbackToType,
          exactType: exactType,
        );

  /// How the value is looked up: one bean, a collection, a value...
  final PointKind kind;

  /// The requested bean type (the element type for collections and
  /// providers), or the target type of a `@Value`; never nullable.
  final InterfaceType type;

  /// Whether the point may stay unsatisfied: its type is nullable in the
  /// source, or it has a Dart default value.
  ///
  /// An optional point resolves to `null` (or an absent collection)
  /// instead of failing, like `@Autowired(required = false)` in Spring.
  final bool optional;

  /// The `@Qualifier` or `@Named` value, if any.
  final String? qualifier;

  /// The parameter or field name. Among several beans of the type, the
  /// one with this name is chosen.
  final String? name;

  /// The `@Value` expression, for a [PointKind.value] point.
  final String? expression;

  /// The parameter's Dart default value, used when no bean (or property)
  /// is found.
  final DartObject? defaultValue;

  /// Whether a required collection resolves to an empty collection when
  /// no bean matches (constructor and `@Bean` method parameters only).
  final bool allowEmpty;

  /// For a `@Lazy` single bean: the generated lazy proxy that is injected
  /// instead and resolves the bean on every member access (Spring's
  /// lazy-resolution proxy).
  final ProxyModel? lazy;

  /// For a `@Resource` point without an explicit name: inject by type when
  /// no bean has the field or setter name (Spring's
  /// `fallbackToDefaultTypeMatch`).
  final bool fallbackToType;

  /// For a single bean of a function or record type: that type. [type] is
  /// then `Function` or `Record`, which cannot tell such beans apart.
  final DartType? exactType;
}

/// One argument of a call the generated code makes to create or set up a
/// bean (a constructor, a `@Bean` method, an `@Autowired` method): what to
/// inject and, for a named parameter, under which name.
///
/// ```dart
/// // Input:
/// ApiImpl(this.dep, {Other? other});
/// // Output: one positional and one named argument
/// ApiImpl(
///   r.dependency<Other>(name: r'dep'),
///   other: r.optionalDependency<Other>(name: r'other'),
/// )
/// ```
///
/// Spring (Java):
///
/// ```java
/// // Spring has no named parameters; ConstructorResolver resolves each
/// // argument by index and invokes the constructor reflectively:
/// ctor.newInstance(resolvedArgs);
/// ```
class Argument {
  /// Creates an argument; pass [namedAs] for named parameters.
  Argument(this.point, {this.namedAs});

  /// What to inject for this argument.
  final InjectionPoint point;

  /// The parameter's name for a named parameter, `null` for a positional
  /// one. A private named parameter is passed under its public name.
  final String? namedAs;
}

/// How the container creates a bean instance; the emitter writes it as the
/// `create` closure of the `BeanDefinition`.
///
/// It is one of: a constructor call ([ConstructorCreation]), a `@Bean`
/// method call ([BeanMethodCreation]), a generated interface
/// implementation ([InterfaceProxyCreation]), constructor binding of a
/// `@ConfigurationProperties` class ([ConfigurationPropertiesCreation]),
/// or one a package's part makes and writes itself ([PackageCreation]: a
/// generated data repository).
///
/// ```dart
/// // Output for a component and for a @Bean method:
/// create: (r) => Greeter(r.dependency<Clock>(name: r'clock')),
/// create: (r) => r.dependency<Config>(qualifier: r'config').clock(),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ConstructorResolver picks between autowireConstructor(...) and
/// // instantiateUsingFactoryMethod(...) at runtime, via reflection.
/// ```
sealed class Creation {
  /// The arguments passed to the constructor or factory method, in order;
  /// empty for creations that inject nothing themselves.
  List<Argument> get arguments;
}

/// A bean created by calling a constructor of its class, `Type(args)` or
/// `Type.named(args)`: the usual creation of a component.
///
/// The constructor is the `@Autowired` one, else the only public one, the
/// primary constructor, or the one callable without arguments; any other
/// choice is ambiguous and fails the build. For a full-mode
/// `@Configuration` class or a class with `@Lookup` methods, the generated
/// subclass is created instead.
///
/// ```dart
/// // Input:
/// @Component()
/// class Pool {
///   @Autowired()
///   Pool.sized(@Value(r'${pool.size:4}') int size);
/// }
/// // Output:
/// create: (r) => Pool.sized(r.value<int>(r'${pool.size:4}')),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // Spring selects the @Autowired (or single) constructor and calls
/// // it reflectively through BeanUtils.instantiateClass(ctor, args).
/// @Component
/// class Pool {
///   @Autowired
///   Pool(@Value("${pool.size:4}") int size) {}
/// }
/// ```
class ConstructorCreation extends Creation {
  /// Creates a constructor call; [constructorName] is `null` for the
  /// unnamed constructor.
  ConstructorCreation(
    this.constructorName,
    this.arguments, {
    this.configuration,
    this.lookup,
    this.alternatives = const [],
  });

  /// The constructor's name; `null` for the unnamed constructor.
  final String? constructorName;

  @override
  final List<Argument> arguments;

  /// For a full-mode `@Configuration` class: the generated subclass that is
  /// created instead (its constructor takes the bean factory first).
  final ConfigurationClassModel? configuration;

  /// For a class with `@Lookup` methods: the generated subclass that is
  /// created instead (its constructor takes the bean factory first).
  final LookupClassModel? lookup;

  /// The other `@Autowired(required: false)` constructors, fewer
  /// parameters last: the constructor above is called when the beans of
  /// its parameters exist, else the first alternative whose beans exist,
  /// else the last one (Spring's ConstructorResolver).
  ///
  /// ```dart
  /// create: (r) => r.containsBeanOfType(Clock)
  ///     ? Report(r.dependency<Clock>(name: r'clock'))
  ///     : Report(),
  /// ```
  final List<ConstructorAlternative> alternatives;
}

/// Another `@Autowired(required: false)` constructor the container may call
/// when the beans of the selected one are missing (see
/// [ConstructorCreation.alternatives]).
class ConstructorAlternative {
  /// Creates an alternative; [constructorName] is `null` for the unnamed
  /// constructor.
  ConstructorAlternative(this.constructorName, this.arguments);

  /// The constructor's name; `null` for the unnamed constructor.
  final String? constructorName;

  /// One argument per parameter, in order.
  final List<Argument> arguments;
}

/// A bean that is a generated implementation of an annotated interface,
/// such as a `@WebSocketClient`: `_$XImpl.$create(r)`.
///
/// The interface has no class to construct, so the generator writes one
/// whose methods forward every call to an `InvocationHandler`. It gets the
/// handler for interface `X` from the `InvocationHandlerFactory` bean of
/// the starter that owns the annotation.
///
/// ```dart
/// // Input:
/// @WebSocketClient('support')
/// abstract interface class SupportSocket { ... }
/// // Output:
/// create: (r) => _$SupportSocketImpl.$create(r),
/// ```
class InterfaceProxyCreation extends Creation {
  /// Creates the interface proxy of [model].
  InterfaceProxyCreation(this.model);

  /// The interface and the methods the generated class implements.
  final InterfaceProxyModel model;

  @override
  List<Argument> get arguments => const [];
}

/// A bean that a package's part (a `PackageGeneration`) adds to the module
/// and makes itself: the part's model of the bean is in a subclass of
/// its own, and the part writes the body of its `create` closure
/// (`PackageGeneration.beanCreation`), usually the factory of a class it
/// generates (`PackageGeneration.classes`). The data starter's
/// repositories are made so.
///
/// ```dart
/// // Input:
/// abstract interface class BookRepository
///     implements ListCrudRepository<Book, int> { ... }
/// // Output:
/// create: (r) => _$BookRepositoryImpl.$create(r),
/// ```
///
/// Spring (Java): a bean definition with an instance supplier that a
/// module's `BeanRegistrationAotProcessor` contributes, as Spring Data's
/// for its repositories.
abstract class PackageCreation extends Creation {
  /// A creation of a part's bean.
  PackageCreation();

  /// None: the part's creation resolves what it needs itself.
  @override
  List<Argument> get arguments => const [];
}

/// A `@ConfigurationProperties` class whose constructor parameters are
/// bound from properties instead of injected as beans.
///
/// The bean is created by `ConstructorBound.from` of `spring_boot_dart` at
/// runtime, which reads the constructor through the class's introspection
/// and passes the bound values. Spring Boot calls this constructor
/// binding.
///
/// ```dart
/// // Input:
/// @ConfigurationProperties('db')
/// class DbProperties {
///   const DbProperties(this.url, {this.maxSize = 10});
///   final String url;
///   final int maxSize;
/// }
/// // Output:
/// create: (r) => ConstructorBound.from<DbProperties>(r, r'dbProperties'),
/// ```
class ConfigurationPropertiesCreation extends Creation {
  /// Creates the constructor-bound creation; it needs no data, since the
  /// runtime reads the constructor from the introspection.
  ConfigurationPropertiesCreation();

  @override
  List<Argument> get arguments => const [];
}

/// A bean created by calling a `@Bean` method of another bean (its
/// owner), or a static `@Bean` method.
///
/// An instance method is called on the owning bean, looked up by its name.
/// For a full-mode `@Configuration` owner the call goes through
/// `_$method(r)` of the generated subclass (see [enhanced]). A static
/// method is called on its class, and no owner instance is created.
///
/// ```dart
/// // Input:
/// @Configuration(proxyBeanMethods: false)
/// class Config {
///   @Bean()
///   Clock clock() => SystemClock();
///
///   @Bean()
///   static Shut shut() => Shut();
/// }
/// // Output:
/// create: (r) => r.dependency<Config>(qualifier: r'config').clock(),
/// create: (r) => Config.shut(),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ConfigurationClassPostProcessor registers each @Bean method as a
/// // factory method; SimpleInstantiationStrategy invokes it reflectively
/// // (on a CGLIB-enhanced @Configuration instance):
/// @Configuration
/// class Config {
///   @Bean Clock clock() { return new SystemClock(); }
///   @Bean static Shut shut() { return new Shut(); }
/// }
/// ```
class BeanMethodCreation extends Creation {
  /// Creates a `@Bean` method call.
  BeanMethodCreation({
    required this.ownerType,
    required this.ownerName,
    required this.methodName,
    required this.isStatic,
    required this.arguments,
    this.enhanced,
    this.declaredType,
  });

  /// The type of the owning bean, or the declaring class of a static
  /// method.
  final InterfaceType ownerType;

  /// For an instance method of a full-mode `@Configuration` class: its
  /// override in the generated subclass. The container then calls
  /// `_$method(r)`, which runs the original method.
  final EnhancedBeanMethod? enhanced;

  /// The method's declared return type when the bean type (inferred from
  /// the method body) is more specific; the call is cast to the bean type.
  final InterfaceType? declaredType;

  /// The bean name of the owner, used as qualifier to look it up.
  final String ownerName;

  /// The name of the `@Bean` method.
  final String methodName;

  /// Whether the method is static: it is called on the class, and no
  /// owner instance is needed.
  final bool isStatic;

  @override
  final List<Argument> arguments;
}

/// The generated subclass of a full-mode `@Configuration` class, whose
/// `@Bean` methods return the container's bean.
///
/// Without it, a `@Bean` method that calls another one (`calculator()`)
/// would create a second object instead of using the bean. The container
/// creates this subclass instead of the class, so such a call gets the
/// singleton (for a prototype, a new instance created by the container).
/// `@Configuration(proxyBeanMethods: false)` turns it off. Spring does the
/// same with a CGLIB subclass.
///
/// ```dart
/// // Input:
/// @Configuration()
/// class AppConfig {
///   @Bean()
///   Calculator calculator() => Calculator();
///
///   @Bean()
///   Pricing pricing() => Pricing(calculator()); // the singleton
/// }
///
/// // Output:
/// final class _$AppConfigConfiguration extends AppConfig {
///   _$AppConfigConfiguration(this._$beanFactory) : super();
///   final BeanFactory _$beanFactory;
///
///   @override
///   Calculator calculator() =>
///       _$beanFactory.getBeanByName(r'calculator') as Calculator;
///
///   Calculator _$calculator(DependencyResolver r) => super.calculator();
///   // ...
/// }
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ConfigurationClassEnhancer subclasses AppConfig with CGLIB at
/// // startup; its BeanMethodInterceptor calls beanFactory.getBean(...)
/// // unless the container itself is invoking the factory method.
/// ```
class ConfigurationClassModel {
  /// Creates the model; [beanMethods] are added afterwards.
  ConfigurationClassModel({
    required this.className,
    required this.type,
    required this.constructorName,
    required this.constructorParameters,
    required this.isBase,
  });

  /// The name of the generated subclass, e.g. `_$AppConfigConfiguration`,
  /// unique in the module.
  final String className;

  /// The configuration class it extends.
  final InterfaceType type;

  /// The super constructor the subclass calls; `null` for the unnamed
  /// one.
  final String? constructorName;

  /// Parameters of the super constructor, forwarded as super parameters
  /// (they keep their types and default values).
  final List<ProxyParameter> constructorParameters;

  /// Whether the configuration class is `base` (the subclass must then be
  /// `base`, `final` or `sealed`; it is always emitted `final`).
  final bool isBase;

  /// The overridden `@Bean` methods; static ones are not overridden.
  final List<EnhancedBeanMethod> beanMethods = [];
}

/// The generated subclass of a bean class with `@Lookup` methods, which
/// overrides each of them to return a bean of the container per call.
///
/// A singleton that needs a fresh prototype for every use (a command, a
/// request object) cannot get it injected once. A `@Lookup` method asks
/// the container each time instead. The container creates this subclass
/// in place of the class. Spring calls this lookup method injection and
/// does it with a CGLIB subclass.
///
/// ```dart
/// // Input:
/// @Component()
/// abstract class CommandManager {
///   @Lookup()
///   Command createCommand();
/// }
///
/// // Output:
/// class _$CommandManagerLookup extends CommandManager {
///   _$CommandManagerLookup(this._$beanFactory) : super();
///   final BeanFactory _$beanFactory;
///
///   @override
///   Command createCommand() => this._$beanFactory.getBean<Command>();
/// }
/// // ...and in the bean definition:
/// create: (r) => _$CommandManagerLookup(r),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // CglibSubclassingInstantiationStrategy subclasses the bean class; its
/// // LookupOverrideMethodInterceptor calls beanFactory.getBean(...).
/// ```
class LookupClassModel {
  /// Creates the model of the subclass [className] of [type].
  LookupClassModel({
    required this.className,
    required this.type,
    required this.constructorName,
    required this.constructorParameters,
    required this.isBase,
    required this.methods,
  });

  /// The name of the generated subclass, e.g. `_$CommandManagerLookup`.
  final String className;

  /// The bean class it extends.
  final InterfaceType type;

  /// The super constructor the subclass calls; `null` for the unnamed
  /// one.
  final String? constructorName;

  /// Parameters of the super constructor, forwarded as super parameters.
  final List<ProxyParameter> constructorParameters;

  /// Whether the bean class is `base` (the subclass is then emitted
  /// `final`; a subclass proxy in the same library may still extend it).
  final bool isBase;

  /// The overridden `@Lookup` methods, inherited ones included.
  final List<LookupMethod> methods;
}

/// One `@Lookup` method that a [LookupClassModel] overrides.
class LookupMethod {
  /// Creates the model.
  LookupMethod({
    required this.name,
    required this.beanName,
    required this.returnType,
    this.isGetter = false,
  });

  /// The method name.
  final String name;

  /// The name of the bean returned (`@Lookup('name')`); `null` looks the
  /// bean up by [returnType].
  final String? beanName;

  /// The declared return type. When it is nullable, the method returns
  /// `null` if no bean matches instead of throwing.
  final DartType returnType;

  /// Whether it is a getter (an abstract getter or an `abstract final`
  /// field), overridden as a getter.
  final bool isGetter;
}

/// One `@Bean` method that the subclass of a [ConfigurationClassModel]
/// overrides: the override returns the container's bean, and
/// `_$<method>(r)` keeps the original body for the container to call.
class EnhancedBeanMethod {
  /// Creates the model.
  EnhancedBeanMethod({
    required this.className,
    required this.methodName,
    required this.beanName,
    required this.returnType,
    required this.parameters,
    required this.defaults,
    required this.arguments,
    required this.isFactoryBean,
    required this.isSingleton,
  });

  /// The name of the generated subclass that overrides the method.
  final String className;

  /// The method name.
  final String methodName;

  /// The name of the bean the override returns.
  final String beanName;

  /// The declared return type (nullable for a method that may return
  /// `null`, a function or record type for such beans).
  final DartType returnType;

  /// The method's parameters, repeated by the override.
  final List<ProxyParameter> parameters;

  /// The default value of each optional parameter (by name), re-created as
  /// a constant in the override.
  final Map<String, DartObject> defaults;

  /// How the container resolves each parameter (same order as
  /// [parameters]).
  final List<Argument> arguments;

  /// Whether the bean is a `FactoryBean`: an inter-bean call then gets the
  /// factory itself (`&name`), not its product.
  final bool isFactoryBean;

  /// Whether the bean is a singleton. Like Spring, a singleton ignores the
  /// arguments of an inter-bean call when one of them is `null`, while a
  /// prototype is created with them.
  final bool isSingleton;
}

/// A field or setter the container assigns after it constructs the bean:
/// `bean.name = value` in the generated `inject` closure.
///
/// The scanner records one for every `@Autowired`, `@Value` or `@Resource`
/// field and setter, inherited ones included.
///
/// ```dart
/// // Input:
/// @Component()
/// class Child {
///   @Value(r'${name}')
///   late final String name;
///
///   @Autowired()
///   set dep(Dep? value) => _dep = value;
/// }
/// // Output:
/// inject: (bean, r) {
///   bean.name = r.value<String>(r'${name}');
///   bean.dep = r.optionalDependency<Dep>(name: r'dep');
/// },
/// ```
///
/// Spring (Java):
///
/// ```java
/// // AutowiredAnnotationBeanPostProcessor finds @Autowired/@Value fields
/// // and setters by reflection and sets them in
/// // postProcessProperties(...):
/// field.setAccessible(true);
/// field.set(bean, beanFactory.resolveDependency(descriptor, beanName));
/// ```
class PropertyInjection {
  /// Creates a property injection for the field or setter [name].
  PropertyInjection(this.name, this.point, {this.rank = 0});

  /// The field or setter name.
  final String name;

  /// What to assign.
  final InjectionPoint point;

  /// The position in the injection order; lower runs first (see
  /// [injectionRank]).
  final int rank;
}

/// The position in the injection order of a member declared by the class
/// at [depth] in the hierarchy (0 for the topmost superclass); lower runs
/// first.
///
/// The order matters when a setter or `@Autowired` method uses another
/// injected member. Superclass members come first, and per class fields
/// ([field]) come before setters and `@Autowired` methods, as in Spring's
/// `buildAutowiringMetadata`.
int injectionRank(int depth, {required bool field}) =>
    depth * 2 + (field ? 0 : 1);

/// [items] sorted by [rank], keeping their order within a rank.
///
/// This is a stable sort, which `List.sort` does not promise; the emitter
/// uses it to order injections by [injectionRank].
List<T> sortedByRank<T>(Iterable<T> items, int Function(T item) rank) => [
  for (final (_, item)
      in items.indexed.toList()..sort((a, b) {
        final byRank = rank(a.$2) - rank(b.$2);
        return byRank != 0 ? byRank : a.$1 - b.$1;
      }))
    item,
];

/// An `@Autowired` method the container calls after it constructs the bean
/// and sets its fields: `bean.name(args)` in the generated `inject`
/// closure, with every argument injected.
///
/// ```dart
/// // Input:
/// @Autowired()
/// void wire(Dep dep, {@Value(r'${x:1}') int x = 0}) {}
/// // Output (inside the inject closure):
/// bean.wire(
///   r.dependency<Dep>(name: r'dep'),
///   x: r.value<int>(r'${x:1}'),
/// );
/// ```
///
/// Spring (Java):
///
/// ```java
/// // AutowiredAnnotationBeanPostProcessor invokes @Autowired methods
/// // reflectively after field injection:
/// method.invoke(bean, resolvedArguments);
/// ```
class MethodInjection {
  /// Creates a method injection for the method [name].
  MethodInjection(this.name, this.arguments, {this.rank = 0});

  /// The `@Autowired` method name.
  final String name;

  /// What to inject for each parameter, in order.
  final List<Argument> arguments;

  /// The position in the injection order; lower runs first (see
  /// [injectionRank]).
  final int rank;
}

/// A condition on a bean, written into its `BeanDefinition.conditions`.
///
/// Conditions decide when the context refreshes whether a bean is
/// registered: `@Profile`, `@Conditional`, or a const annotation that
/// implements `Condition` itself. Each subclass is one way to write the
/// condition as code.
///
/// ```dart
/// // Input:
/// @Profile(['cloud'])
/// @Conditional([OnLinux])
/// @OnFeature('audit') // a const annotation implementing Condition
/// @Component()
/// class Audit {}
/// // Output:
/// conditions: [
///   const ProfileCondition([r'cloud']),
///   OnLinux(),
///   const OnFeature(r'audit'),
/// ],
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ConditionEvaluator instantiates the Condition classes reflectively
/// // and calls matches(context, metadata) while parsing configuration:
/// @Profile("cloud")
/// @Conditional(OnLinux.class)
/// @Component
/// class Audit {}
/// ```
sealed class ConditionModel {}

/// A `@Profile([...])` condition: the bean is registered only when one of
/// the profile expressions matches the active profiles.
///
/// ```dart
/// // Input:  @Profile(['cloud', '!test'])
/// // Output: const ProfileCondition([r'cloud', r'!test'])
/// ```
///
/// Spring (Java):
///
/// ```java
/// @Profile({"cloud", "!test"}) // evaluated by ProfileCondition
/// ```
class ProfileConditionModel extends ConditionModel {
  /// Creates a profile condition.
  ProfileConditionModel(this.profiles);

  /// The profile expressions (`cloud`, `!test`); the bean is registered if
  /// any of them matches.
  final List<String> profiles;
}

/// A `@Conditional([Type])` condition: the generated code creates the
/// `Condition` class with its no-argument constructor.
///
/// ```dart
/// // Input:  @Conditional([OnLinux])
/// // Output: OnLinux()
/// ```
///
/// Spring (Java):
///
/// ```java
/// @Conditional(OnLinux.class) // BeanUtils.instantiateClass(OnLinux.class)
/// ```
class TypeConditionModel extends ConditionModel {
  /// Creates a condition instantiated from [type].
  TypeConditionModel(this.type);

  /// A class implementing `Condition` with a no-argument constructor.
  final InterfaceType type;
}

/// The conditions of a configuration class, evaluated once for the class,
/// its `@Bean` methods and its `@PropertySource` annotations.
///
/// Without the group, every `@Bean` method would evaluate the class's
/// conditions again, and they could disagree (a condition that looks at
/// beans registered so far). The runtime caches the result per [key].
///
/// ```dart
/// // Output: ConditionGroup(r'package:a/b.dart#Config', [ ... ])
/// ```
class GroupConditionModel extends ConditionModel {
  /// Groups [conditions] under [key].
  GroupConditionModel(this.key, this.conditions);

  /// The configuration class, as `library#Class`; the runtime caches the
  /// group's result under it.
  final String key;

  /// The class's conditions.
  final List<ConditionModel> conditions;
}

/// A condition written as a const annotation that implements `Condition`
/// itself; the generated code re-creates the annotation as a constant.
///
/// This lets a condition take arguments (`@OnMode(Mode.on)`) without a
/// separate `Condition` class.
///
/// ```dart
/// // Input:
/// class OnMode implements Condition {
///   const OnMode(this.mode);
///   final Mode mode;
///   @override
///   bool matches(ConditionContext context) => true;
/// }
/// @OnMode(Mode.on)
/// @Component()
/// class Feature {}
/// // Output:
/// conditions: [const OnMode(Mode.on)],
/// ```
///
/// Spring (Java):
///
/// ```java
/// // Spring needs a meta-annotation plus a separate Condition class that
/// // reads the attributes from AnnotatedTypeMetadata at runtime:
/// @Conditional(OnModeCondition.class)
/// @interface OnMode { Mode value(); }
/// ```
class AnnotationConditionModel extends ConditionModel {
  /// Creates a condition re-created from the constant [value].
  AnnotationConditionModel(this.value);

  /// The evaluated annotation instance.
  final DartObject value;
}

/// A bare `@ConditionalOnMissingBean()` or `@ConditionalOnBean()` of a
/// `@Bean` method whose bean is registered under the type of the value
/// it returns: written with the method's declared return type
/// (`ConditionalOnMissingBean.where(types: [Clock])`), the type Spring
/// Boot deduces, so a user's `Clock` makes it back off.
class DeclaredTypeConditionModel extends ConditionModel {
  /// The condition [value] with [declaredType] for the deduced type.
  DeclaredTypeConditionModel(this.value, this.declaredType);

  /// The annotation as written.
  final DartObject value;

  /// The `@Bean` method's declared return type.
  final InterfaceType declaredType;
}

/// A method of a bean that handles application events: an
/// `@EventListener` method, or `onApplicationEvent` of an
/// `ApplicationListener` bean.
///
/// The emitter writes it as an `EventListenerMethod` in the bean's
/// `eventListeners`, so the context can call the method without
/// reflection.
///
/// ```dart
/// // Input:
/// @Component()
/// class Shipping {
///   @EventListener()
///   OrderShipped onPlaced(OrderPlaced order) => OrderShipped(order);
/// }
/// // Output:
/// eventListeners: [
///   EventListenerMethod.of<Shipping, OrderPlaced>(
///     r'Shipping.onPlaced',
///     (bean, event) => bean.onPlaced(event),
///     methodName: r'onPlaced',
///   ),
/// ],
/// ```
///
/// Spring (Java):
///
/// ```java
/// // EventListenerMethodProcessor finds @EventListener methods by
/// // reflection after singleton instantiation and wraps each one in an
/// // ApplicationListenerMethodAdapter:
/// @EventListener
/// OrderShipped onPlaced(OrderPlaced order) { return new OrderShipped(); }
/// ```
class ListenerModel {
  /// Creates a listener model.
  ListenerModel({
    required this.id,
    required this.methodName,
    required this.eventTypes,
    required this.parameterType,
    required this.returnsValue,
    this.returnsFuture = false,
    this.resultType,
    this.order,
    this.condition,
    this.async = false,
    this.asyncExecutor,
  });

  /// The listener id: `@EventListener(id: ...)`, else `Class.method`.
  final String id;

  /// The method that handles the event.
  final String methodName;

  /// The event (or payload) types the method accepts: the
  /// `@EventListener(classes: ...)` list, else the parameter type.
  final List<InterfaceType> eventTypes;

  /// The method's parameter type; `null` for a method without parameters.
  final InterfaceType? parameterType;

  /// Whether the method's result is published as a new event.
  final bool returnsValue;

  /// Whether the method returns a `Future` (or `FutureOr`): the generated
  /// handler hands it back, so that the context tracks the work after the
  /// method's first `await`, sends its failure to the error handler and
  /// publishes a non-null value it completes with.
  final bool returnsFuture;

  /// The declared type of the published result (the element type of an
  /// `Iterable`), emitted as `resultType: EventResultType<R>()` so results
  /// reach `PayloadApplicationEvent<R>` listeners; `null` when unknown.
  final InterfaceType? resultType;

  /// The `@Order` value of the method (of the class for an
  /// `ApplicationListener`); `null` when unordered.
  final int? order;

  /// The `@EventListener(condition: ...)` filter: a top-level or static
  /// `bool Function(E)` that decides per event whether the method runs.
  final ExecutableElement? condition;

  /// Whether the method carries `@Async`, so it runs on an executor
  /// instead of the publisher's call (emitted as `async: Async(...)`).
  final bool async;

  /// The executor bean name of `@Async('name')`; `null` for the default
  /// executor.
  final String? asyncExecutor;
}

/// A `BeanRegistrar`, `ImportSelector` or `ImportBeanDefinitionRegistrar`
/// class named in an `@Import`.
///
/// Such a class registers beans with code instead of annotations, so it is
/// not scanned. The module lists it in `registrars`, and the runtime
/// creates it and lets it register its beans, only when the importing
/// class's conditions match.
///
/// ```dart
/// // Input:
/// @Configuration()
/// @Import([MessagingRegistrar])
/// @Profile(['cloud'])
/// class AppConfig {}
/// // Output (BeanModule argument):
/// registrars: [
///   ImportDeclaration(
///     MessagingRegistrar.new,
///     conditions: [ConditionGroup(..., [const ProfileCondition(['cloud'])])],
///     importer: 'package:app/app.dart#AppConfig',
///   ),
/// ],
/// ```
///
/// Spring (Java):
/// ```java
/// // ConfigurationClassParser.processImports instantiates it reflectively:
/// @Configuration
/// @Import(MessagingRegistrar.class)
/// @Profile("cloud")
/// class AppConfig {}
/// ```
class RegistrarModel {
  /// Creates a registrar model.
  RegistrarModel(
    this.type,
    this.element, {
    required this.importer,
    this.conditions = const [],
  });

  /// The registrar or selector class; it needs a no-argument constructor.
  final InterfaceType type;

  /// The importing class, from which the types in [conditions] are
  /// imported and errors are reported.
  final Element element;

  /// The conditions of the importing class; the registrar runs only when
  /// they match.
  final List<ConditionModel> conditions;

  /// The importing class, as `library#Class`; it places the import among
  /// the module's classes at runtime.
  final String importer;
}

/// Where the generated code takes the value of one parameter of an advice
/// method from: the join point, the returned value or thrown error, or a
/// value the pointcut binds.
///
/// Spring binds these parameters by reflection when the advice runs;
/// here the scanner works them out once, and the emitter writes the call.
///
/// ```dart
/// // Input:
/// @AfterReturning('all() && @annotation(timed)', returning: 'result')
/// void returned(JoinPoint jp, Timed timed, String result) {}
/// // Output:
/// invoke: (aspect, joinPoint, value, bindings) => aspect.returned(
///     joinPoint, (bindings[r'timed'] as Timed), (value as String)),
/// bindings: {r'timed': AdviceBinding(r'Timed', (value) => value is Timed)},
/// ```
///
/// Spring (Java):
///
/// ```java
/// // AbstractAspectJAdvice binds JoinPoint/ProceedingJoinPoint, the
/// // returning/throwing argument and the pointcut's formals by
/// // reflection on the advice method:
/// @AfterReturning(pointcut = "all() && @annotation(timed)",
///     returning = "result")
/// void returned(JoinPoint jp, Timed timed, String result) {}
/// ```
sealed class AdviceParameter {
  const AdviceParameter();
}

/// A parameter that receives the join point: a `JoinPoint`, or a
/// `ProceedingJoinPoint` (only in `@Around` advice) when [proceeding].
final class JoinPointParameter extends AdviceParameter {
  /// Creates the parameter.
  const JoinPointParameter({required this.proceeding});

  /// Whether the parameter is a `ProceedingJoinPoint`, which the generated
  /// call casts the join point to.
  final bool proceeding;
}

/// A parameter that receives the returned value (`@AfterReturning`) or
/// the thrown error (`@AfterThrowing`).
final class ValueParameter extends AdviceParameter {
  /// Creates the parameter of type [type].
  const ValueParameter(this.type);

  /// The declared parameter type; the advice only runs for values of this
  /// type.
  final DartType type;
}

/// A parameter the pointcut binds (`@annotation(timed)`, `args(id, ..)`,
/// `this(proxy)`, `target(bean)`): the generated advice takes it from the
/// bindings map by [name].
final class BoundParameter extends AdviceParameter {
  /// Creates the parameter [name] of type [type].
  const BoundParameter(this.name, this.type);

  /// The parameter name, as written in the pointcut.
  final String name;

  /// The declared parameter type; the pointcut only matches when the bound
  /// value has it.
  final DartType type;
}

/// One advice method of an `@Aspect` class (`@Before`, `@Around`...): its
/// kind, its pointcut and how to call it.
///
/// The emitter writes it as an `AspectAdvice` whose `invoke` closure calls
/// the method directly, since the runtime cannot find or call it by
/// reflection.
///
/// ```dart
/// // Input:
/// @Around('@annotation(Timed)')
/// Object? time(ProceedingJoinPoint pjp) => pjp.proceed();
/// // Output:
/// AspectAdvice<TimingAspect>(
///   kind: AdviceKind.around,
///   pointcut: r'@annotation(Timed)',
///   methodName: r'time',
///   invoke: (aspect, joinPoint, value) =>
///       aspect.time((joinPoint as ProceedingJoinPoint)),
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ReflectiveAspectJAdvisorFactory turns each advice method into an
/// // InstantiationModelAwarePointcutAdvisorImpl at runtime:
/// @Around("@annotation(Timed)")
/// Object time(ProceedingJoinPoint pjp) throws Throwable {
///   return pjp.proceed();
/// }
/// ```
class AdviceModel {
  /// Creates an advice model.
  AdviceModel({
    required this.kind,
    required this.pointcut,
    required this.methodName,
    required this.parameters,
    this.valueType,
  });

  /// The advice kind: `around`, `before`, `after`, `afterReturning` or
  /// `afterThrowing`.
  final String kind;

  /// The pointcut expression, or a reference to a named `@Pointcut`.
  final String pointcut;

  /// The advice method name.
  final String methodName;

  /// How each positional parameter of the advice method is filled.
  final List<AdviceParameter> parameters;

  /// The type of the value parameter (return value or error), if there is
  /// one.
  final DartType? valueType;

  /// The parameters the pointcut binds, in parameter order.
  List<BoundParameter> get bindings => [
    for (final parameter in parameters)
      if (parameter is BoundParameter) parameter,
  ];
}

/// What the generator knows about an `@Aspect` class: its advice methods,
/// its named pointcuts and its introductions.
///
/// It is written as the bean's `AspectMetadata`, from which the runtime
/// builds the advisors. The build also uses it to check every pointcut
/// and to decide which beans no pointcut can match.
///
/// ```dart
/// // Input:
/// @Aspect()
/// @Component()
/// class Audit {
///   @Pointcut('execution(* Calculator.*(..))')
///   void calculator() {}
///
///   @Before('calculator()')
///   void before(JoinPoint jp) {}
/// }
/// // Output:
/// aspect: AspectMetadata<Audit>(
///   advice: [
///     AspectAdvice<Audit>(
///       kind: AdviceKind.before,
///       pointcut: r'calculator()',
///       methodName: r'before',
///       invoke: (aspect, joinPoint, value) => aspect.before(joinPoint),
///     ),
///   ],
///   pointcuts: {r'calculator': r'execution(* Calculator.*(..))'},
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // BeanFactoryAspectJAdvisorsBuilder finds @Aspect beans at runtime and
/// // builds advisors from their annotated methods:
/// @Aspect
/// @Component
/// class Audit {
///   @Pointcut("execution(* Calculator.*(..))") void calculator() {}
///   @Before("calculator()") void before(JoinPoint jp) {}
/// }
/// ```
class AspectModel {
  /// Creates an aspect model.
  AspectModel(
    this.advice,
    this.pointcuts, {
    this.perClause,
    this.typeTests = const {},
    this.argumentAnnotations = const {},
    this.introductions = const [],
  });

  /// The advice methods, in declaration order.
  final List<AdviceModel> advice;

  /// The named pointcuts: `@Pointcut` method name to expression.
  final Map<String, String> pointcuts;

  /// The `perthis(...)` or `pertarget(...)` clause of `@Aspect('...')`,
  /// which creates one aspect instance per advised object; `null` for a
  /// singleton aspect.
  final String? perClause;

  /// Types named in `args(...)` of the aspect's expressions, by the name
  /// written there: the runtime tests the argument against them (AspectJ
  /// matches `args` by the runtime type of the argument).
  final Map<String, InterfaceType> typeTests;

  /// Annotation names in `@args(...)` of the aspect's expressions; the
  /// emitter writes, for each, which scanned classes carry it.
  final Set<String> argumentAnnotations;

  /// The `@DeclareParents` fields of the aspect.
  final List<IntroductionModel> introductions;
}

/// What an advisor bean's pointcut matches, as the build reads it from the
/// `@Bean` method's body: an AspectJ-style [expression]
/// (`ExpressionPointcut('within(*Controller)')`), or the [annotations] of
/// an annotation-driven pointcut (`library#Name`).
class AdvisorPointcut {
  /// A pointcut of [expression] or of [annotations].
  AdvisorPointcut({this.expression, this.annotations = const {}});

  /// The pointcut expression, matched like an aspect's.
  final String? expression;

  /// The annotations it matches.
  final Set<String> annotations;
}

/// What the build knows about the advice of an application's other
/// modules, so it can tell which beans no pointcut can match and skip
/// their proxy classes.
///
/// A bean of one module may be advised by an aspect of another. The
/// `@SpringBootApplication` output knows every module of the application
/// at build time: its scan, the nested `@ComponentScan` modules it imports
/// and the auto-configurations. A `@ComponentScan` module does not, since
/// any other module may import it, so it is never pruned.
///
/// ```dart
/// // The aspects of a nested module, then the application's emitter.
/// final foreign = ForeignAdvice()
///   ..aspects.add(('AuditAspect', auditAspectModel));
/// ModuleEmitter(output, foreignAdvice: foreign).emit(...);
/// ```
///
/// Spring (Java):
/// ```java
/// // No equivalent: Spring creates proxies at runtime, once every advisor
/// // of the context is known.
/// ```
class ForeignAdvice {
  /// The aspects of the other modules, with the aspect class name.
  final aspects = <(String, AspectModel)>[];

  /// Whether another module declares an advisor bean whose pointcut the
  /// build cannot read, which may match anything, or may register advice
  /// in code (a registrar imported with `@Import`, a `BeanFactoryPostProcessor`
  /// bean); nothing is pruned then.
  bool advisors = false;

  /// The `source` values of the aspect and advisor beans of the other modules,
  /// and `package:<name>` for each auto-configuration package whose advice
  /// the build read: the pruned proxies list them
  /// (`AopProxyFactory.knownAdvisors`), and the context fails at startup
  /// when another aspect or advisor is registered.
  final knownSources = <String>{};

  /// Whether another module may declare advice the build cannot read (an
  /// auto-configuration with aspects); nothing is pruned then.
  bool unknown = false;

  /// The annotations the annotation-driven advisors of the starters match
  /// (`package:x/y.dart#Transactional`), as their pointcuts (or advisor
  /// classes) declare them in a `static const annotationTypes` list: a
  /// bean keeps its proxy only when it carries one of them.
  final advisedAnnotations = <String>{};

  /// The pointcut expressions of the advisor beans of the other modules
  /// whose `@Bean` methods the build could read; matched like aspects.
  final expressions = <String>[];

  /// Whether an annotation-driven advisor does not declare its
  /// annotations: then any annotation from outside `spring_core_dart` and
  /// the SDK keeps a bean's proxy, as it may be one it matches.
  bool undeclaredAnnotations = false;
}

/// A `@DeclareParents` field of an aspect: it adds an interface to beans
/// that do not implement it.
///
/// The proxies of the beans whose class matches [typePattern] also
/// implement [interfaceType], and forward its members to one [defaultImpl]
/// instance per proxy. Code can then cast such a bean to the interface.
/// Spring does the same with a `DeclareParentsAdvisor`.
///
/// ```dart
/// // Input:
/// @DeclareParents('Orders+', defaultImpl: DefaultUsageTracked)
/// static UsageTracked? mixin;
/// // Output, in the proxy of Orders:
/// class _$OrdersProxy implements Orders, UsageTracked, Advised {
///   @override
///   int get useCount =>
///       (this._invoker.introduction(0) as UsageTracked).useCount;
/// }
/// ```
///
/// Spring (Java):
///
/// ```java
/// @DeclareParents(value = "com.x.Orders+",
///     defaultImpl = DefaultUsageTracked.class)
/// public static UsageTracked mixin;
/// ```
class IntroductionModel {
  /// Creates the model.
  IntroductionModel({
    required this.aspectType,
    required this.typePattern,
    required this.interfaceType,
    required this.defaultImpl,
    required this.members,
  });

  /// The name of the declaring aspect class.
  final String aspectType;

  /// The `@DeclareParents` type pattern: a simple name with `*` wildcards,
  /// and `+` for subtypes too (`Orders+`, `*Service`).
  final String typePattern;

  /// The introduced interface.
  final InterfaceType interfaceType;

  /// The class created per proxy (`defaultImpl:`).
  final InterfaceType defaultImpl;

  /// The members of [interfaceType] the proxy forwards.
  final List<ProxyMember> members;
}

/// The name generated code gives the parameter at [index] of
/// [parameters] when it repeats a signature (proxies, overrides).
///
/// That is the parameter's own name, or for a wildcard (`_`, which cannot
/// be read) or an unnamed one a fresh `p<index>` that no other parameter
/// uses.
String forwardedParameterName(
  List<FormalParameterElement> parameters,
  int index,
) {
  final name = parameters[index].name;
  if (name != null && name.isNotEmpty && name != '_') {
    return name;
  }
  final taken = {for (final parameter in parameters) parameter.name};
  var underscores = 0;
  String candidate() => 'p$index${'_' * underscores}';
  while (taken.contains(candidate())) {
    underscores++;
  }
  return candidate();
}

/// A parameter of a method or constructor that a generated class repeats:
/// a proxy method, an overriding `@Bean` or `@Lookup` method, or a
/// forwarding constructor.
///
/// The repeated signature must match the original, so it keeps the name,
/// type, kind and default value.
///
/// ```dart
/// // Input:
/// String plain(int a, [int b = 2, String? c]);
/// // Output (proxy method keeps the signature and literal defaults):
/// String plain(int a, [int b = 2, String? c]) => ...;
/// ```
///
/// Spring (Java):
///
/// ```java
/// // JDK/CGLIB proxies get parameters from java.lang.reflect.Method;
/// // Java has no default values, so nothing needs to be copied.
/// ```
class ProxyParameter {
  /// Creates a parameter; give [defaultValueCode] or [defaultValue] for an
  /// optional parameter with a default.
  ProxyParameter({
    required this.name,
    required this.type,
    required this.isNamed,
    required this.isRequired,
    this.defaultValueCode,
    this.defaultValue,
    this.annotations = const [],
  });

  /// The parameter name, as generated code writes it (see
  /// [forwardedParameterName]).
  final String name;

  /// The declared parameter type.
  final DartType type;

  /// The user annotations of the parameter, from the implementation and
  /// the interface. Method validation reads its constraints from them.
  final List<DartObject> annotations;

  /// Whether the parameter is named.
  final bool isNamed;

  /// Whether the parameter is required: a required positional one, or a
  /// `required` named one.
  final bool isRequired;

  /// The source of the default value when it is a simple literal, copied
  /// as written.
  final String? defaultValueCode;

  /// The default value when it is another constant (re-created as code);
  /// `null` when [defaultValueCode] is set or there is no default.
  final DartObject? defaultValue;
}

/// Whether a proxied member is a method, a getter or a setter.
///
/// Dart proxies forward getters and setters too, so pointcuts can tell
/// them apart and the generated code calls them the right way.
///
/// ```dart
/// // Output: getters and setters carry a kind in their signature
/// MethodSignature(name: r'count', kind: MemberKind.getter, ...)
/// ```
///
/// Spring (Java):
///
/// ```java
/// // Java proxies only intercept methods; a getter is a getX() method.
/// ```
enum ProxyMemberKind {
  /// A regular instance method.
  method,

  /// A getter (including the implicit getter of a field).
  getter,

  /// A setter (including the implicit setter of a non-final field).
  setter,
}

/// A method, getter or setter that a generated proxy overrides, so advice
/// can run around it, with everything a pointcut may test about it.
///
/// Its position in [ProxyModel.members] is the index passed to
/// `ProxyInvoker.invoke`, which links the call to its `MethodSignature`.
///
/// ```dart
/// // Input:
/// abstract interface class Calculator { int add(int a, int b); }
/// @Service()
/// class SimpleCalculator implements Calculator { ... }
/// // Output (in _$SimpleCalculatorProxy):
/// @override
/// int add(int a, int b) => (_invoker.invoke(this, _target, 0, [a, b],
///     (args) => _target.add((args[0] as int), (args[1] as int))) as int);
/// ```
///
/// Spring (Java):
///
/// ```java
/// // A JDK proxy routes every interface method through one
/// // InvocationHandler (JdkDynamicAopProxy) with the reflected Method:
/// Object invoke(Object proxy, Method method, Object[] args) { ... }
/// ```
class ProxyMember {
  /// Creates a proxy member.
  ProxyMember({
    required this.kind,
    required this.name,
    required this.declaringType,
    required this.returnType,
    required this.typeParameters,
    required this.parameters,
    required this.annotations,
    this.declaringTypes = const [],
    List<DartObject>? mergedAnnotations,
  }) : mergedAnnotations = mergedAnnotations ?? annotations;

  /// For an inherited member: the class whose body runs for it, then that
  /// class's supertypes. Empty when the target class declares the member.
  /// `within` and `@within` match the type that declares the code, as in
  /// AspectJ.
  List<String> implementingTypes = const [];

  /// The annotations of `implementingTypes.first`, for `@within`.
  List<DartObject> implementingTypeAnnotations = const [];

  /// Annotations of each superclass and mixin (those that have some) of
  /// the class whose body runs for the member (the target class when it is
  /// not inherited), nearest first: `MethodSignature.superclassAnnotations`,
  /// for find semantics on classes (`@CacheConfig`, class-level
  /// `@Cacheable`).
  List<List<DartObject>> superclassAnnotations = const [];

  /// Whether the member is `@protected` (from `package:meta`), for
  /// `execution(protected ...)`.
  bool isProtected = false;

  /// Whether the member is a method, a getter or a setter.
  final ProxyMemberKind kind;

  /// The member name.
  final String name;

  /// The simple name of the type reported as declaring the member: the
  /// first abstract supertype that declares it, else the target class.
  final String declaringType;

  /// The simple names of every proxied type that declares the member.
  final List<String> declaringTypes;

  /// The return type for methods and getters, the value type for setters.
  final DartType returnType;

  /// The type parameters of a generic method; empty otherwise.
  final List<TypeParameterElement> typeParameters;

  /// The parameters, in declaration order.
  final List<ProxyParameter> parameters;

  /// The user annotations of the implementation and of its interface
  /// declarations, plus the constraints and `@Valid` of every declaration.
  /// `@annotation(...)` pointcuts match against them.
  final List<DartObject> annotations;

  /// The user annotations of the implementation and of every declaration
  /// it overrides or implements (superclasses, mixins, interfaces), most
  /// specific first. They become `MethodSignature.mergedAnnotations`, which
  /// annotation-driven advisors (`@Cacheable`, `@Validated`) read.
  final List<DartObject> mergedAnnotations;

  /// The SpEL expressions of the declared attributes of the annotations
  /// that apply to the member, as the scan compiled them; those that
  /// compiled become `MethodSignature.expressions`.
  List<MemberExpression> expressions = const [];
}

/// The generated AOP proxy class of one bean: a class that implements the
/// bean's types and runs the matching advice around each call before
/// forwarding it to the bean.
///
/// Dart cannot create such classes at runtime, so every bean that advice
/// may match gets one at build time. The runtime wraps the bean in it only
/// when an advisor actually matches; otherwise the bean is used as it is.
///
/// ```dart
/// // Input:
/// abstract interface class Greeter { String greet(String name); }
/// @Service()
/// class EnglishGreeter implements Greeter { ... }
/// // Output:
/// class _$EnglishGreeterProxy
///     implements EnglishGreeter, Greeter, Advised {
///   _$EnglishGreeterProxy(this._target, this._invoker);
///   final EnglishGreeter _target;
///   final ProxyInvoker _invoker;
///   // aopTarget, aopAdvisors, toString and one override per member
/// }
/// // ...and in the bean definition:
/// aopProxy: AopProxyFactory(
///   signatures: const [MethodSignature(name: r'greet', ...)],
///   create: (target, invoker) =>
///       _$EnglishGreeterProxy((target as EnglishGreeter), invoker),
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // AnnotationAwareAspectJAutoProxyCreator wraps the bean at runtime in
/// // a JDK dynamic proxy (interfaces) or a CGLIB subclass (classes):
/// var factory = new ProxyFactory(target);
/// factory.addAdvisors(advisors);
/// Greeter proxy = (Greeter) factory.getProxy();
/// ```
class ProxyModel {
  /// Creates a proxy model.
  ProxyModel({
    required this.className,
    required this.targetType,
    required this.interfaces,
    required this.members,
    required this.classAnnotations,
    required this.targetTypeNames,
    this.customToString = false,
    this.unavailableReason,
    this.subclass,
  });

  /// The name of the generated class, e.g. `_$EnglishGreeterProxy`, or
  /// `_$Config$ClockProxy` for a `@Bean` method.
  final String className;

  /// The type the proxy forwards to: the bean class, or a `@Bean` method's
  /// return type.
  final InterfaceType targetType;

  /// The types the proxy `implements`, besides `Advised`.
  final List<InterfaceType> interfaces;

  /// The forwarded members; a member's index is its id at runtime.
  final List<ProxyMember> members;

  /// The user annotations of the target class, for `@within(...)`-style
  /// matching.
  final List<DartObject> classAnnotations;

  /// The simple names of the target type and all its supertypes, for
  /// type patterns.
  final List<String> targetTypeNames;

  /// Whether the target's `toString` takes parameters, so it is forwarded
  /// like any other member instead of the generated `toString()`.
  final bool customToString;

  /// Why no proxy class is generated: the type cannot be proxied (then
  /// only the signatures are emitted, `AopProxyFactory.unavailable`, so
  /// advice that matches anyway fails the startup with this reason), or the
  /// build pruned it ([pruned]: nothing but the reason is emitted).
  String? unavailableReason;

  /// The generated subclass the bean is made as, when a member of the class
  /// carries an annotation marked `@AccessHook()` (a `@Signal` field);
  /// `null` for any other bean. This model is then the ordinary proxy
  /// around that subclass, for the advice that matches the bean.
  AccessHooks? accessHooks;

  /// Whether [unavailableReason] is the build's pruning (no pointcut it
  /// knows matches the bean), not a type that cannot be proxied: then no
  /// signatures are emitted either (`AopProxyFactory.pruned`).
  bool pruned = false;

  /// Whether the module of a library package leaves the proxy class to the
  /// application's build (`AopProxyFactory.deferred`, with the
  /// signatures): only an aspect of the application can match the bean.
  bool deferred = false;

  /// Whether the proxy implements only the target's interfaces, as the
  /// scoped proxy of `ScopedProxyMode.interfaces`: it reaches the instance
  /// through them, since the instance may be an AOP proxy of those
  /// interfaces rather than the target class (a final class).
  bool throughInterfaces = false;

  /// Whether a `@Lazy` injection point uses this proxy.
  bool lazyInjection = false;

  /// Whether this proxy is the scoped proxy of a bean with
  /// `ScopedProxyMode.targetClass`; one class serves both uses of a type.
  bool scopedTargetClass = false;

  /// The members some pointcut the build knows may match, when the build
  /// pruned the others (`null`: every member is advisable). Only these get
  /// a `MethodSignature` and run through the advice; a wrapper proxy
  /// forwards the others to the target, a subclass proxy inherits them.
  Set<ProxyMember>? advisedMembers;

  /// The methods of the target that are called by their description (the
  /// bean's annotated methods and its event listener methods) and that the
  /// proxy class has not: it implements only interfaces of the target (a
  /// `final` or `sealed` class, or `aop_proxies: interfaces`), and none of
  /// them declares the method.
  ///
  /// Such a call goes to the bean itself, so advice on one of them would
  /// never run: an advice annotation, or a pointcut the build knows, fails
  /// the build, and they become `AopProxyFactory.unproxied`, which fails the
  /// startup for the advice only the context knows. Empty for a proxy that
  /// implements the target class, a subclass proxy and a proxy that cannot
  /// be made.
  ///
  /// ```dart
  /// // final class Notes implements NotesApi, whose handler `purge`
  /// // NotesApi does not declare:
  /// aopProxy: AopProxyFactory(
  ///   signatures: const [MethodSignature.of(r'find', _$target0)],
  ///   unproxied: const [MethodSignature.of(r'purge', _$target0)],
  ///   create: (target, invoker) => _$NotesProxy((target as Notes), invoker),
  /// ),
  /// ```
  List<ProxyMember> unproxied = const [];

  /// What to change for the proxy to be the target class, for the errors
  /// about [unproxied] (`Let the proxy be the class (declare Notes without
  /// final or sealed, and build without aop_proxies: interfaces)`): it
  /// follows from what keeps the proxy to the interfaces, which is not the
  /// same for a `final` class and for what a `@Bean` method returns. Empty
  /// while [unproxied] is.
  String classProxyWay = '';

  /// The members that run through the advice, in the order of their
  /// `MethodSignature` index.
  List<ProxyMember> get advisableMembers => switch (advisedMembers) {
    null => members,
    final advised => [
      for (final member in members)
        if (advised.contains(member)) member,
    ],
  };

  /// Set when the proxy is a subclass of the target, created by the
  /// container as the bean itself, instead of a wrapper around it.
  final SubclassProxy? subclass;

  /// `@DeclareParents` introductions the proxy class implements, in the
  /// order of their runtime index.
  final introductions = <IntroductionModel>[];

  /// The classes the proxy class mixes in, from the packages' parts
  /// (`PackageGeneration.proxyMixins`): `ChangeNotifier` for a
  /// `@ChangeNotifierComponent`. A proxy with any is never pruned nor
  /// deferred: the bean the container hands out must carry them.
  final mixins = <ProxyMixin>[];

  /// The advice the build found around every member: the annotations of
  /// the class an advisor matches (`@Transactional()`), as written. The
  /// proxy class's doc comment lists them.
  List<String> classAdvice = const [];

  /// The advice the build found around each member: its annotations an
  /// advisor matches (`@PreAuthorize("hasRole('ADMIN')")`, as written),
  /// the aspects' advice and the advisors whose pointcuts match it
  /// (`@Around OrderAudit.time`). The member's doc comment in the proxy
  /// class lists them; advice registered at run time may add to them.
  final memberAdvice = <ProxyMember, List<String>>{};
}

/// The source of an annotation the scanner read (`@Cacheable('books')`),
/// as written, for the comments of the generated code: the analyzer's
/// constant value does not keep it.
final annotationSources = Expando<String>('the source of an annotation');

/// A class a package's part mixes into the proxy class of a bean, named by
/// the library the generated code imports it from.
///
/// ```dart
/// // ProxyMixin('ChangeNotifier', 'package:flutter/foundation.dart'):
/// class _$BasketProxy with ChangeNotifier, AdvisedWrapper implements Basket
/// ```
final class ProxyMixin {
  /// The mixin [name] of the library [url].
  const ProxyMixin(this.name, this.url);

  /// The mixin's name.
  final String name;

  /// The public library the generated code imports it from.
  final String url;
}

/// A bean of a library package whose module left its proxy class to the
/// application (`AopProxyFactory.deferred`), as the
/// `@SpringBootApplication` build found it in the modules of the
/// auto-configurations.
///
/// The application's module writes [proxy]'s class, only when one of the
/// application's pointcuts may match the bean, and registers its factory
/// under [source] (`BeanModule.aopProxies`).
///
/// ```dart
/// // Found in spring_boot_starter_logging's module:
/// BeanDefinition<LoggingProperties>(name: r'loggingProperties',
///     source: r'package:...#LoggingProperties',
///     aopProxy: const AopProxyFactory.deferred(signatures: [...]))
/// ```
class ForeignProxyModel {
  /// Creates the model.
  ForeignProxyModel({
    required this.source,
    required this.beanName,
    required this.proxy,
    required this.element,
    this.beanNames = const [],
    this.condition,
  });

  /// The condition of the modules the bean is only in (not in a release
  /// by `AutoConfigurationBuild`, a platform by
  /// `AutoConfigurationModule.platform`): its factory is registered under
  /// it, so the other builds compile the proxy away. `null`: always.
  final String? condition;

  /// The `source` of the bean's definition, the key of its factory.
  final String source;

  /// The bean's name, for `bean(...)` pointcuts.
  final String beanName;

  /// The bean's aliases and qualifiers, which `bean(...)` pointcuts match
  /// too.
  final List<String> beanNames;

  /// The proxy to write.
  final ProxyModel proxy;

  /// The bean's class, for imports and messages.
  final Element element;
}

/// The extra data of a subclass proxy: a generated class that extends the
/// bean class instead of wrapping it, like a CGLIB proxy in Spring.
///
/// It forwards the bean's constructor and overrides the public members to
/// run advice. The container creates the proxy class as the bean, and
/// advice is attached afterwards (`_$advise`). It is used, in
/// `aop_proxies: all` mode, for a component class that no generated class
/// can implement (private members, operators, `final` or `base`):
/// wrapping only its interfaces would hide the class itself.
///
/// ```dart
/// // Input:
/// @Service()
/// class Counter {
///   Counter(this.step, {this.name = 'n'});
///   int _n = 0;
///   int next() => _n += step;
/// }
/// // Output:
/// class _$CounterProxy extends Counter implements Advised {
///   _$CounterProxy(super.p0, {super.name});
///   ProxyInvoker? _$invoker;
///   _$CounterProxy _$advise(ProxyInvoker invoker) { ... }
///   @override int next() { ... super.next() through the advice ... }
/// }
/// // ...and in the bean definition:
/// create: (r) => _$CounterProxy(r.dependency<int>(name: r'step')),
/// aopProxy: AopProxyFactory.subclass(
///   signatures: const [MethodSignature(name: r'next', ...)],
///   advise: (bean, invoker) =>
///       bean is _$CounterProxy ? bean._$advise(invoker) : null,
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // CglibAopProxy generates a subclass of the bean class at runtime and
/// // creates the proxy from it (ObjenesisCglibAopProxy):
/// Enhancer enhancer = new Enhancer();
/// enhancer.setSuperclass(Counter.class);
/// enhancer.setCallbacks(callbacks);
/// ```
class SubclassProxy {
  /// Creates the model.
  SubclassProxy({
    required this.constructorName,
    required this.constructorParameters,
    required this.isFinal,
  });

  /// The bean constructor the subclass forwards to; `null` for the
  /// unnamed one.
  final String? constructorName;

  /// The constructor's parameters, forwarded as `super.` parameters.
  final List<ProxyParameter> constructorParameters;

  /// Whether the subclass is emitted `final`, which Dart requires when the
  /// bean class is `base`.
  final bool isFinal;
}

/// The generated subclass a bean is made as, which overrides the members
/// carrying an annotation marked `@AccessHook()` with their hooks: they go
/// straight to what follows them, with no advice.
/// The bean's proxy, when advice matches it, wraps an instance of it.
final class AccessHooks {
  /// The subclass [className] of the bean, forwarding the constructor of
  /// [subclass], over the bean's [members].
  AccessHooks({
    required this.className,
    required this.subclass,
    required this.members,
    this.advice,
  });

  /// The name of the generated class.
  final String className;

  /// The bean constructor it forwards to.
  final SubclassProxy subclass;

  /// The public members of the bean that a subclass can override.
  final List<ProxyMember> members;

  /// Where the first advice annotation of the bean is
  /// (`@Transactional on Ledger.save`); `null` when it carries none.
  final String? advice;

  /// The first member a pointcut of the build matches; `null` for none.
  String? pointcutMatch;
}

/// The value of `spring.main.cloud-platform` that names the `CloudPlatform`
/// [constant]: `aws-lambda` for `awsLambda`, as `CloudPlatform.propertyValue`
/// says.
String cloudPlatformValue(String constant) => constant.replaceAllMapped(
  RegExp('[A-Z]'),
  (match) => '-${match[0]!.toLowerCase()}',
);

/// One bean of the module: everything the emitter needs to write its
/// `BeanDefinition`.
///
/// The scanner creates one per component class and per `@Bean` method,
/// with its name, types, creation, injections, lifecycle methods,
/// conditions, listeners and proxy. Each field maps to an argument of the
/// generated `BeanDefinition`; arguments at their runtime default are left
/// out.
///
/// ```dart
/// // Input:
/// @Service()
/// @Lazy()
/// class Greeter {
///   Greeter(this.clock);
///   final Clock clock;
///
///   @PostConstruct()
///   void init() {}
/// }
/// // Output:
/// BeanDefinition<Greeter>(
///   name: r'greeter',
///   source: r'package:app/src/greeter.dart#Greeter',
///   types: const [Greeter],
///   lazy: true,
///   dependencies: const [Dependency(Clock, name: r'clock')],
///   create: (r) => Greeter(r.dependency<Clock>(name: r'clock')),
///   postConstruct: (bean) {
///     bean.init();
///   },
/// ),
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ClassPathBeanDefinitionScanner produces a ScannedGenericBeanDefinition
/// // whose attributes are later read by AbstractAutowireCapableBeanFactory:
/// @Service
/// @Lazy
/// class Greeter {
///   Greeter(Clock clock) {}
///   @PostConstruct void init() {}
/// }
/// ```
class BeanModel {
  /// Creates a bean model; the defaults match Spring's: singleton, eager,
  /// autowire candidate.
  BeanModel({
    required this.element,
    required this.source,
    required this.name,
    required this.type,
    required this.exposedTypes,
    required this.creation,
    this.factoryObjectTypes,
    this.aliases = const [],
    this.scope = 'singleton',
    this.lazy = false,
    this.primary = false,
    this.fallback = false,
    this.autowireCandidate = true,
    this.defaultCandidate = true,
    this.order,
    this.description,
    this.dependsOn = const [],
    this.qualifiers = const {},
    this.conditions = const [],
    this.requiredCloudPlatforms = const [],
    this.properties = const [],
    this.methods = const [],
    this.postConstruct = const [],
    this.preDestroy = const [],
    this.initMethod,
    this.destroyMethod,
    this.destroyMethodInferred = false,
    this.asyncLifecycleMethods = const {},
    this.listeners = const [],
    this.annotatedMethods = const [],
    this.annotations = const [],
    this.aspect,
    this.proxy,
    this.advisorPointcut,
    this.scopedProxy,
    this.valueType,
    this.nullable = false,
  });

  /// The declaring class or `@Bean` method, for error messages and
  /// imports.
  final Element element;

  /// Where the bean is declared, as `package:x/y.dart#Class` or
  /// `...#Class.method`; it appears in runtime errors and reports.
  final String source;

  /// The bean name: an explicit name, else the decapitalized class name
  /// or the `@Bean` method name.
  final String name;

  /// The bean's class, or the type a `@Bean` method returns (inferred from
  /// its body when more specific than the declared type).
  final InterfaceType type;

  /// The types the bean can be injected by: [type] and its public
  /// supertypes, except `Object`.
  final List<InterfaceType> exposedTypes;

  /// For a `FactoryBean`: the types of the object it produces, which is
  /// what injection by type gets; `null` for other beans.
  final List<InterfaceType>? factoryObjectTypes;

  /// How the instance is created.
  final Creation creation;

  /// Extra names of the bean (`@Bean(aliases: ...)`).
  final List<String> aliases;

  /// The `@Scope` value; `singleton` by default.
  final String scope;

  /// Whether the bean is created on first use instead of at startup
  /// (`@Lazy`, or `@ComponentScan(lazyInit: true)`).
  final bool lazy;

  /// Whether `@Primary` makes the bean win among several candidates.
  final bool primary;

  /// Whether `@Fallback` makes the bean lose against other candidates.
  final bool fallback;

  /// `false` when `@Bean(autowireCandidate: false)` hides the bean from
  /// type-based injection.
  final bool autowireCandidate;

  /// `false` when `@Bean(defaultCandidate: false)` limits injection to
  /// points whose qualifier selects the bean.
  final bool defaultCandidate;

  /// The `@Order` value, which sorts the bean in injected lists; `null`
  /// when unordered.
  final int? order;

  /// The `@Description` value.
  final String? description;

  /// The names of the beans from `@DependsOn` that must be created first.
  final List<String> dependsOn;

  /// The `@Qualifier` values declared on the bean.
  final Set<String> qualifiers;

  /// The conditions under which the bean is registered; for a `@Bean`
  /// method, the class's conditions come first.
  final List<ConditionModel> conditions;

  /// The `CloudPlatform` constants (`supabase`, `denoDeploy`) of the
  /// bean's `@RequiresCloudPlatform`, for
  /// `BeanDefinition.requiredCloudPlatforms`; for a `@Bean` method those
  /// its class allows too. Empty: every platform.
  final List<String> requiredCloudPlatforms;

  /// The injected fields and setters.
  final List<PropertyInjection> properties;

  /// The injected (`@Autowired`) methods.
  final List<MethodInjection> methods;

  /// The `@PostConstruct` method names, superclass methods first.
  final List<String> postConstruct;

  /// The `@PreDestroy` method names, subclass methods first.
  final List<String> preDestroy;

  /// The `@Bean(initMethod: ...)` method name.
  final String? initMethod;

  /// The `@Bean(destroyMethod: ...)` method name, explicit or inferred
  /// (`close`, `shutdown`, `dispose`).
  final String? destroyMethod;

  /// Whether [destroyMethod] was inferred (written as
  /// `destroyMethodName: '(inferred)'`, skipped for a `DisposableBean`).
  final bool destroyMethodInferred;

  /// The lifecycle methods ([postConstruct], [preDestroy], [initMethod],
  /// [destroyMethod]) returning a `Future`: their callbacks are written as
  /// `async` closures awaiting them, for `refreshAsync()` / `closeAsync()`.
  final Set<String> asyncLifecycleMethods;

  /// The event listener methods of the bean.
  final List<ListenerModel> listeners;

  /// The methods that carry an annotation marked `@BeanMethodAnnotation()`
  /// (such as `@Scheduled`), which starters find and call at runtime.
  final List<AnnotatedMethodModel> annotatedMethods;

  /// Annotations of the class (for a `@Bean` method: of the method, then
  /// of the returned class) that can be re-created as constants, for
  /// `BeanDefinition.annotations`.
  final List<DartObject> annotations;

  /// The advice and pointcuts of an `@Aspect` bean; `null` for other
  /// beans.
  final AspectModel? aspect;

  /// The generated AOP proxy of the bean; `null` when the bean is never
  /// proxied (proxies off, an aspect, a configuration class, an
  /// infrastructure bean).
  final ProxyModel? proxy;

  /// For an advisor declared by a `@Bean` method: what its pointcut
  /// matches, when the build can read it from the method's body; `null`
  /// when it cannot (then nothing is pruned).
  final AdvisorPointcut? advisorPointcut;

  /// For `@Scope(proxyMode: ...)`: the proxy class handed to
  /// `BeanDefinition.scopedProxy`, which finds the current instance of the
  /// scope on every call. It lets a singleton hold a request- or
  /// session-scoped bean.
  final ProxyModel? scopedProxy;

  /// The function or record type of a `@Bean` method returning one; [type]
  /// is then `Function` or `Record`.
  final DartType? valueType;

  /// Whether the `@Bean` method may return `null`; the container then
  /// stores a `NullBean`.
  final bool nullable;

  /// Every injection point of the bean, for `BeanDefinition.dependencies`,
  /// which the container uses to order creation and report missing beans.
  ///
  /// For an instance `@Bean` method the owning bean comes first, so the
  /// container creates it before the method is called:
  ///
  /// ```dart
  /// dependencies: const [Dependency(AopConfig, qualifier: r'aopConfig')],
  /// ```
  List<InjectionPoint> get dependencies => [
    if (creation case BeanMethodCreation(
      isStatic: false,
      :final ownerType,
      :final ownerName,
    ))
      InjectionPoint(
        kind: PointKind.single,
        type: ownerType,
        optional: false,
        qualifier: ownerName,
      ),
    // With alternative constructors no single parameter is required: the
    // generated code only calls a constructor whose beans exist.
    if (creation case ConstructorCreation(:final alternatives)
        when alternatives.isNotEmpty) ...[
      for (final argument in creation.arguments) argument.point.asOptional(),
      for (final alternative in alternatives)
        for (final argument in alternative.arguments)
          argument.point.asOptional(),
    ] else
      for (final argument in creation.arguments) argument.point,
    for (final property in properties) property.point,
    for (final method in methods)
      for (final argument in method.arguments) argument.point,
  ];
}

/// A `@Configurable` class: a class created outside the container whose
/// fields, setters and methods the container can still inject.
///
/// Such objects (a Flutter `State`, an object made by a library) are
/// created with their own constructor, so the container cannot inject
/// them at creation. Code hands an instance to `autowireBean` afterwards,
/// which runs the configurer the module holds for its class.
///
/// ```dart
/// // Input:
/// @Configurable()
/// class ScreenState {
///   @Autowired()
///   late Greeter greeter;
/// }
/// // Output (BeanModule argument):
/// configurers: {
///   ScreenState: (bean, r) {
///     final target = (bean as ScreenState);
///     target.greeter = r.dependency<Greeter>(name: r'greeter');
///   },
/// },
/// ```
///
/// Spring (Java):
///
/// ```java
/// // @Configurable relies on AspectJ weaving; without it, code calls
/// // AutowireCapableBeanFactory, which injects via reflection:
/// context.getAutowireCapableBeanFactory().autowireBean(screenState);
/// ```
class ConfigurableModel {
  /// Creates a configurable model.
  ConfigurableModel(
    this.element,
    this.type,
    this.properties,
    this.methods, {
    this.postConstruct = const [],
    this.preDestroy = const [],
  });

  /// The class element, for error messages and imports.
  final Element element;

  /// The configurable class, the key of its configurer in the module.
  final InterfaceType type;

  /// The injected fields and setters.
  final List<PropertyInjection> properties;

  /// The injected (`@Autowired`) methods.
  final List<MethodInjection> methods;

  /// The `@PostConstruct` method names, run by `initializeBean`,
  /// superclass methods first.
  final List<String> postConstruct;

  /// The `@PreDestroy` method names, run by `destroyBean`, subclass
  /// methods first.
  final List<String> preDestroy;
}

/// A `@PropertySource` on a configuration class: files whose properties
/// the context adds to the environment when it starts.
///
/// The module lists them in `propertySources`, and the context loads each
/// one only when the declaring class's conditions match.
///
/// ```dart
/// // Input:
/// @PropertySource([r'${dir}/b.yml'], name: 'b', factory: YamlFactory)
/// @Configuration()
/// class Config {}
/// // Output (BeanModule argument):
/// propertySources: [
///   PropertySourceDeclaration(
///     const [r'${dir}/b.yml'],
///     name: r'b',
///     factory: YamlFactory(),
///   ),
/// ],
/// ```
///
/// Spring (Java):
///
/// ```java
/// // ConfigurationClassParser.processPropertySource(...) loads it while
/// // parsing configuration classes, instantiating the factory reflectively:
/// @PropertySource(value = "${dir}/b.yml", name = "b",
///     factory = YamlFactory.class)
/// @Configuration
/// class Config {}
/// ```
class PropertySourceModel {
  /// Creates a property source model.
  PropertySourceModel(
    this.locations, {
    this.name,
    this.ignoreResourceNotFound = false,
    this.factoryType,
    this.conditions = const [],
    this.element,
    this.encoding,
  });

  /// The charset name the files are read in; `null` means UTF-8.
  final String? encoding;

  /// The conditions of the declaring class and of the classes importing
  /// it. The file is loaded only when they match, as Spring skips the
  /// `@PropertySource` of a configuration class that is not registered.
  final List<ConditionModel> conditions;

  /// The declaring class, from which the types in [conditions] are
  /// imported.
  final Element? element;

  /// The resource locations; they may contain `${...}` placeholders.
  final List<String> locations;

  /// The property source name; `null` lets the runtime derive one from
  /// the location.
  final String? name;

  /// Whether missing resources are skipped instead of failing the
  /// startup.
  final bool ignoreResourceNotFound;

  /// A `PropertySourceFactory` class that reads the files (YAML, for
  /// example); it needs a no-argument constructor. `null` for the default
  /// properties reader.
  final InterfaceType? factoryType;
}

/// How a [TypeFilterModel] tests a class; the build-time form of Spring's
/// `FilterType`.
enum TypeFilterKind {
  /// The class is annotated with one of the classes (or a subclass of
  /// one).
  annotation,

  /// The class is, extends, implements or mixes in one of the classes.
  assignableType,

  /// The class name matches one of the patterns.
  regex,
}

/// One `Filter` of `@ComponentScan`, which includes or excludes classes
/// from the scan.
///
/// The scan runs at build time, so the filter is read from the annotation
/// and evaluated by the generator; it never reaches the runtime.
///
/// ```dart
/// // @ComponentScan(includeFilters: [Filter(type: FilterType.regex, pattern: ['.*Repo'])])
/// TypeFilterModel(TypeFilterKind.regex, patterns: [RegExp('.*Repo')])
///   .matches(userRepoElement) // true
/// ```
class TypeFilterModel {
  /// Creates a filter of [kind].
  const TypeFilterModel(
    this.kind, {
    this.classes = const [],
    this.patterns = const [],
  });

  /// How the filter tests a class.
  final TypeFilterKind kind;

  /// The annotation classes or assignable types, for those kinds.
  final List<InterfaceElement> classes;

  /// The patterns for the class name, for [TypeFilterKind.regex]. A
  /// pattern matches anywhere in the name unless anchored.
  final List<RegExp> patterns;

  /// Whether [element] matches the filter.
  bool matches(ClassElement element) => switch (kind) {
    TypeFilterKind.annotation => element.metadata.annotations.any(
      (annotation) => switch (annotation.computeConstantValue()?.type) {
        final InterfaceType type => classes.any((c) => _isSubtype(type, c)),
        _ => false,
      },
    ),
    TypeFilterKind.assignableType => classes.any(
      (c) => _isSubtype(element.thisType, c),
    ),
    TypeFilterKind.regex => patterns.any((p) => p.hasMatch(element.name!)),
  };

  static bool _isSubtype(InterfaceType type, InterfaceElement of) =>
      type.element == of || type.allSupertypes.any((s) => s.element == of);
}

/// The `@ComponentScan` options of one module: which classes of the
/// scanned directory become beans, and whether they start lazily.
///
/// They match the settings of Spring's
/// `ClassPathScanningCandidateComponentProvider`. The
/// `@SpringBootApplication` output uses the defaults.
class ComponentScanModel {
  /// Creates the options; the defaults are Spring's.
  const ComponentScanModel({
    this.includeFilters = const [],
    this.excludeFilters = const [],
    this.useDefaultFilters = true,
    this.lazyInit = false,
  });

  /// Classes matching one of these are beans even without `@Component`.
  final List<TypeFilterModel> includeFilters;

  /// Classes matching one of these are never beans, whatever else
  /// matches.
  final List<TypeFilterModel> excludeFilters;

  /// Whether `@Component` (and its stereotypes) marks a bean. With
  /// `false`, only [includeFilters] make beans.
  final bool useDefaultFilters;

  /// Whether every scanned bean is lazy unless it says `@Lazy(false)`.
  final bool lazyInit;

  /// Whether [element] becomes a bean of the scan; [isComponent] says
  /// whether it has `@Component` (or a stereotype).
  ///
  /// Exclude filters win. A class that only an include filter matches must
  /// be concrete, as in Spring's `isCandidateComponent`.
  bool isCandidate(ClassElement element, {required bool isComponent}) {
    if (excludeFilters.any((f) => f.matches(element))) {
      return false;
    }
    if (useDefaultFilters && isComponent) {
      return true;
    }
    return !element.isAbstract && includeFilters.any((f) => f.matches(element));
  }
}

/// Everything the scan of one output file found: beans, introspections,
/// entities, configurables, property sources, registrars, imports and
/// the models of the packages' parts.
///
/// The `BeanScanner` fills it library by library (the
/// `IntrospectionScanner` its [introspections]); the emitter writes it as
/// one `BeanModule` getter plus the generated classes, the descriptions
/// and the proxies in files of their own:
///
/// ```dart
/// // Output:
/// BeanModule get $appBeans => BeanModule(
///   r'appBeans',
///   [/* beans */],
///   propertySources: [/* propertySources */],
///   introspections: [...$appBeansIntrospections],
///   configurers: {/* configurables */},
/// );
/// ```
///
/// Spring (Java):
///
/// ```java
/// // The runtime counterpart is the BeanDefinitionRegistry that scanning
/// // and ConfigurationClassPostProcessor fill:
/// var registry = new DefaultListableBeanFactory();
/// new ClassPathBeanDefinitionScanner(registry).scan("com.example.app");
/// registry.getBeanDefinitionNames();
/// ```
class ModuleModel {
  /// The beans, in scan order; a configuration class comes before its
  /// `@Bean` methods.
  final beans = <BeanModel>[];

  /// The descriptions of the classes the module uses: the `@Introspected`
  /// ones and those the scan found used (`IntrospectionScanner`).
  final introspections = <IntrospectionModel>[];

  /// The `@Configurable` classes.
  final configurables = <ConfigurableModel>[];

  /// The `@PropertySource` declarations of scanned and imported classes.
  final propertySources = <PropertySourceModel>[];

  /// The registrars and selectors imported with `@Import`
  /// (`BeanModule.registrars`).
  final registrars = <RegistrarModel>[];

  /// The module variables of nested `@ComponentScan` roots, registered
  /// before this module's beans (`BeanModule.imports`).
  final imports = <TopLevelVariableElement>[];

  /// The lazy proxies for `@Lazy` injection points, one per type, keyed by
  /// library URI and type name.
  final lazyProxies = <String, ProxyModel>{};

  /// The beans of library packages whose proxy class the application's
  /// module may write (see [ForeignProxyModel]); only the
  /// `@SpringBootApplication` output has some.
  final foreignProxies = <ForeignProxyModel>[];

  /// The `source` values of the aspect and advisor beans the build knew of when
  /// it pruned proxies of the module (see [ForeignAdvice.knownSources]);
  /// `null` when it pruned none. `analyzeAop` sets it.
  Set<String>? knownAdvisors;

  /// Every public class of the scanned libraries. The emitter needs it for
  /// `@args(...)` pointcuts: which classes carry an annotation.
  final classes = <ClassElement>[];

  /// Whether the module makes `ValueConverter` beans besides those of
  /// [beans] (the methods of its mappers): the context then registers a
  /// `conversionService`, which the compiled expressions know by name. The
  /// part that makes them sets it while it scans.
  bool valueConverters = false;

  // The models of the packages' parts, by their type.
  final _packageModels = <Type, Object>{};

  /// The model of type [T] that a package's part (a `PackageGeneration`)
  /// keeps in this module, such as the Flutter widgets or the navigation's
  /// screens, made by [create] the first time it is asked for. Each part
  /// has a type of its own, so the core knows none of them.
  ///
  /// ```dart
  /// final class ClockModuleModel {
  ///   final ticks = <ClassElement>[];
  /// }
  ///
  /// module.packageModel(ClockModuleModel.new).ticks.add(element);
  /// ```
  T packageModel<T extends Object>(T Function() create) =>
      _packageModels.putIfAbsent(T, create) as T;

  final _proxyNames = <String>{};

  /// [name], or `name2`, `name3`... when a generated class of the module
  /// already uses it, as two classes with the same name in different
  /// directories would. Generated class names come from here.
  String uniqueClassName(String name) {
    if (_proxyNames.add(name)) {
      return name;
    }
    for (var i = 2; ; i++) {
      final candidate = '$name$i';
      if (_proxyNames.add(candidate)) {
        return candidate;
      }
    }
  }

  final _sources = <String>{};

  /// Records [classSource] (`library#Class`) and returns `false` when that
  /// class was already scanned: the component scan and `@Import` may reach
  /// the same class, which must become one bean.
  bool markScanned(String classSource) => _sources.add(classSource);
}

/// The public `dart:` library that exports [name], found among the
/// libraries that [context]'s library imports, then among those that the
/// library of [declaration] (the declaration called [name]) imports;
/// `null` when none does.
///
/// Generated code cannot import an internal SDK library such as
/// `dart:_http`, so a type declared there is imported through the public
/// library that exports it (`dart:io`). The user's file usually imports
/// that library itself; `dart:_http` imports `dart:io` too, which finds it
/// for a supertype the user's file never names (`HttpServer` of a class
/// implementing it, declared in another package).
Uri? publicSdkLibrary(String name, Element context, {Element? declaration}) {
  for (final library in [context.library, declaration?.library]) {
    if (library == null) {
      continue;
    }
    for (final fragment in library.fragments) {
      for (final candidate in fragment.importedLibraries) {
        final uri = candidate.uri;
        if (uri.scheme == 'dart' &&
            !uri.path.startsWith('_') &&
            switch (candidate.exportNamespace.get2(name)) {
              null => false,
              final exported =>
                declaration == null ||
                    exported.library?.uri == declaration.library?.uri,
            }) {
          return uri;
        }
      }
    }
  }
  return null;
}

/// Whether [type] is declared in an internal SDK library (`dart:_...`),
/// which generated code cannot import directly.
bool isInternalSdkType(InterfaceType type) {
  final uri = type.element.library.uri;
  return uri.scheme == 'dart' && uri.path.startsWith('_');
}

/// Whether generated code can import the class of [type]: one that is not
/// declared in an internal SDK library, or that a public SDK library
/// exports ([publicSdkLibrary]: `HttpClient` of `dart:_http` is imported
/// through `dart:io`). `EfficientLengthIterable` of `dart:_internal`,
/// which no public library exports, cannot be imported.
bool isImportableType(InterfaceType type) =>
    !isInternalSdkType(type) ||
    switch (type.element.name) {
      null => false,
      final name =>
        publicSdkLibrary(name, type.element, declaration: type.element) != null,
    };

/// The types a bean of [type] can be looked up by: [type] itself and every
/// public supertype but `Object` (a private type cannot be written in
/// generated code). A supertype declared in an internal SDK library counts
/// when a public one exports it (`HttpServer` of `dart:_http`, written
/// through `dart:io`); one that no public library exports
/// (`EfficientLengthIterable` of `dart:_internal`) is left out: generated
/// code cannot import it.
///
/// A generic type is also exposed in its raw form, instantiated to bounds
/// (`Store<User>` also as `Store<dynamic>`, what a raw `Store` means in
/// Dart): `List<Store>` gets every store, like a raw type in Spring. So
/// is a supertype whose type arguments cannot be written (a private class
/// of the user's file, `Repo<_Draft>` also as `Repo<dynamic>`): only its
/// raw form is exposed.
///
/// The bean scanner registers beans under these types; the test builder
/// registers a `@TestBean(name: ...)` fake under those of its class.
List<InterfaceType> exposedBeanTypes(InterfaceType type) {
  final supertypes = [
    for (final supertype in type.allSupertypes)
      if (!supertype.isDartCoreObject &&
          supertype.element.isPublic &&
          isImportableType(supertype))
        supertype,
  ];
  final types = [
    type,
    for (final supertype in supertypes)
      if (_isPublicType(supertype)) supertype,
  ];
  final seen = {for (final t in types) (t.element, t.getDisplayString())};
  return [
    ...types,
    for (final t in [type, ...supertypes])
      if (t.typeArguments.isNotEmpty)
        if (t.element.library.typeSystem.instantiateInterfaceToBounds(
              element: t.element,
              nullabilitySuffix: NullabilitySuffix.none,
            )
            case final raw
            when isWritableType(raw) &&
                seen.add((raw.element, raw.getDisplayString())))
          raw,
  ];
}

// Public and importable, including all class type arguments.
bool _isPublicType(InterfaceType type) =>
    type.element.isPublic &&
    isImportableType(type) &&
    type.typeArguments.every((t) => t is! InterfaceType || _isPublicType(t));

/// Whether generated code can write [type] as it is: a public class type
/// that can be imported ([isImportableType]) whose type arguments are
/// writable too, `dynamic` or `void`.
bool isWritableType(DartType type) =>
    type is DynamicType ||
    type is VoidType ||
    (type is InterfaceType &&
        type.element.isPublic &&
        isImportableType(type) &&
        type.typeArguments.every(isWritableType));

/// A method of a bean that carries an annotation marked
/// `@BeanMethodAnnotation()`, such as `@Scheduled`.
///
/// Starters find such methods at runtime and call them (a scheduler runs
/// every `@Scheduled` method). Without reflection they cannot find or
/// call them, so the method is written as an `IntrospectedMethod`, with an
/// `invoke` closure and its annotations, into
/// `BeanDefinition.annotatedMethods`.
///
/// ```dart
/// // Input:
/// @Component()
/// class Reports {
///   @Scheduled(cron: '0 0 * * * *')
///   void hourly() { ... }
/// }
///
/// // Output (in the BeanDefinition):
/// annotatedMethods: [
///   IntrospectedMethod<Reports>('hourly',
///     invoke: (bean, arguments) => Function.apply(bean.hourly, arguments),
///     annotations: const [Scheduled(cron: '0 0 * * * *')]),
/// ],
/// ```
class AnnotatedMethodModel {
  /// Creates the model.
  AnnotatedMethodModel({
    required this.name,
    required this.parameterTypes,
    required this.parameters,
    required this.valueType,
    required this.isFuture,
    required this.isVoid,
    required this.annotations,
    this.declaringTypeAnnotations = const [],
  });

  /// The method name.
  final String name;

  /// The types of the positional parameters; `null` entries are written
  /// as `Object` (non-class types).
  final List<InterfaceType?> parameterTypes;

  /// Every parameter in declaration order (positional, then named), for
  /// `IntrospectedMethod.parameters`.
  final List<ConstructorParameterModel> parameters;

  /// The result type; for `Future<T>`, the type `T`.
  final DartType valueType;

  /// Whether the method returns a non-nullable `Future`, which callers
  /// await.
  final bool isFuture;

  /// Whether the result (or the future's value) is `void`.
  final bool isVoid;

  /// All user annotations of the method; starters read their own
  /// annotation from them.
  final List<DartObject> annotations;

  /// The annotations marked `@BeanMethodAnnotation()` of the supertype
  /// that declares the method (an HTTP service interface's
  /// `@HttpExchange`); empty for a method of the bean's own class, whose
  /// annotations are the bean's.
  final List<DartObject> declaringTypeAnnotations;

  /// The SpEL of the method's annotations and its class's, checked once
  /// every bean is known (`compileAnnotatedMethodExpressions`), for
  /// `IntrospectedMethod.expressions`; empty before.
  List<MemberExpression> expressions = const [];
}

/// An abstract class with an annotation marked `@InterfaceProxy()` (such
/// as `@WebSocketClient`), and the implementation the generator writes for
/// it.
///
/// The application declares only the interface. The generated class
/// forwards every method call, with its metadata and arguments, to an
/// `InvocationHandler` that the starter provides: a WebSocket connection
/// for `@WebSocketClient`, for example.
///
/// ```dart
/// // Input:
/// @WebSocketClient('chat', url: r'${chat.url}')
/// abstract interface class ChatSocket {
///   @SendMessage()
///   Future<void> send(ChatMessage message);
/// }
///
/// // Output:
/// class _$ChatSocketImpl implements ChatSocket {
///   _$ChatSocketImpl(this._handler, this._metadata);
///   static _$ChatSocketImpl $create(DependencyResolver r) { ... }
///   @override
///   Future<void> send(ChatMessage message) => retypeFuture<void>(
///       _handler.invoke(_metadata.methods[0], [message]));
/// }
/// ```
class InterfaceProxyModel {
  /// Creates the model.
  InterfaceProxyModel({
    required this.className,
    required this.type,
    required this.signatures,
    required this.methods,
    required this.annotations,
  });

  /// The name of the generated class, e.g. `_$CatalogClientImpl`.
  final String className;

  /// The annotated interface.
  final InterfaceType type;

  /// The members to implement, with their signatures as for AOP proxies,
  /// so advice can match them too.
  final ProxyModel signatures;

  /// One entry per member of [signatures], in the same order.
  final List<InterfaceMethodModel> methods;

  /// The user annotations on the interface, which the handler reads
  /// (`@WebSocketClient('support')`).
  final List<DartObject> annotations;
}

/// A method of an [InterfaceProxyModel], written as the metadata the
/// `InvocationHandler` receives with each call.
class InterfaceMethodModel {
  /// Creates the model.
  InterfaceMethodModel({
    required this.name,
    required this.valueType,
    required this.isFuture,
    required this.isVoid,
    required this.parameters,
    required this.annotations,
  });

  /// The method name.
  final String name;

  /// The result type; for `Future<T>`, the type `T`.
  final DartType valueType;

  /// Whether the method returns a non-nullable `Future`; the generated
  /// method then retypes the handler's future.
  final bool isFuture;

  /// Whether the result (or the future's value) is `void`.
  final bool isVoid;

  /// The parameters, positional first, then named.
  final List<ConstructorParameterModel> parameters;

  /// The user annotations of the method (`@GetMapping('/books/{isbn}')`),
  /// which the handler reads.
  final List<DartObject> annotations;
}
