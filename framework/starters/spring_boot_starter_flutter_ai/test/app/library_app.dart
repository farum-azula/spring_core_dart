// An application with A2UI components of a library: the generator describes
// their data classes (../spring_gen/app/library_app.spring.dart, from
// `dart run build_runner build`), and the starter makes them its catalog.
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import '../spring_gen/app/library_app.spring.dart';

/// A book the library has, with the editions a reader can reserve.
@Introspected()
@JsonClassDescription(
  'A book the library has, with the editions a reader can reserve',
)
class BookCard {
  /// The card.
  const BookCard({
    required this.title,
    required this.author,
    required this.year,
    required this.editions,
  });

  /// The title of the book.
  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;

  /// The author of the book.
  @NotBlank()
  final String author;

  /// The year of the first edition.
  @JsonPropertyDescription('The year of the first edition')
  @Min(0)
  final int year;

  /// The editions of this book.
  @Length(min: 2, max: 4)
  final List<BookEdition> editions;
}

/// One edition of a BookCard.
@Introspected()
class BookEdition {
  /// The edition.
  const BookEdition({
    required this.format,
    this.available = false,
    this.onReserve,
  });

  /// The format, a few words: hardcover, paperback, e-book, audiobook.
  @JsonPropertyDescription(
    'The format, a few words: hardcover, paperback, e-book, audiobook',
  )
  @NotBlank()
  final String format;

  /// Whether a copy is on the shelf now.
  @JsonPropertyDescription('Whether a copy is on the shelf now')
  final bool available;

  /// What a tap on the edition does.
  @A2uiAction()
  @JsonPropertyDescription('What a tap on the edition does')
  final ReserveEdition? onReserve;
}

/// The context of reserving an edition.
@Introspected()
class ReserveEdition {
  /// The context.
  const ReserveEdition({this.note});

  /// A note the model adds, a few words.
  @Length(max: 20)
  final String? note;
}

/// A shelf with one featured book: a single child the shelf cannot be
/// made without (no bean: the tests build a catalog of it in code).
@Introspected()
class Shelf {
  /// The shelf.
  const Shelf({required this.label, required this.featured});

  /// The shelf's label.
  final String label;

  /// The book it features.
  final BookCard featured;
}

/// A notice on a shelf, its label renamed in JSON (no bean: the tests
/// build a catalog of it in code).
@Introspected()
class ShelfNotice {
  /// The notice.
  const ShelfNotice({required this.label});

  /// The notice's label, a few words.
  @JsonProperty('display_label')
  @NotBlank()
  final String label;
}

/// A loan of a book, its properties in snake case (no bean).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
class LoanSlip {
  /// The loan.
  const LoanSlip({
    required this.readerName,
    required this.dueInDays,
    this.onRenew,
  });

  /// Who borrowed the book.
  final String readerName;

  /// In how many days the book is due.
  @Min(1)
  final int dueInDays;

  /// What a tap on the slip does.
  @A2uiAction()
  final RenewLoan? onRenew;
}

/// A hold on a book, its properties named by the mapper's naming strategy
/// (no bean).
@Introspected()
class BookHold {
  /// The hold.
  const BookHold({required this.pickupDesk, this.onRenew});

  /// Where the reader picks the book up.
  final String pickupDesk;

  /// What a tap on the hold does.
  @A2uiAction()
  final RenewLoan? onRenew;
}

/// The context of renewing a loan, its properties named by the mapper's
/// naming strategy.
@Introspected()
class RenewLoan {
  /// The context.
  const RenewLoan({this.extraDays, this.readerNote});

  /// How many days more.
  @Max(30)
  final int? extraDays;

  /// A note for the librarian.
  final String? readerNote;
}

/// A price tag whose field's name is no A2UI identifier (no bean: a
/// catalog of it fails).
@Introspected()
class PriceTag {
  /// The tag.
  const PriceTag({required this.amount$});

  /// The amount.
  final String amount$;
}

/// A label renamed in JSON to a name that is no A2UI identifier (no bean:
/// a catalog of it fails).
@Introspected()
class DashedLabel {
  /// The label.
  const DashedLabel({required this.text});

  /// The label's text.
  @JsonProperty('display-label')
  final String text;
}

/// A rating whose binding is final (no bean: a catalog of it fails).
@Introspected()
class FixedRating {
  /// The rating.
  const FixedRating({required this.stars});

  /// How many stars.
  @A2uiBinding()
  final int stars;
}

/// A rating the user changes: bound two ways.
@Introspected()
class Rating {
  /// The rating.
  Rating({required this.stars});

  /// How many stars.
  @A2uiBinding()
  @Min(0)
  @Max(5)
  int stars;
}

/// The arguments of the late fee of a loan.
@Introspected()
@JsonClassDescription('The late fee of a book returned late')
class LateFee {
  /// The arguments.
  const LateFee({required this.days});

  /// How many days late the book is.
  @JsonPropertyDescription('How many days late the book is')
  @Min(0)
  @Max(365)
  final int days;
}

/// The arguments of a question about one title.
@Introspected()
class TitleQuery {
  /// The arguments.
  const TitleQuery({required this.title});

  /// The title of the book.
  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;
}

/// Where a book stands in the library.
@Introspected()
class ShelfPlace {
  /// The place.
  const ShelfPlace({required this.aisle, required this.shelf});

  /// The aisle's number.
  final int aisle;

  /// The shelf's letter.
  final String shelf;
}

/// The library's shelves, which the surfaces and the model ask about
/// through their annotated functions.
@Component()
class Shelves {
  /// The copies on the shelf by title.
  final Map<String, int> copies = {'Dune': 3, 'Emma': 0};

  /// How many copies of a title are on the shelf: the renderer and the
  /// model may ask. "Broken" fails as a bug would, a title the library
  /// does not have as the model's mistake.
  @A2uiFunctionMapping(
    description: 'How many copies of a book are on the shelf',
    allowedCallers: AllowedCallers.rendererOrAgent,
  )
  int copiesOnShelf(TitleQuery query) {
    if (query.title == 'Broken') {
      throw StateError('shelf index at /var/library/index.db is corrupt');
    }
    return copies[query.title] ??
        (throw FormatException('No book is titled ${query.title}'));
  }

  /// Where a title stands: the model alone may ask, and waits for it.
  @A2uiFunctionMapping(
    name: 'placeOf',
    allowedCallers: AllowedCallers.agentOnly,
  )
  Future<ShelfPlace> shelfPlace(TitleQuery query) async =>
      const ShelfPlace(aisle: 3, shelf: 'B');
}

/// The reservations made: one per title.
@Component()
class Reservations {
  /// The reserved format by title.
  final Map<String, String> byTitle = {};

  /// The reservations in the order they were made, with their notes.
  final List<String> log = [];

  /// Reserves [edition] of [card], replacing an earlier reservation of its title.
  void reserve(BookCard card, BookEdition edition) =>
      byTitle[card.title] = edition.format;

  /// Drops every reservation.
  void clear() {
    byTitle.clear();
    log.clear();
  }
}

/// The library's components.
@Configuration()
class LibraryComponents {
  /// A card: its title, its author and year, and its editions.
  @Bean()
  A2uiComponent<BookCard> bookCard() => A2uiComponent(
    (card, ui) => Column(
      children: [
        Text(card.title),
        Text('${card.author}, ${card.year}'),
        ...ui.children(card.editions),
      ],
    ),
  );

  /// An edition, which knows its card, tapped to reserve it.
  @Bean()
  A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
    (edition, ui) => GestureDetector(
      onTap: ui.run(edition.onReserve),
      child: Text(
        '${edition.format} (${ui.parent<BookCard>()?.author})',
      ),
    ),
  );

  /// A rating: a tap adds a star, written back to the surface's data.
  @Bean()
  A2uiComponent<Rating> rating() => A2uiComponent(
    (rating, ui) => GestureDetector(
      onTap: () => ui.write(rating..stars = rating.stars + 1),
      child: Text('${rating.stars} stars'),
    ),
  );

  /// The late fee of a loan, as text: the renderer alone calls it.
  @Bean()
  A2uiFunction<LateFee, String> lateFee() => A2uiFunction(
    'lateFee',
    (fee) => '€${(fee.days * 0.25).toStringAsFixed(2)}',
  );

  /// A reservation, recorded in the reservations.
  @Bean()
  A2uiActionHandler<ReserveEdition> reserveEdition(Reservations reservations) =>
      A2uiActionHandler((reserve, event) {
        final card = event.parent<BookCard>()!;
        final edition = event.source<BookEdition>()!;
        reservations.reserve(card, edition);
        reservations.log.add(
          '${reserve.note}: ${edition.format} of ${card.title}',
        );
      });
}

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
