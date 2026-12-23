import 'package:path/path.dart' as p;
import 'package:spring_core_dart/core.dart';

/// One property of the configuration: the file below `lib/resources/`, the
/// property name as written (YAML nesting already joined with dots) and its
/// value.
typedef ConfigProperty = ({String file, String name, String value});

/// Reads the properties of configuration files as text, whatever document
/// or profile they are for: what the files say, not what the start makes of
/// them.
abstract final class ConfigProperties {
  /// Every property of the `.properties`, `.yml` and `.yaml` files in
  /// [texts], file by file, by path. [onError] gets a file that does not
  /// parse, which is skipped.
  static List<ConfigProperty> read(
    Map<String, String> texts, {
    void Function(String file, FormatException error)? onError,
  }) => [
    for (final path in texts.keys.toList()..sort())
      ...of(path, texts[path]!, onError: onError),
  ];

  /// The properties of the file [path] with the text [text]; none for a
  /// file that is no configuration by its extension, or does not parse
  /// ([onError]).
  static List<ConfigProperty> of(
    String path,
    String text, {
    void Function(String file, FormatException error)? onError,
  }) {
    final List<EnumerablePropertySource<Object>> sources;
    try {
      sources = sourcesOf(path, text);
    } on FormatException catch (error) {
      onError?.call(path, error);
      return const [];
    }
    return [for (final source in sources) ...ofSource(path, source)];
  }

  /// The properties of [source], a document of the file [path].
  static List<ConfigProperty> ofSource(
    String path,
    EnumerablePropertySource<Object> source,
  ) => [
    for (final name in source.propertyNames)
      if (source.getProperty(name) case final value?)
        (file: path, name: name, value: '$value'),
  ];

  /// What the start loads from the file [path] with the text [text], a
  /// source for each of its documents: by the loader of its [format]
  /// (`yml`), the extension unless given, and none without a loader. Throws
  /// a [FormatException] for a text that does not parse.
  static List<EnumerablePropertySource<Object>> sourcesOf(
    String path,
    String text, {
    String? format,
  }) {
    final extension = format ?? p.url.extension(path).replaceFirst('.', '');
    return [
      for (final loader in _loaders)
        if (loader.fileExtensions.contains(extension))
          ...loader
              .load(path, text)
              .whereType<EnumerablePropertySource<Object>>(),
    ];
  }

  /// Whether a loader reads files with the extension [extension] (`yml`).
  static bool isFormat(String extension) =>
      _loaders.any((loader) => loader.fileExtensions.contains(extension));

  static const List<PropertySourceLoader> _loaders = [
    PropertiesPropertySourceLoader(),
    YamlPropertySourceLoader(),
  ];
}
