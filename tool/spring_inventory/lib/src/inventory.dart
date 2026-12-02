import 'package:spring_inventory/src/dart_api.dart';
import 'package:spring_inventory/src/java_api.dart';
import 'package:spring_inventory/src/maven.dart';
import 'package:spring_inventory/src/scope.dart';

/// What became of a Spring type in the port.
enum TypeStatus {
  /// A Dart type of its name (or of the name scope.yaml gives) exists.
  found,

  /// No Dart type of its name, and no rule says what it is.
  missing,

  /// Missing, and to be ported: a gap of scope.yaml, with its plan.
  gap,

  /// Deprecated in Spring: not to be ported (its replacement is).
  deprecated,

  /// An auto-configuration: compared by its beans and properties, not
  /// by its name.
  autoConfiguration,

  /// Left out by a rule of scope.yaml.
  out,
}

/// A Spring type and what became of it.
final class TypeResult {
  TypeResult(this.type, this.status, {this.decision, this.dartName});

  final JavaType type;
  final TypeStatus status;
  final Decision? decision;
  final String? dartName;

  /// The names of its members (overloads as one) the Dart type has none
  /// of, when it is found.
  final missingMembers = <String>[];

  /// Its members compared (overloads as one), when it is found.
  int comparedMembers = 0;
}

/// What became of a Spring property in the port.
enum PropertyStatus {
  /// The port has its key.
  present,

  /// The port has it under another key (scope.yaml's `renamed`).
  renamed,

  /// Neither, and no rule says what it is.
  missing,

  /// Missing, and to be ported: a gap of scope.yaml, with its plan.
  gap,

  /// Deprecated (or removed) in Spring.
  deprecated,

  /// Left out by a rule of scope.yaml.
  out,
}

final class PropertyResult {
  PropertyResult(
    this.property,
    this.status, {
    this.decision,
    this.ours,
    this.defaultDecision,
  });

  final JavaProperty property;
  final PropertyStatus status;
  final Decision? decision;

  /// The port's default, when the port has the property.
  final Object? ours;

  /// The rule saying its default differs on purpose, if any.
  final Decision? defaultDecision;

  /// Whether both have a default and they differ (after normalizing).
  bool get defaultDiffers =>
      (status == PropertyStatus.present || status == PropertyStatus.renamed) &&
      property.defaultValue != null &&
      ours != null &&
      normalizeDefault(property.defaultValue) != normalizeDefault(ours);

  /// A default that differs and no rule says why.
  bool get defaultDiffersUnexplained =>
      defaultDiffers && defaultDecision == null;
}

/// An artifact of a project and what became of its API.
final class ArtifactResult {
  ArtifactResult(this.coordinates, this.decision, {required this.hasJar});

  final Coordinates coordinates;
  final Decision? decision;
  final bool hasJar;
  final types = <TypeResult>[];
  final properties = <PropertyResult>[];
  final autoConfigurations = <String>[];

  bool get compared => decision != null && decision!.inScope && hasJar;
}

final class ProjectResult {
  ProjectResult(this.project, this.artifacts);

  final Project project;
  final List<ArtifactResult> artifacts;
}

/// Compares the API of one artifact (its [types] and [properties]) with
/// the port's.
void compareArtifact(
  ArtifactResult result, {
  required List<JavaType> types,
  required List<JavaProperty> properties,
  required List<String> autoConfigurations,
  required Scope scope,
  required DartApi dart,
  required PropertyIndex propertyIndex,
}) {
  result.autoConfigurations.addAll(autoConfigurations);
  final autoConfigured = autoConfigurations.toSet();
  for (final type in types) {
    result.types.add(
      _compareType(type, scope, dart, autoConfigured: autoConfigured),
    );
  }
  for (final property in properties) {
    result.properties.add(_compareProperty(property, scope, propertyIndex));
  }
}

PropertyResult _compareProperty(
  JavaProperty property,
  Scope scope,
  PropertyIndex index,
) {
  final rule = scope.propertyRule(property.name);
  if (rule != null && !rule.inScope) {
    return PropertyResult(property, PropertyStatus.out, decision: rule);
  }
  if (property.deprecated) {
    return PropertyResult(property, PropertyStatus.deprecated);
  }
  final defaultRule = scope.defaultRule(property.name);
  final (present, ours) = index.lookup(property);
  if (present) {
    return PropertyResult(
      property,
      PropertyStatus.present,
      ours: ours,
      defaultDecision: defaultRule,
    );
  }
  if (rule?.renamed case final renamed?) {
    final (found, theirs) = index.lookup(
      JavaProperty(
        name: property.name.replaceFirst(rule!.match, renamed),
        type: property.type,
        defaultValue: null,
        deprecated: false,
      ),
    );
    if (found) {
      return PropertyResult(
        property,
        PropertyStatus.renamed,
        decision: rule,
        ours: theirs,
        defaultDecision: defaultRule,
      );
    }
  }
  if (rule != null && rule.isGap) {
    return PropertyResult(property, PropertyStatus.gap, decision: rule);
  }
  return PropertyResult(property, PropertyStatus.missing);
}

TypeResult _compareType(
  JavaType type,
  Scope scope,
  DartApi dart, {
  required Set<String> autoConfigured,
}) {
  final rule = scope.typeRule(type);
  if (rule != null && !rule.inScope) {
    return TypeResult(type, TypeStatus.out, decision: rule);
  }
  if (type.deprecated) {
    return TypeResult(type, TypeStatus.deprecated);
  }
  if (autoConfigured.contains(type.name) ||
      type.binarySimpleName.endsWith('AutoConfiguration')) {
    return TypeResult(type, TypeStatus.autoConfiguration);
  }
  final dartName = dartNameOf(type, scope, dart);
  if (dartName == null) {
    return rule != null && rule.isGap
        ? TypeResult(type, TypeStatus.gap, decision: rule)
        : TypeResult(type, TypeStatus.missing);
  }
  final result = TypeResult(type, TypeStatus.found, dartName: dartName);
  final dartKeys = memberKeys(dart.membersOf(dartName));
  final names = <String>{};
  for (final member in type.members) {
    if (member.isConstructor ||
        member.deprecated ||
        ignoredMembers.contains(member.name) ||
        member.name.startsWith(r'$')) {
      continue;
    }
    names.add(member.name);
  }
  for (final name in names.toList()..sort()) {
    result.comparedMembers++;
    if (!javaMemberKeys(name).any(dartKeys.contains)) {
      result.missingMembers.add(name);
    }
  }
  return result;
}

/// Members of every Java object, of every enum, and of serialization.
const ignoredMembers = {
  'equals',
  'hashCode',
  'toString',
  'values',
  'valueOf',
  'clone',
  'finalize',
  'serialVersionUID',
};

/// Simple names too common to match a nested type by its own name alone
/// (`Outer$Builder` is not any Dart `Builder`).
const _commonNestedNames = {
  'Builder',
  'Config',
  'Configuration',
  'Context',
  'Default',
  'Entry',
  'Factory',
  'Format',
  'Handler',
  'Holder',
  'Info',
  'Kind',
  'Level',
  'Listener',
  'Mode',
  'Options',
  'Properties',
  'Provider',
  'Registration',
  'Request',
  'Response',
  'Result',
  'Settings',
  'Source',
  'Spec',
  'Status',
  'Strategy',
  'Type',
};

/// The Dart type that stands for [type]: the name scope.yaml gives, the
/// type whose documentation names it (`Spring (Java): \`Name\``), its own
/// simple name, or for a nested type `OuterInner`, or `Inner` when that is
/// not a common name.
String? dartNameOf(JavaType type, Scope scope, DartApi dart) {
  if (scope.dartNameOf(type.name) case final name?) {
    // `none`: the port has no counterpart, whatever its names say.
    return name != Scope.none && dart.hasType(name) ? name : null;
  }
  // A name with its package names that type only; one without, any type
  // of that name.
  if (dart.springNames['${type.packageName}.${type.displayName}']
      case final name?) {
    return name;
  }
  if (dart.springNames[type.displayName] case final name?) {
    return name;
  }
  final parts = type.binarySimpleName.split(r'$');
  final candidates = [
    if (parts.length == 1) parts.single,
    if (parts.length > 1) parts.join(),
    if (parts.length > 1 && !_commonNestedNames.contains(parts.last))
      parts.last,
  ];
  for (final candidate in candidates) {
    if (dart.hasType(candidate)) {
      return candidate;
    }
  }
  return null;
}

/// A name compared without case or underscores (`IF_REQUIRED` is
/// `ifRequired`).
String nameKey(String name) => name.replaceAll('_', '').toLowerCase();

/// The keys a Java member may have in Dart: its own, and for `getX`,
/// `isX`, `setX` and `hasX` also `x`.
Set<String> javaMemberKeys(String name) => {
  nameKey(name),
  for (final prefix in const ['get', 'is', 'set', 'has'])
    if (name.length > prefix.length &&
        name.startsWith(prefix) &&
        _isUpper(name[prefix.length]))
      nameKey(name.substring(prefix.length)),
};

/// The keys of Dart members: their own, and for `isX` also `x`.
Set<String> memberKeys(Set<String> members) => {
  for (final member in members) ...{
    nameKey(member),
    if (member.length > 2 && member.startsWith('is') && _isUpper(member[2]))
      nameKey(member.substring(2)),
  },
};

bool _isUpper(String char) =>
    char.toUpperCase() == char && char.toLowerCase() != char;

/// The port's property keys, for lookups by Spring's: list indexes and
/// placeholders (`[0]`, `<name>`, `*`) dropped.
final class PropertyIndex {
  PropertyIndex(Map<String, Object?> keys) {
    for (final MapEntry(:key, :value) in keys.entries) {
      final normalized = _normalize(key);
      _keys[normalized] = value;
      final open = RegExp(r'\.(<[^>]*>|\*)').firstMatch(key);
      if (open != null) {
        _maps.add(_normalize(key.substring(0, open.start)));
      }
    }
  }

  final _keys = <String, Object?>{};
  final _maps = <String>{};

  /// Whether the port has [property], and its default.
  (bool, Object?) lookup(JavaProperty property) {
    final name = _normalize(property.name);
    if (_keys.containsKey(name)) {
      return (true, _keys[name]);
    }
    if (_maps.contains(name)) {
      return (true, null);
    }
    if (property.isMap && _keys.keys.any((key) => key.startsWith('$name.'))) {
      return (true, null);
    }
    return (false, null);
  }

  static String _normalize(String key) =>
      key.replaceAll(RegExp(r'\[[^\]]*\]'), '').toLowerCase();
}

/// A default as text that compares across both sides: `PT30S` and `30s`
/// alike, `16MB` and `16777216` alike, no case, no spaces, a list as its
/// items joined by commas.
String normalizeDefault(Object? value) {
  final text = switch (value) {
    final List<Object?> list => list.join(','),
    _ => '$value',
  }.toLowerCase().replaceAll(' ', '');
  final iso = RegExp(r'^pt(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$').firstMatch(text);
  if (iso != null) {
    final seconds =
        int.parse(iso.group(1) ?? '0') * 3600 +
        int.parse(iso.group(2) ?? '0') * 60 +
        int.parse(iso.group(3) ?? '0');
    return _duration(seconds);
  }
  if (text == '0') {
    return _duration(0);
  }
  final size = RegExp(r'^(\d+)(b|kb|mb|gb)$').firstMatch(text);
  if (size != null) {
    final factor = switch (size.group(2)) {
      'kb' => 1024,
      'mb' => 1024 * 1024,
      'gb' => 1024 * 1024 * 1024,
      _ => 1,
    };
    return '${int.parse(size.group(1)!) * factor}';
  }
  final short = RegExp(r'^(\d+)(ms|s|m|h|d)$').firstMatch(text);
  if (short != null) {
    final amount = int.parse(short.group(1)!);
    return switch (short.group(2)) {
      'ms' when amount % 1000 == 0 => _duration(amount ~/ 1000),
      'ms' => '${amount}ms',
      's' => _duration(amount),
      'm' => _duration(amount * 60),
      'h' => _duration(amount * 3600),
      _ => _duration(amount * 86400),
    };
  }
  return text;
}

String _duration(int seconds) => '${seconds}s';
