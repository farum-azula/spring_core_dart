import 'package:spring_boot_starter_test/src/test_platform_none.dart'
    if (dart.library.js_interop) 'package:spring_boot_starter_test/src/test_platform_js.dart'
    as platform;

/// Prepares the platform the tests run on. `springBootTest`, the generated
/// `runSpringTests` and `ApplicationContextRunner` call it before they
/// start a context, so only a test that starts none calls it itself (in
/// `main` or `setUpAll`). A second call does nothing more.
///
/// What it does, on node only (`dart test -p node`): `package:test` runs a
/// test compiled with dart2js with a `self` made by
/// `Object.create(globalThis)`, and node's `crypto` getter refuses that
/// receiver, so `Random.secure()` (a UUID, a token, the random numbers of
/// a WebAssembly module) throws a `TypeError`. It makes `crypto` a plain
/// property of `globalThis`, which `self` reads. Nothing on the Dart VM,
/// in a browser, Deno or Workers, which have a real `self`.
///
/// ```dart
/// void main() {
///   setUpAll(prepareTestPlatform);
///
///   test('a token is random', () {
///     expect(newToken(), isNot(newToken()));
///   });
/// }
/// ```
void prepareTestPlatform() => platform.prepareTestPlatform();
