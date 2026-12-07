import 'package:spring_security_core/spring_security_core.dart';

/// Each method one rule of the role hierarchy, the any-of and all-of
/// checks, and the role prefix.
@Service()
class Books {
  @PreAuthorize("hasAuthority('books:write')")
  String write() => 'write';

  @Secured(['books:write'])
  String securedWrite() => 'securedWrite';

  @PreAuthorize("hasAuthority('books:read')")
  String read() => 'read';

  @PreAuthorize("hasRole('ADMIN')")
  String admin() => 'admin';

  @Secured(['ROLE_AUDITOR', 'books:write'])
  String audit() => 'audit';

  @PreAuthorize("hasAnyAuthority('books:audit', 'books:write')")
  String anyOf() => 'anyOf';

  @PreAuthorize("hasAllAuthorities('books:read', 'books:write')")
  String allOf() => 'allOf';

  @PreAuthorize("hasAllRoles('EDITOR', 'AUDITOR')")
  String allRoles() => 'allRoles';

  @PreAuthorize("hasAuthority('books:read') and #shelf == 'public'")
  String shelf(String shelf) => 'shelf $shelf';

  @PreAuthorize("hasRole('ADMIN') or #owner == authentication.name")
  String own(String owner) => 'own $owner';

  @PreAuthorize("hasRole('ROLE_ADMIN')")
  String prefixed() => 'prefixed';

  @PreAuthorize("hasRole('ROLE_ROLE_ADMIN')")
  String doublePrefixed() => 'doublePrefixed';

  @PreAuthorize("hasAllRoles('ROLE_ADMIN')")
  String prefixedAll() => 'prefixedAll';

  @PreAuthorize("hasAuthority('FACTOR_PASSWORD')")
  String factor() => 'factor';

  @PreAuthorize("'granted'")
  String notBoolean() => 'notBoolean';

  @PreAuthorize('null')
  String nullResult() => 'nullResult';

  @PreAuthorize("@nowhere.allows() or hasRole('ADMIN')")
  String failing() => 'failing';
}

/// JSR-250 on the class and its methods: the method's own wins.
@Service()
@RolesAllowed(['EDITOR'])
class Desk {
  String edit() => 'edit';

  @RolesAllowed(['ADMIN'])
  String purge() => 'purge';

  @PermitAll()
  String status() => 'status';

  @DenyAll()
  String burn() => 'burn';

  @RolesAllowed(['ROLE_EDITOR'])
  String prefixed() => 'prefixed';

  @RolesAllowed([])
  String nobody() => 'nobody';
}

/// Everything closed but what a method opens.
@Service()
@DenyAll()
class Vault {
  String open() => 'open';

  @PermitAll()
  String peek() => 'peek';

  @RolesAllowed(['ADMIN'])
  String take() => 'take';
}

/// A class `@PreAuthorize` next to a method's `@Secured` or `@PermitAll`:
/// both apply.
@Service()
@PreAuthorize("hasRole('ADMIN')")
class Mixed {
  @Secured(['ROLE_AUDITOR'])
  String audited() => 'audited';

  @PermitAll()
  String open() => 'open';

  String plain() => 'plain';
}

/// The annotation of a superclass, for the methods of a subclass bean.
@RolesAllowed(['ADMIN'])
abstract class GuardedBase {
  String guarded() => 'guarded';
}

@Service()
class Archive extends GuardedBase {
  String browse() => 'browse';
}
