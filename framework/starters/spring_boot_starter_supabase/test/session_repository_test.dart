@Tags(['supabase'])
library;

// SupabaseSessionRepository: the contract of every SessionRepository (the
// AI starter's, run here over the fake PostgREST), the calls it makes (one
// insert for a batch of events, a version taken by another writer, the
// reads that go on past one answer of the REST API, as the service role),
// the repository an application with
// spring.ai.session.repository.supabase.enabled gets, and its build switch.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart'
    show
        springBootStarterAiAutoConfiguration,
        springBootStarterAiSessionAutoConfiguration;
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_supabase/ai.dart';
import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart'
    show springBootStarterSupabaseSessionRepositoryAutoConfiguration;
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../spring_boot_starter_ai/test/session/session_repository_contract.dart';
import 'app_support.dart';
import 'fake_postgrest.dart';
import 'stores_support.dart';

void main() {
  group('on the REST API', () {
    sessionRepositoryContract(() {
      final credentials = serviceCredentials();
      return SupabaseSessionRepository(
        http: storeHttp(sessionDatabase(), credentials),
        credentials: credentials,
      );
    });
  });

  group('the calls', () {
    late FakePostgrest db;
    late SupabaseSessionRepository repository;

    SupabaseSessionRepository over(FakePostgrest database, {int? maxRows}) {
      final credentials = serviceCredentials();
      return SupabaseSessionRepository(
        http: storeHttp(database, credentials),
        credentials: credentials,
        maxRows: maxRows ?? database.maxRows,
      );
    }

    setUp(() {
      db = sessionDatabase();
      repository = over(db);
    });

    Future<Session> newSession([Map<String, Object?> metadata = const {}]) =>
        repository.save(
          Session(id: 'session-${db.requests.length}', metadata: metadata),
        );

    SessionEvent said(String sessionId, String text, {String? id}) =>
        SessionEvent(id: id, sessionId: sessionId, message: UserMessage(text));

    List<FakeRequest> posts(String table) => [
      for (final request in db.requests)
        if (request.method == HttpMethod.post && request.resource == table)
          request,
    ];

    test('appendEvents is one insert of all the events, at the version '
        'after the one it read', () async {
      final session = await newSession();
      final before = db.requests.length;
      expect(
        await repository.appendEvents(session.id, [
          said(session.id, 'one'),
          said(session.id, 'two'),
          said(session.id, 'three'),
        ], 0),
        isTrue,
      );
      final calls = db.requests.sublist(before);
      expect(calls.map((c) => c.method), [HttpMethod.get, HttpMethod.post]);
      final rows = (jsonDecode(calls.last.body!) as List<Object?>)
          .cast<Map<String, Object?>>();
      expect([for (final row in rows) row['version']], [1, 1, 1]);
      expect([for (final row in rows) row['position']], [0, 1, 2]);
      expect(await repository.getEventVersion(session.id), 1);
    });

    test('a version another writer took between the read and the insert: '
        'false, and the log as that writer left it', () async {
      final session = await newSession();
      db.beforeInsert = (table, rows) {
        if (table != 'ai_session_events') {
          return;
        }
        db.beforeInsert = null;
        db.table(table).rows.add({
          ...rows.first,
          'event_id': 'theirs',
          'version': 1,
          'position': 0,
        });
      };
      expect(
        await repository.appendEvents(session.id, [
          said(session.id, 'mine'),
        ], 0),
        isFalse,
      );
      expect(
        [
          for (final e in await repository.findEvents(
            session.id,
            EventFilter.all(),
          ))
            e.id,
        ],
        ['theirs'],
      );
      expect(await repository.getEventVersion(session.id), 1);
    });

    test('an event id in the log of another session: appendEvents refuses '
        'the batch, appendEvent fails, and nothing is written', () async {
      final owner = await newSession();
      final other = await newSession();
      await repository.appendEvent(said(owner.id, 'mine', id: 'shared'));
      await expectLater(
        repository.appendEvents(other.id, [
          said(other.id, 'fresh'),
          said(other.id, 'theirs', id: 'shared'),
        ], 0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => '${e.message}',
            'message',
            contains('shared'),
          ),
        ),
      );
      await expectLater(
        repository.appendEvent(said(other.id, 'theirs', id: 'shared')),
        throwsA(isA<StateError>()),
      );
      expect(await repository.findEvents(other.id, EventFilter.all()), isEmpty);
      expect(await repository.getEventVersion(other.id), 0);
    });

    test('appendEvent takes the next version again when another writer took '
        'it', () async {
      final session = await newSession();
      var stolen = 0;
      db.beforeInsert = (table, rows) {
        if (table == 'ai_session_events' && stolen < 2) {
          stolen++;
          db.table(table).rows.add({
            ...rows.first,
            'event_id': 'theirs-$stolen',
            'version': rows.first['version'],
          });
        }
      };
      await repository.appendEvent(said(session.id, 'mine', id: 'mine'));
      expect(posts('ai_session_events'), hasLength(3));
      expect(
        [
          for (final e in await repository.findEvents(
            session.id,
            EventFilter.all(),
          ))
            e.id,
        ],
        ['theirs-1', 'theirs-2', 'mine'],
      );
      expect(await repository.getEventVersion(session.id), 3);
    });

    test('appendEvent gives up after three more tries with an '
        'OptimisticLockingFailureException', () async {
      final session = await newSession();
      var stolen = 0;
      db.beforeInsert = (table, rows) {
        if (table == 'ai_session_events') {
          stolen++;
          db.table(table).rows.add({
            ...rows.first,
            'event_id': 'theirs-$stolen',
            'version': rows.first['version'],
          });
        }
      };
      await expectLater(
        repository.appendEvent(said(session.id, 'mine', id: 'mine')),
        throwsA(isA<OptimisticLockingFailureException>()),
      );
      expect(posts('ai_session_events'), hasLength(4));
    });

    test('findEvents reads on past the rows one answer of the REST API '
        'holds, in the order of the log', () async {
      db = sessionDatabase(maxRows: 3);
      repository = over(db);
      final session = await newSession();
      for (var i = 1; i <= 7; i++) {
        await repository.appendEvent(said(session.id, 'msg-$i'));
      }
      final reads = db.requests.length;
      final events = await repository.findEvents(session.id, EventFilter.all());
      expect(
        [for (final e in events) e.message.text],
        [
          for (var i = 1; i <= 7; i++) 'msg-$i',
        ],
      );
      final pages = db.requests.sublist(reads);
      expect(pages, hasLength(3));
      expect(
        [for (final page in pages) _param(page, 'offset')],
        [null, '3', '6'],
      );
      expect(_param(pages.first, 'order'), 'version.asc,position.asc');
    });

    test('findByMetadata asks the index of the attributes for the value as '
        'text and reads on past one answer', () async {
      db = sessionDatabase(maxRows: 2);
      repository = over(db);
      for (var i = 0; i < 5; i++) {
        await repository.save(
          Session(
            id: 'number-$i',
            createdAt: DateTime.utc(2026, 1, 1, 0, i),
            metadata: {'count': 4242, 'none': null},
          ),
        );
      }
      final reads = db.requests.length;
      final found = await repository.findByMetadata('count', '4242');
      expect(
        [for (final s in found) s.id],
        [
          for (var i = 0; i < 5; i++) 'number-$i',
        ],
      );
      final pages = db.requests.sublist(reads);
      expect(pages, hasLength(3));
      expect(_param(pages.first, 'attributes'), 'cs.{"count":"4242"}');
      expect(_param(pages.first, 'order'), 'created_at.asc,id.asc');
      expect(db.table('ai_sessions').rows.first['attributes'], {
        'count': '4242',
      });
    });

    test('saveIfAbsent is one insert that leaves a session there as it '
        'is', () async {
      final session = Session(id: 'once');
      expect(await repository.saveIfAbsent(session), isTrue);
      expect(await repository.saveIfAbsent(session), isFalse);
      final inserts = posts('ai_sessions');
      expect(inserts, hasLength(2));
      for (final insert in inserts) {
        expect(insert.prefers('resolution=ignore-duplicates'), isTrue);
        expect(insert.prefers('return=representation'), isTrue);
        expect(_param(insert, 'on_conflict'), 'id');
      }
    });

    test('deleteExpiredSessions is one delete that counts the sessions it '
        'removed, their logs with them', () async {
      final now = DateTime.utc(2026, 5, 1, 12);
      for (var i = 0; i < 3; i++) {
        final session = await repository.save(
          Session(
            id: 'old-$i',
            expiresAt: now.subtract(const Duration(hours: 1)),
          ),
        );
        await repository.appendEvent(said(session.id, 'gone'));
      }
      await repository.save(
        Session(id: 'kept', expiresAt: now.add(const Duration(hours: 1))),
      );
      final before = db.requests.length;
      expect(await repository.deleteExpiredSessions(now), 3);
      final calls = db.requests.sublist(before);
      expect(calls, hasLength(1));
      expect(calls.single.method, HttpMethod.delete);
      expect(calls.single.prefers('count=exact'), isTrue);
      expect(_param(calls.single, 'expires_at'), 'lt.${now.toIso8601String()}');
      expect(db.table('ai_session_events').rows, isEmpty);
      expect(
        [
          for (final row in db.table('ai_sessions').rows) row['id'],
        ],
        ['kept'],
      );
    });

    test('an event is stored in the columns of the codec the JDBC '
        "repository uses: its type, its message's type and text, the "
        'payload', () async {
      final session = await newSession();
      final event = said(session.id, 'hello');
      await repository.appendEvent(event);
      final row = db.table('ai_session_events').rows.single;
      final encoded = const SessionEventCodec().encode(event);
      expect(row['event_id'], event.id);
      expect(row['event_type'], 'MESSAGE');
      expect(row['message_type'], 'USER');
      expect(row['message_content'], 'hello');
      expect(row['payload'], encoded.payload);
      expect(row['synthetic'], isFalse);
    });

    test('every call is made as the service role, whoever asks', () async {
      await asUser('alice', () async {
        final session = await newSession({'principalName': 'alice'});
        await repository.appendEvent(said(session.id, 'hello'));
        await repository.findByMetadata('principalName', 'alice');
        await repository.findEvents(session.id, EventFilter.all());
        await repository.delete(session.id);
      });
      expect(db.requests, isNotEmpty);
      for (final request in db.requests) {
        expect(request.headers['apikey'], 'service-key', reason: '$request');
        expect(
          request.headers['Authorization'],
          'Bearer service-key',
          reason: '$request',
        );
      }
    });

    test('a project without the migration: the error names the table and '
        'the command that writes it', () async {
      repository = over(FakePostgrest());
      await expectLater(
        repository.findById('any'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('ai_sessions'),
              contains('dart run spring_boot_starter_supabase:migrations'),
              contains('spring.ai.session.repository.supabase.enabled'),
            ),
          ),
        ),
      );
    });
  });

  group('auto-configuration', () {
    late FakePostgrest db;

    setUp(() => db = sessionDatabase());

    ApplicationContextRunner application(List<String> properties) =>
        baseRunner()
            .withAutoConfiguration(springBootStarterAiAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterSupabaseSessionRepositoryAutoConfiguration,
              const AutoConfigurationModule(
                after: [
                  'springBootStarterSupabaseAutoConfiguration',
                  'springBootStarterAiAutoConfiguration',
                ],
                before: ['springBootStarterAiSessionAutoConfiguration'],
              ),
            )
            .withAutoConfiguration(springBootStarterAiSessionAutoConfiguration)
            .withPropertyValues([
              'spring.ai.chat.client.enabled=false',
              'spring.ai.session.enabled=true',
              'spring.ai.session.repository.supabase.enabled=true',
              ...properties,
            ])
            .withBean<HttpTransport>(() => db);

    const project = [
      'spring.supabase.url=https://abcd.supabase.co',
      'spring.supabase.anon-key=anon-key',
      'spring.supabase.service-role-key=service-key',
    ];

    test("the SessionService keeps its sessions in the project's tables, as "
        'the service role', () async {
      await application(project).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final repository = context.getBean<SessionRepository>();
        expect(repository, isA<SupabaseSessionRepository>());
        expect((repository as SupabaseSessionRepository).maxRows, 1000);
        final service = context.getBean<SessionService>();
        final session = await service.create(
          CreateSessionRequest(
            metadata: {SessionAttributes.agentName: 'librarian'},
          ),
        );
        final found = await repository.findByMetadata(
          SessionAttributes.agentName,
          'librarian',
        );
        expect([for (final s in found) s.id], [session.id]);
        expect(db.requests.first.headers['apikey'], 'service-key');
      });
    });

    test('spring.supabase.db.max-rows sets the rows of one answer', () async {
      await application([
        ...project,
        'spring.supabase.db.max-rows=250',
      ]).runAsync((context) async {
        expect(context.getBean<SupabaseSessionRepository>().maxRows, 250);
      });
    });

    test('without the service role key the start fails naming '
        'spring.supabase.service-role-key', () async {
      await application([
        'spring.supabase.url=https://abcd.supabase.co',
        'spring.supabase.anon-key=anon-key',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.supabase.service-role-key'),
            contains('spring.ai.session.repository.supabase.enabled'),
          ),
        );
      });
    });

    test("the application's own SessionRepository: no Supabase "
        'repository', () async {
      final own = InMemorySessionRepository();
      await application(
        project,
      ).withBean<SessionRepository>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(
          context.getBeanNamesForType<SupabaseSessionRepository>(),
          isEmpty,
        );
        expect(context.getBean<SessionRepository>(), same(own));
      });
    });

    test('the switch off: no Supabase repository', () async {
      await application([
        ...project,
        'spring.ai.session.repository.supabase.enabled=false',
      ]).withBean<SessionRepository>(InMemorySessionRepository.new).runAsync((
        context,
      ) async {
        expect(context.startupFailure, isNull);
        expect(
          context.getBeanNamesForType<SupabaseSessionRepository>(),
          isEmpty,
        );
      });
    });
  });

  group('the build switch', () {
    test('the module is in the build only when '
        'spring.ai.session.repository.supabase.enabled is true, with the '
        'sessions on', () {
      final annotation = moduleAnnotation(
        'springBootStarterSupabaseSessionRepositoryAutoConfiguration',
      );
      expect(
        annotation,
        allOf(
          contains(
            const [
              "AutoConfigurationBuild( 'spring.ai.session.repository",
              ".supabase.enabled', whenMissing: BuildInclusion.never",
            ].join(),
          ),
          contains(
            "AutoConfigurationBuild( 'spring.ai.session.enabled', "
            'whenMissing: BuildInclusion.never',
          ),
          contains("'springBootStarterAiSessionAutoConfiguration'"),
        ),
      );
    });

    test("the example's application, without the switch, has none of it", () {
      final generated = shipped('example/spring_gen/example.spring.dart');
      expect(generated, contains('springBootStarterSupabaseAutoConfiguration'));
      expect(generated, isNot(contains('SupabaseSessionRepository')));
    });
  });
}

String? _param(FakeRequest request, String name) => [
  for (final entry in request.query)
    if (entry.key == name) entry.value,
].firstOrNull;
