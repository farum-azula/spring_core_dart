import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/spring_gen/src/ai/session/session.spring.dart';

/// The properties of the Supabase session repository, scanned in this
/// folder: in the build only with the repository's module
/// (`spring.ai.session.repository.supabase.enabled`).
@ComponentScan()
final BeanModule supabaseSessionRepositoryBeans =
    $supabaseSessionRepositoryBeans;
