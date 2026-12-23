// The failure of a location over the limit masks the secrets of its address.
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

// Reads its body as every fetcher does: up to the request's limit.
final class _Server implements UrlFetcher {
  const _Server();

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    final bytes = await request.readBody(Stream.value(Uint8List(5000)));
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

void main() {
  test('a location in a message shows no password and token', () {
    const location = ResourceLocation(
      location: 'https://reader:pa55w0rd@cdn.example.com/a.yml?token=s3cr3t',
    );
    expect(
      '$location',
      'https://reader:******@cdn.example.com/a.yml?token=******',
    );
    expect(
      '${const ResourceLocation(location: 'resources:a.yml')}',
      'resources:a.yml',
    );
  });

  test('an address that does not parse is a problem of its property, with the '
      'others and without its password', () {
    final locations = ResourceLocations(DefaultResourceLoader());
    expect(
      () => locations.check({
        'app.shop': const ResourceLocation(
          location: 'https://reader:pa#55w0rd@cdn.example.com/shop.glb',
        ),
        'app.menu': const ResourceLocation(
          location:
              'https://reader:pa/55w0rd@cdn.example.com/menu.yml?token=s3',
        ),
      }),
      throwsA(
        isA<ResourceLocationException>().having((e) => e.problems, 'problems', [
          allOf(
            startsWith(
              'app.shop (https://reader:******@cdn.example.com/shop.glb) is '
              'not a valid address: ',
            ),
            isNot(contains('55w0rd')),
          ),
          allOf(
            startsWith(
              'app.menu '
              '(https://reader:******@cdn.example.com/menu.yml?token=******) '
              'is not a valid address: ',
            ),
            isNot(contains('55w0rd')),
          ),
        ]),
      ),
    );
  });

  test('a location over the limit is named without its password and '
      'token', () async {
    final locations = ResourceLocations(
      DefaultResourceLoader(urlFetcher: const _Server()),
      policy: const RemoteAddressPolicy(maxBytes: 1000),
    );
    final read = locations.readAsBytes(
      const ResourceLocation(
        location:
            'https://reader:pa55w0rd@cdn.example.com/shop.glb?token=s3cr3t',
      ),
      property: 'app.shop',
    );
    await expectLater(
      read,
      throwsA(
        isA<ResourceLocationException>().having(
          (e) => e.problems.single,
          'problem',
          allOf([
            contains('app.shop'),
            contains('cdn.example.com/shop.glb'),
            contains('1000 bytes'),
            isNot(contains('pa55w0rd')),
            isNot(contains('s3cr3t')),
          ]),
        ),
      ),
    );
  });
}
