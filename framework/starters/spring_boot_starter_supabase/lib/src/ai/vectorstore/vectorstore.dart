import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/spring_gen/src/ai/vectorstore/vectorstore.spring.dart';

/// The properties of the Supabase vector store, scanned in this folder: in
/// the build only with the store's module
/// (`spring.ai.vectorstore.supabase.enabled`).
@ComponentScan()
final BeanModule supabaseVectorStoreBeans = $supabaseVectorStoreBeans;
