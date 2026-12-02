// The application of sequence_test.dart: ids from a database sequence,
// one sequence shared by two entities, a non-nullable int id (0: none
// yet).
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../../spring_gen/ids/sequence_app/sequence_app.spring.dart';

@Table('tickets')
class Ticket {
  Ticket({required this.subject, this.id});

  @Id()
  @Sequence('ticket_seq')
  int? id;

  String subject;
}

/// A task: its id comes from the tickets' sequence; 0 is no id yet.
@Table('tasks')
class Task {
  Task({required this.title, this.id = 0});

  @Id()
  @Sequence('ticket_seq')
  int id;

  String title;
}

abstract interface class TicketRepository
    implements ListCrudRepository<Ticket, int> {}

abstract interface class TaskRepository
    implements ListCrudRepository<Task, int> {}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  context.close();
}
