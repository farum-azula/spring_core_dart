import 'package:spring_inventory/src/inventory.dart';
import 'package:spring_inventory/src/scope.dart';

/// The counts of a set of artifacts.
final class Counts {
  Counts(Iterable<ArtifactResult> artifacts) {
    for (final artifact in artifacts) {
      final decision = artifact.decision;
      if (decision == null) {
        undecided++;
      } else if (!decision.inScope) {
        out++;
      } else {
        compared++;
      }
      for (final type in artifact.types) {
        switch (type.status) {
          case TypeStatus.found:
            found++;
            members += type.comparedMembers;
            missingMembers += type.missingMembers.length;
          case TypeStatus.missing:
            missing++;
          case TypeStatus.gap:
            gaps++;
          case TypeStatus.deprecated:
            deprecated++;
          case TypeStatus.autoConfiguration:
            autoConfigurations++;
          case TypeStatus.out:
            typesOut++;
        }
      }
      for (final property in artifact.properties) {
        switch (property.status) {
          case PropertyStatus.present:
            present++;
          case PropertyStatus.renamed:
            renamed++;
          case PropertyStatus.missing:
            propertiesMissing++;
          case PropertyStatus.gap:
            propertyGaps++;
          case PropertyStatus.deprecated || PropertyStatus.out:
            break;
        }
        if (property.defaultDiffersUnexplained) {
          defaultsDiffer++;
        }
      }
    }
  }

  int compared = 0;
  int out = 0;
  int undecided = 0;
  int found = 0;
  int missing = 0;
  int gaps = 0;
  int deprecated = 0;
  int autoConfigurations = 0;
  int typesOut = 0;
  int members = 0;
  int missingMembers = 0;
  int present = 0;
  int renamed = 0;
  int propertiesMissing = 0;
  int propertyGaps = 0;
  int defaultsDiffer = 0;

  int get typesInScope => found + missing + gaps;
  int get propertiesInScope =>
      present + renamed + propertiesMissing + propertyGaps;
}

String _percent(int part, int whole) =>
    whole == 0 ? '-' : '${(100 * part / whole).toStringAsFixed(1)} %';

String _status(Decision decision) =>
    decision.proposed ? 'proposed' : 'decided (${decision.decided})';

String _kind(Decision decision) => decision.category?.name ?? 'fact';

/// roadmap/parity/README.md: the counts of every project.
String summary(
  List<ProjectResult> projects, {
  required Scope scope,
  required String date,
}) {
  final out = StringBuffer()
    ..writeln('# Spring parity inventory')
    ..writeln()
    ..writeln(
      'Written by `dart run tool/spring_inventory/bin/spring_inventory.dart` '
      'on $date from the jars on Maven Central; not edited by hand. The '
      'decisions are in '
      '[tool/spring_inventory/scope.yaml](../../tool/spring_inventory/scope.yaml) '
      'and its `scope/` files, the procedure in '
      '[roadmap/spring_parity.md](../spring_parity.md) and '
      '[the tool](../../tool/spring_inventory/README.md).',
    )
    ..writeln()
    ..writeln(
      '"Found" means a Dart type of the same name exists (or of the name '
      'scope.yaml gives, or one whose documentation names the Spring type), '
      'and a member of the same name, getters and setters without `get`, '
      '`set` and `is`, case and underscores aside. It shows that nothing is '
      'skipped without a decision, not that it behaves like Spring: the '
      'differential tests show that, where they exist. "Gaps" are missing '
      'and to be ported, with their plan; "untriaged" are missing and no '
      'rule says what they are yet. Deprecated types, members and '
      'properties are not counted (the port takes their replacements), nor '
      'constructors (Dart has named parameters where Java has overloads), '
      'nor auto-configurations (compared by their beans and properties).',
    )
    ..writeln()
    ..writeln(
      '| Project | Version | Artifacts compared / out / undecided | '
      'Types found / in scope | Type gaps | Types untriaged | '
      'Members missing / compared | Properties present / in scope | '
      'Renamed | Property gaps | Properties untriaged | '
      'Defaults differing, unexplained |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (final project in projects) {
    final counts = Counts(project.artifacts);
    final version =
        project.project.bom?.version ??
        project.project.artifacts.map((a) => a.version).toSet().join(', ');
    final presentAll = counts.present + counts.renamed;
    out.writeln(
      '| [${project.project.title}](${project.project.id}.md) | $version | '
      '${counts.compared} / ${counts.out} / ${counts.undecided} | '
      '${counts.found} / ${counts.typesInScope} '
      '(${_percent(counts.found, counts.typesInScope)}) | ${counts.gaps} | '
      '${counts.missing} | ${counts.missingMembers} / ${counts.members} | '
      '$presentAll / ${counts.propertiesInScope} '
      '(${_percent(presentAll, counts.propertiesInScope)}) | '
      '${counts.renamed} | ${counts.propertyGaps} | '
      '${counts.propertiesMissing} | ${counts.defaultsDiffer} |',
    );
  }
  final undecided = [
    for (final project in projects)
      for (final artifact in project.artifacts)
        if (artifact.decision == null) artifact.coordinates,
  ];
  out
    ..writeln()
    ..writeln('## Waiting for the owner')
    ..writeln()
    ..writeln(
      'Artifacts without a decision: ${undecided.length}. Decisions to '
      'leave something out that are proposed, not decided: '
      '${scope.proposed.length}. Gaps (to be ported): '
      '${scope.gaps.length} rules. Each project page lists them.',
    );
  if (undecided.isNotEmpty) {
    out.writeln();
    for (final artifact in undecided) {
      out.writeln('- `${artifact.key}`');
    }
  }
  return out.toString();
}

/// roadmap/parity/PROJECT.md: every artifact, what is missing, what is
/// left out and why.
String projectPage(ProjectResult project) {
  final title = project.project.title;
  final out = StringBuffer()
    ..writeln('# $title')
    ..writeln()
    ..writeln(
      'Part of the [Spring parity inventory](README.md); written by the '
      'tool, not edited by hand.',
    );
  if (project.project.note case final note?) {
    out
      ..writeln()
      ..writeln(note);
  }
  out
    ..writeln()
    ..writeln('## Artifacts')
    ..writeln()
    ..writeln(
      '| Artifact | Decision | Types found / in scope | Gaps | Untriaged | '
      'Members missing / compared | Properties present / in scope |',
    )
    ..writeln('|---|---|---|---|---|---|---|');
  for (final artifact in project.artifacts) {
    final decision = artifact.decision;
    final counts = Counts([artifact]);
    final verdict = switch (decision) {
      null => '**undecided**',
      Decision(inScope: true) when !artifact.hasJar => 'in (no classes)',
      Decision(inScope: true) => 'in',
      final Decision decision =>
        'out (${_kind(decision)}), ${_status(decision)}: ${decision.reason}',
    };
    final cells = artifact.compared
        ? [
            '${counts.found} / ${counts.typesInScope}',
            '${counts.gaps}',
            '${counts.missing}',
            '${counts.missingMembers} / ${counts.members}',
            '${counts.present + counts.renamed} / ${counts.propertiesInScope}',
          ]
        : ['', '', '', '', ''];
    out.writeln(
      '| `${artifact.coordinates.artifact}` | $verdict | '
      '${cells.join(' | ')} |',
    );
  }
  for (final artifact in project.artifacts.where((a) => a.compared)) {
    _artifactSection(out, artifact);
  }
  return out.toString();
}

void _types(StringBuffer out, String title, Iterable<TypeResult> types) {
  final list = types.toList();
  if (list.isEmpty) {
    return;
  }
  out
    ..writeln()
    ..writeln('### $title (${list.length})')
    ..writeln();
  final byPackage = <String, List<String>>{};
  for (final type in list) {
    byPackage
        .putIfAbsent(type.type.packageName, () => [])
        .add(type.type.displayName);
  }
  for (final MapEntry(:key, :value) in byPackage.entries) {
    out.writeln('- `$key`: ${value.map((name) => '`$name`').join(', ')}');
  }
}

void _artifactSection(StringBuffer out, ArtifactResult artifact) {
  out
    ..writeln()
    ..writeln('## ${artifact.coordinates.artifact}');
  _types(
    out,
    'Untriaged missing types',
    artifact.types.where((type) => type.status == TypeStatus.missing),
  );
  final gaps = <Decision, List<TypeResult>>{};
  for (final type in artifact.types) {
    if (type.status == TypeStatus.gap) {
      gaps.putIfAbsent(type.decision!, () => []).add(type);
    }
  }
  for (final MapEntry(key: decision, value: types) in gaps.entries) {
    _types(
      out,
      'Gap `${decision.match}`, planned in ${decision.gap}'
      '${decision.reason == null ? '' : ': ${decision.reason}'}',
      types,
    );
  }
  final incomplete = artifact.types
      .where(
        (type) =>
            type.status == TypeStatus.found && type.missingMembers.isNotEmpty,
      )
      .toList();
  if (incomplete.isNotEmpty) {
    out
      ..writeln()
      ..writeln('### Found types with members missing (${incomplete.length})')
      ..writeln();
    for (final type in incomplete) {
      final dart = type.dartName == type.type.binarySimpleName
          ? ''
          : ' (Dart `${type.dartName}`)';
      out.writeln(
        '- `${type.type.name}`$dart, '
        '${type.missingMembers.length} of ${type.comparedMembers}: '
        '${type.missingMembers.map((name) => '`$name`').join(', ')}',
      );
    }
  }
  _properties(
    out,
    'Untriaged missing properties',
    artifact.properties.where((p) => p.status == PropertyStatus.missing),
  );
  _properties(
    out,
    'Property gaps',
    artifact.properties.where((p) => p.status == PropertyStatus.gap),
  );
  final renamed = artifact.properties
      .where((property) => property.status == PropertyStatus.renamed)
      .toList();
  if (renamed.isNotEmpty) {
    out
      ..writeln()
      ..writeln('### Properties the port names otherwise (${renamed.length})')
      ..writeln();
    for (final property in renamed) {
      final rule = property.decision!;
      out.writeln(
        '- `${property.property.name}`: `${rule.match}` is `${rule.renamed}` '
        '(${_status(rule)})${rule.reason == null ? '' : ': ${rule.reason}'}',
      );
    }
  }
  final differing = artifact.properties
      .where((property) => property.defaultDiffers)
      .toList();
  if (differing.isNotEmpty) {
    out
      ..writeln()
      ..writeln('### Defaults that differ (${differing.length})')
      ..writeln()
      ..writeln('| Property | Spring | Port | Why |')
      ..writeln('|---|---|---|---|');
    for (final property in differing) {
      final why = switch (property.defaultDecision) {
        null => '**unexplained**',
        final Decision rule => '${rule.reason} (${_status(rule)})',
      };
      out.writeln(
        '| `${property.property.name}` | `${property.property.defaultValue}` '
        '| `${property.ours}` | $why |',
      );
    }
  }
  if (artifact.autoConfigurations.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        '### Auto-configurations (${artifact.autoConfigurations.length}), '
        'compared by their beans and properties',
      )
      ..writeln()
      ..writeln(
        artifact.autoConfigurations
            .map((name) => '`${name.substring(name.lastIndexOf('.') + 1)}`')
            .join(', '),
      );
  }
  final left = <Decision, int>{};
  for (final type in artifact.types) {
    if (type.status == TypeStatus.out) {
      left[type.decision!] = (left[type.decision!] ?? 0) + 1;
    }
  }
  for (final property in artifact.properties) {
    if (property.status == PropertyStatus.out) {
      left[property.decision!] = (left[property.decision!] ?? 0) + 1;
    }
  }
  if (left.isNotEmpty) {
    out
      ..writeln()
      ..writeln('### Left out')
      ..writeln();
    final byKind = <String, List<MapEntry<Decision, int>>>{};
    for (final entry in left.entries) {
      byKind.putIfAbsent(_kind(entry.key), () => []).add(entry);
    }
    for (final MapEntry(key: kind, value: entries) in byKind.entries) {
      final total = entries.fold(0, (sum, entry) => sum + entry.value);
      out.writeln('- **$kind** ($total)');
      for (final MapEntry(key: decision, value: count) in entries) {
        out.writeln(
          '  - `${decision.match}` ($count, ${_status(decision)}): '
          '${decision.reason}',
        );
      }
    }
  }
}

void _properties(
  StringBuffer out,
  String title,
  Iterable<PropertyResult> properties,
) {
  final list = properties.toList();
  if (list.isEmpty) {
    return;
  }
  out
    ..writeln()
    ..writeln('### $title (${list.length})')
    ..writeln();
  for (final property in list) {
    final value = property.property.defaultValue;
    final plan = property.decision?.gap;
    out.writeln(
      '- `${property.property.name}` (${_shortType(property.property.type)}'
      '${value == null ? '' : ', default `$value`'})'
      '${plan == null ? '' : ', planned in $plan'}',
    );
  }
}

String _shortType(String type) => type
    .replaceAll(RegExp(r'java\.(lang|util|time|net|io)\.'), '')
    .replaceAll(RegExp(r'org\.springframework\.[\w.]*\.'), '');
