// A platform with neither dart:io nor the browser: no asset layout is
// known there.

/// The operating system's name.
String get operatingSystem => 'unknown';

/// The running executable.
String get executable => '';

/// No URL.
Uri? webAssetUrl(String key) => null;
