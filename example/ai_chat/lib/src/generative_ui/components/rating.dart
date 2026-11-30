import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of a star rating the user sets and sends back.
///
/// `stars` is bound two ways (`@A2uiBinding`): the model binds it to a
/// path of the surface's data, and a tap writes the new value there.
/// `onSend` has no handler in the app, so the conversation sends it to
/// the model as the next turn, with the surface's data.
@Introspected()
@JsonClassDescription(
  'Stars from 0 to 5 the user sets, and a button that sends them to you',
)
class Rating {
  /// The rating.
  Rating({required this.label, this.stars = 0, this.onSend});

  /// What is rated.
  @JsonPropertyDescription('What the user rates, a few words')
  @NotBlank()
  final String label;

  /// The stars the user gave.
  @A2uiBinding()
  @Min(0)
  @Max(5)
  int stars;

  /// What the send button does.
  @A2uiAction()
  @JsonPropertyDescription('What the send button does')
  final SendRating? onSend;
}

/// The context of sending a rating.
@Introspected()
class SendRating {
  /// The context.
  const SendRating();
}
