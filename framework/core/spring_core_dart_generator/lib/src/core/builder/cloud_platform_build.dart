// The build switch of `@ConditionalOnCloudPlatform`: a bean conditional on
// another platform than the one the configuration gives every profile is
// no code in the build.
import 'package:build/build.dart' show log;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';

const TypeChecker _onCloudPlatform = TypeChecker.typeNamedLiterally(
  'ConditionalOnCloudPlatform',
  inPackage: 'spring_boot_dart',
);

/// Leaves out of [module] the beans of a `@ConditionalOnCloudPlatform`
/// (their own, or their configuration class's) of another platform than
/// the one [keys] are sure of ([BuildKeys.cloudPlatform]): on that
/// platform their condition never matches, so the build drops their code.
/// Without a sure platform nothing changes, and the condition is decided
/// when the application starts.
///
/// ```yaml
/// # application.yml, no profile sets another
/// spring.main.cloud-platform: supabase
/// ```
///
/// `@ConditionalOnCloudPlatform(CloudPlatform.kubernetes)` beans are then
/// not in the module.
void leaveOutOtherCloudPlatforms(ModuleModel module, BuildKeys keys) {
  if (!module.beans.any((bean) => _platforms(bean.conditions).isNotEmpty)) {
    return;
  }
  final platform = keys.cloudPlatform();
  if (platform == null) {
    return;
  }
  final left = <String>[];
  module.beans.removeWhere((bean) {
    final other = _platforms(
      bean.conditions,
    ).any((name) => name != platform.name);
    if (other) {
      left.add(bean.name);
    }
    return other;
  });
  if (left.isNotEmpty) {
    log.fine(
      'spring.main.cloud-platform is ${platform.propertyValue} for every '
      'profile: the beans of @ConditionalOnCloudPlatform of another '
      'platform are left out of the build (${left.join(', ')}).',
    );
  }
}

// The `CloudPlatform` constants of the `@ConditionalOnCloudPlatform`
// conditions among [conditions], those of a class's group too.
List<String> _platforms(List<ConditionModel> conditions) => [
  for (final condition in conditions)
    ...switch (condition) {
      AnnotationConditionModel(:final value)
          when value.type != null &&
              _onCloudPlatform.isExactlyType(value.type!) =>
        [?value.getField('platform')?.variable?.name],
      GroupConditionModel(:final conditions) => _platforms(conditions),
      _ => const <String>[],
    },
];
