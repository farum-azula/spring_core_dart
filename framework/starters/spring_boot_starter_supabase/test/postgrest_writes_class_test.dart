// The writes of @PostgrestQuery and @PostgrestUpdate as a @SpringBootTest
// class of the test application, the HTTP transport replaced by a fake
// one (@TestBean). The generator writes
// spring_gen/postgrest_writes_class.test.spring.dart.
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/supabase_app.dart';
import 'spring_gen/postgrest_writes_class.test.spring.dart';

@SpringBootTest(
  application: 'test/app/supabase_app.dart',
  properties: {
    'spring.supabase.url': 'https://abcd.supabase.co',
    'spring.supabase.anon-key': 'anon-key',
  },
  webEnvironment: WebEnvironment.none,
)
class PostgrestWritesTest {
  // The application is the starter's own test: a dependant of the starter
  // gets these auto-configurations from the build.
  @ContextInitializer()
  static void addTheStarter(ConfigurableApplicationContext context) => context
    ..register(springBootStarterSupabaseDataAutoConfiguration)
    ..register(springBootStarterSupabaseAutoConfiguration);

  @TestBean(type: HttpTransport)
  final transport = MockHttpTransport();

  @Autowired()
  late Tickets tickets;

  @BeforeEach()
  void forget() => transport.reset();

  @Test()
  Future<void> aWholeObjectIsTheChange() async {
    transport.when(HttpMethod.patch, '/rest/v1/tickets').respond(204);
    await tickets.change('ada', TicketChange(owner: 'bob'));
    final request = transport.lastRequest;
    expect(request.url.query, 'owner=eq.ada');
    expect(request.headers['Prefer'], 'return=minimal');
    expect(jsonDecode(utf8.decode(request.body!)), {
      'owner': 'bob',
      'priority': null,
    });
  }

  @Test()
  Future<void> aBoundedDeleteGivesTheRowsItDeleted() async {
    transport
        .when(HttpMethod.delete, '/rest/v1/tickets')
        .respond(
          200,
          json: [
            {'id': 3, 'title': 'lamp', 'owner': 'ada', 'priority': 'low'},
          ],
        );
    final deleted = await tickets.dropOne('ada');
    expect(deleted.single.title, 'lamp');
    expect(
      transport.lastRequest.headers['Prefer'],
      'return=representation, handling=strict, max-affected=1',
    );
  }
}

void main() => runSpringTests();
