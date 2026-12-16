// The @Scheduled methods in spring_metadata.json (`scheduled`): what a
// tool needs to schedule them elsewhere (the Supabase starter's command
// that has pg_cron call them): the task id the runtime uses, the
// attributes as written, placeholders included, and where they are.
import 'package:test/test.dart';

import '../support/spring_metadata.dart';

const _jobs = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';

@Component()
class ReportJobs {
  @Scheduled(cron: '0 */5 * * * *', zone: 'UTC')
  void report() {}

  @Scheduled(fixedRate: Duration(seconds: 30))
  @Scheduled(fixedRateString: r'${jobs.rate:1m}', initialDelay: Duration(milliseconds: 1500))
  void twice() {}

  @Scheduled(fixedDelay: Duration(minutes: 5), scheduler: 'other')
  void slow() {}
}

@Component()
class Plain {}
''';

void main() {
  late Map<String, Object?> json;

  setUpAll(() async {
    json = (await runMetadataBuilder({'lib/jobs.dart': _jobs})).json!;
  });

  test('one entry per @Scheduled, sorted by task id, with the id the '
      'runtime gives the task', () {
    final ids = [for (final e in entriesOf(json, 'scheduled')) e['id']];
    expect(ids, [
      'reportJobs.report',
      'reportJobs.slow',
      'reportJobs.twice#1',
      'reportJobs.twice#2',
    ]);
  });

  test('the attributes as written: texts, placeholders and durations in '
      'their largest exact unit', () {
    final entries = {
      for (final e in entriesOf(json, 'scheduled')) e['id']: e,
    };
    expect(entries['reportJobs.report'], {
      'id': 'reportJobs.report',
      'name': 'ReportJobs.report',
      'bean': 'reportJobs',
      'method': 'report',
      'cron': '0 */5 * * * *',
      'zone': 'UTC',
      'fixedRate': null,
      'fixedRateString': null,
      'fixedDelay': null,
      'fixedDelayString': null,
      'initialDelay': null,
      'initialDelayString': null,
      'scheduler': null,
      'source': 'package:pkg/jobs.dart',
      'line': isA<int>(),
    });
    expect(entries['reportJobs.twice#1']!['fixedRate'], '30s');
    expect(
      entries['reportJobs.twice#2']!['fixedRateString'],
      r'${jobs.rate:1m}',
    );
    expect(entries['reportJobs.twice#2']!['initialDelay'], '1500ms');
    expect(entries['reportJobs.slow']!['fixedDelay'], '5m');
    expect(entries['reportJobs.slow']!['scheduler'], 'other');
  });
}
