import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/cached_queries.dart';
import 'package:dart_spring_language_server/src/completion.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:dart_spring_language_server/src/diagnostics/problem.dart';
import 'package:dart_spring_language_server/src/project_model.dart';
import 'package:dart_spring_language_server/src/repository_scan.dart';
import 'package:dart_spring_language_server/src/strings/roles/security_expression_role.dart';
import 'package:dart_spring_language_server/src/strings/roles/spel_contributes_role.dart';
import 'package:dart_spring_language_server/src/strings/roles/spel_scopes.dart';
import 'package:dart_spring_language_server/src/strings/spel_paths.dart';
import 'package:dart_spring_language_server/src/symbols/source_range.dart';
import 'package:dart_spring_language_server/src/symbols/target.dart';
// The SpEL tokenizer is not exported: the checks read its tokens.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/tokenizer.dart';
import 'package:spring_core_dart_generator/query_syntax.dart';

// The variables every query expression has besides the parameters.
final _builtinVariable = RegExp(r'^(root|this|entityName|methodName|[pa]\d+)$');

/// The places of the arguments in the text of a repository method's query,
/// whatever its language (`@Query`'s SQL, `@PostgrestQuery`'s query
/// parameters): `:name`, a parameter of the method, and `:#{...}`, a SpEL
/// expression whose `#name`, `#p0` and `#a0` are the arguments, beside
/// `#root`, `#entityName` and `#methodName`, and whose beans are the
/// application's.
///
/// The SpEL is checked, followed and completed by the SpEL editor, with the
/// method's parameters and their types; a parameter goes to its
/// declaration.
final class QueryPlaces {
  /// The places, over [model].
  QueryPlaces(this.model);

  /// What the workspace knows.
  final ProjectModel model;

  /// Calls [report] with each problem of [expression], the SpEL of a place
  /// of [method] in the file [path], at offsets of [expression]: invalid
  /// SpEL, an unknown bean or member, a member that gives a `Future`, a
  /// variable that is no parameter, a name of an extension whose package is
  /// missing, a bare name two extensions give. Adds the variables it reads
  /// to [used].
  void expressionProblems(
    DartFile file,
    String path,
    QueryMethod method,
    String expression,
    Set<String> used,
    void Function(int start, int end, String message, {bool error}) report,
  ) {
    if (expression.contains(r'${')) {
      return; // placeholders are resolved first
    }
    final issues = model.spel.issuesIn(path, expression);
    final invalid = issues.any((i) => i.message.startsWith('SpEL:'));
    for (final issue in [
      ...issues,
      if (!invalid) ...model.spelPaths.issues(expression, _env(file, method)),
      if (!invalid)
        ...model.spelPaths.asynchronousIssues(expression, _env(file, method)),
    ]) {
      if (expression.substring(issue.start, issue.end) == '@environment' &&
          issue.message.startsWith("Unknown bean 'environment'")) {
        continue; // the environment is always there
      }
      report(issue.start, issue.end, issue.message, error: issue.error);
    }
    if (invalid) {
      return;
    }
    final names = [for (final p in method.parameters) p.name];
    for (final (name, start, end) in _variables(expression)) {
      used.add(name);
      if (names.contains(name) || _builtinVariable.hasMatch(name)) {
        continue;
      }
      final guess = closestName(name, names);
      final didYouMean = guess == null ? '' : ". Did you mean '#$guess'?";
      final listed = names.isEmpty
          ? ''
          : '; parameters: ${names.map((n) => '#$n').join(', ')}';
      report(
        start - 1,
        end,
        "Unknown variable '#$name'$didYouMean$listed",
        error: true,
      );
    }
    _missingExtensionProblems(path, expression, report);
    _ambiguousNameProblems(path, expression, report);
  }

  // A bare name more than one extension the build knows gives: Spring
  // Security's, its package reached, and the extension beans of the
  // workspace whose @SpelContributes declares it (`:#{principal}` beside a
  // bean that declares `principal`): the build's error.
  void _ambiguousNameProblems(
    String path,
    String expression,
    void Function(int start, int end, String message, {bool error}) report,
  ) {
    final packages = model.metadataFor(path).packageRoots;
    final reached = [
      for (final description in queryExtensionDescriptions)
        if (packages.containsKey(description.package)) description,
    ];
    final tokens = Tokenizer(expression).process();
    for (final i in SecurityExpressionRole.rootNames(expression, tokens)) {
      final token = tokens[i];
      final name = expression.substring(token.start, token.end);
      final method =
          i + 1 < tokens.length && tokens[i + 1].kind == TokenKind.lparen;
      final problem = extensionNameAmbiguity(
        name,
        ids: [
          for (final description in reached)
            if ((!method && description.id == name) ||
                description.names.contains(name))
              description.id,
        ],
        beans: _extensionBeansGiving(name),
        method: method,
      );
      if (problem != null) {
        report(token.start, token.end, problem, error: true);
      }
    }
  }

  // The extension beans of the workspace whose @SpelContributes declares
  // [name], each as the build names it.
  List<String> _extensionBeansGiving(String name) => [
    for (final bean in model.beans.beans)
      if (bean.kind == BeanKind.component && !bean.fromMetadata)
        for (final info in model.classes.classesNamed(bean.typeName))
          if (model.classes
                  .supertypesOf(info.name)
                  .contains('EvaluationContextExtension') &&
              info.annotations.any(
                (annotation) => SpelContributesRole.declaredNames(
                  annotation,
                ).contains(name),
              ))
            "The bean '${bean.name}' (${bean.typeName})",
  ];

  /// Adds to [problems] the build's error of each cache annotation of
  /// [method] (in [file], at [path]) whose key does not read the user who
  /// calls that [expressions], the SpEL of its query, read: the key comes
  /// from the arguments, so every user would get the rows cached for
  /// another one. The annotation is marked.
  void cachedQueryProblems(
    DartFile file,
    String path,
    QueryMethod method,
    List<String> expressions,
    List<Problem> problems,
  ) {
    final packages = model.metadataFor(path).packageRoots;
    final extensions = [
      for (final description in queryExtensionDescriptions)
        if (packages.containsKey(description.package)) description,
    ];
    final query = CallerReads.of(expressions, extensions);
    if (query.isEmpty) {
      return;
    }
    final declaration = method.method.thisOrAncestorOfType<ClassDeclaration>();
    final where =
        '${declaration?.namePart.typeName.lexeme}.'
        '${method.method.name.lexeme}';
    final parameters = [for (final p in method.parameters) p.name];
    for (final (annotation, operation) in cachedQueryOperations(
      method.method,
    )) {
      if (cachedCallerQueryProblem(
            where,
            query: query,
            operation: operation,
            parameters: parameters,
            extensions: extensions,
          )
          case final message?) {
        problems.add(
          Problem(
            model.locations.rangeOf(file, annotation.offset, annotation.end),
            message,
            error: true,
          ),
        );
      }
    }
  }

  // A name of an extension whose package the application lacks
  // (`:#{authentication.name}` without spring_security_core): the build's
  // error, with the package to add.
  void _missingExtensionProblems(
    String path,
    String expression,
    void Function(int start, int end, String message, {bool error}) report,
  ) {
    final packages = model.metadataFor(path).packageRoots;
    final missing = [
      for (final description in queryExtensionDescriptions)
        if (!packages.containsKey(description.package)) description,
    ];
    if (missing.isEmpty || packages.isEmpty) {
      return;
    }
    final tokens = Tokenizer(expression).process();
    for (final i in SecurityExpressionRole.rootNames(expression, tokens)) {
      final token = tokens[i];
      final name = expression.substring(token.start, token.end);
      for (final description in missing) {
        if (description.gives(name)) {
          report(token.start, token.end, description.problemOf(name));
          break;
        }
      }
    }
  }

  /// Where go to definition leads from [inner] of [expression], the SpEL of
  /// a place of [method], the cursor being at [offset] of [file]: the
  /// member a path reads, the parameter a `#name` is, a bean.
  List<SourceRange> expressionDefinition(
    DartFile file,
    QueryMethod method,
    String expression,
    int inner,
    int offset,
  ) {
    final member = model.spelPaths.target(
      expression,
      inner,
      _env(file, method),
    );
    if (member != null) {
      return member.definitions(
        TargetContext(model.locations, file.text, offset),
      );
    }
    for (final (name, start, end) in _variables(expression)) {
      if (inner >= start - 1 && inner <= end) {
        return parameterRanges(file, method, name);
      }
    }
    return [
      for (final bean in model.spel.definition(expression, inner))
        if (bean.path.isNotEmpty) model.locations.beanRange(bean),
    ];
  }

  /// The hover at [inner] of [expression], of what
  /// [expressionDefinition] goes to.
  String? expressionHover(
    DartFile file,
    QueryMethod method,
    String expression,
    int inner,
    int offset,
  ) {
    final member = model.spelPaths.target(
      expression,
      inner,
      _env(file, method),
    );
    if (member != null) {
      return member.hover(TargetContext(model.locations, file.text, offset));
    }
    for (final (name, start, end) in _variables(expression)) {
      if (inner >= start - 1 && inner <= end) {
        return parameterText(method, name);
      }
    }
    return model.spel.hover(expression, inner);
  }

  /// The proposals for [typed], the SpEL of an open place of [method] up to
  /// the cursor: the members of a path, the parameters and the query's
  /// variables after `#`, else the beans and members of SpEL; each with the
  /// length of the text before the cursor it replaces. `null` when nothing
  /// fits.
  (int, List<Completion>)? expressionCompletion(
    DartFile file,
    QueryMethod method,
    String typed,
  ) {
    final member = model.spelPaths.complete(typed, _env(file, method));
    if (member != null) {
      return (typed.length - member.$1, member.$2);
    }
    final variable = RegExp(r'#(\w*)$').firstMatch(typed);
    if (variable != null) {
      return (
        variable.group(1)!.length,
        [
          for (final p in method.parameters)
            Completion(
              p.name,
              kind: 6,
              detail: p.type,
              documentation: 'parameter of `${method.method.name.lexeme}`',
            ),
          for (final name in ['root', 'entityName', 'methodName'])
            Completion(name, kind: 6, detail: 'query variable'),
        ],
      );
    }
    final spel = model.spel.complete(typed);
    return spel == null ? null : (typed.length - spel.$1, spel.$2);
  }

  /// The parameters of [method] a `:name` may name: all but a `Pageable`
  /// or a `Sort`.
  List<Completion> parameterCompletions(QueryMethod method) => [
    for (final p in method.parameters)
      if (!p.isSpecial)
        Completion(
          p.name,
          kind: 6,
          detail: p.type,
          documentation: 'parameter of `${method.method.name.lexeme}`',
        ),
  ];

  /// Where the parameter [name] of [method] is declared.
  List<SourceRange> parameterRanges(
    DartFile file,
    QueryMethod method,
    String name,
  ) => [
    for (final parameter in method.parameters)
      if (parameter.name == name)
        model.locations.rangeOf(
          file,
          parameter.offset,
          parameter.offset + parameter.name.length,
        ),
  ];

  /// The hover of `:name`, the parameter [name] of [method].
  String parameterText(QueryMethod method, String name) {
    for (final parameter in method.parameters) {
      if (parameter.name == name) {
        return '**:$name**: parameter `${parameter.type} $name` of '
            '`${method.method.name.lexeme}`';
      }
    }
    final names = [for (final p in method.parameters) p.name];
    return '**:$name**: no such parameter (the method has '
        "${names.isEmpty ? 'none' : names.join(', ')})";
  }

  // The `#parameters` of an expression of [method], with their types.
  SpelEnv _env(DartFile file, QueryMethod method) => spelEnvOf(
    SpelMethod(model.dartTypes, file, method.method, method.method, null),
  );

  // `#name` in a SpEL expression: the name and its span (without the `#`).
  static List<(String, int, int)> _variables(String expression) {
    final List<Token> tokens;
    try {
      tokens = Tokenizer(expression).process();
    } on Object {
      return const [];
    }
    return [
      for (var i = 1; i < tokens.length; i++)
        if (tokens[i].kind == TokenKind.identifier &&
            tokens[i - 1].kind == TokenKind.hash)
          (
            expression.substring(tokens[i].start, tokens[i].end),
            tokens[i].start,
            tokens[i].end,
          ),
    ];
  }
}
