import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

void main() {
  final insecure = {
    'spring.flutter.theme.ocean.location': Uri.parse('http://themes.lan/a.yml'),
  };
  final secure = {'p': Uri.parse('https://x.example/a')};

  test('only http is insecure', () {
    expect(RemoteAddressPolicy.insecure(Uri.parse('http://x/a')), isTrue);
    expect(RemoteAddressPolicy.insecure(Uri.parse('https://x/a')), isFalse);
  });

  test('insecure addresses stop the start by default, naming them', () {
    expect(const RemoteAddressPolicy().check(secure), isEmpty);
    expect(
      () => const RemoteAddressPolicy().check({...secure, ...insecure}),
      throwsA(
        isA<InsecureConnectionException>()
            .having((e) => e.locations, 'locations', insecure)
            .having(
              (e) => e.toString(),
              'message',
              allOf(
                contains('not secure'),
                contains(
                  'http://themes.lan/a.yml '
                  '(spring.flutter.theme.ocean.location)',
                ),
                contains('spring.remote.allow-insecure'),
              ),
            ),
      ),
    );
  });

  test('allowed: they are used, and a warning lists them', () {
    final records = <SpringLogRecord>[];
    final stop = SpringLog.listen(records.add);
    addTearDown(stop);
    expect(
      const RemoteAddressPolicy(allowInsecure: true).check(insecure),
      insecure,
    );
    expect(
      records.map((r) => '${r.level.name} ${r.message}'),
      contains(
        allOf(
          startsWith('warning'),
          contains('spring.remote.allow-insecure'),
          contains('http://themes.lan/a.yml'),
        ),
      ),
    );
  });

  test('the property', () {
    final environment = StandardEnvironment()
      ..propertySources.addFirst(
        const MapPropertySource('t', {'spring.remote.allow-insecure': 'true'}),
      );
    expect(RemoteAddressPolicy.of(environment).allowInsecure, isTrue);
    expect(
      RemoteAddressPolicy.of(StandardEnvironment()).allowInsecure,
      isFalse,
    );
  });

  test('spring.remote.max-size is the most read of a location, 64 MB unless '
      'set', () {
    final environment = StandardEnvironment()
      ..propertySources.addFirst(
        const MapPropertySource('t', {'spring.remote.max-size': '1KB'}),
      );
    expect(RemoteAddressPolicy.of(environment).maxBytes, 1024);
    expect(
      RemoteAddressPolicy.of(StandardEnvironment()).maxBytes,
      64 * 1024 * 1024,
    );
  });
}
