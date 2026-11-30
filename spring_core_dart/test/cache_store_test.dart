// What the caches build on: a CacheStore of bytes by path (in memory here),
// and the description of a class found by its name in the source, which
// reads a value kept on disk back as that class.
import 'dart:convert';

import 'package:spring_core_dart/beans.dart';
import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

final class _Book {
  _Book(this.name);

  final String name;
}

void main() {
  test('InMemoryCacheStore: bytes by path, folders by prefix', () async {
    final store = InMemoryCacheStore();
    await store.write('spring/caches/a/1.json', utf8.encode('one'));
    await store.write('spring/caches/a/2.json', utf8.encode('two'));
    await store.write('spring/resources/x/data', [1, 2, 3]);
    expect(utf8.decode((await store.read('spring/caches/a/1.json'))!), 'one');
    expect(await store.size('spring/resources/x/data'), 3);
    expect(
      await store.list('spring/caches'),
      ['spring/caches/a/1.json', 'spring/caches/a/2.json'],
    );
    await store.delete('spring/caches');
    expect(await store.list('spring/caches'), isEmpty);
    expect(await store.list(''), ['spring/resources/x/data']);
    expect(await store.read('nothing'), isNull);
  });

  test('a class found by its qualified name, here or in the parent', () {
    final parent = Introspector()
      ..register(
        const Introspection<_Book>(
          className: 'Book',
          library: 'package:shop/book.dart',
        ),
      );
    final child = Introspector(parent: parent);
    final book = child.byQualifiedName('package:shop/book.dart#Book')!;
    expect(book.type, _Book);
    expect(book.classType, isA<ClassType<_Book>>());
    expect(book.listOf([_Book('Dune')]), isA<List<_Book>>());
    expect(book.setOf([_Book('Solaris')]), isA<Set<_Book>>());
    expect(book.mapOf({'novel': _Book('Dune')}), isA<Map<String, _Book>>());
    expect(book.qualifiedName, 'package:shop/book.dart#Book');
    expect(child.byQualifiedName('Book'), isNull);
    expect(child.byQualifiedName('Magazine'), isNull);
  });
}
