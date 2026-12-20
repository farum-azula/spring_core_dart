// The build's check of @Scheduled in pg-cron mode (spring.supabase
// .scheduling.mode: pg-cron in application.yml without a profile): a
// literal schedule pg_cron cannot run fails the build, naming the method
// and the fix, every such method in one report; an expression with
// ${...} is left to the start and the command; without pg-cron mode
// nothing is checked. An application's build checks the methods of its
// dependencies too, as their spring_metadata.json lists them, those of
// the auto-configuration modules it keeps.
//
// A build with a dependency reads every package of the workspace; a busy
// machine takes a minute for one.
@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:spring_core_dart_generator/src/supabase/pg_cron_schedules.dart';
import 'package:test/test.dart';

import '../support/placements.dart';
import '../support/spring_builder.dart';

const _pgCron = '''
spring:
  supabase:
    scheduling:
      mode: pg-cron
''';

Future<({bool succeeded, String errors})> _build(
  String source, {
  String? configuration = _pgCron,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$starterImports$source',
    'lib/resources/application.yml': ?configuration,
  }, proxyMode: ProxyMode.all);
  return (succeeded: result.succeeded, errors: result.errors.join('\n'));
}

const _jobs = r'''
@Component()
class Jobs {
  @Scheduled(cron: '0 */5 * * * *')
  void report() {}

  @Scheduled(fixedDelay: Duration(minutes: 5))
  void slow() {}

  @Scheduled(cron: '30 0 * * * *')
  void early() {}

  @Scheduled(cron: r'${jobs.cron}')
  void configured() {}

  @Scheduled(fixedRate: Duration(seconds: 30))
  @Scheduled(cron: '0 0 0 * * MON#2')
  void twice() {}
}
''';

// An application with a `bin/main.dart`, depending on the starter `kit`:
// its module kitAutoConfiguration is in every build, its module
// otherAutoConfiguration only with kit.other.enabled: true. The kit's
// metadata lists its beans in those modules and [scheduled]. With
// [example], the application is the kit's own `example/example.dart`.
Future<({bool succeeded, String errors})> _buildWithKit(
  List<Map<String, Object?>> scheduled, {
  String? configuration = _pgCron,
  String? appJobs,
  String? kitMetadata,
  bool example = false,
}) async {
  final isolateConfig = await loadPackageConfigUri(
    (await Isolate.packageConfig)!,
  );
  final root = example ? 'kit' : 'pkg';
  final readerWriter = TestReaderWriter(rootPackage: root, flattenOutput: true);
  await readerWriter.testing.loadIsolateSources();
  final result = await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      if (example) ...{
        'kit|example/example.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/example.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''',
        'kit|example/lib/resources/application.yml': ?configuration,
      } else ...{
        'pkg|bin/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''',
        'pkg|lib/src/jobs.dart': ?(appJobs == null
            ? null
            : '$starterImports$appJobs'),
        'pkg|lib/resources/application.yml': ?configuration,
      },
      'kit|lib/spring_auto_configuration.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule kitAutoConfiguration = BeanModule('kit', []);

@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'kit.other.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule otherAutoConfiguration = BeanModule('other', []);
''',
      'kit|lib/spring_gen/spring_metadata.json':
          kitMetadata ??
          jsonEncode({
            'version': 1,
            'package': 'kit',
            'beans': [
              {
                'name': 'kitJobs',
                'type': 'KitJobs',
                'source': 'package:kit/src/kit_jobs.dart',
                'modules': ['kitAutoConfiguration'],
              },
              {
                'name': 'otherJobs',
                'type': 'OtherJobs',
                'source': 'package:kit/src/other_jobs.dart',
                'modules': ['otherAutoConfiguration'],
              },
            ],
            'scheduled': scheduled,
          }),
    },
    rootPackage: root,
    readerWriter: readerWriter,
    packageConfig: PackageConfig([
      ...isolateConfig.packages,
      Package(
        'kit',
        Uri.parse('file:///kit/'),
        packageUriRoot: Uri.parse('file:///kit/lib/'),
      ),
    ]),
    flattenOutput: true,
  );
  return (succeeded: result.succeeded, errors: result.errors.join('\n'));
}

// An entry of `scheduled` of spring_metadata.json, as the scheduling part
// writes it: the durations in their largest exact unit (`5m`).
Map<String, Object?> _scheduledEntry(
  String bean,
  String method, {
  String? cron,
  String? zone,
  String? fixedRate,
  String? fixedDelay,
  String? fixedRateString,
  int line = 7,
}) {
  final owner = '${bean[0].toUpperCase()}${bean.substring(1)}';
  final file = bean == 'kitJobs' ? 'kit_jobs' : 'other_jobs';
  return {
    'id': '$bean.$method',
    'name': '$owner.$method',
    'bean': bean,
    'method': method,
    'cron': cron,
    'zone': zone,
    'fixedRate': fixedRate,
    'fixedRateString': fixedRateString,
    'fixedDelay': fixedDelay,
    'fixedDelayString': null,
    'initialDelay': null,
    'initialDelayString': null,
    'scheduler': null,
    'source': 'package:kit/src/$file.dart',
    'line': line,
  };
}

final List<Map<String, Object?>> _kitScheduled = [
  _scheduledEntry('kitJobs', 'report', cron: '0 */5 * * * *'),
  _scheduledEntry('kitJobs', 'slow', fixedDelay: '5m', line: 12),
  _scheduledEntry('kitJobs', 'early', cron: '30 0 * * * *', line: 15),
  _scheduledEntry('kitJobs', 'configured', cron: r'${kit.cron}'),
  _scheduledEntry('kitJobs', 'rated', fixedRateString: '30s'),
  _scheduledEntry('kitJobs', 'off', cron: '-'),
  _scheduledEntry('otherJobs', 'sweep', fixedDelay: '1m'),
];

void main() {
  test('every schedule pg_cron cannot run, in one report, each naming its '
      'method and the fix', () async {
    final result = await _build(_jobs);
    expect(result.succeeded, isFalse);
    expect(
      result.errors,
      allOf([
        contains('@Scheduled Jobs.slow'),
        contains('fixedDelay'),
        contains('@Scheduled Jobs.early'),
        contains('whole minutes'),
        contains('@Scheduled Jobs.twice'),
        contains('MON#2'),
        contains('spring.supabase.scheduling.mode: pg-cron'),
      ]),
    );
    expect(result.errors, isNot(contains('Jobs.report')));
    expect(result.errors, isNot(contains('Jobs.configured')));
  });

  test('schedules pg_cron can run build', () async {
    final result = await _build(r'''
@Component()
class Jobs {
  @Scheduled(cron: '0 */5 * * * *')
  void report() {}

  @Scheduled(fixedRate: Duration(minutes: 10), zone: 'UTC')
  void refresh() {}

  @Scheduled(cron: r'${jobs.cron}', zone: r'${jobs.zone}')
  void configured() {}

  @Scheduled(cron: '-')
  void off() {}
}
''');
    expect(result.errors, isEmpty);
  });

  test('without pg-cron mode, or with it only in a profile, the build '
      'checks nothing', () async {
    expect((await _build(_jobs, configuration: null)).errors, isEmpty);
    expect(
      (await _build(
        _jobs,
        configuration:
            'spring:\n  supabase:\n    scheduling:\n      mode: timers\n',
      )).errors,
      isEmpty,
    );
  });

  group("an application's build checks its dependencies' methods, as their "
      'spring_metadata.json lists them', () {
    test('those of the modules it keeps, with its own in one report, each '
        'naming its method, where it is, its module and the fix; not those of '
        r'a module it leaves out, with ${...}, a text duration or switched '
        'off', () async {
      final result = await _buildWithKit(
        _kitScheduled,
        appJobs: '''
@Component()
class AppJobs {
  @Scheduled(fixedDelay: Duration(minutes: 5))
  void sweep() {}
}
''',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf([
          contains('@Scheduled AppJobs.sweep'),
          contains(
            '@Scheduled KitJobs.slow (package:kit/src/kit_jobs.dart:12)',
          ),
          contains('fixedDelay'),
          contains(
            '@Scheduled KitJobs.early (package:kit/src/kit_jobs.dart:15)',
          ),
          contains('whole minutes'),
          contains(
            "Use fixedRate or a cron. It comes from kit's module "
            'kitAutoConfiguration, which the build keeps',
          ),
        ]),
      );
      for (final name in [
        'KitJobs.report',
        'KitJobs.configured',
        'KitJobs.rated',
        'KitJobs.off',
        'OtherJobs.sweep',
      ]) {
        expect(result.errors, isNot(contains(name)));
      }
    });

    test(
      'a module the configuration switches on brings its methods in',
      () async {
        final result = await _buildWithKit(
          _kitScheduled,
          configuration: '$_pgCron\nkit:\n  other:\n    enabled: true\n',
        );
        expect(result.succeeded, isFalse);
        expect(
          result.errors,
          contains(
            '@Scheduled OtherJobs.sweep (package:kit/src/other_jobs.dart:7)',
          ),
        );
      },
    );

    test('schedules pg_cron can run build', () async {
      final result = await _buildWithKit([
        _scheduledEntry('kitJobs', 'report', cron: '0 */5 * * * *'),
        _scheduledEntry('kitJobs', 'refresh', fixedRate: '10m', zone: 'UTC'),
        _scheduledEntry('otherJobs', 'sweep', fixedDelay: '1m'),
      ]);
      expect(result.errors, isEmpty);
    });

    test('without pg-cron mode nothing of theirs is checked', () async {
      expect(
        (await _buildWithKit(_kitScheduled, configuration: null)).errors,
        isEmpty,
      );
    });

    test("an example's build checks its own package's methods, as it takes "
        'its modules', () async {
      final result = await _buildWithKit(_kitScheduled, example: true);
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf([
          contains(
            '@Scheduled KitJobs.slow (package:kit/src/kit_jobs.dart:12)',
          ),
          contains(
            "Use fixedRate or a cron. It comes from kit's module "
            'kitAutoConfiguration, which the build keeps',
          ),
        ]),
      );
      expect(result.errors, isNot(contains('OtherJobs.sweep')));
    });

    test('a metadata file that is not JSON leaves them to the start and the '
        "starter's schedules command", () async {
      final result = await _buildWithKit(
        _kitScheduled,
        kitMetadata: '{"scheduled": [',
      );
      expect(result.errors, isEmpty);
    });
  });

  test("the table is the starter's: a cron, a rate, a problem", () {
    expect(
      pgCronScheduleOf('J.m', cron: '0 30 9 * * MON-FRI').expression,
      '30 9 * * 1-5',
    );
    expect(
      pgCronScheduleOf('J.m', fixedRate: const Duration(minutes: 5)).expression,
      '*/5 * * * *',
    );
    expect(
      pgCronScheduleOf('J.m', fixedDelay: const Duration(minutes: 5)).problem,
      contains('@Scheduled J.m'),
    );
  });
}
