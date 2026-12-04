import 'dart:async';

import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/template_renderer.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/filter.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// A user's query on its way through retrieval: its [text], the
/// conversation ([history]: the prompt's messages, the query's own among
/// them, as Spring AI's) and the advisors' [context].
///
/// Spring AI (Java): `Query` (`text`, `history`, `context`); `RagQuery`
/// here, Spring Data's `@Query` annotation (the data starter's) having its
/// name.
final class RagQuery {
  /// The query of [text].
  RagQuery(
    this.text, {
    List<Message> history = const [],
    Map<String, Object?> context = const {},
  }) : history = List.unmodifiable(history),
       context = Map.unmodifiable(context);

  /// What is asked.
  final String text;

  /// The messages before it.
  final List<Message> history;

  /// The advisors' context.
  final Map<String, Object?> context;

  /// This query with another [text].
  RagQuery withText(String text) =>
      RagQuery(text, history: history, context: context);

  @override
  String toString() => 'RagQuery($text)';
}

/// Changes a query before the retrieval (rewrites, compresses, translates).
///
/// Spring AI (Java): `QueryTransformer`.
abstract interface class QueryTransformer {
  /// [query] changed.
  Future<RagQuery> transform(RagQuery query);
}

/// Makes several queries of one, to search more widely.
///
/// Spring AI (Java): `QueryExpander`.
abstract interface class QueryExpander {
  /// The queries of [query].
  Future<List<RagQuery>> expand(RagQuery query);
}

/// Finds the documents of a query: in a vector store, a search engine, a
/// database, an API.
///
/// Spring AI (Java): `DocumentRetriever`.
abstract interface class DocumentRetriever {
  /// The documents of [query].
  Future<List<Document>> retrieve(RagQuery query);
}

/// Joins the documents of several queries (and sources) into one list.
///
/// Spring AI (Java): `DocumentJoiner`.
abstract interface class DocumentJoiner {
  /// The documents of [documentsForQuery] as one list.
  List<Document> join(Map<RagQuery, List<List<Document>>> documentsForQuery);
}

/// Changes the documents found before the model sees them: ranks them
/// again, filters them, shortens them.
///
/// Spring AI (Java): `DocumentPostProcessor`.
abstract interface class DocumentPostProcessor {
  /// The [documents] of [query], changed.
  Future<List<Document>> process(RagQuery query, List<Document> documents);
}

/// Puts the documents found into the query the model gets.
///
/// Spring AI (Java): `QueryAugmenter`.
abstract interface class QueryAugmenter {
  /// [query] with [documents].
  RagQuery augment(RagQuery query, List<Document> documents);
}

/// Rewrites a query for a better search, by asking a model.
///
/// Spring AI (Java): `RewriteQueryTransformer`.
final class RewriteQueryTransformer implements QueryTransformer {
  /// The transformer asking [chatClient]; [target] is what is searched.
  const RewriteQueryTransformer(
    this.chatClient, {
    this.target = 'vector store',
    this.template = defaultTemplate,
  });

  /// Spring AI's template: `{target}` and `{query}`.
  static const defaultTemplate = '''
Given a user query, rewrite it to provide better results when querying a {target}.
Remove any irrelevant information, and ensure the query is concise and specific.

Original query:
{query}

Rewritten query:
''';

  /// The model's client.
  final ChatClient chatClient;

  /// What is searched.
  final String target;

  /// The prompt.
  final String template;

  @override
  Future<RagQuery> transform(RagQuery query) async => _withAnswer(
    query,
    await chatClient
        .prompt()
        .user(template, params: {'target': target, 'query': query.text})
        .call()
        .content(),
  );
}

// [query] with the model's [answer] as its text; an answer of no text
// leaves it unchanged (Spring AI: "Returning the input query unchanged").
RagQuery _withAnswer(RagQuery query, String? answer) =>
    answer == null || answer.trim().isEmpty ? query : query.withText(answer);

/// Makes one standalone query of a follow-up query and the conversation
/// before it, by asking a model.
///
/// Spring AI (Java): `CompressionQueryTransformer`.
final class CompressionQueryTransformer implements QueryTransformer {
  /// The transformer asking [chatClient].
  const CompressionQueryTransformer(
    this.chatClient, {
    this.template = defaultTemplate,
  });

  /// Spring AI's template: `{history}` and `{query}`.
  static const defaultTemplate = '''
Given the following conversation history and a follow-up query, your task is to synthesize
a concise, standalone query that incorporates the context from the history.
Ensure the standalone query is clear, specific, and maintains the user's intent.

Conversation history:
{history}

Follow-up query:
{query}

Standalone query:
''';

  /// The model's client.
  final ChatClient chatClient;

  /// The prompt.
  final String template;

  @override
  Future<RagQuery> transform(RagQuery query) async {
    final history = [
      for (final message in query.history)
        if (message is UserMessage || message is AssistantMessage)
          '${message.messageType.name.toUpperCase()}: ${message.text}',
    ].join('\n');
    return _withAnswer(
      query,
      await chatClient
          .prompt()
          .user(template, params: {'history': history, 'query': query.text})
          .call()
          .content(),
    );
  }
}

/// Translates a query into the language of the documents, by asking a
/// model.
///
/// Spring AI (Java): `TranslationQueryTransformer`.
final class TranslationQueryTransformer implements QueryTransformer {
  /// The transformer asking [chatClient] for [targetLanguage].
  const TranslationQueryTransformer(
    this.chatClient, {
    required this.targetLanguage,
    this.template = defaultTemplate,
  });

  /// Spring AI's template: `{targetLanguage}` and `{query}`.
  static const defaultTemplate = '''
Given a user query, translate it to {targetLanguage}.
If the query is already in {targetLanguage}, return it unchanged.
If you don't know the language of the query, return it unchanged.
Do not add explanations nor any other text.

Original query: {query}

Translated query:
''';

  /// The model's client.
  final ChatClient chatClient;

  /// The language of the documents, such as `english`.
  final String targetLanguage;

  /// The prompt.
  final String template;

  @override
  Future<RagQuery> transform(RagQuery query) async => _withAnswer(
    query,
    await chatClient
        .prompt()
        .user(
          template,
          params: {'targetLanguage': targetLanguage, 'query': query.text},
        )
        .call()
        .content(),
  );
}

/// Makes [numberOfQueries] variants of a query, by asking a model.
///
/// Spring AI (Java): `MultiQueryExpander`.
final class MultiQueryExpander implements QueryExpander {
  /// The expander asking [chatClient].
  const MultiQueryExpander(
    this.chatClient, {
    this.numberOfQueries = 3,
    this.includeOriginal = true,
    this.template = defaultTemplate,
  });

  /// Spring AI's template: `{number}` and `{query}`.
  static const defaultTemplate = '''
You are an expert at information retrieval and search optimization.
Your task is to generate {number} different versions of the given query.

Each variant must cover different perspectives or aspects of the topic,
while maintaining the core intent of the original query. The goal is to
expand the search space and improve the chances of finding relevant information.

Do not explain your choices or add any other text.
Provide the query variants separated by newlines.

Original query: {query}

RagQuery variants:
''';

  /// The model's client.
  final ChatClient chatClient;

  /// How many variants.
  final int numberOfQueries;

  /// Whether the query itself is one of the results (yes by default, as
  /// in Spring AI).
  final bool includeOriginal;

  /// The prompt.
  final String template;

  /// The variants are the answer's lines; an answer of another number of
  /// lines (blank ones counted) gives [query] alone, as Spring AI's.
  @override
  Future<List<RagQuery>> expand(RagQuery query) async {
    final text = await chatClient
        .prompt()
        .user(
          template,
          params: {'number': numberOfQueries, 'query': query.text},
        )
        .call()
        .content();
    if (text == null) {
      return [query];
    }
    final lines = text.split('\n');
    if (lines.length != numberOfQueries) {
      return [query];
    }
    return [
      if (includeOriginal) query,
      for (final line in lines)
        if (line.trim().isNotEmpty) query.withText(line),
    ];
  }
}

/// The documents of a query from a vector store.
///
/// Spring AI (Java): `VectorStoreDocumentRetriever` (`topK`,
/// `similarityThreshold`, `filterExpression`, and the `FILTER_EXPRESSION`
/// context key for one request's filter).
final class VectorStoreDocumentRetriever implements DocumentRetriever {
  /// The retriever on [vectorStore].
  const VectorStoreDocumentRetriever(
    this.vectorStore, {
    this.topK = SearchRequest.defaultTopK,
    this.similarityThreshold = 0,
    this.filterExpression,
  });

  /// The context key of a filter for one request: a
  /// `FilterExpression` or its text (blank text: the retriever's own).
  static const filterExpressionKey = 'vector_store_filter_expression';

  /// The store.
  final VectorStore vectorStore;

  /// The most documents.
  final int topK;

  /// The lowest score kept.
  final double similarityThreshold;

  /// Gives the filter of each search (of the query searched for), or
  /// `null` for none; one request's [filterExpressionKey] comes first.
  final FutureOr<FilterExpression?> Function(RagQuery query)? filterExpression;

  @override
  Future<List<Document>> retrieve(RagQuery query) async {
    final own = switch (query.context[filterExpressionKey]) {
      final FilterExpression filter => filter,
      final String text when text.trim().isNotEmpty =>
        const FilterExpressionTextParser().parse(text),
      _ => null,
    };
    return await vectorStore.similaritySearch(
      SearchRequest(
        query: query.text,
        topK: topK,
        similarityThreshold: similarityThreshold,
        filterExpression: own ?? await filterExpression?.call(query),
      ),
    );
  }
}

/// Joins the documents of every query, each document once (by id, the
/// first found kept), the highest score first (no score counts as 0;
/// equal scores in the order found).
///
/// Spring AI (Java): `ConcatenationDocumentJoiner`.
final class ConcatenationDocumentJoiner implements DocumentJoiner {
  /// The joiner.
  const ConcatenationDocumentJoiner();

  @override
  List<Document> join(Map<RagQuery, List<List<Document>>> documentsForQuery) {
    final seen = <String>{};
    final documents = [
      for (final lists in documentsForQuery.values)
        for (final list in lists)
          for (final document in list)
            if (seen.add(document.id)) document,
    ];
    final order = [for (var i = 0; i < documents.length; i++) i]
      ..sort((a, b) {
        final byScore = (documents[b].score ?? 0).compareTo(
          documents[a].score ?? 0,
        );
        return byScore != 0 ? byScore : a.compareTo(b);
      });
    return [for (final i in order) documents[i]];
  }
}

/// Puts the documents into a new query (of no history nor context) as
/// its context, each document's text on a line of its own (or as
/// [documentFormatter] writes them); with none, tells the model the query
/// is outside what it knows, unless [allowEmptyContext].
///
/// [template] must hold `{query}` and `{context}` (an [ArgumentError] when
/// it is used without).
///
/// Spring AI (Java): `ContextualQueryAugmenter` (`allowEmptyContext`
/// false by default).
final class ContextualQueryAugmenter implements QueryAugmenter {
  /// The augmenter.
  const ContextualQueryAugmenter({
    this.allowEmptyContext = false,
    this.template = defaultTemplate,
    this.emptyContextTemplate = defaultEmptyContextTemplate,
    this.documentFormatter = defaultDocumentFormatter,
  });

  /// Each document's text on a line of its own.
  static String defaultDocumentFormatter(List<Document> documents) => [
    for (final document in documents) document.text,
  ].join('\n');

  /// Spring AI's template: `{context}` and `{query}`.
  static const defaultTemplate = '''
Context information is below.

---------------------
{context}
---------------------

Given the context information and no prior knowledge, answer the query.

Follow these rules:

1. If the answer is not in the context, just say that you don't know.
2. Avoid statements like "Based on the context..." or "The provided information...".

RagQuery: {query}

Answer:
''';

  /// Spring AI's text for no documents.
  static const defaultEmptyContextTemplate = '''
The user query is outside your knowledge base.
Politely inform the user that you can't answer it.
''';

  /// Whether a query without documents goes to the model as it is.
  final bool allowEmptyContext;

  /// The query with its context.
  final String template;

  /// The query without documents.
  final String emptyContextTemplate;

  /// How the documents are written as the context.
  final String Function(List<Document> documents) documentFormatter;

  @override
  RagQuery augment(RagQuery query, List<Document> documents) {
    for (final placeholder in const ['query', 'context']) {
      if (!template.contains('{$placeholder}')) {
        throw ArgumentError.value(
          template,
          'template',
          'has no {$placeholder}',
        );
      }
    }
    if (documents.isEmpty) {
      return allowEmptyContext
          ? query
          : RagQuery(
              const StTemplateRenderer().render(emptyContextTemplate, {}),
            );
    }
    return RagQuery(
      const StTemplateRenderer().render(template, {
        'context': documentFormatter(documents),
        'query': query.text,
      }),
    );
  }
}
