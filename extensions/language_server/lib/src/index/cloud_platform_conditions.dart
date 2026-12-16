import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';

/// The platforms the `@ConditionalOnCloudPlatform` annotations among
/// [annotations] ask for, as the names of the `CloudPlatform` constants
/// (`supabase`, `awsLambda`); empty without one.
Set<String> cloudPlatformsOf(List<Annotation> annotations) => {
  for (final annotation in annotations)
    if (annotationName(annotation) == 'ConditionalOnCloudPlatform')
      ?_constant(positionalArgument(annotation)),
};

/// The platforms the metadata's condition texts [conditions]
/// (`@ConditionalOnCloudPlatform(CloudPlatform.supabase)`) ask for; other
/// conditions are skipped.
Set<String> cloudPlatformsOfTexts(List<String> conditions) => {
  for (final text in conditions)
    if (_text.firstMatch(text.trim()) case final match?) match.group(1)!,
};

/// Whether beans whose `@ConditionalOnCloudPlatform` annotations ask for
/// [first] and [second] can never be in one context: together they name
/// more than one platform, and an application runs on one.
bool cloudPlatformsExclude(Set<String> first, Set<String> second) =>
    first.isNotEmpty && second.isNotEmpty && {...first, ...second}.length > 1;

// `CloudPlatform.supabase`, also after an import prefix.
String? _constant(Expression? argument) => switch (argument) {
  PrefixedIdentifier(:final prefix, :final identifier)
      when prefix.name == 'CloudPlatform' =>
    identifier.name,
  PropertyAccess(:final target?, :final propertyName)
      when target.toSource().endsWith('CloudPlatform') =>
    propertyName.name,
  _ => null,
};

final _text = RegExp(
  r'^@(?:\w+\.)?ConditionalOnCloudPlatform\(\s*(?:\w+\.)?CloudPlatform\.(\w+)'
  r'\s*,?\s*\)$',
);
