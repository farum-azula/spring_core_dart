// Spring Framework 7.1's strict media types on the server: an Accept that
// does not parse is a 406, a Content-Type that does not parse a 415.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final app = springBootTest(
    testApplication,
    properties: {'logging.level.root': 'off'},
  );

  test(
    'an Accept that does not parse is a 406 when a body is written',
    () async {
      for (final accept in [
        'text/plain;q=1;q=0.5', // a parameter given twice
        'application/json;charset', // a parameter without a value
      ]) {
        final reply = await app.mockMvc.get(
          '/misc/text',
          headers: {'Accept': accept},
        );
        expect(reply.response.statusCode, 406, reason: accept);
        expect(reply.response.json, {
          'type': 'about:blank',
          'title': 'Not Acceptable',
          'status': 406,
          'detail': 'Could not parse Accept header.',
        });
      }
    },
  );

  test('a mapping with produces does not match it: a 406 too', () async {
    final reply = await app.mockMvc.get(
      '/misc/bytes',
      headers: {'Accept': 'application/octet-stream;v;v'},
    );
    expect(reply.response.statusCode, 406);
    expect(
      (reply.response.json! as Map)['detail'],
      'Acceptable representations: [application/octet-stream].',
    );
  });

  test('a valid Accept still chooses the type', () async {
    final reply = await app.mockMvc.get(
      '/misc/text',
      headers: {'Accept': 'text/plain;q=0.9, */*;q=0.1'},
    );
    expect(reply.response.statusCode, 200);
    expect(reply.response.bodyText, 'hello');
  });

  test('a Content-Type that does not parse is a 415 for a body', () async {
    final reply = await app.mockMvc.post(
      '/misc/json-only',
      body: '{"a": 1}',
      headers: {'Content-Type': 'application/json; charset=utf-8; charset=x'},
    );
    expect(reply.response.statusCode, 415);
  });
}
