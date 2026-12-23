import 'dart:math';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Whether [bytes], sent as [contentType], are a web page (a host's index
/// page, a sign-in portal): the type is a page's and the content begins as
/// one. The type alone does not say so: many a script sends a picture or
/// JSON with its default, `text/html`.
///
/// Internal to the starter.
bool isWebPage(String? contentType, Uint8List bytes) =>
    PageInsteadOfFile.isPage(contentType) && beginsAsWebPage(bytes);

/// Whether [bytes] begin as a web page does: with a tag, or with nothing at
/// all. No picture that Flutter paints begins with one.
///
/// Internal to the starter.
bool beginsAsWebPage(Uint8List bytes) => _beginsAsPage.hasMatch(
  String.fromCharCodes(bytes, 0, min(bytes.length, 256)),
);

// A tag after a byte order mark and white space. The first one of an XML
// file or an SVG is not a page's.
final _beginsAsPage = RegExp(
  r'^[\s\x00\xef\xbb\xbf\xfe\xff]*($|<(?!\?xml|svg))',
  caseSensitive: false,
);
