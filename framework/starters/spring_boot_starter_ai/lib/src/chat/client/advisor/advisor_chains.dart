import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, Ordered;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_attributes.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';

/// [advisors] by [Ordered.order]; those of one order the last given
/// first, as Spring AI's chain pushes each advisor to its front before it
/// sorts them.
List<A> orderAdvisors<A extends Advisor>(Iterable<A> advisors) {
  final indexed = advisors.indexed.toList()
    ..sort((a, b) {
      final byOrder = a.$2.order.compareTo(b.$2.order);
      return byOrder != 0 ? byOrder : b.$1.compareTo(a.$1);
    });
  return List.unmodifiable([for (final (_, advisor) in indexed) advisor]);
}

/// The chain of a call: the advisors in order, the model last.
///
/// Each advisor runs in an observation of [observationRegistry]
/// (`spring.ai.advisor`, named by [observationConvention]); with none,
/// nothing is observed.
///
/// Spring AI (Java): `DefaultAroundAdvisorChain`.
final class DefaultCallAdvisorChain implements CallAdvisorChain {
  /// The chain of [advisors], ordered; the last must answer (the model's
  /// advisor, [ChatModelCallAdvisor]).
  DefaultCallAdvisorChain(
    Iterable<CallAdvisor> advisors, {
    ObservationRegistry observationRegistry = ObservationRegistry.noop,
    AdvisorObservationConvention observationConvention =
        const DefaultAdvisorObservationConvention(),
  }) : this._(
         orderAdvisors(advisors),
         0,
         observationRegistry,
         observationConvention,
       );

  DefaultCallAdvisorChain._(
    this.callAdvisors,
    this._next,
    this.observationRegistry,
    this.observationConvention,
  );

  @override
  final List<CallAdvisor> callAdvisors;

  /// Where the advisors are observed.
  final ObservationRegistry observationRegistry;

  /// What their observations are called and tagged with.
  final AdvisorObservationConvention observationConvention;

  final int _next;

  @override
  Future<ChatClientResponse> nextCall(ChatClientRequest request) {
    if (_next >= callAdvisors.length) {
      throw StateError(
        'No advisor answered the call: the chain ends without the model',
      );
    }
    final advisor = callAdvisors[_next];
    final rest = _from(_next + 1);
    final observation = observationRegistry.observation(
      observationConvention.name,
    );
    if (observation.isNoop) {
      return advisor.adviseCall(request, rest);
    }
    final context = AdvisorObservationContext(
      advisor.name,
      request,
      order: advisor.order,
    );
    return AiObservations.run(
      observation,
      observationConvention,
      context,
      () async {
        final response = await advisor.adviseCall(request, rest);
        context.chatClientResponse = response;
        return response;
      },
    );
  }

  @override
  CallAdvisorChain copy(CallAdvisor after) {
    final at = callAdvisors.indexOf(after);
    if (at < 0) {
      throw ArgumentError.value(
        after,
        'after',
        'is not an advisor of the chain',
      );
    }
    return _from(at + 1);
  }

  DefaultCallAdvisorChain _from(int next) => DefaultCallAdvisorChain._(
    callAdvisors,
    next,
    observationRegistry,
    observationConvention,
  );
}

/// The chain of a streamed call: the advisors in order, the model last.
///
/// Each advisor's stream runs in an observation of [observationRegistry]
/// for each listen, as in [DefaultCallAdvisorChain].
final class DefaultStreamAdvisorChain implements StreamAdvisorChain {
  /// The chain of [advisors], ordered; the last must answer
  /// ([ChatModelStreamAdvisor]).
  DefaultStreamAdvisorChain(
    Iterable<StreamAdvisor> advisors, {
    ObservationRegistry observationRegistry = ObservationRegistry.noop,
    AdvisorObservationConvention observationConvention =
        const DefaultAdvisorObservationConvention(),
  }) : this._(
         orderAdvisors(advisors),
         0,
         observationRegistry,
         observationConvention,
       );

  DefaultStreamAdvisorChain._(
    this.streamAdvisors,
    this._next,
    this.observationRegistry,
    this.observationConvention,
  );

  @override
  final List<StreamAdvisor> streamAdvisors;

  /// Where the advisors are observed.
  final ObservationRegistry observationRegistry;

  /// What their observations are called and tagged with.
  final AdvisorObservationConvention observationConvention;

  final int _next;

  @override
  Stream<ChatClientResponse> nextStream(ChatClientRequest request) {
    if (_next >= streamAdvisors.length) {
      return Stream.error(
        StateError(
          'No advisor answered the stream: the chain ends without the model',
        ),
      );
    }
    final advisor = streamAdvisors[_next];
    final rest = _from(_next + 1);
    if (observationRegistry.observation(observationConvention.name).isNoop) {
      return advisor.adviseStream(request, rest);
    }
    return AiObservations.stream(
      observationRegistry,
      observationConvention,
      () => AdvisorObservationContext(
        advisor.name,
        request,
        order: advisor.order,
      ),
      (context) => advisor.adviseStream(request, rest).map((response) {
        context.chatClientResponse = response;
        return response;
      }),
    );
  }

  @override
  StreamAdvisorChain copy(StreamAdvisor after) {
    final at = streamAdvisors.indexOf(after);
    if (at < 0) {
      throw ArgumentError.value(
        after,
        'after',
        'is not an advisor of the chain',
      );
    }
    return _from(at + 1);
  }

  DefaultStreamAdvisorChain _from(int next) => DefaultStreamAdvisorChain._(
    streamAdvisors,
    next,
    observationRegistry,
    observationConvention,
  );
}

/// [request] with the format instructions of `entity<T>()` from its
/// context: given to the model as its own structured output (the schema in
/// options that are `StructuredOutputChatOptions`) when the context asks
/// for it, else added to the user message.
///
/// Spring AI (Java): `ChatModelCallAdvisor.augmentWithFormatInstructions`.
ChatClientRequest withFormatInstructions(
  ChatClientRequest request,
  ChatModel chatModel,
) {
  final context = request.context;
  final format = context[ChatClientAttributes.outputFormat];
  final schema = switch (context[ChatClientAttributes.structuredOutputSchema]) {
    final Map<String, Object?> map => map,
    final String text when text.trim().isNotEmpty =>
      (jsonDecode(text) as Map).cast<String, Object?>(),
    _ => null,
  };
  final hasFormat = format is String && format.trim().isNotEmpty;
  if (!hasFormat && schema == null) {
    return request;
  }
  if (context.containsKey(ChatClientAttributes.structuredOutputNative) &&
      schema != null) {
    final options = chatModel.defaultOptions.mergedWith(request.prompt.options);
    if (options is StructuredOutputChatOptions) {
      return request.copyWith(
        prompt: request.prompt.copyWith(
          options: options.withOutputSchema(schema),
        ),
      );
    }
  }
  if (!hasFormat) {
    return request;
  }
  return request.copyWith(
    prompt: request.prompt.augmentUserMessage(
      (user) => user.copyWith(text: '${user.text}\n$format'),
    ),
  );
}

/// The end of a call's chain: the model itself, given the format
/// instructions of the context first ([withFormatInstructions]).
///
/// Spring AI (Java): `ChatModelCallAdvisor` (named `call`).
final class ChatModelCallAdvisor implements CallAdvisor {
  /// The advisor that calls [chatModel].
  const ChatModelCallAdvisor(this.chatModel);

  /// The model.
  final ChatModel chatModel;

  @override
  String get name => 'call';

  @override
  int get order => Ordered.lowestPrecedence;

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final formatted = withFormatInstructions(request, chatModel);
    return ChatClientResponse(
      await chatModel.call(formatted.prompt),
      context: formatted.context,
    );
  }
}

/// The end of a streamed call's chain: the model itself, given the
/// format instructions of the context first ([withFormatInstructions]).
///
/// Spring AI (Java): `ChatModelStreamAdvisor` (named `stream`).
final class ChatModelStreamAdvisor implements StreamAdvisor {
  /// The advisor that streams from [chatModel].
  const ChatModelStreamAdvisor(this.chatModel);

  /// The model.
  final ChatModel chatModel;

  @override
  String get name => 'stream';

  @override
  int get order => Ordered.lowestPrecedence;

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) {
    final formatted = withFormatInstructions(request, chatModel);
    return chatModel
        .stream(formatted.prompt)
        .map(
          (response) =>
              ChatClientResponse(response, context: formatted.context),
        );
  }
}
