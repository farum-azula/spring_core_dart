import 'package:spring_core_dart/spring_core_dart.dart';

import 'signed.dart';

/// A note; JSON on its way.
@Introspected()
class const Note(
  @NotBlank() final String text, {
  @NotNull(groups: [Signed]) final String? author,
});
