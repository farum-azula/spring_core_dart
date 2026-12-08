import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';

/// Tools picked by a [decisionModel] instead of by words or by meaning:
/// it can find none when no tool fits the request, where the other
/// indexes always return their closest matches.
///
/// Each search asks the model, in one call, which of the session's tools
/// best fits the request and whether any fits at all; below
/// [applicabilityThreshold] it returns no tool. The tools come with the
/// probability the model gave them as their score, the one it picked
/// first, then the others by probability (those above zero and at least
/// [minimumRelevance]). A session of one tool is asked only whether it
/// fits. A category the model names narrows the tools to those whose name
/// or description has it, unless none has.
///
/// Every search sends all the session's tools: it suits tens of tools;
/// for hundreds, shortlist them with a cheaper index first.
///
/// ```dart
/// ChatClient searchingClient(
///   ChatClientBuilder builder,
///   DecisionModel decisionModel,
/// ) => builder
///     .toolCallingAdvisor(
///       ToolSearchToolCallingAdvisor(
///         toolIndex: DecisionToolIndex(
///           decisionModel,
///           applicabilityThreshold: 0.7,
///         ),
///       ),
///     )
///     .build();
/// ```
///
/// Spring AI (Java): `DecisionToolIndex` (2.1; `SELECTION_QUESTION`,
/// `APPLICABILITY_QUESTION`, `REQUEST_FIELD`, `TOOLS_FIELD`,
/// `TOOL_FIELD`, its questions, an applicability threshold of 0.5, a
/// minimum relevance of 0, 10 results unless asked).
final class DecisionToolIndex implements ToolIndex {
  /// The index asking [decisionModel] (with [options], or the model's
  /// defaults). A threshold out of 0 to 1 is an [ArgumentError].
  DecisionToolIndex(
    this.decisionModel, {
    this.applicabilityThreshold = defaultApplicabilityThreshold,
    this.minimumRelevance = defaultMinimumRelevance,
    this.options,
  }) {
    _checkUnit('applicabilityThreshold', applicabilityThreshold);
    _checkUnit('minimumRelevance', minimumRelevance);
  }

  /// The name of the question of the tool that fits best.
  static const selectionQuestion = 'best_tool';

  /// The name of the question of whether any tool fits.
  static const applicabilityQuestion = 'any_tool_applies';

  /// The input field of the request.
  static const requestField = 'user_request';

  /// The input field of the tools, each with its name and what it does.
  static const toolsField = 'available_tools';

  /// The input field of the only tool of a session of one.
  static const toolField = 'tool';

  /// How sure the model must be that a tool fits unless another is given.
  static const defaultApplicabilityThreshold = 0.5;

  /// The lowest probability of a tool returned unless another is given:
  /// every tool the model gave a probability above zero.
  static const defaultMinimumRelevance = 0.0;

  static const _defaultMaxResults = 10;
  static const _log = SpringLog('spring.ai.tool.search');

  static final _anyToolApplies = YesNoQuestion(
    'Does any tool listed in `$toolsField` do what the `$requestField` '
    'needs? Judge whether some listed tool performs the action the request '
    'calls for. A request that is merely about a similar subject is not the '
    'same as one a listed tool can carry out.',
    whenYes: 'Some tool in the list performs what the request asks for',
    whenNo:
        'The request needs an action that no tool in the list performs, or '
        'needs no tool at all',
  );

  static final _theToolApplies = YesNoQuestion(
    'Does the `$toolField` serve the `$requestField`?',
    whenYes: 'The tool does what the request needs',
    whenNo: 'The request needs something this tool does not do',
  );

  /// The model that picks the tools.
  final DecisionModel decisionModel;

  /// How sure the model must be that some tool fits the request; below it
  /// no tool is returned. Raise it when calling the wrong tool is worse
  /// than calling none.
  final double applicabilityThreshold;

  /// The lowest probability a tool needs to be returned.
  final double minimumRelevance;

  /// The options of every call, or `null` for the model's defaults.
  final DecisionOptions? options;

  final _sessions = <String, Map<String, ToolReference>>{};

  /// Adds [tools] to the session in order; a tool indexed again keeps its
  /// place. A blank session or tool name is an [ArgumentError].
  @override
  Future<void> indexTools(String sessionId, List<ToolReference> tools) async {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    final session = _sessions[sessionId] ??= {};
    for (final tool in tools) {
      if (tool.toolName.trim().isEmpty) {
        throw ArgumentError.value(tool, 'tools', 'must name a tool');
      }
      session[tool.toolName] = tool;
    }
  }

  @override
  Future<void> clearIndex(String sessionId) async =>
      _sessions.remove(sessionId);

  @override
  Future<ToolSearchResponse> search(ToolSearchRequest request) async {
    final watch = Stopwatch()..start();
    final matches = await _matches(request);
    return ToolSearchResponse(
      toolReferences: matches,
      totalMatches: matches.length,
      searchMetadata: SearchMetadata(
        searchType: 'DecisionToolIndex',
        query: request.query,
        searchTimeMs: watch.elapsedMilliseconds,
      ),
    );
  }

  Future<List<ToolReference>> _matches(ToolSearchRequest request) async {
    final candidates = _candidates(request);
    if (candidates.isEmpty) {
      return const [];
    }
    if (candidates.length == 1) {
      return await _singleCandidate(request, candidates.single);
    }
    final response = await decisionModel.call(
      DecisionPrompt(
        DecisionInput.fields({
          requestField: request.query,
          toolsField: [for (final tool in candidates) _entry(tool)],
        }),
        {
          selectionQuestion: ChoiceQuestion(
            'Which of these tools best serves the `$requestField`?',
            {for (final tool in candidates) tool.toolName: _describe(tool)},
          ),
          applicabilityQuestion: _anyToolApplies,
        },
        options: options,
      ),
    );
    if (response.isRefused(applicabilityQuestion) ||
        response.isRefused(selectionQuestion)) {
      _logRefusal('pick a tool', request);
      return const [];
    }
    if (!_applies(response.yesNo(applicabilityQuestion), request)) {
      return const [];
    }
    final best = response.choice(selectionQuestion);
    final byName = {for (final tool in candidates) tool.toolName: tool};
    final limit = switch (request.maxResults) {
      final max? when max > 0 => max,
      _ => _defaultMaxResults,
    };
    return [
      for (final name in _ranking(best).take(limit))
        if (byName[name] case final tool?)
          _scored(tool, best.probabilityOf(name) ?? 0),
    ];
  }

  // The tool picked first (unless its probability is below the minimum
  // relevance), then the others above zero by probability.
  List<String> _ranking(ChoiceAnswer best) {
    final chosen = best.probability;
    return [
      if (chosen == null || chosen >= minimumRelevance) best.value,
      for (final name in best.rankedOptions)
        if (name != best.value &&
            (best.probabilityOf(name) ?? 0) > 0 &&
            (best.probabilityOf(name) ?? 0) >= minimumRelevance)
          name,
    ];
  }

  Future<List<ToolReference>> _singleCandidate(
    ToolSearchRequest request,
    ToolReference only,
  ) async {
    final response = await decisionModel.call(
      DecisionPrompt(
        DecisionInput.fields({
          requestField: request.query,
          toolField: _entry(only),
        }),
        {applicabilityQuestion: _theToolApplies},
        options: options,
      ),
    );
    if (response.isRefused(applicabilityQuestion)) {
      _logRefusal('judge the only tool', request);
      return const [];
    }
    final applicability = response.yesNo(applicabilityQuestion);
    if (!_applies(applicability, request)) {
      return const [];
    }
    return [_scored(only, applicability.probability)];
  }

  bool _applies(YesNoAnswer applicability, ToolSearchRequest request) {
    if (applicability.isYes(applicabilityThreshold)) {
      return true;
    }
    _log.debug(
      "No tool applies to '${request.query}' (applicability "
      '${applicability.probability} < $applicabilityThreshold)',
    );
    return false;
  }

  // A refusal leaves the search empty, so it is logged as a warning (a
  // tool description written to make the model refuse would go unseen);
  // the query may hold what the user wrote, so only at debug.
  static void _logRefusal(String task, ToolSearchRequest request) {
    _log
      ..warning(
        'The decision model refused to $task, so the tool search returns no '
        'tools',
      )
      ..debug("Refused tool search query: '${request.query}'");
  }

  List<ToolReference> _candidates(ToolSearchRequest request) {
    if (request.sessionId.trim().isEmpty) {
      _log.warning(
        'No sessionId provided in ToolSearchRequest, returning empty results',
      );
      return const [];
    }
    final session = _sessions[request.sessionId];
    if (session == null || session.isEmpty) {
      return const [];
    }
    final candidates = [...session.values];
    final category = request.categoryFilter;
    if (category != null && category.trim().isNotEmpty) {
      final term = category.toLowerCase();
      final inCategory = [
        for (final tool in candidates)
          if (tool.toolName.toLowerCase().contains(term) ||
              tool.summary.toLowerCase().contains(term))
            tool,
      ];
      if (inCategory.isNotEmpty) {
        return inCategory;
      }
      _log.debug(
        "Ignoring category '$category', which matches no indexed tool",
      );
    }
    return candidates;
  }

  static String _describe(ToolReference tool) =>
      tool.summary.trim().isEmpty ? tool.toolName : tool.summary;

  static Map<String, String> _entry(ToolReference tool) => {
    'name': tool.toolName,
    'does': _describe(tool),
  };

  static ToolReference _scored(ToolReference tool, double relevance) =>
      ToolReference(
        toolName: tool.toolName,
        summary: tool.summary,
        relevanceScore: relevance,
      );

  static void _checkUnit(String name, double value) {
    if (!(value >= 0 && value <= 1)) {
      throw ArgumentError.value(value, name, 'must be between 0 and 1');
    }
  }
}
