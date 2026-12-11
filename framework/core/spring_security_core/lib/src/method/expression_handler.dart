import 'package:spring_boot_dart/spring_boot_dart.dart';
// Framework metadata of the expression roots, which spring_core_dart does
// not export.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/spel_members.dart';
import 'package:spring_security_core/src/authorization/authorization_manager.dart';
import 'package:spring_security_core/src/core/authentication.dart';
import 'package:spring_security_core/src/core/authority.dart';
import 'package:spring_security_core/src/core/exceptions.dart';
import 'package:spring_security_core/src/data/security_evaluation_context_extension.dart';
import 'package:spring_security_core/src/userdetails/user_details.dart';

/// The application's answer to `hasPermission(...)` in security
/// expressions: may this user do this to that object?
///
/// Roles say what a user may do in general; permissions are about one
/// object ("may Ada cancel order 42?"). Write the rule once in a bean of
/// this type and call it from any `@PreAuthorize` or `@PostAuthorize`.
/// Without such a bean every `hasPermission` is `false`
/// ([DenyAllPermissionEvaluator]).
///
/// ```dart
/// // @PreAuthorize("hasPermission(#order, 'cancel')")
/// @Component()
/// class OrderPermissions implements PermissionEvaluator {
///   @override
///   bool hasPermission(Authentication authentication, Object? target,
///       Object permission) =>
///       target is Order && target.owner == authentication.name;
///
///   @override
///   bool hasPermissionById(Authentication authentication, Object? targetId,
///       String targetType, Object permission) => false;
/// }
/// ```
///
/// Spring (Java): `PermissionEvaluator`, the same two methods.
abstract interface class PermissionEvaluator {
  /// Answers `hasPermission(#order, 'cancel')`: whether [authentication]
  /// may apply [permission] to [targetDomainObject], an object the method
  /// received or returned.
  bool hasPermission(
    Authentication authentication,
    Object? targetDomainObject,
    Object permission,
  );

  /// Answers `hasPermission(#id, 'Order', 'cancel')`: the same question
  /// when only the object's id ([targetId]) and type name ([targetType])
  /// are known, so the evaluator loads what it needs.
  bool hasPermissionById(
    Authentication authentication,
    Object? targetId,
    String targetType,
    Object permission,
  );
}

/// The [PermissionEvaluator] used until the application declares one: it
/// answers `false` to every `hasPermission`, so a forgotten evaluator
/// denies rather than allows.
///
/// Spring (Java): `DenyAllPermissionEvaluator`.
final class DenyAllPermissionEvaluator implements PermissionEvaluator {
  /// The stateless evaluator.
  const DenyAllPermissionEvaluator();

  @override
  bool hasPermission(
    Authentication authentication,
    Object? targetDomainObject,
    Object permission,
  ) => false;

  @override
  bool hasPermissionById(
    Authentication authentication,
    Object? targetId,
    String targetType,
    Object permission,
  ) => false;
}

/// What a security expression reads its names from: `hasRole(...)`,
/// `principal`, `returnObject` and the rest are members of this object.
///
/// Method security creates one per call; applications do not. Its
/// methods describe what each function in an expression does.
///
/// Spring (Java): `MethodSecurityExpressionRoot`.
@SpelMembers(
  compiled: {
    'authentication',
    'principal',
    'returnObject',
    'filterObject',
    'hasRole',
    'hasAuthority',
    'isAuthenticated',
    'isFullyAuthenticated',
    'isAnonymous',
    'isRememberMe',
  },
  interpreted: {
    'hasAnyRole',
    'hasAllRoles',
    'hasAnyAuthority',
    'hasAllAuthorities',
    'hasPermission',
    'permitAll',
    'denyAll',
    'this',
  },
)
final class MethodSecurityExpressionRoot {
  /// A root for the user [authentication] returns, called only when an
  /// expression first needs the user.
  MethodSecurityExpressionRoot(
    this._authentication, {
    this.trustResolver = const AuthenticationTrustResolverImpl(),
    this.roleHierarchy = const NullRoleHierarchy(),
    this.permissionEvaluator = const DenyAllPermissionEvaluator(),
    this.defaultRolePrefix = 'ROLE_',
    this.target,
  });

  final Authentication? Function() _authentication;

  /// Tells anonymous users from real logins for `isAuthenticated()` and
  /// `isAnonymous()`.
  final AuthenticationTrustResolver trustResolver;

  /// Adds the authorities implied by the user's roles before
  /// `hasRole` and `hasAuthority` checks.
  final RoleHierarchy roleHierarchy;

  /// Answers `hasPermission(...)`.
  final PermissionEvaluator permissionEvaluator;

  /// The prefix `hasRole` adds to a role that does not start with it;
  /// `ROLE_` by default.
  final String defaultRolePrefix;

  /// The bean whose method is called; `this` in an expression.
  final Object? target;

  /// What the method returned, for `@PostAuthorize` (`returnObject`);
  /// `null` before the method has run.
  Object? returnObject;

  /// The element being tested by `@PreFilter` or `@PostFilter`
  /// (`filterObject`).
  Object? filterObject;

  Set<String>? _authorities;

  /// The current user (`authentication`); `null` when there is none.
  Authentication? get authentication => _authentication();

  /// The principal of [authentication] (`principal`), usually a
  /// `UserDetails`.
  Object? get principal => authentication?.principal;

  Set<String> get _held => _authorities ??= AuthorityUtils.authorityListToSet(
    roleHierarchy.getReachableGrantedAuthorities(
      authentication?.authorities ?? const [],
    ),
  );

  /// Whether the user has [authority], written in full
  /// (`SCOPE_read`), after the role hierarchy expanded the user's
  /// authorities. Names are compared exactly (case-sensitive).
  bool hasAuthority(String authority) => _any(
    AuthorityAuthorizationManager<Object?>.hasAuthority(authority).authorities,
  );

  /// Whether the user has one of [authorities], written in full.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty or names one
  /// twice, as Spring refuses them.
  bool hasAnyAuthority(List<String> authorities) => _any(
    AuthorityAuthorizationManager<Object?>.hasAnyAuthority(
      authorities,
    ).authorities,
  );

  /// Whether the user has every one of [authorities], written in full; a
  /// user whose `isAuthenticated` flag is `false` has none.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty.
  bool hasAllAuthorities(List<String> authorities) => _all(
    AllAuthoritiesAuthorizationManager<Object?>.hasAllAuthorities(
      authorities,
    ).authorities,
  );

  /// Whether the user has [role]: `hasRole('ADMIN')` looks for
  /// `ROLE_ADMIN`. As in Spring, a role that already starts with the
  /// prefix has it taken off once, so `hasRole('ROLE_ADMIN')` looks for
  /// `ROLE_ADMIN` too.
  ///
  /// Throws an [ArgumentError] when the role still starts with the prefix
  /// after that (`hasRole('ROLE_ROLE_ADMIN')`).
  bool hasRole(String role) => hasAnyRole([role]);

  /// Whether the user has one of [roles], each with the prefix added
  /// (taken off once first when a role starts with it, as in [hasRole]).
  ///
  /// Throws an [ArgumentError] when [roles] is empty, names a role twice,
  /// or has a role that still starts with the prefix.
  bool hasAnyRole(List<String> roles) => _any(
    AuthorityAuthorizationManager<Object?>.hasAnyRole([
      for (final role in roles)
        if (role.startsWith(defaultRolePrefix))
          role.substring(defaultRolePrefix.length)
        else
          role,
    ], rolePrefix: defaultRolePrefix).authorities,
  );

  /// Whether the user has every one of [roles], each with the prefix
  /// added; a user whose `isAuthenticated` flag is `false` has none.
  ///
  /// Unlike [hasRole], nothing is taken off: as in Spring, a role that
  /// starts with the prefix (`hasAllRoles('ROLE_ADMIN')`) throws an
  /// [ArgumentError], as does an empty list.
  bool hasAllRoles(List<String> roles) => _all(
    AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles(
      roles,
      rolePrefix: defaultRolePrefix,
    ).authorities,
  );

  // Spring's any-of check (AuthoritiesAuthorizationManager): the user's
  // authorities, with the hierarchy, hold one of [names].
  bool _any(List<String> names) => names.any(_held.contains);

  // Spring's all-of check (AllAuthoritiesAuthorizationManager): an
  // authenticated user whose authorities, with the hierarchy, hold every
  // one of [names].
  bool _all(List<String> names) {
    final current = authentication;
    return current != null &&
        current.isAuthenticated &&
        names.every(_held.contains);
  }

  /// Whether the user really logged in (not anonymous).
  bool isAuthenticated() => trustResolver.isAuthenticated(authentication);

  /// Whether the user logged in during this session (not "remember me");
  /// here the same as [isAuthenticated].
  bool isFullyAuthenticated() =>
      trustResolver.isFullyAuthenticated(authentication);

  /// Whether the user is anonymous (has not logged in).
  bool isAnonymous() => trustResolver.isAnonymous(authentication);

  /// Whether the user came back through a "remember me" cookie; always
  /// `false` with the default resolver.
  bool isRememberMe() => trustResolver.isRememberMe(authentication);

  /// `hasPermission(target, permission)` or
  /// `hasPermission(id, type, permission)`, answered by the
  /// [permissionEvaluator]; `false` without a user.
  ///
  /// Throws an [ArgumentError] for any other list of [arguments].
  bool hasPermission(List<Object?> arguments) {
    final authentication = this.authentication;
    if (authentication == null) {
      return false;
    }
    return switch (arguments) {
      [final target, final Object permission] =>
        permissionEvaluator.hasPermission(authentication, target, permission),
      [final id, final String type, final Object permission] =>
        permissionEvaluator.hasPermissionById(
          authentication,
          id,
          type,
          permission,
        ),
      _ => throw ArgumentError(
        'hasPermission takes (target, permission) or (id, type, permission)',
      ),
    };
  }
}

/// The engine behind method security: it parses the expressions of the
/// security annotations and evaluates them for each call.
///
/// The auto-configuration builds it from the optional `RoleHierarchy`,
/// `PermissionEvaluator`, `GrantedAuthorityDefaults` and
/// `EvaluationContextExtension` beans, so applications change its
/// behaviour by declaring those. Declare your own bean of this type only
/// to replace all of it.
///
/// An extension adds names to the expressions (a function, a property,
/// the members of the application's principal class through its
/// `customize`), as it does to the other expressions of the framework. It
/// may not give a name of the root ([reservedNames]): the build refuses a
/// name it sees, and the handler one it finds when it first reads the
/// extensions, which the application's start does
/// ([afterSingletonsInstantiated]).
///
/// Spring (Java): `DefaultMethodSecurityExpressionHandler`.
final class MethodSecurityExpressionHandler
    implements SmartInitializingSingleton {
  /// A handler. [introspector] makes the application's classes (the
  /// arguments) readable in expressions, and [beanFactory] resolves
  /// `@bean` references; without them, those parts of an expression fail.
  /// [extensions] is read the first time an expression needs it
  /// (`lazyEvaluationContextExtensions` gives the beans that way).
  MethodSecurityExpressionHandler({
    this.introspector,
    this.beanFactory,
    this.trustResolver = const AuthenticationTrustResolverImpl(),
    this.roleHierarchy = const NullRoleHierarchy(),
    this.permissionEvaluator = const DenyAllPermissionEvaluator(),
    this.defaultRolePrefix = 'ROLE_',
    this._extensions = const [],
  });

  /// Reads the extensions, so that one that gives a name of
  /// [reservedNames] stops the start: the container calls it once every
  /// singleton is made.
  @override
  void afterSingletonsInstantiated() => extensions;

  /// The names of the root a method security expression reads, which no
  /// extension may give: the root's properties and functions, and `this`.
  static const reservedNames = {
    'authentication',
    'principal',
    'returnObject',
    'filterObject',
    'this',
    'hasRole',
    'hasAnyRole',
    'hasAllRoles',
    'hasAuthority',
    'hasAnyAuthority',
    'hasAllAuthorities',
    'hasPermission',
    'isAuthenticated',
    'isFullyAuthenticated',
    'isAnonymous',
    'isRememberMe',
    'permitAll',
    'denyAll',
  };

  // An extension that gives a name of the root would hide it: Spring
  // Security's `hasRole` could answer differently. The build refuses the
  // names it sees; this refuses the others, which only the extension's
  // properties, functions and root object show.
  static void _refuseShadowing(
    List<EvaluationContextExtension> extensions,
    Introspector described,
  ) {
    for (final extension in extensions) {
      final root = extension.rootObject;
      final introspection = root == null
          ? null
          : described.findIntrospection(root);
      final shadowed = [
        for (final name in reservedNames)
          if (extension.properties.containsKey(name) ||
              extension.functions.containsKey(name) ||
              introspection?.getProperty(name) != null ||
              introspection?.getMethod(name) != null)
            name,
      ];
      if (shadowed.isNotEmpty) {
        throw StateError(
          'The EvaluationContextExtension "${extension.extensionId}" '
          '(${extension.runtimeType}) gives ${shadowed.join(', ')}, '
          "${shadowed.length == 1 ? 'a name' : 'names'} of Spring Security's "
          'method security expressions: an extension must not shadow them. '
          'Rename ${shadowed.length == 1 ? 'it' : 'them'} in the extension.',
        );
      }
    }
  }

  /// Makes the application's classes readable in expressions; `null`
  /// leaves only the security types readable.
  final Introspector? introspector;

  /// Resolves `@bean` references in expressions; `null` makes them
  /// fail.
  final BeanFactory? beanFactory;

  /// Tells anonymous users from real logins.
  final AuthenticationTrustResolver trustResolver;

  /// Adds the authorities implied by the user's roles.
  final RoleHierarchy roleHierarchy;

  /// Answers `hasPermission(...)`.
  final PermissionEvaluator permissionEvaluator;

  /// The prefix `hasRole` adds; `ROLE_` by default.
  final String defaultRolePrefix;

  /// The extensions every evaluation context has, in order: they add names
  /// to the expressions. Spring Security's own
  /// `SecurityEvaluationContextExtension`, which gives other expressions
  /// the names of this root, is left out. Read the first time it is
  /// asked for; throws a [StateError] when an extension gives a name of
  /// [reservedNames].
  late final List<EvaluationContextExtension> extensions = () {
    final extensions = List<EvaluationContextExtension>.unmodifiable([
      for (final extension in _extensions)
        // It gives other expressions the names this root has.
        if (extension is! SecurityEvaluationContextExtension) extension,
    ]);
    _refuseShadowing(extensions, introspector ?? Introspector.shared);
    return extensions;
  }();

  final List<EvaluationContextExtension> _extensions;

  final _parser = SpelExpressionParser();
  final _expressions = <String, Expression>{};

  /// The parsed expression [text], cached after the first call.
  ///
  /// Throws when [text] is not valid SpEL; startup calls it for every
  /// annotation so a broken expression stops the application.
  Expression parse(String text) =>
      _expressions[text] ??= _parser.parseExpression(text);

  /// A new root object for one call on [target]; [authentication] is
  /// called only when an expression needs the user.
  MethodSecurityExpressionRoot createRoot(
    Authentication? Function() authentication, {
    Object? target,
  }) => MethodSecurityExpressionRoot(
    authentication,
    trustResolver: trustResolver,
    roleHierarchy: roleHierarchy,
    permissionEvaluator: permissionEvaluator,
    defaultRolePrefix: defaultRolePrefix,
    target: target,
  );

  /// A new evaluation context for [root] in which the arguments [args] of
  /// [signature] are variables: by name (`#order`) and by position (`#p0`,
  /// `#a0`). The [extensions] are applied to it.
  StandardEvaluationContext createEvaluationContext(
    MethodSecurityExpressionRoot root,
    MethodSignature signature,
    List<Object?> args,
  ) {
    final context = StandardEvaluationContext(root)
      ..addPropertyAccessor(const _SecurityPropertyAccessor())
      ..addMethodResolver(const _RootMethodResolver());
    final described = introspector ?? Introspector.shared;
    context
      ..addPropertyAccessor(
        IntrospectionPropertyAccessor(described, checkRead: _refuseFuture),
      )
      ..addMethodResolver(IntrospectionMethodResolver(described));
    if (beanFactory case final factory?) {
      context.beanResolver = BeanFactoryResolver(factory);
    }
    for (var i = 0; i < args.length; i++) {
      context
        ..setVariable('p$i', args[i])
        ..setVariable('a$i', args[i]);
      if (i < signature.parameterNames.length) {
        context.setVariable(signature.parameterNames[i], args[i]);
      }
    }
    applyEvaluationContextExtensions(context, extensions);
    // First, so it also covers the resolvers the extensions added.
    context.methodResolvers.insert(0, _SynchronousMethodResolver(described));
    // What no resolver gave: an argument, or an element of one.
    context.equalityOperandCheck = _refuseFutureOperand;
    return context;
  }

  /// Adds to [context], made for the expressions of something other than
  /// method security (the SpEL of a repository query), what a security
  /// expression reads the user with: the members of a
  /// [MethodSecurityExpressionRoot] (`principal`, `authentication`,
  /// `hasRole(...)` and the other functions) and the properties of
  /// authentications, users and authorities.
  ///
  /// `SecurityEvaluationContextExtension` calls it for the root it gives
  /// the queries; [createEvaluationContext] gives method security the same.
  void customizeEvaluationContext(StandardEvaluationContext context) {
    context
      ..addPropertyAccessor(const _SecurityPropertyAccessor())
      ..addMethodResolver(const _RootMethodResolver());
  }

  /// Evaluates the expression [text] of a security annotation for one call
  /// of [signature] with the arguments [args], on [root], and returns its
  /// `bool`.
  ///
  /// With [compiled], the function the build wrote for the expression (or
  /// one written by hand: the compiled form of [text]), it calls that
  /// function, which reads `returnObject`, `filterObject` and `this` from
  /// [root]. When there is none, or when the function throws or
  /// gives no `bool`, the interpreter evaluates [text] in the context
  /// [context] gives (a new one by default), and its value or its error is
  /// the answer, as [evaluate] gives them: what the expression called
  /// before the failure is called again then, as in Spring's mixed compiler
  /// mode. So the compiled and the interpreted expression grant, deny and
  /// fail alike.
  bool evaluateCall(
    String text,
    CompiledExpressionFunction? compiled,
    MethodSecurityExpressionRoot root,
    MethodSignature signature,
    List<Object?> args, {
    StandardEvaluationContext Function()? context,
  }) {
    // Made once for the call: for the properties of a value whose type the
    // build did not know (`principal.username`), and for the interpreter.
    StandardEvaluationContext? made;
    StandardEvaluationContext interpreterContext() => made ??=
        context?.call() ?? createEvaluationContext(root, signature, args);
    if (compiled != null && _parser.configuration.allowsCompiledExpressions) {
      try {
        if (compiled(
              SpelInput(
                args,
                root: root,
                result: root.returnObject,
                element: root.filterObject,
                target: root.target,
                beans: beanFactory,
                extensions: extensions,
                properties: SpelInput.readingThrough(interpreterContext),
              ),
            )
            case final bool granted) {
          return granted;
        }
      } on Object {
        // The interpreter's answer, below: its value or its error.
      }
    }
    return evaluate(text, interpreterContext());
  }

  /// Evaluates the expression [text] in [context] and returns its `bool`.
  ///
  /// A broken expression must never let a call through: any error while
  /// evaluating, or a result that is not a `bool`, throws an
  /// [ArgumentError] naming the expression. An [AuthenticationException]
  /// (no user at all) is thrown as it is.
  bool evaluate(String text, StandardEvaluationContext context) {
    final Object? value;
    try {
      value = parse(text).getValue(context);
    } on AuthenticationException {
      rethrow;
    } on Object catch (e) {
      throw ArgumentError("Failed to evaluate expression '$text': $e");
    }
    if (value is! bool) {
      throw ArgumentError(
        "Expression '$text' must be a boolean, it gave ${value.runtimeType}",
      );
    }
    return value;
  }
}

// An expression runs synchronously, so a Future in it is never its value:
// `this.isOwner(#id) != false` would hold for everyone.
Never _futureRefused(String member) => throw AccessException(
  "'$member' is asynchronous: a security expression cannot wait for a "
  'Future, so the call is refused. Use a synchronous method, or check it '
  'in the method body.',
);

void _refuseFuture(Object? value, String name) {
  if (value is Future) {
    _futureRefused(name);
  }
}

// A Future in an operand of `==` or `!=`, also inside a collection.
void _refuseFutureOperand(Object? value) {
  final seen = Set<Object>.identity();
  final pending = <Object?>[value];
  while (pending.isNotEmpty) {
    final next = pending.removeLast();
    if (next is Future) {
      _futureRefused('A compared value');
    }
    if (next is Iterable && seen.add(next)) {
      pending.addAll(next);
    } else if (next is Map && seen.add(next)) {
      pending
        ..addAll(next.keys)
        ..addAll(next.values);
    }
  }
}

// Asks the resolvers after it, and refuses a method that gives a Future: one
// described as asynchronous is not even called (on a repository or a client
// that would be a query or a request made for a call about to be refused).
final class _SynchronousMethodResolver implements MethodResolver {
  const _SynchronousMethodResolver(this.introspector);

  final Introspector introspector;

  @override
  MethodExecutor? resolve(
    EvaluationContext context,
    Object target,
    String name,
    List<Object?> arguments,
  ) {
    if (introspector.findIntrospection(target)?.getMethod(name)?.isFuture ??
        false) {
      _futureRefused(name);
    }
    for (final later
        in context.methodResolvers
            .skipWhile((resolver) => !identical(resolver, this))
            .skip(1)) {
      if (later.resolve(context, target, name, arguments)
          case final executor?) {
        return (context, target, args) {
          final value = executor(context, target, args);
          _refuseFuture(value, name);
          return value;
        };
      }
    }
    return null;
  }
}

// The root's methods: hasRole(...), hasPermission(...), ... Each takes the
// arguments of its Spring signature only: `hasRole('A', 'B')` or
// `isAuthenticated('x')` is an error that fails the call, as in Spring,
// where no such method exists.
final class _RootMethodResolver implements MethodResolver {
  const _RootMethodResolver();

  // The names of a varargs method (`hasAnyRole('A', 'B')`), also as one
  // list (`hasAnyRole({'A', 'B'})`).
  static List<String> _strings(String method, List<Object?> args) => [
    for (final arg in args)
      if (arg is String)
        arg
      else if (arg is Iterable)
        ...arg.map((a) => '$a')
      else
        throw ArgumentError(
          '$method expects role or authority names, got $arg',
        ),
  ];

  // The one name of `hasRole('A')` and `hasAuthority('A')`.
  static String _single(String method, List<Object?> args) => switch (args) {
    [final String name] => name,
    _ => throw ArgumentError('$method takes one name, got $args'),
  };

  static void _none(String method, List<Object?> args) {
    if (args.isNotEmpty) {
      throw ArgumentError('$method takes no arguments, got $args');
    }
  }

  @override
  MethodExecutor? resolve(
    EvaluationContext context,
    Object target,
    String name,
    List<Object?> arguments,
  ) {
    if (target is! MethodSecurityExpressionRoot) {
      return null;
    }
    MethodSecurityExpressionRoot root(Object target) =>
        target as MethodSecurityExpressionRoot;
    return switch (name) {
      'hasRole' => (_, t, args) => root(t).hasRole(_single(name, args)),
      'hasAnyRole' => (_, t, args) => root(t).hasAnyRole(_strings(name, args)),
      'hasAllRoles' => (_, t, args) => root(
        t,
      ).hasAllRoles(_strings(name, args)),
      'hasAuthority' => (_, t, args) => root(
        t,
      ).hasAuthority(_single(name, args)),
      'hasAnyAuthority' => (_, t, args) => root(
        t,
      ).hasAnyAuthority(_strings(name, args)),
      'hasAllAuthorities' => (_, t, args) => root(
        t,
      ).hasAllAuthorities(_strings(name, args)),
      'isAuthenticated' => (_, t, args) {
        _none(name, args);
        return root(t).isAuthenticated();
      },
      'isFullyAuthenticated' => (_, t, args) {
        _none(name, args);
        return root(t).isFullyAuthenticated();
      },
      'isAnonymous' => (_, t, args) {
        _none(name, args);
        return root(t).isAnonymous();
      },
      'isRememberMe' => (_, t, args) {
        _none(name, args);
        return root(t).isRememberMe();
      },
      'permitAll' => (_, _, args) {
        _none(name, args);
        return true;
      },
      'denyAll' => (_, _, args) {
        _none(name, args);
        return false;
      },
      'hasPermission' => (_, t, args) => root(t).hasPermission(args),
      _ => null,
    };
  }
}

// Properties of the root, of authentications, users and authorities.
// Passwords and credentials are not readable from expressions.
final class _SecurityPropertyAccessor implements PropertyAccessor {
  const _SecurityPropertyAccessor();

  static final _missing = Object();

  static Object? _read(Object target, String name) => switch (target) {
    MethodSecurityExpressionRoot() => switch (name) {
      'principal' => target.principal,
      'authentication' => target.authentication,
      'returnObject' => target.returnObject,
      'filterObject' => target.filterObject,
      'this' => target.target,
      'permitAll' => true,
      'denyAll' => false,
      _ => _missing,
    },
    Authentication() => switch (name) {
      'name' => target.name,
      'principal' => target.principal,
      'authorities' => target.authorities,
      'details' => target.details,
      'authenticated' || 'isAuthenticated' => target.isAuthenticated,
      _ => _missing,
    },
    UserDetails() => switch (name) {
      'username' => target.username,
      'authorities' => target.authorities,
      'enabled' || 'isEnabled' => target.isEnabled,
      'accountNonExpired' => target.isAccountNonExpired,
      'accountNonLocked' => target.isAccountNonLocked,
      'credentialsNonExpired' => target.isCredentialsNonExpired,
      _ => _missing,
    },
    GrantedAuthority() => name == 'authority' ? target.authority : _missing,
    _ => _missing,
  };

  @override
  bool canRead(EvaluationContext context, Object target, String name) =>
      !identical(_read(target, name), _missing);

  @override
  Object? read(EvaluationContext context, Object target, String name) =>
      _read(target, name);

  @override
  bool canWrite(EvaluationContext context, Object target, String name) => false;

  @override
  void write(
    EvaluationContext context,
    Object target,
    String name,
    Object? newValue,
  ) => throw UnsupportedError('Security expressions cannot assign $name');
}
