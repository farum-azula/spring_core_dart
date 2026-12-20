// Messaging in a Spring Boot application: the @MessageMapping methods of a
// @Controller take the messages of a channel; a template sends to them by
// destination, JSON through the ObjectMapper, and waits for the replies of
// the @SendTo() ones. Streams go both ways: a handler takes a
// Stream<Note> and answers with an async* stream, element by element. The
// generator writes the application (example.spring.dart, from
// `dart run build_runner build`).
//
//   dart run example/example.dart

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'spring_gen/example.spring.dart';
import 'spring_gen/log.spring.dart';

/// A note, read from and written to JSON by the ObjectMapper.
@Introspected()
class Note {
  const Note({required this.id, required this.text});
  final int id;
  final String text;
}

/// The notes: `notes/add` keeps one and tells `notes/added` of it;
/// `notes/import` does so for each note of a stream as it comes;
/// `notes/{id}` answers a request with the note, `notes/all` with every
/// note one by one.
@Controller()
class Notes {
  final _notes = <int, Note>{};

  @MessageMapping('notes/add')
  @SendTo(['notes/added'])
  Note add(@Payload() Note note) {
    _notes[note.id] = note;
    return note;
  }

  @MessageMapping('notes/import')
  @SendTo(['notes/added'])
  Stream<Note> addAll(@Payload() Stream<Note> notes) async* {
    await for (final note in notes) {
      _notes[note.id] = note;
      yield note;
    }
  }

  @MessageMapping('notes/{id}')
  @SendTo()
  Note? find(@DestinationVariable() int id) => _notes[id];

  @MessageMapping('notes/all')
  @SendTo()
  Stream<Note> all() => Stream.fromIterable([..._notes.values]);
}

/// Hears of each note added; `@Log` gives it the `log` getter.
@Controller()
@Log(topic: 'example')
class NotesFeed {
  final added = <String>[];

  @MessageMapping('notes/added')
  void onAdded(@Payload() Note note) {
    added.add(note.text);
    log.info('added: ${note.text}');
  }
}

/// The channel, the template that sends through it, and the handler of the
/// controllers' methods subscribed to it. A protocol's starter (Telegram's
/// bot) declares its own; an application declares these for in-process
/// messages.
@Configuration()
class MessagingConfiguration {
  @Bean()
  ExecutorSubscribableChannel notesChannel() =>
      ExecutorSubscribableChannel(name: 'notes');

  @Bean()
  GenericMessagingTemplate messagingTemplate(
    ExecutorSubscribableChannel notesChannel,
    ObjectMapper objectMapper,
  ) => GenericMessagingTemplate.toChannel(
    notesChannel,
    messageConverter: JsonMessageConverter(objectMapper),
  );

  @Bean()
  MethodMessageHandler messageHandler(
    ListableBeanFactory beanFactory,
    ExecutorSubscribableChannel notesChannel,
    GenericMessagingTemplate messagingTemplate,
  ) {
    final handler = MethodMessageHandler(
      beanFactory: beanFactory,
      messagingTemplate: messagingTemplate,
      messageConverter: messagingTemplate.messageConverter,
    );
    notesChannel.subscribe(handler);
    return handler;
  }
}

/// Adds a note once the application has started and asks for it back,
/// then imports a stream of notes and lists them all as they come.
@Component()
@Log(topic: 'example')
class NotesTour implements CommandLineRunner {
  NotesTour(this.messagingTemplate);

  final GenericMessagingTemplate messagingTemplate;

  @override
  Future<void> run(List<String> args) async {
    await messagingTemplate.convertAndSend(
      'notes/add',
      const Note(id: 7, text: 'milk'),
    );
    final note = await messagingTemplate.convertSendAndReceive<Note>(
      'notes/7',
      null,
    );
    log.info('found: ${note?.text}'); // found: milk
    await messagingTemplate.convertAndSend(
      'notes/import',
      Stream.fromIterable(const [
        Note(id: 8, text: 'bread'),
        Note(id: 9, text: 'tea'),
      ]),
    );
    final notes = messagingTemplate.convertSendAndReceiveStream<Note>(
      'notes/all',
      null,
    );
    await for (final listed in notes) {
      log.info('listed: ${listed.text}'); // milk, bread, tea
    }
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  await context.closeAsync();
}
