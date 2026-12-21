// One way to read a file the configuration names: a feature reads its
// locations through spring_boot_dart's ResourceLocations, whose addresses
// go through the context's UrlFetcher (core's UrlAccess, or the RestClient
// starter's, with the HTTP service groups' headers). No package opens a
// connection of its own for that. This lists every place in a lib/ that
// makes an HTTP client or calls fetch, each with why it may: a new one
// fails here until it is reviewed and added with its reason.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _reviewed = {
  'framework/core/spring_core_dart/lib/src/core/io/url_access_io.dart':
      "core's UrlAccess on the Dart VM: the platform UrlFetcher",
  'framework/core/spring_core_dart/lib/src/core/io/url_access_js.dart':
      "core's UrlAccess on the JavaScript platforms: the platform UrlFetcher",
  'framework/core/spring_core_dart_generator/lib/src/core/builder/build_download.dart':
      'the build downloads page loaders and JSON Schemas with the groups '
      'headers; no application runs then',
  'framework/core/spring_web_dart/lib/src/client/fetch_transport.dart':
      'the HTTP stack: the fetch transport',
  'framework/core/spring_web_dart/lib/src/client/http_transport.dart':
      'the HTTP stack: platformHttpTransport',
  'framework/core/spring_web_dart/lib/src/client/io_transport.dart':
      'the HTTP stack: the dart:io transport',
  'framework/core/spring_web_dart/lib/src/client/platform_transport_io.dart':
      'the HTTP stack: the dart:io platform transport',
  'framework/core/spring_web_dart/lib/src/client/platform_transport_web.dart':
      'the HTTP stack: the browser platform transport',
  'framework/core/spring_web_dart/lib/src/client/rest/rest_client.dart':
      'the HTTP stack: a RestClient without a transport makes the platform '
      'one',
  'framework/core/spring_web_dart/lib/src/websocket/io_web_socket_transport.dart':
      'the WebSocket client of the HTTP stack',
  'framework/starters/spring_boot_starter_restclient/lib/src/rest_client_auto_configuration.dart':
      'the httpTransport bean and the UrlFetcher transport for '
      'spring.remote.allow-insecure',
  'framework/starters/spring_boot_starter_feign/lib/src/feign_auto_configuration.dart':
      "Feign's own transport bean, for its declared clients",
  'framework/starters/spring_boot_starter_flutter_security/lib/spring_auto_configuration.dart':
      "the transport of a web app logged in by its server (the server's "
      'cookies and CSRF token)',
  'framework/starters/spring_boot_starter_flutter_security/lib/src/web/server_credentials_http_transport.dart':
      'the same transport, per credentials mode',
  'framework/starters/spring_boot_starter_security/lib/src/config/http_security.dart':
      'the JWK Set and introspection calls of a resource server without a '
      'transport bean',
  'framework/starters/spring_boot_starter_supabase/lib/src/scheduling/command/pg_cron_schedules_command.dart':
      'a command-line tool run by the developer, not the application',
  'framework/starters/spring_boot_starter_test/lib/src/containers/docker_client.dart':
      "tests: the Docker engine's API",
  'framework/starters/spring_boot_starter_test/lib/src/containers/wait.dart':
      "tests: waiting for a container's port",
};

final _opens = RegExp(
  r'\bHttpClient\(|\bplatformHttpTransport\(|\bIoHttpTransport\(|'
  r"\bFetchHttpTransport\(|@JS\('fetch'\)",
);

void main() {
  final root = p.dirname(p.dirname(p.dirname(Platform.script.toFilePath())));
  final workspace = Directory('tool').existsSync() ? '.' : root;

  test('only reviewed places in a lib/ open HTTP connections', () {
    final found = <String>{};
    for (final group in ['framework/core', 'framework/starters']) {
      final directory = Directory(p.join(workspace, group));
      if (!directory.existsSync()) {
        continue;
      }
      for (final file
          in directory.listSync(recursive: true).whereType<File>()) {
        final path = p.posix.joinAll(
          p.split(p.relative(file.path, from: workspace)),
        );
        final parts = p.posix.split(path);
        if (!path.endsWith('.dart') ||
            parts.length < 4 ||
            parts[3] != 'lib' ||
            parts.contains('spring_gen') ||
            parts.contains('.dart_tool')) {
          continue;
        }
        final code = [
          for (final line in file.readAsLinesSync())
            if (!line.trimLeft().startsWith('//')) line,
        ].join('\n');
        if (_opens.hasMatch(code)) {
          found.add(path);
        }
      }
    }
    expect(
      found.difference(_reviewed.keys.toSet()),
      isEmpty,
      reason:
          'Read a location of the configuration through ResourceLocations '
          '(spring_boot_dart) and an API through a RestClient; a place that '
          'must open a connection itself is added to _reviewed with why.',
    );
    expect(
      _reviewed.keys.toSet().difference(found),
      isEmpty,
      reason: 'A reviewed place that no longer opens a connection is removed.',
    );
  });
}
