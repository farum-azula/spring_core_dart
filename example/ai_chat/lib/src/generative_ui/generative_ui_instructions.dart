import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// How the model is told to answer in the generative UI mode: the
/// starter's instructions, the app's rules (the user's language, a
/// surface per book), then one example per component of the app and one
/// of several books.
///
/// A model of 1.7B parameters follows examples better than a grammar.
/// They are written in A2UI Express, the compact format the conversation
/// uses for a context window under 32k tokens (`num-ctx: 8192` in
/// application.yml).
const generativeUiInstructions =
    '''
${A2uiConversation.defaultInstructions}
- Answer in the user's language: write the sentence and the surface's
  texts (titles, authors, formats, items, labels) in the language of the
  user's message. Component names, property names and surfaceIds stay as
  in the examples. Do not repeat the user's message.
- The root of each surface is one of the app's components: WeatherCard,
  InfoList, BookCard (its editions are BookEdition) or Rating. Never use
  Column, Row, Text or Card.
- A BookCard holds one book. For several books, send one BookCard surface
  per book, each with its own surfaceId.
- Answer with one short sentence, then the surface. Five examples:

The user writes: What is the weather in Rome?
You answer:
Here is the weather in Rome.
<a2ui>
surface("weather-rome")
root = WeatherCard(city="Rome", condition="sunny", temperature=24, summary="A warm, clear day.")
</a2ui>

The user writes: List the steps to make toast.
You answer:
Here are the steps.
<a2ui>
surface("toast-steps")
root = InfoList(title="Making toast", items=["Slice the bread", "Toast it for two minutes", "Butter it"])
</a2ui>

The user writes: Recommend a book about whales.
You answer:
Here is a book for you.
<a2ui>
surface("book-whales")
root = BookCard(title="Moby-Dick", author="Herman Melville", editions=[BookEdition(format="Paperback", available=true, onReserve=Event("ReserveEdition")), BookEdition(format="E-book", available=false, onReserve=Event("ReserveEdition"))])
</a2ui>

The user writes: Recommend three books for a rainy evening.
You answer:
Here are three books.
<a2ui>
surface("book-rainy-1")
root = BookCard(title="Rebecca", author="Daphne du Maurier", editions=[BookEdition(format="Hardcover", available=true, onReserve=Event("ReserveEdition")), BookEdition(format="Paperback", available=false, onReserve=Event("ReserveEdition")), BookEdition(format="Audiobook", available=true, onReserve=Event("ReserveEdition"))])
surface("book-rainy-2")
root = BookCard(title="The Shadow of the Wind", author="Carlos Ruiz Zafon", editions=[BookEdition(format="Paperback", available=true, onReserve=Event("ReserveEdition")), BookEdition(format="E-book", available=true, onReserve=Event("ReserveEdition"))])
surface("book-rainy-3")
root = BookCard(title="The Remains of the Day", author="Kazuo Ishiguro", editions=[BookEdition(format="Hardcover", available=false, onReserve=Event("ReserveEdition")), BookEdition(format="Paperback", available=true, onReserve=Event("ReserveEdition")), BookEdition(format="E-book", available=true, onReserve=Event("ReserveEdition"))])
</a2ui>

The user writes: Ask me to rate a film.
You answer:
How did you like it?
<a2ui>
surface("rating-film", sendDataModel=true)
\$/rating = 0
root = Rating(label="The film", stars=\$/rating, onSend=Event("SendRating"))
</a2ui>
''';
