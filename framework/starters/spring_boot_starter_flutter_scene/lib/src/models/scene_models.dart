import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter_scene/src/engine/scene_engine.dart';
import 'package:spring_boot_starter_flutter_scene/src/models/scene_model_handle.dart';
import 'package:spring_boot_starter_flutter_scene/src/models/scene_model_importer.dart';
import 'package:spring_boot_starter_flutter_scene/src/properties/scene_properties.dart';

/// The models of `spring.flutter.scene.models.*`, by name:
///
/// ```yaml
/// spring:
///   flutter:
///     scene:
///       models:
///         crate:
///           location: asset:assets/models/crate.glb
///           preload: eager
///         shop:
///           location: https://cdn.example.com/models/shop.glb
///           sha256: 9f2c...       # optional: refuse another file
/// ```
///
/// ```dart
/// @Component()
/// class Showroom {
///   Showroom(this.models);
///
///   final ObjectProvider<SceneModels> models;
///
///   // No bean when the app runs with scenes turned off.
///   Future<void> open() async => models.getIfAvailable()?['crate'].load();
/// }
/// ```
///
/// Each model is a `ResourceLocation`, read through the `ResourceLocations`
/// bean: the prefixes of the application context (`asset:`, `https://`,
/// `github:owner/repo/path@ref`, a `ProtocolResolver` bean's own), its
/// `UrlFetcher` (with the RestClient starter, the headers and timeouts of
/// an HTTP service group whose base URL the address starts with) and
/// `spring.remote.allow-insecure`. In a browser the server of an address
/// must allow the page's origin (CORS).
///
/// A scene shows one with the `SpringSceneModel` widget. An eager model is
/// loaded while the splash shows; a lazy one when a scene first shows it.
final class SceneModels {
  /// The models of [properties], their files read through [locations].
  /// Every location is checked at once: a model without one, a prefix
  /// nothing reads, an insecure address while
  /// `spring.remote.allow-insecure` is off or a malformed `sha256` throws a
  /// [ResourceLocationException] naming each property.
  SceneModels({
    required SceneProperties properties,
    required ResourceLocations locations,
    required SceneEngine engine,
    required SceneModelImporter importer,
    required ApplicationEventPublisher events,
  }) : _handles = _handlesOf(
         properties,
         locations,
         engine: engine,
         importer: importer,
         events: events,
       );

  final Map<String, SceneModelHandle> _handles;

  /// The prefix of the models' properties.
  static const prefix = 'spring.flutter.scene.models';

  static Map<String, SceneModelHandle> _handlesOf(
    SceneProperties properties,
    ResourceLocations locations, {
    required SceneEngine engine,
    required SceneModelImporter importer,
    required ApplicationEventPublisher events,
  }) {
    final models = properties.models ?? const {};
    locations.check({
      for (final MapEntry(key: name, value: model) in models.entries)
        '$prefix.$name': model,
    });
    return {
      for (final MapEntry(key: name, value: model) in models.entries)
        name: SceneModelHandle(
          name: name,
          location: model.location,
          resource: _ModelFile(locations, model, property: '$prefix.$name'),
          evict: () => locations.evict(model),
          eager: (model.preload ?? properties.preload) == SceneLoad.eager,
          engine: engine,
          importer: importer,
          events: events,
        ),
    };
  }

  /// The names of the models.
  Iterable<String> get names => _handles.keys;

  /// Every model.
  Iterable<SceneModelHandle> get all => _handles.values;

  /// The models loaded with the splash.
  Iterable<SceneModelHandle> get eager => all.where((model) => model.eager);

  /// Whether there is a model [name].
  bool contains(String name) => _handles.containsKey(name);

  /// The model [name]. Throws when the properties have none of that name.
  SceneModelHandle operator [](String name) =>
      _handles[name] ??
      (throw StateError(
        'No model "$name" in $prefix: '
        '${_handles.isEmpty ? 'none is declared' : names.join(', ')}.',
      ));

  /// Loads the eager models one after another; [progress] takes the share
  /// done, from 0 to 1. A model that fails is logged, published as a
  /// `SceneFailedEvent` and skipped: its scenes show their placeholders.
  Future<void> preload({void Function(double fraction)? progress}) async {
    final models = eager.toList();
    for (final (index, model) in models.indexed) {
      try {
        await model.load(index: index + 1, count: models.length);
      } on Object catch (_) {
        // Logged and published by the model.
      }
      progress?.call((index + 1) / models.length);
    }
  }

  /// Frees the listeners of every model.
  void dispose() {
    for (final model in all) {
      model.dispose();
    }
  }
}

// A model's file: the resource the ResourceLocations bean resolves for its
// location, whose content is checked against the model's sha256 when read.
final class _ModelFile extends AbstractResource {
  _ModelFile(this._locations, this._model, {required this.property})
    : _resource = _locations.resource(_model, property: property);

  final ResourceLocations _locations;
  final ResourceLocation _model;
  final Resource _resource;

  // The property of the model, for messages.
  final String property;

  @override
  String get description => _resource.description;

  @override
  Uri? get uri => _resource.uri;

  @override
  String? get filename => _resource.filename;

  @override
  bool get supportsSyncRead => _resource.supportsSyncRead;

  @override
  bool exists() => _resource.exists();

  // Read through the bean: its pin and spring.remote.max-size.
  @override
  Future<Uint8List> readAsBytes() =>
      _locations.readAsBytes(_model, property: property);

  @override
  Uint8List readAsBytesSync() {
    final bytes = _resource.readAsBytesSync();
    _locations.verify(bytes, _model, property: property);
    return bytes;
  }
}
