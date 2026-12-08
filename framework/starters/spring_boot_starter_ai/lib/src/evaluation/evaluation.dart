import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/template_renderer.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';

/// What an evaluator judges: the user's question, the documents the
/// answer was based on, and the answer.
///
/// Spring AI (Java): `EvaluationRequest`.
final class EvaluationRequest {
  /// The request of [responseContent] to [userText] on [dataList].
  EvaluationRequest(
    this.responseContent, {
    this.userText = '',
    List<Document> dataList = const [],
  }) : dataList = List.unmodifiable(dataList);

  /// The question.
  final String userText;

  /// The documents the answer was based on.
  final List<Document> dataList;

  /// The answer.
  final String responseContent;
}

/// An evaluator's verdict.
///
/// Spring AI (Java): `EvaluationResponse`.
final class EvaluationResponse {
  /// The verdict.
  const EvaluationResponse({
    required this.pass,
    this.score = 0,
    this.feedback = '',
    this.metadata = const {},
  });

  /// Whether the answer passed.
  final bool pass;

  /// Its score, or 0.
  final double score;

  /// Why, or empty.
  final String feedback;

  /// The evaluator's values.
  final Map<String, Object?> metadata;
}

/// Judges an answer: for tests of a model, a prompt, a RAG pipeline.
///
/// Spring AI (Java): `Evaluator` (`evaluate`, `doGetSupportingData`).
abstract class Evaluator {
  /// An evaluator.
  const Evaluator();

  /// The verdict on [request].
  Future<EvaluationResponse> evaluate(EvaluationRequest request);

  /// The texts of [request]'s documents, one a line.
  String supportingData(EvaluationRequest request) => [
    for (final document in request.dataList)
      if (document.text.trim().isNotEmpty) document.text,
  ].join('\n');
}

/// Whether an answer is in line with the context it was given, as a
/// model judges it (`YES` passes, with the score 1).
///
/// In a test of a RAG pipeline:
///
/// ```dart
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// import 'package:test/test.dart';
///
/// Future<void> expectRelevant(
///   ChatClientBuilder judge,
///   String question,
///   String answer,
///   List<Document> documents,
/// ) async {
///   final verdict = await RelevancyEvaluator(judge).evaluate(
///     EvaluationRequest(answer, userText: question, dataList: documents),
///   );
///   expect(verdict.pass, isTrue);
/// }
/// ```
///
/// Spring AI (Java): `RelevancyEvaluator` (its prompt template).
final class RelevancyEvaluator extends Evaluator {
  /// The evaluator asking the model of [chatClientBuilder].
  const RelevancyEvaluator(
    this.chatClientBuilder, {
    this.promptTemplate = defaultPromptTemplate,
  });

  /// Spring AI's template: `{query}`, `{response}`, `{context}`.
  static const defaultPromptTemplate =
      '\tYour task is to evaluate if the response for the query\n'
      '\tis in line with the context information provided.\n'
      '\n'
      '\tYou have two options to answer. Either YES or NO.\n'
      '\n'
      '\tAnswer YES, if the response for the query\n'
      '\tis in line with context information otherwise NO.\n'
      '\n'
      '\tQuery:\n'
      '\t{query}\n'
      '\n'
      '\tResponse:\n'
      '\t{response}\n'
      '\n'
      '\tContext:\n'
      '\t{context}\n'
      '\n'
      '\tAnswer:\n';

  /// The client of the judging model.
  final ChatClientBuilder chatClientBuilder;

  /// The prompt.
  final String promptTemplate;

  @override
  Future<EvaluationResponse> evaluate(EvaluationRequest request) async {
    final verdict = await chatClientBuilder
        .build()
        .prompt(
          const StTemplateRenderer().render(promptTemplate, {
            'query': request.userText,
            'response': request.responseContent,
            'context': supportingData(request),
          }),
        )
        .call()
        .content();
    final yes = (verdict ?? '').trim().toLowerCase() == 'yes';
    return EvaluationResponse(pass: yes, score: yes ? 1 : 0);
  }
}

/// Whether the documents support an answer's claim, as a model judges it
/// (`yes` passes).
///
/// Spring AI (Java): `FactCheckingEvaluator` (its prompt,
/// `forBespokeMinicheck`).
final class FactCheckingEvaluator extends Evaluator {
  /// The evaluator asking the model of [chatClientBuilder].
  const FactCheckingEvaluator(
    this.chatClientBuilder, {
    this.evaluationPrompt = defaultEvaluationPrompt,
  });

  /// The evaluator for Bespoke's MiniCheck model, whose prompt is only
  /// the document and the claim.
  const FactCheckingEvaluator.forBespokeMinicheck(this.chatClientBuilder)
    : evaluationPrompt = bespokeEvaluationPrompt;

  /// Spring AI's prompt: `{document}`, `{claim}`.
  static const defaultEvaluationPrompt =
      '\tEvaluate whether or not the following claim is supported by '
      'the provided document.\n'
      '\tRespond with "yes" if the claim is supported, or "no" if it '
      'is not.\n'
      '\n'
      '\tDocument:\n'
      '\t{document}\n'
      '\n'
      '\tClaim:\n'
      '\t{claim}\n';

  /// Spring AI's prompt for MiniCheck.
  static const bespokeEvaluationPrompt =
      '\tDocument:\n'
      '\t{document}\n'
      '\n'
      '\tClaim:\n'
      '\t{claim}\n';

  /// The client of the judging model.
  final ChatClientBuilder chatClientBuilder;

  /// The prompt.
  final String evaluationPrompt;

  @override
  Future<EvaluationResponse> evaluate(EvaluationRequest request) async {
    final verdict = await chatClientBuilder
        .build()
        .prompt()
        .user(
          evaluationPrompt,
          params: {
            'document': supportingData(request),
            'claim': request.responseContent,
          },
        )
        .call()
        .content();
    return EvaluationResponse(
      pass: (verdict ?? '').trim().toLowerCase() == 'yes',
    );
  }
}
