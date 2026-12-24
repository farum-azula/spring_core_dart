import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page_stub.dart'
    if (dart.library.js_interop) 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page_js.dart';

/// What the SQLite driver asks of the page it runs in.
abstract interface class WebPage {
  /// The page of the running program; on a platform without one, a page
  /// that offers nothing.
  static WebPage get current => currentWebPage();

  /// The address relative ones start from (`document.baseURI`, which
  /// follows `<base href>`); null without a page.
  Uri? get address;

  /// The address of the page itself (`location.href`): its scheme, host and
  /// port are the site whose files are the application's own; null without a
  /// page.
  Uri? get location;

  /// Whether there is an IndexedDB.
  bool get hasIndexedDb;

  /// Whether there is a Web Locks API (`navigator.locks`): browsers offer it
  /// to pages served over `https://` and from `localhost` only.
  bool get hasLocks;

  /// Takes the lock [name] of this site, which one tab, window or worker
  /// holds at a time; null when it is not free within [timeout].
  ///
  /// The browser frees it when the page goes away.
  Future<WebPageLock?> lock(String name, Duration timeout);
}

/// A lock this page holds.
abstract interface class WebPageLock {
  /// Completes when the next run of the program took the lock away: a hot
  /// restart in development starts it in the same page, which keeps the
  /// locks of the run before. What the lock guards belongs to that run then.
  Future<void> get taken;

  /// Frees the lock; completes once the browser has, so another tab or a new
  /// connection may take it. A second call does nothing more.
  Future<void> release();
}
