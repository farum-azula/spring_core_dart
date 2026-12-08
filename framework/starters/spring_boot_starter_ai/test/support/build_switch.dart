import 'dart:convert';
import 'dart:io' show File;

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show HttpRequest;
import 'package:test/test.dart';

import 'package_files.dart';

/// The `@AutoConfigurationModule` annotation of [module], as the starter
/// writes it.
String buildSwitch(String module) {
  final source = File(inPackage('lib/spring_auto_configuration.dart'))
      .readAsStringSync();
  final declaration = RegExp(
    'final BeanModule\\s+$module\\b',
  ).firstMatch(source);
  expect(declaration, isNotNull, reason: module);
  final annotation = source.lastIndexOf(
    '@AutoConfigurationModule(',
    declaration!.start,
  );
  return source.substring(annotation, declaration.start);
}

/// Checks that [module] is in the build only when [selector] names
/// [value].
void expectBuildSwitch(String module, String selector, String value) => expect(
  buildSwitch(module),
  allOf(
    contains("'$selector'"),
    contains("'$value'"),
    contains('whenMissing: BuildInclusion.never'),
  ),
);

/// The JSON body of [request].
Map<String, Object?> jsonBody(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;
