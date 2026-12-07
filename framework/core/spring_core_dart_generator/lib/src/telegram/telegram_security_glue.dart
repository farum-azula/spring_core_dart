// The Mini App in Spring Security's chains: what the Telegram part writes
// into the generated library of a server application that has the Mini
// App and the web security starter. The Telegram starter does not depend
// on the security starter (a dependency would put a web server into every
// bot), so the lines that need both are the application's: a
// `Customizer<HttpSecurity>` bean that every chain applies (Spring
// Security 7's modular configuration), putting the Mini App's
// authentication filter before HTTP Basic and exempting the requests with
// init data from the CSRF check, as the bearer tokens are.
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/core/builder/generated_path.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

const _securityStarter =
    'package:spring_boot_starter_security/spring_boot_starter_security.dart';
const _telegramStarter =
    'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
const _webDart = 'package:spring_web_dart/spring_web_dart.dart';

/// The package of the web security starter.
const securityStarterPackage = 'spring_boot_starter_security';

// The library of each name the template refers to as `{{Name}}`.
const Map<String, String> _libraries = {
  'BasicAuthenticationFilter': _securityStarter,
  'Customizer': _securityStarter,
  'HttpSecurity': _securityStarter,
  'SimpleRequestMatcher': _securityStarter,
  'MiniAppAuthentication': _telegramStarter,
  'MiniAppAuthenticationFilter': _telegramStarter,
  'ServerHttpRequest': _webDart,
};

final _placeholder = RegExp(r'\{\{(\w+)\}\}');

/// The glue of a server application's module with the Mini App and the
/// web security starter.
///
/// ```dart
/// // Output (in main.spring.dart):
/// BeanDefinition<Customizer<HttpSecurity>>(
///   name: r'telegramMiniAppSecurity',
///   types: const [Customizer<HttpSecurity>],
///   create: (r) =>
///       telegramMiniAppSecurity(r.dependency<MiniAppAuthentication>()),
/// ),
/// ...
/// Customizer<HttpSecurity> telegramMiniAppSecurity(
///   MiniAppAuthentication authentication,
/// ) => (http) => http.addFilterBefore(...).csrf(...);
/// ```
final class TelegramSecurityGlue {
  /// The glue of an application whose generated library is [library].
  const TelegramSecurityGlue(this.library);

  /// The glue of the module of [build] when the application reaches the
  /// web security starter; `null` otherwise.
  static TelegramSecurityGlue? of(ModuleBuild build) {
    final packages = build.importablePackages ?? build.dependencies;
    if (packages == null || !packages.contains(securityStarterPackage)) {
      return null;
    }
    return TelegramSecurityGlue('${generatedId(build.buildStep.inputId).uri}');
  }

  /// The generated library, where the function is.
  final String library;

  /// The definition of the `telegramMiniAppSecurity` bean.
  Expression beanDefinition(ModuleEmission emission) {
    final customizer = TypeReference(
      (t) => t
        ..symbol = 'Customizer'
        ..url = _securityStarter
        ..types.add(refer('HttpSecurity', _securityStarter)),
    );
    final authentication = refer('MiniAppAuthentication', _telegramStarter);
    return emission
        .spring('BeanDefinition')
        .newInstance(
          [],
          {
            'name': emission.string('telegramMiniAppSecurity'),
            'source': emission.string('$library#telegramMiniAppSecurity'),
            'types': literalConstList([customizer]),
            'dependencies': literalConstList([
              emission.spring('Dependency').call([authentication]),
            ]),
            'create': emission.closure(
              ['r'],
              refer('telegramMiniAppSecurity').call([
                refer(
                  'r',
                ).property('dependency').call([], {}, [authentication]),
              ]).code,
              lambda: true,
            ),
          },
          [customizer],
        );
  }

  /// The function and the matcher of the glue, after the module getter.
  Spec declarations() => Code.scope(
    (allocate) => _template.replaceAllMapped(_placeholder, (match) {
      final name = match[1]!;
      final url =
          _libraries[name] ??
          (throw StateError('No library for {{$name}} in the glue.'));
      return allocate(refer(name, url));
    }),
  );
}

const _template = '''
/// The Mini App in every Spring Security chain: its authentication filter
/// before HTTP Basic (a request with valid init data runs as the Telegram
/// user, one with init data that are not valid is `401`, one without
/// goes on to the chain's other logins and rules), and the requests with
/// init data exempt from the CSRF check, as the bearer tokens are (their
/// credentials are a header, not a cookie).
{{Customizer}}<{{HttpSecurity}}> telegramMiniAppSecurity(
  {{MiniAppAuthentication}} authentication,
) =>
    (http) => http
        .addFilterBefore(
          {{MiniAppAuthenticationFilter}}(authentication, refuseWithout: false),
          {{BasicAuthenticationFilter}},
        )
        .csrf(
          (csrf) => csrf.ignoringRequestMatchersOf([
            _MiniAppInitDataRequestMatcher(authentication),
          ]),
        );

/// The requests of the Mini App that carry init data.
final class _MiniAppInitDataRequestMatcher extends {{SimpleRequestMatcher}} {
  _MiniAppInitDataRequestMatcher(this.authentication);

  final {{MiniAppAuthentication}} authentication;

  @override
  bool matches({{ServerHttpRequest}} request) =>
      authentication.covers(request) &&
      {{MiniAppAuthentication}}.carriesInitData(request);
}
''';
