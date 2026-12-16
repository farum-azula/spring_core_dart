import 'package:spring_core_dart/src/beans/bean_definition.dart';
import 'package:spring_core_dart/src/beans/exceptions.dart';
import 'package:spring_core_dart/src/context/condition.dart';
import 'package:spring_core_dart/src/core/env/cloud_platform.dart';
import 'package:spring_core_dart/src/core/env/property_resolver.dart';

/// The start of a context failed: beans registered in it work on other
/// cloud platforms than the one the application runs on
/// (`@RequiresCloudPlatform`, `BeanDefinition.requiredCloudPlatforms`).
///
/// The message names each bean, where it is declared, the platforms it
/// needs, the platform the application runs on (and whether
/// `spring.main.cloud-platform` forced it or it was detected), and the
/// conditions that brought the bean in: usually the property that chose
/// it. It is thrown before any bean is created.
///
/// ```dart
/// try {
///   context.refresh();
/// } on CloudPlatformRequirementException catch (e) {
///   log.error(e.message); // 'edgeEmbeddings' runs only on supabase, ...
/// }
/// ```
///
/// Spring (Java): no counterpart.
class CloudPlatformRequirementException extends BeansException {
  /// The failure of [beanNames] on [platform].
  const CloudPlatformRequirementException(
    super.message, {
    required this.beanNames,
    required this.platform,
  });

  /// The beans that cannot work here, in registration order.
  final List<String> beanNames;

  /// The platform the application runs on (`CloudPlatform.getActive`);
  /// `null` when none is forced or detected.
  final CloudPlatform? platform;
}

/// Throws a [CloudPlatformRequirementException] naming every one of
/// [definitions] whose `requiredCloudPlatforms` are all inactive in
/// [environment]. Asks for the platform only when a definition has a
/// requirement.
void checkCloudPlatformRequirements(
  Iterable<BeanDefinition<Object>> definitions,
  PropertyResolver environment,
) {
  final failing = [
    for (final definition in definitions)
      if (definition.requiredCloudPlatforms.isNotEmpty &&
          !definition.requiredCloudPlatforms.any(
            (platform) => platform.isActive(environment),
          ))
        definition,
  ];
  if (failing.isEmpty) {
    return;
  }
  final platform = CloudPlatform.getActive(environment);
  final where = _where(platform, environment);
  final beans = [for (final definition in failing) _bean(definition, where)];
  final subject = failing.length == 1
      ? 'A bean works on other cloud platforms than this one'
      : '${failing.length} beans work on other cloud platforms than this one';
  throw CloudPlatformRequirementException(
    '$subject:\n${beans.map((bean) => '- $bean').join('\n')}\n'
    'Change the configuration that selects '
    '${failing.length == 1 ? 'it' : 'them'} on this platform (or leave '
    '${failing.length == 1 ? 'it' : 'them'} out here with '
    '@ConditionalOnCloudPlatform), or run the application on a platform '
    '${failing.length == 1 ? 'it needs' : 'they need'}.',
    beanNames: [for (final definition in failing) definition.name],
    platform: platform,
  );
}

// "on cloudflare (spring.main.cloud-platform=cloudflare)".
String _where(CloudPlatform? platform, PropertyResolver environment) {
  final property = environment.getProperty(CloudPlatform.propertyName);
  const name = CloudPlatform.propertyName;
  return switch ((platform, property)) {
    (null, null) =>
      'on no cloud platform ($name is not set, and none was detected)',
    (null, final value?) =>
      "on no cloud platform ($name is '$value', "
          'which names none)',
    (CloudPlatform.none, _) => 'on no cloud platform ($name=none)',
    (final active?, null) =>
      'on ${active.propertyValue} (detected from the environment)',
    (final active?, final value?) =>
      'on ${active.propertyValue} ($name=$value)',
  };
}

String _bean(BeanDefinition<Object> definition, String where) {
  final needed = definition.requiredCloudPlatforms
      .map((platform) => platform.propertyValue)
      .join(' or ');
  final source = definition.source == null ? '' : ' (${definition.source})';
  final conditions = _described(definition.conditions);
  final by = conditions.isEmpty
      ? ''
      : '; it is in the context by ${conditions.join(', ')}';
  return "'${definition.name}'$source runs only on $needed "
      '(@RequiresCloudPlatform), and the application runs $where$by.';
}

// What each condition says of itself; a group by its conditions, one
// without a description of its own left out.
List<String> _described(List<Condition> conditions) => [
  for (final condition in conditions)
    if (condition is ConditionGroup)
      ..._described(condition.conditions)
    else if ('$condition' case final text when !text.startsWith('Instance of'))
      text,
];
