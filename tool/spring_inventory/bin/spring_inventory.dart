// The Spring parity inventory (roadmap/spring_parity.md): every artifact of
// the Spring versions the port follows (their BOMs on Maven Central), each
// decided in scope.yaml; the public types, members and configuration
// properties of those that are in, compared with the port's public API;
// the result written to roadmap/parity/.
//
//   dart run tool/spring_inventory/bin/spring_inventory.dart          # report
//   dart run tool/spring_inventory/bin/spring_inventory.dart --list   # artifacts only
//   dart run tool/spring_inventory/bin/spring_inventory.dart --project spring-boot
//       # one project: its counts printed, its page written to
//       # .dart_tool/spring_inventory/report/, roadmap/parity/ untouched
//
// Needs Java 21 or later on the PATH (java/Extractor.java reads the jars)
// and Maven Central; the jars are kept in .dart_tool/spring_inventory/.
import 'dart:io';

import 'package:spring_inventory/src/dart_api.dart';
import 'package:spring_inventory/src/inventory.dart';
import 'package:spring_inventory/src/java_api.dart';
import 'package:spring_inventory/src/maven.dart';
import 'package:spring_inventory/src/report.dart';
import 'package:spring_inventory/src/scope.dart';

import '../../package_dirs.dart';

Future<void> main(List<String> args) async {
  final root = _repositoryRoot();
  final tool = '$root/tool/spring_inventory';
  final scope = Scope.load(Directory(tool));
  final only = args.contains('--project')
      ? args[args.indexOf('--project') + 1]
      : null;
  if (only != null && !scope.projects.any((p) => p.id == only)) {
    stderr.writeln('No project $only in scope.yaml');
    exitCode = 64;
    return;
  }
  final cache = Directory('$root/.dart_tool/spring_inventory');
  final maven = MavenDownloader(cache);
  try {
    final artifacts = <Project, List<Coordinates>>{
      for (final project in scope.projects)
        if (only == null || project.id == only)
          project: await _artifactsOf(project, maven),
    };
    if (args.contains('--list')) {
      _list(artifacts, scope);
      return;
    }
    final compared = [
      for (final list in artifacts.values)
        for (final artifact in list)
          if (scope.artifact(artifact)?.inScope ?? false) artifact,
    ];
    stdout.writeln('Downloading ${compared.length} jars...');
    final jars = await maven.jars(compared);
    final api = Directory('${cache.path}/api')..createSync(recursive: true);
    final toExtract = [
      for (final MapEntry(key: artifact, value: jar) in jars.entries)
        if (jar != null && !_apiFile(api, artifact).existsSync()) jar,
    ];
    if (toExtract.isNotEmpty) {
      // The extractor runs on the ASM spring-core repackages: that of the
      // Spring Framework scope.yaml follows, whatever the project read.
      final framework = scope.projects
          .firstWhere(
            (project) => project.groups.contains('org.springframework'),
          )
          .bom!;
      final springCore = (await maven.jar(
        Coordinates('org.springframework', 'spring-core', framework.version),
      ))!;
      stdout.writeln('Reading ${toExtract.length} jars...');
      await runExtractor(
        extractor: File('$tool/java/Extractor.java'),
        springCore: springCore,
        out: api,
        jars: toExtract,
      );
    }
    stdout.writeln("Reading the port's API...");
    final dart = readDartApi([
      for (final package in scope.dartPackages)
        Directory('$root/${packageDir(package, root: root)}'),
    ]);
    final propertyIndex = PropertyIndex(dart.propertyKeys);
    final results = <ProjectResult>[];
    for (final MapEntry(key: project, value: list) in artifacts.entries) {
      final artifactResults = <ArtifactResult>[];
      for (final artifact in list) {
        final result = ArtifactResult(
          artifact,
          scope.artifact(artifact),
          hasJar: jars[artifact] != null,
        );
        if (result.compared) {
          compareArtifact(
            result,
            types: readApi(_apiFile(api, artifact).readAsStringSync()),
            properties: _metadata(api, artifact),
            autoConfigurations: _autoConfigurations(api, artifact),
            scope: scope,
            dart: dart,
            propertyIndex: propertyIndex,
          );
        }
        artifactResults.add(result);
      }
      results.add(ProjectResult(project, artifactResults));
    }
    if (only == null) {
      _write(root, results, scope);
    } else {
      final page = File('${cache.path}/report/$only.md')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(projectPage(results.single));
      final counts = Counts(results.single.artifacts);
      stdout.writeln(
        'types: ${counts.found} found, ${counts.gaps} gaps, '
        '${counts.missing} untriaged, ${counts.typesOut} out; '
        'properties: ${counts.present} present, ${counts.renamed} renamed, '
        '${counts.propertyGaps} gaps, ${counts.propertiesMissing} untriaged; '
        'defaults differing unexplained: ${counts.defaultsDiffer}\n'
        'Wrote ${page.path}',
      );
    }
  } finally {
    maven.close();
  }
}

String _repositoryRoot() {
  var directory = File.fromUri(Platform.script).parent;
  while (!File('${directory.path}/tool/spring_inventory/scope.yaml')
      .existsSync()) {
    final parent = directory.parent;
    if (parent.path == directory.path) {
      throw StateError('Run it from the repository');
    }
    directory = parent;
  }
  return directory.path;
}

Future<List<Coordinates>> _artifactsOf(
  Project project,
  MavenDownloader maven,
) async {
  final bom = project.bom;
  final managed = <Coordinates>[];
  if (bom != null) {
    final pom = await maven.pom(bom);
    final inherited = <String, String>{};
    var parent = parentOf(pom);
    for (var depth = 0; parent != null && depth < 5; depth++) {
      final parentPom = await maven.pom(parent);
      // The nearer pom's properties win over its parents'.
      pomProperties(
        parentPom,
      ).forEach((key, value) => inherited.putIfAbsent(key, () => value));
      parent = parentOf(parentPom);
    }
    managed.addAll(
      managedArtifacts(
        pom,
        bom: bom,
        groups: project.groups,
        inheritedProperties: inherited,
      ),
    );
  }
  return {...managed, ...project.artifacts}.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
}

void _list(Map<Project, List<Coordinates>> artifacts, Scope scope) {
  for (final MapEntry(key: project, value: list) in artifacts.entries) {
    stdout.writeln('## ${project.title} (${list.length})');
    for (final artifact in list) {
      final decision = scope.artifact(artifact);
      final verdict = switch (decision) {
        null => 'UNDECIDED',
        Decision(inScope: true) => 'in',
        final Decision decision =>
          'out${decision.proposed ? ' (proposed)' : ''}: ${decision.reason}',
      };
      stdout.writeln('$artifact  $verdict');
    }
  }
}

File _apiFile(Directory api, Coordinates artifact) =>
    File('${api.path}/${artifact.artifact}-${artifact.version}.api.tsv');

List<JavaProperty> _metadata(Directory api, Coordinates artifact) {
  final file = File(
    '${api.path}/${artifact.artifact}-${artifact.version}.metadata.json',
  );
  return file.existsSync() ? readMetadata(file.readAsStringSync()) : const [];
}

List<String> _autoConfigurations(Directory api, Coordinates artifact) {
  final file = File(
    '${api.path}/${artifact.artifact}-${artifact.version}.autoconfigurations',
  );
  if (!file.existsSync()) {
    return const [];
  }
  return [
    for (final line in file.readAsLinesSync())
      if (line.trim().isNotEmpty && !line.trimLeft().startsWith('#'))
        line.trim(),
  ];
}

void _write(String root, List<ProjectResult> results, Scope scope) {
  final directory = Directory('$root/roadmap/parity')
    ..createSync(recursive: true);
  final now = DateTime.now();
  final date =
      '${now.year}-${'${now.month}'.padLeft(2, '0')}-'
      '${'${now.day}'.padLeft(2, '0')}';
  final pages = {
    'README.md': summary(results, scope: scope, date: date),
    for (final result in results)
      '${result.project.id}.md': projectPage(result),
  };
  for (final entity in directory.listSync()) {
    if (entity is File &&
        entity.path.endsWith('.md') &&
        !pages.containsKey(entity.uri.pathSegments.last)) {
      entity.deleteSync();
    }
  }
  for (final MapEntry(:key, :value) in pages.entries) {
    File('${directory.path}/$key').writeAsStringSync(value);
  }
  stdout.writeln('Wrote ${pages.length} pages to roadmap/parity/');
}
