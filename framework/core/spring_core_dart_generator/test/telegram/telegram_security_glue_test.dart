// The Mini App in Spring Security's chains: a server application with
// the Mini App and the web security starter gets the
// telegramMiniAppSecurity bean (a Customizer<HttpSecurity>) and its
// function; one without the security starter, or without the Mini App,
// gets nothing.
import 'package:build/build.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _application = """
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
""";

const _miniApp = 'spring:\n  telegram:\n    mini-app:\n      enabled: true\n';

Future<String> _generated({
  required bool security,
  String configuration = _miniApp,
}) async {
  final result = await buildPackage({
    'pubspec.yaml':
        'name: pkg\npublish_to: none\ndependencies:\n'
        '  spring_boot_starter_telegram: any\n'
        '  spring_boot_starter_web: any\n'
        '${security ? '  spring_boot_starter_security: any\n' : ''}',
    'bin/main.dart': _application,
    'lib/resources/application.yml': configuration,
  });
  expect(result.succeeded, isTrue, reason: result.errors.join('\n'));
  return result.readerWriter.testing.readString(
    AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
  );
}

void main() {
  test('with the security starter: the customizer and its function', () async {
    final code = await _generated(security: true);
    expect(code, contains("name: r'telegramMiniAppSecurity'"));
    expect(code, contains('Customizer<_i'));
    expect(code, contains('telegramMiniAppSecurity('));
    expect(code, contains('refuseWithout: false'));
    expect(code, contains('ignoringRequestMatchersOf'));
    expect(code, contains('final class _MiniAppInitDataRequestMatcher'));
  });

  test('without the security starter, or the Mini App: nothing', () async {
    expect(
      await _generated(security: false),
      isNot(contains('telegramMiniAppSecurity')),
    );
    expect(
      await _generated(security: true, configuration: 'spring: {}\n'),
      isNot(contains('telegramMiniAppSecurity')),
    );
  });
}
