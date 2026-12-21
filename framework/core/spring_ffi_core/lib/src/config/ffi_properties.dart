import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/ffi_module_settings.dart';

/// The `spring.ffi.*` properties: the compiled modules of the application.
///
/// ```yaml
/// spring:
///   ffi:
///     defaults:
///       memory: 64MB
///     modules:
///       effects:
///         location: supabase-storage:effects/effects.wasm
///         sha256: ${EFFECTS_SHA256}
///       codec:
///         location: resources:wasm/codec.wasm
///         memory: 128MB
///         lazy: true
///     total-memory: 256MB
/// ```
@ConfigurationProperties('spring.ffi')
class FfiProperties {
  /// `false`: no modules, no `FfiTemplate`. The build switch of the same
  /// key leaves the package's code out of the build.
  bool enabled = true;

  /// What every module has unless it says otherwise.
  FfiModuleDefaults defaults = FfiModuleDefaults();

  /// The modules by name: the name a call, an `@FfiExchange` and a
  /// `@Qualifier` use.
  Map<String, FfiModuleProperties> modules = {};

  /// The most memory the modules may have together (their `memory`
  /// limits summed); the start fails above it. Not set: no such check.
  DataSize? totalMemory;

  /// The settings of the module [name]: its own over [defaults].
  FfiModuleSettings settingsOf(String name) {
    final module = modules[name] ?? FfiModuleProperties();
    return FfiModuleSettings(
      location: module.location,
      sha256: module.sha256,
      memory: module.memory ?? defaults.memory,
      lazy: module.lazy ?? defaults.lazy,
      allowUnverified: module.allowUnverified ?? defaults.allowUnverified,
    );
  }
}

/// `spring.ffi.defaults`: what every module has unless it says otherwise.
@Introspected()
class FfiModuleDefaults {
  /// The most memory a module may have.
  DataSize memory = FfiModuleSettings.defaultMemory;

  /// `true`: modules load at their first call instead of at the start.
  bool lazy = false;

  /// `true`: modules from outside the build load without a sha256.
  bool allowUnverified = false;
}

/// `spring.ffi.modules.<name>`: one module, a [ResourceLocation] with its
/// limits.
@Introspected()
class FfiModuleProperties implements ResourceLocation {
  /// Where the binary is: `resources:wasm/codec.wasm` (in the build),
  /// `https:`, `github:`, or any prefix a `ProtocolResolver` serves.
  @override
  String location = '';

  /// The SHA-256 of the binary, in hexadecimal; required for a module
  /// from outside the build.
  @override
  String? sha256;

  /// The most memory the module may have; `spring.ffi.defaults.memory`
  /// when not set.
  DataSize? memory;

  /// `true`: loaded at its first call; `spring.ffi.defaults.lazy` when
  /// not set.
  bool? lazy;

  /// `true`: loads from outside the build without a sha256;
  /// `spring.ffi.defaults.allow-unverified` when not set.
  bool? allowUnverified;
}
