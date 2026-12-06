import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// A note: one row of `notes`. The generator describes it for the
/// repository (an `EntityIntrospections` bean of the application's).
@Table('notes')
class Note {
  /// A note of [text]; [id] is given by the database when it is saved.
  Note({this.id, required this.text});

  /// The row's id, `null` until saved.
  @Id()
  int? id;

  /// What the note says.
  String text;
}
