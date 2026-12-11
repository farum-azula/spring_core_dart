// spring_boot_starter_telegram's part of the module build: where the
// bot's annotations go, the checks of its routes, what its handlers do
// with their values, and the Mini App's Flutter glue of a Flutter
// application (telegram_flutter_glue.dart).
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart' show Expression, Spec;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/telegram/telegram_flutter_glue.dart';
import 'package:spring_core_dart_generator/src/telegram/telegram_security_glue.dart';

// The bot's annotations, matched by URL (the generator does not depend on
// the starter).
const _messaging =
    'package:spring_boot_starter_telegram/src/messaging/annotations.dart';
const _bot =
    'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
const _messageMapping = TypeChecker.fromUrl('$_messaging#MessageMapping');
const _exceptionHandler = TypeChecker.fromUrl(
  '$_messaging#MessageExceptionHandler',
);
const _payload = TypeChecker.fromUrl('$_messaging#Payload');
const _destinationVariable = TypeChecker.fromUrl(
  '$_messaging#DestinationVariable',
);
const _botController = TypeChecker.fromUrl('$_bot#BotController');
const _botMapping = TypeChecker.fromUrl('$_bot#BotMapping');
const _commandMapping = TypeChecker.fromUrl('$_bot#CommandMapping');
const _callbackMapping = TypeChecker.fromUrl('$_bot#CallbackMapping');
const _textMapping = TypeChecker.fromUrl('$_bot#TextMapping');
const _inlineQueryMapping = TypeChecker.fromUrl('$_bot#InlineQueryMapping');
const _updateMapping = TypeChecker.fromUrl('$_bot#UpdateMapping');
// The payloads of the updates that come from no chat (the starter's
// chatlessPayloads): a route of one never meets a filter on chats.
const List<String> _chatlessPayloads = [
  'InlineQuery',
  'ChosenInlineResult',
  'ShippingQuery',
  'PreCheckoutQuery',
  'PollAnswer',
  'PaidMediaPurchased',
  'SharedWidgetQuery',
];
const _widgetQueryMapping = TypeChecker.fromUrl('$_bot#WidgetQueryMapping');
const _channelPostMapping = TypeChecker.fromUrl('$_bot#ChannelPostMapping');
const _linkedChannel = TypeChecker.fromUrl('$_bot#LinkedChannel');
// The rate limits of spring_boot_dart, read by the starter on the handlers.
const _rateLimiter = TypeChecker.fromUrl(
  'package:spring_boot_dart/src/ratelimit/rate_limiter.dart#RateLimiter',
);
// The model's classes are parts of one library.
const _chat = TypeChecker.fromUrl(
  'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/'
  'telegram_bot_api.dart#Chat',
);
const _controller = TypeChecker.typeNamedLiterally(
  'Controller',
  inPackage: 'spring_core_dart',
);
const _controllerAdvice = TypeChecker.fromUrl(
  'package:spring_web_dart/src/controller_annotations.dart#ControllerAdvice',
);
const _principals =
    'package:spring_security_core/src/core/principal_annotations.dart';
const List<TypeChecker> _securityParameters = [
  TypeChecker.fromUrl('$_principals#AuthenticationPrincipal'),
  TypeChecker.fromUrl('$_principals#CurrentSecurityContext'),
];
const _springBootApplication = TypeChecker.fromUrl(
  'package:spring_boot_dart/src/annotations.dart#SpringBootApplication',
);
const _valid = TypeChecker.typeNamedLiterally(
  'Valid',
  inPackage: 'spring_core_dart',
);
const _validated = TypeChecker.typeNamedLiterally(
  'Validated',
  inPackage: 'spring_core_dart',
);

final RegExp _commandSyntax = RegExp(r'^/[a-z0-9_]{1,32}$');
final RegExp _variableName = RegExp(r'^[A-Za-z_]\w*$');

/// What the build of a module knows of the bot's configuration and
/// routes.
final class TelegramModuleModel {
  /// Where the bot runs (`spring.telegram.bot.hosting`).
  String? hosting;

  /// How the bot receives updates (`spring.telegram.bot.updates`).
  String? updates;

  /// Whether the bot's security is in the build
  /// (`spring.telegram.bot.security.enabled`).
  bool security = true;

  /// Whether the bot's rate limiting is in the build
  /// (`spring.telegram.bot.rate-limit.enabled`).
  bool rateLimit = true;

  /// Whether the Mini App is in the build
  /// (`spring.telegram.mini-app.enabled`).
  bool miniApp = false;

  /// The route the Mini App's settings button opens
  /// (`spring.telegram.mini-app.settings-route`).
  String? settingsRoute;

  /// The Mini App's Flutter glue, for a Flutter application with
  /// [miniApp]; `null` for any other module.
  TelegramFlutterGlue? flutterGlue;

  /// The Mini App in Spring Security's chains, when the server reaches the
  /// web security starter.
  TelegramSecurityGlue? securityGlue;

  /// The handler of each route's key, to find two of one route.
  final routes = <String, String>{};
}

/// The filters of a route: its class's, narrowed by its own.
typedef _Filters = ({
  List<String> chats,
  List<String> channels,
  List<String> from,
});

/// The part of `spring_boot_starter_telegram` in the module build.
///
/// - **Placements:** a route (`@CommandMapping`, `@CallbackMapping`,
///   `@TextMapping`, `@UpdateMapping`, `@ChannelPostMapping`, any
///   `@MessageMapping`) on a public instance method of a `@BotController`
///   (or `@Controller`); `@MessageExceptionHandler` of a controller or a
///   `@BotControllerAdvice`; `@Payload`, `@DestinationVariable`, `@Header`,
///   `@Headers` and `@LinkedChannel` on a handler's parameters.
/// - **Routes:** a command breaking Telegram's syntax, a callback pattern
///   that cannot fit in `callback_data`, a malformed pattern, a
///   `@DestinationVariable` not in its route, chats that are none of the
///   class's, two handlers of one route, a `@LinkedChannel` that is no
///   `Chat` or that a route outside comments cannot fill: each fails the
///   build, as it would fail the start.
/// - **Configuration:** `hosting: telegram` before phase 4, a webhook
///   without the web starter, `from:` or a principal parameter with the
///   bot's security left out of the build.
/// - **Values:** a handler's result and parameters are no JSON; a
///   `@Payload()` with `@Valid()` is validated, so its class is described
///   for that only.
final class TelegramGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const TelegramGeneration();

  @override
  String get package => 'spring_boot_starter_telegram';

  @override
  PackageBuild get build => const PackageBuild(
    'spring.telegram.bot.enabled',
    whenMissing: BuildInclusion.always,
  );

  @override
  List<AnnotationPlacement> get placements => const [
    _HandlerPlacement(
      [_messageMapping],
      does: 'the route is registered',
      methodOwner: AnnotatedOwner([_controller]),
      ownerNoun: '@BotController (or @Controller)',
      ownerFix: '@BotController()',
    ),
    _HandlerPlacement(
      [_exceptionHandler],
      does: 'the exceptions of the updates are handled',
      methodOwner: AnnotatedOwner([_controller, _controllerAdvice]),
      ownerNoun: '@BotController or @BotControllerAdvice',
      ownerFix: '@BotControllerAdvice()',
    ),
    ParameterPlacement(
      [
        _payload,
        _destinationVariable,
        TypeChecker.fromUrl('$_messaging#Header'),
        TypeChecker.fromUrl('$_messaging#Headers'),
        _linkedChannel,
      ],
      methodNoun:
          'a bot handler (@CommandMapping, @CallbackMapping..., or '
          '@MessageExceptionHandler)',
      methodsWith: [_messageMapping, _exceptionHandler],
    ),
  ];

  @override
  Future<void> prepareModule(ModuleBuild build) async {
    final keys = BuildKeys(() => build.resources);
    String? property(String key) {
      try {
        return keys.property(key);
      } on Object {
        return null;
      }
    }

    final model = build.module.packageModel(TelegramModuleModel.new)
      ..hosting = property('spring.telegram.bot.hosting')
      ..updates = property('spring.telegram.bot.updates')
      ..security = property('spring.telegram.bot.security.enabled') != 'false'
      ..rateLimit =
          property('spring.telegram.bot.rate-limit.enabled') != 'false'
      ..miniApp = property('spring.telegram.mini-app.enabled') == 'true'
      ..settingsRoute = property('spring.telegram.mini-app.settings-route');
    if (model.miniApp) {
      model.flutterGlue = await TelegramFlutterGlue.of(build);
      if (model.flutterGlue == null &&
          await _isApplication(build) &&
          model.hosting != 'telegram') {
        model.securityGlue = TelegramSecurityGlue.of(build);
      }
    }
  }

  // A `@RateLimiter`'s key on a bot's handler (or its class) is an
  // expression about the sender, as the starter declares it next to the
  // resolver that evaluates it; nothing when the bot's rate limiting is out
  // of the build.
  @override
  List<SpelAttributeIn> spelAttributes(ModuleBuild build) => [
    if (build.module.packageModel(TelegramModuleModel.new).rateLimit)
      const SpelAttributeIn(
        _rateLimiter,
        'key',
        methodsWith: [_messageMapping],
        declaration:
            'package:spring_boot_starter_telegram/src/ratelimit/'
            'bot_rate_limit_key.dart#botRateLimitKeyExpressions',
      ),
  ];

  // Whether the module of [build] is an application's (`main` with
  // `@SpringBootApplication`).
  static Future<bool> _isApplication(ModuleBuild build) async =>
      (await build.buildStep.inputLibrary).topLevelFunctions.any(
        _springBootApplication.hasAnnotationOf,
      );

  @override
  void scanClass(ClassElement element, ModuleScan scan) {
    if (!_controller.hasAnnotationOf(element)) {
      return;
    }
    final model = scan.module.packageModel(TelegramModuleModel.new);
    final controller = _botController.firstAnnotationOf(element);
    for (final method in element.methods) {
      final mapping = _messageMapping.firstAnnotationOf(method);
      if (mapping != null) {
        scan.collectErrors(
          () => _checkRoute(element, method, mapping, controller, model),
        );
      }
    }
  }

  // In the application's module: Telegram Serverless is not there yet,
  // and a webhook and the Mini App's endpoints need the web starter's
  // server, which the Telegram starter does not bring (a Flutter app, the
  // Mini App's front, needs none); the Mini App's settings button opens a
  // route of the navigation starter.
  @override
  Future<void> checkModule(ModuleBuild build) async {
    final model = build.module.packageModel(TelegramModuleModel.new);
    if (model.flutterGlue case final glue?
        when !glue.navigation && (model.settingsRoute ?? '').isNotEmpty) {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          'spring.telegram.mini-app.settings-route: ${model.settingsRoute} '
          'is opened by the navigation starter, and the application does '
          'not have it: add $navigationStarterPackage to its dependencies, '
          'or remove the property.',
        ),
      );
    }
    if (model.hosting != 'telegram' &&
        model.updates != 'webhook' &&
        !model.miniApp) {
      return;
    }
    final library = await build.buildStep.inputLibrary;
    if (!library.topLevelFunctions.any(
      _springBootApplication.hasAnnotationOf,
    )) {
      return;
    }
    if (model.hosting == 'telegram') {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          'spring.telegram.bot.hosting: telegram (Telegram Serverless) comes '
          'with phase 4 of the Telegram starter; use hosting: self (the '
          'default) until then.',
        ),
      );
      return;
    }
    final packages = build.importablePackages ?? build.dependencies;
    if (packages == null || packages.contains('spring_boot_starter_web')) {
      return;
    }
    final flutterApp =
        model.flutterGlue != null ||
        library.firstFragment.libraryImports.any(
          (import) => '${import.importedLibrary?.uri}'.startsWith(
            'package:flutter/',
          ),
        );
    if (model.updates == 'webhook') {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          'spring.telegram.bot.updates: webhook needs a web server to answer '
          "Telegram's calls, and the application has none: add "
          'spring_boot_starter_web to its dependencies, or use updates: '
          'polling.',
        ),
      );
    } else if (!flutterApp) {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          'spring.telegram.mini-app.enabled: true needs a web server for the '
          "Mini App's endpoints and its front, and the application has "
          'none: add spring_boot_starter_web to its dependencies.',
        ),
      );
    }
  }

  // The Mini App's Flutter glue: the customizer's bean in the application's
  // module, and its classes after the module getter.
  @override
  Iterable<Expression> beanDefinitions(ModuleEmission emission) {
    final model = emission.module.packageModel(TelegramModuleModel.new);
    return [
      ?model.flutterGlue?.beanDefinition(emission),
      ?model.securityGlue?.beanDefinition(emission),
    ];
  }

  @override
  Iterable<Spec> declarations(ModuleEmission emission) {
    final model = emission.module.packageModel(TelegramModuleModel.new);
    return [
      ?model.flutterGlue?.declarations(),
      ?model.securityGlue?.declarations(),
    ];
  }

  // A handler's result and parameters are no JSON; a payload with
  // `@Valid()` is validated.
  @override
  AnnotatedMethodNeeds? methodNeeds(
    InterfaceType annotation,
    MethodElement method,
    ModuleScan scan,
  ) {
    if (!_messageMapping.isAssignableFromType(annotation) &&
        !_exceptionHandler.isExactlyType(annotation)) {
      return null;
    }
    return (
      result: IntrospectionNeed.none,
      parameters: [
        for (final parameter in method.formalParameters) _need(parameter),
      ],
    );
  }

  static IntrospectionNeed _need(FormalParameterElement parameter) =>
      _payload.hasAnnotationOf(parameter) &&
          (_valid.hasAnnotationOf(parameter) ||
              _validated.hasAnnotationOf(parameter))
      ? IntrospectionNeed.validate
      : IntrospectionNeed.none;

  static void _checkRoute(
    ClassElement owner,
    MethodElement method,
    DartObject mapping,
    DartObject? controller,
    TelegramModuleModel model,
  ) {
    final handler = '${owner.displayName}.${method.displayName}';
    final type = mapping.type!;
    final reader = ConstantReader(mapping);
    final destination = reader.peek('destination')?.stringValue;
    final classReader = controller == null ? null : ConstantReader(controller);
    final isBot = _botMapping.isAssignableFromType(type);
    final isPost = _channelPostMapping.isExactlyType(type);
    final problems = <String>[];

    final filters = (
      chats: _narrowed(
        _enumNames(classReader?.peek('chats')),
        isBot ? _enumNames(reader.peek('chats')) : const [],
        'chats',
        handler,
        problems,
      ),
      channels: _narrowed(
        _strings(classReader?.peek('channels')),
        isBot ? _strings(reader.peek('channels')) : const [],
        'channels',
        handler,
        problems,
      ),
      from: [
        ?classReader?.peek('from')?.stringValue,
        if (isBot) ?reader.peek('from')?.stringValue,
      ],
    );
    final variables = _variablesOf(
      type,
      destination,
      classReader,
      isBot,
      handler,
      problems,
    );
    _checkFrom(filters.from, isPost, model, handler, problems);
    if (filters.chats.isNotEmpty ||
        filters.channels.isNotEmpty ||
        (isBot && reader.peek('topic')?.intValue != null)) {
      if (_chatlessOf(type, method) case final payload?) {
        problems.add(
          '$handler: $payload updates come from no chat, so its filters on '
          "chats (its own or its class's) never hold; put them on the "
          'routes that have a chat',
        );
      }
    }
    final onlyInComments =
        !isPost &&
        (filters.channels.isNotEmpty ||
            (filters.chats.length == 1 &&
                filters.chats.single == 'discussion'));
    for (final parameter in method.formalParameters) {
      _checkParameter(
        parameter,
        variables,
        onlyInComments,
        model,
        handler,
        problems,
      );
    }
    if (_routeKey(
          type,
          reader,
          destination,
          classReader,
          filters,
          _ownAnnotations(owner, method),
        )
        case final key?) {
      switch (model.routes[key]) {
        case final other?:
          problems.add('$handler and $other take the same updates ($key)');
        case null:
          model.routes[key] = handler;
      }
    }
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: method);
    }
  }

  // The variables of the route's pattern: a callback's (after its class's
  // prefix) and a plain `@MessageMapping`'s; none for the others. A
  // command breaking Telegram's syntax, a malformed pattern and one that
  // cannot fit in `callback_data` go into [problems].
  static Set<String> _variablesOf(
    DartType type,
    String? destination,
    ConstantReader? controller,
    bool isBot,
    String handler,
    List<String> problems,
  ) {
    if (_commandMapping.isExactlyType(type)) {
      final name = destination ?? '';
      if (!_commandSyntax.hasMatch(name)) {
        problems.add(
          '$handler: "$name" is no command: a / and 1 to 32 of a-z, 0-9 '
          'and _ (Telegram refuses any other)',
        );
      }
      return const {};
    }
    if (_inlineQueryMapping.isExactlyType(type) ||
        _widgetQueryMapping.isExactlyType(type)) {
      return destination == null
          ? const {}
          : _parse(destination, handler, problems)?.variables ?? const {};
    }
    if (_callbackMapping.isExactlyType(type)) {
      final pattern = [
        ?controller?.peek('callbackPrefix')?.stringValue,
        destination ?? '',
      ].join(':');
      final parsed = _parse(pattern, handler, problems);
      if (parsed != null && parsed.literalLength > 64) {
        problems.add(
          '$handler: "$pattern" cannot fit in callback_data, which holds '
          '64 bytes',
        );
      }
      return parsed?.variables ?? const {};
    }
    if (!isBot && destination != null) {
      return _parse(destination, handler, problems)?.variables ?? const {};
    }
    return const {};
  }

  // The payload of a route that only takes updates without a chat: an
  // inline query's, or an `@UpdateMapping()` of such a payload.
  static String? _chatlessOf(DartType type, MethodElement method) {
    if (_inlineQueryMapping.isExactlyType(type)) {
      return 'InlineQuery';
    }
    if (!_updateMapping.isExactlyType(type)) {
      return null;
    }
    for (final parameter in method.formalParameters) {
      final element = parameter.type.element;
      if (element != null &&
          _chatlessPayloads.contains(element.name) &&
          element.library?.uri.toString().startsWith(
                'package:spring_boot_starter_telegram/',
              ) ==
              true) {
        return element.name;
      }
    }
    return null;
  }

  // `from:` needs the bot's security, and a sender.
  static void _checkFrom(
    List<String> from,
    bool isPost,
    TelegramModuleModel model,
    String handler,
    List<String> problems,
  ) {
    if (from.isEmpty) {
      return;
    }
    if (!model.security) {
      problems.add(
        "$handler: from: (${from.join(', ')}) needs the bot's security, "
        'which spring.telegram.bot.security.enabled: false leaves out of '
        'the build',
      );
    }
    if (isPost) {
      problems.add(
        '$handler: a channel post has no sender, so from: '
        '(${from.join(', ')}) cannot hold',
      );
    }
  }

  static void _checkParameter(
    FormalParameterElement parameter,
    Set<String> variables,
    bool onlyInComments,
    TelegramModuleModel model,
    String handler,
    List<String> problems,
  ) {
    final name = parameter.displayName;
    if (_destinationVariable.firstAnnotationOf(parameter) case final found?) {
      final variable = ConstantReader(found).peek('name')?.stringValue ?? name;
      if (!variables.contains(variable)) {
        problems.add(
          '$handler: @DestinationVariable $variable is not a variable of its '
          'route (${variables.isEmpty ? 'it has none' : variables.join(', ')})',
        );
      }
    }
    if (_linkedChannel.hasAnnotationOf(parameter)) {
      final type = parameter.type;
      if (type is! InterfaceType || !_chat.isExactlyType(type)) {
        problems.add(
          '$handler: @LinkedChannel() $name is a $type; the channel of the '
          'comments is a Chat',
        );
      } else if (type.nullabilitySuffix != NullabilitySuffix.question &&
          !onlyInComments) {
        problems.add(
          '$handler: @LinkedChannel() $name has no channel outside comments: '
          'run the route only in comments (chats: [ChatType.discussion] or '
          'channels:) or take a Chat?',
        );
      }
    }
    if (!model.security &&
        _securityParameters.any(
          (checker) => checker.hasAnnotationOf(parameter),
        )) {
      problems.add(
        "$handler: $name reads the update's user, and "
        "spring.telegram.bot.security.enabled: false leaves the bot's "
        'security out of the build',
      );
    }
  }

  // What tells a route from another of its kind: what it matches and its
  // filters; `null` for a kind decided by its parameters.
  static String? _routeKey(
    DartType type,
    ConstantReader mapping,
    String? destination,
    ConstantReader? controller,
    _Filters filters,
    List<String> own,
  ) {
    final String what;
    if (_commandMapping.isExactlyType(type)) {
      what = "@CommandMapping('$destination')";
    } else if (_callbackMapping.isExactlyType(type)) {
      final prefix = controller?.peek('callbackPrefix')?.stringValue;
      what = switch (mapping.peek('game')?.stringValue) {
        final game? => "@CallbackMapping.game('$game')",
        null => "@CallbackMapping('${[?prefix, destination ?? ''].join(':')}')",
      };
    } else if (_textMapping.isExactlyType(type)) {
      final pattern = mapping.peek('pattern')?.stringValue;
      what = pattern == null
          ? "@TextMapping('$destination')"
          : "@TextMapping.matching('$pattern')";
    } else {
      return null;
    }
    final topic = mapping.peek('topic')?.intValue;
    return [
      what,
      if (filters.chats.isNotEmpty) 'chats: ${[...filters.chats]..sort()}',
      if (filters.channels.isNotEmpty)
        'channels: ${[...filters.channels]..sort()}',
      if (filters.from.isNotEmpty) 'from: ${filters.from.join(' and ')}',
      if (topic != null) 'topic: $topic',
      if (own.isNotEmpty) 'with ${own.join(' ')}',
    ].join(', ');
  }

  // The annotations of [method] and its class that may be filters of the
  // application's own (a `RouteConditionFactory` bean reads them): those
  // of no package of the framework, of Dart or of `meta`. Two routes that
  // differ in them may take different updates, which the start decides.
  static List<String> _ownAnnotations(
    ClassElement owner,
    MethodElement method,
  ) => [
    for (final annotation in [
      ...owner.metadata.annotations,
      ...method.metadata.annotations,
    ])
      if (annotation.element?.library?.uri case final uri?
          when !uri.isScheme('dart') &&
              !uri.path.startsWith('spring_') &&
              !uri.path.startsWith('meta/'))
        annotation.toSource(),
  ]..sort();

  static List<String> _narrowed(
    List<String> outer,
    List<String> inner,
    String what,
    String handler,
    List<String> problems,
  ) {
    if (inner.isEmpty) return [...outer];
    if (outer.isEmpty) return [...inner];
    final both = [
      for (final value in inner)
        if (outer.contains(value)) value,
    ];
    if (both.isEmpty) {
      problems.add(
        "$handler: its $what ($inner) are none of its class's ($outer)",
      );
    }
    return both;
  }

  static List<String> _enumNames(ConstantReader? list) => [
    for (final value in list?.listValue ?? const <DartObject>[])
      ?value.variable?.displayName,
  ];

  static List<String> _strings(ConstantReader? list) => [
    for (final value in list?.listValue ?? const <DartObject>[])
      ?value.toStringValue(),
  ];

  // The variables and the length of the literal text of [pattern]
  // (`{name}`, `{name:regex}`, a `*` at the end), as the starter reads it;
  // a malformed one goes into [problems].
  static ({Set<String> variables, int literalLength})? _parse(
    String pattern,
    String handler,
    List<String> problems,
  ) {
    final variables = <String>{};
    var literal = 0;
    var i = 0;
    while (i < pattern.length) {
      final char = pattern[i];
      if (char == '{') {
        final end = _closing(pattern, i);
        if (end == null) {
          problems.add('$handler: an unclosed { in "$pattern"');
          return null;
        }
        final body = pattern.substring(i + 1, end);
        final colon = body.indexOf(':');
        final name = colon < 0 ? body : body.substring(0, colon);
        if (!_variableName.hasMatch(name)) {
          problems.add('$handler: "$name" is no variable name in "$pattern"');
          return null;
        }
        if (!variables.add(name)) {
          problems.add('$handler: the variable {$name} twice in "$pattern"');
          return null;
        }
        i = end + 1;
      } else if (char == '*' && i != pattern.length - 1) {
        problems.add('$handler: * is only allowed at the end of "$pattern"');
        return null;
      } else {
        if (char != '*') literal++;
        i++;
      }
    }
    return (variables: variables, literalLength: literal);
  }

  // The `}` closing the `{` at [start] (a regular expression's own braces
  // inside counted), or `null`.
  static int? _closing(String pattern, int start) {
    var depth = 0;
    for (var i = start; i < pattern.length; i++) {
      switch (pattern[i]) {
        case '{':
          depth++;
        case '}' when --depth == 0:
          return i;
      }
    }
    return null;
  }
}

// A handler of the bot: a method of a controller; on an interface whose
// implementation the build writes (an HTTP client, a repository), nothing
// would call it.
final class _HandlerPlacement extends MethodPlacement {
  const _HandlerPlacement(
    super.checkers, {
    required super.does,
    required super.methodOwner,
    required super.ownerNoun,
    required super.ownerFix,
  });

  @override
  String? generatedBeanProblem(AnnotationSite site) =>
      '${site.name} on ${site.subject}: the build writes this interface '
      '(a client, a repository), and no update reaches it, so it would do '
      'nothing. Put it on a method of a @BotController.';
}
