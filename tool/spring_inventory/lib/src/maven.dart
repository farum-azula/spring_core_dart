import 'dart:async';
import 'dart:io';

/// A Maven artifact: `group:artifact:version`.
final class Coordinates {
  const Coordinates(this.group, this.artifact, this.version);

  /// Reads `group:artifact:version`.
  factory Coordinates.parse(String text) {
    final parts = text.split(':');
    if (parts.length != 3 || parts.any((part) => part.isEmpty)) {
      throw FormatException('Not group:artifact:version', text);
    }
    return Coordinates(parts[0], parts[1], parts[2]);
  }

  final String group;
  final String artifact;
  final String version;

  /// `group:artifact`, what scope.yaml matches.
  String get key => '$group:$artifact';

  /// The file name of its jar.
  String get jarName => '$artifact-$version.jar';

  String _path(String extension) =>
      '${group.replaceAll('.', '/')}/$artifact/$version/'
      '$artifact-$version.$extension';

  Uri pomUri(Uri repository) => repository.resolve(_path('pom'));

  Uri jarUri(Uri repository) => repository.resolve(_path('jar'));

  @override
  bool operator ==(Object other) =>
      other is Coordinates &&
      other.group == group &&
      other.artifact == artifact &&
      other.version == version;

  @override
  int get hashCode => Object.hash(group, artifact, version);

  @override
  String toString() => '$group:$artifact:$version';
}

/// Maven Central.
final Uri mavenCentral = Uri.parse('https://repo1.maven.org/maven2/');

/// The artifacts a BOM manages, of [groups], with their versions: the
/// entries of its `dependencyManagement` (and its parents' properties),
/// `${...}` resolved; imported BOMs, other types than `jar` and
/// classifiers left out.
List<Coordinates> managedArtifacts(
  String pom, {
  required Coordinates bom,
  required Set<String> groups,
  Map<String, String> inheritedProperties = const {},
}) {
  final properties = {
    ...inheritedProperties,
    ..._properties(pom),
    'project.version': bom.version,
    'project.groupId': bom.group,
  };
  final management = RegExp(
    '<dependencyManagement>(.*?)</dependencyManagement>',
    dotAll: true,
  ).firstMatch(pom);
  if (management == null) {
    return const [];
  }
  final artifacts = <Coordinates>{};
  for (final match in RegExp(
    '<dependency>(.*?)</dependency>',
    dotAll: true,
  ).allMatches(management.group(1)!)) {
    final block = match.group(1)!;
    String? field(String name) => RegExp(
      '<$name>\\s*(.*?)\\s*</$name>',
      dotAll: true,
    ).firstMatch(block)?.group(1);
    final type = field('type') ?? 'jar';
    if (type != 'jar' ||
        field('classifier') != null ||
        field('scope') == 'import') {
      continue;
    }
    final group = _resolve(field('groupId') ?? '', properties);
    if (!groups.contains(group)) {
      continue;
    }
    artifacts.add(
      Coordinates(
        group,
        _resolve(field('artifactId') ?? '', properties),
        _resolve(field('version') ?? bom.version, properties),
      ),
    );
  }
  return artifacts.toList()..sort((a, b) => a.key.compareTo(b.key));
}

/// The parent of [pom], if it has one.
Coordinates? parentOf(String pom) {
  final parent = RegExp(
    '<parent>(.*?)</parent>',
    dotAll: true,
  ).firstMatch(pom)?.group(1);
  if (parent == null) {
    return null;
  }
  String? field(String name) =>
      RegExp('<$name>\\s*(.*?)\\s*</$name>').firstMatch(parent)?.group(1);
  final group = field('groupId');
  final artifact = field('artifactId');
  final version = field('version');
  if (group == null || artifact == null || version == null) {
    return null;
  }
  return Coordinates(group, artifact, version);
}

/// The `<properties>` of [pom] (those of its own, not its parents').
Map<String, String> pomProperties(String pom) => _properties(pom);

Map<String, String> _properties(String pom) {
  final block = RegExp(
    '<properties>(.*?)</properties>',
    dotAll: true,
  ).firstMatch(pom)?.group(1);
  if (block == null) {
    return const {};
  }
  return {
    for (final match in RegExp(
      r'<([\w.\-]+)>\s*([^<]*?)\s*</\1>',
    ).allMatches(block))
      match.group(1)!: match.group(2)!,
  };
}

String _resolve(String value, Map<String, String> properties) {
  var resolved = value;
  for (var round = 0; round < 10 && resolved.contains(r'${'); round++) {
    resolved = resolved.replaceAllMapped(
      RegExp(r'\$\{([^}]+)\}'),
      (match) => properties[match.group(1)!] ?? match.group(0)!,
    );
  }
  return resolved;
}

/// Downloads what Maven Central has, into a cache directory.
final class MavenDownloader {
  MavenDownloader(this.cache, {Uri? repository})
    : repository = repository ?? mavenCentral;

  final Directory cache;
  final Uri repository;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  /// The text of the pom of [coordinates] (cached).
  Future<String> pom(Coordinates coordinates) async {
    final file = File(
      '${cache.path}/poms/${coordinates.artifact}-${coordinates.version}.pom',
    );
    if (!file.existsSync()) {
      final bytes = await _get(coordinates.pomUri(repository));
      if (bytes == null) {
        throw StateError('No pom for $coordinates');
      }
      file
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
    return file.readAsStringSync();
  }

  /// The jar of [coordinates] (cached), or null when it has none (a pom
  /// or a BOM).
  Future<File?> jar(Coordinates coordinates) async {
    final file = File('${cache.path}/jars/${coordinates.jarName}');
    final none = File('${file.path}.none');
    if (file.existsSync()) {
      return file;
    }
    if (none.existsSync()) {
      return null;
    }
    final bytes = await _get(coordinates.jarUri(repository));
    file.parent.createSync(recursive: true);
    if (bytes == null) {
      none.writeAsStringSync('');
      return null;
    }
    file.writeAsBytesSync(bytes);
    return file;
  }

  /// The jars of [artifacts], [parallel] downloads at a time.
  Future<Map<Coordinates, File?>> jars(
    List<Coordinates> artifacts, {
    int parallel = 8,
  }) async {
    final result = <Coordinates, File?>{};
    for (var start = 0; start < artifacts.length; start += parallel) {
      final batch = artifacts.skip(start).take(parallel).toList();
      final files = await Future.wait(batch.map(jar));
      for (var i = 0; i < batch.length; i++) {
        result[batch[i]] = files[i];
      }
    }
    return result;
  }

  Future<List<int>?> _get(Uri uri) async {
    final request = await _client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode == HttpStatus.notFound) {
      await response.drain<void>();
      return null;
    }
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('${response.statusCode}', uri: uri);
    }
    final bytes = <int>[];
    await response.forEach(bytes.addAll);
    return bytes;
  }

  void close() => _client.close(force: true);
}
