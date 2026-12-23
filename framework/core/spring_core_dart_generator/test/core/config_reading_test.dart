// The configuration files as an application reads them: by themselves and
// with each profile, what a placeholder is known to give, and the
// properties of a pattern (`app.files.*`, `app.catalogs[*]`).
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_reading.dart';
import 'package:test/test.dart';

// The readings of [files] by profile; `''` is the one without.
Map<String, ConfigReading> _readings(Map<String, String> files) => {
  for (final reading in ConfigReading.all(ConfigDocuments(files)))
    reading.profile ?? '': reading,
};

Map<String, String?> _found(
  ConfigReading reading,
  String pattern, [
  String? child,
]) => {
  for (final node in reading.find(pattern))
    '$node': child == null ? node.text : node[child],
};

void main() {
  test('one reading without a profile and one with each', () {
    final readings = _readings({
      'application.yml':
          'app.title: base\n'
          '---\n'
          'spring.config.activate.on-profile: "stage & !lan"\n'
          'app.title: stage\n',
      'application-dev.yml': 'app.title: dev\n',
    });
    expect(readings.keys, ['', 'dev', 'lan', 'stage']);
    expect(readings['']!.property('app.title'), 'base');
    expect(readings['dev']!.property('app.title'), 'dev');
    expect(readings['lan']!.property('app.title'), 'base');
    expect(readings['stage']!.property('app.title'), 'stage');
  });

  test('a profile given from outside replaces the active one of the files, '
      'not the included ones', () {
    final readings = _readings({
      'application.yml':
          'spring.profiles.active: dev\nspring.profiles.include: common\n',
      'application-common.yml': 'app.common: yes\n',
      'application-dev.yml': 'app.title: dev\n',
      'application-prod.yml': 'app.color: blue\n',
    });
    expect(readings['']!.property('app.title'), 'dev');
    expect(readings['prod']!.property('app.title'), isNull);
    expect(readings['prod']!.property('app.color'), 'blue');
    expect(readings['prod']!.property('app.common'), 'yes');
  });

  test('a reading that fails is left out', () {
    final readings = _readings({
      'application.yml': 'app.title: base\n',
      'application-broken.yml': 'app: {\n',
    });
    expect(readings.keys, ['']);
  });

  test('the warning about an import the build cannot resolve shows no '
      'password and no token', () {
    const address = 'https://ada:PROBE_A@h.test';
    const files = {
      'application.yml':
          'spring.config.import:\n'
          '  - optional:$address/app-\${REGION}.yml?token=PROBE_B\n'
          '  - optional:$address/\${REGION}.yml,optional:b.yml\n',
    };
    final reading = BuildConfigReading(
      files,
      const {},
      StaticBuildConfig(files, const {}),
    )..read();
    final warnings = reading.warnings.join('\n');
    expect(
      warnings,
      allOf(
        contains(r'https://ada:******@h.test/app-${REGION}.yml?token=******'),
        contains(r"'optional:https://ada:******@h.test/${REGION}.yml' is not"),
        contains(r'only the running app knows ${REGION}'),
        contains('which the build cannot depend on'),
        isNot(contains('PROBE_')),
        isNot(contains('web_dev_config.yaml')),
      ),
    );
  });

  test('a map has the keys of every file, a list the items of the first', () {
    final readings = _readings({
      'application.yml': '''
app:
  files:
    terms: { location: a.pdf }
    "[privacy.pdf]": { location: b.pdf }
  catalogs: [a.json, b.json]
''',
      'application-prod.yml': '''
app:
  files:
    terms: { location: c.pdf }
    imprint: { location: d.pdf }
  catalogs: [c.json]
''',
      'application-empty.yml': 'app.catalogs: []\n',
    });
    expect(_found(readings['prod']!, 'app.files.*', 'location'), {
      'app.files.terms': 'c.pdf',
      'app.files.imprint': 'd.pdf',
      'app.files[privacy.pdf]': 'b.pdf',
    });
    expect(_found(readings['prod']!, 'app.catalogs[*]'), {
      'app.catalogs[0]': 'c.json',
    });
    expect(_found(readings['']!, 'app.catalogs[*]'), {
      'app.catalogs[0]': 'a.json',
      'app.catalogs[1]': 'b.json',
    });
    expect(_found(readings['empty']!, 'app.catalogs[*]'), isEmpty);
  });

  test('a property is found by any spelling', () {
    final reading = _readings({
      'application.yml': 'app.maxSize: 1\nAPP_OTHER: 2\napp.shopName: x\n',
    })['']!;
    expect(reading.property('app.max-size'), '1');
    expect(reading.property('app.shop-name'), 'x');
    expect(_found(reading, 'app.max-size'), {'app.max-size': '1'});
  });

  test('a placeholder is known when the files define it', () {
    final reading = _readings({
      'application.yml': r'''
app:
  host: cdn.example.com
  base: https://${app.host}
  loop: ${app.loop}
''',
    })['']!;
    expect(reading.known('plain '), 'plain');
    expect(
      reading.known(r'${app.base}/a.pdf'),
      'https://cdn.example.com/a.pdf',
    );
    expect(
      reading.known(r'${app.host:localhost}/a.pdf'),
      'cdn.example.com/a.pdf',
    );
    for (final unknown in [
      r'${APP_URL}',
      r'${APP_URL:http://localhost}',
      r'${APP_URL:${app.host}}',
      r'${random.uuid}',
      r'${app.loop}',
    ]) {
      expect(reading.known(unknown), isNull, reason: unknown);
    }
  });
}
