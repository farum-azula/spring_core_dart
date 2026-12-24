import 'package:pub_dev_tags/exceptions.dart';
import 'package:pub_dev_tags/tag_check.dart';
import 'package:test/test.dart';

void main() {
  List<String> problems(
    Set<String> tags, {
    Map<String, String> excepted = const {},
  }) => problemsOf(
    'shop',
    tags: tags,
    excepted: excepted,
    whyMissing: (tag) => 'shop.dart imports dart:io.',
  );

  final noWasm = requiredTags.difference({'is:wasm-ready'});

  test('a package with every tag passes', () {
    expect(problems(requiredTags), isEmpty);
  });

  test('a missing tag fails with what costs it', () {
    expect(problems(noWasm).single, contains('no is:wasm-ready'));
    expect(problems(noWasm).single, contains('shop.dart imports dart:io.'));
  });

  test('every missing platform is reported', () {
    expect(problems(const {}), hasLength(requiredTags.length));
  });

  test('a missing tag named with its reason passes', () {
    expect(problems(noWasm, excepted: {'is:wasm-ready': 'why'}), isEmpty);
  });

  test('an exception for one tag does not cover another', () {
    final tags = noWasm.difference({'platform:web'});
    expect(
      problems(tags, excepted: {'is:wasm-ready': 'why'}).single,
      contains('platform:web'),
    );
  });

  test('an exception without a reason fails', () {
    expect(
      problems(noWasm, excepted: {'is:wasm-ready': ' '}).single,
      contains('has no reason'),
    );
  });

  test('an exception the package does not need any more fails', () {
    expect(
      problems(requiredTags, excepted: {'is:wasm-ready': 'why'}).single,
      contains('remove it'),
    );
  });

  test('an exception for a tag that does not exist fails', () {
    expect(
      problems(requiredTags, excepted: {'platform:wasm': 'why'}).single,
      contains('no tag of the check'),
    );
  });

  test('an exception of a package that is gone fails', () {
    expect(unknownPackages(['shop', 'till'], packages: {'shop'}), [
      startsWith('till '),
    ]);
  });

  test('every exception of the repository has its reason', () {
    for (final reasons in exceptions.values) {
      expect(reasons.values, everyElement(isNotEmpty));
    }
  });
}
