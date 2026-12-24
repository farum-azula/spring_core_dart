// The only import of the runtime package in the generator: the build
// parses pointcuts with the very parser the application runs, so a
// pointcut accepted here is accepted at startup. The build script resolves
// packages with the consumer's package config, so this is the consumer's
// version of spring_core_dart.
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/aop.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart'
    show BuildErrors;
import 'package:spring_core_dart_generator/src/core/spel/annotated_method_expressions.dart';

/// Checks the AOP declarations of the scanned [module] and adjusts its
/// proxies before the module is emitted.
///
/// The module emitter calls it once per module. It does three things:
///
/// - It parses every advice, `@Pointcut` and `@Aspect('perthis(...)')`
///   expression of the module's aspects with the runtime's own parser
///   ([ExpressionPointcut]). A syntax error throws an
///   `InvalidGenerationSource` that names the aspect, the advice and the
///   character position, instead of failing the context at startup. A
///   reference to a pointcut the build cannot see (another package's
///   holder class) is left to the runtime.
/// - It fails the build when one of those pointcuts, or an advisor's the
///   build can read, matches a method that is called by its description
///   and that the proxy of its bean has not ([ProxyModel.unproxied]): the
///   call goes to the bean itself, so the advice would never run. The
///   context checks the same at startup, against every advisor.
/// - It adds the `@DeclareParents` introductions of the module's aspects
///   to the proxies of the module's beans whose class matches the type
///   pattern, so the proxy class implements the introduced interface.
/// - With [prune] and [foreign] (the advice of the application's other
///   modules), it skips the proxy class of every bean that no pointcut of
///   the application can match. `aop_proxies: all` keeps its meaning but
///   not its weight. Nothing is generated for such a bean's members
///   (`AopProxyFactory.pruned`, with the reason). Pruned and partial
///   proxies list the aspects and advisors the build knew of
///   ([ModuleModel.knownAdvisors]): the context fails at startup when
///   another one is registered, and advice added at run time to a partial
///   proxy fails; the build option `aop_prune: false` keeps every proxy.
///
/// Pruning needs certainty. It is off, and every bean keeps its proxy,
/// without [foreign], when a module declares an advisor bean whose pointcut
/// the build cannot read from its `@Bean` method (an
/// `ExpressionPointcut('...')` with a constant expression, an
/// `AnnotationMatchingPointcut<A>` or a pointcut declaring its
/// `annotationTypes` can be read), or when a pointcut refers to one the
/// build cannot follow. Advice registered in code (a registrar, a
/// `BeanFactoryPostProcessor`) is not seen here; the pruned and partial
/// proxies carry the advisors the build knew, and the startup fails when
/// another one turns up. A bean keeps its proxy
/// when its class or a member carries an annotation an annotation-driven
/// advisor of a starter matches (`@Transactional`, `@Cacheable`,
/// `@Validated`: the pointcut, or the advisor, declares them in a
/// `static const annotationTypes` list; when one declares none, any
/// annotation from outside `package:spring_core_dart` and the SDK keeps
/// it), when it has an introduction, when its proxy class mixes a class
/// in ([ProxyModel.mixins]: `ChangeNotifier` for a
/// `@ChangeNotifierComponent` that is not one), and
/// when a pointcut might match it. A subclass proxy (the bean is created
/// as the generated subclass) is pruned like a wrapper: the bean is then
/// created as its own class. Annotations of the SDK (`@override`), of
/// `package:meta` and of `spring_core_dart` keep a proxy only when an
/// advisor names them (`AnnotationMatchingPointcut<Service>`); a
/// class-level one keeps every member.
///
///
/// With [defer] (the `lib/` modules of a starter), a wrapper proxy
/// that only an aspect of the application can match (no annotation of the
/// bean is one an advisor may match, no pointcut of the module matches
/// it) is left to the application ([ProxyModel.deferred]): its module
/// keeps the signatures, the `@SpringBootApplication` output writes the
/// class when one of the application's pointcuts may match the bean
/// ([ModuleModel.foreignProxies], decided like the module's own beans;
/// all of them when it does not prune).
///
/// The SpEL of a member whose proxy is not written, or leaves it out,
/// goes to the bean's annotated method of the same name
/// ([giveUnproxiedExpressions]).
///
/// ```dart
/// // In the @SpringBootApplication output: prune, knowing the advice of
/// // the nested modules and the auto-configurations.
/// analyzeAop(module, prune: true, foreign: foreignAdvice);
/// ```
void analyzeAop(
  ModuleModel module, {
  required bool prune,
  ForeignAdvice? foreign,
  bool defer = false,
}) {
  _analyzeAop(module, prune: prune, foreign: foreign, defer: defer);
  giveUnproxiedExpressions(module);
}

void _analyzeAop(
  ModuleModel module, {
  required bool prune,
  ForeignAdvice? foreign,
  bool defer = false,
}) {
  final aspects = [
    for (final bean in module.beans)
      if (bean.aspect case final aspect?) (bean.type.element.name!, aspect),
  ];
  final all = [...aspects, ...?foreign?.aspects];
  final qualified = <String, String>{
    for (final (owner, aspect) in all)
      for (final MapEntry(:key, :value) in aspect.pointcuts.entries)
        if (!key.contains('.')) '$owner.$key': value,
  };
  final typeTests = <String, bool Function(Object?)>{
    for (final (_, aspect) in all)
      for (final name in aspect.typeTests.keys) name: (_) => true,
  };
  final argumentAnnotations = <String, Object? Function(Object?)>{
    for (final (_, aspect) in all)
      for (final name in aspect.argumentAnnotations) name: (_) => name,
  };
  final expressions = <ExpressionPointcut>[];
  // The same pointcuts with the advice they run, for the proxies' comments.
  final labelledPointcuts = <(String, ExpressionPointcut)>[];
  var complete = true;
  for (final (owner, aspect) in all) {
    final own = aspects.any((entry) => identical(entry.$2, aspect));
    final element = own
        ? module.beans
              .firstWhere((bean) => identical(bean.aspect, aspect))
              .element
        : null;
    final named = {...qualified, ...aspect.pointcuts};
    for (final advice in aspect.advice) {
      try {
        final pointcut = ExpressionPointcut(
          advice.pointcut,
          namedPointcuts: named,
          bindings: {
            for (final binding in advice.bindings)
              binding.name: AdviceBinding(
                binding.type.element?.name ?? 'Object',
                (_) => true,
              ),
          },
          owner: owner,
          typeTests: typeTests,
          argumentAnnotations: argumentAnnotations,
        );
        expressions.add(pointcut);
        labelledPointcuts.add((
          '`@${_capitalized(advice.kind)} $owner.${advice.methodName}`',
          pointcut,
        ));
      } on FormatException catch (e) {
        if (!own || _unresolvable(e)) {
          complete = false;
          continue;
        }
        throw InvalidGenerationSource(
          'The pointcut of ${advice.kind} advice $owner.${advice.methodName} '
          'is invalid: ${_describe(e)}',
          element: element,
        );
      }
    }
    if (!own) {
      continue;
    }
    for (final MapEntry(:key, :value) in aspect.pointcuts.entries) {
      try {
        ExpressionPointcut(value, namedPointcuts: named, owner: owner);
      } on FormatException catch (e) {
        if (!_unresolvable(e) && !e.message.contains('argument binding')) {
          throw InvalidGenerationSource(
            'The @Pointcut $owner.$key is invalid: ${_describe(e)}',
            element: element,
          );
        }
      }
    }
    if (aspect.perClause case final perClause?) {
      final inner = perClause.substring(
        perClause.indexOf('(') + 1,
        perClause.lastIndexOf(')'),
      );
      try {
        ExpressionPointcut(inner, namedPointcuts: named, owner: owner);
      } on FormatException catch (e) {
        if (!_unresolvable(e)) {
          throw InvalidGenerationSource(
            "The instantiation model @Aspect('$perClause') of $owner is "
            'invalid: ${_describe(e)}',
            element: element,
          );
        }
      }
    }
  }
  _applyIntroductions(module, [for (final (_, aspect) in aspects) aspect]);
  // Advisor beans whose `@Bean` method the build could read count like
  // aspects: an expression is matched against the beans, annotations keep
  // the beans carrying them. One the build cannot read may match anything.
  final advisors = module.beans.where(_isAdvisor).toList();
  // Advice registered in code (a registrar, a post-processor of the bean
  // factory) is not read here: the pruned and partial proxies carry the
  // advisors the build knew (`knownAdvisors`), and the startup fails when
  // another one turns up.
  final unknownAdvisor = advisors.any((bean) => bean.advisorPointcut == null);
  for (final (owner, expression, label) in [
    for (final bean in advisors)
      if (bean.advisorPointcut?.expression case final expression?)
        (bean.name, expression, 'the advisor `${bean.name}`'),
    for (final expression in foreign?.expressions ?? const <String>[])
      ('advisor', expression, 'an advisor of `$expression`'),
  ]) {
    try {
      final pointcut = ExpressionPointcut(expression, owner: owner);
      expressions.add(pointcut);
      labelledPointcuts.add((label, pointcut));
    } on FormatException {
      complete = false;
    }
  }
  for (final bean in advisors) {
    foreign?.advisedAnnotations.addAll(
      bean.advisorPointcut?.annotations ?? const {},
    );
  }
  _rejectAdvisedUnproxied(module, labelledPointcuts);
  _describeAdvice(
    module,
    labelledPointcuts,
    advisedAnnotations: {
      ...?foreign?.advisedAnnotations,
      for (final bean in advisors) ...?bean.advisorPointcut?.annotations,
    },
  );
  // Which member of a bean on signals a pointcut of the build matches.
  for (final bean in module.beans) {
    final proxy = bean.proxy;
    final subclass = proxy?.accessHooks;
    if (proxy == null || subclass == null) {
      continue;
    }
    final names = [...bean.aliases, ...bean.qualifiers];
    for (final member in proxy.members) {
      if (expressions.any(
        (pointcut) =>
            pointcut.matchesBean(_signature(proxy, member), bean.name, names),
      )) {
        subclass.pointcutMatch = member.name;
        break;
      }
    }
  }
  // Deferred only knowing all the advice of the package and of the
  // auto-configurations it builds on: a context made of the starter's
  // modules alone (an `ApplicationContextRunner`) has no proxy class for
  // the bean, so advice of them must not match it.
  if (defer &&
      complete &&
      !unknownAdvisor &&
      advisors.isEmpty &&
      !(foreign?.unknown ?? false) &&
      !(foreign?.advisors ?? false)) {
    _defer(module, expressions, foreign);
  }
  if (!prune ||
      foreign == null ||
      foreign.unknown ||
      foreign.advisors ||
      !complete ||
      unknownAdvisor) {
    // Nothing can be pruned: every proxy left to the application is
    // written, with all its members.
    return;
  }
  // The aspects and advisors the pruned proxies are pruned for: the
  // context fails at startup when another one is registered.
  final known = {
    for (final bean in module.beans)
      if (bean.aspect != null || _isAdvisor(bean)) bean.source,
    ...foreign.knownSources,
  };
  var pruned = false;
  for (final foreignProxy in module.foreignProxies) {
    final proxy = foreignProxy.proxy;
    // A class-level annotation an advisor may match concerns every member.
    if (_classMayBeAdvised(proxy, foreign)) {
      continue;
    }
    final advised = {
      for (final member in proxy.members)
        if (_memberMayBeAdvised(proxy, member, foreign) ||
            expressions.any(
              (pointcut) => pointcut.matchesBean(
                _signature(proxy, member),
                foreignProxy.beanName,
                foreignProxy.beanNames,
              ),
            ))
          member,
    };
    if (advised.isEmpty) {
      // Left a placeholder: the context checks it against the advice.
      proxy
        ..pruned = true
        ..unavailableReason = AopProxyFactory.deferredReason;
    } else if (advised.length < proxy.members.length) {
      proxy.advisedMembers = advised;
      pruned = true;
    }
  }
  for (final bean in module.beans) {
    final proxy = bean.proxy;
    if (proxy == null ||
        proxy.unavailableReason != null ||
        proxy.mixins.isNotEmpty ||
        proxy.introductions.isNotEmpty ||
        bean.aspect != null ||
        _classMayBeAdvised(proxy, foreign) ||
        // The context checks them at startup: the factory must list them.
        proxy.unproxied.any(
          (member) => _memberMayBeAdvised(proxy, member, foreign),
        )) {
      continue;
    }
    final names = [...bean.aliases, ...bean.qualifiers];
    // The members a pointcut may match, or an annotation-driven advisor
    // through their own annotations; the others are not proxied.
    final advised = {
      for (final member in proxy.members)
        if (_memberMayBeAdvised(proxy, member, foreign) ||
            expressions.any(
              (pointcut) => pointcut.matchesBean(
                _signature(proxy, member),
                bean.name,
                names,
              ),
            ))
          member,
    };
    if (advised.isNotEmpty && advised.length < proxy.members.length) {
      proxy.advisedMembers = advised;
      pruned = true;
    }
    if (advised.isEmpty) {
      pruned = true;
      proxy.pruned = true;
      proxy.unavailableReason =
          'the build found no pointcut of the application that matches '
          '${proxy.targetType.element.name}, so it generated no proxy class '
          'for it (set the build option aop_prune: false to generate one '
          'for every bean).';
    }
  }
  if (pruned) {
    module.knownAdvisors = known;
  }
}

// Fails the build when one of [pointcuts] (each with its label) matches a
// method of a bean of [module] that is called by its description and that
// the bean's proxy has not ([ProxyModel.unproxied]): the call goes to the
// bean itself, so the advice would never run. Every such method is
// reported, in one error.
void _rejectAdvisedUnproxied(
  ModuleModel module,
  List<(String, ExpressionPointcut)> pointcuts,
) {
  final errors = <InvalidGenerationSource>[];
  void check(
    ProxyModel proxy,
    String beanName,
    List<String> beanNames,
    Element element,
  ) {
    final typeName = proxy.targetType.element.name;
    for (final member in proxy.unproxied) {
      final signature = _signature(proxy, member);
      final label = pointcuts
          .where(
            (entry) => entry.$2.matchesBean(signature, beanName, beanNames),
          )
          .firstOrNull
          ?.$1;
      if (label == null) {
        continue;
      }
      // "`@Before Audit.before`", "the advisor `audit`".
      final what = label.replaceAll('`', '');
      errors.add(
        InvalidGenerationSource(
          "${what.startsWith('@') ? 'The advice $what' : _capitalized(what)} "
          'matches '
          '$typeName.${member.name}, which is called by its description (a '
          'handler, an event listener, a scheduled task), but it would never '
          'run: the proxy of $typeName is only its interfaces, none of them '
          'declares ${member.name}, and such a call goes to the bean itself. '
          '${proxy.classProxyWay}, move the advised work to a bean this one '
          'calls, or write the pointcut so that it does not match '
          '${member.name}.',
          element: element,
        ),
      );
    }
  }

  for (final bean in module.beans) {
    if (bean.proxy case final proxy? when bean.aspect == null) {
      check(proxy, bean.name, [
        ...bean.aliases,
        ...bean.qualifiers,
      ], bean.element);
    }
  }
  for (final foreignProxy in module.foreignProxies) {
    check(
      foreignProxy.proxy,
      foreignProxy.beanName,
      foreignProxy.beanNames,
      foreignProxy.element,
    );
  }
  switch (errors) {
    case []:
      return;
    case [final error]:
      throw error;
    default:
      throw BuildErrors(errors);
  }
}

// Writes down, for the comments of the proxy classes of [module], the
// advice the build found around each member ([ProxyModel.memberAdvice])
// and around every member ([ProxyModel.classAdvice]): the annotations an
// annotation-driven advisor matches ([advisedAnnotations], and
// `@Validated`), as written, and the advice of [pointcuts] (each with its
// label) that may match the member.
void _describeAdvice(
  ModuleModel module,
  List<(String, ExpressionPointcut)> pointcuts, {
  required Set<String> advisedAnnotations,
}) {
  List<String> annotationsOf(Iterable<DartObject> annotations) => [
    for (final annotation in annotations)
      if (_isAdvisedAnnotation(annotation, advisedAnnotations))
        '`${_annotationText(annotation)}`',
  ];
  void describe(ProxyModel proxy, String beanName, List<String> beanNames) {
    if (proxy.unavailableReason != null) {
      return;
    }
    final classAdvice = annotationsOf(proxy.classAnnotations);
    proxy.classAdvice = classAdvice;
    for (final member in proxy.advisableMembers) {
      final signature = _signature(proxy, member);
      proxy.memberAdvice[member] = {
        ...annotationsOf([
          ...member.mergedAnnotations,
          ...member.implementingTypeAnnotations,
        ]),
        for (final (label, pointcut) in pointcuts)
          if (pointcut.matchesBean(signature, beanName, beanNames)) label,
      }.where((advice) => !classAdvice.contains(advice)).toList();
    }
  }

  for (final bean in module.beans) {
    if (bean.proxy case final proxy? when bean.aspect == null) {
      describe(proxy, bean.name, [...bean.aliases, ...bean.qualifiers]);
    }
  }
  for (final foreignProxy in module.foreignProxies) {
    describe(
      foreignProxy.proxy,
      foreignProxy.beanName,
      foreignProxy.beanNames,
    );
  }
}

// Whether an annotation-driven advisor matches [annotation]: one of
// [advisedAnnotations] (`package:x/y.dart#Transactional`) is its type or a
// supertype of it, or it is `@Validated` (method validation).
bool _isAdvisedAnnotation(
  DartObject annotation,
  Set<String> advisedAnnotations,
) =>
    annotation.type?.element?.name == 'Validated' ||
    _namedIn(annotation, advisedAnnotations);

// [annotation] as written (`@Cacheable('books')`), on one line; its type's
// name when the scanner did not keep its source.
String _annotationText(DartObject annotation) {
  final source = annotationSources[annotation];
  if (source == null) {
    return '@${annotation.type?.element?.name}';
  }
  final line = source.replaceAll(RegExp(r'\s+'), ' ');
  // The spaces and the trailing comma the line breaks of a long annotation
  // leave inside its parentheses.
  final arguments = RegExp(r'^([^(]*)\(\s*(.*?)\s*,?\s*\)$').firstMatch(line);
  return arguments == null ? line : '${arguments[1]}(${arguments[2]})';
}

String _capitalized(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

// Marks the wrapper proxies of [module] (a `lib/` module of a library
// package) that only an aspect of the application can match: no
// annotation on the class, its members or their parameters is one an
// advisor may match ([_isInert]), and none of the module's own
// [expressions] matches a member.
void _defer(
  ModuleModel module,
  List<ExpressionPointcut> expressions,
  ForeignAdvice? foreign,
) {
  for (final bean in module.beans) {
    final proxy = bean.proxy;
    if (proxy == null ||
        proxy.unavailableReason != null ||
        proxy.subclass != null ||
        proxy.introductions.isNotEmpty ||
        bean.aspect != null ||
        proxy.mixins.isNotEmpty) {
      continue;
    }
    final annotations = [
      ...proxy.classAnnotations,
      for (final member in proxy.members) ...[
        ...member.mergedAnnotations,
        ...member.implementingTypeAnnotations,
        for (final level in member.superclassAnnotations) ...level,
        for (final parameter in member.parameters) ...parameter.annotations,
      ],
    ];
    if (!annotations.every((annotation) => _isInert(annotation, foreign)) ||
        (foreign != null &&
            (_classMayBeAdvised(proxy, foreign) ||
                proxy.members.any(
                  (member) => _memberMayBeAdvised(proxy, member, foreign),
                )))) {
      continue;
    }
    final names = [...bean.aliases, ...bean.qualifiers];
    if (proxy.members.any(
      (member) => expressions.any(
        (pointcut) =>
            pointcut.matchesBean(_signature(proxy, member), bean.name, names),
      ),
    )) {
      continue;
    }
    proxy.deferred = true;
  }
}

// An annotation no advisor matches: of the SDK (`@override`),
// `package:meta`, `spring_core_dart` or `spring_boot_dart`
// (`@ConfigurationProperties`, `@RawValue`, the metadata hints), but
// `@Validated` (method validation) and one an advisor of [foreign] names
// (`AnnotationMatchingPointcut<Service>`). The annotations advisors match
// are the starters' (`@Transactional`, `@Cacheable`, `@Secured`, ...).
bool _isInert(DartObject annotation, ForeignAdvice? foreign) {
  final element = annotation.type?.element;
  if (_isAccessHook(annotation)) {
    return true;
  }
  if (element == null ||
      element.name == 'Validated' ||
      (foreign != null && _namedByAdvisor(annotation, foreign))) {
    return false;
  }
  final library = element.library!;
  final uri = library.uri.toString();
  return library.isInSdk ||
      uri.startsWith('package:meta/') ||
      uri.startsWith('package:spring_core_dart/') ||
      uri.startsWith('package:spring_boot_dart/');
}

// An annotation whose class is marked `@AccessHook()` (a `@Signal`): what
// it does is in the bean's generated subclass, so it is no advice.
bool _isAccessHook(DartObject annotation) =>
    annotation.type?.element?.metadata.annotations.any(
      (mark) => mark.element?.enclosingElement?.name == 'AccessHook',
    ) ??
    false;

// Adds every `@DeclareParents` of [aspects] to the generated proxy classes
// of the beans whose class matches its type pattern and does not already
// implement the interface (Spring's DeclareParentsAdvisor).
void _applyIntroductions(ModuleModel module, List<AspectModel> aspects) {
  final introductions = [for (final aspect in aspects) ...aspect.introductions];
  if (introductions.isEmpty) {
    return;
  }
  for (final bean in module.beans) {
    final proxy = bean.proxy;
    if (proxy == null ||
        proxy.unavailableReason != null ||
        bean.aspect != null) {
      continue;
    }
    for (final introduction in introductions) {
      final interfaceName = introduction.interfaceType.element.name!;
      if (proxy.targetTypeNames.contains(interfaceName) ||
          !_typePatternMatches(
            introduction.typePattern,
            proxy.targetTypeNames,
          )) {
        continue;
      }
      proxy.introductions.add(introduction);
    }
  }
}

// AspectJ type pattern of `@DeclareParents`: `Type` (simple name, `*`
// wildcards; a package prefix is ignored) or `Type+` (or a subtype);
// [types] are the bean class first, then its supertypes.
bool _typePatternMatches(String raw, List<String> types) {
  var pattern = raw.trim();
  final subtypes = pattern.endsWith('+');
  if (subtypes) {
    pattern = pattern.substring(0, pattern.length - 1);
  }
  pattern = pattern.split('.').where((part) => part.isNotEmpty).last;
  return subtypes
      ? types.any((type) => wildcardMatch(pattern, type))
      : wildcardMatch(pattern, types.first);
}

// A syntax error with the position of the problem.
String _describe(FormatException e) {
  final offset = e.offset;
  final source = e.source;
  return '${e.message}${offset == null ? '' : ' at character $offset'}'
      '${source is String ? " of '$source'" : ''}';
}

// A named pointcut of a class the build cannot see.
bool _unresolvable(FormatException e) => e.message.contains('unknown pointcut');

bool _isAdvisor(BeanModel bean) => bean.exposedTypes.any(
  (type) =>
      const {
        'Advisor',
        'PointcutAdvisor',
        'DefaultPointcutAdvisor',
      }.contains(type.element.name) &&
      type.element.library.uri.path.startsWith('spring_core_dart/'),
);

// Advisors of starters match by annotation (`@Cacheable`, `@Validated`):
// a bean keeps its proxy when it carries one of the annotations they
// declare, or, when one of them declares none, any annotation from
// outside `spring_core_dart` and the SDK.
//
// A class-level annotation (`@Transactional` on the class) concerns every
// member: the whole proxy is kept.
bool _classMayBeAdvised(ProxyModel proxy, ForeignAdvice foreign) =>
    _anyAdvice(proxy, proxy.classAnnotations, foreign);

// The same for the annotations of one member: on it and on the
// declarations it overrides, on the class (and superclasses) its body is
// in, on its parameters (`@Valid`).
bool _memberMayBeAdvised(
  ProxyModel proxy,
  ProxyMember member,
  ForeignAdvice foreign,
) => _anyAdvice(proxy, [
  ...member.mergedAnnotations,
  ...member.implementingTypeAnnotations,
  for (final level in member.superclassAnnotations) ...level,
  for (final parameter in member.parameters) ...parameter.annotations,
], foreign);

bool _anyAdvice(
  ProxyModel proxy,
  List<DartObject> annotations,
  ForeignAdvice foreign,
) {
  // `@Validated` on a `@ConfigurationProperties` class validates the bound
  // properties once, at startup; method validation leaves such classes out
  // (Spring Boot's `MethodValidationExcludeFilter`), so it advises nothing.
  final configurationProperties = proxy.classAnnotations.any(
    (a) => a.type?.element?.name == 'ConfigurationProperties',
  );
  return annotations.any(
    (annotation) =>
        !_isAccessHook(annotation) &&
        !(configurationProperties &&
            annotation.type?.element?.name == 'Validated') &&
        _mayBeAdvice(annotation, foreign),
  );
}

bool _mayBeAdvice(DartObject annotation, ForeignAdvice foreign) {
  final element = annotation.type?.element;
  if (element == null) {
    return true;
  }
  if (element.name == 'Validated') {
    return true;
  }
  // One an advisor names, whatever its library
  // (`AnnotationMatchingPointcut<Service>`, `<Deprecated>`).
  if (_namedByAdvisor(annotation, foreign)) {
    return true;
  }
  final library = element.library!;
  final uri = library.uri.toString();
  // Else `@override`, `@Deprecated`, `@pragma`, `package:meta`'s markers
  // and the core's own annotations advise nothing.
  if (library.isInSdk ||
      uri.startsWith('package:meta/') ||
      uri.startsWith('package:spring_core_dart/')) {
    return false;
  }
  return foreign.undeclaredAnnotations;
}

// Whether an advisor matches [annotation] by its type or a supertype of
// it (`class AdminOnly extends PreAuthorize`): the pointcuts test with
// `is`.
bool _namedByAdvisor(DartObject annotation, ForeignAdvice foreign) =>
    _namedIn(annotation, foreign.advisedAnnotations);

// Whether [annotations] (`package:x/y.dart#Transactional`) name the type
// of [annotation] or a supertype of it.
bool _namedIn(DartObject annotation, Set<String> annotations) {
  final type = annotation.type;
  return annotations.isNotEmpty &&
      [
        if (type is InterfaceType) ...[type, ...type.element.allSupertypes],
      ].any(
        (t) =>
            annotations.contains('${t.element.library.uri}#${t.element.name}'),
      );
}

// What the runtime's `MethodSignature` of [member] is, for matching only.
MethodSignature _signature(ProxyModel proxy, ProxyMember member) =>
    MethodSignature(
      name: member.name,
      declaringType: member.declaringType,
      declaringTypes: member.declaringTypes,
      targetType: proxy.targetType.element.name!,
      kind: switch (member.kind) {
        ProxyMemberKind.method => MemberKind.method,
        ProxyMemberKind.getter => MemberKind.getter,
        ProxyMemberKind.setter => MemberKind.setter,
      },
      returnType: _simpleName(member.returnType),
      parameterTypes: member.kind == ProxyMemberKind.method
          ? [for (final p in member.parameters) _simpleName(p.type)]
          : const [],
      parameterNames: [for (final p in member.parameters) p.name],
      annotationTypes: [
        for (final a in member.annotations) a.type!.element!.name!,
      ],
      targetTypes: proxy.targetTypeNames,
      targetAnnotationTypes: [
        for (final a in proxy.classAnnotations) a.type!.element!.name!,
      ],
      implementingTypes: member.implementingTypes,
      implementingTypeAnnotationTypes: member.implementingTypes.isEmpty
          ? null
          : [
              for (final a in member.implementingTypeAnnotations)
                a.type!.element!.name!,
            ],
      isProtected: member.isProtected,
    );

// Type name used in signatures (as the emitter writes it).
String _simpleName(DartType type) => switch (type) {
  InterfaceType() => type.element.name!,
  TypeParameterType() => type.element.name!,
  VoidType() => 'void',
  FunctionType() => 'Function',
  RecordType() => 'Record',
  _ => 'dynamic',
};
