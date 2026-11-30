import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of one edition of a [BookCard]. A tap runs its `onReserve`
/// action, which the `reserveEdition` bean handles in the app: the model
/// is not asked again.
@Introspected()
@JsonClassDescription('One edition of a BookCard, tapped to reserve it')
class BookEdition {
  /// The edition.
  const BookEdition({
    required this.format,
    this.available = false,
    this.onReserve,
  });

  /// The format of the edition.
  @JsonPropertyDescription(
    'The format, a few words: hardcover, paperback, e-book, audiobook',
  )
  @NotBlank()
  final String format;

  /// Whether a copy is on the shelf now.
  @JsonPropertyDescription('Whether a copy is on the shelf now')
  final bool available;

  /// What a tap does: `@A2uiAction`, an action whose context is a
  /// [ReserveEdition]; `null` when the model gave none (then not
  /// tappable).
  @A2uiAction()
  @JsonPropertyDescription('What a tap on the edition does')
  final ReserveEdition? onReserve;
}

/// The context of reserving an edition: nothing more than its name, the
/// handler finds the edition and its book itself.
@Introspected()
class ReserveEdition {
  /// The context.
  const ReserveEdition();
}
