import 'package:spring_core_dart/src/context/property_annotations.dart';
import 'package:spring_core_dart/src/core/convert/data_size.dart';
import 'package:spring_core_dart/src/core/env/cloud_platform.dart';

// The settings the core reads while it builds the environment, before any
// bean or binder exists (so the code reads them by name, see
// `ConfigDataEnvironment`). These classes describe them in code: the editor
// metadata (`spring_gen/spring_metadata.json`) is generated from them. They
// are not beans and nothing binds them in this package: the Binder lives in
// spring_boot_dart, which needs the environment this code builds.
// test/core/env/core_properties_drift_test.dart keeps the classes and the
// readers together (same keys, same defaults).

/// How a missing configuration file is treated.
enum OnNotFound {
  /// A missing location that is not `optional:` stops the start.
  fail,

  /// Every location is optional.
  ignore,
}

/// The document-level conditions of `spring.config.activate.*`.
class ConfigActivateProperties {
  /// The document applies when this profile expression matches.
  String? onProfile;

  /// The document applies on this platform, or on `none` (no platform).
  CloudPlatform? onCloudPlatform;
}

/// Which configuration files are read: `spring.config.*`.
@ConfigurationProperties('spring.config')
class ConfigProperties {
  /// Document conditions, set inside a multi-document file.
  ConfigActivateProperties activate = ConfigActivateProperties();

  /// Groups searched after the locations, so they win over them, also where
  /// a location is named in both: `file:./config/` puts
  /// `./config/application.properties` above `./config/*/`.
  String? additionalLocation;

  /// More configuration to read: `resources:other.yml`,
  /// `optional:file:./local.yml`, `configtree:/run/secrets/`.
  @Name('import')
  List<String>? imports;

  /// Replaces the default locations. `,` separates groups; `;` joins
  /// locations into one group. Default: the two default groups.
  String? location;

  /// The base names of the files. `application,shop` reads
  /// `application*.*` and `shop*.*`; a later name wins.
  List<String> name = ['application'];

  /// What to do with a location that does not exist.
  OnNotFound onNotFound = OnNotFound.fail;
}

/// The profile settings: `spring.profiles.*`.
@ConfigurationProperties('spring.profiles')
class ProfilesProperties {
  /// The active profiles. The first source that has the key wins, so the
  /// command line beats a file.
  @PropertyValues.provider('profiles')
  List<String>? active;

  /// The profiles used while none is active; `default` when not set.
  @Name('default')
  @PropertyValues.provider('profiles')
  List<String>? defaults;

  /// Profiles added to the active ones, from every source.
  @PropertyValues.provider('profiles')
  List<String>? include;

  /// Activating `<name>` activates these too; groups can contain groups.
  Map<String, List<String>> group = {};

  /// Whether the names are checked: letters, digits and `-_.+@`, starting
  /// and ending with a letter or digit.
  bool validate = true;
}

/// The cloud platform setting: `spring.main.cloud-platform`.
@ConfigurationProperties('spring.main')
class CloudPlatformProperties {
  /// Forces the cloud platform instead of detecting it; `none` turns
  /// detection off. The build of a function compiles in its platform.
  CloudPlatform? cloudPlatform;
}

/// The locations the configuration reads (`RemoteAddressPolicy`).
@ConfigurationProperties('spring.remote')
class RemoteProperties {
  /// Allows insecure connections for the locations of the configuration
  /// (themes, images, WebAssembly modules, page loaders, A2UI catalogs):
  /// `http://`, and `https://` with a certificate that is expired,
  /// self-signed or for another host (not in a browser). A warning at the
  /// start lists them. Without it an insecure location stops the start.
  bool allowInsecure = false;

  /// The most a location outside the build may hold (a theme, an image, a
  /// WebAssembly module, a 3D model, an A2UI catalog), unless the feature
  /// has a smaller limit of its own; `-1` for no limit. A larger one fails
  /// as soon as that is known, from its `Content-Length` or from the bytes
  /// read, so a server cannot fill the memory.
  DataSize maxSize = DataSize.ofMegabytes(64);
}
