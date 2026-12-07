# Scene Showcase

3D scenes among Flutter widgets with
[`spring_boot_starter_flutter_scene`](../../framework/starters/flutter/spring_boot_starter_flutter_scene):
everything is set up in `lib/resources/application.yml`.

## What it shows

| Where | What |
|---|---|
| `lib/resources/application.yml` | `spring.flutter.scene.*`: the frame ceiling, the engine started with the splash, the model `crate`, the application's scene and its camera, the scenes' debug tab in every build; the isolation headers of the dev server |
| `lib/src/backdrop.dart` | the application's scene under the page: a `SceneCustomizer` bean adds three clones of the model, each turned by a component; the models come through an `ObjectProvider`, so the app also starts with scenes turned off |
| `lib/src/showroom.dart` | `SpringSceneView.declarative` with `SpringSceneModel('crate')`, and its placeholder |
| `lib/src/plate_card.dart` | `SceneBackdrop`: a mesh of the widget's own size behind it, laid out by its pixels, leaning after the pointer; a colour of the app as linear light |
| `lib/src/showcase_page.dart` | the status line (`SceneStatus`), a page with no background of its own |
| `lib/resources/messages.properties` | the steps of the start in the app's own words |
| `assets/models/crate.glb` | the model: a cube with one material |
| `android/`, `ios/`, `macos/`, `linux/`, `windows/` | Flutter GPU turned on for the platform (the one line the engine needs there; the starter's README has the table) |
| `integration_test/scenes_test.dart` | on a device, where there is a GPU: the engine starts, the model loads, each scene draws frames with draw calls |

## In code

The properties say what exists: the models, the render mode, the frame
ceiling, the application's scene. Code uses what they make. A model is
declared in the properties only: the `sceneModels` bean is made from
`spring.flutter.scene.models.*`, and no API adds a model in code. The
render mode, `preload`, `enabled` and the debug tab are properties only
too.

**A view, set up on the widget.** `SpringSceneView.declarative` takes
the camera and a frame rate of its own, under the properties'
`max-frame-rate` (it can ask for fewer frames, never more).
`SpringSceneModel('crate')` puts the model of the properties into it:

```dart
SpringSceneView.declarative(
  name: 'showroom',
  camera: PerspectiveCamera(
    position: Vector3(0, 1.1, -2.6),
    target: Vector3.zero(),
  ),
  maxFrameRate: 15,
  placeholder: const Text('The crate (no 3D here)'),
  children: [
    SpringSceneModel('crate', components: [Spin(turnsPerSecond: 0.15)]),
  ],
)
```

`SpringSceneView(camera: ...)` shows the application's scene through a
camera of its own, instead of `spring.flutter.scene.app.camera`.

**A model from a bean.** `SceneModels` gives a model by name to code that
is not a scene widget: to load it at a moment of your choosing, or to put
clones of it into a scene yourself, as `Backdrop` does. Take it through
an `ObjectProvider`, since no scene bean exists with `enabled: false`:

```dart
@Component()
@Log()
class Crates {
  Crates(this.models);

  final ObjectProvider<SceneModels> models;

  Future<void> load() async {
    final crate = models.getIfAvailable()?['crate'];
    if (crate == null) {
      log.info('scenes are turned off');
      return;
    }
    await crate.load();
    log.info('crate: ${crate.state.name}');
  }
}
```

`load()` loads the model once and gives the template; `clone()` of it is
a node to add to a scene (`Scene.add`).

## Run

```bash
flutter pub get
dart run build_runner build
flutter run -d chrome          # http://localhost:5075/
flutter run -d macos           # or another device
flutter test                   # the page with placeholders (a test has no GPU)
flutter test integration_test -d macos   # the scenes drawing
```

The debug panel opens with ⌘⇧D (Ctrl+Shift+D) or the link on the page;
its "Scenes" tab has every scene and model by name.

To see the other modes, change `spring.flutter.scene.render` to `still`
(one frame that stands) or `off`, or set `spring.flutter.scene.enabled:
false` (no scene bean, placeholders only), and run `build_runner` again.

The app has no hook of its own, so the engine compiles its whole shader
bundle at the start (about 0.35 s here): the model's material is lit.
See "The engine's shaders" in the starter's README.
