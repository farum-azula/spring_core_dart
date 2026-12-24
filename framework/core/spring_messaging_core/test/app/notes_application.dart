import 'package:spring_boot_dart/spring_boot_dart.dart';

import '../spring_gen/app/notes_application.spring.dart';

/// The application the tests send messages to: the controllers of this
/// directory, each with the handlers one test class asks about.
@SpringBootApplication()
void main(List<String> args) => runApplication(args);
