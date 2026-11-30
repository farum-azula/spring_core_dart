// Spring AI's evaluators on a scripted judge: the prompt it gets, and the
// verdict of its yes or no.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void main() {
  final request = EvaluationRequest(
    'Dune is by Frank Herbert.',
    userText: 'Who wrote Dune?',
    dataList: [Document('Dune, a novel by Frank Herbert.'), Document(' ')],
  );

  test('relevancy: YES passes with the score 1', () async {
    final judge = MockChatModel()..respond(' Yes ');
    final verdict = await RelevancyEvaluator(
      ChatClient.builder(judge),
    ).evaluate(request);
    expect(verdict.pass, isTrue);
    expect(verdict.score, 1);
    final prompt = judge.lastPrompt.userMessage!.text;
    expect(prompt, contains('\tQuery:\n\tWho wrote Dune?\n'));
    expect(
      prompt,
      contains('\tContext:\n\tDune, a novel by Frank Herbert.\n'),
    );
    judge
      ..reset()
      ..respond('NO');
    expect(
      (await RelevancyEvaluator(ChatClient.builder(judge)).evaluate(request))
          .pass,
      isFalse,
    );
  });

  test('fact checking: the claim against the documents', () async {
    final judge = MockChatModel()..respond('yes');
    final verdict = await FactCheckingEvaluator(
      ChatClient.builder(judge),
    ).evaluate(request);
    expect(verdict.pass, isTrue);
    expect(verdict.score, 0);
    expect(
      judge.lastPrompt.userMessage!.text,
      endsWith('\tClaim:\n\tDune is by Frank Herbert.\n'),
    );
    await FactCheckingEvaluator.forBespokeMinicheck(
      ChatClient.builder(judge),
    ).evaluate(request);
    expect(judge.lastPrompt.userMessage!.text, startsWith('\tDocument:\n'));
  });
}
