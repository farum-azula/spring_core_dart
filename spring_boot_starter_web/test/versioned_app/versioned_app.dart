// The controllers of the API version tests: written by the generator into
// spring_gen/versioned_app/versioned_app.spring.dart. Spring's own example
// of fixed and baseline versions (the Web MVC reference, "API Version").
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../spring_gen/versioned_app/versioned_app.spring.dart';

@ComponentScan()
final BeanModule versionedTestBeans = $versionedTestBeans;

@RestController()
@RequestMapping('/account/{id}')
class AccountController {
  // Any version, after every mapping with one.
  @GetMapping()
  String account(@PathVariable() String id) => 'any';

  @GetMapping.of(version: '1.1')
  String account11(@PathVariable() String id) => '1.1';

  // 1.2 and the supported versions above it.
  @GetMapping.of(version: '1.2+')
  String account12(@PathVariable() String id) => '1.2+';

  @GetMapping.of(version: '1.5')
  String account15(@PathVariable() String id) => '1.5';
}

// A version on the class is the version of the methods without one.
@RestController()
@RequestMapping.of(path: '/reports', version: '2.0+')
class ReportController {
  @GetMapping()
  String reports() => 'reports 2.0+';

  @GetMapping.of(path: '/legacy', version: '1.0')
  String legacy() => 'legacy 1.0';
}

// The programmatic configuration, for the tests that turn it on.
@Configuration()
@ConditionalOnProperty('test.api-versioning.programmatic', havingValue: 'true')
class ProgrammaticVersioning with WebMvcConfigurer {
  @override
  void configureApiVersioning(ApiVersionConfigurer configurer) => configurer
      .useQueryParam('version')
      .addSupportedVersions(['1.0', '1.3'])
      .setDefaultVersion('1.0')
      .setDeprecationHandler(
        StandardApiVersionDeprecationHandler()
          ..configureVersion('1.1')
              .setDeprecationDate(DateTime.utc(2026))
              .setSunsetDate(DateTime.utc(2027, 7))
              .setSunsetLink(Uri.parse('https://api.example/sunset')),
      );
}
