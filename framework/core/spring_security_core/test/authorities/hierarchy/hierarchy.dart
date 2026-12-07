// The application of authorities_app_test.dart with the default role
// prefix and a role hierarchy that gives permissions that are no roles.
import 'package:spring_security_core/spring_security_core.dart';

import '../../spring_gen/authorities/hierarchy/hierarchy.spring.dart';

@ComponentScan()
final BeanModule hierarchyBeans = $hierarchyBeans;

@Configuration()
class HierarchyConfig {
  @Bean()
  RoleHierarchy roleHierarchy() => RoleHierarchyImpl.fromHierarchy('''
    ROLE_ADMIN > ROLE_EDITOR
    ROLE_EDITOR > ROLE_READER > books:read
    ROLE_ADMIN > books:write
  ''');
}
