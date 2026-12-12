// The inserts of @PostgrestInsert and PostgrestTemplate in the whole test
// application, started by springBootTest(...) with the HTTP transport
// replaced by a fake one.
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/supabase_app.dart';
import 'spring_gen/app/supabase_app.spring.dart';
import 'support.dart';

// The generated application with the starter's own auto-configurations,
// which a dependant of the starter gets from the build.
SpringApplication _withTheStarter(SpringApplication application) =>
    SpringApplication(
      application.modules,
      autoConfigurations: [
        ...application.autoConfigurations,
        springBootStarterSupabaseDataAutoConfiguration,
        springBootStarterSupabaseAutoConfiguration,
      ],
      autoConfigurationMetadata: {
        ...application.autoConfigurationMetadata,
        springBootStarterSupabaseDataAutoConfiguration:
            const AutoConfigurationModule(
              before: ['springBootStarterDataAutoConfiguration'],
            ),
        springBootStarterSupabaseAutoConfiguration:
            const AutoConfigurationModule(
              after: [
                'springBootStarterRestclientAutoConfiguration',
                'springBootStarterWebsocketAutoConfiguration',
                'springBootStarterDataAutoConfiguration',
                'springSecurityCoreAutoConfiguration',
              ],
            ),
      },
    );

void main() {
  final transport = MockHttpTransport();
  final app = springBootTest(
    _withTheStarter(springApplication),
    properties: {
      'spring.supabase.url': projectUrl,
      'spring.supabase.anon-key': 'anon-key',
    },
    overrides: [BeanOverride<HttpTransport>(transport)],
    webEnvironment: WebEnvironment.none,
  );

  setUp(() {
    transport.reset();
    app.getBean<ReadingsWritten>().ids.clear();
  });

  Reading reading(String id, int hour) => Reading(
    id: id,
    sensor: 'hall',
    value: 19,
    takenAt: DateTime.utc(2026, 12, 1, hour),
  );

  Map<String, Object?> row(String id, int hour) => {
    'id': id,
    'sensor': 'hall',
    'value': 19,
    'unit': 'celsius',
    'taken_at': DateTime.utc(2026, 12, 1, hour).toIso8601String(),
    'calibration': null,
    'recorded_at': null,
  };

  test('the rows already there are skipped: only the new ones come back '
      'and are saved', () async {
    transport
        .when(HttpMethod.post, '/rest/v1/readings')
        .respond(201, json: [row('r2', 2)]);
    final readings = app.getBean<Readings>();
    final rows = await readings.insertNew([reading('r1', 1), reading('r2', 2)]);
    expect([for (final row in rows) row.id], ['r2']);
    expect(app.getBean<ReadingsWritten>().ids, ['r2']);
    final request = transport.lastRequest;
    expect(request.url.queryParameters.containsKey('on_conflict'), isFalse);
    expect(
      request.headers['Prefer'],
      'return=representation, resolution=ignore-duplicates, missing=default',
    );
    expect(jsonDecode(utf8.decode(request.body!)), hasLength(2));
  });

  test('the template merges on the unique key it names', () async {
    transport
        .when(HttpMethod.post, '/rest/v1/readings')
        .respond(201, json: [row('r1', 1)]);
    final count = await app.getBean<Readings>().insertTaken([
      reading('r1', 1),
    ]);
    expect(count, 1);
    expect(
      transport.lastRequest.url.queryParameters['on_conflict'],
      'sensor,taken_at',
    );
    final rows = await app.getBean<PostgrestTemplate>().insertAll(
      [reading('r1', 1)],
      onConflict: ['id'],
      duplicates: Duplicates.merge,
    );
    expect(rows.single.id, 'r1');
    expect(
      transport.lastRequest.headers['Prefer'],
      'return=representation, resolution=merge-duplicates, missing=default',
    );
  });
}
