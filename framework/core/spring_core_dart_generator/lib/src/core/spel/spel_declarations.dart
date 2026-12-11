// What packages declare of the SpEL in their annotations, read from the
// packages themselves: the fields of an annotation that hold expressions
// (`@SpelAttribute` of spring_core_dart, with the root, variables and form
// of their expressions), the members of a class expressions may use
// (`@SpelMembers`) and the names a bean adds at run time
// (`@SpelContributes`). The build compiles what is declared; a package adds
// an annotation with expressions without any change here.
//
// ```dart
// // In a package: `key` of @Cacheable holds an expression.
// @SpelAttribute(root: CacheExpressionRoot)
// final String? key;
//
// // In the build: every expression of one annotation, nested ones too.
// for (final use in spelExpressionUses(annotation)) {
//   compileSpel(use.expression, scopeOf(use.declaration));
// }
// ```

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/spel/extension_code_names.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';

const TypeChecker _spelAttribute = TypeChecker.typeNamedLiterally(
  'SpelAttribute',
  inPackage: 'spring_core_dart',
);
const TypeChecker _spelMembers = TypeChecker.typeNamedLiterally(
  'SpelMembers',
  inPackage: 'spring_core_dart',
);
const TypeChecker _spelContributes = TypeChecker.typeNamedLiterally(
  'SpelContributes',
  inPackage: 'spring_core_dart',
);

/// A value of the call an expression reads (`SpelValue` of
/// spring_core_dart).
enum SpelValueKind {
  /// What the method returned, awaited.
  result,

  /// An element of the collection the method returned.
  resultElement,

  /// An element of the collection argument of `elementsOf`.
  argumentElement,

  /// The bean whose method is called.
  target,
}

/// How an attribute's text holds its expressions (`SpelForm`).
enum SpelTextForm {
  /// The whole text.
  expression,

  /// `#{...}` parts.
  template,
}

/// What a `@SpelAttribute` on a field of an annotation class says of the
/// field's expressions, or what a starter declares for an attribute of
/// another package's annotation in the places it reads it
/// (`SpelAttributeIn`).
final class SpelAttributeDeclaration {
  /// The declaration on [element].
  const SpelAttributeDeclaration({
    required this.element,
    this.root,
    this.rootValues = const {},
    this.variables = const {},
    this.arguments = true,
    this.form = SpelTextForm.expression,
    this.elementsOf,
    this.extendedBy = const [],
    this.keepRootNames = false,
  });

  /// The field it is on, or the constant that holds it: what a problem of
  /// the declaration points at.
  final Element element;

  /// The class of the root object, or `null`.
  final InterfaceType? root;

  /// Members of the root typed by a value of the call.
  final Map<String, SpelValueKind> rootValues;

  /// Variables set from the call, by name without `#`.
  final Map<String, SpelValueKind> variables;

  /// Whether the arguments are variables (`#name`, `#p0`, `#a0`).
  final bool arguments;

  /// How the text holds its expressions.
  final SpelTextForm form;

  /// The annotation field naming the parameter whose elements are
  /// [SpelValueKind.argumentElement].
  final String? elementsOf;

  /// Bean types that add names at run time.
  final List<InterfaceType> extendedBy;

  /// Whether the root's names win over those the beans of [extendedBy]
  /// add (`SpelAttribute.keepRootNames`).
  final bool keepRootNames;

  /// The declaration on [field], or `null` when it has none.
  static SpelAttributeDeclaration? of(FieldElement field) {
    final annotation = _spelAttribute.firstAnnotationOf(
      field,
      throwOnUnresolved: false,
    );
    return annotation == null ? null : fromObject(annotation, field);
  }

  /// The declaration [attribute], a `SpelAttribute` constant, made by
  /// [element].
  static SpelAttributeDeclaration fromObject(
    DartObject attribute,
    Element element,
  ) {
    final reader = ConstantReader(attribute);
    Map<String, SpelValueKind> values(String name) {
      final map = reader.peek(name)?.mapValue ?? const {};
      return {
        for (final MapEntry(:key, :value) in map.entries)
          if (key?.toStringValue() case final name?)
            if (_enumName(value) case final kind?) name: _valueKind(kind),
      };
    }

    final formName = _enumName(reader.peek('form')?.objectValue) ?? '';
    final elementsOf = reader.peek('elementsOf');
    return SpelAttributeDeclaration(
      element: element,
      root: switch (reader.peek('root')?.typeValue) {
        final InterfaceType type => type,
        _ => null,
      },
      rootValues: values('rootValues'),
      variables: values('variables'),
      arguments: reader.peek('arguments')?.boolValue ?? true,
      form: SpelTextForm.values.firstWhere(
        (value) => value.name == formName,
        orElse: () => SpelTextForm.expression,
      ),
      elementsOf: elementsOf == null || elementsOf.isNull
          ? null
          : elementsOf.stringValue,
      extendedBy: [
        for (final type
            in reader.peek('extendedBy')?.listValue ?? const <DartObject>[])
          if (type.toTypeValue() case final InterfaceType interface) interface,
      ],
      keepRootNames: reader.peek('keepRootNames')?.boolValue ?? false,
    );
  }

  static SpelValueKind _valueKind(String name) => SpelValueKind.values
      .firstWhere((kind) => kind.name == name, orElse: () => .result);

  // The name of the enum constant [value].
  static String? _enumName(DartObject? value) =>
      value?.variable?.name ?? value?.getField('_name')?.toStringValue();
}

/// One expression of a declared attribute: [expression], at [offset] of the
/// attribute [attribute]'s [text], of the annotation [annotation] (of the
/// class [annotationClass]), declared by [declaration].
final class SpelExpressionUse {
  /// A use found in [annotation].
  const SpelExpressionUse({
    required this.annotation,
    required this.annotationClass,
    required this.attribute,
    required this.text,
    required this.expression,
    required this.offset,
    required this.declaration,
  });

  /// The annotation that holds it (one inside another, for `@Caching`).
  final DartObject annotation;

  /// The class of [annotation].
  final InterfaceElement annotationClass;

  /// The field's name.
  final String attribute;

  /// The field's whole text.
  final String text;

  /// The expression.
  final String expression;

  /// Where [expression] starts in [text].
  final int offset;

  /// What the package declares of the field.
  final SpelAttributeDeclaration declaration;

  /// The expression as written in a message: the whole text, or the
  /// `#{...}` part of a template.
  String get shown => switch (declaration.form) {
    SpelTextForm.expression => expression,
    SpelTextForm.template => '#{$expression}',
  };
}

/// Every expression of the declared attributes of [annotation], and of the
/// annotations it holds in its fields (`@Caching(cacheable: [...])`).
Iterable<SpelExpressionUse> spelExpressionUses(DartObject annotation) sync* {
  final type = annotation.type;
  if (type is! InterfaceType) {
    return;
  }
  final element = type.element;
  for (final field in _instanceFields(element)) {
    final value = _fieldOf(annotation, field.name ?? '');
    if (value == null || value.isNull) {
      continue;
    }
    final declaration = SpelAttributeDeclaration.of(field);
    if (declaration != null) {
      yield* _usesOf(annotation, element, field.name!, value, declaration);
      continue;
    }
    // Annotations held by the annotation.
    for (final held in value.toListValue() ?? [value]) {
      if (held.type case final InterfaceType heldType
          when _declaresAttributes(heldType.element)) {
        yield* spelExpressionUses(held);
      }
    }
  }
}

/// The expressions of [attribute] of [annotation] as [declaration] says
/// they are written: a starter's declaration of another package's
/// annotation (`SpelAttributeIn`). None when the annotation has no such
/// field, or no text in it.
Iterable<SpelExpressionUse> spelAttributeUses(
  DartObject annotation,
  String attribute,
  SpelAttributeDeclaration declaration,
) sync* {
  final type = annotation.type;
  final value = _fieldOf(annotation, attribute);
  if (type is! InterfaceType || value == null || value.isNull) {
    return;
  }
  yield* _usesOf(annotation, type.element, attribute, value, declaration);
}

// The expressions of the text [value] of the field [attribute] of
// [annotation] (of the class [element]), declared by [declaration].
Iterable<SpelExpressionUse> _usesOf(
  DartObject annotation,
  InterfaceElement element,
  String attribute,
  DartObject value,
  SpelAttributeDeclaration declaration,
) sync* {
  final text = value.toStringValue();
  if (text == null || text.trim().isEmpty) {
    return;
  }
  for (final (expression, offset) in spelExpressionsIn(
    text,
    declaration.form,
  )) {
    // The run time resolves a `${property}` first, so the expression is
    // known only then: the advice interprets it.
    if (declaration.form != SpelTextForm.expression &&
        expression.contains(r'${')) {
      continue;
    }
    yield SpelExpressionUse(
      annotation: annotation,
      annotationClass: element,
      attribute: attribute,
      text: text,
      expression: expression,
      offset: offset,
      declaration: declaration,
    );
  }
}

// The field [name] of [object], declared by its class or a superclass (a
// composed annotation, `class Keyed extends Cacheable`, holds the fields
// of its superclass in `(super)`).
DartObject? _fieldOf(DartObject object, String name) {
  for (DartObject? current = object; current != null;) {
    if (current.getField(name) case final value?) {
      return value;
    }
    current = current.getField('(super)');
  }
  return null;
}

final _declaring = Expando<bool>('declares SpEL attributes');

// Whether a field of [element] is declared with @SpelAttribute.
bool _declaresAttributes(InterfaceElement element) =>
    _declaring[element] ??= _instanceFields(
      element,
    ).any((field) => _spelAttribute.hasAnnotationOf(field));

Iterable<FieldElement> _instanceFields(InterfaceElement element) => [
  for (final type in [element.thisType, ...element.allSupertypes])
    if (!type.isDartCoreObject)
      for (final field in type.element.fields)
        if (!field.isStatic && field.isOriginDeclaration) field,
];

/// Whether [annotation] holds a declared attribute, itself or in an
/// annotation it holds.
bool holdsSpelAttributes(DartObject annotation) {
  final type = annotation.type;
  if (type is! InterfaceType) {
    return false;
  }
  if (_declaresAttributes(type.element)) {
    return true;
  }
  for (final field in _instanceFields(type.element)) {
    final value = _fieldOf(annotation, field.name ?? '');
    for (final held in value?.toListValue() ?? const <DartObject>[]) {
      if (holdsSpelAttributes(held)) {
        return true;
      }
    }
  }
  return false;
}

/// The expressions of [text] in [form], each with its offset: the whole
/// text, or the parts of a template (`#{...}`), whose braces count the
/// braces and skip the quotes inside. (A query's `:#{...}` parameters are
/// the data part's: `@QueryAnnotation` marks a store's query annotation.)
List<(String, int)> spelExpressionsIn(String text, SpelTextForm form) {
  if (form == SpelTextForm.expression) {
    return [(text, 0)];
  }
  final found = <(String, int)>[];
  var index = 0;
  while (index < text.length - 1) {
    final start = text.indexOf('#{', index);
    if (start < 0) {
      break;
    }
    final end = _expressionEnd(text, start + 2);
    if (end < 0) {
      break;
    }
    final raw = text.substring(start + 2, end);
    final trimmed = raw.trimLeft();
    found.add((
      trimmed.trimRight(),
      start + 2 + (raw.length - trimmed.length),
    ));
    index = end + 1;
  }
  return found;
}

// The index of the `}` that closes an expression starting at [start]: braces
// inside it (inline lists and maps) are counted, quoted text is skipped.
int _expressionEnd(String text, int start) {
  var depth = 0;
  String? quote;
  for (var index = start; index < text.length; index++) {
    final char = text[index];
    if (quote != null) {
      if (char == quote) {
        quote = null;
      }
    } else if (char == "'" || char == '"') {
      quote = char;
    } else if (char == '{') {
      depth++;
    } else if (char == '}') {
      if (depth == 0) {
        return index;
      }
      depth--;
    }
  }
  return -1;
}

/// The members of a class expressions may use, as its `@SpelMembers` says.
final class SpelMemberPolicy {
  /// The policy of [owner].
  const SpelMemberPolicy(this.owner, this.compiled, this.interpreted);

  /// The class that carries the annotation.
  final InterfaceElement owner;

  /// The members the build compiles.
  final Set<String> compiled;

  /// The names left to the interpreter.
  final Set<String> interpreted;

  /// Every name expressions may use.
  Set<String> get names => {...compiled, ...interpreted};

  static final _policies = Expando<SpelMemberPolicy>('SpEL member policy');
  static final _none = Expando<bool>('no SpEL member policy');

  /// The policy [element] carries itself, or `null`.
  static SpelMemberPolicy? on(InterfaceElement element) {
    if (_none[element] ?? false) {
      return null;
    }
    if (_policies[element] case final policy?) {
      return policy;
    }
    final annotation = _spelMembers.firstAnnotationOf(
      element,
      throwOnUnresolved: false,
    );
    if (annotation == null) {
      _none[element] = true;
      return null;
    }
    final reader = ConstantReader(annotation);
    Set<String> names(String field) => {
      for (final name in reader.peek(field)?.setValue ?? const <DartObject>{})
        ?name.toStringValue(),
    };
    return _policies[element] = SpelMemberPolicy(
      element,
      names('compiled'),
      names('interpreted'),
    );
  }

  /// The policy that governs the member [name] of [type]: that of the
  /// nearest class among [type] and its supertypes whose policy names it,
  /// or that declares it; `null` when no such class has one.
  static SpelMemberPolicy? governing(
    InterfaceType type,
    String name,
    LibraryElement library,
  ) {
    for (final candidate in [type, ...type.allSupertypes]) {
      final policy = on(candidate.element);
      if (policy == null) {
        continue;
      }
      if (policy.names.contains(name) ||
          candidate.lookUpGetter(name, library) != null ||
          candidate.lookUpMethod(name, library) != null) {
        return policy;
      }
    }
    return null;
  }
}

/// The `@SpelContributes` on [element], or `null`.
DartObject? spelContributesOf(InterfaceElement element) =>
    _spelContributes.firstAnnotationOf(element, throwOnUnresolved: false);

const TypeChecker _evaluationContextExtension = TypeChecker.typeNamedLiterally(
  'EvaluationContextExtension',
  inPackage: 'spring_core_dart',
);

/// Whether [type] is an `EvaluationContextExtension` of spring_core_dart.
bool isEvaluationContextExtension(InterfaceType type) =>
    _evaluationContextExtension.isAssignableFromType(type);

/// The declared type of the `rootObject` of the extension class [element],
/// or `null` when it is `Object` or unknown.
InterfaceType? extensionRootType(InterfaceElement element) {
  final getter = element.thisType.lookUpGetter('rootObject', element.library);
  final type = getter?.returnType;
  return type is InterfaceType && !type.isDartCoreObject ? type : null;
}

/// The names the declared type of the `rootObject` of the extension class
/// [element] shows: those its `@SpelMembers` lets expressions use, else
/// its public members; `null` when the type is `Object` or unknown.
Set<String>? extensionRootNames(InterfaceElement element) {
  final root = extensionRootType(element);
  if (root == null) {
    return null;
  }
  final policy = [
    root,
    ...root.allSupertypes,
  ].map((type) => SpelMemberPolicy.on(type.element)).nonNulls.firstOrNull;
  return policy?.names ??
      {
        for (final member in [
          ...root.element.getters,
          ...root.element.methods,
          for (final supertype in root.allSupertypes)
            if (!supertype.isDartCoreObject) ...[
              ...supertype.element.getters,
              ...supertype.element.methods,
            ],
        ])
          if (member.isPublic && !member.isStatic) ?member.name,
      };
}

/// The problems of the `@SpelContributes` of the extension class
/// [element]: each name or variable it declares that its code clearly does
/// not give. A name is clear when the code shows everything that could give
/// one (a literal id, literal properties and functions, a root object of a
/// class the build reads or a map literal, and no `customize` that could
/// read more of the root object); a variable when the functions are
/// literal and no `customize` may set one. Empty without the annotation.
List<String> undeclaredSpelContributions(InterfaceElement element) {
  final annotation = spelContributesOf(element);
  if (annotation == null) {
    return const [];
  }
  final code = ExtensionCodeNames.of(element);
  final rootNames = extensionRootNames(element);
  final reader = ConstantReader(annotation);
  Set<String> strings(String field) => {
    for (final name
        in reader.peek(field)?.objectValue.toSetValue() ?? const <DartObject>{})
      ?name.toStringValue(),
  };
  final problems = <String>[];
  final properties = code.properties;
  final functions = code.functions;
  final id = code.id;
  final rootShown =
      !code.overridesRoot ||
      code.rootKeys != null ||
      (rootNames != null && !code.customizes);
  if (id != null && properties != null && functions != null && rootShown) {
    final given = {
      id,
      ...properties,
      ...functions,
      ...?code.rootKeys,
      ...?rootNames,
    };
    final missing = [
      for (final name in strings('names'))
        if (!given.contains(name)) name,
    ];
    if (missing.isNotEmpty) {
      problems.add(
        '@SpelContributes on ${element.name} declares names its code does '
        'not give: ${missing.join(', ')}. Its code gives '
        '${(given.toList()..sort()).join(', ')}. Take them out of the '
        'declaration, or give them.',
      );
    }
  }
  if (functions != null && !code.customizes) {
    final missing = [
      for (final name in strings('variables'))
        if (!functions.contains(name)) '#$name',
    ];
    if (missing.isNotEmpty) {
      problems.add(
        '@SpelContributes on ${element.name} declares variables its code '
        'does not set: ${missing.join(', ')}. Its functions are its only '
        'variables, as it does not override customize. Take them out of the '
        'declaration, or give them.',
      );
    }
  }
  return problems;
}

/// The names beans add to expressions at run time, as their root objects'
/// declared types show, their code shows and their classes'
/// `@SpelContributes` say: those expressions are left to the interpreter.
final class SpelContributions {
  /// What the beans add; [undeclared] when one may add names, members and
  /// variables the build cannot see, [undeclaredNames] bare names only.
  SpelContributions({
    this.undeclared = false,
    this.undeclaredNames = false,
    Set<String> variables = const {},
    Set<String> names = const {},
    Map<InterfaceElement, Set<String>> members = const {},
  }) : variables = {...variables},
       names = {...names},
       members = {
         for (final MapEntry(:key, :value) in members.entries) key: {...value},
       };

  /// Nothing added.
  static final none = SpelContributions();

  /// Whether a bean may add names the build cannot see anywhere (its
  /// `customize`, or a bean whose class the build cannot find): every
  /// variable, bare name or member the build does not know may be one.
  bool undeclared;

  /// Whether a bean may add bare names the build cannot see (its
  /// properties, functions or a root object of type `Object`,
  /// undeclared): every bare name the build does not know may be one.
  bool undeclaredNames;

  /// The variables and functions added, without `#`.
  final Set<String> variables;

  /// The bare names and methods added.
  final Set<String> names;

  /// The members added on the instances of each class.
  final Map<InterfaceElement, Set<String>> members;

  /// The beans that add each of [names], as messages name them, in the
  /// order they were found: a name more than one adds is refused in an
  /// expression that reads it bare.
  final givers = <String, List<String>>{};

  // The classes of [givers]: a bean found twice (in the module and in a
  // package's metadata) gives a name once.
  final _giverClasses = <String, Set<InterfaceElement>>{};

  // Records that the bean [bean] of the class [element] adds [name].
  void _give(String name, InterfaceElement element, String bean) {
    names.add(name);
    if ((_giverClasses[name] ??= {}).add(element)) {
      (givers[name] ??= []).add(bean);
    }
  }

  /// Whether nothing is added.
  bool get isEmpty =>
      !undeclared &&
      !undeclaredNames &&
      variables.isEmpty &&
      names.isEmpty &&
      members.isEmpty;

  /// Adds what [element], the class of the bean [bean] that adds names,
  /// gives: the names the declared type of its `rootObject` shows, those
  /// its code shows ([ExtensionCodeNames]: the literal of its
  /// `extensionId`, the literal keys of what its `properties`, `functions`
  /// and `rootObject` return) and what it declares with `@SpelContributes`.
  /// What neither the code nor the declaration shows may be anything: an
  /// extension that overrides `customize` makes [undeclared] `true`; one
  /// whose properties, functions or root object of type `Object` are not
  /// literals, [undeclaredNames].
  void addClass(InterfaceElement? element, {String bean = ''}) {
    if (element == null) {
      undeclared = true;
      return;
    }
    _addRootNames(element, bean);
    final code = ExtensionCodeNames.of(element);
    for (final name in [
      ?code.id,
      ...?code.properties,
      ...?code.functions,
      ...?code.rootKeys,
    ]) {
      _give(name, element, bean);
    }
    final annotation = spelContributesOf(element);
    if (annotation == null) {
      if (code.customizes) {
        undeclared = true;
      }
      if (code.properties == null ||
          code.functions == null ||
          (code.rootKeys == null && extensionRootType(element) == null)) {
        undeclaredNames = true;
      }
      return;
    }
    final reader = ConstantReader(annotation);
    Set<String> strings(DartObject? set) => {
      for (final name in set?.toSetValue() ?? const <DartObject>{})
        ?name.toStringValue(),
    };
    variables.addAll(strings(reader.peek('variables')?.objectValue));
    for (final name in strings(reader.peek('names')?.objectValue)) {
      _give(name, element, bean);
    }
    final map = reader.peek('members')?.mapValue ?? const {};
    for (final MapEntry(:key, :value) in map.entries) {
      if (key?.toTypeValue() case final InterfaceType type) {
        (members[type.element] ??= {}).addAll(strings(value));
      }
    }
  }

  // The names the declared type of the extension class's root object
  // shows: those its `@SpelMembers` lets expressions use, else its public
  // members.
  void _addRootNames(InterfaceElement element, String bean) {
    for (final name in extensionRootNames(element) ?? const <String>{}) {
      _give(name, element, bean);
    }
  }

  /// Whether a bean may give the member [name] to a value of [type]: one
  /// adds it on a class that [type] is, or that is one of [type]'s
  /// subclasses (the value may be one).
  bool addsMember(InterfaceType type, String name) {
    for (final MapEntry(key: owner, value: added) in members.entries) {
      if (!added.contains(name)) {
        continue;
      }
      if (owner == type.element ||
          type.allSupertypes.any((supertype) => supertype.element == owner) ||
          owner.allSupertypes.any(
            (supertype) => supertype.element == type.element,
          )) {
        return true;
      }
    }
    return false;
  }
}

/// The members expressions may use of the classes [library] sees, as the
/// classes' `@SpelMembers` say, for `SpelScope.memberPolicy`.
SpelMemberPolicyView? Function(InterfaceType type, String name)
spelMemberPolicies(LibraryElement library) => (type, name) {
  final policy = SpelMemberPolicy.governing(type, name, library);
  return policy == null
      ? null
      : SpelMemberPolicyView(
          policy.owner.name ?? '',
          policy.compiled,
          policy.interpreted,
        );
};
