import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

void main() {
  String masked(String url) => '${HttpSecrets.maskedUrl(Uri.parse(url))}';

  test('the password and the credential parameters of an address are '
      'masked', () {
    expect(
      masked('https://ada:pa55w0rd@cdn.test/a.yml?token=s3cr3t&page=2#top'),
      'https://ada:******@cdn.test/a.yml?token=******&page=2#top',
    );
    for (final name in [
      'code',
      'id_token_hint',
      'sig',
      'Signature',
      'X-Amz-Signature',
      'X-OSS-Signature',
      'X-Amz-Credential',
    ]) {
      expect(masked('https://cdn.test/a?$name=s3cr3t'), endsWith('=******'));
    }
  });

  test('an address without a secret is shown as it is', () {
    for (final url in [
      'https://ada@cdn.test/a.yml',
      'https://cdn.test/a.yml?page=2&token&design=dark',
      'https://cdn.test/a.yml?',
      'https://cdn.test/a.yml?name=%E9',
      '/books',
    ]) {
      expect(masked(url), url);
    }
  });

  test('what is masked already stays as it is', () {
    const shown = 'https://ada:***@cdn.test/a?token=***&code=******&page=2';
    expect(masked(shown), shown);
    expect(
      masked('https://ada:***@cdn.test/a?token=s3cr3t***'),
      'https://ada:***@cdn.test/a?token=******',
    );
  });

  test('a relative address is masked too, with the mask of the caller', () {
    final url = Uri.parse('/api/books?page=2&api_key=s3cr3t');
    expect('${HttpSecrets.maskedUrl(url)}', '/api/books?page=2&api_key=******');
    expect(
      '${HttpSecrets.maskedUrl(url, mask: '***')}',
      '/api/books?page=2&api_key=***',
    );
  });
}
