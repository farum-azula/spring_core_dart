/// More locations for the server's default static resources: a library
/// that brings a built front (a Mini App's Flutter build) declares a bean
/// of it, and the web starter serves those files under
/// `spring.mvc.static-path-pattern` after the locations of
/// `spring.web.resources.static-locations` (the first location with the
/// file wins).
///
/// The locations are written as `spring.web.resources.static-locations`
/// is: `file:` directories read at run time, `resources:` folders of
/// `lib/resources/`.
///
/// ```dart
/// @Bean()
/// StaticResourceLocations miniAppFront() =>
///     const StaticResourceLocations(['file:build/web/']);
/// ```
///
/// Spring Boot (Java): none; a `WebMvcConfigurer`'s `addResourceHandlers`
/// adds locations to `/**` there, where this needs no dependency on the
/// web starter.
final class StaticResourceLocations {
  /// The [locations], in order.
  const StaticResourceLocations(this.locations);

  /// The locations, in order.
  final List<String> locations;
}
