// Every debug tool of an app with every Flutter-side starter, opened one by
// one: each tab of the debug panel in each debug theme, the Graph tab with
// every option of its layers (the framework's beans too), and every
// overlay (the console with all its panes, the frame meter). Any Flutter
// error fails the test, naming the tab and the theme.
//
// The tabs, the themes, the overlays and the graph's options are read
// from the running app, never listed here: a tab a starter adds is opened
// too.
//
// Widget tests have no declarative form (a @SpringBootTest class takes no
// WidgetTester): the walk starts the app with springBootTest(...); the
// @SpringBootTest class checks the beans behind the walk.
import 'package:debug_tour/spring_gen/main.spring.dart';
import 'package:debug_tour/src/assistant/assistant.dart';
import 'package:debug_tour/src/notes/notes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show EntityIntrospections;
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';
import 'package:spring_boot_starter_flutter_signals/spring_boot_starter_flutter_signals.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'spring_gen/debug_tour.test.spring.dart';

/// The notes in memory: one connection to an in-memory SQLite database.
const inMemoryNotes = <String, Object?>{
  'spring.datasource.url': 'sqlite::memory:',
  'spring.datasource.pool.max-size': 1,
};

/// The beans the walk reads, with the app's configuration in effect: every
/// tab whose switch application.yml turns on, the themes, the console's
/// panes and segments, and the bean graph's groups.
@SpringBootTest(properties: inMemoryNotes)
class DebugBeansTest {
  /// No model server: a scripted model.
  @TestBean()
  final ChatModel model = MockChatModel();

  @Autowired()
  late DebugPanelCustomizer panel;

  @Autowired()
  late DebugThemes themes;

  @Autowired()
  late DebugConsole console;

  @Autowired()
  late DebugBeanGraph graph;

  @Test()
  void everyTabThePropertiesTurnOnIsInThePanel() {
    final sections = panel.sections;
    for (final type in {
      DebugGraphSection,
      DebugNetworkSection,
      DebugIsolatesSection,
      DebugTimelineSection,
      DebugFlutterToolsSection,
      DebugConsoleSection,
      SignalsDebugSection,
    }) {
      expect(
        sections.where((section) => section.runtimeType == type),
        hasLength(1),
        reason: '$type',
      );
    }
    expect({
      for (final section in sections) section.title,
    }, hasLength(sections.length));
  }

  @Test()
  void theBuiltInThemeAndTheDeclaredOne() {
    expect(themes.names, containsAll(['default', 'paper']));
  }

  @Test()
  void theConsoleHasEveryPaneAndSegmentOfItsStarters() {
    expect(
      console.namedPanes.keys,
      containsAll(['logs', 'commands', 'network', 'graph', 'signals']),
    );
    expect(
      console.namedSegments.keys,
      containsAll(['fps', 'signals', 'isolates', 'timeline', 'net']),
    );
  }

  @Test()
  void everyBeanOfTheGraphHasAGroupWithAndWithoutTheFramework() {
    for (final framework in [false, true]) {
      graph.includeFramework = framework;
      final snapshot = graph.snapshot;
      expect(snapshot.includesFramework, framework);
      expect(snapshot.beans, isNotEmpty);
      for (final bean in snapshot.beans) {
        expect(bean.module, isNotEmpty, reason: bean.name);
      }
    }
    graph.includeFramework = false;
  }

  /// The bean the generator writes for the entities is the application's,
  /// though its source names no file
  /// (`package:spring_boot_starter_data#EntityIntrospections`): it is
  /// grouped under that package.
  @Test()
  void theEntitiesBeanIsTheApplicationsInItsPackagesGroup() {
    final names = graph.context.getBeanNamesForType(EntityIntrospections);
    expect(names, isNotEmpty);
    for (final name in names) {
      final origin = graph.modules.originOf(name, null);
      expect(origin.application, isTrue, reason: name);
      expect(origin.module, 'spring_boot_starter_data', reason: name);
    }
  }
}

void main() {
  runSpringTests();

  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    properties: inMemoryNotes,
    overrides: [BeanOverride<ChatModel>(model)],
  );

  setUp(() {
    app.markDirty(); // a fresh context, debug tools as configured
    model.reset();
  });

  testWidgets('every tab in every debug theme, the graph with every option '
      'and every overlay, on a wide screen: no Flutter error', (tester) async {
    final tour = _Tour(tester, app.context);
    await tour.start(const Size(1280, 800));
    await tour.useTheApp(model);
    await tour.showEveryOverlay();
    await tour.openThePanel();
    for (final theme in tour.themes.names) {
      await tour.step('the debug theme $theme', () async {
        tour.themes.select(theme);
        await tour.frames();
      });
      await tour.walkTheTabs('theme $theme');
    }
    await tour.turnOnEveryGraphOption();
    await tour.walkTheTabs('every graph option on');
    await tour.finish();
  });

  testWidgets('every tab on a phone, where the menu is a drawer: no Flutter '
      'error', (tester) async {
    final tour = _Tour(tester, app.context);
    await tour.start(const Size(390, 844));
    await tour.useTheApp(model);
    await tour.showEveryOverlay();
    await tour.openThePanel();
    await tour.walkTheTabs('a phone');
    await tour.finish();
  });
}

/// The walk through the debug tools of the running app [context].
final class _Tour {
  _Tour(this.tester, this.context);

  final WidgetTester tester;
  final ConfigurableApplicationContext context;

  DebugPanel get panel => context.getBean<DebugPanel>();

  /// The panel's tabs, in its order: what `DebugPanel.tab` indexes.
  List<DebugPanelSection> get sections =>
      context.getBean<DebugPanelCustomizer>().sections;

  DebugThemes get themes => context.getBean<DebugThemes>();

  /// Runs [action] (which pumps), then fails on any Flutter error it
  /// caused, with [where] it happened. FlutterError.onError is the test's
  /// own again before anything is expected.
  Future<void> step(String where, Future<void> Function() action) async {
    final reported = <FlutterErrorDetails>[];
    final testHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      reported.add(details);
      testHandler?.call(details);
    };
    try {
      await action();
    } finally {
      FlutterError.onError = testHandler;
    }
    final exception = tester.takeException();
    expect(
      [for (final details in reported) _describe(details)],
      isEmpty,
      reason: where,
    );
    expect(exception, isNull, reason: where);
  }

  /// A frame, then time enough for what reads once a second.
  Future<void> frames() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
  }

  /// Shows the app on a [size] screen.
  Future<void> start(Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await step('the start', () async {
      await tester.pumpWidget(
        SpringScope(applicationContext: context, child: const SpringApp()),
      );
      await frames();
    });
  }

  /// A note saved, the assistant's screen over the notes, a question asked:
  /// the data, the route and the AI beans have something to show.
  Future<void> useTheApp(MockChatModel model) async {
    await step('a note saved', () async {
      await tester.runAsync(() => context.getBean<Notes>().add('First note'));
      await frames();
    });
    await step("the assistant's screen", () async {
      await context.getBean<RouteTemplate>().go('/assistant');
      await frames();
    });
    await step('a question to the assistant', () async {
      model.respondStream(['Here is ', 'your note.']);
      context.getBean<Assistant>().conversation.send('Show my first note');
      await frames();
    });
  }

  /// Every debug overlay shown, the console with every pane and segment,
  /// in each way it takes the pointer, the frame meter on.
  Future<void> showEveryOverlay() async {
    final console = context.getBean<DebugConsole>();
    await step('every overlay', () async {
      for (final overlay in context.getBeansOfType<DebugOverlay>().values) {
        overlay.shown = true;
      }
      console.shown = true;
      for (final pane in console.namedPanes.keys) {
        console.showPane(pane);
      }
      for (final segment in console.namedSegments.keys) {
        console.showSegment(segment);
      }
      context.getBean<DebugFrameMeter>().on = true;
      await frames();
    });
    for (final interaction in DebugConsoleInteraction.values) {
      await step('the console, ${interaction.name}', () async {
        console.interaction = interaction;
        await frames();
      });
    }
    for (final theme in themes.names) {
      await step('every overlay in the debug theme $theme', () async {
        themes.select(theme);
        await frames();
      });
    }
    themes.select(themes.names.first);
  }

  Future<void> openThePanel() => step('the panel opened', () async {
    if (!panel.isOpen) {
      panel.toggle();
    }
    await frames();
  });

  /// Each tab of the panel in turn.
  Future<void> walkTheTabs(String where) async {
    final tabs = sections;
    expect(tabs, isNotEmpty);
    for (final (index, section) in tabs.indexed) {
      await step('$where: the tab ${section.title}', () async {
        panel.tab = index;
        await frames();
      });
    }
  }

  /// Every option of every graph layer on (the beans layer's `framework`
  /// among them), each of their choices taken in turn on the Graph tab,
  /// and the graph of every node, not only those on screen.
  Future<void> turnOnEveryGraphOption() async {
    final layers = context.getBeansOfType<DebugGraphLayer>().values.toList();
    expect(layers, isNotEmpty);
    final graphTabs = [
      for (final (index, section) in sections.indexed)
        if (section is DebugGraphSection) (index, section),
    ];
    expect(graphTabs, isNotEmpty);
    for (final (index, section) in graphTabs) {
      section.memory.settings =
          (section.memory.settings ?? const DebugGraphSettings()).copyWith(
            scope: DebugGraphScope.all,
          );
      // Away and back: the view takes the settings when it opens.
      panel.tab = index == 0 ? 1 : 0;
      await step('the tab ${section.title}, every node', () async {
        panel.tab = index;
        await frames();
      });
      for (final layer in layers) {
        for (final option in layer.options) {
          await step('the graph, ${layer.title}: ${option.label} on', () async {
            if (!option.value) {
              option.onChanged(true);
            }
            await frames();
          });
        }
        for (final choice in layer.choices) {
          for (final value in choice.choices) {
            await step(
              'the graph, ${layer.title}: ${choice.label} $value',
              () async {
                if (value != choice.value) {
                  choice.onChanged(value);
                }
                await frames();
              },
            );
          }
        }
      }
    }
  }

  /// Everything closed and the app taken down, so that nothing the tools
  /// started is left running: what reads the engine's loads stops 30
  /// seconds after its last reader, and the isolates' sampler a while after
  /// by a clock of its own, which the test's time does not move (it is
  /// stopped here).
  Future<void> finish() => step('the end', () async {
    panel.close();
    for (final overlay in context.getBeansOfType<DebugOverlay>().values) {
      overlay.shown = false;
    }
    context.getBean<DebugFrameMeter>().on = false;
    themes.select(themes.names.first);
    await frames();
    for (final sampler in context.getBeansOfType<IsolateLoadSampler>().values) {
      sampler.stop();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 40));
  });
}

/// A reported error as Flutter prints it (the widget that caused it, the
/// render object), cut after its first lines, and the top of its stack.
String _describe(FlutterErrorDetails details) {
  String head(Object? text, int lines) =>
      '$text'.split('\n').take(lines).join('\n');
  return [
    head(details, 40),
    if (details.stack != null) head(details.stack, 16),
  ].join('\n');
}
