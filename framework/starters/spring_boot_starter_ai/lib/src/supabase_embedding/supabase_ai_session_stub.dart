import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session.dart';

/// No session: `Supabase.ai` is in the Supabase Edge Runtime only, which
/// runs a function compiled to JavaScript or WebAssembly.
SupabaseAiSession supabaseAiSession(String model) => throw StateError(
  'Supabase.ai is not in the Dart VM: the Supabase embedding model '
  '(spring.ai.model.embedding: supabase) runs $model in the Supabase Edge '
  'Runtime only. Build the function with `dart run '
  'spring_boot_starter_edge:build --platform supabase` and run it with '
  '`supabase functions serve` (or deploy it), or choose another provider: '
  'spring.ai.model.embedding openai, ollama or mistral, or '
  'spring.ai.model.embedding.text google-genai.',
);
