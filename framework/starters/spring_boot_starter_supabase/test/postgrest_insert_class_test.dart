// The inserts of @PostgrestInsert as a @SpringBootTest class of the test
// application, the HTTP transport replaced by a fake one (@TestBean). The
// generator writes spring_gen/postgrest_insert_class.test.spring.dart.
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/supabase_app.dart';
import 'spring_gen/postgrest_insert_class.test.spring.dart';

@SpringBootTest(
  application: 'test/app/supabase_app.dart',
  properties: {
    'spring.supabase.url': 'https://abcd.supabase.co',
    'spring.supabase.anon-key': 'anon-key',
  },
  webEnvironment: WebEnvironment.none,
)
class PostgrestInsertTest {
  // The application is the starter's own test: a dependant of the starter
  // gets these auto-configurations from the build.
  @ContextInitializer()
  static void addTheStarter(ConfigurableApplicationContext context) => context
    ..register(springBootStarterSupabaseDataAutoConfiguration)
    ..register(springBootStarterSupabaseAutoConfiguration);

  @TestBean(type: HttpTransport)
  final transport = MockHttpTransport();

  @Autowired()
  late Readings readings;

  @Autowired()
  late ReadingsWritten written;

  @Autowired()
  late PostgrestTemplate template;

  @BeforeEach()
  void forget() {
    transport.reset();
    written.ids.clear();
  }

  @Test()
  Future<void> aMergeSendsEveryRowAndGivesTheRowsWritten() async {
    transport
        .when(HttpMethod.post, '/rest/v1/readings')
        .respond(
          201,
          json: [
            {
              'id': 'r1',
              'sensor': 'hall',
              'value': 21.5,
              'unit': 'celsius',
              'taken_at': '2026-12-01T00:00:00.000Z',
              'calibration': null,
              'recorded_at': '2026-12-01T00:00:01.000Z',
            },
          ],
        );
    final rows = await readings.record([
      Reading(
        id: 'r1',
        sensor: ' hall ',
        value: 21.5,
        takenAt: DateTime.utc(2026, 12),
      ),
    ]);
    expect(rows.single.sensor, 'hall');
    expect(written.ids, ['r1']);
    final request = transport.lastRequest;
    expect(
      request.url.queryParameters['on_conflict'],
      'id',
    );
    expect(
      request.headers['Prefer'],
      'return=representation, resolution=merge-duplicates, missing=default',
    );
    final sent = jsonDecode(utf8.decode(request.body!)) as List<Object?>;
    expect((sent.single! as Map<String, Object?>)['sensor'], 'hall');
  }

  @Test()
  Future<void> theTemplateSkipsTheRowsAlreadyThere() async {
    transport
        .when(HttpMethod.post, '/rest/v1/readings')
        .respond(201, json: <Object?>[]);
    final row = await template.insert(
      Reading(
        id: 'r2',
        sensor: 'hall',
        value: 20,
        takenAt: DateTime.utc(2026, 12),
      ),
    );
    expect(row, isNull);
    expect(written.ids, isEmpty);
    expect(
      transport.lastRequest.headers['Prefer'],
      'return=representation, resolution=ignore-duplicates, missing=default',
    );
  }
}

void main() => runSpringTests();
