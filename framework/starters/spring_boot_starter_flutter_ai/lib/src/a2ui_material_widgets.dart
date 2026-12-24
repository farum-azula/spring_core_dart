import 'package:a2ui_flutter/a2ui_flutter.dart' show ComponentWidgetBuilder;
import 'package:a2ui_flutter/basic_catalog.dart' show BasicComponents;
import 'package:spring_boot_starter_flutter_ai/src/a2ui_basic_widgets.dart';

/// The basic catalog's widgets of A2UI's Flutter package, drawn with
/// Material: the starter's `a2uiBasicWidgets` bean.
///
/// Its `Video` and `AudioPlayer` play through the `video_player` plugin: on
/// Android, iOS, macOS and the web. On Windows and Linux, which it has no
/// player for, they draw their fallback, the sign of a media that cannot
/// be played; an application that adds a player for them (a package that
/// registers itself as the plugin's implementation) plays there too.
final class A2uiMaterialWidgets implements A2uiBasicWidgets {
  /// The widgets of A2UI's Flutter package.
  const A2uiMaterialWidgets();

  @override
  Map<String, ComponentWidgetBuilder> get builders => {
    for (final component in BasicComponents.all)
      component.name: component.builder,
  };
}
