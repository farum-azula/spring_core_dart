import 'package:spring_boot_starter_flutter_security/src/secret_store/platform_secret_store.dart';

/// What a store's failure says in a log: the platform's own exception
/// with its message (which names the platform's code, such as the
/// Windows error of DPAPI, and never a stored value), the type of any
/// other exception (an application's store may put anything in its
/// message).
String storeFailure(Object error) =>
    error is PlatformSecretStoreException ? '$error' : '${error.runtimeType}';
