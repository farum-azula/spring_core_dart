// spring_boot_starter_supabase's part of the module build: where the
// methods of its generated interfaces go, the group its Edge Functions
// interfaces are imported into, and the texts of `@PostgrestQuery`.
import 'dart:convert';

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/core/metadata/spring_metadata_builder.dart';
import 'package:spring_core_dart_generator/src/data/data_model.dart';
import 'package:spring_core_dart_generator/src/data/data_scanner.dart';
import 'package:spring_core_dart_generator/src/data/part_tree_parser.dart';
import 'package:spring_core_dart_generator/src/restclient/http_service_model.dart';
import 'package:spring_core_dart_generator/src/supabase/pg_cron_schedules.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_store_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_update_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/supabase_migrations.dart';

// Matched by URL (the generator does not depend on the starter).
const _storage =
    'package:spring_boot_starter_supabase/src/storage/storage_bucket.dart';
const _realtime =
    'package:spring_boot_starter_supabase/src/realtime/realtime_channel.dart';
const _functions =
    'package:spring_boot_starter_supabase/src/functions/edge_functions.dart';
const _postgrestQuery = TypeChecker.fromUrl(
  'package:spring_boot_starter_supabase/src/data/postgrest_query.dart'
  '#PostgrestQuery',
);
const _postgrestUpdate = TypeChecker.fromUrl(
  'package:spring_boot_starter_supabase/src/data/postgrest_query.dart'
  '#PostgrestUpdate',
);
const _postgrestInsert = TypeChecker.fromUrl(
  'package:spring_boot_starter_supabase/src/data/postgrest_insert.dart'
  '#PostgrestInsert',
);

// The scheduling starter's annotation, read when the methods run on
// pg_cron (spring.supabase.scheduling.mode: pg-cron).
const _scheduled = TypeChecker.fromUrl(
  'package:spring_boot_starter_scheduling/src/scheduled.dart#Scheduled',
);

/// What the build of a module knows of the Supabase starter's
/// configuration.
final class SupabaseModuleModel {
  /// Whether `spring.supabase.scheduling.mode` is `pg-cron` in the
  /// configuration without a profile: the `@Scheduled` methods run on
  /// pg_cron's calls, and their literal schedules are checked.
  bool pgCron = false;
}

bool _isRepository(ClassElement element, ModuleModel module) =>
    DataScanner.isRepository(element);

/// The part of `spring_boot_starter_supabase` in the module build: the
/// operations of a `@StorageBucket`, a `@RealtimeChannel` and an
/// `@EdgeFunctions` interface go on the abstract methods of such an
/// interface, whose implementation the starter makes; on a class of the
/// application nothing would read them. An `@EdgeFunctions` interface is
/// imported into the group `EdgeFunctions.group`, the one the starter
/// points at the project; another group fails the build. The text of a
/// `@PostgrestQuery` is checked as the starter checks it when the
/// repository is created (a bracket left open, a `:name` that names no
/// parameter, a parameter left out, an argument where no value goes), so
/// the mistake fails the build; once the application is scanned, the data
/// part compiles its `:#{...}` expressions and checks the columns it names
/// against the migrations of the package's Supabase project
/// ([SupabaseMigrations]). With `spring.supabase.scheduling.mode: pg-cron`
/// (without a profile), a `@Scheduled` whose literal schedule pg_cron
/// cannot run fails the build, naming the method and the fix, every such
/// method in one report (one with `${...}` is checked at the start and by
/// the starter's `schedules` command); an application's build also checks
/// those of its dependencies, as their `spring_metadata.json` lists them,
/// the methods of the beans of the auto-configuration modules it keeps.
/// It writes nothing of its own.
final class SupabaseGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const SupabaseGeneration();

  @override
  String get package => 'spring_boot_starter_supabase';

  // What an app connects with: the anon key is public by design (row
  // level security guards the data).
  @override
  List<String> get publicDefines => const [
    'spring.supabase.url',
    'spring.supabase.anon-key',
  ];

  @override
  List<AnnotationPlacement> get placements => const [
    MethodPlacement(
      [
        TypeChecker.fromUrl('$_storage#Upload'),
        TypeChecker.fromUrl('$_storage#Download'),
        TypeChecker.fromUrl('$_storage#SignedUrl'),
        TypeChecker.fromUrl('$_storage#PublicUrl'),
        TypeChecker.fromUrl('$_storage#StorageObject'),
        TypeChecker.fromUrl('$_storage#DeleteObject'),
      ],
      does: 'the starter implements it on the bucket',
      methodOwner: AnnotatedOwner([
        TypeChecker.fromUrl('$_storage#StorageBucket'),
      ]),
      ownerNoun: '@StorageBucket interface',
      moveInto: "an abstract interface with @StorageBucket('...')",
    ),
    MethodPlacement(
      [
        TypeChecker.fromUrl('$_realtime#Broadcast'),
        TypeChecker.fromUrl('$_realtime#Presence'),
        TypeChecker.fromUrl('$_realtime#PostgresChanges'),
      ],
      does: 'the starter implements it on the channel',
      methodOwner: AnnotatedOwner([
        TypeChecker.fromUrl('$_realtime#RealtimeChannel'),
      ]),
      ownerNoun: '@RealtimeChannel interface',
      moveInto: "an abstract interface with @RealtimeChannel('...')",
    ),
    MethodPlacement(
      [_postgrestQuery, _postgrestUpdate, _postgrestInsert],
      does: 'the build writes the query',
      methodOwner: PredicateOwner(_isRepository, abstractToo: true),
      ownerNoun:
          'repository (an interface extending CrudRepository or '
          'DataRepository)',
      moveInto: "a repository interface on the store (@UseStore('supabase'))",
    ),
    MethodPlacement(
      [TypeChecker.fromUrl('$_functions#EdgeFunction')],
      does: 'the starter calls the function through it',
      methodOwner: AnnotatedOwner([
        TypeChecker.fromUrl('$_functions#EdgeFunctions'),
      ]),
      ownerNoun: '@EdgeFunctions interface',
      moveInto: 'an abstract interface with @EdgeFunctions()',
    ),
  ];
  // The language of `@PostgrestQuery` for the data part's check of the
  // texts, and the schemas of the package's Supabase project.
  @override
  Future<void> prepareModule(ModuleBuild build) async {
    final keys = BuildKeys(() => build.resources);
    String? mode;
    try {
      mode = keys.property('spring.supabase.scheduling.mode');
    } on Object {
      mode = null; // the main build reports a configuration that fails
    }
    build.module.packageModel(SupabaseModuleModel.new).pgCron =
        mode == 'pg-cron';
    final data = DataModuleModel.of(build.module);
    data.storeQuerySyntaxes['supabase'] = const PostgrestStoreQuerySyntax();
    data.schemaVariants.addAll(
      SupabaseMigrations.find(
        build.packageDirectories.directoryOf(build.buildStep.inputId.package),
      ),
    );
  }

  // The `@PostgrestQuery` methods of [element] (a repository interface):
  // their texts, against their parameters.
  @override
  void scanClass(ClassElement element, ModuleScan scan) {
    if (scan.module.packageModel(SupabaseModuleModel.new).pgCron) {
      _checkSchedules(element, scan);
    }
    for (final method in element.methods) {
      final annotation = _postgrestQuery.firstAnnotationOfExact(
        method,
        throwOnUnresolved: false,
      );
      final text = annotation == null
          ? null
          : ConstantReader(annotation).peek('value');
      // Beside @PostgrestInsert the pair is the method's one problem.
      if (text == null ||
          !text.isString ||
          _postgrestInsert.hasAnnotationOfExact(
            method,
            throwOnUnresolved: false,
          )) {
        continue;
      }
      final updateAnnotation = _postgrestUpdate.firstAnnotationOfExact(
        method,
        throwOnUnresolved: false,
      );
      final updateText = updateAnnotation == null
          ? null
          : ConstantReader(updateAnnotation).peek('value');
      final update = updateText != null && updateText.isString
          ? PostgrestUpdateSource.parse(updateText.stringValue)
          : null;
      // A Pageable is the window, a Sort refused by the data part, in its
      // own words: no argument of the texts, so not one they leave out.
      final parameters = [
        for (final parameter in method.formalParameters)
          if (!PartTreeParser.isSpecial(parameter.type)) ?parameter.name,
      ];
      final where = '${element.displayName}.${method.displayName}';
      final problems = [
        ...PostgrestQuerySource.parse(text.stringValue).problemsFor(
          '$where: @PostgrestQuery',
          parameters,
          usedElsewhere: update?.usedOf(parameters) ?? const {},
        ),
        ...?update?.problemsFor('$where: @PostgrestUpdate', parameters),
      ];
      if (problems.isNotEmpty) {
        scan.collectErrors(
          () => throw InvalidGenerationSource(
            problems.join('\n'),
            element: method,
            todo:
                'Write the query parameters of the REST API, with :name '
                'for each parameter of the method where its value goes.',
          ),
        );
      }
    }
  }

  // The literal schedules of the `@Scheduled` methods of [element],
  // against the table of pg_cron: what has `${...}` is left to the start.
  static void _checkSchedules(ClassElement element, ModuleScan scan) {
    for (final method in element.methods) {
      for (final annotation in _scheduled.annotationsOfExact(
        method,
        throwOnUnresolved: false,
      )) {
        String? text(String name) {
          final value = annotation.getField(name);
          return value == null || value.isNull ? null : value.toStringValue();
        }

        Duration? duration(String name) {
          final value = annotation.getField(name);
          if (value == null || value.isNull) {
            return null;
          }
          final micros =
              (value.getField('_duration') ?? value.getField('inMicroseconds'))
                  ?.toIntValue();
          return micros == null ? null : Duration(microseconds: micros);
        }

        final texts = [
          for (final name in const [
            'cron',
            'zone',
            'fixedRateString',
            'fixedDelayString',
            'initialDelayString',
            'scheduler',
          ])
            text(name),
        ];
        final cron = text('cron')?.trim();
        if (texts.any((value) => value != null && value.contains(r'${')) ||
            cron == '-' ||
            (text('scheduler')?.trim().isNotEmpty ?? false) ||
            _hasDurationText(annotation)) {
          continue;
        }
        final name = '${element.displayName}.${method.displayName}';
        final result = pgCronScheduleOf(
          name,
          cron: cron,
          zone: text('zone'),
          fixedRate: duration('fixedRate'),
          fixedDelay: duration('fixedDelay'),
          initialDelay: duration('initialDelay'),
        );
        if (result.problem case final problem?) {
          scan.collectErrors(
            () => throw InvalidGenerationSource(
              problem,
              element: method,
              todo:
                  'Write a schedule pg_cron runs, or set '
                  'spring.supabase.scheduling.mode: timers.',
            ),
          );
        }
      }
    }
  }

  // A duration given as text (`fixedRateString: '30s'`): the start reads
  // it with the application's conversion, so the build leaves it alone.
  static bool _hasDurationText(DartObject annotation) => const [
    'fixedRateString',
    'fixedDelayString',
    'initialDelayString',
  ].any((name) => annotation.getField(name)?.toStringValue() != null);

  // The interfaces of `@ImportHttpServices` (the HTTP service part) whose
  // annotation pins their group: imported into another one, they would
  // call that group's RestClient, not the project's. In pg-cron mode, an
  // application's build also checks the schedules of its dependencies.
  @override
  Future<void> checkModule(ModuleBuild build) async {
    final model = HttpServiceModuleModel.of(build.module);
    for (final MapEntry(key: element, value: group) in model.groupOf.entries) {
      for (final pinned in _pinnedGroups) {
        build.collectErrors(() => pinned.check(element, group));
      }
    }
    if (build.application &&
        build.module.packageModel(SupabaseModuleModel.new).pgCron) {
      await _checkDependencySchedules(build);
    }
  }

  // The literal schedules of the `@Scheduled` methods of the application's
  // dependencies, as their `spring_metadata.json` lists them (`scheduled`):
  // those of the beans of the auto-configuration modules the build keeps
  // (`beans[].modules`), so a library's method fails the build with the
  // application's own. An example's build checks its package's own
  // modules the same way, as it takes them. A dependency whose metadata
  // the build cannot read, and a switch it cannot decide (the main build
  // reports it), are left to the start and the starter's `schedules`
  // command.
  static Future<void> _checkDependencySchedules(ModuleBuild build) async {
    final keys = BuildKeys(() => build.resources);
    final kept = <String, Set<String>>{};
    try {
      for (final module in await SpringBuilder.autoConfigurationModules(
        build.buildStep,
        includeOwn: SpringBuilder.isExample(build.buildStep.inputId),
      )) {
        if (SpringBuilder.moduleInclusion(module, keys) !=
            BuildInclusion.never) {
          (kept[module.package] ??= {}).add(module.variable.name!);
        }
      }
    } on InvalidGenerationSource {
      return;
    }
    for (final MapEntry(key: package, value: modules) in kept.entries) {
      final metadata = await _metadataOf(build.buildStep, package);
      if (metadata case {'scheduled': final List<Object?> scheduled}) {
        final beanModules = <Object?, List<Object?>>{
          if (metadata['beans'] case final List<Object?> beans)
            for (final bean in beans)
              if (bean case {
                'name': final String name,
                'modules': final List<Object?> of,
              })
                name: of,
        };
        for (final entry in scheduled) {
          if (entry is! Map<String, Object?>) {
            continue;
          }
          final module = beanModules[entry['bean']]
              ?.whereType<String>()
              .where(modules.contains)
              .firstOrNull;
          if (module != null) {
            _checkListedSchedule(build, package, module, entry);
          }
        }
      }
    }
  }

  // The `spring_metadata.json` of [package], or `null` when the build
  // cannot read it as a JSON object.
  static Future<Map<String, Object?>?> _metadataOf(
    BuildStep buildStep,
    String package,
  ) async {
    final id = AssetId(package, SpringMetadataBuilder.outputPath);
    if (!await buildStep.canRead(id)) {
      return null;
    }
    try {
      return switch (jsonDecode(await buildStep.readAsString(id))) {
        final Map<String, Object?> json => json,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  // One `scheduled` entry of the metadata of [package], a bean of its
  // [module]: checked as [_checkSchedules] checks a method of the
  // application, what the start reads (`${...}`, a duration as text, a
  // scheduler of its own) left out, as is a duration this build does not
  // know the form of.
  static void _checkListedSchedule(
    ModuleBuild build,
    String package,
    String module,
    Map<String, Object?> entry,
  ) {
    String? text(String key) => switch (entry[key]) {
      final String value => value,
      _ => null,
    };
    final cron = text('cron')?.trim();
    if (const [
          'cron',
          'zone',
          'fixedRateString',
          'fixedDelayString',
          'initialDelayString',
          'scheduler',
        ].any((key) => text(key)?.contains(r'${') ?? false) ||
        cron == '-' ||
        (text('scheduler')?.trim().isNotEmpty ?? false) ||
        const [
          'fixedRateString',
          'fixedDelayString',
          'initialDelayString',
        ].any((key) => text(key) != null)) {
      return;
    }
    final durations = <String, Duration?>{};
    for (final key in const ['fixedRate', 'fixedDelay', 'initialDelay']) {
      final value = text(key);
      final duration = value == null ? null : _listedDuration(value);
      if (value != null && duration == null) {
        return;
      }
      durations[key] = duration;
    }
    final line = entry['line'];
    final place = [?text('source'), if (line is int) '$line'].join(':');
    final name = text('name') ?? text('id') ?? '$package.?';
    final result = pgCronScheduleOf(
      place.isEmpty ? name : '$name ($place)',
      cron: cron,
      zone: text('zone'),
      fixedRate: durations['fixedRate'],
      fixedDelay: durations['fixedDelay'],
      initialDelay: durations['initialDelay'],
    );
    if (result.problem case final problem?) {
      build.collectErrors(
        () => throw InvalidGenerationSource(
          "$problem. It comes from $package's module $module, which the "
          "build keeps: have $package's schedule changed, or leave $module "
          'out of the build by its switch.',
          todo:
              "Have $package's schedule changed, or leave $module out of "
              'the build by its switch.',
        ),
      );
    }
  }

  // A duration of the metadata, in the form the scheduling part writes it
  // (`30s`, `5m`, `1500ms`); `null` for another form.
  static Duration? _listedDuration(String text) {
    final match = RegExp(r'^(\d+)(us|ms|s|m|h|d)$').firstMatch(text);
    if (match == null) {
      return null;
    }
    final amount = int.parse(match[1]!);
    return switch (match[2]) {
      'us' => Duration(microseconds: amount),
      'ms' => Duration(milliseconds: amount),
      's' => Duration(seconds: amount),
      'm' => Duration(minutes: amount),
      'h' => Duration(hours: amount),
      _ => Duration(days: amount),
    };
  }
}

const _pinnedGroups = [
  _PinnedGroup(
    TypeChecker.fromUrl('$_functions#EdgeFunctions'),
    calls: "the project's Edge Functions",
  ),
];

// An interface annotation whose class names, in its static `group`, the
// one HTTP service group its interfaces may be imported into.
final class _PinnedGroup {
  const _PinnedGroup(this.annotation, {required this.calls});

  final TypeChecker annotation;

  // What the group's RestClient reaches, for the message.
  final String calls;

  void check(InterfaceElement element, String group) {
    final marked = annotation
        .firstAnnotationOfExact(element, throwOnUnresolved: false)
        ?.type
        ?.element;
    if (marked is! InterfaceElement) {
      return;
    }
    final pinned = marked
        .getField('group')
        ?.computeConstantValue()
        ?.toStringValue();
    if (pinned == null || pinned == group) {
      return;
    }
    final name = element.displayName;
    final annotationName = marked.displayName;
    throw InvalidGenerationSource(
      '$name has @$annotationName and is imported into the group "$group": '
      'an @$annotationName interface calls $calls through the group '
      '"$pinned", whose RestClient the starter configures, and the group '
      '"$group" would send its calls elsewhere. Import it with '
      '@ImportHttpServices(group: $annotationName.group, types: [$name]).',
      element: element,
    );
  }
}
