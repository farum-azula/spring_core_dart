import 'dart:async';
import 'dart:collection';

import 'package:spring_boot_dart/spring_boot_dart.dart';
// Framework metadata of the expression roots, which spring_core_dart does
// not export.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/spel_members.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// Who a request is counted as: a [kind] (`ip`, `user`, ...) and its
/// [value].
final class RateLimitSubject {
  /// A subject of the [kind] with [value].
  const RateLimitSubject(this.kind, this.value);

  /// The client's address.
  const RateLimitSubject.address(this.value) : kind = addressKind;

  /// The authenticated user of the name [value].
  const RateLimitSubject.user(this.value) : kind = 'user';

  /// The kind of an address: the one whose values are hashed with
  /// `spring.web.rate-limit.hash-addresses`.
  static const addressKind = 'ip';

  /// What the value is: `ip`, `user`, or what a resolver calls its own.
  final String kind;

  /// The address, the user's name, the value of an expression.
  final String value;

  /// Whether the value is an address.
  bool get isAddress => kind == addressKind;
}

/// A request as the key resolvers see it: the request and the client's
/// address, worked out once.
final class RateLimitRequest {
  /// The [request], whose address `address` gives when it is asked for.
  RateLimitRequest(this.request, {required this._address});

  /// The request.
  final ServerHttpRequest request;

  final String? Function() _address;

  /// The client's address (`ClientAddressResolver`); `null` when the
  /// server does not know it.
  late final String? address = _address();

  /// The authenticated user; `null` before authentication and for an
  /// anonymous request.
  Principal? get principal => request.principal;
}

/// Turns the `key` of a rule into who a request is counted as: the
/// extension point for keys.
///
/// The resolvers are asked in order ([supports]); the first that knows a
/// key resolves it. The application's beans come first, then the
/// built-in ones: `ip` ([AddressRateLimitKeyResolver]), `user`
/// ([UserRateLimitKeyResolver]) and `#{...}`
/// ([ExpressionRateLimitKeyResolver]).
///
/// ```dart
/// // `key: tenant` counts all users of a tenant together.
/// @Component()
/// class TenantKeyResolver implements RateLimitKeyResolver {
///   @override
///   bool supports(String key) => key == 'tenant';
///
///   @override
///   bool beforeAuthentication(String key) => true; // reads a header only
///
///   @override
///   RateLimitSubject? resolve(String key, RateLimitRequest request) =>
///       switch (request.request.headers['X-Tenant']) {
///         final tenant? => RateLimitSubject('tenant', tenant),
///         null => null, // counted by address
///       };
/// }
/// ```
///
/// Spring (Java): Spring Cloud Gateway's `KeyResolver`.
abstract interface class RateLimitKeyResolver {
  /// Whether this resolver knows the rule key [key].
  bool supports(String key);

  /// Whether [key] can be resolved before the request is authenticated:
  /// its rules then refuse a request before any authentication work. A
  /// key that reads the user answers `false`; its rules run right after
  /// the security filters.
  bool beforeAuthentication(String key);

  /// Who [request] is counted as under [key]; `null` to count it by the
  /// client's address. Throws a [RateLimitKeyException] when the key
  /// itself is at fault, whatever the request.
  FutureOr<RateLimitSubject?> resolve(String key, RateLimitRequest request);
}

/// The error of a rule key that cannot give a value because of how it is
/// written, not because of the request: an expression that reads a
/// property nothing has.
///
/// A [RateLimitKeyResolver] throws it from `resolve`. The limiter then
/// counts the request by the client's address, as for a key without a
/// value, and says so once per rule at WARN on `spring.web.ratelimit`: a
/// rule that silently counts by something else than it says is a limit
/// nobody has. A value that is only missing in one request (a header the
/// client did not send, no user) is no error: `resolve` answers `null`.
///
/// ```dart
/// @override
/// RateLimitSubject? resolve(String key, RateLimitRequest request) =>
///     throw const RateLimitKeyException('no tenant table is configured');
/// ```
final class RateLimitKeyException implements Exception {
  /// A key at fault for the reason [message], which must not hold a
  /// value of the request: it is logged.
  const RateLimitKeyException(this.message);

  /// What is wrong with the key.
  final String message;

  @override
  String toString() => 'RateLimitKeyException: $message';
}

/// The key `ip`: the client's address ([RateLimitRequest.address]),
/// before authentication.
final class AddressRateLimitKeyResolver implements RateLimitKeyResolver {
  /// The resolver.
  const AddressRateLimitKeyResolver();

  /// The key it resolves.
  static const key = 'ip';

  @override
  bool supports(String key) => key == AddressRateLimitKeyResolver.key;

  @override
  bool beforeAuthentication(String key) => true;

  @override
  RateLimitSubject? resolve(String key, RateLimitRequest request) => null;
}

/// The key `user`, the default: the authenticated user's name
/// (`request.principal`, which the security starter sets), else the
/// client's address. After authentication.
final class UserRateLimitKeyResolver implements RateLimitKeyResolver {
  /// The resolver.
  const UserRateLimitKeyResolver();

  /// The key it resolves.
  static const key = 'user';

  @override
  bool supports(String key) => key == UserRateLimitKeyResolver.key;

  @override
  bool beforeAuthentication(String key) => false;

  @override
  RateLimitSubject? resolve(String key, RateLimitRequest request) =>
      switch (request.principal?.name) {
        final name? when name.isNotEmpty => RateLimitSubject.user(name),
        _ => null,
      };
}

/// A key written as a SpEL expression in `#{...}`, after authentication.
///
/// The expression reads the names of [RateLimitKeyRoot]: `request` (its
/// `path`, `method`, `remoteAddress`, `headers`), `headers` (a map of the
/// request's headers, whose names are found in any case, as HTTP has
/// them), `principal` and `authentication` (the authenticated user, `null`
/// without one: write `authentication?.name`), `address` (the client's
/// address), `method` and `path`; properties of `@Introspected` classes
/// can be read. The application's `EvaluationContextExtension` beans add
/// their names, as everywhere SpEL is evaluated: with Spring Security's,
/// `#{hasRole('ADMIN') ? 'admin' : authentication.name}`. An extension
/// cannot change what the names of the root mean: they are the request's.
///
/// A result of `null` or an empty text, and an expression that fails on
/// a missing value (a header the request does not have, no user), count
/// the request by its address: that is what a key without a value means.
/// An expression that fails for another reason (it reads a property or
/// calls a method that does not exist) throws a [RateLimitKeyException]:
/// the request is counted by its address too, and the limiter warns once
/// for the rule.
///
/// A rule may carry the key's compiled form too
/// (`RateLimitRule.compiledKey`), which [resolveCompiled] runs instead of
/// interpreting the text; when it throws, the text is interpreted, and
/// what the interpreter answers is final. The build compiles the key of a
/// `@RateLimiter` on a controller's handler ([rateLimitKeyExpressions]),
/// and [compiledKey] makes the rule's compiled key of it.
///
/// ```yaml
/// key: "#{request.headers['X-Api-Key']}"
/// ```
///
/// ```dart
/// @RateLimiter('10/1m', key: '#{authentication.name}')
/// ```
final class ExpressionRateLimitKeyResolver implements RateLimitKeyResolver {
  /// A resolver whose expressions read `@Introspected` classes through
  /// [introspector] and the names [extensions] add.
  ExpressionRateLimitKeyResolver({
    Introspector? introspector,
    this.extensions = const [],
  }) : _introspector = introspector ?? Introspector.shared;

  static const _log = SpringLog('spring.web.ratelimit');

  /// The extensions applied to every evaluation, in order.
  final List<EvaluationContextExtension> extensions;

  final Introspector _introspector;
  final _parser = SpelExpressionParser();
  final _expressions = <String, Expression>{};

  @override
  bool supports(String key) => key.contains('#{');

  @override
  bool beforeAuthentication(String key) => false;

  Expression _expression(String key) => _expressions[key] ??=
      key.startsWith('#{') && key.endsWith('}') && key.indexOf('#{', 2) < 0
      ? _parser.parseExpression(key.substring(2, key.length - 1))
      : _parser.parseExpression(key, ParserContext.template);

  /// Parses [key] now, so that a rule with a malformed expression stops
  /// the start. Throws the parser's error.
  void validate(String key) => _expression(key);

  /// The compiled form of [key] (see [resolveCompiled]) made of the
  /// expressions the build compiled, which [find] gives by their text (a
  /// `#{...}` part without its delimiters): the function of the expression
  /// when [key] is one `#{...}`; for a template, a function that joins its
  /// text and the value of each part as the interpreter does (a `null`
  /// part adds nothing; a value other than a `String`, an `int` or a `bool`
  /// throws, so that the interpreter, which converts it, answers). `null`
  /// when a part has no compiled form: the key is interpreted. Throws the
  /// parser's error for a malformed [key].
  ///
  /// ```dart
  /// // @RateLimiter('10/1m', key: '#{path}:#{authentication?.name}')
  /// final compiled = resolver.compiledKey(
  ///   annotation.key!,
  ///   (expression) =>
  ///       method.compiledExpression(RateLimiter, 'key', expression),
  /// );
  /// ```
  CompiledExpressionFunction? compiledKey(
    String key,
    CompiledExpression? Function(String expression) find,
  ) {
    final parsed = _expression(key);
    if (parsed is! CompositeStringExpression) {
      return find(parsed.expressionString.trim())?.evaluate;
    }
    final parts = <(String?, CompiledExpressionFunction?)>[];
    for (final part in parsed.parts) {
      if (part is LiteralExpression) {
        parts.add((part.expressionString, null));
        continue;
      }
      final compiled = find(part.expressionString.trim());
      if (compiled == null) {
        return null;
      }
      parts.add((null, compiled.evaluate));
    }
    return (input) {
      final text = StringBuffer();
      for (final (literal, compiled) in parts) {
        if (literal != null) {
          text.write(literal);
          continue;
        }
        switch (compiled!(input)) {
          case null:
            break;
          case final String value:
            text.write(value);
          case final int value:
            text.write(value);
          case final bool value:
            text.write(value);
          case final value:
            throw StateError(
              'A ${value.runtimeType} in a template key: converted by the '
              'interpreter.',
            );
        }
      }
      return text.toString();
    };
  }

  @override
  RateLimitSubject? resolve(String key, RateLimitRequest request) =>
      _interpret(key, RateLimitKeyRoot(request));

  /// Who [request] is counted as under [key], whose compiled form is
  /// [compiled]: a function of a `SpelInput` whose root is the request's
  /// [RateLimitKeyRoot] and whose extensions are [extensions]. When it
  /// throws or gives a `Future`, [key] is interpreted, and what the
  /// interpreter answers (a value, no value, a [RateLimitKeyException]) is
  /// final.
  RateLimitSubject? resolveCompiled(
    String key,
    CompiledExpressionFunction compiled,
    RateLimitRequest request,
  ) {
    final root = RateLimitKeyRoot(request);
    // Made once: for the properties of a value whose type the build did not
    // know, and for the interpreter.
    StandardEvaluationContext? made;
    StandardEvaluationContext context() => made ??= _context(root);
    Object? value;
    try {
      value = compiled(
        SpelInput(
          const [],
          root: root,
          extensions: extensions,
          properties: SpelInput.readingThrough(context),
        ),
      );
    } on Object {
      return _interpret(key, root, context());
    }
    // A value still to come is no key the compiled form gives: the
    // interpreter's answer, as when it throws.
    if (value is Future) {
      return _interpret(key, root, context());
    }
    return _subject(value);
  }

  StandardEvaluationContext _context(RateLimitKeyRoot root) {
    final context = StandardEvaluationContext(root)
      ..addPropertyAccessor(_rootAccessor)
      ..addPropertyAccessor(_requestAccessor)
      ..addPropertyAccessor(_principalAccessor)
      ..addPropertyAccessor(IntrospectionPropertyAccessor(_introspector));
    applyEvaluationContextExtensions(
      context,
      extensions,
      rootNames: RateLimitKeyRoot.names,
    );
    return context;
  }

  RateLimitSubject? _interpret(
    String key,
    RateLimitKeyRoot root, [
    StandardEvaluationContext? made,
  ]) {
    final context = made ?? _context(root);
    Object? value;
    try {
      value = _expression(key).getValue(context);
    } on SpelEvaluationException catch (error) {
      if (!_missingValue.contains(error.messageCode) &&
          !_missingHeader(error)) {
        throw RateLimitKeyException(_reason(error));
      }
      // The value of the key is not logged: it may name a user.
      _log.debug(
        () =>
            'A rate limit key expression gave no value '
            '(${error.messageCode.name}): counted by address',
      );
      return null;
    } on Object catch (error) {
      throw RateLimitKeyException('${error.runtimeType}');
    }
    return _subject(value);
  }

  static RateLimitSubject? _subject(Object? value) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? null : RateLimitSubject('key', text);
  }

  // The failures of a request without the value: something is read from
  // a null. Every other failure is the expression's own.
  static const Set<SpelMessage> _missingValue = {
    SpelMessage.propertyOrFieldNotReadableOnNull,
    SpelMessage.methodCallOnNullObjectNotAllowed,
    SpelMessage.cannotIndexIntoNullValue,
  };

  // `headers.name` of a header the request does not have: a map has no
  // property of a key it does not hold. The request is without the
  // value, as with `headers['name']`; the expression is not at fault.
  static bool _missingHeader(SpelEvaluationException error) =>
      error.messageCode == SpelMessage.propertyOrFieldNotReadable &&
      error.inserts.lastOrNull == _Headers;

  // The failures whose message names only what the expression names (a
  // property, a method, a type): safe to log. Of the others only the
  // code is given, as their message may quote a value of the request.
  static const Set<SpelMessage> _named = {
    SpelMessage.propertyOrFieldNotReadable,
    SpelMessage.methodNotFound,
    SpelMessage.functionNotDefined,
    SpelMessage.typeNotFound,
    SpelMessage.indexingNotSupportedForType,
  };

  static String _reason(SpelEvaluationException error) =>
      _named.contains(error.messageCode)
      ? error.simpleMessage
      : error.messageCode.name;

  static final _rootAccessor = FunctionPropertyAccessor<RateLimitKeyRoot>(
    getters: {
      'request': (root) => root.request,
      'headers': (root) => root.headers,
      'principal': (root) => root.principal,
      'authentication': (root) => root.authentication,
      'address': (root) => root.address,
      'method': (root) => root.method,
      'path': (root) => root.path,
    },
  );

  static final _requestAccessor = FunctionPropertyAccessor<ServerHttpRequest>(
    getters: {
      'path': (request) => request.path,
      'method': (request) => request.method.value,
      'remoteAddress': (request) => request.remoteAddress,
      'principal': (request) => request.principal,
      'headers': (request) => _Headers(request.headers),
    },
  );

  static final _principalAccessor = FunctionPropertyAccessor<Principal>(
    getters: {'name': (principal) => principal.name},
  );
}

/// How the build compiles the `#{...}` of a `@RateLimiter`'s `key` on a
/// controller's handler (or its class): a template of expressions about
/// the request, whose root is a [RateLimitKeyRoot], with the names of the
/// application's `EvaluationContextExtension` beans, which never change
/// what the root's names mean. The method's arguments are not variables:
/// the key is resolved before they are bound.
///
/// The generator reads it; the compiled expressions go into the
/// `IntrospectedMethod` of the handler, where the rate limiter finds them
/// ([ExpressionRateLimitKeyResolver.compiledKey]).
const SpelAttribute rateLimitKeyExpressions = SpelAttribute(
  root: RateLimitKeyRoot,
  arguments: false,
  form: SpelForm.template,
  extendedBy: [EvaluationContextExtension],
  keepRootNames: true,
);

/// What the expression of a `#{...}` rate limit key reads: the root
/// object of its evaluation, and of the `SpelInput` of its compiled form.
///
/// The build compiles a read of `headers`, `principal`, `authentication`,
/// `address`, `method` and `path` through the class; `request` and what is
/// read on it are interpreted (the interpreter reads the request's
/// `method` as its text and its `headers` as a map).
///
/// ```dart
/// RateLimitRule(
///   name: 'api',
///   limit: RateLimit.parse('100/1m'),
///   key: "#{headers['X-Api-Key']}",
///   compiledKey: (input) =>
///       (input.root! as RateLimitKeyRoot).headers['X-Api-Key'],
/// );
/// ```
@SpelMembers(
  compiled: {
    'headers',
    'principal',
    'authentication',
    'address',
    'method',
    'path',
  },
  interpreted: {'request'},
)
final class RateLimitKeyRoot {
  /// The root of an expression about [_request].
  RateLimitKeyRoot(this._request);

  /// The names an expression reads on it, which no
  /// `EvaluationContextExtension` gives instead.
  static const names = {
    'request',
    'headers',
    'principal',
    'authentication',
    'address',
    'method',
    'path',
  };

  final RateLimitRequest _request;

  /// The request.
  ServerHttpRequest get request => _request.request;

  /// The request's headers, whose names are found in any case.
  late final Map<String, String> headers = _Headers(_request.request.headers);

  /// The authenticated user; `null` before authentication and for an
  /// anonymous request.
  Principal? get principal => _request.principal;

  /// The authenticated user, as [principal].
  Principal? get authentication => _request.principal;

  /// The client's address; `null` when the server does not know it.
  String? get address => _request.address;

  /// The request's method (`GET`).
  String get method => _request.request.method.value;

  /// The request's path.
  String get path => _request.request.path;
}

// The headers of a request as the map an expression reads: a name is
// found in any case (`headers['X-Api-Key']`, `headers['x-api-key']`),
// as HTTP header names are, and also as a property (`headers.host`).
final class _Headers extends UnmodifiableMapBase<String, String> {
  _Headers(this._headers);

  final HttpHeaders _headers;

  @override
  Iterable<String> get keys => _headers.names;

  @override
  String? operator [](Object? key) => key is String ? _headers[key] : null;

  @override
  bool containsKey(Object? key) => key is String && _headers.contains(key);
}
