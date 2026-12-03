// The notes Mini App's screen over a server played in memory: the
// user's notes listed, one added, ticked and deleted, each change sent
// to the server and the list what it answers.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_material/spring_boot_starter_flutter_material.dart';
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart'
    show springBootStarterTelegramMiniAppClientAutoConfiguration;
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart'
    show MiniAppEvents, MiniAppThemeParams, TelegramWebApp;
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show BeanOverride, BeanOverrideProcessor;
import 'package:telegram_notes_app/spring_gen/main.spring.dart';
import 'package:telegram_notes_app/src/notes/note.dart';
import 'package:telegram_notes_app/src/notes/notes_api.dart';
import 'package:telegram_notes_app/src/notes/notes_page.dart';

/// The bot's server, its notes in memory.
final class _Server implements NotesApi {
  final notes = <Note>[Note(1, 'milk', false)];
  final calls = <String>[];
  var _next = 2;

  @override
  Future<List<Note>> mine() async {
    calls.add('mine');
    return [...notes];
  }

  @override
  Future<Note> add(NewNote note) async {
    calls.add('add ${note.text}');
    final added = Note(_next++, note.text, false);
    notes.add(added);
    return added;
  }

  @override
  Future<Note> done(int id) async {
    calls.add('done $id');
    final index = notes.indexWhere((note) => note.id == id);
    final changed = Note(id, notes[index].text, !notes[index].done);
    notes[index] = changed;
    return changed;
  }

  @override
  Future<void> delete(int id) async {
    calls.add('delete $id');
    notes.removeWhere((note) => note.id == id);
  }
}

// The app as `flutter run` starts it, its server played by [server];
// with [telegram], inside Telegram: the Mini App's client module (a web
// build's, left out of a test on the VM) over Telegram's fake bridge.
SpringApplication _application(
  _Server server, {
  FakeTelegramWebApp? telegram,
}) {
  final app = springApplication;
  return SpringApplication(
    app.modules,
    autoConfigurations: [
      ...app.autoConfigurations,
      if (telegram != null)
        springBootStarterTelegramMiniAppClientAutoConfiguration,
    ],
    autoConfigurationMetadata: app.autoConfigurationMetadata,
    fingerprint: app.fingerprint,
    defaultProperties: const {'spring.flutter.theme.remember': 'false'},
    initializers: [
      ...app.initializers,
      ApplicationContextInitializer.of(
        (context) => context.addBeanFactoryPostProcessor(
          BeanOverrideProcessor([
            BeanOverride<NotesApi>(server),
            if (telegram != null) BeanOverride<TelegramWebApp>(telegram),
          ]),
        ),
      ),
    ],
  );
}

Future<void> _start(
  WidgetTester tester,
  _Server server, {
  FakeTelegramWebApp? telegram,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844) * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SpringApplicationWidget(
      application: () => _application(server, telegram: telegram),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets("the user's notes: add, tick, delete", (tester) async {
    final server = _Server();
    await _start(tester, server);

    expect(find.byType(NotesPage), findsOneWidget);
    expect(find.text('milk'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bread');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settle(tester);
    expect(find.text('bread'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await _settle(tester);
    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isTrue);

    await tester.tap(find.byTooltip('Delete').first);
    await _settle(tester);
    expect(find.text('milk'), findsNothing);
    expect(server.calls, ['mine', 'add bread', 'done 1', 'delete 1']);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  testWidgets("in Telegram: ready after the first frame, the main button "
      "adds, Telegram's theme", (tester) async {
    final server = _Server();
    final telegram = FakeTelegramWebApp(
      initData: 'query_id=1&hash=x',
      themeParams: MiniAppThemeParams.fromMap(const {
        'bg_color': '#18222d',
        'text_color': '#ffffff',
        'button_color': '#2ea6ff',
        'button_text_color': '#ffffff',
      }),
    );
    await _start(tester, server, telegram: telegram);

    final methods = telegram.methods;
    expect(methods.indexOf('expand'), lessThan(methods.indexOf('ready')));
    expect(
      methods.indexOf('disableVerticalSwipes'),
      lessThan(methods.indexOf('ready')),
    );
    expect(telegram.mainButton.isVisible, isTrue);
    expect(telegram.mainButton.text, 'Add');

    await tester.enterText(find.byType(TextField), 'tea');
    await telegram.mainButton.click();
    await _settle(tester);
    expect(server.calls, contains('add tea'));
    expect(find.text('tea'), findsOneWidget);

    expect(methods, contains('setBackgroundColor'));

    await telegram.emit(MiniAppEvents.themeChanged);
    await _settle(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
