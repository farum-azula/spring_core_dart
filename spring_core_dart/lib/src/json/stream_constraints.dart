import 'package:spring_core_dart/src/json/json_exception.dart';

/// The limits a JSON text must stay within to be read: how deeply it
/// nests, how long the text, its strings, its property names and its
/// numbers are, and how many tokens it has.
///
/// JSON often comes from outside (a request body, a message, a file), and
/// some shapes cost far more than their size suggests: deep nesting
/// overflows the stack of the code that reads and writes it again, a
/// number of thousands of digits takes time quadratic in its length to
/// parse. A text over a limit is refused with a [JsonMappingException]
/// before it is decoded. The defaults are those of Jackson 3 and Spring
/// Boot 4.1; a limit of `0` or less means no limit where noted.
///
/// In an application, set them with the
/// `spring.json.factory.constraints.read.*` properties; in code, give them
/// to the mapper's builder.
///
/// ```dart
/// // Bodies of an API that never nests deeper than 32 levels, at most
/// // 1 MiB long.
/// final mapper = JsonMapper.builder()
///     .streamReadConstraints(
///       const StreamReadConstraints(
///         maxNestingDepth: 32,
///         maxDocumentLength: 1024 * 1024,
///       ),
///     )
///     .build();
/// ```
///
/// ```properties
/// spring.json.factory.constraints.read.max-nesting-depth=32
/// spring.json.factory.constraints.read.max-document-length=1048576
/// ```
///
/// Spring (Java): Jackson's `StreamReadConstraints`, set by Spring Boot
/// 4.1's `spring.jackson.factory.constraints.read.*`.
final class StreamReadConstraints {
  /// Limits with Jackson 3's defaults, each of which can be changed.
  const StreamReadConstraints({
    this.maxNestingDepth = defaultMaxNestingDepth,
    this.maxDocumentLength = -1,
    this.maxTokenCount = -1,
    this.maxNumberLength = defaultMaxNumberLength,
    this.maxStringLength = defaultMaxStringLength,
    this.maxNameLength = defaultMaxNameLength,
  });

  /// The default of [maxNestingDepth]: 500.
  static const int defaultMaxNestingDepth = 500;

  /// The default of [maxNumberLength]: 1 000.
  static const int defaultMaxNumberLength = 1000;

  /// The default of [maxStringLength]: 100 000 000.
  static const int defaultMaxStringLength = 100000000;

  /// The default of [maxNameLength]: 50 000.
  static const int defaultMaxNameLength = 50000;

  /// The deepest nesting of arrays and objects: the count of those not
  /// closed yet.
  final int maxNestingDepth;

  /// The longest text, in characters (UTF-16 code units); `0` or less for
  /// no limit, the default.
  final int maxDocumentLength;

  /// The most tokens (each bracket, property name and value counts once);
  /// `0` or less for no limit, the default.
  final int maxTokenCount;

  /// The most digits in a row of a number.
  final int maxNumberLength;

  /// The longest string value, in characters as read (an escape such as
  /// `\u00e9` counts once).
  final int maxStringLength;

  /// The longest property name, in characters as read.
  final int maxNameLength;

  /// Throws a [JsonMappingException] when [json] breaks one of the limits.
  ///
  /// One pass over the text, which a text too short to break any limit
  /// skips: most bodies cost nothing here.
  void check(String json) {
    if (maxDocumentLength > 0 && json.length > maxDocumentLength) {
      throw JsonMappingException(
        'a document of ${json.length} characters, longer than '
        '$maxDocumentLength',
      );
    }
    if (json.length <= _shortest) {
      return;
    }
    var depth = 0;
    var digits = 0;
    var tokens = 0;
    // Inside a number (digits, sign, point, exponent) or a literal
    // (true, false, null): one token each.
    var inNumber = false;
    var inLiteral = false;
    for (var i = 0; i < json.length; i++) {
      final unit = json.codeUnitAt(i);
      if (unit == 0x22) {
        inNumber = inLiteral = false;
        digits = 0;
        _count(++tokens);
        i = _string(json, i);
        continue;
      }
      if (unit >= 0x30 && unit <= 0x39) {
        if (++digits > maxNumberLength) {
          throw JsonMappingException(
            'a number of more than $maxNumberLength digits',
          );
        }
        if (!inNumber && !inLiteral) {
          inNumber = true;
          _count(++tokens);
        }
        continue;
      }
      digits = 0;
      if (unit == 0x2D || unit == 0x2B || unit == 0x2E) {
        if (!inNumber) {
          inNumber = true;
          _count(++tokens);
        }
        continue;
      }
      if ((unit == 0x65 || unit == 0x45) && inNumber) {
        continue; // an exponent
      }
      if (unit >= 0x61 && unit <= 0x7A) {
        if (!inLiteral) {
          inLiteral = true;
          inNumber = false;
          _count(++tokens);
        }
        continue;
      }
      inNumber = inLiteral = false;
      if (unit == 0x5B || unit == 0x7B) {
        _count(++tokens);
        if (++depth > maxNestingDepth) {
          throw JsonMappingException(
            'arrays and objects nested deeper than $maxNestingDepth',
          );
        }
      } else if (unit == 0x5D || unit == 0x7D) {
        _count(++tokens);
        depth--;
      }
    }
  }

  // The length below which no limit can be broken: a text of n
  // characters has at most n tokens, n levels, n digits and strings of
  // fewer than n characters.
  int get _shortest => [
    maxNestingDepth,
    maxNumberLength,
    maxStringLength,
    maxNameLength,
    if (maxTokenCount > 0) maxTokenCount,
  ].reduce((a, b) => a < b ? a : b);

  void _count(int tokens) {
    if (maxTokenCount > 0 && tokens > maxTokenCount) {
      throw JsonMappingException('more than $maxTokenCount tokens');
    }
  }

  // Checks the string opened at [start] and returns the index of its
  // closing quote (or the end of the text: the decoder reports it).
  int _string(String json, int start) {
    var length = 0;
    var i = start + 1;
    for (; i < json.length; i++) {
      final unit = json.codeUnitAt(i);
      if (unit == 0x22) {
        break;
      }
      if (unit == 0x5C) {
        // `\uXXXX` and the other escapes read as one character.
        i += i + 1 < json.length && json.codeUnitAt(i + 1) == 0x75 ? 5 : 1;
      }
      length++;
    }
    if (length > maxNameLength || length > maxStringLength) {
      final isName = _followedByColon(json, i + 1);
      if (isName && length > maxNameLength) {
        throw JsonMappingException(
          'a property name of $length characters, longer than '
          '$maxNameLength',
        );
      }
      if (!isName && length > maxStringLength) {
        throw JsonMappingException(
          'a string of $length characters, longer than $maxStringLength',
        );
      }
    }
    return i;
  }

  static bool _followedByColon(String json, int from) {
    for (var i = from; i < json.length; i++) {
      switch (json.codeUnitAt(i)) {
        case 0x20 || 0x09 || 0x0A || 0x0D:
          continue;
        case 0x3A:
          return true;
        default:
          return false;
      }
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      other is StreamReadConstraints &&
      other.maxNestingDepth == maxNestingDepth &&
      other.maxDocumentLength == maxDocumentLength &&
      other.maxTokenCount == maxTokenCount &&
      other.maxNumberLength == maxNumberLength &&
      other.maxStringLength == maxStringLength &&
      other.maxNameLength == maxNameLength;

  @override
  int get hashCode => Object.hash(
    maxNestingDepth,
    maxDocumentLength,
    maxTokenCount,
    maxNumberLength,
    maxStringLength,
    maxNameLength,
  );

  @override
  String toString() =>
      'StreamReadConstraints(maxNestingDepth: $maxNestingDepth, '
      'maxDocumentLength: $maxDocumentLength, maxTokenCount: $maxTokenCount, '
      'maxNumberLength: $maxNumberLength, maxStringLength: $maxStringLength, '
      'maxNameLength: $maxNameLength)';
}

/// The limits of the JSON a mapper writes: how deeply it nests.
///
/// A deeply nested object graph (a long linked list, a tree built from
/// input) would otherwise be written until the stack overflows; past the
/// limit the write fails with a [JsonMappingException] naming the place.
///
/// ```dart
/// final mapper = JsonMapper.builder()
///     .streamWriteConstraints(
///       const StreamWriteConstraints(maxNestingDepth: 64),
///     )
///     .build();
/// ```
///
/// ```properties
/// spring.json.factory.constraints.write.max-nesting-depth=64
/// ```
///
/// Spring (Java): Jackson's `StreamWriteConstraints`, set by Spring Boot
/// 4.1's `spring.jackson.factory.constraints.write.*`.
final class StreamWriteConstraints {
  /// Limits with Jackson 3's defaults.
  const StreamWriteConstraints({
    this.maxNestingDepth = StreamReadConstraints.defaultMaxNestingDepth,
  });

  /// The deepest nesting of arrays and objects written: 500 by default.
  final int maxNestingDepth;

  @override
  bool operator ==(Object other) =>
      other is StreamWriteConstraints &&
      other.maxNestingDepth == maxNestingDepth;

  @override
  int get hashCode => maxNestingDepth.hashCode;

  @override
  String toString() =>
      'StreamWriteConstraints(maxNestingDepth: $maxNestingDepth)';
}
