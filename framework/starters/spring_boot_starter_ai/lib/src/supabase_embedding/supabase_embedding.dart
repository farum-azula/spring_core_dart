import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/supabase_embedding/supabase_embedding.spring.dart';

/// The module of the Supabase Edge Runtime's embedding model, scanned in
/// this folder: in the build only when `spring.ai.model.embedding` is
/// `supabase`.
@ComponentScan()
final BeanModule supabaseEmbeddingBeans = $supabaseEmbeddingBeans;
