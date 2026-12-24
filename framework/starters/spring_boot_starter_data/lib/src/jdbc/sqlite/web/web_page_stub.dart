import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page.dart';

/// No page: the program runs outside a browser.
WebPage currentWebPage() => const _NoWebPage();

final class _NoWebPage implements WebPage {
  const _NoWebPage();

  @override
  Uri? get address => null;

  @override
  Uri? get location => null;

  @override
  bool get hasIndexedDb => false;

  @override
  bool get hasLocks => false;

  @override
  Future<WebPageLock?> lock(String name, Duration timeout) =>
      throw UnsupportedError('No Web Locks API outside a browser');
}
