import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/template_renderer.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/rag/rag.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/filter.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// [prompt] with the text of its last user message replaced by [text]
/// (its files kept).
Prompt _withUserText(Prompt prompt, String text) {
  final messages = [...prompt.messages];
  for (var i = messages.length - 1; i >= 0; i--) {
    if (messages[i] case final UserMessage user) {
      messages[i] = UserMessage(
        text,
        media: user.media,
        metadata: user.metadata,
      );
      break;
    }
  }
  return prompt.copyWith(messages: messages);
}

/// [response] whose model response carries [values] in its metadata.
ChatClientResponse _withMetadata(
  ChatClientResponse response,
  Map<String, Object?> values,
) {
  final chat = response.chatResponse;
  if (chat == null) {
    return response;
  }
  final metadata = chat.metadata;
  return response.copyWith(
    chatResponse: ChatResponse(
      chat.results,
      metadata: metadata.withValues(values),
    ),
  );
}

/// The simple retrieval: searches [vectorStore] with the user's text and
/// adds what it finds to the user message, by [promptTemplate].
///
/// The search's query is the text of the prompt's user message; the user
/// message is replaced by [promptTemplate] filled with that text
/// (`{query}`) and the documents' texts, one per line
/// (`{question_answer_context}`). One request's filter is the advisor
/// param [filterExpressionKey] (a [FilterExpression] or its text; blank
/// text, the [searchRequest]'s own); the documents found are in the
/// response's metadata and the context under [retrievedDocumentsKey].
///
/// ```dart
/// Future<String?> askLibrary(ChatClient chat, VectorStore books) => chat
///     .prompt('Which books of the library are about the sea?')
///     .advisors(
///       [QuestionAnswerAdvisor(books)],
///       params: {
///         QuestionAnswerAdvisor.filterExpressionKey: "genre == 'novel'",
///       },
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `QuestionAnswerAdvisor` (`searchRequest`,
/// `promptTemplate` with `{query}` and `{question_answer_context}`,
/// `FILTER_EXPRESSION`).
final class QuestionAnswerAdvisor implements CallAdvisor, StreamAdvisor {
  /// The advisor on [vectorStore].
  const QuestionAnswerAdvisor(
    this.vectorStore, {
    this.searchRequest = const SearchRequest(),
    this.promptTemplate = defaultPromptTemplate,
    this.order = 0,
  });

  /// The advisor param of one request's filter.
  static const filterExpressionKey = 'qa_filter_expression';

  /// Where the documents found are put: the context and the response's
  /// metadata.
  static const retrievedDocumentsKey = 'qa_retrieved_documents';

  /// Spring AI's template.
  static const defaultPromptTemplate = '''
{query}

Context information is below, surrounded by ---------------------

---------------------
{question_answer_context}
---------------------

Given the context and provided history information and not prior knowledge,
reply to the user comment. If the answer is not in the context, inform
the user that you can't answer the question.
''';

  /// The store searched.
  final VectorStore vectorStore;

  /// How many documents, how similar, which ones (its query is the user's).
  final SearchRequest searchRequest;

  /// The user message with its documents.
  final String promptTemplate;

  @override
  final int order;

  @override
  String get name => 'QuestionAnswerAdvisor';

  Future<(ChatClientRequest, List<Document>)> _before(
    ChatClientRequest request,
  ) async {
    final query = request.prompt.userMessage?.text ?? '';
    final filter = switch (request.context[filterExpressionKey]) {
      final FilterExpression f => f,
      final String text when text.trim().isNotEmpty =>
        const FilterExpressionTextParser().parse(text),
      _ => searchRequest.filterExpression,
    };
    final documents = await vectorStore.similaritySearch(
      searchRequest.copyWith(query: query, filterExpression: filter),
    );
    final text = const StTemplateRenderer().render(promptTemplate, {
      'query': query,
      'question_answer_context': [for (final d in documents) d.text].join('\n'),
    });
    return (
      request.copyWith(prompt: _withUserText(request.prompt, text)).withContext(
        {retrievedDocumentsKey: documents},
      ),
      documents,
    );
  }

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final (advised, documents) = await _before(request);
    return _withMetadata(await chain.nextCall(advised), {
      retrievedDocumentsKey: documents,
    });
  }

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) async* {
    final (advised, documents) = await _before(request);
    yield* chain
        .nextStream(advised)
        .map((r) => _withMetadata(r, {retrievedDocumentsKey: documents}));
  }
}

/// Retrieval in modules: the query transformed ([queryTransformers]),
/// expanded ([queryExpander]), each query's documents found
/// ([documentRetriever]), joined ([documentJoiner]), processed
/// ([documentPostProcessors]), and put into the user message
/// ([queryAugmenter]).
///
/// The post-processors and the augmenter get the original query (before
/// the transformers). The documents are in the response's metadata and
/// the context under [documentContextKey].
///
/// ```dart
/// Future<String?> askLibrary(ChatClient chat, VectorStore books) {
///   final rag = RetrievalAugmentationAdvisor(
///     queryTransformers: [RewriteQueryTransformer(chat)],
///     documentRetriever: VectorStoreDocumentRetriever(
///       books,
///       similarityThreshold: 0.5,
///     ),
///   );
///   return chat
///       .prompt('Which books of the library are about the sea?')
///       .advisors([rag])
///       .call()
///       .content();
/// }
/// ```
///
/// Spring AI (Java): `RetrievalAugmentationAdvisor`.
final class RetrievalAugmentationAdvisor implements CallAdvisor, StreamAdvisor {
  /// The advisor; only [documentRetriever] is required.
  const RetrievalAugmentationAdvisor({
    required this.documentRetriever,
    this.queryTransformers = const [],
    this.queryExpander,
    this.documentJoiner = const ConcatenationDocumentJoiner(),
    this.documentPostProcessors = const [],
    this.queryAugmenter = const ContextualQueryAugmenter(),
    this.order = 0,
  });

  /// Where the documents found are put.
  static const documentContextKey = 'rag_document_context';

  /// What changes the query first, in order.
  final List<QueryTransformer> queryTransformers;

  /// What makes several queries of it, or `null`.
  final QueryExpander? queryExpander;

  /// What finds each query's documents.
  final DocumentRetriever documentRetriever;

  /// What joins them.
  final DocumentJoiner documentJoiner;

  /// What changes them after, in order.
  final List<DocumentPostProcessor> documentPostProcessors;

  /// What puts them into the user message.
  final QueryAugmenter queryAugmenter;

  @override
  final int order;

  @override
  String get name => 'RetrievalAugmentationAdvisor';

  Future<(ChatClientRequest, List<Document>)> _before(
    ChatClientRequest request,
  ) async {
    final original = RagQuery(
      request.prompt.userMessage?.text ?? '',
      history: request.prompt.messages,
      context: request.context,
    );
    var query = original;
    for (final transformer in queryTransformers) {
      query = await transformer.transform(query);
    }
    final queries = await queryExpander?.expand(query) ?? [query];
    final found = await Future.wait([
      for (final q in queries) documentRetriever.retrieve(q),
    ]);
    var documents = documentJoiner.join({
      for (final (i, q) in queries.indexed) q: [found[i]],
    });
    for (final processor in documentPostProcessors) {
      documents = await processor.process(original, documents);
    }
    final augmented = queryAugmenter.augment(original, documents);
    return (
      request
          .copyWith(prompt: _withUserText(request.prompt, augmented.text))
          .withContext({documentContextKey: documents}),
      documents,
    );
  }

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final (advised, documents) = await _before(request);
    return _withMetadata(await chain.nextCall(advised), {
      documentContextKey: documents,
    });
  }

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) async* {
    final (advised, documents) = await _before(request);
    yield* chain
        .nextStream(advised)
        .map((r) => _withMetadata(r, {documentContextKey: documents}));
  }
}
