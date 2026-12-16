import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session_stub.dart'
    if (dart.library.js_interop) 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session_js.dart'
    as platform;

/// A session of a model of the Supabase Edge Runtime's `Supabase.ai`
/// (`new Supabase.ai.Session('gte-small')`): what `SupabaseEmbeddingModel`
/// runs its texts on.
///
/// A bean of this type is the model's session instead of the Edge
/// Runtime's: a test's, or another engine's that gives gte-small's
/// vectors.
///
/// ```dart
/// // The vector of a question, as the Edge Runtime gives it.
/// Future<List<double>> vectorOf(String question) =>
///     SupabaseAiSession('gte-small').run(
///       question,
///       meanPool: true,
///       normalize: true,
///     );
/// ```
///
/// Spring AI (Java): no counterpart; the Edge Runtime's
/// `Supabase.ai.Session`.
abstract interface class SupabaseAiSession {
  /// The Edge Runtime's session of [model]; where there is no
  /// `Supabase.ai` (the Dart VM, a browser, Node.js, Deno without the
  /// Edge Runtime), a `StateError` that says what to do.
  factory SupabaseAiSession(String model) => platform.supabaseAiSession(model);

  /// The vector of [text]: the mean of its tokens' vectors when
  /// [meanPool] (otherwise each token's, one after another), of length 1
  /// when [normalize].
  Future<List<double>> run(
    String text, {
    required bool meanPool,
    required bool normalize,
  });
}
