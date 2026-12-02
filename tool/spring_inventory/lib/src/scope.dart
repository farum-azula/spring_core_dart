import 'dart:io';

import 'package:spring_inventory/src/java_api.dart';
import 'package:spring_inventory/src/maven.dart';
import 'package:yaml/yaml.dart';

/// A Spring project the port follows: the artifacts of its BOM (of its
/// groups), or the artifacts it lists.
final class Project {
  const Project({
    required this.id,
    required this.title,
    required this.bom,
    required this.groups,
    required this.artifacts,
    required this.note,
  });

  final String id;
  final String title;
  final Coordinates? bom;
  final Set<String> groups;
  final List<Coordinates> artifacts;
  final String? note;
}

/// Why something is left out.
enum Category {
  /// A mechanism of the Java platform or the JVM, with no Dart
  /// counterpart (bytecode, class loading, JNDI, servlets).
  jvm,

  /// Done by the generator at build time (scanning, proxies, metadata).
  generator,

  /// Spring's own plumbing (support and implementation classes) whose
  /// role the port fills in its own way, behind the same public API.
  internal,

  /// Done another way on purpose; the reason says how.
  differs,

  /// An integration with a technology the port has no client for.
  integration;

  static Category parse(String name) => Category.values.firstWhere(
    (category) => category.name == name,
    orElse: () => throw FormatException(
      'Unknown kind (${Category.values.map((c) => c.name).join(', ')})',
      name,
    ),
  );
}

/// A rule of scope.yaml: something compared with the port (`in`), left
/// out (`out`, with a [category]), or missing and to be ported (`gap`,
/// with where it is planned); whether the owner decided it (where it is
/// written), it is a fact, or it is proposed.
final class Decision {
  const Decision({
    required this.match,
    required this.inScope,
    required this.reason,
    required this.decided,
    this.category,
    this.gap,
    this.renamed,
  });

  final String match;

  /// Compared with the port (an `in` or a `gap`), not left out.
  final bool inScope;

  final String? reason;

  /// Where the owner's decision is written; null while it is proposed.
  final String? decided;

  /// Why it is left out, for an `out`.
  final Category? category;

  /// Where a missing part is planned (a roadmap file), for a `gap`.
  final String? gap;

  /// The port's key of a property it names otherwise.
  final String? renamed;

  bool get proposed => decided == null;
  bool get isGap => gap != null;
}

/// scope.yaml and the files of `scope/` (one per project): the projects,
/// the decisions on their artifacts, packages, types and properties, the
/// defaults that differ on purpose, the Dart names of Java types named
/// otherwise, the port's packages.
final class Scope {
  Scope._({
    required this.projects,
    required this.dartPackages,
    required this._artifacts,
    required this._packages,
    required this._types,
    required this._properties,
    required this._defaults,
    required this.names,
  });

  /// scope.yaml of [directory] and the `.yaml` files of its `scope/`.
  factory Scope.load(Directory directory) {
    final parts = Directory('${directory.path}/scope');
    return Scope.parse(
      File('${directory.path}/scope.yaml').readAsStringSync(),
      [
        if (parts.existsSync())
          for (final file
              in parts.listSync().whereType<File>().toList()
                ..sort((a, b) => a.path.compareTo(b.path)))
            if (file.path.endsWith('.yaml')) file.readAsStringSync(),
      ],
    );
  }

  /// [main] (the projects, the port's packages, the artifacts) and
  /// [parts] (more packages, types, properties, defaults and names).
  factory Scope.parse(String main, [List<String> parts = const []]) {
    final documents = [
      loadYaml(main) as YamlMap,
      for (final part in parts)
        if (loadYaml(part) case final YamlMap map) map,
    ];
    List<Decision> decisions(String key) => [
      for (final document in documents)
        for (final entry
            in (document[key] as YamlList? ?? YamlList()).cast<YamlMap>())
          _decision(entry),
    ];
    final yaml = documents.first;
    final projects = <Project>[
      for (final MapEntry(:key, :value)
          in (yaml['projects'] as YamlMap).entries)
        Project(
          id: key as String,
          title: (value as YamlMap)['title'] as String,
          bom: value['bom'] == null
              ? null
              : Coordinates.parse(value['bom'] as String),
          groups: {
            for (final group in value['groups'] as YamlList? ?? YamlList())
              group as String,
          },
          artifacts: [
            for (final artifact
                in value['artifacts'] as YamlList? ?? YamlList())
              Coordinates.parse(artifact as String),
          ],
          note: value['note'] as String?,
        ),
    ];
    return Scope._(
      projects: projects,
      dartPackages: [
        for (final package in yaml['dart_packages'] as YamlList)
          package as String,
      ],
      artifacts: decisions('artifacts'),
      packages: decisions('packages'),
      types: decisions('types'),
      properties: decisions('properties'),
      defaults: decisions('defaults'),
      names: {
        for (final document in documents)
          for (final MapEntry(:key, :value)
              in (document['names'] as YamlMap? ?? YamlMap()).entries)
            key as String: value as String,
      },
    );
  }

  static Decision _decision(YamlMap entry) {
    final match = entry['match'];
    if (match is! String) {
      throw FormatException('A rule without a match', '$entry');
    }
    final out = entry['out'] as String?;
    final kind = entry['kind'] as String?;
    if (out != null && kind == null && entry['fact'] != true) {
      throw FormatException('An out without a kind', match);
    }
    return Decision(
      match: match,
      inScope: out == null,
      reason: out ?? entry['note'] as String? ?? entry['reason'] as String?,
      decided:
          entry['decided'] as String? ??
          (entry['fact'] == true ? 'a fact' : null),
      category: kind == null ? null : Category.parse(kind),
      gap: entry['gap'] as String?,
      renamed: entry['renamed'] as String?,
    );
  }

  final List<Project> projects;
  final List<String> dartPackages;
  final List<Decision> _artifacts;
  final List<Decision> _packages;
  final List<Decision> _types;
  final List<Decision> _properties;
  final List<Decision> _defaults;

  /// The Dart name of a Java type (binary name) named otherwise; `*` in
  /// a pattern stands for the same text in the name
  /// (`io.example.Schema$*: Example*`); [none] for a type the port has no
  /// counterpart of, though a Dart type has its name.
  final Map<String, String> names;

  /// The name that says the port has no counterpart.
  static const none = 'none';

  /// The Dart name scope.yaml gives the Java type [binaryName], if any.
  String? dartNameOf(String binaryName) {
    if (names[binaryName] case final name?) {
      return name;
    }
    for (final MapEntry(key: pattern, value: name) in names.entries) {
      if (!pattern.contains('*')) {
        continue;
      }
      final match = RegExp(
        '^${pattern.split('*').map(RegExp.escape).join('(.*)')}\$',
      ).firstMatch(binaryName);
      if (match != null) {
        var index = 0;
        return name.replaceAllMapped('*', (_) => match.group(++index) ?? '');
      }
    }
    return null;
  }

  /// The decision on [artifact]: the first rule whose pattern matches its
  /// `group:artifact`; null when there is none (undecided).
  Decision? artifact(Coordinates artifact) {
    for (final decision in _artifacts) {
      if (glob(decision.match, artifact.key)) {
        return decision;
      }
    }
    return null;
  }

  /// The rule of [type]: the first type rule (a pattern of its binary
  /// name) that matches, else the rule of the longest package that holds
  /// it; null when none does.
  Decision? typeRule(JavaType type) {
    for (final decision in _types) {
      if (glob(decision.match, type.name)) {
        return decision;
      }
    }
    return _longest(_packages, type.packageName);
  }

  /// The rule of the property [name]: that of the longest key it is
  /// under (`*` in a rule's key matches one segment or more).
  Decision? propertyRule(String name) => _longest(_properties, name);

  /// The rule saying the default of the property [name] differs on
  /// purpose.
  Decision? defaultRule(String name) => _longest(_defaults, name);

  /// Every decision to leave something out that waits for the owner.
  List<Decision> get proposed => [
    for (final list in [_artifacts, _packages, _types, _properties, _defaults])
      ...list.where((decision) => decision.proposed && !decision.inScope),
  ];

  /// Every gap: missing and to be ported.
  List<Decision> get gaps => [
    for (final list in [_packages, _types, _properties])
      ...list.where(
        (decision) => decision.isGap,
      ),
  ];

  static Decision? _longest(List<Decision> rules, String name) {
    Decision? best;
    for (final decision in rules) {
      if (_within(name, decision.match) &&
          (best == null || decision.match.length > best.match.length)) {
        best = decision;
      }
    }
    return best;
  }

  static bool _within(String name, String prefix) {
    if (prefix.contains('*')) {
      return glob(prefix, name) || glob('$prefix.*', name);
    }
    return name == prefix || name.startsWith('$prefix.');
  }
}

/// Whether [pattern] (`*` for any characters) matches all of [text].
bool glob(String pattern, String text) => RegExp(
  '^${pattern.split('*').map(RegExp.escape).join('.*')}\$',
).hasMatch(text);
