// The SpEL of the annotated methods of beans (`BeanDefinition
// .annotatedMethods`), compiled: what a starter reads from the method it
// calls, not from a proxy, such as a bot route's `from:` or a
// `@RateLimiter`'s `key` on a controller's handler. The expressions are
// those of the fields declared with `@SpelAttribute` on the method's
// annotations and its class's, and those a part declares for an attribute
// of another package's annotation in the methods it reads it on
// ([SpelAttributeIn]): the `key` of spring_boot_dart's `@RateLimiter` is an
// expression about the request on a controller's handler and about the
// sender on a bot's handler. Each is checked as a proxied member's is, and
// the compiled ones go into the method's `IntrospectedMethod`:
//
// ```dart
// // @GetMapping('/reports') @RateLimiter('10/1m', key: '#{path}')
// IntrospectedMethod<Reports>(r'list', ..., expressions: [
//   CompiledExpression(RateLimiter, r'key', r'path', _$spelPath),
// ])
// ```

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/member_expressions.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';

/// A part's declaration of the SpEL of [attribute] of [annotation], an
/// annotation of another package, in the methods that carry one of
/// [methodsWith] (and on their class): how its expressions are written and
/// what they see is the `SpelAttribute` constant [declaration] names
/// (`package:<package>/<path>.dart#<name>`), in the starter that evaluates
/// them.
///
/// ```dart
/// // The web part: a @RateLimiter's key on a controller's handler.
/// SpelAttributeIn(
///   rateLimiter,
///   'key',
///   methodsWith: [requestMapping],
///   declaration:
///       'package:spring_boot_starter_web/src/ratelimit/rate_limit_key.dart'
///       '#rateLimitKeyExpressions',
/// )
/// ```
final class SpelAttributeIn {
  /// The declaration of [attribute] of [annotation] in the methods with
  /// one of [methodsWith].
  const SpelAttributeIn(
    this.annotation,
    this.attribute, {
    required this.methodsWith,
    required this.declaration,
  });

  /// The annotation whose field holds the expressions (its subclasses
  /// too).
  final TypeChecker annotation;

  /// The field.
  final String attribute;

  /// The annotations of the methods the declaration is for: the part's
  /// mappings.
  final List<TypeChecker> methodsWith;

  /// The URL of the `SpelAttribute` constant.
  final String declaration;

  /// Whether a method with [annotations] of its own is one the
  /// declaration is for.
  bool appliesTo(Iterable<DartObject> annotations) => annotations.any(
    (annotation) => switch (annotation.type) {
      final InterfaceType type => methodsWith.any(
        (checker) => checker.isAssignableFromType(type),
      ),
      _ => false,
    },
  );

  /// The expressions of [annotations] this declaration reads, as
  /// [declared] says they are written.
  Iterable<SpelExpressionUse> usesIn(
    Iterable<DartObject> annotations,
    SpelAttributeDeclaration declared,
  ) sync* {
    for (final held in annotations) {
      if (held.type case final InterfaceType type
          when annotation.isAssignableFromType(type)) {
        yield* spelAttributeUses(held, attribute, declared);
      }
    }
  }

  /// The constant [declaration] names, read as a `SpelAttribute`; `null`
  /// when the build cannot read its library (the application does not
  /// have the starter) or the library has no such constant.
  Future<SpelAttributeDeclaration?> resolve(BuildStep buildStep) async {
    final hash = declaration.indexOf('#');
    final AssetId asset;
    try {
      asset = AssetId.resolve(Uri.parse(declaration.substring(0, hash)));
    } on Object {
      return null;
    }
    final resolver = buildStep.resolver;
    if (!await buildStep.canRead(asset) || !await resolver.isLibrary(asset)) {
      return null;
    }
    final name = declaration.substring(hash + 1);
    final library = await resolver.libraryFor(asset);
    for (final variable in library.topLevelVariables) {
      if (variable.name == name) {
        return switch (variable.computeConstantValue()) {
          final value? => SpelAttributeDeclaration.fromObject(value, variable),
          null => null,
        };
      }
    }
    return null;
  }
}

/// Checks and compiles the expressions of the annotated methods of the
/// beans of [build]'s module, every bean known: those of the declared
/// fields of each method's annotations and its class's, and those the
/// [parts] declare ([PackageGeneration.spelAttributes]). A problem is a
/// build error of the method. An expression a proxied member of the bean
/// already has is the proxy's (method security, the cache): it is neither
/// checked again nor written into the method, which holds only what a
/// starter reads from the method it calls. Each method learns its
/// expressions ([AnnotatedMethodModel.expressions]); those of a proxy the
/// build then prunes come back to it ([giveUnproxiedExpressions]).
Future<void> compileAnnotatedMethodExpressions(
  ModuleBuild build,
  List<PackageGeneration> parts,
) async {
  final beans = [
    for (final bean in build.module.beans)
      if (bean.annotatedMethods.isNotEmpty) bean,
  ];
  if (beans.isEmpty) {
    return;
  }
  final declared = <(SpelAttributeIn, SpelAttributeDeclaration)>[
    for (final part in parts)
      for (final attribute in part.spelAttributes(build))
        if (await attribute.resolve(build.buildStep) case final declaration?)
          (attribute, declaration),
  ];
  final check = SpelExpressionCheck.of(build);
  for (final bean in beans) {
    final proxied = {
      for (final member in bean.proxy?.members ?? const <ProxyMember>[])
        member.name: {
          for (final expression in member.expressions) _key(expression.use),
        },
    };
    for (final method in bean.annotatedMethods) {
      final known = proxied[method.name] ?? const {};
      final uses = [
        for (final use in _usesOf(bean, method, declared))
          if (!known.contains(_key(use))) use,
      ];
      if (uses.isEmpty) {
        continue;
      }
      final owner = '${bean.type.element.name}.${method.name}';
      final place = SpelPlace(
        library: bean.type.element.library,
        parameters: [
          for (final parameter in method.parameters)
            (name: parameter.name, type: parameter.type),
        ],
        result: method.valueType,
        target: bean.type,
      );
      method.expressions = [
        for (final use in uses)
          await check.check(
            use,
            place,
            owner: owner,
            element: _methodElement(bean.type, method.name),
          ),
      ];
    }
  }
}

/// Gives each annotated method of the beans of [module] the expressions
/// of its proxied member that no proxy evaluates after all, once the build
/// has pruned the proxies (`analyzeAop`): the bean's proxy class is not
/// written (no pointcut of the application matches the bean, or the bean
/// cannot be proxied), or it leaves the member out (no pointcut matches
/// the member). [compileAnnotatedMethodExpressions] left them to the
/// proxy; without this, nothing would list them, and the code that calls
/// the method itself (a bean post-processor reading an `@Audited` of the
/// application's own) would interpret them.
void giveUnproxiedExpressions(ModuleModel module) {
  for (final bean in module.beans) {
    final proxy = bean.proxy;
    if (proxy == null || bean.annotatedMethods.isEmpty || proxy.deferred) {
      continue;
    }
    final written = !proxy.pruned && proxy.unavailableReason == null;
    final unproxied = {
      for (final member in proxy.members)
        if (member.expressions.isNotEmpty &&
            (!written || !(proxy.advisedMembers?.contains(member) ?? true)))
          member.name: member.expressions,
    };
    if (unproxied.isEmpty) {
      continue;
    }
    for (final method in bean.annotatedMethods) {
      final given = unproxied[method.name];
      if (given == null) {
        continue;
      }
      final own = {
        for (final expression in method.expressions) _key(expression.use),
      };
      method.expressions = [
        ...method.expressions,
        for (final expression in given)
          if (own.add(_key(expression.use))) expression,
      ];
    }
  }
}

// The expressions of [method] of [bean]: its annotations' and its
// class's, declared fields and [declared] attributes, one per annotation
// class, attribute and text.
List<SpelExpressionUse> _usesOf(
  BeanModel bean,
  AnnotatedMethodModel method,
  List<(SpelAttributeIn, SpelAttributeDeclaration)> declared,
) {
  final own = [...method.annotations, ...method.declaringTypeAnnotations];
  final all = [...own, ...bean.annotations];
  final uses = [
    for (final annotation in all) ...spelExpressionUses(annotation),
    for (final (attribute, declaration) in declared)
      if (attribute.appliesTo(own)) ...attribute.usesIn(all, declaration),
  ];
  final seen = <(InterfaceElement, String, String)>{};
  return [
    for (final use in uses)
      if (seen.add(_key(use))) use,
  ];
}

(InterfaceElement, String, String) _key(SpelExpressionUse use) =>
    (use.annotationClass, use.attribute, use.expression);

// The element a problem of the method [name] of [type] points at.
Element _methodElement(InterfaceType type, String name) =>
    (type.lookUpMethod(name, type.element.library) ?? type.element).baseElement;
