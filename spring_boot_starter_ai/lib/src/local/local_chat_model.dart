import 'dart:async';

import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';

/// What a model can do: how much it reads, whether it sees images, calls
/// tools, answers in the JSON of a schema.
///
/// A prompt with images or tools the model cannot take fails at once,
/// before the engine runs (an [ArgumentError] from
/// [LocalChatModel.stream] or `call`); the sizes and [jsonSchema] are not
/// checked: they tell the application what the model can do.
final class ModelCapabilities {
  /// The capabilities; `null` sizes are unknown.
  const ModelCapabilities({
    this.contextWindow,
    this.maxOutputTokens,
    this.images = false,
    this.tools = false,
    this.jsonSchema = false,
  });

  /// The tokens it reads at most (prompt and answer), or `null`.
  final int? contextWindow;

  /// The tokens it writes at most, or `null`.
  final int? maxOutputTokens;

  /// Whether it sees images.
  final bool images;

  /// Whether it calls tools.
  final bool tools;

  /// Whether it answers in the JSON of a schema. It describes the
  /// adapter: `entity<T>(useProviderStructuredOutput: true)` hands the
  /// schema to options that take one (`StructuredOutputChatOptions`), and
  /// `entity<T>()` puts the format in the prompt otherwise.
  final bool jsonSchema;
}

/// Whether a local model can answer now.
sealed class ModelReadiness {
  const ModelReadiness();
}

/// It answers now.
final class ModelAvailable extends ModelReadiness {
  /// The readiness.
  const ModelAvailable();

  @override
  String toString() => 'ModelAvailable';
}

/// It is being prepared (a file loaded, an OS model fetched by the OS).
final class ModelPreparing extends ModelReadiness {
  /// The readiness at [progress] (0 to 1, `null` when unknown).
  const ModelPreparing([this.progress]);

  /// How far, or `null`.
  final double? progress;

  @override
  String toString() => 'ModelPreparing($progress)';
}

/// It cannot answer here, and why (no such OS model, a device too old,
/// the user switched it off).
final class ModelUnavailable extends ModelReadiness {
  /// The readiness for [reason].
  const ModelUnavailable(this.reason);

  /// Why.
  final String reason;

  @override
  String toString() => 'ModelUnavailable($reason)';
}

/// The base of an application's model over an on-device engine (an OS
/// model, a model file): the engine's work is [generate] (a stream),
/// [prepare] and [release]; the base gives [call] from the stream, one
/// generation at a time (engines run one), the [readiness] to show, and a
/// prompt the model cannot take refused at once by its [capabilities].
///
/// ```dart
/// /// The application's binding of an on-device engine: it loads a model
/// /// file and gives the whole answer so far, again and again.
/// abstract interface class TextEngine {
///   Future<void> load(String path, {ProgressSink? onProgress});
///
///   Stream<String> snapshots(String prompt);
/// }
///
/// @Component()
/// class OnDeviceChatModel extends LocalChatModel {
///   OnDeviceChatModel(this._engine);
///
///   final TextEngine _engine;
///
///   @override
///   ModelCapabilities get capabilities =>
///       const ModelCapabilities(contextWindow: 8192);
///
///   @override
///   Future<void> prepare([ProgressSink? progress]) async {
///     readiness = const ModelPreparing();
///     await _engine.load('assets/models/notes.task', onProgress: progress);
///     readiness = const ModelAvailable();
///   }
///
///   @override
///   Stream<ChatResponse> generate(Prompt prompt) => _engine
///       .snapshots(prompt.userMessage?.text ?? '')
///       .transform(const SnapshotsToDeltas())
///       .map(
///         (delta) => ChatResponse([Generation(AssistantMessage.text(delta))]),
///       );
/// }
/// ```
///
/// Nothing of an engine is a dependency of this starter: the adapter is
/// the application's.
abstract class LocalChatModel with StreamAggregatingChatModel {
  /// A model, not ready until [prepare]d unless its first readiness says
  /// so.
  LocalChatModel([this._readiness = const ModelPreparing()]);

  ModelReadiness _readiness;
  final _changes = StreamController<ModelReadiness>.broadcast();
  Future<void> _last = Future.value();

  /// What the model can do.
  ModelCapabilities get capabilities;

  /// The options a prompt's own are merged over; none unless the adapter
  /// says.
  @override
  ChatOptions get defaultOptions => const ChatOptions();

  /// Whether it answers now.
  ModelReadiness get readiness => _readiness;

  /// Sets [readiness] (for the adapter) and tells [readinessChanges].
  set readiness(ModelReadiness value) {
    _readiness = value;
    _changes.add(value);
  }

  /// Every change of [readiness].
  Stream<ModelReadiness> get readinessChanges => _changes.stream;

  /// Gets the model ready (loads a file, asks the OS), telling [progress]
  /// how far (0 to 1).
  Future<void> prepare([ProgressSink? progress]);

  /// Frees what [prepare] took (memory, a file handle).
  Future<void> release() async {}

  /// The engine's answer to [prompt] as it is written: deltas, as
  /// [ChatModel.stream] gives them.
  Stream<ChatResponse> generate(Prompt prompt);

  /// The answer to [prompt], one generation at a time: the stream takes
  /// its turn when it is listened to, so one nobody listens to holds up
  /// no other. A [StateError] at once while the model is not
  /// [ModelAvailable], an [ArgumentError] for images or tools its
  /// [capabilities] do not take.
  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    _check(prompt);
    final controller = StreamController<ChatResponse>();
    controller.onListen = () async {
      final previous = _last;
      final done = Completer<void>();
      _last = done.future;
      await previous;
      try {
        await controller.addStream(generate(prompt));
      } on Object catch (error, stackTrace) {
        controller.addError(error, stackTrace);
      } finally {
        done.complete();
        await controller.close();
      }
    };
    return controller.stream;
  }

  void _check(Prompt prompt) {
    if (readiness case ModelUnavailable(:final reason)) {
      throw StateError('The model is not available here: $reason');
    }
    if (readiness is ModelPreparing) {
      throw StateError('The model is not ready: prepare() it first');
    }
    if (!capabilities.images &&
        prompt.messages.any(
          (m) => m.media.any((media) => media.mimeType.startsWith('image/')),
        )) {
      throw ArgumentError('The model does not see images');
    }
    if (!capabilities.tools &&
        (prompt.options?.toolCallbacks.isNotEmpty ?? false)) {
      throw ArgumentError('The model does not call tools');
    }
  }
}

/// Told how far a model's preparation is, 0 to 1.
typedef ProgressSink = void Function(double progress);

/// Turns an engine's whole snapshots of an answer ("He", "Hello", "Hello
/// wor") into the deltas a [ChatModel] streams ("He", "llo", " wor"). A
/// snapshot that rewrites the text before gives what follows the part
/// both share.
final class SnapshotsToDeltas extends StreamTransformerBase<String, String> {
  /// The transformer.
  const SnapshotsToDeltas();

  /// A cancel of the result reaches [snapshots] at once.
  @override
  Stream<String> bind(Stream<String> snapshots) =>
      decodeCancellable(snapshots, _decode);

  Stream<String> _decode(Stream<String> snapshots) async* {
    var previous = '';
    await for (final snapshot in snapshots) {
      var shared = 0;
      final limit = snapshot.length < previous.length
          ? snapshot.length
          : previous.length;
      while (shared < limit &&
          snapshot.codeUnitAt(shared) == previous.codeUnitAt(shared)) {
        shared++;
      }
      if (shared < snapshot.length) {
        yield snapshot.substring(shared);
      }
      previous = snapshot;
    }
  }
}
