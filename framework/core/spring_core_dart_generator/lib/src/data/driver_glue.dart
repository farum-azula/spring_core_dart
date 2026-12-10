import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/data/query_extensions.dart';

// The package whose assets hold the templates, and the library everything
// the glue and its bean definition name is imported from.
const _starterPackage = 'spring_boot_starter_data';
const _starterUrl =
    'package:spring_boot_starter_data/spring_boot_starter_data.dart';
const _springUrl = 'package:spring_core_dart/spring_core_dart.dart';
const _webUrl = 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
const _securityPackage = 'spring_security_core';
const _securityUrl = 'package:spring_security_core/spring_security_core.dart';

/// A database driver package that `spring_boot_starter_data` has glue for.
///
/// The starter cannot depend on a driver package (`sqlite3` bundles a
/// native library, and pub has no optional dependencies). The application
/// lists the one it wants; seeing it among the application's own
/// dependencies ([direct]: a driver is the application's choice, never one
/// that only arrives with another package), the generator copies the
/// starter's template for it into the generated module, and registers a
/// `JdbcDriver` bean made by it. Spring Boot does the same with
/// `@ConditionalOnClass` on the JDBC driver.
///
/// The same table holds the glue between the data starter and another
/// starter it must not depend on: the web starter's, which answers data
/// errors with their HTTP status and fills `Pageable` and `Sort` controller
/// parameters (`spring_boot_starter_web`). The bean is then of a type of
/// that starter ([type] in [typeUrl]). This glue is written when the
/// application reaches the web starter, listed by it or brought by a
/// package it lists, as the data starter itself is reached.
///
/// Another package may own the template of its glue with the data starter
/// ([templatePackage]): spring_security_core's makes Spring Security's
/// `SecurityEvaluationContextExtension` an `EvaluationContextExtension` of
/// the queries' SpEL, and the build then compiles the expressions that use
/// it ([queryExtension]).
///
/// Spring (Java): the driver jar on the classpath that
/// `DataSourceAutoConfiguration` finds by its class, and the
/// `@ConditionalOnClass` of an auto-configuration such as Spring Boot's
/// `SecurityDataConfiguration`.
final class DriverGlue {
  /// The glue for the package [package]: [template] is its asset in
  /// [templatePackage] (the starter unless said otherwise), [beanName] the
  /// bean it makes and [factory] the function of the template that creates
  /// it, a [type] (`JdbcDriver` of the starter's library unless said
  /// otherwise).
  const DriverGlue({
    required this.package,
    required this.template,
    required this.beanName,
    required this.factory,
    this.templatePackage = _starterPackage,
    this.type = 'JdbcDriver',
    this.typeUrl = _starterUrl,
    this.argument,
    this.direct = false,
    this.queryExtension,
  });

  /// The dependency that switches it on (`sqlite3`).
  final String package;

  /// Whether [package] must be in the application's own pubspec (a driver)
  /// rather than reached in any way (a starter).
  final bool direct;

  /// The template's path inside [templatePackage] (`lib/src/jdbc/drivers/
  /// sqlite3.dart.tmpl`).
  final String template;

  /// The package whose asset [template] is.
  final String templatePackage;

  /// The name of the bean (`sqlite3JdbcDriver`); a module registers it only
  /// when no bean of this name exists yet, so several modules of one
  /// application may all carry the glue.
  final String beanName;

  /// The top-level function of the template returning the bean.
  final String factory;

  /// The type the bean is registered under (`JdbcDriver`).
  final String type;

  /// The library [type] is imported from.
  final String typeUrl;

  /// The bean [factory] takes (the context's `Environment` for glue that
  /// reads properties); `null` when it takes nothing.
  final GlueArgument? argument;

  /// The extension of the queries' SpEL the bean is, which the build then
  /// knows; `null` for glue of another kind.
  final QueryExtensionDescription? queryExtension;
}

/// The bean the factory of a [DriverGlue] takes.
final class GlueArgument {
  /// The bean of the type [type], declared in [url]; [optional] when the
  /// factory takes `null` for none.
  const GlueArgument(this.type, this.url, {this.optional = false});

  /// The name of the bean's type (`Environment`).
  final String type;

  /// The library that declares [type].
  final String url;

  /// Whether the factory takes `null` when the context has no such bean
  /// (and returns `null`, so that the glue makes no bean), where a required
  /// one fails the start: Spring Security's extension goes with the
  /// `MethodSecurityExpressionHandler` of spring_security_core's
  /// auto-configuration, as Spring Boot's `SecurityDataConfiguration` goes
  /// with its `SecurityAutoConfiguration`.
  final bool optional;
}

/// The drivers the starter has glue for.
const driverGlues = [
  DriverGlue(
    package: 'sqlite3',
    template: 'lib/src/jdbc/drivers/sqlite3.dart.tmpl',
    beanName: 'sqlite3JdbcDriver',
    factory: r'_$sqlite3JdbcDriver',
    direct: true,
  ),
  DriverGlue(
    package: 'postgres',
    template: 'lib/src/jdbc/drivers/postgres.dart.tmpl',
    beanName: 'postgresJdbcDriver',
    factory: r'_$postgresJdbcDriver',
    direct: true,
  ),
  // The web starter's HandlerExceptionResolver for data errors (409, 404);
  // the template, with the exceptions' names, is the data starter's.
  DriverGlue(
    package: 'spring_boot_starter_web',
    template: 'lib/src/web/data_access_exception_resolver.dart.tmpl',
    beanName: 'dataAccessExceptionResolver',
    factory: r'_$dataAccessExceptionResolver',
    type: 'HandlerExceptionResolver',
    typeUrl: _webUrl,
  ),
  // The web starter's resolver of `Pageable` and `Sort` controller
  // parameters (Spring Data Web's argument resolvers), a `WebMvcConfigurer`
  // reading `spring.data.web.*`.
  DriverGlue(
    package: 'spring_boot_starter_web',
    template: 'lib/src/web/paging_argument_resolver.dart.tmpl',
    beanName: 'pagingArgumentResolvers',
    factory: r'_$pagingArgumentResolvers',
    type: 'WebMvcConfigurer',
    typeUrl: _webUrl,
    argument: GlueArgument('Environment', _springUrl),
  ),
  // Spring Security's extension of the queries' SpEL (`principal`,
  // `hasRole(...)`): the template is spring_security_core's, the type the
  // data starter's.
  DriverGlue(
    package: _securityPackage,
    templatePackage: _securityPackage,
    template: 'lib/src/data/security_evaluation_context_extension.dart.tmpl',
    beanName: 'securityEvaluationContextExtension',
    factory: r'_$securityEvaluationContextExtension',
    type: 'EvaluationContextExtension',
    argument: GlueArgument(
      'MethodSecurityExpressionHandler',
      _securityUrl,
      optional: true,
    ),
    queryExtension: securityQueryExtension,
  ),
];

/// What the generator adds to a module for one driver.
final class DriverGlueOutput {
  /// The template's [code] and the bean [definition] using it, for [glue].
  DriverGlueOutput(this.code, this.definition, this.glue);

  /// The entry of [driverGlues] written.
  final DriverGlue glue;

  /// The template with its placeholders resolved, as a top-level spec.
  final Spec code;

  /// The `BeanDefinition` for the module's list.
  final Expression definition;
}

// `{{package:sqlite3/sqlite3.dart#Database}}`, `{{dart:io#SecurityContext}}`
final _placeholder = RegExp(r'\{\{((?:package|dart):[^#{}\s]+)#(\w+)\}\}');

/// The glue of every entry of [driverGlues] that applies, provided the
/// data starter is reached and has the template. Otherwise nothing.
///
/// [dependencies] are the packages of the pubspec of the package being
/// built (its own), [reachable] those with everything they bring (the
/// packages whose auto-configurations the application gets); `null` when
/// unknown, and then only [dependencies] count.
///
/// - The data starter, and the web starter of the web glue (the security
///   package of the security glue), are looked for in [reachable]: an
///   application that lists `spring_boot_starter_supabase` has the data
///   starter without naming it. The generated code imports the starter's
///   library, which resolves for any package of the package config.
/// - A driver package ([DriverGlue.direct]) is looked for in
///   [dependencies]: `postgres` that only arrives with another package is
///   not the application's choice.
///
/// Pass no [reachable] for the `lib/` of a published package: pub.dev
/// refuses a package whose `lib/` imports one that is not in its
/// `dependencies`.
Future<List<DriverGlueOutput>> driverGlueFor(
  BuildStep buildStep,
  Set<String>? dependencies, {
  Set<String>? reachable,
}) async {
  if (dependencies == null) {
    return const [];
  }
  final reached = reachable ?? dependencies;
  if (!reached.contains(_starterPackage)) {
    return const [];
  }
  final outputs = <DriverGlueOutput>[];
  for (final glue in driverGlues) {
    if (!(glue.direct ? dependencies : reached).contains(glue.package)) {
      continue;
    }
    final asset = AssetId(glue.templatePackage, glue.template);
    if (!await buildStep.canRead(asset)) {
      continue;
    }
    outputs.add(
      DriverGlueOutput(
        _resolve(await buildStep.readAsString(asset)),
        _definition(glue),
        glue,
      ),
    );
  }
  return outputs;
}

/// [template] without its leading comment block (the documentation of the
/// template, up to the first blank line), its placeholders replaced by the
/// allocator's prefixed names.
Code _resolve(String template) {
  final lines = template.split('\n');
  var start = 0;
  while (start < lines.length && lines[start].startsWith('//')) {
    start++;
  }
  final body = lines.sublist(start).join('\n').trim();
  return Code.scope(
    (allocate) => body.replaceAllMapped(
      _placeholder,
      (match) => allocate(refer(match[2]!, match[1])),
    ),
  );
}

Expression _definition(DriverGlue glue) {
  final driver = refer(glue.type, glue.typeUrl);
  return refer('BeanDefinition', _springUrl).newInstance(
    [],
    {
      'name': literalString(glue.beanName, raw: true),
      'source': literalString(
        'package:spring_boot_starter_data#${glue.package}',
        raw: true,
      ),
      'types': literalConstList([driver]),
      'conditions': literalList([
        refer(
          'ConditionalOnMissingBean',
          _starterUrl,
        ).newInstanceNamed('named', [
          literalString(glue.beanName, raw: true),
        ]),
      ]),
      'create': Method(
        (m) => m
          ..requiredParameters.add(Parameter((p) => p..name = 'r'))
          ..lambda = true
          ..body = refer(glue.factory).call([
            if (glue.argument case final argument?)
              refer('r')
                  .property(
                    argument.optional ? 'optionalDependency' : 'dependency',
                  )
                  .call([], {}, [refer(argument.type, argument.url)]),
          ]).code,
      ).closure,
    },
    [driver],
  );
}
