import 'package:a2ui_flutter/a2ui_flutter.dart' show ComponentWidgetBuilder;

/// The widgets of A2UI's basic catalog (`Row`, `Text`, `Button`, `Video`
/// and the others), which an `A2uiCatalog` draws beside the application's
/// own components.
///
/// With the starter they are a bean, `a2uiBasicWidgets`, those of A2UI's
/// Flutter package (`A2uiMaterialWidgets`); an `A2uiBasicWidgets` bean of
/// the application replaces them. A catalog built in code is given them:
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
/// An interface, its implementation in a library apart: A2UI's own widgets
/// bring the video player's plugin, which has no Windows and no Linux, and
/// pub.dev takes the platforms of a package from what its main library
/// imports.
///
/// Only the widgets: the components' schemas, the basic catalog's functions
/// (`formatNumber`, `openUrl`) and its id are the catalog's own, those the
/// model is told of. Widgets of your own that change some of A2UI's:
///
/// ```dart
/// class QuietWidgets implements A2uiBasicWidgets {
///   const QuietWidgets();
///
///   @override
///   Map<String, ComponentWidgetBuilder> get builders => {
///     ...const A2uiMaterialWidgets().builders,
///     'Divider': (context, node, props, buildChild) =>
///         const SizedBox(height: 16),
///   };
/// }
/// ```
abstract interface class A2uiBasicWidgets {
  /// What builds each component of A2UI's basic catalog, by the component's
  /// name. The `A2uiCatalog` given these widgets throws a `StateError` when
  /// it is drawn with (a conversation is made, a renderer) for a component
  /// left out, and for a name that is none of the basic catalog's.
  Map<String, ComponentWidgetBuilder> get builders;
}
