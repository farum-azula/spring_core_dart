// A tour of spring_core_dart in a Spring Boot application: beans are
// annotated classes, dependencies come through constructors, settings
// through @Value, events through @EventListener, and a @Mapper's class is
// written by the build. The generator writes the bean definitions and the
// mappers (main.spring.dart) and the loggers of @Log (log.spring.dart), from
// `dart run build_runner build`.
//
//   dart run example/main.dart
//   dart run example/main.dart '--greeting.punctuation=?'

import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/log.spring.dart';
import 'spring_gen/main.spring.dart';

/// Several implementations can stand behind one interface.
abstract interface class Greeter {
  String greet(String name);
}

@Component()
class EnglishGreeter implements Greeter {
  /// A setting, with its default after the colon.
  EnglishGreeter(@Value(r'${greeting.punctuation:!}') this.punctuation);

  final String punctuation;

  @override
  String greet(String name) => 'Hello, $name$punctuation';
}

/// An application event: any object.
class UserRegistered {
  const UserRegistered(this.name);

  final String name;
}

@Service()
class Registration {
  Registration(this.greeter, this.events);

  final Greeter greeter;
  final ApplicationEventPublisher events;

  String register(String name) {
    events.publishEvent(UserRegistered(name));
    return greeter.greet(name);
  }
}

/// `@Log` gives a class a `log` getter, like Lombok's `@Slf4j`.
@Component()
@Log(topic: 'tour')
class WelcomeMail {
  @EventListener()
  void onRegistered(UserRegistered event) =>
      log.info('event: ${event.name} registered');
}

/// A note, and the view of it a client reads.
class Note {
  const Note(this.title, {this.body});

  final String title;
  final String? body;
}

class NoteView {
  const NoteView(this.title, this.summary);

  final String title;
  final String summary;
}

/// The build writes the class of a `@Mapper` (a bean); each method is also
/// a converter of the context's `ConversionService`.
@Mapper()
abstract class NoteMapper {
  @PropertyMapping(
    target: 'summary',
    source: 'body',
    defaultExpression: "#note.title + ' (no body)'",
  )
  NoteView toView(Note note);
}

@Component()
@Log(topic: 'tour')
class Tour implements CommandLineRunner {
  Tour(this.registration, this.notes, @Value('#{2 * 21}') this.answer);

  final Registration registration;
  final NoteMapper notes;

  /// A SpEL expression, evaluated once.
  final int answer;

  @override
  void run(List<String> args) {
    log
      ..info(registration.register('Ada'))
      ..info('answer: $answer')
      ..info('note: ${notes.toView(const Note('Groceries')).summary}');
  }
}

@SpringBootApplication()
void main(List<String> args) => springApplication.run(args);
