import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';
import 'package:telegram_notes_app/spring_gen/main.spring.dart'
    show MainButton, MiniAppButtons;
import 'package:telegram_notes_app/src/notes/note.dart';
import 'package:telegram_notes_app/src/notes/notes_api.dart';

/// The beans of [NotesPage].
typedef NotesPageBeans = (NotesApi,);

/// The app's one screen: the user's notes, a field to add one (Telegram's
/// main button adds it), a tick to mark one done and a button to delete
/// it. Every change goes to the server, and the list is what it answers.
@ScreenRoute('/', title: 'Notes')
class NotesPage extends SpringStatefulWidget<NotesPageBeans> {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends SpringState<NotesPage, NotesPageBeans> {
  final _text = TextEditingController();
  var _notes = <Note>[];
  var _busy = false;

  NotesApi get _api => beans.$1;

  @override
  void initState() {
    super.initState();
    _run(() async => _notes = await _api.mine());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  // Runs a call to the server; what fails is shown, not thrown.
  Future<void> _run(Future<void> Function() call) async {
    setState(() => _busy = true);
    try {
      await call();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Not saved: ${error.runtimeType}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _add() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      return;
    }
    _text.clear();
    await _run(() async {
      final note = await _api.add(NewNote(text));
      _notes = [..._notes, note];
    });
  }

  Future<void> _toggle(Note note) => _run(() async {
    final changed = await _api.done(note.id);
    _notes = [
      for (final each in _notes) each.id == changed.id ? changed : each,
    ];
  });

  Future<void> _delete(Note note) => _run(() async {
    await _api.delete(note.id);
    _notes = [
      for (final each in _notes)
        if (each.id != note.id) each,
    ];
  });

  @override
  Widget build(BuildContext context) => MiniAppButtons(
    main: MainButton('Add', onPressed: _add, progress: _busy),
    child: Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _text,
              decoration: const InputDecoration(hintText: 'A new note'),
              onSubmitted: (_) => _add(),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                for (final note in _notes)
                  ListTile(
                    leading: Checkbox(
                      value: note.done,
                      onChanged: (_) => _toggle(note),
                    ),
                    title: Text(note.text),
                    trailing: IconButton(
                      onPressed: () => _delete(note),
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
