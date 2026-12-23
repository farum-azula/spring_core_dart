// The files of packages on disk as a build step sees them (PackageFiles):
// by their exact names, each folder listed once.
import 'dart:io';

import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

void main() {
  test('a file is found by its exact name', () {
    final files = PackageFiles(
      packagesOnDisk({
        'kit': {'assets/icons/Star.png': 'png'},
      }),
    );
    expect(files.has(AssetId('kit', 'assets/icons/Star.png')), isTrue);
    expect(files.has(AssetId('kit', 'assets/icons/star.png')), isFalse);
    expect(files.has(AssetId('kit', 'assets/Icons/Star.png')), isFalse);
    expect(files.has(AssetId('kit', 'assets/icons/none.png')), isFalse);
    expect(files.has(AssetId('other', 'assets/icons/Star.png')), isFalse);
  });

  test('a folder is listed once, by another step anew', () {
    final directories = packagesOnDisk({
      'kit': {'assets/icons/star.png': 'png'},
    });
    final folder = AssetId('kit', 'assets/icons');
    final files = PackageFiles(directories);
    expect(files.names(folder), {'star.png'});
    File.fromUri(
      directories.directoryOf('kit')!.resolve('assets/icons/moon.png'),
    ).writeAsStringSync('png');
    expect(files.names(folder), {'star.png'});
    expect(PackageFiles(directories).names(folder), {'moon.png', 'star.png'});
  });

  test('a folder that is not there has no files', () {
    final files = PackageFiles(
      packagesOnDisk({
        'kit': {'pubspec.yaml': ''},
      }),
    );
    expect(files.names(AssetId('kit', 'assets')), isEmpty);
    expect(files.names(AssetId('other', 'assets')), isEmpty);
  });
}
