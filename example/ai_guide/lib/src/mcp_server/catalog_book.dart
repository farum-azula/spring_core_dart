import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// A book of the catalog, returned as structured content.
@Introspected()
class CatalogBook {
  const CatalogBook({
    required this.title,
    required this.author,
    required this.onShelf,
  });

  final String title;
  final String author;
  final bool onShelf;
}
