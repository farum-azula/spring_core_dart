// The application of authorities_app_test.dart whose roles have no prefix
// (GrantedAuthorityDefaults('')).
import 'package:spring_security_core/spring_security_core.dart';

import '../../spring_gen/authorities/no_prefix/no_prefix.spring.dart';

@ComponentScan()
final BeanModule noPrefixBeans = $noPrefixBeans;

@Configuration()
class NoPrefixConfig {
  @Bean()
  GrantedAuthorityDefaults authorityDefaults() =>
      const GrantedAuthorityDefaults('');
}

@Service()
class Plain {
  @PreAuthorize("hasRole('ADMIN')")
  String role() => 'role';

  @PreAuthorize("hasRole('ROLE_ADMIN')")
  String rolePrefixed() => 'rolePrefixed';

  @PreAuthorize("hasAnyRole('AUDITOR', 'ADMIN')")
  String anyRole() => 'anyRole';

  @PreAuthorize("hasAllRoles('ADMIN', 'AUDITOR')")
  String allRoles() => 'allRoles';

  @RolesAllowed(['ADMIN'])
  String allowed() => 'allowed';

  @Secured(['ADMIN'])
  String secured() => 'secured';
}
