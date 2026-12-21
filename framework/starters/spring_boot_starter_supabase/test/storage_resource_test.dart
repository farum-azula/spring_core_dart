@Tags(['supabase'])
library;

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';
import 'stores_support.dart';

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  void answer(String bucket, String path, List<int> bytes) => transport
      .when(HttpMethod.get, '/storage/v1/object/authenticated/$bucket/$path')
      .respond(200, bytes: bytes);

  group('in an application', () {
    test('a supabase-storage: location reads the object as the service '
        'role when its key is set', () async {
      answer('modules', 'tools/greeter.wasm', [0, 97, 115, 109]);
      await appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(
          context,
          hasBeanNamed('supabaseStorageProtocolResolver'),
        );
        final resource = context.context.getResource(
          'supabase-storage:modules/tools/greeter.wasm',
        );
        expect(resource, isA<SupabaseStorageResource>());
        final bytes = await resource.readAsBytes();
        expect(bytes, [0, 97, 115, 109]);
        final request = transport.requests.single;
        expect(request.headers['apikey'], 'service-key');
        expect(request.headers['Authorization'], 'Bearer service-key');
      });
    });

    test('without the service role key it reads with the anon key', () async {
      answer('public-files', 'a.txt', 'hello'.codeUnits);
      await appRunner(transport, [
        'spring.supabase.service-role-key=',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final resource = context.context.getResource(
          'supabase-storage:public-files/a.txt',
        );
        final text = await resource.readAsString();
        expect(text, 'hello');
        final request = transport.requests.single;
        expect(request.headers['apikey'], 'anon-key');
        expect(request.headers['Authorization'], 'Bearer anon-key');
      });
    });

    test('a missing object fails the read, not the resolution', () async {
      transport
          .when(HttpMethod.get, '/storage/v1/object/authenticated/b/none')
          .respond(
            400,
            json: {
              'statusCode': '404',
              'error': 'not_found',
              'message': 'Object not found',
            },
          );
      await appRunner(transport).runAsync((context) async {
        final resource = context.context.getResource('supabase-storage:b/none');
        expect(resource.exists(), isTrue);
        await expectLater(
          resource.readAsBytes(),
          throwsA(isA<StorageObjectNotFoundException>()),
        );
      });
    });

    test('with spring.supabase.storage.locations.enabled false there is '
        'no resolver and the location is a resource that does not '
        'exist', () async {
      await appRunner(transport, [
        'spring.supabase.storage.locations.enabled=false',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(
          context,
          isNot(hasBeanNamed('supabaseStorageProtocolResolver')),
        );
        expect(context, hasSingleBean<StorageTemplate>());
        final resource = context.context.getResource(
          'supabase-storage:modules/greeter.wasm',
        );
        expect(resource, isNot(isA<SupabaseStorageResource>()));
        expect(resource.exists(), isFalse);
        expect(transport.requests, isEmpty);
      });
    });
  });

  group('the build switch', () {
    test('the module is in the build unless '
        'spring.supabase.storage.locations.enabled is false', () {
      expect(
        moduleAnnotation(
          'springBootStarterSupabaseStorageLocationsAutoConfiguration',
        ),
        contains(
          'AutoConfigurationBuild( '
          "'spring.supabase.storage.locations.enabled', "
          'whenMissing: BuildInclusion.always',
        ),
      );
    });

    test("the example's application, without the switch, has it", () {
      final generated = shipped('example/spring_gen/example.spring.dart');
      expect(
        generated,
        contains('springBootStarterSupabaseStorageLocationsAutoConfiguration'),
      );
    });
  });

  group('the resolver', () {
    var lookups = 0;
    StorageTemplate storage() {
      lookups++;
      throw StateError('no project in this test');
    }

    final resolver = SupabaseStorageProtocolResolver(storage: storage);
    final loader = DefaultResourceLoader();

    setUp(() => lookups = 0);

    test('leaves other locations to the next resolver', () {
      expect(resolver.resolve('resources:a.txt', loader), isNull);
      expect(resolver.resolve('supabase:b/a.txt', loader), isNull);
      expect(resolver.resolve('https://example.com/a.wasm', loader), isNull);
    });

    test('splits the bucket from the path and looks the template up only '
        'when the object is read', () {
      final resource =
          resolver.resolve('supabase-storage:media/2026/cover.png', loader)!
              as SupabaseStorageResource;
      expect(resource.bucket, 'media');
      expect(resource.path, '2026/cover.png');
      expect(resource.serviceRole, isFalse);
      expect(resource.filename, 'cover.png');
      expect(
        '${resource.uri}',
        'supabase-storage:media/2026/cover.png',
      );
      expect(
        resource.description,
        'Supabase Storage object [media/2026/cover.png]',
      );
      expect(resource.supportsSyncRead, isFalse);
      expect(lookups, 0);
      expect(resource.readAsBytes, throwsStateError);
      expect(lookups, 1);
    });

    test('a relative resource stays in the bucket and the directory', () {
      final resource = resolver.resolve(
        'supabase-storage:media/2026/cover.png',
        loader,
      )!;
      final sibling =
          resource.createRelative('thumb.png') as SupabaseStorageResource;
      expect(sibling.bucket, 'media');
      expect(sibling.path, '2026/thumb.png');
      final top =
          resolver
                  .resolve('supabase-storage:media/cover.png', loader)!
                  .createRelative('x.png')
              as SupabaseStorageResource;
      expect(top.path, 'x.png');
    });

    test('a location without a bucket or a path is an error that names '
        'the form', () {
      for (final location in [
        'supabase-storage:',
        'supabase-storage:media',
        'supabase-storage:/cover.png',
        'supabase-storage:media/',
      ]) {
        expect(
          () => resolver.resolve(location, loader),
          throwsA(
            isA<ArgumentError>().having(
              (error) => '${error.message}',
              'message',
              contains('supabase-storage:<bucket>/<path>'),
            ),
          ),
          reason: location,
        );
      }
    });
  });
}
