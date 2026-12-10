// The application of the SpEL benchmark: its beans and proxies are written
// by the generator into test/spring_gen/benchmark/ (dart run build_runner
// build).
import 'package:spring_security_core/spring_security_core.dart';

import '../spring_gen/benchmark/app.spring.dart';

@ComponentScan()
final BeanModule benchmarkBeans = $benchmarkBeans;
