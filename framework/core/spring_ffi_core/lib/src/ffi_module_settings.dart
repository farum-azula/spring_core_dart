import 'package:spring_boot_dart/spring_boot_dart.dart';

/// How one module is loaded and limited: `spring.ffi.modules.<name>`, over
/// `spring.ffi.defaults`. It is the module's [ResourceLocation]: read
/// through the `ResourceLocations` bean, pinned unless [allowUnverified].
final class FfiModuleSettings implements ResourceLocation {
  /// The settings of a module read from [location].
  const FfiModuleSettings({
    required this.location,
    this.sha256,
    this.memory = defaultMemory,
    this.lazy = false,
    this.allowUnverified = false,
  });

  /// The memory limit when neither the module nor the defaults name one.
  static const DataSize defaultMemory = DataSize.ofBytes(64 * 1024 * 1024);

  /// Where the module's binary is: `resources:` (in the build), `https:`,
  /// `github:`, or any prefix a `ProtocolResolver` serves
  /// (`supabase-storage:`).
  @override
  final String location;

  /// The SHA-256 of the binary, in hexadecimal. A module from outside the
  /// build without one fails to load, unless [allowUnverified].
  @override
  final String? sha256;

  /// The most memory the module may have; it fails to load when it starts
  /// with more, and traps when it grows past it.
  final DataSize memory;

  /// `true`: loaded at the first call instead of when the application
  /// starts.
  final bool lazy;

  /// `true`: a module from outside the build loads without a [sha256].
  final bool allowUnverified;

  /// Whether [location] is inside the build, which needs no sha256.
  bool get isInTheBuild => ResourceLocations.isInTheBuild(location);
}
