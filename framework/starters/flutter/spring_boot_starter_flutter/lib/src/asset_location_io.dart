import 'dart:io';

// The platform where dart:io exists: its name and the executable, which
// the asset layouts are relative to.

/// The operating system's name.
String get operatingSystem => Platform.operatingSystem;

/// The running executable.
String get executable => Platform.resolvedExecutable;

/// No URL: assets are files of the installed app.
Uri? webAssetUrl(String key) => null;
