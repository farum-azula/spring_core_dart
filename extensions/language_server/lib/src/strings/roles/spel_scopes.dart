import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:dart_spring_language_server/src/index/dart_types.dart';
import 'package:dart_spring_language_server/src/strings/roles/security_expressions.dart';
import 'package:dart_spring_language_server/src/strings/spel_paths.dart';

/// The method an expression is written on, as the types of its values.
final class SpelMethod {
  /// [method] (`null` on a class) of [file], read through [types];
  /// [annotation] holds the expression.
  SpelMethod(this.types, this.file, this.node, this.method, this.annotation);

  /// The type resolution.
  final DartTypes types;

  /// The file.
  final DartFile file;

  /// The string the expression is in.
  final AstNode node;

  /// The method, when the expression is on one.
  final MethodDeclaration? method;

  /// The annotation holding the expression.
  final Annotation? annotation;

  late final Map<String, TypeRef?> _typeParameters = {
    for (final parameter
        in method?.typeParameters?.typeParameters ?? const <TypeParameter>[])
      parameter.name.lexeme: null,
    ..._classTypeParameters(),
  };

  Map<String, TypeRef?> _classTypeParameters() {
    final list = switch (node.thisOrAncestorOfType<CompilationUnitMember>()) {
      final ClassDeclaration c => c.namePart.typeParameters,
      final MixinDeclaration m => m.typeParameters,
      _ => null,
    };
    return {
      for (final parameter in list?.typeParameters ?? const <TypeParameter>[])
        parameter.name.lexeme: null,
    };
  }

  /// The parameters of the method.
  List<FormalParameter> get parameters =>
      method?.parameters?.parameters.toList() ?? const [];

  /// The type of [parameter], awaited.
  TypeRef? typeOf(FormalParameter parameter) =>
      types.refOf(parameter.type, file, _typeParameters);

  /// The class the method is in.
  TypeRef? get enclosing => types.enclosing(node, file);

  /// What the method gives, awaited.
  TypeRef? get returned => types.awaited(
    types.refOf(method?.returnType, file, _typeParameters),
  );

  /// The element a filter expression runs on: of the return value for
  /// `@PostFilter`; of the `filterTarget` parameter, or the only collection
  /// parameter, for `@PreFilter`.
  TypeRef? get filtered {
    final annotation = this.annotation;
    if (annotation == null || annotationName(annotation) != 'PreFilter') {
      return types.elementOf(returned);
    }
    final target = stringValue(namedArgument(annotation, 'filterTarget'));
    final candidates = [
      for (final parameter in parameters)
        if (target != null && target.isNotEmpty
            ? parameter.name?.lexeme == target
            : types.isCollection(typeOf(parameter)))
          parameter,
    ];
    return candidates.length == 1
        ? types.elementOf(typeOf(candidates.single))
        : null;
  }

  /// The variables of the method's arguments: by name, `#p0` and `#a0`.
  Map<String, TypeRef?> get argumentVariables => {
    for (final (index, parameter) in parameters.indexed) ...{
      'p$index': typeOf(parameter),
      'a$index': typeOf(parameter),
      ?parameter.name?.lexeme: typeOf(parameter),
    },
  };
}

/// What one value of an expression's scope is, for a method.
typedef SpelValue = TypeRef? Function(SpelMethod method);

TypeRef? _enclosing(SpelMethod method) => method.enclosing;
TypeRef? _returned(SpelMethod method) => method.returned;
TypeRef? _filtered(SpelMethod method) => method.filtered;

/// The values of the root of a method security expression.
const Map<String, SpelValue> securityRootValues = {
  'this': _enclosing,
  'returnObject': _returned,
  'filterObject': _filtered,
};

/// The values of the root map of a cache expression.
const Map<String, SpelValue> cacheRootValues = {'target': _enclosing};

/// The variables a cache expression has besides the arguments.
const Map<String, SpelValue> cacheVariables = {'result': _returned};

/// The environment of an expression on [method].
SpelEnv spelEnvOf(
  SpelMethod method, {
  Map<String, SpelValue> rootValues = const {},
  Map<String, SpelValue> variables = const {},
  bool arguments = true,
}) => SpelEnv(
  variables: {
    if (arguments) ...method.argumentVariables,
    for (final MapEntry(:key, :value) in variables.entries) key: value(method),
  },
  rootValues: {
    for (final MapEntry(:key, :value) in rootValues.entries) key: value(method),
  },
);

/// How an argument holds SpEL.
enum SpelForm {
  /// The whole string is one expression.
  expression,

  /// Text with `#{...}` expressions in it.
  template,

  /// One expression, or a `#{...}` template when it starts with `#{`; it
  /// may hold `${...}` placeholders, replaced first
  /// (`@ConditionalOnExpression`).
  expressionOrTemplate,
}

/// What an expression of a [SpelSite] can read at run time.
final class SpelSiteScope {
  /// A scope with the root [names], whose [memberTypes] say what their
  /// members are.
  const SpelSiteScope({
    this.names = const {},
    this.memberTypes = const {},
    this.parameters = false,
    this.closedVariables = false,
    this.extensible = false,
    this.checkedMembers = const {},
  });

  /// The names of the root; empty when the root is open (beans).
  final Map<String, SecurityName> names;

  /// The members of the [SecurityName.memberType]s, for completion.
  final Map<String, Map<String, String?>> memberTypes;

  /// Whether the method's parameters are variables.
  final bool parameters;

  /// Whether a variable outside the known ones is reported: nothing can
  /// add one to this scope's context.
  final bool closedVariables;

  /// Whether the names the application's `EvaluationContextExtension`
  /// beans give are names of the root too (`SpelExtensionNames`).
  final bool extensible;

  /// The [memberTypes] whose members are all an expression can read on
  /// them, as the build knows them: another member is reported. The
  /// others (a principal of any type, what the interpreter reads on the
  /// request) are only completed.
  final Set<String> checkedMembers;
}

/// Where a [SpelSite] is: what the declaration that carries its
/// annotation, or the declarations around it, are annotated with. One
/// annotation reads its arguments in another language on a bot's handler
/// than on a controller's (`@RateLimiter`'s key), as the build's parts
/// declare it (`SpelAttributeIn`).
abstract interface class SpelPlacement {
  /// Whether [annotation], where it is written, is in this place.
  bool holds(Annotation annotation);
}

bool _annotatedWith(NodeList<Annotation>? metadata, Set<String> names) =>
    metadata?.any((annotation) => names.contains(annotationName(annotation))) ??
    false;

/// A method annotated with one of [annotations], or in a class that is,
/// and a class that is or has such a method: a handler of a kind.
final class HandlerPlacement implements SpelPlacement {
  /// The handlers annotated with one of [annotations].
  const HandlerPlacement(this.annotations);

  /// The annotations of the handlers or of their classes.
  final Set<String> annotations;

  @override
  bool holds(Annotation annotation) => switch (annotation.parent) {
    final MethodDeclaration method =>
      _annotatedWith(method.metadata, annotations) ||
          _annotatedWith(
            method.thisOrAncestorOfType<ClassDeclaration>()?.metadata,
            annotations,
          ),
    final ClassDeclaration type =>
      _annotatedWith(type.metadata, annotations) ||
          type.body.members.whereType<MethodDeclaration>().any(
            (method) => _annotatedWith(method.metadata, annotations),
          ),
    _ => false,
  };
}

/// A class annotated with one of [annotations]: the annotation is on the
/// class itself, not on one of its methods.
final class ClassPlacement implements SpelPlacement {
  /// The classes annotated with one of [annotations].
  const ClassPlacement(this.annotations);

  /// The annotations of the class.
  final Set<String> annotations;

  @override
  bool holds(Annotation annotation) => switch (annotation.parent) {
    final ClassDeclaration type => _annotatedWith(type.metadata, annotations),
    _ => false,
  };
}

/// One annotation (or call) whose arguments the framework evaluates.
final class SpelSite {
  /// The [arguments] of [callee] (`'0'` for the first positional one, else
  /// the name), read in [form] over [scope]; only where [placement] holds
  /// when there is one.
  const SpelSite(
    this.callee,
    this.arguments,
    this.form,
    this.scope, {
    this.placement,
  });

  /// The annotation or constructor, or `Type.method`.
  final String callee;

  /// The arguments that hold SpEL.
  final Set<String> arguments;

  /// How they hold it.
  final SpelForm form;

  /// What they can read.
  final SpelSiteScope scope;

  /// Where the site is; `null`: wherever [callee] is written.
  final SpelPlacement? placement;

  /// Whether the site is the one of an argument of [annotation] (`null`
  /// for a call or a `super(...)` of a composed annotation).
  bool appliesTo(Annotation? annotation) => switch (placement) {
    null => true,
    final placement => annotation != null && placement.holds(annotation),
  };
}

/// The root of a `CallTemplates` expression: a method security root with
/// no target, return value or filtered element.
final Map<String, SecurityName> _callTemplateNames = {
  for (final MapEntry(:key, :value) in securityNames.entries)
    if (!const {'this', 'returnObject', 'filterObject'}.contains(key))
      key: value,
};

/// `#{...}` of the Supabase storage and Realtime annotations: the
/// `MethodSecurityExpressionHandler` context of `CallTemplates`.
final callTemplateScope = SpelSiteScope(
  names: _callTemplateNames,
  memberTypes: securityMembers,
  parameters: true,
);

/// An expression evaluated for the current user with no method arguments
/// (`PrincipalView`, `RouteSecurity.preAuthorize`). An
/// `EvaluationContextExtension` bean may add names and variables.
final principalScope = SpelSiteScope(
  names: _callTemplateNames,
  memberTypes: securityMembers,
  extensible: true,
);

/// `@PreAuthorize` on a `@ScreenRoute` class: the guard of the screen's
/// route, evaluated for the current user with no call around it, so
/// without arguments, target or return value; the build compiles and
/// checks it.
final screenScope = SpelSiteScope(
  names: _callTemplateNames,
  memberTypes: securityMembers,
  closedVariables: true,
  extensible: true,
  checkedMembers: const {'Authentication'},
);

/// What a Telegram sender is in an expression: the properties of a
/// `TelegramUser` principal.
const _telegramUserMembers = <String, String?>{
  'id': null,
  'name': null,
  'firstName': null,
  'lastName': null,
  'username': null,
  'languageCode': null,
  'isPremium': null,
  'isBot': null,
};

/// `from:` of a bot's mapping or `@BotController`, and a `@RateLimiter`'s
/// key on a bot's handler: an expression about the sender, in the language
/// of `@PreAuthorize` without the arguments, with the Telegram starter's
/// `isChatAdmin()`; the build compiles and checks it.
final botSenderScope = SpelSiteScope(
  names: {
    ..._callTemplateNames,
    'principal': const SecurityName(
      'principal',
      'principal',
      'The sender, a `TelegramUser`: `principal.id`, '
          '`principal.languageCode`.',
      isProperty: true,
      memberType: 'TelegramUser',
    ),
    'isChatAdmin': const SecurityName(
      'isChatAdmin',
      'isChatAdmin()',
      'Whether the sender administers the chat of the update (the owner '
          'included); `false` in a private chat.',
      isMethod: true,
    ),
  },
  memberTypes: {
    ...securityMembers,
    'Authentication': {
      ...?securityMembers['Authentication'],
      'principal': 'TelegramUser',
    },
    'TelegramUser': _telegramUserMembers,
  },
  closedVariables: true,
  extensible: true,
  checkedMembers: const {'Authentication'},
);

/// The root of `ExpressionRateLimitKeyResolver`.
const rateLimitNames = <String, SecurityName>{
  'request': SecurityName(
    'request',
    'request',
    'The HTTP request: `path`, `method`, `remoteAddress`, `principal`, '
        '`headers`.',
    isProperty: true,
    memberType: 'ServerHttpRequest',
  ),
  'headers': SecurityName(
    'headers',
    "headers['X-Api-Key']",
    'The headers of the request, in any case.',
    isProperty: true,
  ),
  'principal': SecurityName(
    'principal',
    'principal',
    'The authenticated user; `null` for an anonymous request.',
    isProperty: true,
    memberType: 'Principal',
  ),
  'authentication': SecurityName(
    'authentication',
    'authentication',
    'The authenticated user, as `principal`.',
    isProperty: true,
    memberType: 'Principal',
  ),
  'address': SecurityName(
    'address',
    'address',
    "The client's address.",
    isProperty: true,
  ),
  'method': SecurityName(
    'method',
    'method',
    'The HTTP method.',
    isProperty: true,
  ),
  'path': SecurityName(
    'path',
    'path',
    'The path of the request.',
    isProperty: true,
  ),
};

/// `#{...}` of a rate limit key.
const rateLimitScope = SpelSiteScope(
  extensible: true,
  names: rateLimitNames,
  memberTypes: {
    'ServerHttpRequest': {
      'path': null,
      'method': null,
      'remoteAddress': null,
      'principal': 'Principal',
      'headers': null,
    },
    'Principal': {'name': null},
  },
  closedVariables: true,
  checkedMembers: {'Principal'},
);

/// `@ConditionalOnExpression`: beans and the environment on the root.
const beanExpressionScope = SpelSiteScope();

/// The mappings of a bot's handlers that take a `from:`.
const botRouteAnnotations = {
  'BotController',
  'CommandMapping',
  'CallbackMapping',
  'InlineQueryMapping',
  'WidgetQueryMapping',
  'TextMapping',
  'UpdateMapping',
  'ChannelPostMapping',
};

/// What makes a method a bot's handler, on it or on its class.
const Set<String> botHandlerAnnotations = {
  ...botRouteAnnotations,
  'BotMapping',
  'MessageMapping',
};

/// Every argument the framework evaluates as SpEL that no other role
/// reads, and those another role reads elsewhere (`@PreAuthorize` on a
/// screen): a new one is one entry here. Of the sites of one callee, the
/// first whose placement holds is the argument's.
final List<SpelSite> spelSites = [
  for (final annotation in const [
    'Upload',
    'Download',
    'SignedUrl',
    'PublicUrl',
    'StorageObject',
    'DeleteObject',
  ])
    SpelSite(annotation, const {'0'}, SpelForm.template, callTemplateScope),
  SpelSite(
    'RealtimeChannel',
    const {
      '0',
      'presenceKey',
    },
    SpelForm.template,
    callTemplateScope,
  ),
  SpelSite(
    'PostgresChanges',
    const {
      'filter',
    },
    SpelForm.template,
    callTemplateScope,
  ),
  for (final annotation in botRouteAnnotations)
    SpelSite(annotation, const {'from'}, SpelForm.expression, botSenderScope),
  SpelSite(
    'RateLimiter',
    const {'key'},
    SpelForm.template,
    botSenderScope,
    placement: const HandlerPlacement(botHandlerAnnotations),
  ),
  const SpelSite('RateLimiter', {'key'}, SpelForm.template, rateLimitScope),
  SpelSite(
    'PreAuthorize',
    const {'0'},
    SpelForm.expression,
    screenScope,
    placement: const ClassPlacement({'ScreenRoute'}),
  ),
  SpelSite(
    'PrincipalView',
    const {
      'expression',
    },
    SpelForm.expression,
    principalScope,
  ),
  SpelSite(
    'RouteSecurity.preAuthorize',
    const {
      '0',
    },
    SpelForm.expression,
    principalScope,
  ),
  const SpelSite(
    'ConditionalOnExpression',
    {'0'},
    SpelForm.expressionOrTemplate,
    beanExpressionScope,
  ),
];
