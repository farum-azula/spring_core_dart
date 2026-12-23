import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;
import 'package:spring_boot_starter_flutter/src/files/flutter_test.dart';

/// The SHA-256 digest of [data] as 64 lowercase hexadecimal digits.
///
/// Internal to the starter.
String sha256Hex(List<int> data) => Sha256.hex(Sha256.digest(data));

/// The SHA-256 digest of the UTF-8 bytes of [text], in hexadecimal.
///
/// Internal to the starter.
String sha256HexOfString(String text) => sha256Hex(utf8.encode(text));

/// The [sha256Hex] of a downloaded or kept file: of a large one (from
/// 256 KiB) on another isolate, as it takes longer than a frame has. In a
/// browser, which has no isolates, and in `flutter test`, whose fake clock
/// would never see the answer of one, it is computed here.
///
/// Internal to the starter.
Future<String> sha256HexOfFile(Uint8List bytes) async =>
    bytes.length < 256 * 1024 || isFlutterTest
    ? sha256Hex(bytes)
    : await compute(sha256Hex, bytes);
