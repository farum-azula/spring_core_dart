import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of a titled list: steps, facts, ingredients. Its items are
/// plain strings (A2UI's `DynamicStringList`), the simplest list a small
/// model can write.
@Introspected()
@JsonClassDescription(
  'A titled list of short items, such as steps, facts or ingredients',
)
class InfoList {
  /// The list.
  const InfoList({required this.title, required this.items});

  /// What the list is about.
  @JsonPropertyDescription('The title of the list')
  @NotBlank()
  final String title;

  /// The items, in order.
  @JsonPropertyDescription('The items, each a few words')
  @Length(min: 1, max: 12)
  final List<String> items;
}
