// spring_boot_starter_scheduling's part of the module build: a `@Scheduled`
// method reads and writes none of its values as JSON; the methods are
// listed in spring_metadata.json.
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/metadata/metadata_locations.dart';

// Matched by URL (the generator does not depend on the starter).
const _scheduled = TypeChecker.fromUrl(
  'package:spring_boot_starter_scheduling/src/scheduled.dart#Scheduled',
);

/// The part of `spring_boot_starter_scheduling` in the module build: the
/// scheduler calls a `@Scheduled` method without reading or writing its
/// values, so the build describes none of its types for it (an annotation
/// of a `@BeanMethodAnnotation()` it did not know would have them
/// described entirely). It writes no code of its own; `spring_metadata.json`
/// lists the methods (`scheduled`): the id the runtime gives each task,
/// its attributes as written and where it is, for a tool that schedules
/// them elsewhere (the Supabase starter's `schedules` command).
final class SchedulingGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const SchedulingGeneration();

  @override
  String get package => 'spring_boot_starter_scheduling';

  @override
  List<AnnotationPlacement> get placements => const [
    MethodPlacement([_scheduled], does: 'the scheduler runs it'),
  ];

  @override
  AnnotatedMethodNeeds? methodNeeds(
    InterfaceType annotation,
    MethodElement method,
    ModuleScan scan,
  ) => _scheduled.isExactlyType(annotation)
      ? (
          result: IntrospectionNeed.none,
          parameters: [
            for (final _ in method.formalParameters) IntrospectionNeed.none,
          ],
        )
      : null;

  @override
  Future<Map<String, Object?>> metadata(MetadataBuild build) async {
    final entries = <Map<String, Object?>>[];
    for (final bean in build.module.beans) {
      // The class as the runtime names it: the declaring class of a
      // component, the returned type of a @Bean method.
      final owner = switch (bean.source.split('#')) {
        [_, final name] when name.isNotEmpty && !name.contains('.') => name,
        _ => bean.type.element.displayName,
      };
      for (final method in bean.annotatedMethods) {
        final scheduled = [
          for (final annotation in method.annotations)
            if (annotation.type case final type?
                when _scheduled.isExactlyType(type))
              annotation,
        ];
        final element = bean.type.lookUpMethod(
          method.name,
          bean.type.element.library,
        );
        for (final (index, annotation) in scheduled.indexed) {
          entries.add({
            'id': scheduled.length == 1
                ? '${bean.name}.${method.name}'
                : '${bean.name}.${method.name}#${index + 1}',
            'name': '$owner.${method.name}',
            'bean': bean.name,
            'method': method.name,
            for (final name in const ['cron', 'zone'])
              name: _text(annotation, name),
            for (final name in const [
              'fixedRate',
              'fixedDelay',
              'initialDelay',
            ]) ...{
              name: _duration(annotation, name),
              '${name}String': _text(annotation, '${name}String'),
            },
            'scheduler': _text(annotation, 'scheduler'),
            'source': bean.source.split('#').first,
            'line': element == null ? null : lineOf(element),
          });
        }
      }
    }
    if (entries.isEmpty) {
      return const {};
    }
    entries.sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
    return {'scheduled': entries};
  }

  static String? _text(DartObject annotation, String name) {
    final value = annotation.getField(name);
    return value == null || value.isNull ? null : value.toStringValue();
  }

  // A Duration constant in its largest exact unit: 30s, 5m, 1500ms.
  static String? _duration(DartObject annotation, String name) {
    final value = annotation.getField(name);
    if (value == null || value.isNull) {
      return null;
    }
    final micros =
        (value.getField('_duration') ??
                value.getField(
                  'inMicroseconds',
                ))
            ?.toIntValue();
    if (micros == null) {
      return null;
    }
    for (final (unit, size) in const [
      ('d', Duration.microsecondsPerDay),
      ('h', Duration.microsecondsPerHour),
      ('m', Duration.microsecondsPerMinute),
      ('s', Duration.microsecondsPerSecond),
      ('ms', Duration.microsecondsPerMillisecond),
    ]) {
      if (micros != 0 && micros % size == 0) {
        return '${micros ~/ size}$unit';
      }
    }
    return micros == 0 ? '0s' : '${micros}us';
  }
}
