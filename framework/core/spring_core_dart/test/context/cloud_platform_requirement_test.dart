// A bean that can only run on some cloud platforms says so
// (`BeanDefinition.requiredCloudPlatforms`, `@RequiresCloudPlatform`): on
// another platform the start fails, before any bean is created, naming the
// bean, the platforms it needs, where the application runs and what brought
// the bean in. A condition leaves a bean out silently; a requirement does
// not.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

class Embeddings {}

class Scheduler {}

class Clock {
  Clock() {
    created++;
  }

  static int created = 0;
}

// What a property condition says of itself, as `@ConditionalOnProperty`
// does.
class OnStore implements Condition {
  const OnStore(this.value);

  final String value;

  @override
  bool matches(ConditionContext context) =>
      context.environment.getProperty('app.embeddings') == value;

  @override
  String toString() => '@ConditionalOnProperty (app.embeddings=$value)';
}

BeanDefinition<Embeddings> edgeEmbeddings({
  List<CloudPlatform> platforms = const [CloudPlatform.supabase],
  List<Condition> conditions = const [],
}) => BeanDefinition<Embeddings>(
  name: 'edgeEmbeddings',
  source: 'package:app/src/edge_embeddings.dart#EdgeEmbeddings',
  requiredCloudPlatforms: platforms,
  conditions: conditions,
  create: (_) => Embeddings(),
);

AnnotationConfigApplicationContext start(
  List<BeanDefinition<Object>> definitions, {
  Map<String, Object?> properties = const {},
  Map<String, String> system = const {},
}) {
  final environment = StandardEnvironment(systemEnvironment: system)
    ..propertySources.addFirst(MapPropertySource('test', properties));
  return AnnotationConfigApplicationContext([
    BeanModule('app', definitions),
  ], environment: environment)..refresh();
}

void main() {
  setUp(() => Clock.created = 0);

  test('a bean that requires a platform starts on that platform', () {
    final context = start(
      [edgeEmbeddings()],
      properties: {'spring.main.cloud-platform': 'supabase'},
    );
    expect(context.containsBean('edgeEmbeddings'), isTrue);
  });

  test('a detected platform satisfies it too', () {
    final context = start(
      [edgeEmbeddings()],
      system: {'SB_REGION': 'eu-central-1'},
    );
    expect(context.containsBean('edgeEmbeddings'), isTrue);
  });

  test('a bean of several platforms starts on any of them', () {
    final context = start(
      [
        edgeEmbeddings(
          platforms: [CloudPlatform.supabase, CloudPlatform.denoDeploy],
        ),
      ],
      properties: {'spring.main.cloud-platform': 'deno-deploy'},
    );
    expect(context.containsBean('edgeEmbeddings'), isTrue);
  });

  test('on another platform the start fails, naming the bean, the platform '
      'it needs and where the application runs', () {
    expect(
      () => start(
        [edgeEmbeddings()],
        properties: {'spring.main.cloud-platform': 'cloudflare'},
      ),
      throwsA(
        isA<CloudPlatformRequirementException>()
            .having((e) => e.beanNames, 'beanNames', ['edgeEmbeddings'])
            .having((e) => e.platform, 'platform', CloudPlatform.cloudflare)
            .having(
              (e) => e.message,
              'message',
              allOf(
                contains("'edgeEmbeddings'"),
                contains('package:app/src/edge_embeddings.dart'),
                contains('runs only on supabase'),
                contains('@RequiresCloudPlatform'),
                contains('runs on cloudflare'),
                contains('spring.main.cloud-platform=cloudflare'),
              ),
            ),
      ),
    );
  });

  test('without a platform the start fails and says none was found', () {
    expect(
      () => start([edgeEmbeddings()]),
      throwsA(
        isA<CloudPlatformRequirementException>()
            .having((e) => e.platform, 'platform', isNull)
            .having(
              (e) => e.message,
              'message',
              allOf(
                contains('runs on no cloud platform'),
                contains('spring.main.cloud-platform is not set'),
              ),
            ),
      ),
    );
  });

  test('a platform detected from the environment is said to be detected', () {
    expect(
      () => start([edgeEmbeddings()], system: {'DYNO': 'web.1'}),
      throwsA(
        isA<CloudPlatformRequirementException>().having(
          (e) => e.message,
          'message',
          contains('runs on heroku (detected from the environment)'),
        ),
      ),
    );
  });

  test('the condition that brought the bean in is named', () {
    expect(
      () => start(
        [
          edgeEmbeddings(conditions: const [OnStore('edge')]),
        ],
        properties: {
          'spring.main.cloud-platform': 'vercel',
          'app.embeddings': 'edge',
        },
      ),
      throwsA(
        isA<CloudPlatformRequirementException>().having(
          (e) => e.message,
          'message',
          contains('@ConditionalOnProperty (app.embeddings=edge)'),
        ),
      ),
    );
  });

  test('a bean its condition leaves out is not checked', () {
    final context = start(
      [
        edgeEmbeddings(conditions: const [OnStore('edge')]),
      ],
      properties: {'spring.main.cloud-platform': 'vercel'},
    );
    expect(context.containsBean('edgeEmbeddings'), isFalse);
  });

  test('every bean on the wrong platform is in the one error, and no bean '
      'was created', () {
    expect(
      () => start(
        [
          BeanDefinition<Clock>(name: 'clock', create: (_) => Clock()),
          edgeEmbeddings(),
          BeanDefinition<Scheduler>(
            name: 'cronEndpoint',
            requiredCloudPlatforms: const [CloudPlatform.supabase],
            create: (_) => Scheduler(),
          ),
        ],
        properties: {'spring.main.cloud-platform': 'aws-lambda'},
      ),
      throwsA(
        isA<CloudPlatformRequirementException>()
            .having((e) => e.beanNames, 'beanNames', [
              'edgeEmbeddings',
              'cronEndpoint',
            ])
            .having(
              (e) => e.message,
              'message',
              allOf(contains("'edgeEmbeddings'"), contains("'cronEndpoint'")),
            ),
      ),
    );
    expect(Clock.created, 0);
  });

  test('the annotation names one platform, or any of several', () {
    expect(const RequiresCloudPlatform(CloudPlatform.supabase).platforms, [
      CloudPlatform.supabase,
    ]);
    expect(
      const RequiresCloudPlatform.anyOf([
        CloudPlatform.supabase,
        CloudPlatform.denoDeploy,
      ]).platforms,
      [CloudPlatform.supabase, CloudPlatform.denoDeploy],
    );
  });
}
