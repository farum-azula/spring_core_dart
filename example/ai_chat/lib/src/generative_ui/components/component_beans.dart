import 'package:ai_chat/src/generative_ui/components/book_card.dart';
import 'package:ai_chat/src/generative_ui/components/book_card_view.dart';
import 'package:ai_chat/src/generative_ui/components/book_edition.dart';
import 'package:ai_chat/src/generative_ui/components/book_edition_view.dart';
import 'package:ai_chat/src/generative_ui/components/info_list.dart';
import 'package:ai_chat/src/generative_ui/components/info_list_view.dart';
import 'package:ai_chat/src/generative_ui/components/rating.dart';
import 'package:ai_chat/src/generative_ui/components/rating_view.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card_view.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The app's A2UI components, declared as beans: one `A2uiComponent`
/// bean per data class, a function from the data to its widget. The
/// starter's `a2uiCatalog` bean gathers them into the catalog the model
/// is told of. (Programmatic, without beans, is
/// `A2uiCatalog([A2uiComponent<WeatherCard>(...)], mapper)`: see
/// test/programmatic_catalog_test.dart.)
@Configuration()
class ComponentBeans {
  /// The weather card.
  @Bean()
  A2uiComponent<WeatherCard> weatherCard() =>
      A2uiComponent((card, ui) => WeatherCardView(card));

  /// The titled list.
  @Bean()
  A2uiComponent<InfoList> infoList() =>
      A2uiComponent((list, ui) => InfoListView(list));

  /// A book, with its editions built from their own data.
  @Bean()
  A2uiComponent<BookCard> bookCard() => A2uiComponent(
    (card, ui) => BookCardView(card, editions: ui.children(card.editions)),
  );

  /// An edition: it knows its book (`ui.parent`), and a tap runs its
  /// action (`ui.run`).
  @Bean()
  A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
    (edition, ui) => BookEditionView(
      edition,
      card: ui.parent<BookCard>(),
      onTap: ui.run(edition.onReserve),
    ),
  );

  /// The rating: a tap writes the stars to the surface's data
  /// (`ui.write` checks them against `@Min` and `@Max` first).
  @Bean()
  A2uiComponent<Rating> rating() => A2uiComponent(
    (rating, ui) => RatingView(
      rating,
      onStars: (stars) => ui.write(rating..stars = stars),
      onSend: ui.run(rating.onSend),
    ),
  );

  /// Reserving an edition is handled here, in the app: the reservation
  /// is kept in [Reservations] and the model is not asked again.
  /// (`SendRating` has no handler, so it goes to the model.)
  @Bean()
  A2uiActionHandler<ReserveEdition> reserveEdition(
    Reservations reservations,
  ) => A2uiActionHandler((reserve, event) {
    final card = event.parent<BookCard>();
    final edition = event.source<BookEdition>();
    if (card != null && edition != null) {
      reservations.reserve(card, edition);
    }
  });
}
