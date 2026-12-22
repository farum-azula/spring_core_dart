# spring_boot_starter_flutter_scene: example

A Flutter app with a 3D scene among its widgets.
[`example.dart`](example.dart) is the whole app; the generator writes
`spring_gen/example.spring.dart` (`dart run build_runner build`).

- `Showroom` shows the model `crate` in a scene of its own
  (`SpringSceneView.declarative` with `SpringSceneModel('crate')`), and
  under it what the scenes are doing, in words (`SceneStatus`).
- `LoadedModels` hears each model that finished loading: every step of
  the scenes' start is an application event (`@EventListener`).
- `lib/resources/application.properties` names the model
  (`spring.flutter.scene.models.crate.location`, pinned by its `sha256`)
  and sets the ceiling on frames.

A starter has no assets of its own, so the example reads the model from
the repository's `example/scene` on GitHub. In an app the file is
usually an asset, which the build checks is there and declared:

```yaml
dependencies:
  spring_boot_starter_flutter_scene: ^0.12.4

flutter:
  assets:
    - assets/models/
```

```properties
spring.flutter.scene.models.crate.location=asset:assets/models/crate.glb
```

Where scenes do not draw (`spring.flutter.scene.enabled=false`, a browser
without WebGL2) the same app shows the placeholder and no status: its
code has no branch for it.

A whole app to run, with the application's scene, a scene behind a widget
and the scenes' debug tab, is
[`example/scene`](https://github.com/farum-azula/spring_core_dart/tree/main/example/scene)
of the repository.
