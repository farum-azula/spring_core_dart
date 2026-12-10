import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_security_core/src/authorization/authorization_manager.dart';
import 'package:spring_security_core/src/context/security_context.dart';
import 'package:spring_security_core/src/core/authentication.dart';
import 'package:spring_security_core/src/core/exceptions.dart';
import 'package:spring_security_core/src/method/annotations.dart';
import 'package:spring_security_core/src/method/expression_handler.dart';

const _log = SpringLog('spring.security.authorization.method');

/// Whether [annotation] is one of the eight method security annotations:
/// [PreAuthorize], [PostAuthorize], [Secured], [PreFilter], [PostFilter],
/// and the JSR-250 ones, [RolesAllowed], [PermitAll] and [DenyAll].
bool isMethodSecurityAnnotation(Object annotation) =>
    _families.any((family) => family.contains(annotation));

// The kinds of security annotation, each found on its own (Spring has one
// annotation scanner, and one interceptor, per kind). The three JSR-250
// annotations are one kind: at most one of them applies.
final class _Family {
  const _Family(this.name, this.contains);

  // How an error names the kind.
  final String name;

  final bool Function(Object annotation) contains;
}

final _families = [
  _Family('@PreAuthorize', (a) => a is PreAuthorize),
  _Family('@PostAuthorize', (a) => a is PostAuthorize),
  _Family('@Secured', (a) => a is Secured),
  _Family('@PreFilter', (a) => a is PreFilter),
  _Family('@PostFilter', (a) => a is PostFilter),
  _Family(
    'JSR-250 annotation (@RolesAllowed, @PermitAll, @DenyAll)',
    (a) => a is RolesAllowed || a is PermitAll || a is DenyAll,
  ),
];

/// The security annotations that apply to one bean member, found the way
/// Spring finds them.
///
/// Each kind of annotation is looked up on its own, as Spring's scanner of
/// that kind does: the member's own (with those of what it overrides or
/// implements) win; a method without one of that kind takes the one of the
/// nearest class above it (its class, then the superclasses and mixins).
/// Getters and setters never inherit them. So a class `@PreAuthorize` and
/// a method `@Secured` both apply. [RolesAllowed], [PermitAll] and
/// [DenyAll] are one kind. Used internally by [MethodSecurityInterceptor].
final class MethodSecurityAttributes {
  MethodSecurityAttributes._(this.annotations, this._signature);

  /// The annotations that apply to [signature].
  ///
  /// Throws a [StateError] when two annotations of one kind apply at the
  /// same level (two `@PreAuthorize` on the member, or `@RolesAllowed` and
  /// `@PermitAll` on its class), which would make the rule ambiguous.
  factory MethodSecurityAttributes.of(MethodSignature signature) {
    final found = <Object>[];
    for (final family in _families) {
      var own = signature.mergedAnnotations.where(family.contains).toList();
      if (own.isEmpty && signature.kind == MemberKind.method) {
        own = _nearestClassLevel(signature, family);
      }
      if (own.length > 1) {
        throw StateError(
          'Found more than one ${family.name} on '
          '${signature.toShortString()}',
        );
      }
      found.addAll(own);
    }
    return MethodSecurityAttributes._(List.unmodifiable(found), signature);
  }

  final MethodSignature _signature;

  // The annotations of [family] on the nearest class that has some: the
  // class whose body runs the member, then its superclasses and mixins.
  static List<Object> _nearestClassLevel(
    MethodSignature signature,
    _Family family,
  ) {
    for (final level in [
      signature.implementingTypeAnnotations ?? signature.targetAnnotations,
      ...signature.superclassAnnotations,
    ]) {
      final found = level.where(family.contains).toList();
      if (found.isNotEmpty) {
        return found;
      }
    }
    return const [];
  }

  /// The security annotations that apply, at most one of each kind, in
  /// the order of the kinds.
  final List<Object> annotations;

  /// Whether no security annotation applies, so the member is not
  /// checked.
  bool get isEmpty => annotations.isEmpty;

  /// The `@PreAuthorize` that applies, or `null`.
  PreAuthorize? get preAuthorize =>
      annotations.whereType<PreAuthorize>().firstOrNull;

  /// The `@PostAuthorize` that applies, or `null`.
  PostAuthorize? get postAuthorize =>
      annotations.whereType<PostAuthorize>().firstOrNull;

  /// The `@Secured` that applies, or `null`.
  Secured? get secured => annotations.whereType<Secured>().firstOrNull;

  /// The `@PreFilter` that applies, or `null`.
  PreFilter? get preFilter => annotations.whereType<PreFilter>().firstOrNull;

  /// The `@PostFilter` that applies, or `null`.
  PostFilter? get postFilter => annotations.whereType<PostFilter>().firstOrNull;

  /// The `@RolesAllowed` that applies, or `null`.
  RolesAllowed? get rolesAllowed =>
      annotations.whereType<RolesAllowed>().firstOrNull;

  /// The `@PermitAll` that applies, or `null`.
  PermitAll? get permitAll => annotations.whereType<PermitAll>().firstOrNull;

  /// The `@DenyAll` that applies, or `null`.
  DenyAll? get denyAll => annotations.whereType<DenyAll>().firstOrNull;

  /// The function the build compiled for the expression of
  /// [preAuthorize]; `null` when it compiled none (the interpreter
  /// evaluates it).
  late final CompiledExpressionFunction? preAuthorizeCompiled = _compiled(
    preAuthorize,
    preAuthorize?.value,
  );

  /// The function the build compiled for the expression of
  /// [postAuthorize], or `null`.
  late final CompiledExpressionFunction? postAuthorizeCompiled = _compiled(
    postAuthorize,
    postAuthorize?.value,
  );

  /// The function the build compiled for the expression of [preFilter],
  /// or `null`.
  late final CompiledExpressionFunction? preFilterCompiled = _compiled(
    preFilter,
    preFilter?.value,
  );

  /// The function the build compiled for the expression of [postFilter],
  /// or `null`.
  late final CompiledExpressionFunction? postFilterCompiled = _compiled(
    postFilter,
    postFilter?.value,
  );

  // Looked up by the annotation's class: a composed annotation's own.
  CompiledExpressionFunction? _compiled(Object? annotation, String? text) =>
      annotation == null || text == null
      ? null
      : _signature
            .compiledExpression(annotation.runtimeType, 'value', text)
            ?.evaluate;
}

/// Selects the bean members that method security must wrap: those with a
/// security annotation of their own or from their class.
///
/// The auto-configured advisor pairs it with the
/// [MethodSecurityInterceptor]; applications do not use it directly.
final class MethodSecurityPointcut implements AnnotationPointcut {
  /// The stateless pointcut.
  const MethodSecurityPointcut();

  /// The annotations this pointcut matches; the generator reads them to
  /// give a proxy class only to the beans that carry one.
  static const List<Type> annotationTypes = [
    PreAuthorize,
    PostAuthorize,
    Secured,
    PreFilter,
    PostFilter,
    RolesAllowed,
    PermitAll,
    DenyAll,
  ];

  @override
  bool matches(MethodSignature signature, String beanName) =>
      !MethodSecurityAttributes.of(signature).isEmpty;

  @override
  String toString() => 'MethodSecurityPointcut';
}

/// The code that runs around every call of a secured bean method and
/// enforces its security annotations.
///
/// The auto-configuration installs it in the proxies of beans with
/// security annotations; applications only write the annotations. For each
/// call, in this order:
///
/// 1. It reads the current user from the security context. With none at
///    all, the call fails with an
///    `AuthenticationCredentialsNotFoundException` (401 on the web).
/// 2. `@PreFilter` filters the collection argument.
/// 3. `@PreAuthorize`, then `@Secured`, then `@RolesAllowed`, `@PermitAll`
///    or `@DenyAll`: when one says no, the call fails with an
///    [AuthorizationDeniedException] (403 on the web) and the method does
///    not run. Every one that applies must grant.
/// 4. The method runs.
/// 5. `@PostFilter` filters the result, then `@PostAuthorize` checks it;
///    a denial replaces the result by an [AuthorizationDeniedException].
///
/// A synchronous method throws; an `async` method returns a failed
/// `Future`. Members without security annotations run unchanged.
///
/// Spring (Java): `AuthorizationManagerBeforeMethodInterceptor` (its
/// `preAuthorize`, `secured` and `jsr250` interceptors, in that order) and
/// `AuthorizationManagerAfterMethodInterceptor` together. Spring reads the
/// user only when a check needs it, so `permitAll` and `@PermitAll` pass
/// there without any authentication; here such a call fails with the 401
/// too.
final class MethodSecurityInterceptor implements MethodInterceptor {
  /// An interceptor evaluating expressions with [expressionHandler] and
  /// reading the user from [holderStrategy].
  MethodSecurityInterceptor(this.expressionHandler, {this.holderStrategy}) {
    CallerContexts.register(const SecurityCallerContext());
  }

  /// Parses and evaluates the expressions of the annotations.
  final MethodSecurityExpressionHandler expressionHandler;

  /// Where the current user is read; `null` uses the strategy of
  /// [SecurityContextHolder] at the time of each call.
  final SecurityContextHolderStrategy? holderStrategy;

  SecurityContextHolderStrategy get _holder =>
      holderStrategy ?? SecurityContextHolder.getContextHolderStrategy();

  final _attributes = Expando<MethodSecurityAttributes>();

  /// The security annotations of [signature], looked up once and then
  /// cached.
  MethodSecurityAttributes attributesOf(MethodSignature signature) =>
      _attributes[signature] ??= MethodSecurityAttributes.of(signature);

  /// Parses every expression of [signature]'s annotations, so a broken one
  /// fails at startup rather than at the first call; also checks the names
  /// of its `@Secured`.
  ///
  /// Throws what the parser throws for an invalid expression, and an
  /// [ArgumentError] for a `@Secured` that names an authority twice (which
  /// fails every call in Spring).
  void validate(MethodSignature signature) {
    final attributes = attributesOf(signature);
    for (final text in [
      attributes.preAuthorize?.value,
      attributes.postAuthorize?.value,
      attributes.preFilter?.value,
      attributes.postFilter?.value,
    ]) {
      if (text != null) {
        expressionHandler.parse(text);
      }
    }
    if (attributes.secured case final secured? when secured.value.isNotEmpty) {
      _securedManager(secured);
    }
  }

  // The check of a non-empty `@Secured`: any of its names, with the
  // hierarchy (Spring's SecuredAuthorizationManager).
  AuthorityAuthorizationManager<MethodInvocation> _securedManager(
    Secured secured,
  ) => AuthorityAuthorizationManager<MethodInvocation>.hasAnyAuthority(
    secured.value,
    roleHierarchy: expressionHandler.roleHierarchy,
  );

  // Whether the JSR-250 annotation of the call grants it (Spring's
  // Jsr250AuthorizationManager): @DenyAll never, @PermitAll always,
  // @RolesAllowed when the user has one of its roles, each with the role
  // prefix put before it as it is, with the hierarchy. An empty
  // @RolesAllowed grants nobody. `null` when none applies.
  bool? _jsr250(
    MethodSecurityAttributes attributes,
    Authentication? Function() authentication,
    MethodInvocation invocation,
  ) {
    if (attributes.denyAll != null) {
      return false;
    }
    if (attributes.permitAll != null) {
      return true;
    }
    final roles = attributes.rolesAllowed?.value;
    if (roles == null) {
      return null;
    }
    // A set, as Spring's: a role listed twice is no error here.
    final names = {
      for (final role in roles) '${expressionHandler.defaultRolePrefix}$role',
    };
    if (names.isEmpty) {
      return false;
    }
    return AuthorityAuthorizationManager<MethodInvocation>.hasAnyAuthority(
      names.toList(),
      roleHierarchy: expressionHandler.roleHierarchy,
    ).authorize(authentication, invocation).isGranted;
  }

  @override
  Object? invoke(MethodInvocation invocation) {
    final attributes = attributesOf(invocation.signature);
    if (attributes.isEmpty) {
      return invocation.proceed();
    }
    if (invocation is AsyncMethodInvocation) {
      try {
        return _invoke(invocation, attributes);
      } on Object catch (error, stackTrace) {
        final refused = Future<Object?>.error(error, stackTrace);
        DerivedFutures.refused(refused, error, stackTrace);
        return refused;
      }
    }
    return _invoke(invocation, attributes);
  }

  Object? _invoke(
    MethodInvocation invocation,
    MethodSecurityAttributes attributes,
  ) {
    // What this call lets through depends on who asks.
    CallerBoundReads.note(SecurityCallerSource(holderStrategy));
    final authentication = _authentication;
    // Like Spring: no authentication fails every secured call with a 401
    // before any expression runs.
    authentication();
    final root = expressionHandler.createRoot(
      authentication,
      target: invocation.target,
    );
    final signature = invocation.signature;
    var args = invocation.args;

    if (attributes.preFilter case final filter?) {
      args = _preFilter(
        filter,
        attributes.preFilterCompiled,
        root,
        signature,
        args,
      );
    }
    if (attributes.preAuthorize case final pre?) {
      _require(
        expressionHandler.evaluateCall(
          pre.value,
          attributes.preAuthorizeCompiled,
          root,
          signature,
          args,
        ),
        signature,
      );
    }
    if (attributes.secured case final secured?) {
      // An empty @Secured denies: Spring abstains, which lets the call
      // through.
      _require(
        secured.value.isNotEmpty &&
            _securedManager(
              secured,
            ).authorize(authentication, invocation).isGranted,
        signature,
      );
    }
    if (_jsr250(attributes, authentication, invocation) case final granted?) {
      _require(granted, signature);
    }

    final result = identical(args, invocation.args)
        ? invocation.proceed()
        : invocation.proceed(args);

    final post = attributes.postAuthorize;
    final postFilter = attributes.postFilter;
    if (post == null && postFilter == null) {
      return result;
    }
    Object? after(Object? value) {
      var current = value;
      if (postFilter != null) {
        current = _filter(
          postFilter.value,
          attributes.postFilterCompiled,
          current,
          root,
          signature,
          args,
          signature.resultMapTypes,
        );
      }
      if (post != null) {
        root.returnObject = current;
        _require(
          expressionHandler.evaluateCall(
            post.value,
            attributes.postAuthorizeCompiled,
            root,
            signature,
            args,
          ),
          signature,
        );
      }
      return current;
    }

    if (invocation is AsyncMethodInvocation && result is Future) {
      // A new future with the checked (and filtered) value.
      final source = result as Future<Object?>;
      final checked = source.then(after);
      DerivedFutures.link(checked, source, transform: after);
      return checked;
    }
    return after(result);
  }

  // The authentication, read once per call; none fails the call.
  Authentication? Function() get _authentication {
    Authentication? cached;
    var read = false;
    return () {
      if (!read) {
        read = true;
        cached = _holder.getContext().authentication;
        if (cached == null) {
          throw AuthenticationCredentialsNotFoundException();
        }
      }
      return cached;
    };
  }

  void _require(bool granted, MethodSignature signature) {
    if (!granted) {
      _log.debug(
        () =>
            'Failed to authorize ${signature.targetType}.${signature.name}: '
            'access is denied',
      );
      throw AuthorizationDeniedException(
        'Access Denied',
        AuthorizationDecision.denied,
      );
    }
  }

  List<Object?> _preFilter(
    PreFilter filter,
    CompiledExpressionFunction? compiled,
    MethodSecurityExpressionRoot root,
    MethodSignature signature,
    List<Object?> args,
  ) {
    int index;
    if (filter.filterTarget.isNotEmpty) {
      index = signature.parameterNames.indexOf(filter.filterTarget);
      if (index < 0) {
        throw ArgumentError(
          'No argument ${filter.filterTarget} on '
          '${signature.toShortString()} for @PreFilter',
        );
      }
    } else {
      final candidates = [
        for (var i = 0; i < args.length; i++)
          if (args[i] is Iterable || args[i] is Map) i,
      ];
      if (candidates.length != 1) {
        throw ArgumentError(
          '@PreFilter on ${signature.toShortString()} needs filterTarget: '
          '${candidates.isEmpty ? 'no' : 'more than one'} collection argument',
        );
      }
      index = candidates.single;
    }
    return [
      for (var i = 0; i < args.length; i++)
        if (i == index)
          _filter(
            filter.value,
            compiled,
            args[i],
            root,
            signature,
            args,
            i < signature.parameterMapTypes.length
                ? signature.parameterMapTypes[i]
                : null,
          )
        else
          args[i],
    ];
  }

  // A typed copy when the build gave the map's types: the map itself may
  // be a value someone keeps. In place only without them (a hand-written
  // signature), as Spring filters a Map.
  static Map<Object?, Object?> _filterMap(
    Map<Object?, Object?> map,
    bool Function(Object?) keep,
    MapTypes<Object?, Object?>? types,
  ) {
    if (types != null) {
      return types.copyWhere(map, keep);
    }
    try {
      map.removeWhere((key, value) => !keep(MapEntry(key, value)));
    } on UnsupportedError {
      throw ArgumentError('Cannot filter an unmodifiable Map');
    }
    return map;
  }

  // A filtered copy of a List or Set (with its element type) or of a Map
  // whose types are known; null stays null.
  Object? _filter(
    String expression,
    CompiledExpressionFunction? compiled,
    Object? collection,
    MethodSecurityExpressionRoot root,
    MethodSignature signature,
    List<Object?> args,
    MapTypes<Object?, Object?>? mapTypes,
  ) {
    if (collection == null) {
      return null;
    }
    // One context for every element, made when the interpreter needs it.
    StandardEvaluationContext? context;
    StandardEvaluationContext contextOnce() => context ??= expressionHandler
        .createEvaluationContext(root, signature, args);
    bool keep(Object? element) {
      root.filterObject = element;
      return expressionHandler.evaluateCall(
        expression,
        compiled,
        root,
        signature,
        args,
        context: contextOnce,
      );
    }

    try {
      return switch (collection) {
        final List<Object?> list => list.where(keep).toList(),
        final Set<Object?> set => set.where(keep).toSet(),
        final Map<Object?, Object?> map => _filterMap(map, keep, mapTypes),
        _ => throw ArgumentError(
          'Can only filter a List, Set or Map, not ${collection.runtimeType}',
        ),
      };
    } finally {
      root.filterObject = null;
    }
  }
}

/// The startup check that makes sure no security annotation is silently
/// ignored.
///
/// For every bean whose class or methods carry security annotations, it
/// parses each expression and checks that the bean was proxied. A bean
/// that could not be proxied (a `final` class, for example) would run its
/// methods unchecked, so the application fails to start with a
/// [StateError] that says so. The auto-configuration registers it;
/// applications never use it directly.
///
/// Spring checks the expressions when it builds the proxies; this check
/// also stops the startup for a secured bean left without a proxy.
final class MethodSecurityValidator extends BeanPostProcessor
    implements BeanFactoryAware, Ordered {
  /// A validator that gets the interceptor from the given function at the
  /// first secured bean.
  ///
  /// The interceptor is not a constructor argument: a post-processor's own
  /// dependencies are created before the other post-processors exist and
  /// would miss them.
  MethodSecurityValidator(this._interceptor);

  final MethodSecurityInterceptor Function() _interceptor;

  /// The interceptor whose expression handler parses the expressions,
  /// obtained on first use.
  late final MethodSecurityInterceptor interceptor = _interceptor();

  BeanFactory? _beanFactory;

  @override
  void setBeanFactory(BeanFactory beanFactory) => _beanFactory = beanFactory;

  // After every other post-processor, so the proxy (if any) exists.
  @override
  int get order => Ordered.lowestPrecedence;

  BeanDefinition<Object>? _definition(String beanName) {
    final factory = _beanFactory;
    if (factory is! BeanDefinitionRegistry) {
      return null;
    }
    final registry = factory! as BeanDefinitionRegistry;
    return registry.containsBeanDefinition(beanName)
        ? registry.getBeanDefinition(beanName)
        : null;
  }

  // Whether the bean's class or methods carry method security annotations.
  static bool _secured(BeanDefinition<Object> definition) =>
      definition.annotations.any(isMethodSecurityAnnotation) ||
      definition.annotatedMethods.any(
        (method) => method.annotations.any(isMethodSecurityAnnotation),
      );

  @override
  Object postProcessBeforeInitialization(Object bean, String beanName) {
    final definition = _definition(beanName);
    // Only secured beans need the interceptor (and its dependencies, which
    // may be beans being created right now).
    if (definition == null || !_secured(definition)) {
      return bean;
    }
    final signatures =
        definition.aopProxy?.signatures ?? const <MethodSignature>[];
    for (final signature in signatures) {
      if (!interceptor.attributesOf(signature).isEmpty) {
        interceptor.validate(signature);
      }
    }
    // A secured method the proxy has no signature for (it cannot override
    // it: @nonVirtual, a private type, a default value that is no public
    // constant) would run unchecked. The generator fails the build for
    // it; a definition written by hand, or by an older generator, fails
    // here.
    if (definition.aopProxy != null) {
      final proxied = {for (final signature in signatures) signature.name};
      for (final method in definition.annotatedMethods) {
        if (method.annotations.any(isMethodSecurityAnnotation) &&
            !proxied.contains(method.name)) {
          throw StateError(
            'Bean $beanName: the method ${method.name} has method security '
            "annotations, but the bean's proxy does not advise it (it cannot "
            'override the method), so they would not be checked. Make the '
            'method overridable, or move the annotations to one that is.',
          );
        }
      }
    }
    return bean;
  }

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    final definition = _definition(beanName);
    if (definition == null || bean is Advised) {
      return bean;
    }
    if (_secured(definition)) {
      throw StateError(
        'Bean $beanName has method security annotations but no proxy: they '
        'would not be checked. Make the class proxyable (not final, public '
        'members) or move the annotations to a bean that is.',
      );
    }
    return bean;
  }
}
