import 'dart:convert';
import 'dart:io';

/// A public type of a Spring jar, with its public and protected members.
final class JavaType {
  JavaType({
    required this.name,
    required this.kind,
    required this.flags,
    required this.superclass,
    required this.interfaces,
  });

  /// Its binary name with dots: `org.example.Outer$Inner`.
  final String name;

  /// `class`, `interface`, `annotation`, `enum` or `record`.
  final String kind;
  final Set<String> flags;
  final String superclass;
  final List<String> interfaces;
  final members = <JavaMember>[];

  bool get deprecated => flags.contains('deprecated');

  String get packageName {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(0, dot);
  }

  /// The name without the package: `Outer$Inner`.
  String get binarySimpleName => name.substring(name.lastIndexOf('.') + 1);

  /// The name as Java code writes it: `Outer.Inner`.
  String get displayName => binarySimpleName.replaceAll(r'$', '.');
}

/// A constructor (`<init>`), method or field of a [JavaType].
final class JavaMember {
  const JavaMember({
    required this.isField,
    required this.name,
    required this.descriptor,
    required this.flags,
  });

  final bool isField;
  final String name;
  final String descriptor;
  final Set<String> flags;

  bool get isConstructor => name == '<init>';
  bool get deprecated => flags.contains('deprecated');
  bool get isStatic => flags.contains('static');
}

/// The types of an `.api.tsv` file of the extractor (java/Extractor.java).
List<JavaType> readApi(String tsv) {
  final types = <String, JavaType>{};
  final members = <(String, JavaMember)>[];
  for (final line in const LineSplitter().convert(tsv)) {
    final fields = line.split('\t');
    switch (fields.first) {
      case 'C':
        types[fields[1]] = JavaType(
          name: fields[1],
          kind: fields[2],
          flags: _flags(fields[3]),
          superclass: fields.length > 4 ? fields[4] : '',
          interfaces: fields.length > 5 && fields[5].isNotEmpty
              ? fields[5].split(',')
              : const [],
        );
      case 'M' || 'F':
        members.add((
          fields[1],
          JavaMember(
            isField: fields.first == 'F',
            name: fields[2],
            descriptor: fields[3],
            flags: _flags(fields.length > 4 ? fields[4] : ''),
          ),
        ));
    }
  }
  for (final (type, member) in members) {
    types[type]?.members.add(member);
  }
  return types.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}

Set<String> _flags(String text) =>
    text.isEmpty ? const {} : text.split(',').toSet();

/// Runs java/Extractor.java over [jars] into [out], with the ASM that
/// [springCore] (a spring-core jar) repackages.
Future<void> runExtractor({
  required File extractor,
  required File springCore,
  required Directory out,
  required List<File> jars,
}) async {
  final result = await Process.run('java', [
    '-cp',
    springCore.path,
    extractor.path,
    out.path,
    for (final jar in jars) jar.path,
  ]);
  if (result.exitCode != 0) {
    throw ProcessException(
      'java',
      [extractor.path],
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }
}

/// A property of a jar's `spring-configuration-metadata.json`.
final class JavaProperty {
  const JavaProperty({
    required this.name,
    required this.type,
    required this.defaultValue,
    required this.deprecated,
  });

  final String name;
  final String type;
  final Object? defaultValue;

  /// Whether Spring deprecated it (or removed it: level `error`).
  final bool deprecated;

  /// Whether its keys go on below it (a map: `name.<key>`).
  bool get isMap => type.startsWith('java.util.Map');
}

/// The properties of a `spring-configuration-metadata.json`.
List<JavaProperty> readMetadata(String json) {
  final document = jsonDecode(json) as Map<String, Object?>;
  return [
    for (final property
        in (document['properties'] as List<Object?>? ?? const [])
            .cast<Map<String, Object?>>())
      JavaProperty(
        name: property['name']! as String,
        type: property['type'] as String? ?? '',
        defaultValue: property['defaultValue'],
        deprecated:
            property['deprecated'] == true || property['deprecation'] != null,
      ),
  ];
}
