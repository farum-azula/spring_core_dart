/// `a` or `an` before a type name in a message, by how the name sounds:
/// `an int`, `an AuditorAware`, `a String`, `a Uri`.
abstract final class IndefiniteArticle {
  /// [name] with its article: `an int`, `a DateTime`.
  static String before(Object name) {
    final text = '$name';
    return '${_soundsLikeAVowel(text) ? 'an' : 'a'} $text';
  }

  static bool _soundsLikeAVowel(String name) {
    final lower = name.toLowerCase();
    if (lower.isEmpty || !_vowels.contains(lower[0])) {
      return false;
    }
    return !_consonantSounds.any(lower.startsWith);
  }

  static const _vowels = 'aeiou';

  static const _consonantSounds = [
    'uint',
    'uri',
    'url',
    'uuid',
    'use',
    'usu',
    'uni',
    'one',
    'euro',
  ];
}
