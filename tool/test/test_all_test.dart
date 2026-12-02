// tool/test_all.dart runs the packages whose tests load a native library
// alone: every `dart` process of the workspace rewrites the root's
// native_assets.yaml with a temporary folder of its own. Run from the
// workspace root, as the other tests of tool/ are.
import 'package:test/test.dart';

import '../test_all.dart';

void main() {
  test('the packages that depend on sqlite3 run alone, no other', () {
    final alone = nativeAssetPackages(workspacePackages());
    expect(
      alone,
      containsAll(['spring_boot_starter_data', 'spring_boot_starter_ai']),
    );
    expect(alone, isNot(contains('spring_web_dart')));
    expect(alone, isNot(contains('example/server_guide')));
  });

  test('a run that failed on native_assets.yaml before any test is run '
      'again; a run with results is not', () {
    final race = [
      'Running build hooks...',
      "FileSystemException: Cannot copy file to '/repo/.dart_tool/",
      "native_assets.yaml', path = '/tmp/dart_native_assets_x/",
      "native_assets.yaml' (OS Error: Bad file descriptor, errno = 9)",
    ].join();
    expect(nativeAssetsRace(race), isTrue);
    expect(nativeAssetsRace('00:01 +3 -1: Some tests failed.\n$race'), isFalse);
    expect(nativeAssetsRace('00:01 +3: All tests passed!'), isFalse);
  });
}
