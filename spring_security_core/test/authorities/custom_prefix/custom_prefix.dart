// The application of authorities_app_test.dart whose roles start with
// GROUP_ (GrantedAuthorityDefaults('GROUP_')), with a role hierarchy built
// by the builder with the same prefix.
import 'package:spring_security_core/spring_security_core.dart';

import '../../spring_gen/authorities/custom_prefix/custom_prefix.spring.dart';

@ComponentScan()
final BeanModule customPrefixBeans = $customPrefixBeans;

@Configuration()
class GroupConfig {
  @Bean()
  GrantedAuthorityDefaults authorityDefaults() =>
      const GrantedAuthorityDefaults('GROUP_');

  @Bean()
  RoleHierarchy roleHierarchy() => RoleHierarchyImpl.withRolePrefix(
    'GROUP_',
  ).role('ADMIN').implies(['MEMBER']).build();
}

@Service()
class Groups {
  @PreAuthorize("hasRole('MEMBER')")
  String member() => 'member';

  @PreAuthorize("hasRole('GROUP_MEMBER')")
  String prefixed() => 'prefixed';

  @PreAuthorize("hasRole('ROLE_MEMBER')")
  String rolePrefixed() => 'rolePrefixed';

  @PreAuthorize("hasAnyRole('NOBODY', 'MEMBER')")
  String anyRole() => 'anyRole';

  @PreAuthorize("hasAllRoles('ADMIN', 'MEMBER')")
  String allRoles() => 'allRoles';

  @RolesAllowed(['MEMBER'])
  String allowed() => 'allowed';
}
