import 'package:spring_boot_starter_supabase/src/config/supabase_properties.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

/// Checks what a store of the starter that works as the service role needs
/// at the start: the project (`spring.supabase.url`) and, with the
/// starter's own credentials, the service role key. [feature] is the
/// property that switched the store on, named in the error.
SupabaseCredentials serviceRoleStoreCredentials(
  SupabaseProperties properties,
  SupabaseCredentials credentials, {
  required String feature,
  required String what,
}) {
  if ((properties.url?.trim() ?? '').isEmpty) {
    throw StateError(
      '$feature keeps $what in the Supabase project, and none is given: set '
      'spring.supabase.url (or switch $feature off)',
    );
  }
  // Credentials of the application's own know their service role.
  if (credentials is DefaultSupabaseCredentials &&
      (properties.serviceRoleKey?.trim() ?? '').isEmpty) {
    throw StateError(
      '$feature keeps $what in tables of the project that only the service '
      'role may use: set spring.supabase.service-role-key (on a server or '
      'in an Edge Function, never in an app), or switch $feature off',
    );
  }
  return credentials;
}
