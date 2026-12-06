import 'package:debug_tour/src/notes/notes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';

/// `/`: the notes, a button that adds one and the way to the assistant.
/// The debug panel opens over it with ⌘⇧D (Ctrl+Shift+D), the console with
/// the key left of `1`.
@ScreenRoute('/', title: 'Notes')
class NotesPage extends SpringStatelessWidget<(Notes,)> {
  /// The page.
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (notes,) = beans;
    return Scaffold(
      appBar: AppBar(title: Text('Notes (${notes.count})')),
      body: ListView(
        children: [
          for (final note in notes.all) ListTile(title: Text(note.text)),
        ],
      ),
      persistentFooterButtons: [
        TextButton(
          onPressed: () => context.route.push<void>('/assistant'),
          child: const Text('Assistant'),
        ),
        FilledButton(
          onPressed: () => notes.add('Note ${notes.count + 1}'),
          child: const Text('Add a note'),
        ),
      ],
    );
  }
}
