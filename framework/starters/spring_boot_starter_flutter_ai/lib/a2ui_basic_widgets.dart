/// The widgets A2UI's basic catalog is drawn with (`A2uiMaterialWidgets`),
/// for an `A2uiCatalog` built in code; the `a2uiCatalog` bean has them
/// already.
///
/// ```dart
/// import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
/// import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
///
/// A2uiCatalog weatherCatalog(
///   List<A2uiComponent<Object>> components,
///   ObjectMapper mapper,
/// ) => A2uiCatalog(
///   components,
///   mapper,
///   basicWidgets: const A2uiMaterialWidgets(),
/// );
/// ```
///
/// A library apart from the starter's main one: these widgets bring the
/// `video_player` plugin, which has no Windows and no Linux, and pub.dev
/// lists a package for the platforms of all its main library imports.
library;

export 'src/a2ui_material_widgets.dart';
