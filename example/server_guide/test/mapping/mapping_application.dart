// The application test/mapping_class_test.dart starts: the bookstore of
// lib/ with the mappers of test/mapping/app/ (a scan root of its own, whose
// module it imports). The generator writes
// test/spring_gen/mapping/mapping_application.spring.dart.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../spring_gen/mapping/mapping_application.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
