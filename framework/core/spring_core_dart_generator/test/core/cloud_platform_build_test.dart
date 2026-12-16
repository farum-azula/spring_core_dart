// What the build knows of cloud platforms: @RequiresCloudPlatform goes into
// the bean's definition and its metadata, and a bean conditional on another
// platform than the one the configuration sets for every profile is left
// out of the build.
import 'package:test/test.dart';

import '../support/spring_builder.dart';
import '../support/spring_metadata.dart';

const _bootImport =
    "import 'package:spring_boot_dart/spring_boot_dart.dart';\n";

const _platformBeans =
    '''
$_bootImport
@Component()
@ConditionalOnCloudPlatform(CloudPlatform.kubernetes)
class Probes {}

@Component()
@ConditionalOnCloudPlatform(CloudPlatform.supabase)
class CronEndpoint {}

@Configuration(proxyBeanMethods: false)
@ConditionalOnCloudPlatform(CloudPlatform.heroku)
class DynoConfig {
  @Bean()
  Dyno dyno() => Dyno();
}

class Dyno {}

@Component()
class Plain {}
''';

const _bootSupabase = '''
spring:
  main:
    cloud-platform: supabase
''';

void main() {
  group('@RequiresCloudPlatform in the definition', () {
    test('a class names its platform', () async {
      final output = await generateModule('''
@Component()
@RequiresCloudPlatform(CloudPlatform.supabase)
class EdgeEmbeddings {}
''');
      expect(
        output,
        hasCode(
          "name:r'edgeEmbeddings',"
          "source:r'package:pkg/src/service.dart#EdgeEmbeddings',"
          'requiredCloudPlatforms:const[CloudPlatform.supabase],',
        ),
      );
    });

    test('a @Bean method names any of several', () async {
      final output = await generateModule('''
class Kv {}

@Configuration(proxyBeanMethods: false)
class Store {
  @Bean()
  @RequiresCloudPlatform.anyOf([CloudPlatform.supabase, CloudPlatform.denoDeploy])
  Kv kv() => Kv();
}
''');
      expect(
        output,
        hasCode(
          'requiredCloudPlatforms:const[CloudPlatform.supabase,'
          'CloudPlatform.denoDeploy]',
        ),
      );
    });

    test('a @Bean method of a class with a requirement needs a platform '
        'both name', () async {
      final output = await generateModule('''
class Kv {}

@Configuration(proxyBeanMethods: false)
@RequiresCloudPlatform.anyOf([CloudPlatform.supabase, CloudPlatform.denoDeploy])
class Store {
  @Bean()
  @RequiresCloudPlatform(CloudPlatform.denoDeploy)
  Kv kv() => Kv();
}
''');
      expect(
        output,
        hasCode(
          "factoryMethodName:r'kv',"
          'requiredCloudPlatforms:const[CloudPlatform.denoDeploy],',
        ),
      );
      expect(
        output,
        hasCode(
          "name:r'store',source:r'package:pkg/src/service.dart#Store',"
          'requiredCloudPlatforms:const[CloudPlatform.supabase,'
          'CloudPlatform.denoDeploy],',
        ),
      );
    });

    test('a class and its @Bean method that share no platform fail the '
        'build', () async {
      await expectBuildError(
        '''
class Kv {}

@Configuration(proxyBeanMethods: false)
@RequiresCloudPlatform(CloudPlatform.supabase)
class Store {
  @Bean()
  @RequiresCloudPlatform(CloudPlatform.vercel)
  Kv kv() => Kv();
}
''',
        '@RequiresCloudPlatform on Store.kv: Store requires supabase and the '
            'method vercel, so the bean works on no platform',
      );
    });

    test('a bean without one gets no requirement', () async {
      final output = await generateModule('@Component()\nclass Plain {}\n');
      expect(output, isNot(contains('requiredCloudPlatforms')));
    });

    test('on a class that is no bean the build fails', () async {
      await expectBuildError('''
@RequiresCloudPlatform(CloudPlatform.supabase)
class Report {}
''', '@RequiresCloudPlatform on class Report, which is no bean');
    });

    test('the generated code compiles', () async {
      expect(
        await compileErrors({
          'lib/src/service.dart': '''
class Kv {}

@Component()
@RequiresCloudPlatform(CloudPlatform.supabase)
class EdgeEmbeddings {}

@Configuration(proxyBeanMethods: false)
class Store {
  @Bean()
  @RequiresCloudPlatform.anyOf([CloudPlatform.supabase, CloudPlatform.awsLambda])
  Kv kv() => Kv();
}
''',
        }),
        isEmpty,
      );
    });
  });

  group('the metadata', () {
    test(
      'a bean lists the platforms it requires, a bean without none',
      () async {
        final json = (await runMetadataBuilder({
          'lib/beans.dart':
              '''
$metadataHeader
@Component()
@RequiresCloudPlatform.anyOf([CloudPlatform.supabase, CloudPlatform.awsLambda])
@ConditionalOnProperty('app.embeddings', havingValue: 'edge')
class EdgeEmbeddings {}

@Component()
class Plain {}
''',
        })).json!;
        final bean = namedEntry(json, 'beans', 'edgeEmbeddings');
        expect(bean['requiredCloudPlatforms'], ['supabase', 'aws-lambda']);
        expect(bean['conditions'], [
          "@ConditionalOnProperty('app.embeddings', havingValue: 'edge')",
        ]);
        expect(
          namedEntry(json, 'beans', 'plain'),
          isNot(contains('requiredCloudPlatforms')),
        );
      },
    );

    test('a hand-written BeanDefinition lists them too', () async {
      final json = (await runMetadataBuilder({
        'lib/auto.dart':
            '''
$metadataHeader
class CronEndpoint {}

final auto = <BeanDefinition<Object>>[
  BeanDefinition<CronEndpoint>(
    name: 'cronEndpoint',
    requiredCloudPlatforms: const [CloudPlatform.supabase],
    create: (_) => CronEndpoint(),
  ),
];
''',
      })).json!;
      expect(
        namedEntry(json, 'beans', 'cronEndpoint')['requiredCloudPlatforms'],
        [
          'supabase',
        ],
      );
    });
  });

  group('@ConditionalOnCloudPlatform at build time', () {
    Future<String> build(Map<String, String> resources) => generateModule(
      _platformBeans,
      extra: {
        for (final MapEntry(:key, :value) in resources.entries)
          'lib/resources/$key': value,
      },
    );

    test('a bean conditional on another platform than the one '
        'application.yml sets is left out of the build', () async {
      final output = await build({'application.yml': _bootSupabase});
      expect(output, contains("name:r'cronEndpoint'"));
      expect(output, contains("name:r'plain'"));
      expect(output, isNot(contains("name:r'probes'")));
    });

    test('so are the @Bean methods of a configuration class conditional on '
        'another platform', () async {
      final output = await build({
        'application.properties': 'spring.main.cloud-platform=SUPABASE\n',
      });
      expect(output, isNot(contains("name:r'dynoConfig'")));
      expect(output, isNot(contains("name:r'dyno'")));
    });

    test('without the key every bean stays, decided when the application '
        'starts', () async {
      final output = await build({'application.yml': 'app:\n  name: x\n'});
      for (final name in ['probes', 'cronEndpoint', 'dynoConfig', 'dyno']) {
        expect(output, contains("name:r'$name'"), reason: name);
      }
    });

    test("a key a profile's file sets too keeps every bean", () async {
      final output = await build({
        'application.yml': _bootSupabase,
        'application-local.yml': 'spring:\n  main:\n    cloud-platform: none\n',
      });
      expect(output, contains("name:r'probes'"));
    });

    test('a key an on-profile document sets too keeps every bean', () async {
      final output = await build({
        'application.yml':
            '$_bootSupabase---\n'
            'spring:\n'
            '  config:\n'
            '    activate:\n'
            '      on-profile: local\n'
            '  main:\n'
            '    cloud-platform: none\n',
      });
      expect(output, contains("name:r'probes'"));
    });

    test('a placeholder only the running application resolves keeps every '
        'bean', () async {
      final output = await build({
        'application.yml':
            r'spring.main.cloud-platform: ${CLOUD_PLATFORM}'
            '\n',
      });
      expect(output, contains("name:r'probes'"));
      expect(output, contains("name:r'cronEndpoint'"));
    });
  });
}
