// The application of the differential test of compiled and interpreted
// expressions: its beans and proxies are written by the generator into
// test/spring_gen/differential/ (dart run build_runner build).
import 'package:spring_security_core/spring_security_core.dart';

import '../spring_gen/differential/app.spring.dart';

@ComponentScan()
final BeanModule differentialBeans = $differentialBeans;
