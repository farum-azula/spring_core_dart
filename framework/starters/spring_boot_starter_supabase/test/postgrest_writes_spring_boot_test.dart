// The writes of @PostgrestQuery and @PostgrestUpdate in the whole test
// application, started by springBootTest(...) with the HTTP transport
// replaced by a fake one: the repository bean the application gets sends
// the same requests as in a runner.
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

  setUp(transport.reset);

  test('a change of the rows a filter matches, bounded', () async {
    transport
        .when(HttpMethod.patch, '/rest/v1/tickets')
        .respond(204, headers: {'Content-Range': '*/2'});
    final tickets = app.getBean<Tickets>();
    expect(
      await tickets.reschedule('ada', Priority.high, DateTime.utc(2026, 12)),
      2,
    );
    final request = transport.lastRequest;
    expect(request.method, HttpMethod.patch);
    expect(request.url.query, 'owner=eq.ada');
    expect(
      request.headers['Prefer'],
      'return=minimal, count=exact, handling=strict, max-affected=20',
    );
    expect(jsonDecode(utf8.decode(request.body!)), {
      'priority': 'high',
      'due_at': '2026-12-01T00:00:00.000Z',
    });
  });

  test('a delete, and a count of what is left', () async {
    transport.when(HttpMethod.delete, '/rest/v1/tickets').respond(204);
    transport
        .when(HttpMethod.get, '/rest/v1/tickets')
        .respond(200, json: <Object?>[], headers: {'Content-Range': '*/0'});
    final tickets = app.getBean<Tickets>();
    await tickets.dropOf('ada');
    expect(await tickets.countOf('ada'), 0);
    expect(
      [for (final r in transport.requests) r.method],
      [
        HttpMethod.delete,
        HttpMethod.get,
      ],
    );
    expect(transport.requests.first.headers['Prefer'], 'return=minimal');
  });
}
