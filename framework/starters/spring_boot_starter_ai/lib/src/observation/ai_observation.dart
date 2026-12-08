import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        Observation,
        ObservationContext,
        ObservationHandler,
        ObservationRegistry,
        SpringLog;

/// What an AI observation knows besides the framework's
/// [ObservationContext]: the request and response of its work, and the
/// high-cardinality key values its convention gives when it stops (ids,
/// token counts, a tool's description: tags with too many values for a
/// metric, for a trace).
///
/// The framework's context has no room for them, so each AI observation
/// has one of these with it: [of] finds it from the context a handler is
/// told about. A handler's `supportsContext` is asked before it is
/// attached; check in `onStart`, `onError` or `onStop`.
///
/// ```dart
/// class TokenLog extends ObservationHandler {
///   static const _log = SpringLog('notes.tokens');
///
///   @override
///   void onStop(ObservationContext context) {
///     final chat = ChatModelObservationContext.of(context);
///     if (chat != null) {
///       final keys = chat.highCardinalityKeyValues;
///       _log.info('Tokens: ${keys['gen_ai.usage.total_tokens']}');
///     }
///   }
/// }
/// ```
///
/// Spring AI (Java): its contexts extend Micrometer's
/// `Observation.Context`, which holds the high-cardinality key values.
abstract class AiObservationContext {
  /// A context.
  AiObservationContext();

  static final Expando<AiObservationContext> _attached = Expando(
    'AiObservationContext',
  );

  /// The AI context of the observation of [context]; `null` for an
  /// observation that is not an AI one.
  static AiObservationContext? of(ObservationContext context) =>
      _attached[context];

  /// The tags with many possible values, set by the convention (and a
  /// filter) when the observation stops. Never put them in a metric.
  ///
  /// Spring AI (Java): `getHighCardinalityKeyValues()`.
  final Map<String, String> highCardinalityKeyValues = {};

  /// The framework's context of the observation, once it started.
  ObservationContext? get observationContext => _observationContext;
  ObservationContext? _observationContext;

  void _attach(ObservationContext context) {
    _observationContext = context;
    _attached[context] = this;
  }
}

/// The operation and the provider of an AI observation.
///
/// Spring AI (Java): `AiOperationMetadata`.
final class AiOperationMetadata {
  /// The [operationType] of [provider].
  const AiOperationMetadata(this.operationType, this.provider);

  /// The operation, an `AiOperationType` value (`chat`).
  final String operationType;

  /// The provider, an `AiProvider` value (`anthropic`).
  final String provider;
}

/// The context of a model's observation: its [request], what it is and
/// whose ([operationMetadata]), and its [response] once it came.
///
/// Spring AI (Java): `ModelObservationContext`.
abstract class ModelObservationContext<Q, R> extends AiObservationContext {
  /// The context of [request].
  ModelObservationContext(this.request, this.operationMetadata);

  /// What the model was asked.
  final Q request;

  /// The operation and the provider.
  final AiOperationMetadata operationMetadata;

  /// What the model answered; `null` before it did, or when it failed.
  R? response;
}

/// What an AI observation is called and tagged with: a convention for
/// each kind of context. An application's own bean of a kind's
/// convention (`ChatModelObservationConvention`, ...) replaces the
/// default one.
///
/// Spring AI (Java): Micrometer's `ObservationConvention`.
abstract interface class AiObservationConvention<
  C extends AiObservationContext
> {
  /// The observation's name, the same for every call of the kind.
  String get name;

  /// The readable name of one call; `null` for none.
  String? contextualName(C context);

  /// The tags with few possible values, for metrics too.
  Map<String, String> lowCardinalityKeyValues(C context);

  /// The tags with many possible values, for a trace only.
  Map<String, String> highCardinalityKeyValues(C context);
}

/// Changes an AI observation's context when it stops, after its
/// convention and before its handlers: to add what the convention leaves
/// out.
///
/// Spring AI (Java): Micrometer's `ObservationFilter`.
abstract interface class AiObservationFilter<C extends AiObservationContext> {
  /// Changes [context].
  void map(C context);
}

/// Runs AI work in observations: what the models, the `ChatClient`, the
/// advisors, the tools and the vector stores share.
///
/// The caller first asks its registry for an observation of the
/// convention's name: `ObservationRegistry.noop`, and a registry without
/// handlers, give `Observation.noop`, and the work then runs as it is,
/// with nothing made and nothing measured.
abstract final class AiObservations {
  /// Runs [work] in [observation], set from [convention] with [context]:
  /// started with the contextual name and the low-cardinality key values,
  /// stopped when [work] completes with them again (the response is
  /// known) and the high-cardinality ones, after [filter]. What [work]
  /// throws is recorded and passed on.
  static Future<T> run<C extends AiObservationContext, T>(
    Observation observation,
    AiObservationConvention<C> convention,
    C context,
    Future<T> Function() work, {
    AiObservationFilter<C>? filter,
  }) async {
    _start(observation, convention, context);
    try {
      return await observation.scoped(work);
    } on Object catch (error, stackTrace) {
      observation.error(error, stackTrace);
      rethrow;
    } finally {
      _stop(observation, convention, context, filter);
    }
  }

  /// The events of [work], each listen in a new observation of
  /// [registry] with a new [context], as [run] sets it: started when the
  /// stream is listened to, its errors recorded, stopped when it ends or
  /// is cancelled. [work] is called and listened to in the observation,
  /// so what it observes is its child.
  static Stream<T> stream<C extends AiObservationContext, T>(
    ObservationRegistry registry,
    AiObservationConvention<C> convention,
    C Function() context,
    Stream<T> Function(C context) work,
  ) => Stream<T>.multi((controller) {
    final observation = registry.observation(convention.name);
    final own = context();
    _start(observation, convention, own);
    var stopped = false;
    void stop() {
      if (!stopped) {
        stopped = true;
        _stop(observation, convention, own, null);
      }
    }

    final StreamSubscription<T> subscription;
    try {
      subscription = observation.scoped(
        () => work(own).listen(
          controller.addSync,
          onError: (Object error, StackTrace stackTrace) {
            observation.error(error, stackTrace);
            controller.addErrorSync(error, stackTrace);
          },
          onDone: () {
            stop();
            controller.closeSync();
          },
        ),
      );
    } on Object catch (error, stackTrace) {
      observation.error(error, stackTrace);
      stop();
      controller
        ..addErrorSync(error, stackTrace)
        ..closeSync();
      return;
    }
    controller
      ..onPause = subscription.pause
      ..onResume = subscription.resume
      ..onCancel = () {
        stop();
        return subscription.cancel();
      };
  });

  static void _start<C extends AiObservationContext>(
    Observation observation,
    AiObservationConvention<C> convention,
    C context,
  ) {
    context._attach(observation.context);
    observation.contextualName(convention.contextualName(context));
    convention
        .lowCardinalityKeyValues(context)
        .forEach(observation.lowCardinalityKeyValue);
    observation.start();
  }

  static void _stop<C extends AiObservationContext>(
    Observation observation,
    AiObservationConvention<C> convention,
    C context,
    AiObservationFilter<C>? filter,
  ) {
    convention
        .lowCardinalityKeyValues(context)
        .forEach(observation.lowCardinalityKeyValue);
    context.highCardinalityKeyValues
      ..clear()
      ..addAll(convention.highCardinalityKeyValues(context));
    filter?.map(context);
    observation.stop();
  }
}

/// How the observations' keys write lists and maps.
///
/// Spring AI (Java): `ObservabilityHelper`.
abstract final class ObservabilityHelper {
  /// [keyValues] as one text: `{'genre': 'poetry', 'limit': 5}` is
  /// `["genre":"poetry", "limit":"5"]`.
  static String concatenateEntries(Map<String, Object?> keyValues) {
    final entries = [
      for (final MapEntry(:key, :value) in keyValues.entries) '"$key":"$value"',
    ];
    return '[${entries.join(', ')}]';
  }

  /// [strings] as one text: `['poetry', 'prose']` is
  /// `["poetry", "prose"]`.
  static String concatenateStrings(Iterable<String> strings) =>
      '[${strings.map((string) => '"$string"').join(', ')}]';
}

/// Logs the failure of every AI observation, at the error level: for an
/// application whose logs are where its failures are looked for.
///
/// On with `spring.ai.chat.observations.include-error-logging: true`.
///
/// Spring AI (Java): `ErrorLoggingObservationHandler` (on the span of a
/// Micrometer `Tracer`, without which Spring AI makes none; here it logs
/// without one).
final class ErrorLoggingObservationHandler extends ObservationHandler {
  /// The handler, logging to [log].
  const ErrorLoggingObservationHandler({
    this.log = const SpringLog('spring.ai.observation'),
  });

  /// Where the failures are logged.
  final SpringLog log;

  @override
  void onError(ObservationContext context) {
    if (AiObservationContext.of(context) != null) {
      log.error(
        'Traced Error: ',
        error: context.error,
        stackTrace: context.stackTrace,
      );
    }
  }
}
