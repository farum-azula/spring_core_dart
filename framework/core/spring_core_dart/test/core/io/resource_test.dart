import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

class _AsyncOnly extends AbstractResource {
  const _AsyncOnly();
  @override
  String get description => 'async only';
  @override
  bool exists() => true;
  @override
  Future<Uint8List> readAsBytes() async =>
      Uint8List.fromList(utf8.encode('a=1'));
}

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('scd_io_'));
  tearDown(() => temp.deleteSync(recursive: true));

  File write(String path, String content) => File('${temp.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  group('ByteArrayResource', () {
    test('reads sync and async, copies bytes', () async {
      final bytes = Uint8List.fromList([104, 105]);
      final resource = ByteArrayResource(bytes, description: 'hi');
      bytes[0] = 0;
      expect(resource.exists(), isTrue);
      expect(resource.isReadable, isTrue);
      expect(resource.supportsSyncRead, isTrue);
      expect(resource.readAsStringSync(), 'hi');
      expect(await resource.readAsString(), 'hi');
      expect(await resource.readAsBytes(), [104, 105]);
      expect(resource.filename, isNull);
      expect(resource.uri, isNull);
      expect(resource.toString(), 'hi');
      expect(
        () => resource.createRelative('x'),
        throwsA(isA<UnsupportedError>()),
      );
    });

    test('fromString and equality', () {
      final a = ByteArrayResource.fromString('héllo');
      expect(a.readAsStringSync(), 'héllo');
      expect(a.description, 'Byte array resource');
      expect(a, ByteArrayResource.fromString('héllo'));
      expect(a == ByteArrayResource.fromString('hello'), isFalse);
      expect(a == ByteArrayResource.fromString('héll'), isFalse);
      expect(a.hashCode, ByteArrayResource.fromString('héllo').hashCode);
    });
  });

  test('DescriptiveResource never exists', () async {
    const resource = DescriptiveResource('nothing');
    expect(resource.exists(), isFalse);
    expect(resource.isReadable, isFalse);
    expect(resource.supportsSyncRead, isFalse);
    expect(() => resource.readAsBytesSync(), throwsUnsupportedError);
    await expectLater(resource.readAsBytes(), throwsStateError);
    expect(resource, const DescriptiveResource('nothing'));
    expect(resource.hashCode, const DescriptiveResource('nothing').hashCode);
  });

  test('async-only resources decode through AbstractResource', () async {
    const resource = _AsyncOnly();
    expect(await resource.readAsString(), 'a=1');
    expect(() => resource.readAsStringSync(), throwsUnsupportedError);
  });

  group('FileSystemResource', () {
    test('reads files and metadata', () async {
      final file = write('dir/app.properties', 'x=1');
      final resource = FileSystemResource(file.path);
      expect(resource.exists(), isTrue);
      expect(resource.supportsSyncRead, isTrue);
      expect(resource.filename, 'app.properties');
      expect(resource.readAsStringSync(), 'x=1');
      expect(await resource.readAsString(), 'x=1');
      expect(resource.contentLength(), 3);
      expect(resource.lastModified(), isA<DateTime>());
      expect(resource.description, startsWith('file ['));
      expect(resource.uri.scheme, 'file');
    });

    test('paths are normalized', () {
      expect(FileSystemResource('a/./b/../c').path, 'a/c');
      expect(FileSystemResource(r'a\b').path, 'a/b');
      expect(FileSystemResource('/x/../y').path, '/y');
      expect(FileSystemResource('../up').path, '../up');
      expect(FileSystemResource('./').path, '.');
      // `..` cannot climb above the root.
      expect(FileSystemResource('/../etc/x').path, '/etc/x');
      expect(FileSystemResource('/..').path, '/');
      expect(FileSystemResource(r'C:\..\cfg\a').path, 'C:/cfg/a');
      expect(FileSystemResource('C:/a/../../b').path, 'C:/b');
      expect(FileSystemResource('a/b'), FileSystemResource('a/./b'));
      expect(
        FileSystemResource('a').hashCode,
        FileSystemResource('a').hashCode,
      );
    });

    test('createRelative', () {
      expect(
        FileSystemResource('/a/b.txt').createRelative('c.txt').path,
        '/a/c.txt',
      );
      expect(FileSystemResource('b.txt').createRelative('c.txt').path, 'c.txt');
    });

    test('missing file', () {
      expect(FileSystemResource('${temp.path}/none').exists(), isFalse);
    });
  });

  group('DefaultResourceLoader', () {
    test('file prefixes and plain paths', () {
      final file = write('a.txt', 'A');
      final loader = DefaultResourceLoader();
      expect(loader.getResource('file:${file.path}').readAsStringSync(), 'A');
      expect(loader.getResource('file://${file.path}').exists(), isTrue);
      expect(loader.getResource(r'file:C:\windows\path').exists(), isFalse);
    });

    test('plain paths are classpath resources, like Spring', () {
      write('cp/app.properties', 'a=1');
      final remove = Resources.addDirectory('${temp.path}/cp');
      try {
        final loader = DefaultResourceLoader();
        for (final location in ['app.properties', '/app.properties']) {
          final resource = loader.getResource(location);
          expect(resource.readAsStringSync(), 'a=1', reason: location);
          expect(
            resource.description,
            loader.getResource('resources:app.properties').description,
          );
        }
        final resolver = PathMatchingResourcePatternResolver();
        expect([
          for (final r in resolver.getResources('*.properties')) r.filename,
        ], contains('app.properties'));
        expect(resolver.getResources('resources:/app.*'), hasLength(1));
      } finally {
        remove();
      }
    });

    test('unknown protocol does not exist', () {
      final resource = DefaultResourceLoader().getResource('ftp:x');
      expect(resource.exists(), isFalse);
      expect(resource.description, contains('unsupported protocol'));
    });

    test('protocol resolvers come first', () {
      final memory = InMemoryProtocolResolver('memory:', {
        'cfg/a.properties': 'a=1',
      });
      final loader = DefaultResourceLoader(protocolResolvers: [memory])
        ..addProtocolResolver(
          FunctionProtocolResolver(
            (location, _) => location == 'magic:'
                ? ByteArrayResource.fromString('magic')
                : null,
          ),
        );
      expect(loader.protocolResolvers, hasLength(2));
      expect(
        loader.getResource('memory:cfg/a.properties').readAsStringSync(),
        'a=1',
      );
      expect(loader.getResource('memory:/cfg/./a.properties').exists(), isTrue);
      expect(loader.getResource('memory:none').exists(), isFalse);
      final above = loader.getResource('memory:/../cfg/a.properties');
      expect(above.exists(), isFalse);
      expect(above.description, contains('memory:/../cfg/a.properties'));
      memory.put('late', 'x');
      expect(loader.getResource('memory:late').exists(), isTrue);
      expect(loader.getResource('magic:').readAsStringSync(), 'magic');
    });
  });

  group('PathMatchingResourcePatternResolver', () {
    test('expands file patterns', () {
      write('config/a.properties', 'a');
      write('config/sub/b.properties', 'b');
      write('config/sub/c.txt', 'c');
      final resolver = PathMatchingResourcePatternResolver();
      List<String> names(String pattern) => [
        for (final r in resolver.getResources(pattern)) r.filename!,
      ];
      expect(names('file:${temp.path}/config/**/*.properties'), [
        'a.properties',
        'b.properties',
      ]);
      expect(names('file:${temp.path}/config/*.properties'), ['a.properties']);
      expect(
        names('file:${temp.path}/config/sub/*'),
        ['c.txt', 'b.properties']..sort(),
      );
      expect(names('file:${temp.path}/missing/*.properties'), isEmpty);
    });

    test('relative patterns', () {
      write('rel/x.properties', 'x');
      final previous = Directory.current;
      Directory.current = temp;
      try {
        final resolver = PathMatchingResourcePatternResolver();
        expect(resolver.getResources('file:rel/*.properties'), hasLength(1));
        expect(resolver.getResources('file:*/x.properties'), hasLength(1));
      } finally {
        Directory.current = previous;
      }
    });

    test('plain locations and other protocols', () {
      final file = write('one.txt', '1');
      final resolver = PathMatchingResourcePatternResolver(
        resourceLoader: DefaultResourceLoader(
          protocolResolvers: [
            InMemoryProtocolResolver('mem:', {'a': '1'}),
          ],
        ),
      );
      expect(resolver.getResources('file:${file.path}'), hasLength(1));
      expect(resolver.getResources('file:${temp.path}/none.txt'), isEmpty);
      expect(resolver.getResources('mem:a'), hasLength(1));
      expect(resolver.getResources('mem:*'), isEmpty);
      expect(resolver.getResource('mem:a').exists(), isTrue);
    });
  });

  group('PropertiesParser', () {
    test('separators, comments, blank lines', () {
      expect(
        PropertiesParser.parse('''
# comment
! another
a=1
b : 2
c 3
d=
e
  f = spaced value  
g	tab
h = = x
'''),
        {
          'a': '1',
          'b': '2',
          'c': '3',
          'd': '',
          'e': '',
          'f': 'spaced value  ',
          'g': 'tab',
          'h': '= x',
        },
      );
    });

    test('continuations, escapes, unicode, escaped separators', () {
      expect(
        PropertiesParser.parse(
          'multi = one, \\\n'
          '        two, \\\n'
          '        three\n'
          'esc = tab\\there\\nnl\\rcr\\ff\\\\back\n'
          'uni = \\u0041\\u00e9\n'
          'key\\=with\\:sep\\ space = v\n'
          'plain\\q = other\n'
          'trailing = end\\\n',
        ),
        {
          'multi': 'one, two, three',
          'esc': 'tab\there\nnl\rcr\ff\\back',
          'uni': 'Aé',
          'key=with:sep space': 'v',
          'plainq': 'other',
          'trailing': 'end',
        },
      );
    });

    test('even backslashes do not continue, last key wins, CRLF', () {
      expect(PropertiesParser.parse('a = x\\\\\r\nb = 1\r\nb = 2\rc=3'), {
        'a': r'x\',
        'b': '2',
        'c': '3',
      });
    });

    test('malformed unicode escape', () {
      expect(() => PropertiesParser.parse(r'a = \u12'), throwsFormatException);
      expect(
        () => PropertiesParser.parse(r'a = \uZZZZ'),
        throwsFormatException,
      );
    });

    // Each expectation is what java.util.Properties.load (Java 21) reads
    // from the same text (checked with a Java run).
    test('whitespace is a space, a tab or a form feed only, as in Java', () {
      expect(
        PropertiesParser.parse('greeting=こんにちは\\\n　世界\n'),
        {'greeting': 'こんにちは　世界'},
      );
      expect(PropertiesParser.parse('k=a\\\n\u000bb\n'), {'k': 'a\u000bb'});
      expect(PropertiesParser.parse('　key=v\n'), {'　key': 'v'});
      expect(PropertiesParser.parse(' k =v\n'), {' k ': 'v'});
      expect(PropertiesParser.parse('a=1\n﻿b=2\n'), {
        'a': '1',
        '﻿b': '2',
      });
      // A byte order mark in the text is text too (Java keeps it; Dart's
      // UTF-8 decoder drops a leading one when a resource is read).
      expect(PropertiesParser.parse('﻿a=1\n'), {'﻿a': '1'});
      expect(
        PropertiesLoaderUtils.loadPropertiesSync(
          ByteArrayResource(
            Uint8List.fromList([0xef, 0xbb, 0xbf, ...utf8.encode('a=1\n')]),
          ),
        ),
        {'a': '1'},
      );
      // Leading blanks before a comment still make it one.
      expect(PropertiesParser.parse(' \t\f# c\n  ! d\na=1\n'), {'a': '1'});
    });

    test('a line holding only a backslash joins nothing, as in Java', () {
      expect(PropertiesParser.parse('\\\n#c\nb=2\n'), {'b': '2'});
      expect(PropertiesParser.parse('\\\n\nb=2\n'), {'b': '2'});
      expect(PropertiesParser.parse('a=1\n  \\\n  x=1\n'), {
        'a': '1',
        'x': '1',
      });
      // At the end of the text it is an empty key.
      expect(PropertiesParser.parse('a=1\n\\\n'), {'a': '1', '': ''});
      expect(PropertiesParser.parse('a=1\n\\'), {'a': '1', '': ''});
      // Continued into a comment or a blank line, a key keeps its value.
      expect(PropertiesParser.parse('a=x\\\n#c\n'), {'a': 'x#c'});
      expect(PropertiesParser.parse('a=x\\\n\nb=2\n'), {'a': 'x', 'b': '2'});
      expect(PropertiesParser.parse('a=x\\\r\n  y\r\n'), {'a': 'xy'});
      // As many such lines as there are, without recursion.
      expect(PropertiesParser.parse('${'\\\n' * 100000}b=2\n'), {'b': '2'});
    });

    test('loader utils', () async {
      final resource = ByteArrayResource.fromString('a=1');
      expect(PropertiesLoaderUtils.loadPropertiesSync(resource), {'a': '1'});
      expect(await PropertiesLoaderUtils.loadProperties(resource), {'a': '1'});
    });
  });

  group('ResourcePropertySource', () {
    test('sync, async and from content', () async {
      final resource = ByteArrayResource.fromString('a=1', description: 'res');
      final sync = ResourcePropertySource.fromResource(resource);
      expect(sync.name, 'res');
      expect(sync.getProperty('a'), '1');
      final named = await ResourcePropertySource.load(resource, name: 'n');
      expect(named.name, 'n');
      expect(named.getProperty('a'), '1');
      expect(
        ResourcePropertySource.fromContent(resource, 'b=2').getProperty('b'),
        '2',
      );
    });
  });

  test('FileSystemResource.openRead streams a byte range', () async {
    final dir = Directory.systemTemp.createTempSync('open_read_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/data.txt')..writeAsStringSync('0123456789');
    final resource = FileSystemResource(file.path);
    Future<String> read([int? start, int? end]) async => utf8.decode(
      await resource.openRead(start, end).expand((c) => c).toList(),
    );
    expect(await read(), '0123456789');
    expect(await read(2, 5), '234');
    expect(await read(7), '789');
  });
}
