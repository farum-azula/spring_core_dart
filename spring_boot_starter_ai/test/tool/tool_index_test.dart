// The tool indexes of 2.1 beside the regex one: the Lucene-scored index
// (its words, BM25, the name boosted, the threshold) and the decision
// index (a model's pick, or none); their modules and build switches.
import 'dart:math' as math;

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/build_switch.dart';

const _prefix = 'spring.ai.chat.client.tool-search-advisor';

const _tools = [
  ToolReference(toolName: 'weather', summary: 'Gets the weather forecast'),
  ToolReference(toolName: 'books', summary: 'Finds books about weather'),
  ToolReference(toolName: 'mail', summary: 'Sends an email'),
];

/// A decision model answering from [answer], keeping the prompts.
final class _Decisions extends DecisionModel {
  _Decisions(this.answer);

  final Map<String, DecisionAnswer> Function(DecisionPrompt prompt) answer;
  final List<DecisionPrompt> prompts = [];

  @override
  Future<DecisionResponse> call(DecisionPrompt prompt) async {
    prompts.add(prompt);
    return DecisionResponse.of(prompt, answer(prompt));
  }
}

List<String> _names(ToolSearchResponse response) => [
  for (final tool in response.toolReferences) tool.toolName,
];

void main() {
  group('LuceneToolIndex', () {
    test("the words, as Lucene's StandardAnalyzer cuts them", () {
      expect(
        LuceneToolIndex.analyze(
          "Get_weather can't 3.14 e.g. Hello-World, 1,000 東京 カタカナ",
        ),
        [
          'get_weather',
          "can't",
          '3.14',
          'e.g',
          'hello',
          'world',
          '1,000',
          '東',
          '京',
          'カタカナ',
        ],
      );
      expect(LuceneToolIndex.analyze('  ,;  '), isEmpty);
    });

    test('BM25: the name boosted, the phrase and the words added', () async {
      final index = LuceneToolIndex();
      await index.indexTools('s', const [
        ToolReference(toolName: 'weather', summary: 'weather forecast'),
        ToolReference(toolName: 'mail', summary: 'send mail'),
      ]);
      final found = await index.search(const ToolSearchRequest('s', 'weather'));
      expect(_names(found), ['weather']);
      // One term in two fields of two tools: idf ln 2, one occurrence in
      // a field of the average length; the name 4 + 2 times, the
      // description's phrase and word once each.
      final term = math.log(2) * 1 / (1 + 1.2);
      expect(
        found.toolReferences.single.relevanceScore,
        closeTo(8 * term, 1e-9),
      );
      expect(found.searchMetadata!.searchType, 'LuceneToolIndex');
    });

    test('a name match first; nothing below the threshold', () async {
      final index = LuceneToolIndex();
      await index.indexTools('s', _tools);
      // books scores about 0.21 (weather once, in a longer description).
      expect(
        _names(
          await index.search(const ToolSearchRequest('s', 'weather forecast')),
        ),
        ['weather'],
      );
      final lenient = LuceneToolIndex(minScoreThreshold: 0);
      await lenient.indexTools('s', _tools);
      expect(
        _names(
          await lenient.search(
            const ToolSearchRequest('s', 'weather forecast'),
          ),
        ),
        ['weather', 'books'],
      );
      expect(
        _names(await index.search(const ToolSearchRequest('s', 'an email'))),
        ['mail'],
      );
      expect(
        (await index.search(const ToolSearchRequest('s', 'sunshine')))
            .toolReferences,
        isEmpty,
      );
      expect(
        _names(
          await index.search(
            const ToolSearchRequest('s', 'weather', maxResults: 1),
          ),
        ),
        ['weather'],
      );
      final strict = LuceneToolIndex(minScoreThreshold: 100);
      await strict.indexTools('s', _tools);
      expect(
        (await strict.search(const ToolSearchRequest('s', 'weather')))
            .toolReferences,
        isEmpty,
      );
    });

    test('sessions apart; add, delete, sizes, clear', () async {
      final index = LuceneToolIndex()
        ..add('a', 'x1', 'weather', 'Gets the weather');
      await index.indexTools('b', _tools);
      expect(index.size('a'), 1);
      expect(index.totalSize, 4);
      expect(
        (await index.search(const ToolSearchRequest('other', 'weather')))
            .toolReferences,
        isEmpty,
      );
      expect(
        (await index.search(const ToolSearchRequest(' ', 'weather')))
            .toolReferences,
        isEmpty,
      );
      index.delete('a', 'x1');
      expect(index.size('a'), 0);
      await index.clearIndex('b');
      expect(index.totalSize, 0);
      index
        ..add('c', '1', 'x', 'y')
        ..close();
      expect(index.totalSize, 0);
    });
  });

  group('DecisionToolIndex', () {
    test("the model's pick first, then the others above zero", () async {
      final model = _Decisions(
        (prompt) => {
          DecisionToolIndex.selectionQuestion: ChoiceAnswer(
            'books',
            probabilities: {'books': 0.6, 'weather': 0.3, 'mail': 0},
          ),
          DecisionToolIndex.applicabilityQuestion: YesNoAnswer(0.9),
        },
      );
      final index = DecisionToolIndex(model);
      await index.indexTools('s', _tools);
      final found = await index.search(
        const ToolSearchRequest('s', 'a novel about rain'),
      );
      expect(_names(found), ['books', 'weather']);
      expect(found.toolReferences.first.relevanceScore, 0.6);
      final prompt = model.prompts.single;
      final fields = (prompt.input as FieldsInput).fields;
      expect(fields[DecisionToolIndex.requestField], 'a novel about rain');
      expect(fields[DecisionToolIndex.toolsField], [
        {'name': 'weather', 'does': 'Gets the weather forecast'},
        {'name': 'books', 'does': 'Finds books about weather'},
        {'name': 'mail', 'does': 'Sends an email'},
      ]);
      final choice =
          prompt.questions[DecisionToolIndex.selectionQuestion]!
              as ChoiceQuestion;
      expect(choice.optionNames, ['weather', 'books', 'mail']);
    });

    test('none when no tool applies, or when the model refuses', () async {
      for (final answers in <Map<String, DecisionAnswer>>[
        {
          DecisionToolIndex.selectionQuestion: ChoiceAnswer('mail'),
          DecisionToolIndex.applicabilityQuestion: YesNoAnswer(0.2),
        },
        {
          DecisionToolIndex.selectionQuestion: const RefusalAnswer(),
          DecisionToolIndex.applicabilityQuestion: YesNoAnswer(0.9),
        },
      ]) {
        final index = DecisionToolIndex(_Decisions((_) => answers));
        await index.indexTools('s', _tools);
        expect(
          (await index.search(const ToolSearchRequest('s', 'dance')))
              .toolReferences,
          isEmpty,
        );
      }
    });

    test('one tool: only whether it applies; a category narrows', () async {
      final model = _Decisions(
        (prompt) => {
          for (final name in prompt.questions.keys)
            name: name == DecisionToolIndex.applicabilityQuestion
                ? YesNoAnswer(0.8)
                : ChoiceAnswer(
                    (prompt.questions[name]! as ChoiceQuestion)
                        .optionNames
                        .first,
                  ),
        },
      );
      final index = DecisionToolIndex(model, minimumRelevance: 0.5);
      await index.indexTools('s', [_tools.first]);
      final only = await index.search(const ToolSearchRequest('s', 'rain?'));
      expect(_names(only), ['weather']);
      expect(only.toolReferences.single.relevanceScore, 0.8);
      expect(model.prompts.single.questions.keys, [
        DecisionToolIndex.applicabilityQuestion,
      ]);

      await index.indexTools('t', _tools);
      await index.search(
        const ToolSearchRequest('t', 'mail it', categoryFilter: 'EMAIL'),
      );
      expect(
        (model.prompts.last.input as FieldsInput).fields,
        containsPair(DecisionToolIndex.toolField, {
          'name': 'mail',
          'does': 'Sends an email',
        }),
      );
      await index.search(
        const ToolSearchRequest('t', 'x', categoryFilter: 'nothing'),
      );
      expect(
        (model.prompts.last.input as FieldsInput).fields[DecisionToolIndex
            .toolsField],
        hasLength(3),
      );
    });

    test('thresholds out of 0 to 1, blank names', () async {
      final model = _Decisions((_) => const {});
      expect(
        () => DecisionToolIndex(model, applicabilityThreshold: 1.5),
        throwsArgumentError,
      );
      expect(
        () => DecisionToolIndex(model, minimumRelevance: -0.1),
        throwsArgumentError,
      );
      await expectLater(
        DecisionToolIndex(model).indexTools(' ', _tools),
        throwsArgumentError,
      );
      expect(
        (await DecisionToolIndex(
          model,
        ).search(const ToolSearchRequest('none', 'x'))).toolReferences,
        isEmpty,
      );
    });
  });

  group('modules', () {
    ApplicationContextRunner runner(List<String> properties) =>
        const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(springBootStarterAiAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterAiToolSearchLuceneAutoConfiguration,
            )
            .withAutoConfiguration(
              springBootStarterAiToolSearchDecisionAutoConfiguration,
            )
            .withAutoConfiguration(
              springBootStarterAiToolSearchAutoConfiguration,
            )
            .withPropertyValues([
              'spring.ai.chat.client.tool-search-advisor.enabled=true',
              ...properties,
            ])
            .withBean<ChatModel>(MockChatModel.new);

    test('lucene: the index of its threshold', () async {
      await runner([
        'spring.ai.chat.client.tool-search-advisor.tool-index-type=lucene',
        '$_prefix.lucene.min-score-threshold=0.5',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final index = context.getBean<ToolIndex>();
        expect(index, isA<LuceneToolIndex>());
        expect((index as LuceneToolIndex).minScoreThreshold, 0.5);
        expect(
          context.getBean<ToolCallingAdvisor>(),
          isA<ToolSearchToolCallingAdvisor>(),
        );
      });
    });

    test('decision: on the DecisionModel bean, with its thresholds', () async {
      final model = _Decisions((_) => const {});
      await runner([
        '$_prefix.tool-index-type=decision',
        '$_prefix.decision.applicability-threshold=0.7',
        '$_prefix.decision.minimum-relevance=0.1',
      ]).withBean<DecisionModel>(() => model).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final index = context.getBean<ToolIndex>() as DecisionToolIndex;
        expect(index.decisionModel, same(model));
        expect(index.applicabilityThreshold, 0.7);
        expect(index.minimumRelevance, 0.1);
      });
    });

    test('decision: no DecisionModel bean, a threshold out of range', () async {
      await runner([
        'spring.ai.chat.client.tool-search-advisor.tool-index-type=decision',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('requires a DecisionModel'),
        );
      });
      await runner([
            '$_prefix.tool-index-type=decision',
            '$_prefix.decision.minimum-relevance=2',
          ])
          .withBean<DecisionModel>(() => _Decisions((_) => const {}))
          .runAsync((context) async {
            expect(
              '${context.startupFailure}',
              contains('minimum-relevance'),
            );
          });
    });

    test('an application ToolIndex replaces them; regex by default', () async {
      final own = RegexToolIndex();
      await runner([
        'spring.ai.chat.client.tool-search-advisor.tool-index-type=lucene',
      ]).withBean<ToolIndex>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<ToolIndex>(), same(own));
      });
      await runner(const []).runAsync((context) async {
        expect(context.getBean<ToolIndex>(), isA<RegexToolIndex>());
      });
    });

    test('in the build only when tool-index-type names them', () {
      for (final (module, value) in [
        ('springBootStarterAiToolSearchLuceneAutoConfiguration', 'lucene'),
        ('springBootStarterAiToolSearchDecisionAutoConfiguration', 'decision'),
      ]) {
        expectBuildSwitch(
          module,
          'spring.ai.chat.client.tool-search-advisor.tool-index-type',
          value,
        );
        expect(buildSwitch(module), contains('parents: [_toolSearch]'));
      }
    });
  });
}
