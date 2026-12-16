// The SpEL of the annotations of proxied members, compiled: every field a
// package declares with `@SpelAttribute` (spel_declarations.dart), on the
// member, on what it overrides, or on its class. The scan compiles each
// expression with the member's types, reports what is wrong as a build
// error, and keeps what compiled; the emitter compiles it again with the
// types written out, into a function the member's `MethodSignature` lists,
// declared in the part `<library>.spring.spel.dart`:
//
// ```dart
// // @Cacheable('books', key: '#isbn') Future<Book> find(String isbn)
// // <library>.spring.spel.dart:
// Object? _$spelIsbn(SpelInput input) => (input.arguments[0] as String);
// // MethodSignature.of(r'find', ..., expressions: [
// //   CompiledExpression(Cacheable, r'key', r'#isbn', _$spelIsbn,
// //       operations: 2)])
// ```

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_provider.dart';
import 'package:code_builder/code_builder.dart'
    show Expression, literalNum, literalString, literalTrue, refer;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/expression.dart' as spel;
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler_mode.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_metadata.dart';

/// Where expressions are evaluated, as the build compiles them: a call
/// with its [parameters] (the arguments `#name`, `#p0`, `#a0`) and its
/// [result], on the [target] bean, written in the types of [library]. A
/// proxied member is one ([SpelPlace.ofMember]), an annotated method of a
/// bean another, a screen a place without a call.
final class SpelPlace {
  /// A place of [library]; without the rest, one with no call.
  const SpelPlace({
    required this.library,
    this.parameters = const [],
    this.result,
    this.target,
  });

  /// The place of [member] of [proxy]: its parameters, the value of its
  /// result (awaited), the proxy's target class.
  factory SpelPlace.ofMember(ProxyModel proxy, ProxyMember member) => SpelPlace(
    library: proxy.targetType.element.library,
    parameters: [
      for (final parameter in member.parameters)
        (name: parameter.name, type: parameter.type),
    ],
    result: _awaited(member.returnType),
    target: proxy.targetType,
  );

  /// The library whose classes the place is written in.
  final LibraryElement library;

  /// The parameters of the call, positional first.
  final List<({String name, DartType type})> parameters;

  /// What the call gives (the value of a `Future`); `null` without a call.
  final DartType? result;

  /// The class of the bean whose method is called; `null` without one.
  final InterfaceType? target;
}

/// An expression of a declared attribute, as the scan found it: whether it
/// [compiled], and what its scope needs again when the emitter compiles it
/// ([place], [contributions], [beans]).
final class MemberExpression {
  /// The expression [use] of [place].
  const MemberExpression(
    this.use, {
    required this.place,
    required this.compiled,
    required this.contributions,
    required this.beans,
    this.otherBeans = const {},
  });

  /// Where the expression is and what its package declares of it.
  final SpelExpressionUse use;

  /// Where it is evaluated.
  final SpelPlace place;

  /// Whether the build compiles it (else the advice interprets it).
  final bool compiled;

  /// The names beans add at run time.
  final SpelContributions contributions;

  /// The application's beans by name, with their classes.
  final Map<String, InterfaceType> beans;

  /// The beans of the context and of the starters by name.
  final Map<String, SpelBean> otherBeans;
}

/// The scope of [use], an expression evaluated at [place], for the
/// compiler: the arguments (`#name`, `#p0`, `#a0`), the variables and root
/// values the package declares, the root object, the [beans] and
/// [otherBeans] (the context's and the starters': one registered under a
/// condition is asked for with it, `input.bean(name, condition: ...)`), the
/// member policies of the classes and what beans add at run time
/// ([contributions]). Another bean name is read without a type, at run
/// time. [cast] writes a value read from the `SpelInput` as its type: the
/// scan passes the value itself, the emitter a cast.
SpelScope memberSpelScope(
  SpelExpressionUse use,
  SpelPlace place, {
  required Map<String, InterfaceType> beans,
  required Expression Function(Expression value, DartType type) cast,
  Map<String, SpelBean> otherBeans = const {},
  SpelContributions? contributions,
}) {
  final added = contributions ?? SpelContributions.none;
  // The generated code is not a part of the bean's library: it sees the
  // public members of its classes, as `dart:core` does.
  final core = place.library.typeProvider.objectType.element.library;
  final provider = core.typeProvider;
  final types = core.typeSystem;
  final unknown = types.leastUpperBound(
    provider.objectType,
    provider.nullType,
  );
  final input = refer('input');
  final declaration = use.declaration;

  SpelBinding read(Expression value, DartType? type) =>
      type != null && _writable(type)
      ? SpelBinding(type, cast(value, type))
      : SpelBinding(unknown, value);

  final result = place.result;
  DartType? valueType(SpelValueKind kind) => switch (kind) {
    SpelValueKind.result => result,
    SpelValueKind.resultElement => _elementOf(result, provider),
    SpelValueKind.argumentElement => _elementOf(
      _elementsArgument(use, place)?.type,
      provider,
    ),
    SpelValueKind.target => place.target,
  };
  Expression valueRead(SpelValueKind kind) => switch (kind) {
    SpelValueKind.result => input.property('result'),
    SpelValueKind.target => input.property('target'),
    _ => input.property('element'),
  };

  final variables = <String, SpelBinding>{};
  if (declaration.arguments) {
    // As the advice sets them: `#p0`, `#a0`, then the name, which wins.
    for (final (index, parameter) in place.parameters.indexed) {
      final binding = read(
        input.property('arguments').index(literalNum(index)),
        parameter.type,
      );
      variables['p$index'] = binding;
      variables['a$index'] = binding;
      variables[parameter.name] = binding;
    }
  }
  for (final MapEntry(key: name, value: kind)
      in declaration.variables.entries) {
    variables[name] = read(valueRead(kind), valueType(kind));
  }

  final rootType = declaration.root;
  final rootRead = rootType == null
      ? null
      : cast(input.property('root'), rootType);
  // The root's names the extensions cannot take (`keepRootNames`).
  final kept = rootType == null || !declaration.keepRootNames
      ? const <String>{}
      : _rootNames(rootType, core);
  return SpelScope(
    library: core,
    variables: variables,
    root: rootType == null ? null : SpelBinding(rootType, rootRead!),
    names: {
      if (rootRead != null)
        for (final MapEntry(key: name, value: kind)
            in declaration.rootValues.entries)
          if (valueType(kind) case final type? when _writable(type))
            name: SpelBinding(type, cast(valueRead(kind), type)),
    },
    beans: (name) {
      final byName = input
          .property('beans')
          .nullChecked
          .property('getBeanByName')
          .call([literalString(name, raw: true)]);
      if (beans.containsKey(name)) {
        return read(byName, beans[name]);
      }
      return switch (otherBeans[name]) {
        SpelBean(:final type, :final String condition) => read(
          input
              .property('bean')
              .call(
                [literalString(name, raw: true)],
                {'condition': literalString(condition, raw: true)},
              ),
          type,
        ),
        SpelBean(:final type) => read(byName, type),
        null => read(byName, null),
      };
    },
    beanNames: [...beans.keys, ...otherBeans.keys],
    memberPolicy: spelMemberPolicies(core),
    open: added.undeclared,
    otherExtensions: added.undeclaredNames,
    addedVariables: added.variables,
    addedNames: kept.isEmpty ? added.names : added.names.difference(kept),
    addedMember: added.members.isEmpty ? null : added.addsMember,
    keptRootNames: kept,
    untypedProperty: (target, name, nullSafe) => input
        .property('property')
        .call(
          [target, literalString(name, raw: true)],
          {
            if (nullSafe) 'nullSafe': literalTrue,
          },
        ),
  );
}

// The bare names of the root class [root]: those its `@SpelMembers` lets
// expressions use, else its public instance getters and methods.
Set<String> _rootNames(InterfaceType root, LibraryElement library) {
  if (SpelMemberPolicy.on(root.element) case final policy?) {
    return policy.names;
  }
  return {
    for (final type in [root, ...root.allSupertypes])
      if (!type.isDartCoreObject) ...[
        for (final getter in type.element.getters)
          if (!getter.isStatic && getter.isPublic) ?getter.name,
        for (final method in type.element.methods)
          if (!method.isStatic && method.isPublic) ?method.name,
      ],
  };
}

// [type] without its Future: what the advice gets of the call.
DartType _awaited(DartType type) {
  if (type is InterfaceType &&
      (type.isDartAsyncFuture || type.isDartAsyncFutureOr) &&
      type.typeArguments.length == 1) {
    return type.typeArguments.single;
  }
  return type;
}

// The type of an element of the collection [type]: of a List, Set or
// Iterable its element, of a Map an entry; null for anything else.
DartType? _elementOf(DartType? type, TypeProvider provider) {
  if (type is! InterfaceType) {
    return null;
  }
  for (final candidate in [type, ...type.allSupertypes]) {
    if (candidate.isDartCoreMap) {
      return _mapEntry(candidate, provider);
    }
    if (candidate.isDartCoreIterable) {
      return candidate.typeArguments.single;
    }
  }
  return null;
}

// `MapEntry<K, V>` of the map [map].
DartType? _mapEntry(InterfaceType map, TypeProvider provider) {
  final core = provider.objectType.element.library;
  final entry = core.exportNamespace.definedNames2['MapEntry'];
  return entry is ClassElement
      ? entry.instantiate(
          typeArguments: map.typeArguments,
          nullabilitySuffix: NullabilitySuffix.none,
        )
      : null;
}

// The parameter whose elements an argument element is: the one the
// attribute `elementsOf` names, else the only collection parameter.
({String name, DartType type})? _elementsArgument(
  SpelExpressionUse use,
  SpelPlace place,
) {
  final field = use.declaration.elementsOf;
  final named = field == null
      ? null
      : ConstantReader(use.annotation).peek(field)?.stringValue;
  if (named != null && named.isNotEmpty) {
    return place.parameters.where((p) => p.name == named).firstOrNull;
  }
  final collections = [
    for (final parameter in place.parameters)
      if (_isCollection(parameter.type)) parameter,
  ];
  return collections.length == 1 ? collections.single : null;
}

bool _isCollection(DartType type) =>
    type is InterfaceType &&
    [type, ...type.allSupertypes].any(
      (t) => t.isDartCoreIterable || t.isDartCoreMap,
    );

// Whether the generated code can write [type] in a cast: a public class
// whose type arguments are such classes too (no type parameter of a
// generic method or class).
bool _writable(DartType type) => switch (type) {
  InterfaceType(:final element, :final typeArguments) =>
    !type.isDartCoreObject &&
        element.isPublic &&
        typeArguments.every(_writable),
  _ => false,
};

/// Compiles the expressions of the declared attributes of every proxied
/// member of [build]'s module, as the scan of the module ends (every bean
/// is known): a problem is a build error of the member, and each member
/// learns its expressions ([ProxyMember.expressions]). A `@SpelContributes`
/// of an extension class of the module that declares a name its code
/// clearly does not give is a build error too.
Future<void> compileMemberExpressions(ModuleBuild build) async {
  final module = build.module;
  _checkDeclaredContributions(build);
  final proxies = [
    for (final bean in module.beans) ?bean.proxy,
    for (final bean in module.beans)
      if (bean.creation case InterfaceProxyCreation(:final model))
        model.signatures,
    for (final foreign in module.foreignProxies) foreign.proxy,
  ];
  if (proxies.isEmpty) {
    return;
  }
  final check = SpelExpressionCheck.of(build);
  for (final proxy in proxies) {
    for (final member in proxy.members) {
      final uses = memberExpressionUses(proxy, member);
      if (uses.isEmpty) {
        continue;
      }
      final place = SpelPlace.ofMember(proxy, member);
      member.expressions = [
        for (final use in uses)
          await check.check(
            use,
            place,
            owner: '${proxy.targetType.element.name}.${member.name}',
            element: _memberElement(proxy, member),
          ),
      ];
    }
  }
}

/// What checks and compiles the expressions of one module build: the
/// proxied members' ([compileMemberExpressions]), the annotated methods'
/// and those a part finds elsewhere (a screen's `@PreAuthorize`), with the
/// same beans, extensions and compiler mode ([SpelCompilerMode]), each
/// shadowing problem reported once.
final class SpelExpressionCheck {
  SpelExpressionCheck._(this.build);

  /// The check of [build], made once.
  static SpelExpressionCheck of(ModuleBuild build) =>
      _checks[build] ??= SpelExpressionCheck._(build);

  static final _checks = Expando<SpelExpressionCheck>('SpEL check');

  /// The module's build.
  final ModuleBuild build;

  /// The application's beans by name (and alias) that a compiled
  /// expression may name with their type: those of a public class the
  /// generated code can write; a factory bean gives another object.
  late final Map<String, InterfaceType> beans = {
    for (final bean in build.module.beans)
      if (bean.factoryObjectTypes == null && bean.type.element.isPublic)
        for (final name in [bean.name, ...bean.aliases]) name: bean.type,
  };

  /// What the beans that add names at run time add.
  late final SpelExtendingBeans extensions = SpelExtendingBeans(build);

  /// Whether the build writes compiled expressions
  /// (`spring.expression.compiler.mode`); a mode that is no mode is a build
  /// error, and the build goes on as with the default.
  late final bool compiles = () {
    var mode = SpelCompilerMode.mixed;
    build.collectErrors(() => mode = SpelCompilerMode.of(build.resources));
    return mode.compiles;
  }();

  final _reported = <String>{};

  /// Checks [use], an expression evaluated at [place] of [owner]
  /// (`Books.find`, `AdminPage`): what is wrong is a build error pointing
  /// at [element]; the answer says whether the build writes its compiled
  /// form.
  Future<MemberExpression> check(
    SpelExpressionUse use,
    SpelPlace place, {
    required String owner,
    required Element element,
  }) async {
    final contributions = await extensions.contributions(
      use.declaration.extendedBy,
      roots: [?use.declaration.root],
    );
    _checkShadowing(build, use, contributions, _reported);
    final others = _otherBeans ??= (await SpelBeans.of(
      build,
    )).forModule(build.module);
    final result = compileSpel(
      use.expression,
      memberSpelScope(
        use,
        place,
        beans: beans,
        otherBeans: others,
        cast: (value, type) => value,
        contributions: contributions,
      ),
    );
    if (result is SpelInvalid) {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          _problems('@${use.annotationClass.name} on $owner', use, [
            ...result.problems,
          ]),
          element: element,
        ),
      );
    }
    // An expression the interpreter's default operation limit could refuse
    // stays interpreted (`allowsCompiledExpressions`).
    return MemberExpression(
      use,
      place: place,
      compiled:
          compiles &&
          result is SpelCompiled &&
          result.operations <=
              spel.SpelParserConfiguration.defaultMaxOperations,
      contributions: contributions,
      beans: beans,
      otherBeans: others,
    );
  }

  // The beans of the context and of the starters, read at the first check.
  Map<String, SpelBean>? _otherBeans;
}

// Each `@SpelContributes` of an extension class of the module that
// declares a name or a variable its code clearly does not give: a build
// error, once for each class.
void _checkDeclaredContributions(ModuleBuild build) {
  final checked = <InterfaceElement>{};
  for (final bean in build.module.beans) {
    final element = bean.type.element;
    if (!isEvaluationContextExtension(bean.type) || !checked.add(element)) {
      continue;
    }
    for (final problem in undeclaredSpelContributions(element)) {
      build.collectErrors(
        () => throw InvalidGenerationSource(problem, element: element),
      );
    }
  }
}

// An extension that gives a name of the expressions' root (or one of the
// root values) would hide it: a build error, once for each attribute and
// name. Not where the root's names win (`keepRootNames`): there the
// extension's name serves other expressions.
void _checkShadowing(
  ModuleBuild build,
  SpelExpressionUse use,
  SpelContributions contributions,
  Set<String> reported,
) {
  final declaration = use.declaration;
  final root = declaration.root;
  if (root == null ||
      declaration.keepRootNames ||
      contributions.names.isEmpty) {
    return;
  }
  final policy = SpelMemberPolicy.on(root.element);
  final reserved = {...?policy?.names, ...declaration.rootValues.keys};
  for (final name in contributions.names.intersection(reserved)) {
    final bean = contributions.givers[name]?.first ?? 'an extension';
    final message =
        "$bean gives the name '$name' to the expressions of "
        '@${use.annotationClass.name}.${use.attribute}, where it is a name '
        'of ${root.element.name}: an EvaluationContextExtension must not '
        'shadow it. Rename it in the extension.';
    if (reported.add(message)) {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          message,
          element: use.declaration.element,
        ),
      );
    }
  }
}

// The build error of [problems] of [use] on [where] (`@Cacheable on
// Books.find`).
String _problems(
  String where,
  SpelExpressionUse use,
  List<SpelProblem> problems,
) {
  final expression = use.declaration.form == SpelTextForm.expression
      ? "'${use.expression}'"
      : use.shown;
  String at(SpelProblem problem) => problem.position < 0
      ? ''
      : ' at position ${use.offset + problem.position}';
  return [
    for (final problem in problems)
      _problem(where, use, expression, at(problem), problem.message),
  ].join('\n');
}

// The element a problem of [member] points at.
Element _memberElement(ProxyModel proxy, ProxyMember member) {
  final target = proxy.targetType;
  final library = target.element.library;
  final element =
      target.lookUpMethod(member.name, library) ??
      target.lookUpGetter(member.name, library) ??
      target.lookUpSetter(member.name, library) ??
      target.element;
  return element.baseElement;
}

// One problem of an expression [expression] of [use] on [where].
String _problem(
  String where,
  SpelExpressionUse use,
  String expression,
  String at,
  String message,
) =>
    '$where: the ${use.attribute} expression $expression is invalid$at: '
    '${_sentence(message)}';

// [message] ending with a full stop.
String _sentence(String message) =>
    message.endsWith('.') ? message : '$message.';

const _objectMembers = {'toString', 'noSuchMethod', '==', 'hashCode'};

/// The expressions of the declared attributes that apply to [member] of
/// [proxy]: those of its annotations (with the declarations it overrides
/// or implements) and, for a method, those of its class and the classes
/// above it, unless the member has an annotation of the same package that
/// holds expressions too (the class-level one may give way to it, as the
/// cache annotations do; the advice interprets it where it still applies).
/// One per annotation class, field and text.
List<SpelExpressionUse> memberExpressionUses(
  ProxyModel proxy,
  ProxyMember member,
) {
  final own = member.mergedAnnotations;
  final uses = [
    for (final annotation in own) ...spelExpressionUses(annotation),
  ];
  if (member.kind == ProxyMemberKind.method &&
      !_objectMembers.contains(member.name)) {
    final ownLibraries = {
      for (final annotation in own)
        if (holdsSpelAttributes(annotation)) annotation.type?.element?.library,
    };
    final levels = [
      if (member.implementingTypes.isNotEmpty)
        member.implementingTypeAnnotations
      else
        proxy.classAnnotations,
      ...member.superclassAnnotations,
    ];
    for (final level in levels) {
      for (final annotation in level) {
        if (!ownLibraries.contains(annotation.type?.element?.library) &&
            holdsSpelAttributes(annotation)) {
          uses.addAll(spelExpressionUses(annotation));
        }
      }
    }
  }
  final seen = <(InterfaceElement, String, String)>{};
  return [
    for (final use in uses)
      if (seen.add((use.annotationClass, use.attribute, use.expression))) use,
  ];
}

/// What the application's beans of the types that add names to expressions
/// at run time add: its own module's beans, and those the packages it
/// reaches register (their `spring_metadata.json`), as each class's
/// `@SpelContributes` says or its root object's declared type shows.
final class SpelExtendingBeans {
  /// The question asked of [build].
  SpelExtendingBeans(this.build);

  /// The module's build.
  final ModuleBuild build;

  final _classes = <InterfaceElement, List<(InterfaceElement?, String)>>{};
  final _answers = <String, SpelContributions>{};

  /// What the beans of [types] add together to expressions whose names
  /// [roots] already give (the expressions' root object, the roots of the
  /// extensions the build compiles through): an extension whose own root
  /// object is one of [roots] is the bridge that gives other expressions
  /// that root's names, and adds nothing here.
  Future<SpelContributions> contributions(
    List<InterfaceType> types, {
    List<InterfaceType> roots = const [],
  }) async {
    if (types.isEmpty) {
      return SpelContributions.none;
    }
    String name(InterfaceType type) =>
        '${type.element.library.uri}#${type.element.name}';
    final key = [
      for (final type in types) name(type),
      '|',
      for (final root in roots) name(root),
    ].join(' ');
    if (_answers[key] case final answer?) {
      return answer;
    }
    final found = SpelContributions();
    for (final type in types) {
      for (final (element, bean)
          in _classes[type.element] ??= await _beanClasses(type)) {
        final own = element == null ? null : extensionRootType(element);
        if (own != null &&
            roots.any(
              (root) =>
                  own.element == root.element ||
                  own.allSupertypes.any((t) => t.element == root.element),
            )) {
          continue;
        }
        found.addClass(element, bean: bean);
      }
    }
    return _answers[key] = found;
  }

  // The classes of the beans of [type], with how a message names each.
  Future<List<(InterfaceElement?, String)>> _beanClasses(
    InterfaceType type,
  ) async {
    final found = <(InterfaceElement?, String)>[];
    final checker = TypeChecker.fromStatic(type);
    for (final bean in build.module.beans) {
      if (checker.isAssignableFromType(bean.type)) {
        found.add((
          bean.type.element,
          "The bean '${bean.name}' (${bean.type.element.name})",
        ));
      } else if (bean.factoryObjectTypes?.where(checker.isAssignableFromType)
          case final objects? when objects.isNotEmpty) {
        found.add((objects.first.element, "The bean '${bean.name}'"));
      }
    }
    // The metadata of the module's own package lists its beans too (an
    // application's under bin/): those already found are the same beans.
    final own = {
      for (final (element, _) in found)
        if (element != null) (element.library.uri, element.name),
    };
    for (final element in await packageBeanClasses(
      build.buildStep,
      build.importablePackages ?? build.dependencies,
      type.element.name ?? '',
    )) {
      if (element != null &&
          own.contains((element.library.uri, element.name))) {
        continue;
      }
      found.add((
        element,
        element == null
            ? "A package's bean"
            : 'The bean of ${element.name} (${element.library.uri})',
      ));
    }
    return found;
  }
}
