/// The tags every package has on pub.dev.
const requiredTags = {
  'platform:android',
  'platform:ios',
  'platform:linux',
  'platform:macos',
  'platform:web',
  'platform:windows',
  'is:wasm-ready',
};

/// What is wrong with the [tags] of [package], given the [excepted] ones (tag
/// → reason). [whyMissing] explains a missing tag: the imports that cost it.
List<String> problemsOf(
  String package, {
  required Set<String> tags,
  required Map<String, String> excepted,
  required String Function(String tag) whyMissing,
}) => [
  for (final tag in requiredTags)
    if (!tags.contains(tag) && !excepted.containsKey(tag))
      '$package has no $tag on pub.dev. ${whyMissing(tag)}\n'
          'Fix it, or name it with the reason in '
          'tool/pub_dev_tags/lib/exceptions.dart.',
  for (final MapEntry(key: tag, value: reason) in excepted.entries)
    if (!requiredTags.contains(tag))
      '$package: $tag of exceptions.dart is no tag of the check.'
    else if (tags.contains(tag))
      '$package has $tag: remove it from exceptions.dart.'
    else if (reason.trim().isEmpty)
      '$package: $tag of exceptions.dart has no reason.',
];

/// The packages of [excepted] that are not among the checked [packages].
List<String> unknownPackages(
  Iterable<String> excepted, {
  required Set<String> packages,
}) => [
  for (final package in excepted)
    if (!packages.contains(package))
      '$package of exceptions.dart is no package of the repository.',
];
