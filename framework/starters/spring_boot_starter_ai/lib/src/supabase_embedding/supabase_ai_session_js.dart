import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session.dart';

/// The Edge Runtime's session of [model]: `new Supabase.ai.Session(model)`.
SupabaseAiSession supabaseAiSession(String model) {
  final supabase = globalContext.getProperty<JSAny?>('Supabase'.toJS);
  final ai = supabase.isA<JSObject>()
      ? (supabase! as JSObject).getProperty<JSAny?>('ai'.toJS)
      : null;
  final session = ai.isA<JSObject>()
      ? (ai! as JSObject).getProperty<JSAny?>('Session'.toJS)
      : null;
  if (!session.isA<JSFunction>()) {
    throw StateError(
      'Supabase.ai is not in this JavaScript runtime: the Supabase '
      'embedding model (spring.ai.model.embedding: supabase) runs $model in '
      'the Supabase Edge Runtime only. Run the function with `supabase '
      'functions serve` (or deploy it), or choose another provider: '
      'spring.ai.model.embedding openai, ollama or mistral, or '
      'spring.ai.model.embedding.text google-genai.',
    );
  }
  return _EdgeRuntimeSession(
    (session! as JSFunction).callAsConstructor<JSObject>(model.toJS),
  );
}

/// A `Supabase.ai.Session` of the Edge Runtime.
final class _EdgeRuntimeSession implements SupabaseAiSession {
  _EdgeRuntimeSession(this._session);

  final JSObject _session;

  @override
  Future<List<double>> run(
    String text, {
    required bool meanPool,
    required bool normalize,
  }) async {
    final options = JSObject()
      ..setProperty('mean_pool'.toJS, meanPool.toJS)
      ..setProperty('normalize'.toJS, normalize.toJS);
    final answer = await _session
        .callMethod<JSPromise<JSAny?>>('run'.toJS, text.toJS, options)
        .toDart;
    if (answer.isA<JSFloat32Array>()) {
      return (answer! as JSFloat32Array).toDart;
    }
    if (answer.isA<JSArray>()) {
      return [
        for (final value in (answer! as JSArray<JSNumber>).toDart)
          value.toDartDouble,
      ];
    }
    throw StateError(
      'Supabase.ai answered no vector: an array of numbers was expected',
    );
  }
}
