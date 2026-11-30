import 'dart:convert';

/// The arguments of a tool call (its JSON text) as an object, for a
/// provider that sends them back as one: `{}` when they are blank, are no
/// JSON (a call cut at the token limit) or are not an object, so a call
/// the model got wrong never fails the request that sends it back.
Map<String, Object?> toolCallArgumentsObject(String arguments) {
  if (arguments.trim().isEmpty) {
    return const {};
  }
  try {
    return switch (jsonDecode(arguments)) {
      final Map<String, Object?> object => object,
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}
