import 'package:spring_boot_starter_ai/src/document/document.dart';

/// What of a document's metadata is written with its text.
///
/// Spring AI (Java): `MetadataMode`.
enum MetadataMode {
  /// Every metadata.
  all,

  /// The metadata embeddings are made of (all but the formatter's
  /// excluded embed keys).
  embed,

  /// The metadata a model reads (all but the formatter's excluded
  /// inference keys).
  inference,

  /// None: the text only.
  none,
}

/// Writes a document as one text: its metadata and its content.
///
/// Spring AI (Java): `ContentFormatter`.
abstract interface class ContentFormatter {
  /// [document] as text, with the metadata of [mode].
  String format(Document document, MetadataMode mode);
}

/// The metadata as `key: value` lines, then an empty line, then the text;
/// keys left out for embeddings or for a model by
/// [excludedEmbedMetadataKeys] and [excludedInferenceMetadataKeys].
///
/// ```dart
/// // A document of 'A desert planet.' with the metadata `title: Dune` and
/// // `source: books.md` gives 'title: Dune\n\nA desert planet.'.
/// String textToEmbed(Document document) => document.formattedContentWith(
///   const DefaultContentFormatter(excludedEmbedMetadataKeys: ['source']),
///   MetadataMode.embed,
/// );
/// ```
///
/// Spring AI (Java): `DefaultContentFormatter` (`{key}: {value}`, a new
/// line between, `{metadata_string}\n\n{content}`).
final class DefaultContentFormatter implements ContentFormatter {
  /// The formatter, with Spring AI's templates unless given.
  const DefaultContentFormatter({
    this.metadataTemplate = '{key}: {value}',
    this.metadataSeparator = '\n',
    this.textTemplate = '{metadata_string}\n\n{content}',
    this.excludedInferenceMetadataKeys = const [],
    this.excludedEmbedMetadataKeys = const [],
  });

  /// One metadata entry: `{key}` and `{value}`.
  final String metadataTemplate;

  /// Between the entries.
  final String metadataSeparator;

  /// The whole text: `{metadata_string}` and `{content}`.
  final String textTemplate;

  /// The keys a model does not read ([MetadataMode.inference]).
  final List<String> excludedInferenceMetadataKeys;

  /// The keys embeddings are not made of ([MetadataMode.embed]).
  final List<String> excludedEmbedMetadataKeys;

  static final _textPlaceholders = RegExp(r'\{metadata_string\}|\{content\}');

  @override
  String format(Document document, MetadataMode mode) {
    final excluded = switch (mode) {
      MetadataMode.all || MetadataMode.none => const <String>[],
      MetadataMode.inference => excludedInferenceMetadataKeys,
      MetadataMode.embed => excludedEmbedMetadataKeys,
    };
    final metadata = mode == MetadataMode.none
        ? ''
        : [
            for (final MapEntry(:key, :value) in document.metadata.entries)
              if (!excluded.contains(key) && value != null)
                metadataTemplate
                    .replaceAll('{key}', key)
                    .replaceAll('{value}', '$value'),
          ].join(metadataSeparator);
    return textTemplate.replaceAllMapped(
      _textPlaceholders,
      (match) => match[0] == '{content}' ? document.text : metadata,
    );
  }
}
