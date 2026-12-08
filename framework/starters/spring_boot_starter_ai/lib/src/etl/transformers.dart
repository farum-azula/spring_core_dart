import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt_template.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';

/// Gives documents [contentFormatter]: how they are written for a model
/// and for embeddings.
///
/// When both a document's formatter and [contentFormatter] are
/// [DefaultContentFormatter]s, their excluded keys are joined and the
/// document's templates kept (its text template too, unless
/// [disableTemplateRewrite]).
///
/// ```dart
/// // The `source` metadata left out of the embeddings.
/// Future<List<Document>> withoutSource(List<Document> documents) =>
///     const ContentFormatTransformer(
///       DefaultContentFormatter(excludedEmbedMetadataKeys: ['source']),
///     ).transform(documents);
/// ```
///
/// Spring AI (Java): `ContentFormatTransformer`.
final class ContentFormatTransformer implements DocumentTransformer {
  /// The transformer of [contentFormatter].
  const ContentFormatTransformer(
    this.contentFormatter, {
    this.disableTemplateRewrite = false,
  });

  /// The formatter given.
  final ContentFormatter contentFormatter;

  /// Whether a joined formatter takes the default text template instead
  /// of the document's.
  final bool disableTemplateRewrite;

  @override
  Future<List<Document>> transform(List<Document> documents) async => [
    for (final document in documents)
      document.copyWith(contentFormatter: _formatterOf(document)),
  ];

  ContentFormatter _formatterOf(Document document) =>
      switch ((document.contentFormatter, contentFormatter)) {
        (
          final DefaultContentFormatter own,
          final DefaultContentFormatter given,
        ) =>
          DefaultContentFormatter(
            metadataTemplate: own.metadataTemplate,
            metadataSeparator: own.metadataSeparator,
            textTemplate: disableTemplateRewrite
                ? const DefaultContentFormatter().textTemplate
                : own.textTemplate,
            excludedEmbedMetadataKeys: [
              ...own.excludedEmbedMetadataKeys,
              ...given.excludedEmbedMetadataKeys,
            ],
            excludedInferenceMetadataKeys: [
              ...own.excludedInferenceMetadataKeys,
              ...given.excludedInferenceMetadataKeys,
            ],
          ),
        _ => contentFormatter,
      };
}

/// Adds the keywords of each document, which [chatModel] picks, as the
/// metadata [excerptKeywordsMetadataKey].
///
/// ```dart
/// Future<List<Document>> withKeywords(
///   ChatModel chatModel,
///   List<Document> documents,
/// ) => KeywordMetadataEnricher(chatModel, 5).transform(documents);
/// ```
///
/// Spring AI (Java): `KeywordMetadataEnricher` (`keywordCount`,
/// `keywordsTemplate`, `KEYWORDS_TEMPLATE`).
final class KeywordMetadataEnricher implements DocumentTransformer {
  /// The enricher asking for [keywordCount] keywords (1 or more).
  KeywordMetadataEnricher(this.chatModel, int keywordCount)
    : keywordsTemplate = PromptTemplate(
        keywordsTemplateText.replaceFirst('%s', '$keywordCount'),
      ) {
    if (keywordCount < 1) {
      throw ArgumentError.value(keywordCount, 'keywordCount', 'must be >= 1');
    }
  }

  /// The enricher asking by [keywordsTemplate], whose `{context_str}` is
  /// the document's text.
  const KeywordMetadataEnricher.withTemplate(
    this.chatModel,
    this.keywordsTemplate,
  );

  /// The placeholder of the document's text.
  static const contextStrPlaceholder = 'context_str';

  /// Spring AI's template; `%s` is the number of keywords.
  static const keywordsTemplateText =
      '{context_str}. Give %s unique keywords for this\n'
      'document. Format as comma separated. Keywords: ';

  /// The metadata key.
  static const excerptKeywordsMetadataKey = 'excerpt_keywords';

  /// The model asked.
  final ChatModel chatModel;

  /// The prompt.
  final PromptTemplate keywordsTemplate;

  @override
  Future<List<Document>> transform(List<Document> documents) async => [
    for (final document in documents)
      document.copyWith(
        metadata: {
          ...document.metadata,
          excerptKeywordsMetadataKey: ?(await chatModel.call(
            keywordsTemplate.create({contextStrPlaceholder: document.text}),
          )).result?.output.text,
        },
      ),
  ];
}

/// Which summaries [SummaryMetadataEnricher] adds to a document.
///
/// Spring AI (Java): `SummaryMetadataEnricher.SummaryType`.
enum SummaryType {
  /// The one before's, `prev_section_summary`.
  previous,

  /// Its own, `section_summary`.
  current,

  /// The next one's, `next_section_summary`.
  next,
}

/// Adds the summaries [chatModel] writes of each document (of its text
/// with the metadata of [metadataMode]) and, by [summaryTypes], of its
/// neighbours.
///
/// ```dart
/// Future<List<Document>> withSummaries(
///   ChatModel chatModel,
///   List<Document> chapters,
/// ) => SummaryMetadataEnricher(chatModel, [
///   SummaryType.previous,
///   SummaryType.current,
///   SummaryType.next,
/// ]).transform(chapters);
/// ```
///
/// Spring AI (Java): `SummaryMetadataEnricher` (`summaryTypes`, its own
/// only when empty; `summaryTemplate`; `MetadataMode.ALL`).
final class SummaryMetadataEnricher implements DocumentTransformer {
  /// The enricher of [summaryTypes].
  const SummaryMetadataEnricher(
    this.chatModel,
    this.summaryTypes, {
    this.summaryTemplate = defaultSummaryExtractTemplate,
    this.metadataMode = MetadataMode.all,
  });

  /// Spring AI's template: `{context_str}`.
  static const defaultSummaryExtractTemplate =
      'Here is the content of the section:\n'
      '{context_str}\n'
      '\n'
      'Summarize the key topics and entities of the section.\n'
      '\n'
      'Summary:';

  /// The metadata key of a document's own summary.
  static const sectionSummaryMetadataKey = 'section_summary';

  /// The metadata key of the one before's.
  static const prevSectionSummaryMetadataKey = 'prev_section_summary';

  /// The metadata key of the next one's.
  static const nextSectionSummaryMetadataKey = 'next_section_summary';

  /// The model asked.
  final ChatModel chatModel;

  /// Which summaries are added; its own when empty.
  final List<SummaryType> summaryTypes;

  /// The prompt.
  final String summaryTemplate;

  /// The metadata written with the text the model summarizes.
  final MetadataMode metadataMode;

  @override
  Future<List<Document>> transform(List<Document> documents) async {
    final template = PromptTemplate(summaryTemplate);
    final summaries = [
      for (final document in documents)
        (await chatModel.call(
              template.create({
                'context_str': document.formattedContent(metadataMode),
              }),
            )).result?.output.text ??
            '',
    ];
    final types = summaryTypes.isEmpty
        ? const [SummaryType.current]
        : summaryTypes;
    return [
      for (final (i, document) in documents.indexed)
        document.copyWith(
          metadata: {
            ...document.metadata,
            if (i > 0 && types.contains(SummaryType.previous))
              prevSectionSummaryMetadataKey: summaries[i - 1],
            if (i < documents.length - 1 && types.contains(SummaryType.next))
              nextSectionSummaryMetadataKey: summaries[i + 1],
            if (types.contains(SummaryType.current))
              sectionSummaryMetadataKey: summaries[i],
          },
        ),
    ];
  }
}
