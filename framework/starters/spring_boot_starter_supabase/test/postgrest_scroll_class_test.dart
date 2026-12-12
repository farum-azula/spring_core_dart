// The windows of a feed as a @SpringBootTest class of the test application,
// the HTTP transport replaced by a fake one (@TestBean). The generator
// writes spring_gen/postgrest_scroll_class.test.spring.dart.
@Tags(['supabase'])
library;

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/supabase_app.dart';
import 'spring_gen/postgrest_scroll_class.test.spring.dart';

Map<String, Object?> _row(int id, int score) => {
  'id': id,
  'author': 'ann',
  'title': 'post $id',
  'created_at': DateTime.utc(2026, 3, 1, 9, id).toIso8601String(),
  'score': score,
};

@SpringBootTest(
  application: 'test/app/supabase_app.dart',
  properties: {
    'spring.supabase.url': 'https://abcd.supabase.co',
    'spring.supabase.anon-key': 'anon-key',
  },
  webEnvironment: WebEnvironment.none,
)
class PostgrestScrollTest {
  // The application is the starter's own test: a dependant of the starter
  // gets these auto-configurations from the build.
  @ContextInitializer()
  static void addTheStarter(ConfigurableApplicationContext context) => context
    ..register(springBootStarterSupabaseDataAutoConfiguration)
    ..register(springBootStarterSupabaseAutoConfiguration);

  @TestBean(type: HttpTransport)
  final transport = MockHttpTransport();

  @Autowired()
  late Posts posts;

  @BeforeEach()
  void forget() => transport.reset();

  @Test()
  Future<void> tiesOfTheScoreAreBrokenByTheId() async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(1, 0), _row(2, 0), _row(3, 0)]);
    final window = await posts.findFirst2ByAuthorOrderByScore(
      'ann',
      ScrollPosition.keyset(),
    );
    expect([for (final post in window) post.id], [1, 2]);
    expect(window.hasNext, isTrue);
    expect(window.positionAt(1), ScrollPosition.forward({'score': 0, 'id': 2}));
    expect(
      transport.lastRequest.url.queryParameters['order'],
      'score.asc,id.asc',
    );
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(3, 0)]);
    await posts.findFirst2ByAuthorOrderByScore('ann', window.positionAt(1));
    expect(
      transport.lastRequest.url.queryParameters['or'],
      '(score.gt.0,and(score.eq.0,id.gt.2))',
    );
  }

  @Test()
  Future<void> aPositionKeptAsJsonContinuesWhereItWas() async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(1, 0)]);
    final kept = ScrollPosition.forward({
      'createdAt': DateTime.utc(2026, 3, 1, 9, 2),
      'id': 2,
    }).toJson();
    await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
      'ann',
      ScrollPosition.fromJson(kept),
    );
    expect(
      transport.lastRequest.url.queryParameters['or'],
      '(created_at.lt."2026-03-01T09:02:00.000Z",'
      'and(created_at.eq."2026-03-01T09:02:00.000Z",id.gt.2))',
    );
  }

  @Test()
  Future<void> aPageableWindowReadsAtTheOffsetOfItsPage() async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(4, 0), _row(5, 0)]);
    final window = await posts.paged(
      'ann',
      PageRequest.of(1, 3, const Sort([SortOrder.asc('id')])),
    );
    expect([for (final post in window) post.id], [4, 5]);
    expect(window.hasNext, isFalse);
    expect(window.positionAt(0), ScrollPosition.offset(3));
    final asked = transport.lastRequest.url.queryParameters;
    expect(asked['offset'], '3');
    expect(asked['limit'], '4');
  }

  @Test()
  Future<void> aLimitIsTheSizeOfAWindow() async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(1, 0), _row(2, 0)]);
    final window = await posts.findByAuthorOrderById(
      'ann',
      ScrollPosition.keyset(),
      const Limit.of(1),
    );
    expect([for (final post in window) post.id], [1]);
    expect(window.hasNext, isTrue);
    expect(transport.lastRequest.url.queryParameters['limit'], '2');
  }
}

void main() => runSpringTests();
