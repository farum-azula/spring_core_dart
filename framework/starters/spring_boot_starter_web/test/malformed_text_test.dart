// A request body is read as text in its charset, strictly, as Jackson
// reads JSON: bytes that are not valid in it (a body in Windows-1252 sent
// without a charset, a body cut in the middle of a character) are the
// client's error, a 400, not text with replacement characters handed to
// the controller.
import 'dart:convert';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final app = springBootTest(
    testApplication,
    properties: {'logging.level.root': 'off'},
  );

  // `{"name":"café"}` with the é of ISO-8859-1 (and Windows-1252): one
  // byte, 0xE9, which UTF-8 reads only as the start of a longer sequence.
  final latinJson = [...'{"name":"caf'.codeUnits, 0xE9, ...'"}'.codeUnits];
  const unreadable = {
    'type': 'about:blank',
    'title': 'Bad Request',
    'status': 400,
    'detail': 'Failed to read request',
  };

  group('a JSON body', () {
    test('that is not valid UTF-8 is a 400', () async {
      await app.mockMvc
          .post(
            '/misc/json-only',
            body: latinJson,
            headers: {'Content-Type': 'application/json'},
          )
          .andExpect(status: 400, json: unreadable);
    });

    test('cut in the middle of a character is a 400', () async {
      final bytes = utf8.encode('{"cost":"5 €"}');
      await app.mockMvc
          .post(
            '/misc/json-only',
            // The last byte of € is missing.
            body: [...bytes.sublist(0, bytes.length - 3), ...'"}'.codeUnits],
            headers: {'Content-Type': 'application/json'},
          )
          .andExpect(status: 400, json: unreadable);
    });

    test('in UTF-8 is read with every character', () async {
      const text = 'café, naïve, 5 €, ½ → ¾, 🎉';
      await app.mockMvc
          .post(
            '/misc/json-only',
            body: utf8.encode(jsonEncode({'name': text})),
            headers: {'Content-Type': 'application/json'},
          )
          .andExpect(status: 200, json: {'name': text});
    });

    test('is read in the charset it declares', () async {
      await app.mockMvc
          .post(
            '/misc/json-only',
            body: latinJson,
            headers: {'Content-Type': 'application/json; charset=ISO-8859-1'},
          )
          .andExpect(status: 200, json: {'name': 'café'});
    });
  });

  group('a String body', () {
    test('that is not valid UTF-8 is a 400', () async {
      await app.mockMvc
          .post(
            '/plain/text',
            body: [...'caf'.codeUnits, 0xE9],
            headers: {'Content-Type': 'text/plain'},
          )
          .andExpect(
            status: 400,
            json: containsPair('detail', 'Failed to read request'),
          );
    });

    test('that is not valid in the charset it declares is a 400', () async {
      await app.mockMvc
          .post(
            '/plain/text',
            body: [...'caf'.codeUnits, 0xE9],
            headers: {'Content-Type': 'text/plain; charset=US-ASCII'},
          )
          .andExpect(
            status: 400,
            json: containsPair('detail', 'Failed to read request'),
          );
    });

    test('in UTF-8 is read with every character', () async {
      const text = 'café, naïve, 5 €, ½ → ¾, 🎉';
      await app.mockMvc
          .post(
            '/plain/text',
            body: utf8.encode(text),
            headers: {'Content-Type': 'text/plain; charset=UTF-8'},
          )
          .andExpect(status: 200, body: '${text.length}');
    });
  });

  group('a multipart request', () {
    MockMultipartFile file() =>
        MockMultipartFile('file', 'a.txt', 'text/plain', [1, 2]);

    test('with a text field that is not valid UTF-8 is a 400', () async {
      await app.mockMvc
          .multipart(
            '/files/upload',
            files: [
              file(),
              // No file name: a text field.
              MockMultipartFile('note', null, null, [...'caf'.codeUnits, 0xE9]),
            ],
          )
          .andExpect(
            status: 400,
            json: containsPair(
              'detail',
              'Failed to parse multipart request: the field "note" is not '
                  'valid UTF-8 (4 bytes): Unfinished UTF-8 octet sequence '
                  '(at byte 4)',
            ),
          );
    });

    test('with a JSON part that is not valid UTF-8 is a 400', () async {
      await app.mockMvc
          .multipart(
            '/files/book',
            files: [
              MockMultipartFile('book', null, 'application/json', latinJson),
            ],
          )
          .andExpect(
            status: 400,
            json: containsPair('detail', 'Failed to read request'),
          );
    });

    test('in UTF-8 is read with every character', () async {
      const title = 'naïve, 5 €, ½ → ¾, 🎉';
      await app.mockMvc
          .multipart(
            '/files/upload',
            files: [file()],
            params: {'note': title},
          )
          .andExpect(status: 200, json: containsPair('note', title));
      await app.mockMvc
          .multipart(
            '/files/book',
            files: [
              MockMultipartFile(
                'book',
                null,
                'application/json',
                utf8.encode(jsonEncode({'isbn': '9999', 'title': title})),
              ),
            ],
          )
          .andExpect(status: 200, json: containsPair('title', title));
    });
  });
}
