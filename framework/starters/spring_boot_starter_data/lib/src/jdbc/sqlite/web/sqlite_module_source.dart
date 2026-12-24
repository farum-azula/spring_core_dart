import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/data_source_properties.dart';
import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_settings.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page.dart';

/// Where the WebAssembly module of SQLite is, as one data source names it
/// (`web.module`), and how it is read.
///
/// A path without a prefix is beside the page, resolved as the `src` of a
/// script is. Any other location is one of the application's
/// `ResourceLocations`, with their rules: `resources:` a file of the build,
/// an `https://` address with its `sha256`, as it is code from elsewhere. So
/// is a path that leads to another server (`//cdn.example/sqlite3.wasm`, or
/// any path in a page whose `<base href>` is there).
final class SqliteModuleSource {
  /// The source named by [settings]; `sqlite3.wasm` beside the page when
  /// they name none.
  factory SqliteModuleSource.of(ConnectionSettings settings) {
    String? value(String name) {
      final text = settings.properties[name]?.trim();
      return text == null || text.isEmpty ? null : text;
    }

    return SqliteModuleSource._(
      '${settings.propertyPrefix}sqlite.${SqliteSettings.webModule}',
      ResourceLocation(
        location:
            value(SqliteSettings.webModule) ??
            value(SqliteSettings.webModuleLocation) ??
            defaultLocation,
        sha256: value(SqliteSettings.webModuleSha256),
      ),
    );
  }

  const SqliteModuleSource._(this.property, this.location);

  /// The file's usual name, and place: beside the page.
  static const defaultLocation = 'sqlite3.wasm';

  static const _releases = 'https://github.com/simolus3/sqlite3.dart/releases';

  // The first bytes of every WebAssembly module: a zero, then `asm`.
  static const _magic = [0x00, 0x61, 0x73, 0x6d];

  static final _prefix = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]+:');

  /// The property that names it (`spring.datasource.sqlite.web.module`).
  final String property;

  /// The place it names.
  final ResourceLocation location;

  /// What two data sources with the same module have in common.
  String get key => '${location.location}#${location.sha256 ?? ''}';

  /// Reads the module and starts it through [binding].
  ///
  /// Throws a [DataSourceConfigurationException] saying which file is
  /// missing or wrong, where to get it and where to put it.
  Future<SqliteWebModule> load(
    SqliteWebBinding binding, {
    required WebPage page,
    required ResourceLoader loader,
    required ResourceLocations locations,
  }) async {
    final (reader, place, pinned) = _reader(page, loader, locations);
    final Uint8List bytes;
    try {
      bytes = await reader.readAsBytes(
        place,
        property: property,
        pinned: pinned,
      );
    } on ResourceLocationException catch (error) {
      throw _failure(place, error.problems.join('; '), error);
    } on Object catch (error) {
      throw _failure(place, 'it cannot be read: $error', error);
    }
    if (!_isWebAssembly(bytes)) {
      await reader.evict(place);
      throw _failure(
        place,
        _isPage(bytes)
            ? 'the server answered with a web page, as many do for a file '
                  'that is not there'
            : 'the file is no WebAssembly module (${bytes.length} bytes)',
      );
    }
    try {
      return await binding.load(bytes);
    } on Object catch (error) {
      await reader.evict(place);
      throw _failure(
        place,
        'the browser does not run it as the SQLite of package:sqlite3: '
            '$error',
        error,
        ' If the page has a Content-Security-Policy, its script-src needs '
            "'wasm-unsafe-eval'.",
      );
    }
  }

  // What reads the module, from where, and whether it must be pinned. The
  // file beside the page comes over the page's own connection, `http://` on
  // localhost, so the rule about insecure addresses says nothing of it.
  (ResourceLocations, ResourceLocation, bool) _reader(
    WebPage page,
    ResourceLoader loader,
    ResourceLocations locations,
  ) {
    final base = page.address;
    if (base == null || _prefix.hasMatch(location.location)) {
      return (locations, location, true);
    }
    final address = base.resolve(location.location);
    final place = ResourceLocation(
      location: '$address',
      sha256: location.sha256,
    );
    if (!_isOwn(address, page)) {
      return (locations, place, true);
    }
    return (
      ResourceLocations(
        loader,
        policy: RemoteAddressPolicy(
          allowInsecure: true,
          maxBytes: locations.policy.maxBytes,
        ),
      ),
      place,
      false,
    );
  }

  // Whether the server of the page has the file at [address].
  static bool _isOwn(Uri address, WebPage page) {
    final own = page.location;
    return own != null &&
        address.isScheme(own.scheme) &&
        address.host == own.host &&
        address.port == own.port;
  }

  DataSourceConfigurationException _failure(
    ResourceLocation place,
    String reason, [
    Object? cause,
    String more = '',
  ]) => DataSourceConfigurationException(
    'the SQLite module of the browser was not loaded from '
    '${SecretNames.maskedUrl(place.location)}: $reason',
    property: property,
    action:
        'A browser runs SQLite as a WebAssembly module, which the '
        'application serves itself. Download sqlite3.wasm from $_releases '
        '(the release "sqlite3-<version>" of the version of sqlite3 in '
        'pubspec.lock) and put it beside index.html: into the web/ folder of '
        'the application. $property names another place: a path beside the '
        'page, a resources: file, or an https:// address with its '
        'sha256.$more',
    cause: cause,
  );

  static bool _isWebAssembly(Uint8List bytes) {
    if (bytes.length < _magic.length) {
      return false;
    }
    for (final (index, byte) in _magic.indexed) {
      if (bytes[index] != byte) {
        return false;
      }
    }
    return true;
  }

  // Markup, after a byte order mark and white space.
  static bool _isPage(Uint8List bytes) =>
      bytes
          .skipWhile(
            (byte) => byte <= 0x20 || const {0xef, 0xbb, 0xbf}.contains(byte),
          )
          .firstOrNull ==
      0x3c;
}
