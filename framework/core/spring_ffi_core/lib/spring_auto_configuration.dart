/// The package's auto-configuration. Applications never import it: the
/// generator finds this file in every dependency and adds its module to
/// the generated application, which is what makes the dependency alone
/// enough. A test that builds a context by hand can name it.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/config/config.dart';
import 'package:spring_ffi_core/src/ffi_auto_configuration.dart';

/// The compiled modules of `spring.ffi.modules`, `FfiTemplate` and the
/// `spring.ffi.*` properties. `spring.ffi.enabled: false` leaves the
/// module out of the build, so the package's code is in no build that
/// turns it off.
@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'spring.ffi.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springFfiCoreAutoConfiguration = BeanModule(
  'springFfiCoreAutoConfiguration',
  [...ffiAutoConfiguration],
  imports: [ffiProperties],
);
