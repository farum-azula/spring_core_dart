// The windows of a feed in the whole test application, started by
// springBootTest(...) with the HTTP transport replaced by a fake one.
@Tags(['supabase'])
library;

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

Map<String, Object?> _row(int id) => {
  'id': id,
  'author': 'ann',
  'title': 'post $id',
  'created_at': DateTime.utc(2026, 3, 1, 9, id).toIso8601String(),
  'score': 0,
};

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

  test('WindowIterator reads window after window, each after the keys of '
      'the last row of the one before', () async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(5), _row(4), _row(3), _row(2)]);
    final posts = app.getBean<Posts>();
    final first = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
      'ann',
      ScrollPosition.keyset(),
    );
    expect([for (final post in first) post.id], [5, 4, 3]);
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(2), _row(1)]);
    final rest = await WindowIterator.of<Post>(
      (position) =>
          posts.findFirst3ByAuthorOrderByCreatedAtDesc('ann', position),
    ).startingAt(first.positionAt(2)).toList();
    expect([for (final post in rest) post.id], [2, 1]);
    expect(
      transport.lastRequest.url.queryParameters['or'],
      '(created_at.lt."2026-03-01T09:03:00.000Z",'
      'and(created_at.eq."2026-03-01T09:03:00.000Z",id.gt.3))',
    );
  });

  test('a @PostgrestQuery window by offset', () async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(3)]);
    final window = await app.getBean<Posts>().feed(
      'ann',
      2,
      ScrollPosition.offset(1),
    );
    expect(window.positionAt(0), ScrollPosition.offset(2));
    expect(window.hasNext, isFalse);
    final asked = transport.lastRequest.url.queryParameters;
    expect(asked['offset'], '2');
    expect(asked['limit'], '3');
  });

  test('WindowIterator reads the windows of the pages of a Pageable, and a '
      'Limit is the limit of a list', () async {
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(1), _row(2), _row(3)]);
    final posts = app.getBean<Posts>();
    final first = await posts.findByAuthor(
      'ann',
      PageRequest.of(0, 2, const Sort([SortOrder.asc('id')])),
    );
    expect([for (final post in first) post.id], [1, 2]);
    expect(first.positionAt(1), ScrollPosition.offset(1));
    expect(transport.lastRequest.url.queryParameters['limit'], '3');
    expect(
      transport.lastRequest.url.queryParameters.containsKey('offset'),
      isFalse,
    );
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(3)]);
    final second = await posts.findByAuthor(
      'ann',
      PageRequest.of(1, 2, const Sort([SortOrder.asc('id')])),
    );
    expect([for (final post in second) post.id], [3]);
    expect(second.hasNext, isFalse);
    expect(transport.lastRequest.url.queryParameters['offset'], '2');
    transport
        .when(HttpMethod.get, '/rest/v1/posts')
        .respond(200, json: [_row(2), _row(1)]);
    await posts.latest('ann', const Limit.of(2));
    expect(transport.lastRequest.url.queryParameters['limit'], '2');
  });
}
